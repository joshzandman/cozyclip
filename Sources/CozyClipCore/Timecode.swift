import Foundation

public enum Timecode {
    /// Player overlay style used in the mockup: `00:54.2` or `1:04:12.0`.
    public static func formatPlayer(_ seconds: Double) -> String {
        format(seconds, tenths: true, padMinutes: true)
    }

    /// In / Out / Duration badges: `00:42.0`, `01:18.5`.
    public static func formatBadge(_ seconds: Double) -> String {
        format(seconds, tenths: true, padMinutes: true)
    }

    /// Timeline tick labels: `0:00`, `1:24`, `1:02:03`.
    public static func formatTick(_ seconds: Double) -> String {
        format(seconds, tenths: false, padMinutes: false)
    }

    /// yt-dlp `--download-sections` timestamps: `00:01:18.500`.
    public static func formatYTDLP(_ seconds: Double) -> String {
        let clamped = max(0, seconds)
        let totalMs = Int((clamped * 1000.0).rounded())
        let hours = totalMs / 3_600_000
        let minutes = (totalMs % 3_600_000) / 60_000
        let secs = (totalMs % 60_000) / 1000
        let ms = totalMs % 1000
        return String(format: "%02d:%02d:%02d.%03d", hours, minutes, secs, ms)
    }

    /// ffmpeg `-ss` / `-t` values with millisecond precision.
    public static func formatFFmpeg(_ seconds: Double) -> String {
        String(format: "%.3f", max(0, seconds))
    }

    public static func parse(_ raw: String) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let plain = Double(trimmed), plain.isFinite, plain >= 0 {
            return plain
        }

        let parts = trimmed.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard (2...3).contains(parts.count) else { return nil }

        var values: [Double] = []
        for part in parts {
            guard let value = Double(part), value.isFinite, value >= 0 else { return nil }
            values.append(value)
        }

        if values.count == 2 {
            let minutes = values[0]
            let seconds = values[1]
            guard seconds < 60 else { return nil }
            return minutes * 60 + seconds
        }

        let hours = values[0]
        let minutes = values[1]
        let seconds = values[2]
        guard minutes < 60, seconds < 60 else { return nil }
        return hours * 3600 + minutes * 60 + seconds
    }

    private static func format(_ seconds: Double, tenths: Bool, padMinutes: Bool) -> String {
        let clamped = max(0, seconds.isFinite ? seconds : 0)
        let totalTenths = tenths ? Int((clamped * 10.0).rounded()) : Int(clamped.rounded(.down)) * 10
        let hours = totalTenths / 36_000
        let minutes = (totalTenths % 36_000) / 600
        let secs = (totalTenths % 600) / 10
        let tenth = totalTenths % 10

        if hours > 0 {
            if tenths {
                return String(format: "%d:%02d:%02d.%d", hours, minutes, secs, tenth)
            }
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }

        if tenths {
            if padMinutes {
                return String(format: "%02d:%02d.%d", minutes, secs, tenth)
            }
            return String(format: "%d:%02d.%d", minutes, secs, tenth)
        }

        if padMinutes {
            return String(format: "%02d:%02d", minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }
}
