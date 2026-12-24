import Foundation

// All times are host clock seconds.
struct ClipSegment {
    let data: Data
    let start: Double
    let duration: Double

    var end: Double {
        start + duration
    }
}

struct ClipJob {
    let id: UUID
    let initSegment: Data
    let segments: [ClipSegment]
    // Relative to the start of the first segment.
    let trimStart: Double
    let trimEnd: Double
}

enum ClipOutcome {
    case write(ClipJob)
    case failed(UUID)
}

struct ClipQueue {
    static let before = 7.0
    static let after = 7.0
    static let retention = 24.0
    static let timeout = 15.0

    private struct Request {
        let id: UUID
        let pressedAt: Double

        var start: Double {
            pressedAt - ClipQueue.before
        }

        var end: Double {
            pressedAt + ClipQueue.after
        }
    }

    private var requests: [Request] = []
    private var initSegment: Data?
    private var segments: [ClipSegment] = []

    var pendingCount: Int {
        requests.count
    }

    var bufferedStart: Double? {
        segments.first?.start
    }

    mutating func enqueue(id: UUID, pressedAt: Double) {
        requests.append(Request(id: id, pressedAt: pressedAt))
    }

    mutating func beginRecording(initSegment: Data) -> [ClipOutcome] {
        let outcomes = finishRecording()
        self.initSegment = initSegment
        return outcomes
    }

    mutating func append(_ segment: ClipSegment) -> [ClipOutcome] {
        segments.append(segment)
        let outcomes = resolve { $0.end <= segment.end }
        segments.removeAll { $0.end <= segment.end - Self.retention }
        return outcomes
    }

    // Requests without any recorded data are kept, as the next recording may contain them.
    mutating func finishRecording() -> [ClipOutcome] {
        let outcomes = resolve { makeJob($0) != nil }
        segments.removeAll()
        initSegment = nil
        return outcomes
    }

    mutating func expire(now: Double) -> [ClipOutcome] {
        resolve { now >= $0.end + Self.timeout }
    }

    private mutating func resolve(_ isDone: (Request) -> Bool) -> [ClipOutcome] {
        let done = requests.filter(isDone)
        requests.removeAll { request in done.contains { $0.id == request.id } }
        return done.map { request in
            if let job = makeJob(request) {
                .write(job)
            } else {
                .failed(request.id)
            }
        }
    }

    private func makeJob(_ request: Request) -> ClipJob? {
        let selected = segments.filter { $0.end > request.start && $0.start < request.end }
        guard let initSegment, let first = selected.first, let last = selected.last else {
            return nil
        }
        return ClipJob(id: request.id,
                       initSegment: initSegment,
                       segments: selected,
                       trimStart: max(0, request.start - first.start),
                       trimEnd: min(request.end, last.end) - first.start)
    }
}
