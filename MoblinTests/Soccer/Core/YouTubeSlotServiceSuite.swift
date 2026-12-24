import Foundation
@testable import Moblin
import Testing

private struct Offline: Error {}

private final class FakeYouTube: YouTubeSlotApi, @unchecked Sendable {
    var calls: [String] = []
    var stream: YouTubeStreamTarget? = YouTubeStreamTarget(id: "s1", server: "rtmps://a/live2", key: "k")
    var streamError: (any Error)?
    var isUnlisted = true
    var bindFails = false

    func firstStream() async throws -> YouTubeStreamTarget? {
        calls.append("stream")
        if let streamError {
            throw streamError
        }
        return stream
    }

    func insert(title: String, unlisted: Bool, autoStop: Bool) async throws -> YouTubeBroadcast {
        calls.append("insert \(title) unlisted=\(unlisted) autoStop=\(autoStop)")
        return YouTubeBroadcast(id: "b1", isUnlisted: isUnlisted)
    }

    func bind(broadcastId: String, streamId: String) async throws {
        calls.append("bind \(broadcastId) \(streamId)")
        if bindFails {
            throw Offline()
        }
    }

    func delete(broadcastId: String) async throws {
        calls.append("delete \(broadcastId)")
    }

    func complete(broadcastId: String) async throws {
        calls.append("complete \(broadcastId)")
    }
}

struct YouTubeSlotServiceSuite {
    private let api = FakeYouTube()
    private let slot = YouTubeSlot(broadcastId: "b1", server: "rtmps://a/live2", key: "k")

    @Test
    func createsUnlistedSlotWithoutAutoStop() async throws {
        let created = try await YouTubeSlotService(api: api).create(title: "A 対 B")
        #expect(created == slot)
        #expect(api.calls == ["stream", "insert A 対 B unlisted=true autoStop=false", "bind b1 s1"])
    }

    @Test
    func refusesSlotThatIsNotUnlisted() async {
        api.isUnlisted = false
        await #expect(throws: YouTubeSlotError.notUnlisted) {
            try await YouTubeSlotService(api: api).create(title: "A")
        }
        #expect(api.calls.last == "delete b1")
    }

    @Test
    func missingStreamKeyFails() async {
        api.stream = nil
        await #expect(throws: YouTubeSlotError.noStreamKey) {
            try await YouTubeSlotService(api: api).create(title: "A")
        }
        #expect(api.calls == ["stream"])
    }

    @Test
    func bindFailureDeletesSlot() async {
        api.bindFails = true
        await #expect(throws: YouTubeSlotError.network) {
            try await YouTubeSlotService(api: api).create(title: "A")
        }
        #expect(api.calls.last == "delete b1")
    }

    @Test
    func missingLoginIsReportedAsIs() async {
        api.streamError = YouTubeSlotError.notLoggedIn
        await #expect(throws: YouTubeSlotError.notLoggedIn) {
            try await YouTubeSlotService(api: api).create(title: "A")
        }
    }

    @Test
    func finishCompletesUsedBroadcast() async throws {
        var used = slot
        used.wasUsed = true
        try await YouTubeSlotService(api: api).finish(used)
        #expect(api.calls == ["complete b1"])
    }

    @Test
    func finishDeletesBroadcastThatNeverWentLive() async throws {
        try await YouTubeSlotService(api: api).finish(slot)
        #expect(api.calls == ["delete b1"])
    }

    @Test
    func watchUrlAndTitle() {
        let match = SoccerMatch(id: UUID(), homeName: "", awayName: "", halfMinutes: 30, createdAt: Date())
        #expect(youTubeWatchUrl(broadcastId: "abc123").absoluteString == "https://youtu.be/abc123")
        #expect(youTubeSlotTitle(match: match) == "自チーム 対 相手チーム")
    }
}

@MainActor
struct SlotStorageSuite {
    @Test
    func slotIsKeptUntilItIsFinished() {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: directory)
        }
        let slot = YouTubeSlot(broadcastId: "b1", server: "rtmps://a/live2", key: "k")
        let store = MatchStore(directory: directory)
        store.saveSlot(slot)
        store.finishActive()
        #expect(MatchStore(directory: directory).slot == slot)
        store.saveSlot(nil)
        #expect(MatchStore(directory: directory).slot == nil)
    }
}
