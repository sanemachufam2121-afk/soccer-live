import Foundation

@MainActor
final class MatchStore {
    private struct Contents: Codable {
        var matches: [SoccerMatch] = []
        var activeId: UUID?
        var slot: YouTubeSlot?
    }

    private let file: JsonFile<Contents>
    private var contents: Contents

    var matches: [SoccerMatch] {
        contents.matches
    }

    var activeMatch: SoccerMatch? {
        contents.matches.first { $0.id == contents.activeId }
    }

    var slot: YouTubeSlot? {
        contents.slot
    }

    init(directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        file = JsonFile(url: directory.appendingPathComponent("matches.json"))
        contents = file.load() ?? Contents()
    }

    func saveActive(_ match: SoccerMatch) {
        if let index = contents.matches.firstIndex(where: { $0.id == match.id }) {
            contents.matches[index] = match
        } else {
            contents.matches.insert(match, at: 0)
        }
        contents.activeId = match.id
        file.save(contents)
    }

    func finishActive() {
        contents.activeId = nil
        file.save(contents)
    }

    func saveSlot(_ slot: YouTubeSlot?) {
        contents.slot = slot
        file.save(contents)
    }
}
