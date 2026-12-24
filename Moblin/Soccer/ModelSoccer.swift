import Foundation

private let soccerScoreboardName = "サッカー得点板"

@MainActor
func ensureSoccerScoreboard(database: Database, scene: SettingsScene) -> SettingsWidget {
    let widget: SettingsWidget
    if let existing = database.widgets.first(where: { $0.name == soccerScoreboardName }) {
        widget = existing
    } else {
        widget = SettingsWidget(name: soccerScoreboardName)
        widget.type = .scoreboard
        widget.scoreboard.sport = .generic
        database.widgets.append(widget)
    }
    if !scene.widgets.contains(where: { $0.widgetId == widget.id }) {
        let sceneWidget = SettingsSceneWidget(widget: widget)
        sceneWidget.layout.alignment = .topLeft
        sceneWidget.layout.x = 2
        sceneWidget.layout.y = 3
        sceneWidget.layout.size = 28
        scene.widgets.append(sceneWidget)
    }
    return widget
}

@MainActor
func copySoccerMatch(_ match: SoccerMatch, to generic: SettingsWidgetGenericScoreboard, now: Date) {
    let seconds = match.elapsedSeconds(at: now)
    generic.home = match.homeName
    generic.away = match.awayName
    generic.title = match.period.label
    generic.score.home = match.homeScore
    generic.score.away = match.awayScore
    generic.clock.isStopped = true
    generic.clock.minutes = seconds / 60
    generic.clock.seconds = seconds % 60
}

@MainActor
func applySoccerQuality(to stream: SettingsStream) -> Bool {
    var changed = false
    func set<T: Equatable>(_ path: ReferenceWritableKeyPath<SettingsStream, T>, _ value: T) {
        if stream[keyPath: path] != value {
            stream[keyPath: path] = value
            changed = true
        }
    }
    set(\.resolution, .r1920x1080)
    set(\.fps, 60)
    set(\.codec, .h264avc)
    set(\.h264Profile, .high)
    set(\.bitrate, 6_000_000)
    set(\.portrait, false)
    set(\.rtmp.adaptiveBitrateEnabled, true)
    set(\.recording.overrideStream, true)
    set(\.recording.resolution, .r3840x2160)
    set(\.recording.fps, 60)
    set(\.recording.videoCodec, .h265hevc)
    set(\.recording.videoBitrate, 50_000_000)
    set(\.recording.maxKeyFrameInterval, 2)
    set(\.replay.enabled, true)
    return changed
}

extension Model {
    func setupSoccer() {
        soccer.session.onMatchChanged = { [weak self] in
            self?.syncSoccerScoreboard(match: $0, now: Date())
        }
        prepareSoccerStream()
    }

    func startSoccerMatch(homeName: String, awayName: String, halfMinutes: Int) {
        prepareSoccerCamera()
        soccer.session.start(homeName: homeName, awayName: awayName, halfMinutes: halfMinutes)
        updateScreenAutoOff()
    }

    func resumeSoccerMatch(_ match: SoccerMatch) {
        prepareSoccerCamera()
        soccer.session.resume(match)
        updateScreenAutoOff()
    }

    func endSoccerMatch() {
        if isLive {
            _ = stopStream()
        }
        stopRecording()
        soccer.session.endMatch()
        updateScreenAutoOff()
        storeSettings()
        if soccer.slot != nil {
            finishYouTubeSlot()
        }
    }

    func toggleSoccerStream() {
        guard !isLive else {
            _ = stopStream()
            return
        }
        guard soccer.canGoLive, var slot = soccer.slot else {
            return
        }
        slot.wasUsed = true
        soccer.setSlot(slot)
        startStream()
    }

    func syncSoccerScoreboard(match: SoccerMatch, now: Date) {
        guard let widget = findWidget(name: soccerScoreboardName) else {
            return
        }
        copySoccerMatch(match, to: widget.scoreboard.generic, now: now)
        getScoreboardEffect(id: widget.id)?.update(
            scoreboard: widget.scoreboard,
            config: getModularScoreboardConfig(scoreboard: widget.scoreboard),
            players: database.scoreboardPlayers
        )
    }

