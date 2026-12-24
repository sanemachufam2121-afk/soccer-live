#if canImport(Combine)
import Combine
#endif
import Foundation

@MainActor
final class ClipStore: ObservableObject {
    let clipsDirectory: URL
    @Published private(set) var entries: [ClipEntry] = []
    private let file: JsonFile<[ClipEntry]>

    init(directory: URL) {
        clipsDirectory = directory.appendingPathComponent("NicePlays")
        file = JsonFile(url: directory.appendingPathComponent("clips.json"))
        try? FileManager.default.createDirectory(at: clipsDirectory, withIntermediateDirectories: true)
        entries = file.load() ?? []
        recoverPending()
    }

    func add(_ entry: ClipEntry) {
        entries.insert(entry, at: 0)
        file.save(entries)
    }

    func markSaved(id: UUID, trim: ClipTrim) {
        update(id: id) {
            $0.state = .saved
            $0.trimStart = trim.start
            $0.trimEnd = trim.end
        }
    }

    func markFailed(id: UUID) {
        update(id: id) {
            $0.state = .failed
        }
    }

    func retitle(id: UUID, kind: ClipKind, homeScore: Int, awayScore: Int) {
        update(id: id) {
            $0.kind = kind
            $0.homeScore = homeScore
            $0.awayScore = awayScore
        }
    }

    func delete(id: UUID) {
        try? FileManager.default.removeItem(at: url(id: id))
        entries.removeAll { $0.id == id }
        file.save(entries)
    }

    func url(id: UUID) -> URL {
        clipsDirectory.appendingPathComponent("\(id).mp4")
    }

    private func update(id: UUID, change: (inout ClipEntry) -> Void) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else {
            return
        }
        change(&entries[index])
        file.save(entries)
    }

    private func recoverPending() {
        for id in entries.filter({ $0.state == .pending }).map(\.id) {
            try? FileManager.default.removeItem(at: clipsDirectory.appendingPathComponent("\(id).tmp"))
            let isFinished = FileManager.default.fileExists(atPath: url(id: id).path)
            update(id: id) {
                $0.state = isFinished ? .saved : .failed
            }
        }
    }
}
