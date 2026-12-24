import Foundation

struct YouTubeSlot: Codable, Equatable {
    let broadcastId: String
    let server: String
    let key: String
    var wasUsed = false
}

struct YouTubeStreamTarget {
    let id: String
    let server: String
    let key: String
}

struct YouTubeBroadcast {
    let id: String
    let isUnlisted: Bool
}

enum YouTubeSlotError: Error, Equatable {
    case notLoggedIn
    case noStreamKey
    case notUnlisted
    case network
}

protocol YouTubeSlotApi: Sendable {
    func firstStream() async throws -> YouTubeStreamTarget?
    func insert(title: String, unlisted: Bool, autoStop: Bool) async throws -> YouTubeBroadcast
    func bind(broadcastId: String, streamId: String) async throws
    func delete(broadcastId: String) async throws
    func complete(broadcastId: String) async throws
}

func youTubeWatchUrl(broadcastId: String) -> URL {
    URL(string: "https://youtu.be/")!.appendingPathComponent(broadcastId)
}

func youTubeSlotTitle(match: SoccerMatch) -> String {
    "\(match.homeName) 対 \(match.awayName)"
}

struct YouTubeSlotService {
    private let api: any YouTubeSlotApi

    init(api: any YouTubeSlotApi) {
        self.api = api
    }

    func create(title: String) async throws -> YouTubeSlot {
        guard let stream = try await call({ try await api.firstStream() }) else {
            throw YouTubeSlotError.noStreamKey
        }
        let broadcast = try await call { try await api.insert(title: title, unlisted: true, autoStop: false) }
        guard broadcast.isUnlisted else {
            try? await api.delete(broadcastId: broadcast.id)
            throw YouTubeSlotError.notUnlisted
        }
        do {
            try await call { try await api.bind(broadcastId: broadcast.id, streamId: stream.id) }
        } catch {
            try? await api.delete(broadcastId: broadcast.id)
            throw error
        }
        return YouTubeSlot(broadcastId: broadcast.id, server: stream.server, key: stream.key)
    }

    func finish(_ slot: YouTubeSlot) async throws {
        try await call {
            if slot.wasUsed {
                try await api.complete(broadcastId: slot.broadcastId)
            } else {
                try await api.delete(broadcastId: slot.broadcastId)
            }
        }
    }

    private func call<T>(_ request: () async throws -> T) async throws -> T {
        do {
            return try await request()
        } catch let error as YouTubeSlotError {
            throw error
        } catch {
            throw YouTubeSlotError.network
        }
    }
}
