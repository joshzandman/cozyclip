import Foundation

public struct TrimPlaybackState: Equatable, Sendable {
    public var trimStart: Double
    public var trimEnd: Double
    public var currentTime: Double
    public var isPlaying: Bool
    public var isSeeking: Bool

    public static let endTolerance: Double = 0.08

    public init(
        trimStart: Double = 0,
        trimEnd: Double = 0,
        currentTime: Double = 0,
        isPlaying: Bool = false,
        isSeeking: Bool = false
    ) {
        self.trimStart = trimStart
        self.trimEnd = max(trimEnd, trimStart)
        self.currentTime = currentTime
        self.isPlaying = isPlaying
        self.isSeeking = isSeeking
    }

    public var isAtOrPastEnd: Bool {
        currentTime >= trimEnd - Self.endTolerance
    }

    public var isBeforeStart: Bool {
        currentTime < trimStart - 0.001
    }

    public mutating func updateTrim(start: Double, end: Double) {
        trimStart = start
        trimEnd = max(end, start)
        if currentTime < trimStart || currentTime > trimEnd {
            currentTime = min(max(currentTime, trimStart), trimEnd)
        }
    }

    public mutating func scrub(to time: Double) {
        isPlaying = false
        isSeeking = true
        currentTime = min(max(time, trimStart), trimEnd)
    }

    public mutating func finishSeek(at time: Double? = nil) {
        if let time {
            currentTime = time
        }
        isSeeking = false
    }

    /// Returns the time playback should start from. Play at/after Out, or before In, jumps to In.
    public mutating func play() -> Double {
        if isAtOrPastEnd || isBeforeStart {
            currentTime = trimStart
            isSeeking = true
        }
        isPlaying = true
        return currentTime
    }

    public mutating func pause() {
        isPlaying = false
    }

    public mutating func toggle() -> Double? {
        if isPlaying {
            pause()
            return nil
        }
        return play()
    }

    /// Periodic player tick. Returns true when playback should pause at Out.
    public mutating func tick(_ time: Double) -> Bool {
        guard time.isFinite else { return false }
        currentTime = time
        guard isPlaying, !isSeeking else { return false }
        if time >= trimEnd - 0.03 {
            currentTime = trimEnd
            isPlaying = false
            isSeeking = true
            return true
        }
        return false
    }
}
