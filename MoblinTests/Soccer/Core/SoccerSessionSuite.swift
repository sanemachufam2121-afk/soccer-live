import Foundation
@testable import Moblin
import Testing

private final class RecordingRequests: ClipRequesting {
    var requests: [(id: UUID, pressedAt: Double)] = []

    func request(id: UUID, pressedAt: Double) {
        requests.append((id, pressedAt))
    }
}

@MainActor
private final class Fixture {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let recorder = RecordingRequests()
    let clips: ClipStore
    let matches: MatchStore
    var now = Date(timeIntervalSince1970: 1_800_000_000)
    lazy var session = SoccerSession(matches: matches,
                                     clips: clips,
                                     recorder: recorder,
                                     hostTime: { 500 },
                                     date: { self.now })

    init(startMatch: Bool = true) {
        clips = ClipStore(directory: directory)
        matches = MatchStore(directory: directory)
        if startMatch {
            session.start(homeName: "A", awayName: "B", halfMinutes: 30)
        }
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }
}

@MainActor
struct SoccerSessionSuite {
    private let fixture = Fixture()

    private var session: SoccerSession {
        fixture.session
    }

    private var clips: ClipStore {
        fixture.clips
    }

    @Test
    func goalUpdatesScoreImmediatelyAndRequestsClip() {
        session.goal(.home)
        #expect(session.match?.homeScore == 1)
        #expect(fixture.recorder.requests.map(\.id) == [clips.entries[0].id])
        #expect(fixture.recorder.requests.map(\.pressedAt) == [500])
        #expect(clips.entries[0].caption == "自チーム得点 1-0 前半 0:00")
        #expect(session.pendingCount == 1)
    }

    @Test
    func nicePlayDoesNotChangeScore() {
        session.nicePlay()
        #expect(session.match?.homeScore == 0 && session.match?.awayScore == 0)
        #expect(clips.entries[0].kind == .nicePlay)
    }

    @Test
    func undoWhilePendingKeepsClipAsNicePlay() {
        session.goal(.home)
        let id = clips.entries[0].id
        session.undo()
        session.clipFinished(id: id, trim: ClipTrim(start: 1, end: 15))
        #expect(session.match?.homeScore == 0)
        #expect(clips.entries[0].caption == "ナイスプレー 0-0 前半 0:00")
        #expect(clips.entries[0].state == .saved)
    }

    @Test
    func undoWithoutGoalChangesNothing() {
        session.nicePlay()
        session.undo()
        #expect(clips.entries[0].caption == "ナイスプレー 0-0 前半 0:00")
    }

    @Test
    func savedNoticeLastsTwoSeconds() {
        session.nicePlay()
        session.clipFinished(id: clips.entries[0].id, trim: ClipTrim(start: 0, end: 14))
        #expect(session.savedNoticeUntil == fixture.now + 2)
        #expect(session.pendingCount == 0)
        fixture.now += 2
        session.tick()
        #expect(session.savedNoticeUntil == nil)
    }

    @Test(arguments: [(true, "保存できませんでした。録画には残っています"), (false, "保存できませんでした")])
    func failureMessageDependsOnRecording(isRecording: Bool, message: String) {
        session.isRecordingWholeMatch = isRecording
        session.nicePlay()
        session.clipFinished(id: clips.entries[0].id, trim: nil)
        #expect(session.failureMessage == message)
        #expect(clips.entries[0].state == .failed)
    }

    @Test
    func nextPressClearsTheFailureMessage() {
        session.nicePlay()
        session.clipFinished(id: clips.entries[0].id, trim: nil)
        session.nicePlay()
        #expect(session.failureMessage == nil)
    }

    @Test
    func buttonsDoNothingWithoutMatch() {
        let fixture = Fixture(startMatch: false)
        fixture.session.goal(.home)
        fixture.session.nicePlay()
        #expect(fixture.clips.entries.isEmpty)
        #expect(fixture.recorder.requests.isEmpty)
    }

    @Test
    func clockTogglesAndSecondHalfStartsAtTheHalfLength() {
        session.toggleClock()
        fixture.now += 65
        #expect(session.match?.clockText(at: fixture.now) == "1:05")
        session.toggleClock()
        fixture.now += 60
        #expect(session.match?.clockText(at: fixture.now) == "1:05")
        session.beginSecondHalf()
        #expect(session.match?.clockText(at: fixture.now) == "30:00")
        #expect(session.match?.isClockRunning == false)
    }

    @Test
    func matchStartsWithTheChosenColors() {
        session.start(homeName: "A", awayName: "B", homeColor: .green, awayColor: .white, halfMinutes: 30)
        #expect(session.match?.homeColor == .green && session.match?.awayColor == .white)
    }

    @Test(arguments: [(false, SoccerSide.right), (true, SoccerSide.left)])
    func secondHalfSwapsSidesOnlyWhenAsked(swapsSides: Bool, side: SoccerSide) {
        session.start(homeName: "A", awayName: "B", homeSide: .right, halfMinutes: 30)
        #expect(session.match?.homeSide == .right)
        session.beginSecondHalf(swapsSides: swapsSides)
        #expect(session.match?.homeSide == side)
        #expect(session.match?.period == .second)
    }

    @Test
    func clockStartsWithTheRecording() {
        session.recordingStarted()
        #expect(session.match?.isClockRunning == true)
        fixture.now += 65
        #expect(session.match?.clockText(at: fixture.now) == "1:05")
    }

    @Test
    func recordingAgainKeepsARunningClock() {
        session.recordingStarted()
        fixture.now += 65
        session.recordingStarted()
        fixture.now += 5
        #expect(session.match?.isClockRunning == true)
        #expect(session.match?.clockText(at: fixture.now) == "1:10")
    }

    @Test
    func recordingInTheSecondHalfStartsTheClockAtTheHalfLength() {
        session.beginSecondHalf()
        session.recordingStarted()
        fixture.now += 65
        #expect(session.match?.clockText(at: fixture.now) == "31:05")
    }

    @Test
    func everyChangeIsReportedAndSaved() {
        var reported: [Int] = []
        session.onMatchChanged = { reported.append($0.homeScore) }
        session.goal(.home)
        session.goal(.home)
        session.undo()
        #expect(reported == [1, 2, 1])
        #expect(MatchStore(directory: fixture.directory).activeMatch == session.match)
    }

    @Test
    func unfinishedMatchCanBeResumed() throws {
        session.goal(.away)
        let restarted = SoccerSession(matches: MatchStore(directory: fixture.directory),
                                      clips: clips,
                                      recorder: fixture.recorder,
                                      hostTime: { 500 },
                                      date: { fixture.now })
        #expect(restarted.match == nil)
        try restarted.resume(#require(restarted.unfinishedMatch))
        #expect(restarted.match?.awayScore == 1)
    }

    @Test
    func endedMatchStillReceivesItsLastClip() {
        session.nicePlay()
        session.endMatch()
        #expect(session.match == nil)
        #expect(session.unfinishedMatch == nil)
        session.clipFinished(id: clips.entries[0].id, trim: ClipTrim(start: 0, end: 9))
        #expect(clips.entries[0].state == .saved)
        #expect(session.pendingCount == 0)
    }
}
