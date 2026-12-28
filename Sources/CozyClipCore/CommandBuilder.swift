import Foundation

public enum VideoEncoder: String, Equatable, Sendable {
    case videotoolbox = "h264_videotoolbox"
    case libx264 = "libx264"
}

public enum CommandBuilder {
    /// Prefix `yt-dlp` arguments with `--ffmpeg-location` so bundled `ffmpeg`/`ffprobe` are found.
    public static func withFFmpegLocation(_ arguments: [String], ffmpegPath: String?) -> [String] {
        guard let ffmpegPath, !ffmpegPath.isEmpty else { return arguments }
        let directory = (ffmpegPath as NSString).deletingLastPathComponent
        guard !directory.isEmpty else { return arguments }
        if arguments.contains("--ffmpeg-location") {
            return arguments
        }
        return ["--ffmpeg-location", directory] + arguments
    }

    public static func metadataArguments(url: String) -> [String] {
        [
            "--no-playlist",
            "--no-warnings",
            "--no-colors",
            "-J",
            url
        ]
    }

    public static func previewDownloadArguments(url: String, outputTemplate: String) -> [String] {
        [
            "--no-playlist",
            "--no-warnings",
            "--no-colors",
            "--newline",
            "--progress",
            "--no-part",
            "-f", "b[height<=480][ext=mp4]/bv*[height<=480][ext=mp4]+ba[ext=m4a]/b[height<=480]/best[height<=480]/best",
            "--merge-output-format", "mp4",
            "-o", outputTemplate,
            url
        ]
    }

    public static func previewTranscodeArguments(inputPath: String, outputPath: String, copyStreams: Bool) -> [String] {
        var args = ["-y", "-hide_banner", "-i", inputPath]
        if copyStreams {
            args.append(contentsOf: ["-c", "copy"])
        } else {
            args.append(contentsOf: [
                "-c:v", "libx264", "-preset", "veryfast", "-crf", "23", "-pix_fmt", "yuv420p",
                "-c:a", "aac", "-b:a", "128k"
            ])
        }
        args.append(contentsOf: ["-movflags", "+faststart", outputPath])
        return args
    }

    public static func downloadArguments(
        url: String,
        outputTemplate: String,
        trim: TrimRange,
        mode: ExportMode
    ) -> [String] {
        var args = [
            "--no-playlist",
            "--no-warnings",
            "--no-colors",
            "--newline",
            "--progress",
            "--no-part",
            "-o", outputTemplate
        ]

        if !trim.isFullRange {
            let section = "*\(Timecode.formatYTDLP(trim.start))-\(Timecode.formatYTDLP(trim.end))"
            args.append(contentsOf: ["--download-sections", section])
        }

        switch mode {
        case .videoMP4:
            args.append(contentsOf: [
                "-f", "bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]/bv*+ba/b",
                "--merge-output-format", "mp4"
            ])
        case .audioOnly:
            args.append(contentsOf: [
                "-f", "ba[ext=m4a]/ba/b",
                "-x",
                "--audio-format", "m4a"
            ])
        }

        args.append(url)
        return args
    }

    public static func ffmpegArguments(
        inputPath: String,
        outputPath: String,
        clipDuration: Double,
        fade: FadeSettings,
        mode: ExportMode,
        encoder: VideoEncoder
    ) -> [String] {
        let duration = max(0.05, clipDuration)
        let fadeDuration = fade.clampedDuration(forClipDuration: duration)
        var args = [
            "-y",
            "-hide_banner",
            "-nostats",
            "-progress", "pipe:1",
            "-i", inputPath,
            "-t", Timecode.formatFFmpeg(duration)
        ]

        switch mode {
        case .videoMP4:
            if fadeDuration > 0 {
                let fadeOutStart = max(0, duration - fadeDuration)
                let fadeText = Timecode.formatFFmpeg(fadeDuration)
                let outStartText = Timecode.formatFFmpeg(fadeOutStart)
                args.append(contentsOf: [
                    "-vf", "fade=t=in:st=0:d=\(fadeText),fade=t=out:st=\(outStartText):d=\(fadeText)",
                    "-af", "afade=t=in:st=0:d=\(fadeText),afade=t=out:st=\(outStartText):d=\(fadeText)"
                ])
            }
            args.append(contentsOf: videoEncoderArguments(encoder))
            args.append(contentsOf: ["-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart"])
        case .audioOnly(let format):
            args.append("-vn")
            if fadeDuration > 0 {
                let fadeOutStart = max(0, duration - fadeDuration)
                let fadeText = Timecode.formatFFmpeg(fadeDuration)
                let outStartText = Timecode.formatFFmpeg(fadeOutStart)
                args.append(contentsOf: [
                    "-af", "afade=t=in:st=0:d=\(fadeText),afade=t=out:st=\(outStartText):d=\(fadeText)"
                ])
            }
            args.append(contentsOf: audioEncoderArguments(format))
        }

        args.append(outputPath)
        return args
    }

    public static func videoEncoderArguments(_ encoder: VideoEncoder) -> [String] {
        switch encoder {
        case .videotoolbox:
            return ["-c:v", "h264_videotoolbox", "-b:v", "8M", "-pix_fmt", "yuv420p"]
        case .libx264:
            return ["-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-pix_fmt", "yuv420p"]
        }
    }

    public static func audioEncoderArguments(_ format: AudioFormat) -> [String] {
        switch format {
        case .mp3:
            return ["-c:a", "libmp3lame", "-q:a", "2"]
        case .wav:
            return ["-c:a", "pcm_s16le"]
        case .m4a:
            return ["-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart"]
        }
    }

    public static func sanitizedFilename(_ title: String, mode: ExportMode) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let cleaned = title
            .components(separatedBy: invalid)
            .joined(separator: " ")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let base = cleaned.isEmpty ? "CozyClip" : String(cleaned.prefix(80))
        return "\(base).\(mode.fileExtension)"
    }
}