    func soccerTick(now: Date) {
        let session = soccer.session
        session.isRecordingWholeMatch = isRecording
        session.tick()
        soccer.recorder.tick(now: currentPresentationTimeStamp().seconds)
        if let match = session.match, match.isClockRunning {
            syncSoccerScoreboard(match: match, now: now)
        }
        let isStreamConnected = streamState == .connected
        if soccer.isStreamConnected != isStreamConnected {
            soccer.isStreamConnected = isStreamConnected
        }
        let frames = streamFrameCounter.take()
        if isStreamConnected, frames > 0 {
            soccer.meter.addSecond(frames: frames, isSaving: session.pendingCount > 0)
        }
        checkSoccerStorage()
        updateSoccerWarnings()
    }

    func createYouTubeSlot(title: String) {
        workWithYouTube { service in
            let slot = try await service.create(title: title)
            self.soccer.setSlot(slot)
            self.prepareSoccerStream()
        }
    }

    func finishYouTubeSlot() {
        guard let slot = soccer.slot else {
            return
        }
        workWithYouTube { service in
            try await service.finish(slot)
            self.soccer.setSlot(nil)
        }
    }

    func forgetYouTubeSlot() {
        soccer.setSlot(nil)
        soccer.youTubeMessage = nil
    }

    private func workWithYouTube(_ work: @escaping @MainActor (YouTubeSlotService) async throws -> Void) {
        guard !soccer.isWorkingWithYouTube else {
            return
        }
        soccer.isWorkingWithYouTube = true
        soccer.youTubeMessage = nil
        Task {
            do {
                try await work(YouTubeSlotService(api: MoblinYouTubeSlotApi(model: self, stream: stream)))
            } catch {
                soccer.youTubeMessage = youTubeSlotErrorMessage(error)
            }
            soccer.isWorkingWithYouTube = false
        }
    }

    private func prepareSoccerCamera() {
        prepareSoccerStream()
        guard let scene = getSelectedScene() else {
            return
        }
        _ = ensureSoccerScoreboard(database: database, scene: scene)
        resetSelectedScene(changeScene: false, attachCamera: false)
        storeSettings()
    }

    private func prepareSoccerStream() {
        guard !isLive, !isRecording else {
            return
        }
        var needsReload = false
        if !isStreamConfigured() {
            let stream = SettingsStream(name: "サッカー")
            database.streams.append(stream)
            setCurrentStream(stream: stream)
            needsReload = true
        }
        if applySoccerQuality(to: stream) {
            needsReload = true
        }
        if let slot = soccer.slot,
           let url = makeStreamUrl(server: slot.server, key: slot.key),
           stream.url != url
        {
            stream.url = url
            needsReload = true
        }
        if needsReload {
            reloadStream()
            sceneUpdated(attachCamera: true, updateRemoteScene: false)
            storeSettings()
        }
    }

    private func checkSoccerStorage() {
        let now = ContinuousClock.now
        if let latest = soccer.latestStorageCheck, latest.duration(to: now) < .seconds(5) {
            return
        }
        soccer.latestStorageCheck = now
        Task {
            guard let freeBytes = await readFreeBytes() else {
                return
            }
            soccer.freeBytes = freeBytes
            if storageStatus(freeBytes: freeBytes, matchMinutes: 0) == .stopRecording {
                if isRecording {
                    stopRecording()
                    soccer.isStoppedByStorage = true
                }
            } else {
                soccer.isStoppedByStorage = false
            }
        }
    }

    private func updateSoccerWarnings() {
        var warnings: [String] = []
        if soccer.isStoppedByStorage {
            warnings.append("空き容量が少ないため録画を止めました。配信と名場面の保存は続きます")
        }
        if statusOther.thermalState == .serious || statusOther.thermalState == .critical {
            warnings.append("iPhoneが熱くなっています。日陰に移すか、画質を下げてください")
        }
        if soccer.warnings != warnings {
            soccer.warnings = warnings
        }
    }
}

private nonisolated func readFreeBytes() async -> Int64? {
    let home = URL(fileURLWithPath: NSHomeDirectory())
    let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityKey])
    return values?.volumeAvailableCapacity.map(Int64.init)
}

private func youTubeSlotErrorMessage(_ error: any Error) -> String {
    switch error as? YouTubeSlotError {
    case .notLoggedIn:
        "Googleにログインし直してください"
    case .noStreamKey:
        "YouTubeに配信キーがありません。YouTubeで一度ライブ配信の画面を開いてください"
    case .notUnlisted:
        "限定公開にできなかったため、枠を取り消しました"
    case .network, .none:
        "YouTubeにつながりませんでした。電波を確かめて、もう一度押してください"
    }
}
