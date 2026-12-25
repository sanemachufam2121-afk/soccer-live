import AppAuthCore
import Foundation

let youTubeIssuer = URL(string: "https://accounts.google.com")!
let youTubeClientNumber = "356815253081-27ouh6n5u39q4s2n5nr1oaujuq3qkj5r"
let youTubeClientId = "\(youTubeClientNumber).apps.googleusercontent.com"
let youTubeRedirectUri = URL(string: "com.googleusercontent.apps.\(youTubeClientNumber):/")!
let youTubeScopes = [
    "https://www.googleapis.com/auth/youtube",
]
private let youTubeAuthServer = "www.youtube.com"

func storeYouTubeAuthStateInKeychain(streamId: UUID, authState: String) {
    createKeychain(streamId: streamId.uuidString).store(value: authState)
}

func loadYouTubeAuthStateFromKeychain(streamId: UUID) -> String? {
    createKeychain(streamId: streamId.uuidString).load()
}

func removeYouTubeAuthStateInKeychain(streamId: UUID) {
    createKeychain(streamId: streamId.uuidString).remove()
}

func removeUnusedYouTubeAuthStatesInKeychain(usedStreamIds: [UUID]) {
    let usedStreamIds = Set(usedStreamIds.map(\.uuidString))
    for streamId in Keychain.loadStreamIds(server: youTubeAuthServer)
        where !usedStreamIds.contains(streamId)
    {
        createKeychain(streamId: streamId).remove()
    }
}

private func createKeychain(streamId: String) -> Keychain {
    Keychain(streamId: streamId, server: youTubeAuthServer, logPrefix: "youtube: auth")
}
