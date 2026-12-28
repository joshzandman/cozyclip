import Foundation

public struct ExportRequest: Sendable {
    public var url: String
    public var title: String
    public var trim: TrimRange
    public var fade: FadeSettings
    public var mode: ExportMode
    public var destinationDirectory: URL

    public init(
        url: String,
        title: String,
        trim: TrimRange,
        fade: FadeSettings,
        mode: ExportMode,
        destinationDirectory: URL
    ) {
        self.url = url
        self.title = title
        self.trim = trim
        self.fade = fade
        self.mode = mode
        self.destinationDirectory = destinationDirectory
    }
}

public struct ExportProgress: Equatable, Sendable {
    public var fraction: Double
    public var status: String

    public init(fraction: Double, status: String) {
        self.fraction = min(max(fraction, 0), 1)
        self.status = status
    }
}

public final class ExportPipeline: @unchecked Sendable {
    private let tools: ToolPaths
    private let session = ProcessSession()

    public init(tools: ToolPaths) {
        self.tools = tools
    }

    public func cancel() {
        session.cancel()
    }

    public func downloadLocalPreview(url: URL, cacheDirectory: URL) throws -> URL {
        guard let ytdlp = tools.ytdlp, let ffmpeg = tools.ffmpeg else {
            throw CozyClipError.missingTools(tools.statusText)
        }

        let fileManager = FileManager.default
        try fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        let workDirectory = cacheDirectory.appendingPathComponent("work-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: workDirectory) }

        let download = try session.run(
            executable: ytdlp,
            arguments: ytdlpArguments(
                CommandBuilder.previewDownloadArguments(
                    url: url.absoluteString,
                    outputTemplate: workDirectory.appendingPathComponent("preview.%(ext)s").path
                )
            )
        )
        if download.exitCode != 0 {
            throw CozyClipError.processFailed(Self.friendlyToolError(download, fallback: "Could not download a local preview."))
        }
        guard let downloaded = Self.firstMediaFile(in: workDirectory) else {
            throw CozyClipError.exportFailed("Preview download finished without a media file.")
        }

        let output = cacheDirectory.appendingPathComponent("preview-\(UUID().uuidString).mp4")
        let copyStreams = MediaProbe.isAVPlayerLocalFile(path: downloaded.path, ffprobe: tools.ffprobe)
        let encode = try session.run(
            executable: ffmpeg,
            arguments: CommandBuilder.previewTranscodeArguments(
                inputPath: downloaded.path,
                outputPath: output.path,
                copyStreams: copyStreams
            )
        )
        if encode.exitCode != 0 || !fileManager.fileExists(atPath: output.path) {
            if copyStreams {
                let retry = try session.run(
                    executable: ffmpeg,
                    arguments: CommandBuilder.previewTranscodeArguments(
                        inputPath: downloaded.path,
                        outputPath: output.path,
                        copyStreams: false
                    )
                )
                if retry.exitCode == 0, fileManager.fileExists(atPath: output.path) {
                    return output
                }
            }
            throw CozyClipError.exportFailed(Self.friendlyToolError(encode, fallback: "Could not prepare a local preview."))
        }
        return output
    }

    public func fetchMetadata(url: URL) throws -> MediaMetadata {
        guard let ytdlp = tools.ytdlp else {
            throw CozyClipError.missingTools(tools.statusText)
        }
        let result = try session.run(
            executable: ytdlp,
            arguments: ytdlpArguments(CommandBuilder.metadataArguments(url: url.absoluteString))
        )
        if result.exitCode != 0 {
            throw CozyClipError.processFailed(Self.friendlyToolError(result, fallback: "Could not fetch that YouTube link."))
        }
        guard let data = result.stdout.data(using: .utf8) else {
            throw CozyClipError.invalidMetadata("yt-dlp returned empty metadata.")
        }
        return try MetadataParser.parse(jsonData: data, fallbackURL: url)
    }

    public func export(
        _ request: ExportRequest,
        progress: @escaping @Sendable (ExportProgress) -> Void
    ) throws -> URL {
        guard let ytdlp = tools.ytdlp, let ffmpeg = tools.ffmpeg else {
            throw CozyClipError.missingTools(tools.statusText)
        }

        let fileManager = FileManager.default
        try fileManager.createDirectory(at: request.destinationDirectory, withIntermediateDirectories: true)

        let workDirectory = fileManager.temporaryDirectory
            .appendingPathComponent("CozyClip-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: workDirectory, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: workDirectory) }

        let downloadTemplate = workDirectory.appendingPathComponent("source.%(ext)s").path
        progress(ExportProgress(fraction: 0.02, status: downloadStatus(for: request)))

        let download = try session.run(
            executable: ytdlp,
            arguments: ytdlpArguments(
                CommandBuilder.downloadArguments(
                    url: request.url,
                    outputTemplate: downloadTemplate,
                    trim: request.trim,
                    mode: request.mode
                )
            ),
            onStdoutLine: { line in
                if let percent = ProgressParser.ytdlpPercent(from: line) {
                    progress(ExportProgress(fraction: 0.05 + percent * 0.60, status: self.downloadStatus(for: request)))
                }
            },
            onStderrLine: { line in
                if let percent = ProgressParser.ytdlpPercent(from: line) {
                    progress(ExportProgress(fraction: 0.05 + percent * 0.60, status: self.downloadStatus(for: request)))
                }
            }
        )

        if download.exitCode != 0 {
            throw CozyClipError.processFailed(Self.friendlyToolError(download, fallback: "Download failed."))
        }

        guard let downloaded = Self.firstMediaFile(in: workDirectory) else {
            throw CozyClipError.exportFailed("yt-dlp finished without writing a media file.")
        }

        progress(ExportProgress(fraction: 0.68, status: encodeStatus(for: request)))

        let probed = (try? MediaProbe.durationSeconds(of: downloaded.path, ffprobe: tools.ffprobe, ffmpeg: ffmpeg)) ?? request.trim.duration
        let clipDuration = min(max(probed, 0.05), max(request.trim.duration, 0.05) + 1.5)
        let outputDuration = min(clipDuration, max(request.trim.duration, 0.05))

        let destination = uniqueDestination(
            directory: request.destinationDirectory,
            filename: CommandBuilder.sanitizedFilename(request.title, mode: request.mode)
        )

        do {
            try encode(
                ffmpeg: ffmpeg,
                input: downloaded,
                output: destination,
                clipDuration: outputDuration,
                fade: request.fade,
                mode: request.mode,
                progress: progress,
                request: request
            )
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }

        progress(ExportProgress(fraction: 1, status: "Saved \(destination.lastPathComponent)"))
        return destination
    }

    public func exportLocalFile(
        input: URL,
        title: String,
        trim: TrimRange,
        fade: FadeSettings,
        mode: ExportMode,
        destinationDirectory: URL,
        progress: @escaping @Sendable (ExportProgress) -> Void
    ) throws -> URL {
        guard let ffmpeg = tools.ffmpeg else {
            throw CozyClipError.missingTools(tools.statusText)
        }
        try FileManager.default.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)
        progress(ExportProgress(fraction: 0.12, status: encodeStatus(for: ExportRequest(
            url: input.absoluteString,
            title: title,
            trim: trim,
            fade: fade,
            mode: mode,
            destinationDirectory: destinationDirectory
        ))))

        let probed = (try? MediaProbe.durationSeconds(of: input.path, ffprobe: tools.ffprobe, ffmpeg: ffmpeg)) ?? trim.mediaDuration
        let start = min(max(0, trim.start), max(0, probed - 0.05))
        let duration = min(trim.duration, max(0.05, probed - start))
        let destination = uniqueDestination(
            directory: destinationDirectory,
            filename: CommandBuilder.sanitizedFilename(title, mode: mode)
        )

        var arguments = CommandBuilder.ffmpegArguments(
            inputPath: input.path,
            outputPath: destination.path,
            clipDuration: duration,
            fade: fade,
            mode: mode,
            encoder: mode.isAudioOnly ? .libx264 : .videotoolbox
        )
        if let inputIndex = arguments.firstIndex(of: "-i") {
            arguments.insert(contentsOf: ["-ss", Timecode.formatFFmpeg(start)], at: inputIndex)
        }

        let status = encodeStatus(for: ExportRequest(
            url: input.absoluteString,
            title: title,
            trim: trim,
            fade: fade,
            mode: mode,
            destinationDirectory: destinationDirectory
        ))
        do {
            let result = try session.run(
                executable: ffmpeg,
                arguments: arguments,
                onStdoutLine: { line in
                    if let seconds = ProgressParser.ffmpegOutTimeSeconds(from: line) {
                        let encodeFraction = min(max(seconds / max(duration, 0.05), 0), 1)
                        progress(ExportProgress(fraction: 0.15 + encodeFraction * 0.8, status: status))
                    }
                }
            )
            if result.exitCode != 0 || !FileManager.default.fileExists(atPath: destination.path) {
                if !mode.isAudioOnly {
                    var fallback = CommandBuilder.ffmpegArguments(
                        inputPath: input.path,
                        outputPath: destination.path,
                        clipDuration: duration,
                        fade: fade,
                        mode: mode,
                        encoder: .libx264
                    )
                    if let inputIndex = fallback.firstIndex(of: "-i") {
                        fallback.insert(contentsOf: ["-ss", Timecode.formatFFmpeg(start)], at: inputIndex)
                    }
                    let retry = try session.run(executable: ffmpeg, arguments: fallback)
                    if retry.exitCode == 0, FileManager.default.fileExists(atPath: destination.path) {
                        progress(ExportProgress(fraction: 1, status: "Saved \(destination.lastPathComponent)"))
                        return destination
                    }
                }
                throw CozyClipError.exportFailed(Self.friendlyToolError(result, fallback: "ffmpeg could not encode the clip."))
            }
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw error
        }
        progress(ExportProgress(fraction: 1, status: "Saved \(destination.lastPathComponent)"))
        return destination
    }

    public func encodeLocalFile(
        input: URL,
        output: URL,
        clipDuration: Double,
        fade: FadeSettings,
        mode: ExportMode
    ) throws {
        guard let ffmpeg = tools.ffmpeg else {
            throw CozyClipError.missingTools(tools.statusText)
        }
        try encode(
            ffmpeg: ffmpeg,
            input: input,
            output: output,
            clipDuration: clipDuration,
            fade: fade,
            mode: mode,
            progress: { _ in },
            request: nil
        )
    }

    private func encode(
        ffmpeg: String,
        input: URL,
        output: URL,
        clipDuration: Double,
        fade: FadeSettings,
        mode: ExportMode,
        progress: @escaping @Sendable (ExportProgress) -> Void,
        request: ExportRequest?
    ) throws {
        let encoders: [VideoEncoder] = mode.isAudioOnly ? [.libx264] : [.videotoolbox, .libx264]
        var lastError = "Encoding failed."

        for encoder in encoders {
            if session.isCancelled { throw CozyClipError.cancelled }
            if FileManager.default.fileExists(atPath: output.path) {
                try? FileManager.default.removeItem(at: output)
            }

            var arguments = CommandBuilder.ffmpegArguments(
                inputPath: input.path,
                outputPath: output.path,
                clipDuration: clipDuration,
                fade: fade,
                mode: mode,
                encoder: encoder
            )

            if case .videoMP4 = mode, fade.clampedDuration(forClipDuration: clipDuration) > 0,
               !MediaProbe.hasAudioStream(path: input.path, ffprobe: tools.ffprobe, ffmpeg: ffmpeg) {
                arguments = arguments.filter { $0 != "-af" && !$0.contains("afade=") }
            }

            let status = request.map(encodeStatus(for:)) ?? "Encoding…"
            let result = try session.run(
                executable: ffmpeg,
                arguments: arguments,
                onStdoutLine: { line in
                    if let seconds = ProgressParser.ffmpegOutTimeSeconds(from: line) {
                        let encodeFraction = min(max(seconds / max(clipDuration, 0.05), 0), 1)
                        progress(ExportProgress(fraction: 0.70 + encodeFraction * 0.28, status: status))
                    }
                }
            )

            if result.exitCode == 0, FileManager.default.fileExists(atPath: output.path) {
                return
            }

            lastError = Self.friendlyToolError(result, fallback: "ffmpeg could not encode the clip.")
            if mode.isAudioOnly {
                break
            }
        }

        throw CozyClipError.exportFailed(lastError)
    }

    private func ytdlpArguments(_ arguments: [String]) -> [String] {
        CommandBuilder.withFFmpegLocation(arguments, ffmpegPath: tools.ffmpeg)
    }

    private func downloadStatus(for request: ExportRequest) -> String {
        if request.trim.isFullRange {
            return "Downloading \(request.mode.displayName)…"
        }
        return "Downloading trimmed \(request.mode.displayName)…"
    }

    private func encodeStatus(for request: ExportRequest) -> String {
        let fadeDuration = request.fade.clampedDuration(forClipDuration: request.trim.duration)
        if request.mode.isAudioOnly {
            if fadeDuration > 0 {
                return "Trimming & encoding \(request.mode.displayName) (\(Self.fadeLabel(fadeDuration)) audio fade)…"
            }
            return "Trimming & encoding \(request.mode.displayName)…"
        }
        if fadeDuration > 0 {
            return "Trimming & encoding MP4 (\(Self.fadeLabel(fadeDuration)) fade to black)…"
        }
        return "Trimming & encoding MP4…"
    }

    private static func fadeLabel(_ duration: Double) -> String {
        if abs(duration - 0.5) < 0.01 { return "0.5s" }
        if abs(duration - 1.0) < 0.01 { return "1s" }
        if abs(duration - 2.0) < 0.01 { return "2s" }
        return String(format: "%.1fs", duration)
    }

    private func uniqueDestination(directory: URL, filename: String) -> URL {
        let base = (filename as NSString).deletingPathExtension
        let ext = (filename as NSString).pathExtension
        var candidate = directory.appendingPathComponent(filename)
        var index = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(base) \(index).\(ext)")
            index += 1
        }
        return candidate
    }

    private static func firstMediaFile(in directory: URL) -> URL? {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles])) ?? []
        let media = files.filter { url in
            let ext = url.pathExtension.lowercased()
            return ["mp4", "m4a", "webm", "mkv", "mov", "mp3", "wav", "opus"].contains(ext)
        }
        return media.sorted { lhs, rhs in
            let lSize = (try? lhs.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            let rSize = (try? rhs.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return lSize > rSize
        }.first
    }

    private static func friendlyToolError(_ result: ProcessResult, fallback: String) -> String {
        let blob = (result.stderr + "\n" + result.stdout)
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("[download]") }
        let joined = blob.joined(separator: "\n")
        if joined.contains("Sign in to confirm") || joined.contains("HTTP Error 429") || joined.contains("Too Many Requests") {
            return "YouTube blocked this request from this network. Try again later, or update yt-dlp."
        }
        if let last = blob.last {
            return String(last.prefix(240))
        }
        return fallback
    }
}
