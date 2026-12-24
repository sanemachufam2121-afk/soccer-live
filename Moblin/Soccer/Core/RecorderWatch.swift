struct RecorderWatch {
    private(set) var isStalled = false
    private var quietSeconds = 0
    private var hasWritten = false
    private var recoverySeconds = 0

    var isReliable: Bool {
        recoverySeconds == 0
    }

    mutating func addSecond(segments: Int, isRunning: Bool) -> Bool {
        guard isRunning, segments == 0 else {
            quietSeconds = 0
            isStalled = false
            hasWritten = isRunning
            recoverySeconds = max(0, recoverySeconds - 1)
            return false
        }
        quietSeconds += 1
        guard quietSeconds >= 10 else {
            return false
        }
        isStalled = true
        recoverySeconds = 30
        defer {
            hasWritten = false
        }
        return hasWritten
    }
}