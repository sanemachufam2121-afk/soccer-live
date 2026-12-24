import Foundation

@MainActor
final class MoblinYouTubeSlotApi: YouTubeSlotApi {
    private let model: Model
    private let stream: SettingsStream

    init(model: Model, stream: SettingsStream) {
        self.model = model
        self.stream = stream
    }

    func firstStream() async throws -> YouTubeStreamTarget? {
        let api = try await getApi()
        let response = await receive {
            api.listLiveStreams(onCompleted: $0)
        }
        return try unwrap(response).items.first.map {
            YouTubeStreamTarget(id: $0.id,
                                server: $0.cdn.ingestionInfo.ingestionAddress,
                                key: $0.cdn.ingestionInfo.streamName)
        }
    }

    func insert(title: String, unlisted: Bool, autoStop: Bool) async throws -> YouTubeBroadcast {
        let api = try await getApi()
        let response = await receive {
            api.insertLiveBroadcast(title: title,
                                    visibility: unlisted ? .unlisted : .private,
                                    autoStop: autoStop,
                                    onCompleted: $0)
        }
        let broadcast = try unwrap(response)
        return YouTubeBroadcast(id: broadcast.id, isUnlisted: broadcast.status.visibility() == .unlisted)
    }

    func bind(broadcastId: String, streamId: String) async throws {
        let api = try await getApi()
        try check(await withCheckedContinuation { continuation in
            api.bindLiveBroadcast(boardcastId: broadcastId, streamId: streamId) {
                continuation.resume(returning: $0)
            }
        })
    }

    func delete(broadcastId: String) async throws {
        let api = try await getApi()
        let response = await receive {
            api.deleteLiveBroadcast(id: broadcastId, onCompleted: $0)
        }
        try unwrap(response)
    }

    func complete(broadcastId: String) async throws {
        let api = try await getApi()
        try check(await withCheckedContinuation { continuation in
            api.transitionLiveBroadcast(id: broadcastId, status: "complete") {
                continuation.resume(returning: $0)
            }
        })
    }

    private func getApi() async throws -> YouTubeApi {
        let api = await withCheckedContinuation { continuation in
            model.getYouTubeApi(stream: stream) {
                continuation.resume(returning: $0)
            }
        }
        guard let api else {
            throw stream.isYouTubeAuthorized() ? YouTubeSlotError.network : YouTubeSlotError.notLoggedIn
        }
        return api
    }

    private func receive<T>(_ request: (@escaping (NetworkResponse<T>) -> Void) -> Void) async
        -> NetworkResponse<T>
    {
        await withCheckedContinuation { continuation in
            request {
                nonisolated(unsafe) let response = $0
                continuation.resume(returning: response)
            }
        }
    }

    private func unwrap<T>(_ response: NetworkResponse<T>) throws -> T {
        switch response {
        case let .success(value):
            return value
        case .authError:
            throw YouTubeSlotError.notLoggedIn
        case .error:
            throw YouTubeSlotError.network
        }
    }

    private func check(_ succeeded: Bool) throws {
        if !succeeded {
            throw YouTubeSlotError.network
        }
    }
}
