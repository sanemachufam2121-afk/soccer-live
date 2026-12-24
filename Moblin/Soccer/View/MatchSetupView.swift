import SwiftUI

struct MatchSetupView: View {
    let model: Model
    @ObservedObject var soccer: Soccer
    @ObservedObject var stream: SettingsStream
    @AppStorage("soccerHomeName") private var homeName = ""
    @AppStorage("soccerAwayName") private var awayName = ""
    @AppStorage("soccerHalfMinutes") private var halfMinutes = 30
    @State private var showsClips = false

    var body: some View {
        NavigationStack {
            Form {
                if let match = soccer.session.unfinishedMatch {
                    Section {
                        Button("前の試合を続ける（\(match.homeName) 対 \(match.awayName)）") {
                            model.resumeSoccerMatch(match)
                        }
                    }
                }
                matchSection()
                destinationSection()
                Section {
                    Button {
                        model.startSoccerMatch(homeName: homeName,
                                               awayName: awayName,
                                               halfMinutes: halfMinutes)
                        awayName = ""
                    } label: {
                        Text("撮影画面へ")
                            .font(.title2.bold())
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!isReady)
                } footer: {
                    storage()
                }
                Section {
                    Button("名場面を見る") {
                        showsClips = true
                    }
                    Button("詳細設定") {
                        soccer.showsMoblin = true
                    }
                }
            }
            .navigationTitle("試合の準備")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $showsClips) {
            ClipListView(model: model, soccer: soccer, clips: soccer.clips)
        }
    }

    private var isReady: Bool {
        switch soccer.destination {
        case .recordOnly:
            true
        case .youTube:
            soccer.slot?.wasUsed == false && !soccer.isWorkingWithYouTube
        }
    }

    private func matchSection() -> some View {
        Section {
            TextField("自チーム", text: $homeName)
            TextField("相手チーム", text: $awayName)
            Picker("前後半", selection: $halfMinutes) {
                ForEach(Array(stride(from: 10, through: 45, by: 5)), id: \.self) {
                    Text("\($0)分ハーフ")
                }
            }
            Picker("録画の画質", selection: $soccer.quality) {
                ForEach(SoccerQuality.allCases, id: \.self) {
                    Text($0.label)
                }
            }
        }
    }

    private func destinationSection() -> some View {
        Section {
            Picker("配信", selection: $soccer.destination) {
                Text("YouTube限定公開").tag(StreamDestination.youTube)
                Text("録画だけ").tag(StreamDestination.recordOnly)
            }
            if soccer.destination == .youTube {
                youTube()
            }
        } footer: {
            if soccer.destination == .youTube {
                Text("配信の前に、保護者・自チーム・相手チームの了承を確かめてください。URLを知っている人は誰でも見られます。")
            }
        }
    }

    @ViewBuilder
    private func youTube() -> some View {
        if youTubeClientNumber.isEmpty {
            Text("YouTubeの準備がまだです。今は「録画だけ」を選んでください。")
        } else if !stream.isYouTubeAuthorized() {
            Button("Googleにログイン") {
                model.youTubeSignIn(stream: stream)
            }
        } else if let slot = soccer.slot {
            if slot.wasUsed {
                Text("前の試合の配信が、YouTubeでまだ終わっていません。")
                Button("配信を終わらせる") {
                    model.finishYouTubeSlot()
                }
                Button("YouTubeアプリで終わらせた") {
                    model.forgetYouTubeSlot()
                }
            } else {
                ShareLink("URLを送る", item: youTubeWatchUrl(broadcastId: slot.broadcastId))
                Button("この枠を取り消す", role: .destructive) {
                    model.finishYouTubeSlot()
                }
                if soccer.youTubeMessage != nil {
                    Button("YouTubeアプリで消した") {
                        model.forgetYouTubeSlot()
                    }
                }
            }
        } else {
            Button("配信枠を作る") {
                model.createYouTubeSlot(title: youTubeSlotTitle(match: SoccerMatch(id: UUID(),
                                                                                   homeName: homeName,
                                                                                   awayName: awayName,
                                                                                   halfMinutes: halfMinutes,
                                                                                   createdAt: Date())))
            }
        }
        if soccer.isWorkingWithYouTube {
            Text("YouTubeとやり取りしています…")
        }
        if let message = soccer.youTubeMessage {
            Text(message)
                .foregroundStyle(.red)
        }
    }

    @ViewBuilder
    private func storage() -> some View {
        if let freeBytes = soccer.freeBytes {
            let hours = String(format: "%.1f", recordableHours(freeBytes: freeBytes, quality: soccer.quality))
            let isEnough = storageStatus(freeBytes: freeBytes,
                                         matchMinutes: halfMinutes * 2,
                                         quality: soccer.quality) == .ok
            Text("空き容量 \(freeBytes / 1_000_000_000)GB（約\(hours)時間分）\(isEnough ? "" : " 1試合分に足りません")")
                .foregroundStyle(isEnough ? Color.secondary : Color.red)
        }
    }
}
