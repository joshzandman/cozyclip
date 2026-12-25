import AppKit
import CozyClipCore
import Foundation
import SwiftUI

enum AppPhase: Equatable {
    case empty
    case fetching
    case loaded
    case exporting
    case completed
}

@MainActor
final class AppModel: ObservableObject {
    @Published var phase: AppPhase = .empty
    @Published var urlText = ""
    @Published var metadata: MediaMetadata?
    @Published var trim = TrimRange(start: 0, end: 1, mediaDuration: 1)
    @Published var fade = FadeSettings(enabled: true, requestedDuration: 1)
    @Published var audioOnly = false
    @Published var audioFormat: AudioFormat = .mp3
    @Published var destinationFolder: URL
    @Published var tools = DependencyLocator.locate()
    @Published var errorMessage: String?
    @Published var exportProgress = ExportProgress(fraction: 0, status: "")
    @Published var completedFile: URL?
    @Published var isFetching = false

    let player = PlayerController()

    private var fetchSession: ProcessSession?
    private var pipeline: ExportPipeline?
    private var exportTask: Task<Void, Never>?
    private let progressRelay = ExportProgressRelay()

    init() {
        destinationFolder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads")
        progressRelay.model = self
        refreshTools()
        if let previewPath = Self.previewFileArgument() {
            loadLocalPreview(URL(fileURLWithPath: previewPath))
        }
    }

