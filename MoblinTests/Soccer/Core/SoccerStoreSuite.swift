import Foundation
@testable import Moblin
import Testing

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private final class StoreDirectory {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    deinit {
        try? FileManager.default.removeItem(at: url)
    }
}

private func makeEntry(_ clock: String = "1:00") -> ClipEntry {
    ClipEntry(id: UUID(),
              matchId: UUID(),
              createdAt: t0,
              kind: .homeGoal,
              homeScore: 1,
              awayScore: 0,
              period: .first,
              clockText: clock,
              state: .pending,
              trimStart: 0,
              trimEnd: nil)
}

private func makeMatch() -> SoccerMatch {
    SoccerMatch(id: UUID(), homeName: "A", awayName: "B", halfMinutes: 30, createdAt: t0)
}

@MainActor
struct ClipStoreSuite {
    private let directory = StoreDirectory()

    @Test
    func newestClipComesFirst() {
        let store = ClipStore(directory: directory.url)
        store.add(makeEntry("1:00"))
        store.add(makeEntry("2:00"))
        #expect(store.entries.map(\.clockText) == ["2:00", "1:00"])
    }

    @Test
    func savedClipSurvivesReload() throws {
        let store = ClipStore(directory: directory.url)
        let entry = makeEntry()
        store.add(entry)
        try Data("video".utf8).write(to: store.url(id: entry.id))
        store.markSaved(id: entry.id, trim: ClipTrim(start: 1, end: 15))
        let reloaded = try #require(ClipStore(directory: directory.url).entries.first)
        #expect(reloaded.state == .saved)
        #expect(reloaded.trimStart == 1 && reloaded.trimEnd == 15)
    }

    @Test
    func pendingClipWithFinishedFileIsRecovered() throws {
        let store = ClipStore(directory: directory.url)
        let entry = makeEntry()
        store.add(entry)
        try Data("video".utf8).write(to: store.url(id: entry.id))
        let reloaded = try #require(ClipStore(directory: directory.url).entries.first)
        #expect(reloaded.state == .saved)
        #expect(reloaded.trimStart == 0 && reloaded.trimEnd == nil)
    }

    @Test
    func pendingClipWithoutFileFailsAndItsTemporaryFileIsRemoved() throws {
        let store = ClipStore(directory: directory.url)
        let entry = makeEntry()
        store.add(entry)
        let temporary = store.clipsDirectory.appendingPathComponent("\(entry.id).tmp")
        try Data("half".utf8).write(to: temporary)
        #expect(ClipStore(directory: directory.url).entries.first?.state == .failed)
        #expect(!FileManager.default.fileExists(atPath: temporary.path))
    }

    @Test
    func unknownVideoIsNeverDeleted() throws {
        let store = ClipStore(directory: directory.url)
        let unknown = store.url(id: UUID())
        try Data("video".utf8).write(to: unknown)
        _ = ClipStore(directory: directory.url)
        #expect(FileManager.default.fileExists(atPath: unknown.path))
    }

    @Test
    func unreadableListIsKeptAside() throws {
        _ = ClipStore(directory: directory.url)
        let list = directory.url.appendingPathComponent("clips.json")
        try Data("broken".utf8).write(to: list)
        let store = ClipStore(directory: directory.url)
        #expect(store.entries.isEmpty)
        store.add(makeEntry())
        let kept = directory.url.appendingPathComponent("clips.json.broken")
        #expect(try Data(contentsOf: kept) == Data("broken".utf8))
    }

    @Test
    func retitleChangesKindAndScore() {
        let store = ClipStore(directory: directory.url)
        let entry = makeEntry()
        store.add(entry)
        store.retitle(id: entry.id, kind: .nicePlay, homeScore: 0, awayScore: 0)
        #expect(ClipStore(directory: directory.url).entries.first?.caption == "ナイスプレー 0-0 前半 1:00")
    }

    @Test
    func deleteRemovesTheVideoAndTheEntry() throws {
        let store = ClipStore(directory: directory.url)
        let entry = makeEntry()
        store.add(entry)
        try Data("video".utf8).write(to: store.url(id: entry.id))
        store.delete(id: entry.id)
        #expect(store.entries.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: store.url(id: entry.id).path))
        #expect(ClipStore(directory: directory.url).entries.isEmpty)
    }
}

@MainActor
struct MatchStoreSuite {
    private let directory = StoreDirectory()

    @Test
    func unfinishedMatchSurvivesReload() throws {
        let store = MatchStore(directory: directory.url)
        var match = makeMatch()
        match.addGoal(.home, clipId: UUID())
        match.startClock(at: t0)
        store.saveActive(match)
        let restored = try #require(MatchStore(directory: directory.url).activeMatch)
        #expect(restored == match)
        #expect(restored.clockText(at: t0 + 90) == "1:30")
    }

    @Test
    func finishedMatchIsKeptButNotActive() {
        let store = MatchStore(directory: directory.url)
        let match = makeMatch()
        store.saveActive(match)
        store.finishActive()
        let reloaded = MatchStore(directory: directory.url)
        #expect(reloaded.activeMatch == nil)
        #expect(reloaded.matches == [match])
    }

    @Test
    func savingTheSameMatchReplacesIt() {
        let store = MatchStore(directory: directory.url)
        var match = makeMatch()
        store.saveActive(match)
        match.addGoal(.away, clipId: UUID())
        store.saveActive(match)
        #expect(store.matches == [match])
    }
}
