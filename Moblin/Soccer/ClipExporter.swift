import AVFoundation

enum ClipExportError: Error {
    case failed
}

func exportClip(source: URL, trimStart: Double, trimEnd: Double?, to destination: URL) async throws {
    let asset = AVURLAsset(url: source)
    guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetPassthrough) else {
        throw ClipExportError.failed
    }
    let duration = try await asset.load(.duration).seconds
    session.outputURL = destination
    session.outputFileType = .mp4
    session.timeRange = CMTimeRange(start: CMTime(seconds: trimStart),
                                    end: CMTime(seconds: min(trimEnd ?? duration, duration)))
    await session.export()
    guard session.status == .completed else {
        throw session.error ?? ClipExportError.failed
    }
}
