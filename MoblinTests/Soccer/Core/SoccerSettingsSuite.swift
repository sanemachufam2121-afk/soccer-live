import Foundation
@testable import Moblin
import Testing

struct SoccerSettingsSuite {
    @Test
    func serverAndKeyAreJoined() {
        #expect(makeStreamUrl(server: "rtmps://a.example/live2/", key: " abcd ") ==
            "rtmps://a.example/live2/abcd")
        #expect(makeStreamUrl(server: " rtmp://a.example/live\n", key: "abcd") ==
            "rtmp://a.example/live/abcd")
    }

    @Test(arguments: [("https://a.example", "abcd"), ("rtmp://a.example/live", " "), ("", "abcd")])
    func unusableServerOrKeyIsRefused(server: String, key: String) {
        #expect(makeStreamUrl(server: server, key: key) == nil)
    }

    @Test(arguments: [
        (Int64(1_999_999_999), StorageStatus.stopRecording),
        (Int64(20_000_000_000), StorageStatus.lowForMatch),
        (Int64(128_000_000_000), StorageStatus.ok),
    ])
    func storageStatusForOneHour(freeBytes: Int64, status: StorageStatus) {
        #expect(storageStatus(freeBytes: freeBytes, matchMinutes: 60, quality: .uhd60) == status)
    }

    @Test
    func lowerQualityNeedsLessStorage() {
        #expect(storageStatus(freeBytes: 20_000_000_000, matchMinutes: 60, quality: .uhd30) == .ok)
        #expect(storageStatus(freeBytes: 1_999_999_999, matchMinutes: 60, quality: .hd30) == .stopRecording)
    }

    @Test
    func recordableHoursNeverGoesBelowZero() {
        #expect(Int(recordableHours(freeBytes: 128_000_000_000, quality: .uhd60)) == 5)
        #expect(recordableHours(freeBytes: 1_000_000_000, quality: .uhd60) == 0)
    }

    @Test
    func qualityIsLoweredOneStepAtATime() {
        #expect(SoccerQuality.uhd60.lower == .uhd30)
        #expect(SoccerQuality.uhd30.lower == .hd30)
        #expect(SoccerQuality.hd30.lower == nil)
    }

    @Test
    func frameAveragesAreSeparated() {
        var meter = FrameMeter()
        #expect(meter.idleAverage == nil && meter.savingAverage == nil)
        meter.addSecond(frames: 60, isSaving: false)
        meter.addSecond(frames: 60, isSaving: false)
        meter.addSecond(frames: 59, isSaving: true)
        meter.addSecond(frames: 57, isSaving: true)
        #expect(meter.idleAverage == 60)
        #expect(meter.savingAverage == 58)
    }
}
