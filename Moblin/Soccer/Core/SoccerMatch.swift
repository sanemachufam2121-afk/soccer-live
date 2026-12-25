import Foundation

enum SoccerTeam: String, Codable {
    case home
    case away
}

enum SoccerSide: String, Codable, CaseIterable {
    case left
    case right

    var label: String {
        switch self {
        case .left:
            "左"
        case .right:
            "右"
        }
    }

    var opposite: SoccerSide {
        self == .left ? .right : .left
    }
}

enum MatchPeriod: String, Codable {
    case first
    case second

    var label: String {
        switch self {
        case .first:
            "前半"
        case .second:
            "後半"
        }
    }
}

struct SoccerGoal: Codable, Equatable {
    let team: SoccerTeam
    let clipId: UUID
}

struct SoccerMatch: Codable, Equatable, Identifiable {
    let id: UUID
    let homeName: String
    let awayName: String
    private let chosenHomeColor: SoccerTeamColor?
    private let chosenAwayColor: SoccerTeamColor?
    private var currentHomeSide: SoccerSide?
    let halfMinutes: Int
    let createdAt: Date
    private(set) var period: MatchPeriod = .first
    private var goals: [SoccerGoal] = []
    private var elapsedBeforeStart: TimeInterval = 0
    private var clockStartedAt: Date?

    init(id: UUID,
         homeName: String,
         awayName: String,
         homeColor: SoccerTeamColor = .blue,
         awayColor: SoccerTeamColor = .red,
         homeSide: SoccerSide = .left,
         halfMinutes: Int,
         createdAt: Date)
    {
        self.id = id
        self.homeName = Self.cleanName(homeName, fallback: "自チーム")
        self.awayName = Self.cleanName(awayName, fallback: "相手チーム")
        chosenHomeColor = homeColor
        chosenAwayColor = awayColor
        currentHomeSide = homeSide
        self.halfMinutes = halfMinutes
        self.createdAt = createdAt
    }

    var homeColor: SoccerTeamColor {
        chosenHomeColor ?? .blue
    }

    var awayColor: SoccerTeamColor {
        chosenAwayColor ?? .red
    }

    var homeSide: SoccerSide {
        currentHomeSide ?? .left
    }

    var homeScore: Int {
        score(.home)
    }

    var awayScore: Int {
        score(.away)
    }

    var isClockRunning: Bool {
        clockStartedAt != nil
    }

    mutating func addGoal(_ team: SoccerTeam, clipId: UUID) {
        goals.append(SoccerGoal(team: team, clipId: clipId))
    }

    mutating func undoLastGoal() -> SoccerGoal? {
        goals.popLast()
    }

    mutating func startClock(at date: Date) {
        guard clockStartedAt == nil else {
            return
        }
        clockStartedAt = date
    }

    mutating func stopClock(at date: Date) {
        elapsedBeforeStart = elapsed(at: date)
        clockStartedAt = nil
    }

    mutating func beginSecondHalf(swapsSides: Bool = false) {
        if swapsSides {
            currentHomeSide = homeSide.opposite
        }
        period = .second
        elapsedBeforeStart = TimeInterval(halfMinutes * 60)
        clockStartedAt = nil
    }

    func clockText(at date: Date) -> String {
        let seconds = elapsedSeconds(at: date)
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    func elapsedSeconds(at date: Date) -> Int {
        Int(elapsed(at: date))
    }

    private func elapsed(at date: Date) -> TimeInterval {
        guard let clockStartedAt else {
            return elapsedBeforeStart
        }
        return elapsedBeforeStart + max(0, date.timeIntervalSince(clockStartedAt))
    }

    private func score(_ team: SoccerTeam) -> Int {
        goals.count { $0.team == team }
    }

    private static func cleanName(_ name: String, fallback: String) -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? fallback : name
    }
}
