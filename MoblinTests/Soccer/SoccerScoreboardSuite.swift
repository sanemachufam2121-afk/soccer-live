import Foundation
@testable import Moblin
import SwiftUI
import Testing

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

@MainActor
private func renderedSize(home: String) -> CGSize? {
    let scoreboard = SettingsWidgetScoreboard()
    scoreboard.generic.home = home
    scoreboard.generic.away = "B"
    scoreboard.generic.title = "前半"
    let view = SoccerScoreboardView(scoreboard: scoreboard, scale: 1)
    guard let image = ImageRenderer(content: view).cgImage else {
        return nil
    }
    return CGSize(width: image.width, height: image.height)
}

@MainActor
struct SoccerScoreboardSuite {
    @Test(arguments: [String(repeating: "蹴", count: 30), String(repeating: "⚽️", count: 20)])
    func longNamesKeepTheSameSize(name: String) throws {
        let longNameSize = try #require(renderedSize(home: name))
        let shortNameSize = try #require(renderedSize(home: "A"))
        #expect(longNameSize == shortNameSize)
    }

    @Test
    func scoreboardIsAddedOnceAtTheTopLeft() throws {
        let database = Database()
        let scene = SettingsScene(name: "Camera")
        let widget = ensureSoccerScoreboard(database: database, scene: scene)
        #expect(ensureSoccerScoreboard(database: database, scene: scene) === widget)
        #expect(database.widgets.filter { $0.type == .scoreboard }.count == 1)
        #expect(scene.widgets.count == 1)
        let layout = try #require(scene.widgets.first).layout
        #expect(layout.alignment == .topLeft && layout.x == 2 && layout.y == 3)
    }

    @Test
    func matchIsCopiedToTheScoreboard() {
        var match = SoccerMatch(id: UUID(),
                                homeName: "A",
                                awayName: "B",
                                homeColor: .yellow,
                                awayColor: .navy,
                                halfMinutes: 30,
                                createdAt: t0)
        match.addGoal(.home, clipId: UUID())
        match.addGoal(.home, clipId: UUID())
        match.addGoal(.away, clipId: UUID())
        match.beginSecondHalf()
        match.startClock(at: t0)
        let scoreboard = SettingsWidgetScoreboard()
        copySoccerMatch(match, to: scoreboard, now: t0 + 754)
        let generic = scoreboard.generic
        #expect(generic.home == "A" && generic.away == "B" && generic.title == "後半")
        #expect(generic.score.home == 2 && generic.score.away == 1)
        #expect(generic.clock.format() == "42:34")
        #expect(generic.clock.isStopped)
        #expect(scoreboard.primaryBackgroundColor == SoccerTeamColor.yellow.rgb)
        #expect(scoreboard.secondaryBackgroundColor == SoccerTeamColor.navy.rgb)
    }

    @Test
    func ownTeamOnTheRightIsShownOnTheRight() {
        var match = SoccerMatch(id: UUID(),
                                homeName: "A",
                                awayName: "B",
                                homeColor: .yellow,
                                awayColor: .navy,
                                homeSide: .right,
                                halfMinutes: 30,
                                createdAt: t0)
        match.addGoal(.home, clipId: UUID())
        let scoreboard = SettingsWidgetScoreboard()
        copySoccerMatch(match, to: scoreboard, now: t0)
        #expect(scoreboard.generic.home == "B" && scoreboard.generic.away == "A")
        #expect(scoreboard.generic.score.home == 0 && scoreboard.generic.score.away == 1)
        #expect(scoreboard.primaryBackgroundColor == SoccerTeamColor.navy.rgb)
        #expect(scoreboard.secondaryBackgroundColor == SoccerTeamColor.yellow.rgb)
    }

    @Test
    func matchStreamUsesTheAgreedQuality() {
        let stream = SettingsStream(name: "Soccer")
        #expect(applySoccerQuality(.uhd60, to: stream))
        #expect(stream.resolution == .r1920x1080 && stream.fps == 60 && stream.codec == .h264avc)
        #expect(stream.rtmp.adaptiveBitrateEnabled)
        #expect(stream.recording.overrideStream && stream.recording.resolution == .r3840x2160)
        #expect(stream.recording.videoCodec == .h265hevc && stream.recording.videoBitrate == 50_000_000)
        #expect(stream.replay.enabled)
        #expect(!applySoccerQuality(.uhd60, to: stream))
    }

    @Test
    func lowerQualityChangesOnlyResolutionFpsAndBitrate() {
        let stream = SettingsStream(name: "Soccer")
        _ = applySoccerQuality(.uhd60, to: stream)
        #expect(applySoccerQuality(.hd30, to: stream))
        #expect(stream.resolution == .r1920x1080 && stream.fps == 30)
        #expect(stream.recording.resolution == .r1920x1080 && stream.recording.fps == 30)
        #expect(stream.recording.videoBitrate == 12_000_000)
        #expect(stream.replay.enabled)
    }
}
