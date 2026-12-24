@testable import Moblin
import Testing

struct RecorderWatchSuite {
    private func quiet(_ watch: inout RecorderWatch, seconds: Int, isRunning: Bool = true) -> Int {
        (0 ..< seconds).count { _ in watch.addSecond(segments: 0, isRunning: isRunning) }
    }

    private func write(_ watch: inout RecorderWatch, seconds: Int = 1) -> Int {
        (0 ..< seconds).count { _ in watch.addSecond(segments: 1, isRunning: true) }
    }

    @Test
    func pausesBetweenSegmentsAreNormal() {
        var watch = RecorderWatch()
        #expect(write(&watch) == 0)
        #expect(quiet(&watch, seconds: 9) == 0)
        #expect(!watch.isStalled)
        #expect(watch.isReliable)
    }

    @Test
    func stalledRecorderIsRestartedOnce() {
        var watch = RecorderWatch()
        _ = write(&watch)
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
        _ = write(&watch)
        _ = quiet(&watch, seconds: 10)
        _ = write(&watch, seconds: 29)
        #expect(!watch.isStalled)
        #expect(!watch.isReliable)
        _ = write(&watch)
        #expect(watch.isReliable)
    }

    @Test
    func stoppedRecorderIsNotStalled() {
        var watch = RecorderWatch()
        #expect(quiet(&watch, seconds: 30, isRunning: false) == 0)
        #expect(!watch.isStalled)
    }
}