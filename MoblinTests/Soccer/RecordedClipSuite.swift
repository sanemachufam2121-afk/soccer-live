import AVFoundation
@testable import Moblin
import Testing

private let hostStart = 1000.0
private let framesPerSecond = 30

private final class ClipTester: RecorderDelegate, @unchecked Sendable {
    let directory: URL
    let clips: ClipRecorder
    private let lock = NSLock()
    private var hostStartTimes: [Double] = []

    init(directory: URL, onResult: @escaping @Sendable (UUID, ClipTrim?) -> Void) {
        self.directory = directory
        clips = ClipRecorder(directory: directory, onResult: onResult)
    }

    var firstHostStartTime: Double? {
        lock.withLock {
            hostStartTimes.first
        }
    }

    func record(seconds: Double, urlSetAfterStart url: URL? = nil) {
        let recorder = Recorder()
        recorder.delegate = self
        recorder.startRunning(url: nil,
                              replay: true,
                              audioOutputSettings: [
                                  AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                                  AVSampleRateKey: 48000,
                                  AVNumberOfChannelsKey: 0,
                              ],
                              videoOutputSettings: [
                                  AVVideoCodecKey: AVVideoCodecType.h264,
                                  AVVideoWidthKey: 0,
                                  AVVideoHeightKey: 0,
                              ])
        if let url {
            recorder.setUrl(url: url)
        }
        processorPipelineQueue.sync {}
        var audioFrame = 0
        for frame in 0 ..< Int(seconds * Double(framesPerSecond)) {
            let time = Double(frame) / Double(framesPerSecond)
            while Double(audioFrame) / 48000 <= time {
                let audioTime = hostStart + Double(audioFrame) / 48000
                recorder.appendAudio(createAudio(), CMTime(seconds: audioTime))
                audioFrame += 1024
            }
            recorder.appendVideo(createVideo(CMTime(seconds: hostStart + time)))
            Thread.sleep(forTimeInterval: 0.008)
        }
        recorder.stopRunning()
    }

    func recorderInitSegment(data: Data) {
        clips.initSegment(data)
    }

    func recorderDataSegment(segment: RecorderDataSegment) {
        lock.withLock {
            hostStartTimes.append(segment.hostStartTime)
        }
        clips.dataSegment(ClipSegment(data: segment.data,
                                      start: segment.hostStartTime,
                                      duration: segment.duration))
    }

    func recorderFinished() {}
}

private func createAudio() -> CMSampleBuffer {
    let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 48000, channels: 1, interleaved: true)!
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 1024)!
    buffer.frameLength = 1024
    memset(buffer.int16ChannelData![0], 0, 2048)
    return buffer.makeSampleBuffer(CMTime(seconds: 0))!
}

private func createVideo(_ presentationTimeStamp: CMTime) -> CMSampleBuffer {
    var pixelBuffer: CVPixelBuffer?
    CVPixelBufferCreate(kCFAllocatorDefault,
                        320,
                        180,
                        kCVPixelFormatType_32BGRA,
                        [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary,
                        &pixelBuffer)
    var formatDescription: CMVideoFormatDescription?
    CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault,
                                                 imageBuffer: pixelBuffer!,
                                                 formatDescriptionOut: &formatDescription)
    var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: CMTimeScale(framesPerSecond)),
                                    presentationTimeStamp: presentationTimeStamp,
                                    decodeTimeStamp: .invalid)
    var sampleBuffer: CMSampleBuffer?
    CMSampleBufferCreateForImageBuffer(allocator: kCFAllocatorDefault,
                                       imageBuffer: pixelBuffer!,
                                       dataReady: true,
                                       makeDataReadyCallback: nil,
                                       refcon: nil,
                                       formatDescription: formatDescription!,
                                       sampleTiming: &timing,
                                       sampleBufferOut: &sampleBuffer)
    return sampleBuffer!
}

@Suite(.serialized)
struct RecordedClipSuite {
    @Test(.timeLimit(.minutes(1)))
    func clipFromTheRealRecorderPlaysAndExports() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
        }
        let (results, continuation) = AsyncStream<ClipTrim?>.makeStream()
        let tester = ClipTester(directory: directory) { _, trim in
            continuation.yield(trim)
        }
        let id = UUID()
        tester.clips.request(id: id, pressedAt: hostStart + 10)
        tester.record(seconds: 20)
        var iterator = results.makeAsyncIterator()
        let received = await iterator.next() ?? nil
        let trim = try #require(received)
        let hostStartTime = try #require(tester.firstHostStartTime)
        #expect(abs(hostStartTime - hostStart) < 0.1)
        #expect(abs(trim.end - trim.start - 14) < 0.1)

        let clip = directory.appendingPathComponent("\(id).mp4")
        let duration = try await AVURLAsset(url: clip).load(.duration).seconds
        #expect((14 ... 19).contains(duration), "Clip is \(duration) seconds")

        let exported = directory.appendingPathComponent("exported.mp4")
        try await exportClip(source: clip, trimStart: trim.start, trimEnd: trim.end, to: exported)
        let asset = AVURLAsset(url: exported)
        let exportedDuration = try await asset.load(.duration).seconds
        #expect(abs(exportedDuration - 14) < 1, "Exported clip is \(exportedDuration) seconds")
        let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
        let format = try #require(try await track.load(.formatDescriptions).first)
        #expect(format.mediaSubType == .h264)
        let image = try await AVAssetImageGenerator(asset: asset).image(at: CMTime(seconds: 7)).image
        #expect(image.width == 320)
    }

    @Test(.timeLimit(.minutes(1)))
    func recordingStartedRightAfterReplayIsWritten() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
        }
        let recording = directory.appendingPathComponent("recording.mp4")
        let tester = ClipTester(directory: directory) { _, _ in }
        tester.record(seconds: 6, urlSetAfterStart: recording)
        #expect(try Data(contentsOf: recording).count > 0)
    }
}
