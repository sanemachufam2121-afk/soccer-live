import Foundation
@testable import Moblin
import Testing

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private func makeMatch(homeName: String = "", awayName: String = "") -> SoccerMatch {
    SoccerMatch(id: UUID(), homeName: homeName, awayName: awayName, halfMinutes: 30, createdAt: t0)
}

private func makeEntry(kind: ClipKind, home: Int, away: Int, period: MatchPeriod) -> ClipEntry {
    ClipEntry(id: UUID(),
              matchId: UUID(),
              createdAt: t0,
              kind: kind,
              homeScore: home,
              awayScore: away,
              period: period,
              clockText: "12:34",
              state: .pending,
              trimStart: 0,
              trimEnd: nil)
}

struct SoccerMatchSuite {
    @Test
    func blankNamesFallBack() {
        let match = makeMatch(homeName: "  ", awayName: "")
        #expect(match.homeName == "自チーム")
        #expect(match.awayName == "相手チーム")
    }

    @Test
    func namesAreTrimmed() {
        let match = makeMatch(homeName: " A中 ", awayName: "B中\n")
        #expect(match.homeName == "A中")
        #expect(match.awayName == "B中")
    }

    @Test
    func chosenColorsAndSideSurviveEncoding() throws {
        let match = SoccerMatch(id: UUID(),
                                homeName: "A",
                                awayName: "B",
                                homeColor: .yellow,
                                awayColor: .black,
                                homeSide: .right,
                                halfMinutes: 30,
                                createdAt: t0)
        let restored = try JSONDecoder().decode(SoccerMatch.self, from: JSONEncoder().encode(match))
        #expect(restored.homeColor == .yellow && restored.awayColor == .black)
        #expect(restored.homeSide == .right)
    }

    @Test
    func matchSavedBeforeColorsCanStillBeRead() throws {
        let json = """
        {"id":"E621E1F8-C36C-495A-93FC-0C247A3E6E5F","homeName":"A","awayName":"B","halfMinutes":30,
        "createdAt":0,"period":"second","goals":[],"elapsedBeforeStart":1800}
        """
        let match = try JSONDecoder().decode(SoccerMatch.self, from: Data(json.utf8))
        #expect(match.homeName == "A" && match.period == .second)
        #expect(match.homeColor == .blue && match.awayColor == .red)
        #expect(match.homeSide == .left)
    }

    @Test
    func lightColorsNeedDarkText() {
        let light = SoccerTeamColor.allCases.filter(\.needsDarkText)
        #expect(light == [.sky, .yellow, .orange, .pink, .white])
    }

    @Test
    func undoRemovesOnlyTheLastGoal() {
        var match = makeMatch()
        let clipId = UUID()
        match.addGoal(.home, clipId: UUID())
        match.addGoal(.away, clipId: clipId)
        #expect(match.homeScore == 1 && match.awayScore == 1)
        #expect(match.undoLastGoal() == SoccerGoal(team: .away, clipId: clipId))
        #expect(match.homeScore == 1 && match.awayScore == 0)
    }

    @Test
    func undoWithoutGoalsDoesNothing() {
        var match = makeMatch()
        #expect(match.undoLastGoal() == nil)
        #expect(match.homeScore == 0 && match.awayScore == 0)
    }

    @Test
    func stoppedClockKeepsItsTime() {
        var match = makeMatch()
        #expect(match.clockText(at: t0) == "0:00")
        match.startClock(at: t0)
        #expect(match.clockText(at: t0 + 754) == "12:34")
        match.stopClock(at: t0 + 754)
        #expect(match.clockText(at: t0 + 900) == "12:34")
    }

    @Test
    func clockContinuesPastTheHalf() {
        var match = makeMatch()
        match.startClock(at: t0)
        match.stopClock(at: t0 + 754)
        match.startClock(at: t0 + 1000)
        #expect(match.clockText(at: t0 + 1000 + 1106) == "31:00")
    }

    @Test
    func startingARunningClockDoesNotResetIt() {
        var match = makeMatch()
        match.startClock(at: t0)
        match.startClock(at: t0 + 60)
        #expect(match.clockText(at: t0 + 120) == "2:00")
    }

    @Test
    func clockNeverGoesNegative() {
        var match = makeMatch()
        match.startClock(at: t0)
        #expect(match.clockText(at: t0 - 100) == "0:00")
    }

    @Test
    func secondHalfStartsStoppedAtHalfLength() {
        var match = makeMatch()
        match.startClock(at: t0)
        match.beginSecondHalf()
        #expect(match.period == .second)
        #expect(!match.isClockRunning)
        #expect(match.clockText(at: t0 + 5000) == "30:00")
    }

    @Test
    func runningClockSurvivesEncoding() throws {
        var match = makeMatch()
        match.addGoal(.home, clipId: UUID())
        match.startClock(at: t0)
        let restored = try JSONDecoder().decode(SoccerMatch.self, from: JSONEncoder().encode(match))
        #expect(restored == match)
        #expect(restored.clockText(at: t0 + 60) == "1:00")
    }

    @Test
    func captionsDescribeTheClip() {
        #expect(makeEntry(kind: .homeGoal, home: 1, away: 0, period: .first).caption
            == "自チーム得点 1-0 前半 12:34")
        #expect(makeEntry(kind: .awayGoal, home: 1, away: 1, period: .second).caption
            == "相手得点 1-1 後半 12:34")
        #expect(makeEntry(kind: .nicePlay, home: 2, away: 1, period: .second).caption
            == "ナイスプレー 2-1 後半 12:34")
    }
}
