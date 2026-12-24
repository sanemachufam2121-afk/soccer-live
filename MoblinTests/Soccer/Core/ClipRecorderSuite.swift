import Foundation
@testable import Moblin
import Testing

private struct Result {
    let id: UUID
    let trim: ClipTrim?
}

private final class Fixture {
    let directory: URL
    let recorder: ClipRecorder
    private var results: AsyncStream<Result>.Iterator

    init(createDirectory: Bool = true) throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        if createDirectory {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let (stream, continuation) = AsyncStream<Result>.makeStream()
        results = stream.makeAsyncIterator()
        recorder = ClipRecorder(directory: directory) { id, trim in
            continuation.yield(Result(id: id, trim: trim))
        }
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    func nextResult() async -> Result? {
        await results.next()
    }

    func feed(from: Int, to: Int) {
        for start in stride(from: from, to: to, by: 2) {
            recorder.dataSegment(ClipSegment(data: Data("[\(start)]".utf8),
                                             start: Double(start),
                                             duration: 2))
        }
    }

    func files() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
    }

    func contents(_ id: UUID) throws -> String {
        try String(decoding: Data(contentsOf: directory.appendingPathComponent("\(id).mp4")), as: UTF8.self)
    }
}

@Suite(.timeLimit(.minutes(1)))
struct ClipRecorderSuite {
    @Test
    func writesInitSegmentAndSelectedSegments() async throws {
        let fixture = try Fixture()
        let id = UUID()
        fixture.recorder.initSegment(Data("init".utf8))
        fixture.feed(from: 100, to: 120)
        fixture.recorder.request(id: id, pressedAt: 120)
        fixture.feed(from: 120, to: 128)
        let result = try #require(await fixture.nextResult())
        #expect(result.id == id)
        #expect(result.trim == ClipTrim(start: 1, end: 15))
        #expect(try fixture.contents(id) == "init[112][114][116][118][120][122][124][126]")
        #expect(try fixture.files() == ["\(id).mp4"])
    }

    @Test
    func stoppingTheRecordingSavesWhatExists() async throws {
        let fixture = try Fixture()
        let id = UUID()
        fixture.recorder.initSegment(Data("init".utf8))
        fixture.feed(from: 100, to: 106)
        fixture.recorder.request(id: id, pressedAt: 105)
        fixture.recorder.finished()
        let result = try #require(await fixture.nextResult())
        #expect(result.trim == ClipTrim(start: 0, end: 6))
        #expect(try fixture.contents(id) == "init[100][102][104]")
    }

    @Test
    func requestWithoutRecordingFailsAfterTheTimeout() async throws {
        let fixture = try Fixture()
        let id = UUID()
        fixture.recorder.request(id: id, pressedAt: 100)
        fixture.recorder.tick(now: 122)
        let result = try #require(await fixture.nextResult())
        #expect(result.id == id)
        #expect(result.trim == nil)
    }

    @Test
    func failedWriteDoesNotStopTheNextOne() async throws {
        let fixture = try Fixture(createDirectory: false)
        let first = UUID()
        let second = UUID()
        fixture.recorder.initSegment(Data("init".utf8))
        fixture.feed(from: 100, to: 120)
        fixture.recorder.request(id: first, pressedAt: 110)
        fixture.feed(from: 120, to: 122)
        let failed = try #require(await fixture.nextResult())
        #expect(failed.id == first)
        #expect(failed.trim == nil)
        try FileManager.default.createDirectory(at: fixture.directory, withIntermediateDirectories: true)
        fixture.recorder.request(id: second, pressedAt: 112)
        fixture.feed(from: 122, to: 124)
        let saved = try #require(await fixture.nextResult())
        #expect(saved.id == second)
        #expect(saved.trim != nil)
        #expect(try fixture.files() == ["\(second).mp4"])
    }

    @Test
    func failedRenameLeavesNoTemporaryFile() async throws {
        let fixture = try Fixture()
        let id = UUID()
        let blocker = fixture.directory.appendingPathComponent("\(id).mp4")
        try FileManager.default.createDirectory(at: blocker, withIntermediateDirectories: true)
        fixture.recorder.initSegment(Data("init".utf8))
        fixture.recorder.request(id: id, pressedAt: 100)
        fixture.feed(from: 100, to: 108)
        let result = try #require(await fixture.nextResult())
        #expect(result.trim == nil)
        #expect(try fixture.files() == ["\(id).mp4"])
    }
}
