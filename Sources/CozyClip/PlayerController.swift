import AVFoundation
import CozyClipCore
import Combine
import Foundation

@MainActor
final class PlayerController: ObservableObject {
    @Published var isPlaying = false
    @Published var currentTime: Double = 0
    @Published var isMuted = false
    @Published var isReady = false
    @Published var loadError: String?
    @Published var previewStatus = "Loading preview…"

    let player = AVPlayer()
    var onRemotePreviewFailed: (() -> Void)?

    private var timeObserver: Any?
    private var statusObserver: NSKeyValueObservation?
    private var readyTimeout: DispatchWorkItem?
    private var playback = TrimPlaybackState()
    private var loadGeneration = 0
    private var seekGeneration = 0
    private var currentURL: URL?
    private var pendingPlay = false

    init() {
        player.actionAtItemEnd = .pause
        player.automaticallyWaitsToMinimizeStalling = true
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.05, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor in
                self?.handleTick(time.seconds)
            }
        }
    }

    deinit {
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
    }

    func load(url: URL, headers: [String: String], duration: Double) {
        loadGeneration += 1
        let generation = loadGeneration
        pendingPlay = false
        pause()
        isReady = false
        loadError = nil
        previewStatus = url.isFileURL ? "Loading preview…" : "Loading YouTube preview…"
        currentTime = 0
        currentURL = url
        playback = TrimPlaybackState(trimStart: 0, trimEnd: duration, currentTime: 0)
        readyTimeout?.cancel()

        var options: [String: Any] = [:]
        if !url.isFileURL {
            options["AVURLAssetHTTPHeaderFieldsKey"] = PreviewStreamSelector.mergedHeaders(headers)
        }
        let asset = AVURLAsset(url: url, options: options)
        let item = AVPlayerItem(asset: asset)
        statusObserver = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            Task { @MainActor in
                guard let self, self.loadGeneration == generation else { return }
                switch item.status {
                case .readyToPlay:
                    self.readyTimeout?.cancel()
                    self.isReady = true
                    self.loadError = nil
                    self.previewStatus = "Preview ready"
                    let shouldPlay = self.pendingPlay
                    self.pendingPlay = false
                    self.seek(to: self.playback.trimStart) {
                        if shouldPlay {
                            self.play()
                        }
                    }
                case .failed:
                    self.handleLoadFailure(item.error?.localizedDescription ?? "Preview failed to load.", generation: generation)
                default:
                    break
                }
            }
        }
        player.replaceCurrentItem(with: item)
        player.isMuted = isMuted

        if !url.isFileURL {
            let timeout = DispatchWorkItem { [weak self] in
                Task { @MainActor in
                    guard let self, self.loadGeneration == generation, !self.isReady else { return }
                    self.handleLoadFailure("YouTube preview did not become playable.", generation: generation)
                }
            }
            readyTimeout = timeout
            DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: timeout)
        }
    }

    func updateTrim(start: Double, end: Double) {
        playback.updateTrim(start: start, end: end)
        if currentTime < start || currentTime > end {
            seek(to: min(max(currentTime, start), end))
        }
    }

    func togglePlayback() {
        if playback.isPlaying || isPlaying || pendingPlay {
            pause()
        } else {
            play()
        }
    }

    func play() {
        guard player.currentItem != nil else { return }
        if !isReady {
            pendingPlay = true
            _ = playback.play()
            isPlaying = true
            return
        }
        pendingPlay = false
        let live = player.currentTime().seconds
        if live.isFinite {
            playback.currentTime = live
            currentTime = live
        }
        let startTime = playback.play()
        isPlaying = true
        let playerTime = player.currentTime().seconds
        let needsSeek = playback.isSeeking || !playerTime.isFinite || abs(playerTime - startTime) > 0.04
        if needsSeek {
            seek(to: startTime) { [weak self] in
                self?.startPlayerIfNeeded()
            }
        } else {
            startPlayerIfNeeded()
        }
    }

    func pause() {
        pendingPlay = false
        playback.pause()
        player.pause()
        isPlaying = false
    }

    func toggleMute() {
        isMuted.toggle()
        player.isMuted = isMuted
    }

    func seek(to seconds: Double, completion: (() -> Void)? = nil) {
        let clamped = min(max(seconds, playback.trimStart), max(playback.trimEnd, playback.trimStart))
        currentTime = clamped
        playback.currentTime = clamped
        playback.isSeeking = true
        seekGeneration += 1
        let generation = seekGeneration
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.seekGeneration == generation else { return }
                self.playback.finishSeek(at: clamped)
                self.currentTime = clamped
                if self.playback.isPlaying {
                    self.player.play()
                }
                completion?()
            }
        }
    }

    func scrub(to seconds: Double) {
        pendingPlay = false
        playback.scrub(to: seconds)
        pause()
        seek(to: seconds)
    }

    func reset() {
        loadGeneration += 1
        seekGeneration += 1
        readyTimeout?.cancel()
        pendingPlay = false
        pause()
        player.replaceCurrentItem(with: nil)
        isReady = false
        currentTime = 0
        loadError = nil
        previewStatus = "Loading preview…"
        currentURL = nil
        playback = TrimPlaybackState()
    }

    private func handleLoadFailure(_ message: String, generation: Int) {
        guard loadGeneration == generation else { return }
        readyTimeout?.cancel()
        isReady = false
        if currentURL?.isFileURL == true {
            loadError = message
            previewStatus = message
            return
        }
        previewStatus = "Preparing a local preview…"
        loadError = nil
        onRemotePreviewFailed?()
    }

    private func startPlayerIfNeeded() {
        guard playback.isPlaying else { return }
        player.play()
        isPlaying = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self, self.playback.isPlaying, self.player.rate == 0 else { return }
            self.player.play()
            self.isPlaying = true
        }
    }

    private func handleTick(_ seconds: Double) {
        guard seconds.isFinite else { return }
        if playback.isSeeking { return }
        currentTime = min(max(seconds, playback.trimStart), max(playback.trimEnd, playback.trimStart))
        if playback.tick(seconds) {
            player.pause()
            isPlaying = false
            currentTime = playback.trimEnd
            seek(to: playback.trimEnd)
        }
    }
}
