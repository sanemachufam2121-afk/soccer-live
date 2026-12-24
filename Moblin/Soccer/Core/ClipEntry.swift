import Foundation

enum ClipKind: String, Codable {
    case homeGoal
    case awayGoal
    case nicePlay

    var label: String {
        switch self {
        case .homeGoal:
            "自チーム得点"
        case .awayGoal:
            "相手得点"
        case .nicePlay:
            "ナイスプレー"
        }
    }
}

enum ClipState: String, Codable {
    case pending
    case saved
    case failed
}

struct ClipEntry: Codable, Equatable, Identifiable {
    let id: UUID
    let matchId: UUID
    let createdAt: Date
    var kind: ClipKind
    var homeScore: Int
    var awayScore: Int
    let period: MatchPeriod
    let clockText: String
    var state: ClipState
    var trimStart: Double
    var trimEnd: Double?

    var caption: String {
        "\(kind.label) \(homeScore)-\(awayScore) \(period.label) \(clockText)"
    }
}
