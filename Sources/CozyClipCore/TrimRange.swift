import Foundation

public struct TrimRange: Equatable, Sendable {
    public var start: Double
    public var end: Double
    public var mediaDuration: Double

    public static let minimumDuration: Double = 0.2

    public init(start: Double, end: Double, mediaDuration: Double) {
        self.mediaDuration = max(0, mediaDuration)
        let validated = TrimRange.validated(start: start, end: end, mediaDuration: self.mediaDuration)
        self.start = validated.start
        self.end = validated.end
    }

    public var duration: Double {
        max(0, end - start)
    }

    public var isFullRange: Bool {
        start <= 0.05 && abs(end - mediaDuration) <= 0.05
    }

    public func clampedPlayhead(_ time: Double) -> Double {
        min(max(time, start), end)
    }

    public static func validated(start: Double, end: Double, mediaDuration: Double) -> (start: Double, end: Double) {
        let duration = max(0, mediaDuration)
        guard duration > 0 else { return (0, 0) }

        var inPoint = start.isFinite ? start : 0
        var outPoint = end.isFinite ? end : duration

        inPoint = min(max(0, inPoint), duration)
        outPoint = min(max(0, outPoint), duration)

        if outPoint < inPoint {
            swap(&inPoint, &outPoint)
        }

        let minimum = min(minimumDuration, duration)
        if outPoint - inPoint < minimum {
            if inPoint + minimum <= duration {
                outPoint = inPoint + minimum
            } else {
                outPoint = duration
                inPoint = max(0, duration - minimum)
            }
        }

        return (inPoint, outPoint)
    }

    public static func movingIn(_ proposed: Double, current: TrimRange) -> TrimRange {
        let maxStart = max(0, current.end - min(minimumDuration, current.mediaDuration))
        let start = min(max(0, proposed), maxStart)
        return TrimRange(start: start, end: current.end, mediaDuration: current.mediaDuration)
    }

    public static func movingOut(_ proposed: Double, current: TrimRange) -> TrimRange {
        let minEnd = min(current.mediaDuration, current.start + min(minimumDuration, current.mediaDuration))
        let end = min(max(minEnd, proposed), current.mediaDuration)
        return TrimRange(start: current.start, end: end, mediaDuration: current.mediaDuration)
    }
}
