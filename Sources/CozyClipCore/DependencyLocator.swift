import Foundation

public struct ToolPaths: Equatable, Sendable {
    public var ytdlp: String?
    public var ffmpeg: String?
    public var ffprobe: String?

    public init(ytdlp: String?, ffmpeg: String?, ffprobe: String?) {
        self.ytdlp = ytdlp
        self.ffmpeg = ffmpeg
        self.ffprobe = ffprobe
    }

    public var isReady: Bool {
        ytdlp != nil && ffmpeg != nil
    }

    public var statusText: String {
        if isReady {
            return "yt-dlp & ffmpeg ready"
        }
        var missing: [String] = []
        if ytdlp == nil { missing.append("yt-dlp") }
        if ffmpeg == nil { missing.append("ffmpeg") }
        return "Missing \(missing.joined(separator: " & ")) — run ./setup.sh"
    }
}

public enum DependencyLocator {
    public static let searchDirectories = [
        "/opt/homebrew/bin",
        "/usr/local/bin",
        "/opt/local/bin"
    ]

    public static func locate(environment: [String: String] = ProcessInfo.processInfo.environment) -> ToolPaths {
        ToolPaths(
            ytdlp: find("yt-dlp", environment: environment),
            ffmpeg: find("ffmpeg", environment: environment),
            ffprobe: find("ffprobe", environment: environment)
        )
    }

    public static func find(_ name: String, environment: [String: String] = ProcessInfo.processInfo.environment) -> String? {
        var directories = searchDirectories
        if let path = environment["PATH"] {
            directories.append(contentsOf: path.split(separator: ":").map(String.init))
        }

        var seen = Set<String>()
        for directory in directories {
            guard seen.insert(directory).inserted else { continue }
            let candidate = (directory as NSString).appendingPathComponent(name)
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }
}
