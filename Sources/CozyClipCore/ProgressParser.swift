import Foundation

public enum ProgressParser {
    public static func ytdlpPercent(from line: String) -> Double? {
        // [download]  45.2% of ...
        guard let percentRange = line.range(of: #"(\d{1,3}(?:\.\d+)?)%"#, options: .regularExpression) else {
            return nil
        }
        let token = line[percentRange].dropLast()
        guard let value = Double(token) else { return nil }
        return min(max(value / 100.0, 0), 1)
    }

    public static func ffmpegOutTimeSeconds(from line: String) -> Double? {
        if line.hasPrefix("out_time_ms=") {
            let raw = String(line.dropFirst("out_time_ms=".count))
            if let microseconds = Double(raw) {
                return max(0, microseconds / 1_000_000.0)
            }
        }
        if line.hasPrefix("out_time_us=") {
            let raw = String(line.dropFirst("out_time_us=".count))
            if let microseconds = Double(raw) {
                return max(0, microseconds / 1_000_000.0)
            }
        }
        if line.hasPrefix("out_time=") {
            let raw = String(line.dropFirst("out_time=".count))
            return Timecode.parse(raw)
        }
        return nil
    }
}
