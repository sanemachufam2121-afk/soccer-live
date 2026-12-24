import Foundation

enum StreamDestination: String, Codable {
    case recordOnly
    case youTube
}

enum StorageStatus: Equatable {
    case ok
    case lowForMatch
    case stopRecording
}

private let reservedBytes = 2_000_000_000.0
private let recordingBytesPerHour = 22_500_000_000.0

func makeStreamUrl(server: String, key: String) -> String? {
    var server = server.trimmingCharacters(in: .whitespacesAndNewlines)
    let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
    guard server.hasPrefix("rtmp://") || server.hasPrefix("rtmps://"), !key.isEmpty else {
        return nil
    }
    while server.hasSuffix("/") {
        server.removeLast()
    }
    return "\(server)/\(key)"
}

func storageStatus(freeBytes: Int64, matchMinutes: Int) -> StorageStatus {
    if Double(freeBytes) < reservedBytes {
        return .stopRecording
    }
    return recordableHours(freeBytes: freeBytes) < Double(matchMinutes) / 60 ? .lowForMatch : .ok
}

func recordableHours(freeBytes: Int64) -> Double {
    max(0, Double(freeBytes) - reservedBytes) / recordingBytesPerHour
}
