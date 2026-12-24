import Foundation

struct ClipTrim: Equatable {
    let start: Double
    let end: Double
}

final class ClipRecorder: @unchecked Sendable {
    private let directory: URL
    private let onResult: @Sendable (UUID, ClipTrim?) -> Void
    private let queue = DispatchQueue(label: "com.soccerlive.clips", qos: .utility)
    private var clips = ClipQueue()

    init(directory: URL, onResult: @escaping @Sendable (UUID, ClipTrim?) -> Void) {
        self.directory = directory
        self.onResult = onResult
    }

    func request(id: UUID, pressedAt: Double) {
        queue.async {
            self.clips.enqueue(id: id, pressedAt: pressedAt)
        }
    }

    func initSegment(_ data: Data) {
        queue.async {
            self.handle(self.clips.beginRecording(initSegment: data))
        }
    }

    func dataSegment(_ segment: ClipSegment) {
        queue.async {
            self.handle(self.clips.append(segment))
        }
    }

    func finished() {
        queue.async {
            self.handle(self.clips.finishRecording())
        }
    }

    func tick(now: Double) {
        queue.async {
            self.handle(self.clips.expire(now: now))
        }
    }

    private func handle(_ outcomes: [ClipOutcome]) {
        for outcome in outcomes {
            switch outcome {
            case let .write(job):
                onResult(job.id, write(job))
            case let .failed(id):
                onResult(id, nil)
            }
        }
    }

    private func write(_ job: ClipJob) -> ClipTrim? {
        let temporary = directory.appendingPathComponent("\(job.id).tmp")
        do {
            try Data().write(to: temporary)
            let handle = try FileHandle(forWritingTo: temporary)
            defer {
                try? handle.close()
            }
            try handle.write(contentsOf: job.initSegment)
            for segment in job.segments {
                try handle.write(contentsOf: segment.data)
            }
            try handle.close()
            try FileManager.default.moveItem(
                at: temporary,
                to: directory.appendingPathComponent("\(job.id).mp4")
            )
            return ClipTrim(start: job.trimStart, end: job.trimEnd)
        } catch {
            logger.info("soccer: Failed to save clip with error: \(error)")
            try? FileManager.default.removeItem(at: temporary)
            return nil
        }
    }
}
