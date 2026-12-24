import AVKit
import Photos
import SwiftUI

private struct ClipGroup: Identifiable {
    let id: UUID
    let title: String
    let entries: [ClipEntry]
}

struct ClipListView: View {
    let model: Model
    let soccer: Soccer
    @ObservedObject var clips: ClipStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if clips.entries.isEmpty {
                    Text("まだ名場面はありません")
                }
                ForEach(groups) { group in
                    Section(group.title) {
                        ForEach(group.entries) {
                            row($0)
                        }
                    }
                }
                Section {
                    Text(meterText)
                        .font(.footnote)
                }
            }
            .navigationTitle("名場面")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("閉じる") {
                    dismiss()
                }
            }
        }
    }

    private var meterText: String {
        let idle = format(soccer.meter.idleAverage)
        let saving = format(soccer.meter.savingAverage)
        return "計測: 通常 \(idle) / 保存中 \(saving) fps"
    }

    private var groups: [ClipGroup] {
        var matchIds: [UUID] = []
        for entry in clips.entries where !matchIds.contains(entry.matchId) {
            matchIds.append(entry.matchId)
        }
        return matchIds.map { id in
            let entries = clips.entries.filter { $0.matchId == id }
            let match = soccer.matches.matches.first { $0.id == id }
            let date = (match?.createdAt ?? entries[0].createdAt).formatted(date: .numeric, time: .shortened)
            let title = match.map { "\(date) \($0.homeName) 対 \($0.awayName)" } ?? date
            return ClipGroup(id: id, title: title, entries: entries)
        }
    }

    @ViewBuilder
    private func row(_ entry: ClipEntry) -> some View {
        switch entry.state {
        case .saved:
            NavigationLink(entry.caption) {
                ClipView(model: model, clips: clips, entry: entry)
            }
        case .pending:
            Text("\(entry.caption)（保存待ち）")
                .foregroundStyle(.secondary)
        case .failed:
            Text("\(entry.caption)（保存できませんでした）")
                .foregroundStyle(.red)
                .swipeActions {
                    Button("消す", role: .destructive) {
                        clips.delete(id: entry.id)
                    }
                }
        }
    }

    private func format(_ average: Double?) -> String {
        average.map { String(format: "%.1f", $0) } ?? "-"
    }
}

private struct ClipView: View {
    @ObservedObject var model: Model
    let clips: ClipStore
    let entry: ClipEntry
    @Environment(\.dismiss) private var dismiss
    @State private var player = AVPlayer()
    @State private var message: String?
    @State private var isExporting = false
    @State private var confirmsDelete = false
    @State private var sharedUrl: URL?

    var body: some View {
        VStack {
            VideoPlayer(player: player)
            if let message {
                Text(message)
            }
            HStack(spacing: 12) {
                Button("写真に保存") {
                    export(perform: saveToPhotos)
                }
                Button("共有") {
                    export {
                        sharedUrl = $0
                    }
                }
                Button("削除", role: .destructive) {
                    confirmsDelete = true
                }
            }
            .buttonStyle(.bordered)
            .disabled(model.isLive || isExporting)
            if model.isLive {
                Text("配信が終わると使えます")
                    .font(.footnote)
            }
        }
        .padding()
        .navigationTitle(entry.caption)
        .onAppear(perform: play)
        .onDisappear {
            player.pause()
        }
        .sheet(isPresented: Binding(get: { sharedUrl != nil }, set: { _ in finishSharing() })) {
            if let sharedUrl {
                ShareSheetView(activityItems: [sharedUrl])
            }
        }
        .confirmationDialog("この映像を消しますか？元に戻せません",
                            isPresented: $confirmsDelete,
                            titleVisibility: .visible)
        {
            Button("消す", role: .destructive) {
                player.replaceCurrentItem(with: nil)
                clips.delete(id: entry.id)
                dismiss()
            }
        }
    }

    private func play() {
        guard player.currentItem == nil else {
            return
        }
        let item = AVPlayerItem(url: clips.url(id: entry.id))
        if let trimEnd = entry.trimEnd {
            item.forwardPlaybackEndTime = CMTime(seconds: trimEnd)
        }
        player.replaceCurrentItem(with: item)
        player.seek(to: CMTime(seconds: entry.trimStart), toleranceBefore: .zero, toleranceAfter: .zero)
        player.play()
    }

    private func export(perform action: @escaping @MainActor (URL) async throws -> Void) {
        isExporting = true
        message = "準備しています…"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).mp4")
        Task {
            do {
                try await exportClip(source: clips.url(id: entry.id),
                                     trimStart: entry.trimStart,
                                     trimEnd: entry.trimEnd,
                                     to: url)
                message = nil
                try await action(url)
            } catch {
                logger.info("soccer: Failed to export clip with error: \(error)")
                message = "できませんでした。空き容量と写真の許可を確かめてください"
                try? FileManager.default.removeItem(at: url)
            }
            isExporting = false
        }
    }

    private func saveToPhotos(url: URL) async throws {
        try await PHPhotoLibrary.shared().performChanges { @Sendable in
            _ = PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        }
        try? FileManager.default.removeItem(at: url)
        message = "写真に保存しました"
    }

    private func finishSharing() {
        if let sharedUrl {
            try? FileManager.default.removeItem(at: sharedUrl)
        }
        sharedUrl = nil
    }
}
