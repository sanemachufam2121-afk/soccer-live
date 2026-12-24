import Foundation
@testable import Moblin
import Testing

private let id = UUID()

private func started(initSegment: Data = Data([1])) -> ClipQueue {
    var queue = ClipQueue()
    _ = queue.beginRecording(initSegment: initSegment)
    return queue
}

private func feed(_ queue: inout ClipQueue, from: Double, to: Double) -> [ClipOutcome] {
    stride(from: from, to: to, by: 2).flatMap { start in
        queue.append(ClipSegment(data: Data([UInt8(start / 2)]), start: start, duration: 2))
    }
}

private extension [ClipOutcome] {
    var jobs: [ClipJob] {
        compactMap {
            if case let .write(job) = $0 {
                job
            } else {
                nil
            }
        }
    }

    var failedIds: [UUID] {
        compactMap {
            if case let .failed(id) = $0 {
                id
            } else {
                nil
            }
        }
    }
}

struct ClipQueueSuite {
    @Test
    func waitsForTheSegmentCoveringSevenSecondsAfter() throws {
        var queue = started()
        _ = feed(&queue, from: 100, to: 120)
        queue.enqueue(id: id, pressedAt: 120)
        #expect(feed(&queue, from: 120, to: 126).isEmpty)
        #expect(queue.pendingCount == 1)
        let job = try #require(feed(&queue, from: 126, to: 128).jobs.first)
        #expect(job.id == id)
        #expect(job.initSegment == Data([1]))
        #expect(job.segments.map(\.start) == [112, 114, 116, 118, 120, 122, 124, 126])
        #expect(job.trimStart == 1 && job.trimEnd == 15)
        #expect(queue.pendingCount == 0)
    }

    @Test
    func rapidPressesAllProduceJobs() {
        var queue = started()
        _ = feed(&queue, from: 100, to: 120)
        let ids = (0 ..< 5).map { _ in UUID() }
        for (index, id) in ids.enumerated() {
            queue.enqueue(id: id, pressedAt: 120 + Double(index) * 0.6)
        }
        #expect(feed(&queue, from: 120, to: 132).jobs.map(\.id) == ids)
        #expect(queue.pendingCount == 0)
    }

    @Test
    func pressRightAfterStartKeepsWhatExists() throws {
        var queue = started()
        queue.enqueue(id: id, pressedAt: 102)
        let job = try #require(feed(&queue, from: 100, to: 110).jobs.first)
        #expect(job.trimStart == 0 && job.trimEnd == 9)
    }

    @Test
    func stoppingEarlySavesUpToTheEnd() throws {
        var queue = started()
        _ = feed(&queue, from: 100, to: 120)
        queue.enqueue(id: id, pressedAt: 119)
        let job = try #require(queue.finishRecording().jobs.first)
        #expect(job.segments.last?.start == 118)
        #expect(job.trimStart == 0 && job.trimEnd == 8)
    }

    @Test
    func restartDoesNotMixRecordings() throws {
        var queue = started(initSegment: Data([1]))
        _ = feed(&queue, from: 100, to: 120)
        queue.enqueue(id: id, pressedAt: 119)
        let job = try #require(queue.beginRecording(initSegment: Data([2])).jobs.first)
        #expect(job.initSegment == Data([1]))
        #expect(job.segments.allSatisfy { $0.start < 120 })
        #expect(feed(&queue, from: 130, to: 140).isEmpty)
    }

    @Test
    func pressDuringARestartUsesTheNewRecording() throws {
        var queue = started(initSegment: Data([1]))
        _ = feed(&queue, from: 100, to: 120)
        #expect(queue.finishRecording().isEmpty)
        queue.enqueue(id: id, pressedAt: 129)
        #expect(queue.beginRecording(initSegment: Data([2])).isEmpty)
        let job = try #require(feed(&queue, from: 130, to: 138).jobs.first)
        #expect(job.initSegment == Data([2]))
        #expect(job.trimStart == 0 && job.trimEnd == 6)
    }

    @Test
    func timeoutSavesWhatExists() throws {
        var queue = started()
        _ = feed(&queue, from: 100, to: 120)
        queue.enqueue(id: id, pressedAt: 119)
        #expect(queue.expire(now: 140.9).isEmpty)
        let job = try #require(queue.expire(now: 141).jobs.first)
        #expect(job.trimEnd == 8)
        #expect(queue.pendingCount == 0)
    }

    @Test
    func timeoutWithoutAnyRecordingFails() {
        var queue = ClipQueue()
        queue.enqueue(id: id, pressedAt: 0)
        #expect(queue.expire(now: 21.9).isEmpty)
        #expect(queue.expire(now: 22).failedIds == [id])
        #expect(queue.pendingCount == 0)
    }

    @Test
    func gapInTheRecordingStillSavesTheEarlierPart() throws {
        var queue = started()
        _ = feed(&queue, from: 100, to: 120)
        queue.enqueue(id: id, pressedAt: 119)
        let job = try #require(feed(&queue, from: 150, to: 152).jobs.first)
        #expect(job.segments.last?.start == 118)
        #expect(job.trimEnd == 8)
    }

    @Test
    func oldSegmentsAreDropped() {
        var queue = started()
        _ = feed(&queue, from: 100, to: 200)
        #expect(queue.bufferedStart == 176)
    }
}
