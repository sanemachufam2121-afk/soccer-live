@testable import Moblin
import Testing

struct RecorderWatchSuite {
    private func quiet(_ watch: inout RecorderWatch, seconds: Int, isRunning: Bool = true) -> Int {
        (0 ..< seconds).count { _ in watch.addSecond(segments: 0, isRunning: isRunning) }
    }

    @Test
    func pausesBetweenSegmentsAreNormal() {
        var watch = RecorderWatch()
        #expect(!watch.addSecond(segments: 1, isRunning: true))
        #expect(quiet(&watch, seconds: 9) == 0)
        #expect(!watch.isStalled)
        #expect(watch.isReliable)
    }

    @Test
    func stalledRecorderIsRestartedOnce() {
        var watch = RecorderWatch()
        _ = watch.addSecond(segments: 1, isRunning: true)
        #expect(quiet(&watch, seconds: 60) == 1)
        #expect(watch.isStalled)
        #expect(!watch.isReliable)
    }

    @Test
    func recorderThatNeverStartedIsReportedButNotRestarted() {
        var watch = RecorderWatch()
        #expect(quiet(&watch, seconds: 30) == 0)
        #expect(watch.isStalled)
    }

    @Test
    func recordingIsReliableAgainThirtySecondsAfterRecovery() {
        var watch = RecorderWatch()
        _ = watch.addSecond(segments: 1, isRunning: true)
        _ = quiet(&watch, seconds: 10)
        for _ in 0 ..< 29 {
            _ = watch.addSecond(segments: 1, isRunning: true)
        }
        #expect(!watch.isStalled)
        #expect(!watch.isReliable)
        _ = watch.addSecond(segments: 1, isRunning: true)
        #expect(watch.isReliable)
    }

    @Test
    func stoppedRecorderIsNotStalled() {
        var watch = RecorderWatch()
        #expect(quiet(&watch, seconds: 30, isRunning: false) == 0)
        #expect(!watch.isStalled)
    }
}