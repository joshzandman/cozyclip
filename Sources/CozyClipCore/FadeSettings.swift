import Foundation

public struct FadeSettings: Equatable, Sendable {
    public var enabled: Bool
    public var requestedDuration: Double

    public static let allowedDurations: [Double] = [0.5, 1.0, 2.0]
    public static let defaultDuration: Double = 1.0

    public init(enabled: Bool = false, requestedDuration: Double = FadeSettings.defaultDuration) {
        self.enabled = enabled
        self.requestedDuration = FadeSettings.normalizedDuration(requestedDuration)
    }

    public static func normalizedDuration(_ value: Double) -> Double {
        allowedDurations.min(by: { abs($0 - value) < abs($1 - value) }) ?? defaultDuration
    }

    /// Fade in and fade out each use this duration. If the clip is shorter than
    /// 2× the requested fade, both fades shrink so they meet in the middle.
    public func clampedDuration(forClipDuration clipDuration: Double) -> Double {
        guard enabled else { return 0 }
        let duration = max(0, clipDuration)
        guard duration > 0 else { return 0 }
        return min(requestedDuration, duration / 2.0)
    }
}
