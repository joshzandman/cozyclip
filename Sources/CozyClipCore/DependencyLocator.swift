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

    /// Directory that contains the resolved `ffmpeg` binary, used for `yt-dlp --ffmpeg-location`.
    public var ffmpegDirectory: String? {
        guard let ffmpeg else { return nil }
        let directory = (ffmpeg as NSString).deletingLastPathComponent
        return directory.isEmpty ? nil : directory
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

    /// `CozyClip.app/Contents/Resources/bin` when running from a packaged app.
    public static func bundledBinDirectory(
        resourceURL: URL? = Bundle.main.resourceURL
    ) -> URL? {
        resourceURL?.appendingPathComponent("bin", isDirectory: true)
    }

    public static func bundledBinaryPath(
        named name: String,
        resourceURL: URL? = Bundle.main.resourceURL
    ) -> String? {
        resourceURL?.appendingPathComponent("bin/\(name)").path
    }

    public static func locate(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        bundledBinDirectory: URL? = DependencyLocator.bundledBinDirectory()
    ) -> ToolPaths {
        ToolPaths(
            ytdlp: find("yt-dlp", environment: environment, bundledBinDirectory: bundledBinDirectory),
            ffmpeg: find("ffmpeg", environment: environment, bundledBinDirectory: bundledBinDirectory),
            ffprobe: find("ffprobe", environment: environment, bundledBinDirectory: bundledBinDirectory)
        )
    }

    public static func find(
        _ name: String,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        bundledBinDirectory: URL? = DependencyLocator.bundledBinDirectory()
    ) -> String? {
        if let bundledBinDirectory {
            let bundled = bundledBinDirectory.appendingPathComponent(name).path
            if FileManager.default.isExecutableFile(atPath: bundled) {
                return bundled
            }
        }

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
