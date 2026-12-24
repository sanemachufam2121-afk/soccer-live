import Foundation

enum StreamDestination: String, Codable {
    case recordOnly
    case youTube
}

enum SoccerQuality: String, CaseIterable {
    case uhd60
    case uhd30
    case hd30

    var label: String {
        switch self {
        case .uhd60:
            "4K・60fps"
        case .uhd30:
            "4K・30fps"
        case .hd30:
            "フルHD・30fps"
        }
    }

    var fps: Int {
        self == .uhd60 ? 60 : 30
    }

    var recordingBitrate: UInt32 {
        switch self {
        case .uhd60:
            50_000_000
        case .uhd30:
            30_000_000
        case .hd30:
            12_000_000
        }
    }

    var lower: SoccerQuality? {
        switch self {
        case .uhd60:
            .uhd30
        case .uhd30:
            .hd30
        case .hd30:
            nil
        }
    }
}

enum StorageStatus: Equatable {
    case ok
    case lowForMatch
    case stopRecording
}

private let reservedBytes = 2_000_000_000.0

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

func storageStatus(freeBytes: Int64, matchMinutes: Int, quality: SoccerQuality) -> StorageStatus {
    if Double(freeBytes) < reservedBytes {
        return .stopRecording
    }
    let hours = recordableHours(freeBytes: freeBytes, quality: quality)
    return hours < Double(matchMinutes) / 60 ? .lowForMatch : .ok
}

func recordableHours(freeBytes: Int64, quality: SoccerQuality) -> Double {
    max(0, Double(freeBytes) - reservedBytes) / (Double(quality.recordingBitrate) / 8 * 3600)
}
