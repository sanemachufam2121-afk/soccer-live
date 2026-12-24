import Foundation

let streamFrameCounter = FrameCounter()
let recorderSegmentCounter = FrameCounter()

final class FrameCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var frames = 0

    func increment() {
        lock.withLock {
            frames += 1
        }
    }

    func take() -> Int {
        lock.withLock {
            defer {
                frames = 0
            }
            return frames
        }
    }
}

private let qualityKey = "soccerQuality"

@MainActor
private final class ClipResultRelay {
    weak var session: SoccerSession?
}

@MainActor
final class Soccer: ObservableObject {
    let recorder: ClipRecorder
    let clips: ClipStore
    let matches: MatchStore
    let session: SoccerSession
    var meter = FrameMeter()
    var recorderWatch = RecorderWatch()
    var isStoppedByStorage = false
    var latestStorageCheck: ContinuousClock.Instant?
    @Published var showsMoblin = false
    @Published var destination: StreamDestination
    @Published var isWorkingWithYouTube = false
    @Published var youTubeMessage: String?
    @Published var warnings: [String] = []
    @Published var freeBytes: Int64?
    @Published var isStreamConnected = false
    @Published var quality: SoccerQuality {
        didSet {
            UserDefaults.standard.set(quality.rawValue, forKey: qualityKey)
        }
    }

    @Published private(set) var slot: YouTubeSlot?

    init() {
        let directory = URL.applicationSupportDirectory.appendingPathComponent("Soccer")
        let relay = ClipResultRelay()
        clips = ClipStore(directory: directory)
        matches = MatchStore(directory: directory)
        recorder = ClipRecorder(directory: clips.clipsDirectory) { id, trim in
            Task { @MainActor in
                relay.session?.clipFinished(id: id, trim: trim)
            }
        }
        session = SoccerSession(matches: matches,
                                clips: clips,
                                recorder: recorder,
                                hostTime: { currentPresentationTimeStamp().seconds },
                                date: { Date() })
        quality = UserDefaults.standard.string(forKey: qualityKey).flatMap(SoccerQuality.init) ?? .uhd60
        slot = matches.slot
        destination = matches.slot == nil ? .recordOnly : .youTube
        relay.session = session
    }

    var canGoLive: Bool {
        destination == .youTube && slot != nil
    }

    func setSlot(_ slot: YouTubeSlot?) {
        self.slot = slot
        matches.saveSlot(slot)
    }
}
