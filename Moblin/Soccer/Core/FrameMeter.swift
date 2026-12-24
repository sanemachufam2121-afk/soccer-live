struct FrameMeter {
    private var idle = (frames: 0, seconds: 0)
    private var saving = (frames: 0, seconds: 0)

    var idleAverage: Double? {
        average(idle)
    }

    var savingAverage: Double? {
        average(saving)
    }

    mutating func addSecond(frames: Int, isSaving: Bool) {
        if isSaving {
            saving.frames += frames
            saving.seconds += 1
        } else {
            idle.frames += frames
            idle.seconds += 1
        }
    }

    private func average(_ total: (frames: Int, seconds: Int)) -> Double? {
        total.seconds == 0 ? nil : Double(total.frames) / Double(total.seconds)
    }
}
