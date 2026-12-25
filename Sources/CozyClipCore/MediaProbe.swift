import Foundation

public enum MediaProbe {
    public static func durationSeconds(of path: String, ffprobe: String?, ffmpeg: String) throws -> Double {
        if let ffprobe {
            let session = ProcessSession()
            let result = try session.run(
                executable: ffprobe,
                arguments: [
                    "-v", "error",
                    "-show_entries", "format=duration",
                    "-of", "default=noprint_wrappers=1:nokey=1",
                    path
                ]
            )
            if result.exitCode == 0, let value = Double(result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)), value > 0 {
                return value
            }
        }

        let session = ProcessSession()
        let result = try session.run(
            executable: ffmpeg,
            arguments: ["-i", path]
        )
        let blob = result.stderr + "\n" + result.stdout
        if let match = blob.range(of: #"Duration: (\d+):(\d+):(\d+(?:\.\d+)?)"#, options: .regularExpression) {
            let token = String(blob[match]).replacingOccurrences(of: "Duration: ", with: "")
            if let parsed = Timecode.parse(token) {
                return parsed
            }
        }
        throw CozyClipError.exportFailed("Could not read the downloaded clip duration.")
    }

    public static func averageLuma(
        of path: String,
        at seconds: Double,
        ffmpeg: String
    ) throws -> Double {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: ffmpeg)
        process.arguments = [
            "-hide_banner",
            "-loglevel", "error",
            "-ss", Timecode.formatFFmpeg(max(0, seconds)),
            "-i", path,
            "-frames:v", "1",
            "-vf", "scale=32:32,format=gray",
            "-f", "rawvideo",
            "pipe:1"
        ]
        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        process.standardInput = FileHandle.nullDevice
        try process.run()
        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0, !data.isEmpty else {
            let err = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw CozyClipError.exportFailed("Could not sample frame luma. \(err)")
        }
        let total = data.reduce(0) { $0 + Int($1) }
        return Double(total) / Double(data.count)
    }

    public static func codecInfo(path: String, ffprobe: String?) -> (video: String?, audio: String?) {
        guard let ffprobe else { return (nil, nil) }
        let session = ProcessSession()
        guard let result = try? session.run(
            executable: ffprobe,
            arguments: [
                "-v", "error",
                "-show_entries", "stream=codec_type,codec_name",
                "-of", "csv=p=0",
                path
            ]
        ), result.exitCode == 0 else {
            return (nil, nil)
        }

        var video: String?
        var audio: String?
        for line in result.stdout.split(separator: "\n") {
            let parts = line.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count >= 2 else { continue }
            if parts[1] == "video" { video = parts[0] }
            if parts[1] == "audio" { audio = parts[0] }
            if parts[0] == "video" { video = parts[1] }
            if parts[0] == "audio" { audio = parts[1] }
        }
        return (video, audio)
    }

    public static func isAVPlayerLocalFile(path: String, ffprobe: String?) -> Bool {
        let codecs = codecInfo(path: path, ffprobe: ffprobe)
        let video = (codecs.video ?? "").lowercased()
        let audio = (codecs.audio ?? "").lowercased()
        let videoOK = video.contains("h264") || video.contains("avc")
        let audioOK = audio.isEmpty || audio.contains("aac") || audio.contains("mp4a")
        return videoOK && audioOK
    }

    public static func videoInfo(path: String, ffprobe: String?) -> (width: Int?, height: Int?, fps: Double?) {
        guard let ffprobe else { return (nil, nil, nil) }
        let session = ProcessSession()
        guard let result = try? session.run(
            executable: ffprobe,
            arguments: [
                "-v", "error",
                "-select_streams", "v:0",
                "-show_entries", "stream=width,height,r_frame_rate",
                "-of", "default=noprint_wrappers=1",
                path
            ]
        ), result.exitCode == 0 else {
            return (nil, nil, nil)
        }

        var width: Int?
        var height: Int?
        var fps: Double?
        for line in result.stdout.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            switch parts[0] {
            case "width":
                width = Int(parts[1])
            case "height":
                height = Int(parts[1])
            case "r_frame_rate":
                let bits = parts[1].split(separator: "/").compactMap { Double($0) }
                if bits.count == 2, bits[1] != 0 {
                    fps = bits[0] / bits[1]
                } else {
                    fps = Double(parts[1])
                }
            default:
                break
            }
        }
        return (width, height, fps)
    }

    public static func hasAudioStream(path: String, ffprobe: String?, ffmpeg: String) -> Bool {
        if let ffprobe {
            let session = ProcessSession()
            if let result = try? session.run(
                executable: ffprobe,
                arguments: [
                    "-v", "error",
                    "-select_streams", "a",
                    "-show_entries", "stream=codec_type",
                    "-of", "csv=p=0",
                    path
                ]
            ), result.stdout.contains("audio") {
                return true
            }
        }

        let session = ProcessSession()
        guard let result = try? session.run(executable: ffmpeg, arguments: ["-i", path]) else {
            return false
        }
        return (result.stderr + result.stdout).contains("Audio:")
    }
}