    private static func previewFileArgument() -> String? {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--preview-file"), args.indices.contains(index + 1) else {
            return nil
        }
        return args[index + 1]
    }

    func loadLocalPreview(_ url: URL) {
        refreshTools()
        guard tools.ffmpeg != nil else {
            errorMessage = tools.statusText
            return
        }
        do {
            let duration = try MediaProbe.durationSeconds(
                of: url.path,
                ffprobe: tools.ffprobe,
                ffmpeg: tools.ffmpeg ?? "/opt/homebrew/bin/ffmpeg"
            )
            let info = MediaProbe.videoInfo(path: url.path, ffprobe: tools.ffprobe)
            let metadata = MediaMetadata(
                id: url.lastPathComponent,
                title: url.deletingPathExtension().lastPathComponent,
                duration: duration,
                width: info.width,
                height: info.height,
                fps: info.fps,
                previewURL: url,
                previewHeaders: [:],
                webpageURL: url
            )
            applyMetadata(metadata)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    var exportMode: ExportMode {
        audioOnly ? .audioOnly(audioFormat) : .videoMP4
    }

    var windowSize: CGSize {
        switch phase {
        case .empty, .fetching:
            return CozyTheme.emptySize
        case .loaded:
            return CozyTheme.loadedSize
        case .exporting:
            return CozyTheme.progressSize
        case .completed:
            return CozyTheme.completeSize
        }
    }

    var windowTitle: String {
        if let metadata, phase != .empty {
            return "CozyClip · \(metadata.title)"
        }
        return "CozyClip"
    }

    var destinationLabel: String {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        if destinationFolder.standardizedFileURL == downloads?.standardizedFileURL {
            return "Downloads"
        }
        return destinationFolder.lastPathComponent
    }

    var fadeDurationLabel: String {
        let value = fade.requestedDuration
        if abs(value - 0.5) < 0.01 { return "0.5s" }
        if abs(value - 2) < 0.01 { return "2s" }
        return "1s"
    }

    func refreshTools() {
        tools = DependencyLocator.locate()
    }

    func fetch() {
        errorMessage = nil
        refreshTools()
        guard tools.isReady else {
            errorMessage = tools.statusText
            return
        }
        guard let url = YouTubeURL.normalize(urlText) else {
            errorMessage = CozyClipError.invalidURL.localizedDescription
            return
        }

        phase = .fetching
        isFetching = true
        let tools = self.tools
        Task {
            do {
                let metadata = try await Task.detached(priority: .userInitiated) {
                    try ExportPipeline(tools: tools).fetchMetadata(url: url)
                }.value
                applyMetadata(metadata)
            } catch {
                isFetching = false
                phase = .empty
                if (error as? CozyClipError) != .cancelled {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    func resetToEmpty() {
        cancelExport()
        player.reset()
        metadata = nil
        completedFile = nil
        errorMessage = nil
        phase = .empty
        isFetching = false
        trim = TrimRange(start: 0, end: 1, mediaDuration: 1)
    }

    func updateIn(_ time: Double) {
        trim = TrimRange.movingIn(time, current: trim)
        player.updateTrim(start: trim.start, end: trim.end)
        player.scrub(to: trim.start)
    }

    func updateOut(_ time: Double) {
        trim = TrimRange.movingOut(time, current: trim)
        player.updateTrim(start: trim.start, end: trim.end)
        player.scrub(to: trim.end)
    }

    func scrub(to time: Double) {
        let clamped = trim.clampedPlayhead(time)
        player.scrub(to: clamped)
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.directoryURL = destinationFolder
        panel.prompt = "Save Here"
        if panel.runModal() == .OK, let url = panel.url {
            destinationFolder = url
        }
    }

    func downloadClip() {
        guard let metadata else { return }
        refreshTools()
        if metadata.previewURL.isFileURL {
            guard tools.ffmpeg != nil else {
                errorMessage = tools.statusText
                return
            }
        } else {
            guard tools.isReady else {
                errorMessage = tools.statusText
                return
            }
        }

        player.pause()
        errorMessage = nil
        completedFile = nil
        phase = .exporting
        exportProgress = ExportProgress(fraction: 0.01, status: "Starting…")

        let request = ExportRequest(
            url: metadata.webpageURL.absoluteString,
            title: metadata.title,
            trim: trim,
            fade: fade,
            mode: exportMode,
            destinationDirectory: destinationFolder
        )
        let pipeline = ExportPipeline(tools: tools)
        self.pipeline = pipeline

        exportTask = Task {
            do {
                let relay = progressRelay
                let localFile = metadata.previewURL.isFileURL ? metadata.previewURL : nil
                let file = try await Task.detached(priority: .userInitiated) {
                    if let localFile {
                        return try pipeline.exportLocalFile(
                            input: localFile,
                            title: request.title,
                            trim: request.trim,
                            fade: request.fade,
                            mode: request.mode,
                            destinationDirectory: request.destinationDirectory,
                            progress: { progress in relay.publish(progress) }
                        )
                    }
                    return try pipeline.export(request) { progress in
                        relay.publish(progress)
                    }
                }.value
                completedFile = file
                phase = .completed
                exportProgress = ExportProgress(fraction: 1, status: "Saved")
            } catch {
                if (error as? CozyClipError) == .cancelled {
                    phase = .loaded
                } else {
                    phase = .loaded
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    func cancelExport() {
        pipeline?.cancel()
        exportTask?.cancel()
        pipeline = nil
        exportTask = nil
        if phase == .exporting {
            phase = metadata == nil ? .empty : .loaded
        }
    }

    func revealInFinder() {
        guard let completedFile else { return }
        NSWorkspace.shared.activateFileViewerSelecting([completedFile])
    }

    func backToEditor() {
        completedFile = nil
        phase = metadata == nil ? .empty : .loaded
    }

    private func applyMetadata(_ metadata: MediaMetadata) {
        self.metadata = metadata
        trim = TrimRange(start: 0, end: metadata.duration, mediaDuration: metadata.duration)
        player.load(url: metadata.previewURL, headers: metadata.previewHeaders, duration: metadata.duration)
        player.updateTrim(start: trim.start, end: trim.end)
        isFetching = false
        phase = .loaded
    }
}

private final class ExportProgressRelay: @unchecked Sendable {
    weak var model: AppModel?

    func publish(_ progress: ExportProgress) {
        Task { @MainActor in
            self.model?.exportProgress = progress
        }
    }
}
