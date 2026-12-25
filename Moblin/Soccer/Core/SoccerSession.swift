#if canImport(Combine)
import Combine
#endif
import Foundation

protocol ClipRequesting: AnyObject {
    func request(id: UUID, pressedAt: Double)
}

extension ClipRecorder: ClipRequesting {}

@MainActor
final class SoccerSession: ObservableObject {
    @Published private(set) var match: SoccerMatch?
    @Published private(set) var pendingCount = 0
    @Published private(set) var savedNoticeUntil: Date?
    @Published private(set) var failureMessage: String?
    var isRecordingWholeMatch = false
    var onMatchChanged: ((SoccerMatch) -> Void)?
    private let matches: MatchStore
    private let clips: ClipStore
    private let recorder: any ClipRequesting
    private let hostTime: () -> Double
    private let date: () -> Date

    init(matches: MatchStore,
         clips: ClipStore,
         recorder: any ClipRequesting,
         hostTime: @escaping () -> Double,
         date: @escaping () -> Date)
    {
        self.matches = matches
        self.clips = clips
        self.recorder = recorder
        self.hostTime = hostTime
        self.date = date
    }

    var unfinishedMatch: SoccerMatch? {
        matches.activeMatch
    }

    func start(homeName: String,
               awayName: String,
               homeColor: SoccerTeamColor = .blue,
               awayColor: SoccerTeamColor = .red,
               homeSide: SoccerSide = .left,
               halfMinutes: Int)
    {
        setMatch(SoccerMatch(id: UUID(),
                             homeName: homeName,
                             awayName: awayName,
                             homeColor: homeColor,
                             awayColor: awayColor,
                             homeSide: homeSide,
                             halfMinutes: halfMinutes,
                             createdAt: date()))
    }

    func resume(_ match: SoccerMatch) {
        setMatch(match)
    }

    func endMatch() {
        guard var match else {
            return
        }
        match.stopClock(at: date())
        setMatch(match)
        matches.finishActive()
        self.match = nil
    }

    func goal(_ team: SoccerTeam) {
        guard var match else {
            return
        }
        let id = UUID()
        match.addGoal(team, clipId: id)
        saveClip(id: id, kind: team == .home ? .homeGoal : .awayGoal, match: match)
        setMatch(match)
    }

    func nicePlay() {
        guard let match else {
            return
        }
        saveClip(id: UUID(), kind: .nicePlay, match: match)
    }

    func undo() {
        guard var match, let goal = match.undoLastGoal() else {
            return
        }
        clips.retitle(id: goal.clipId,
                      kind: .nicePlay,
                      homeScore: match.homeScore,
                      awayScore: match.awayScore)
        setMatch(match)
    }

    func toggleClock() {
        guard var match else {
            return
        }
        if match.isClockRunning {
            match.stopClock(at: date())
        } else {
            match.startClock(at: date())
        }
        setMatch(match)
    }

    func recordingStarted() {
        guard var match, !match.isClockRunning else {
            return
        }
        match.startClock(at: date())
        setMatch(match)
    }

    func beginSecondHalf(swapsSides: Bool = false) {
        guard var match else {
            return
        }
        match.beginSecondHalf(swapsSides: swapsSides)
        setMatch(match)
    }

    func clipFinished(id: UUID, trim: ClipTrim?) {
        if let trim {
            clips.markSaved(id: id, trim: trim)
            savedNoticeUntil = date() + 2
        } else {
            clips.markFailed(id: id)
            failureMessage = isRecordingWholeMatch
                ? "保存できませんでした。録画には残っています"
                : "保存できませんでした"
        }
        updatePendingCount()
    }

    func tick() {
        if let savedNoticeUntil, date() >= savedNoticeUntil {
            self.savedNoticeUntil = nil
        }
    }

    private func setMatch(_ match: SoccerMatch) {
        self.match = match
        matches.saveActive(match)
        onMatchChanged?(match)
    }

    private func saveClip(id: UUID, kind: ClipKind, match: SoccerMatch) {
        recorder.request(id: id, pressedAt: hostTime())
        failureMessage = nil
        clips.add(ClipEntry(id: id,
                            matchId: match.id,
                            createdAt: date(),
                            kind: kind,
                            homeScore: match.homeScore,
                            awayScore: match.awayScore,
                            period: match.period,
                            clockText: match.clockText(at: date()),
                            state: .pending,
                            trimStart: 0,
                            trimEnd: nil))
        updatePendingCount()
    }

    private func updatePendingCount() {
        pendingCount = clips.entries.count { $0.state == .pending }
    }
}
