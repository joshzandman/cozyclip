import AVFoundation
import Combine
import Foundation

@MainActor
final class PlayerController: ObservableObject {
    @Published var isPlaying = false
    @Published var currentTime: Double = 0
    @Published var isMuted = false
    @Published var isReady = false
    @Published var loadError: String?

    let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObserver: NSKeyValueObservation?
    private var trimStart: Double = 0
    private var trimEnd: Double = 0

    init() {
        player.actionAtItemEnd = .pause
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
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
    }

    func load(url: URL, headers: [String: String], duration: Double) {
        pause()
        isReady = false
        loadError = nil
        currentTime = 0
        trimStart = 0
        trimEnd = duration

        var options: [String: Any] = [:]
        if !headers.isEmpty {
            options["AVURLAssetHTTPHeaderFieldsKey"] = headers
        }
        let asset = AVURLAsset(url: url, options: options)
        let item = AVPlayerItem(asset: asset)
        statusObserver = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            Task { @MainActor in
                guard let self else { return }
                switch item.status {
                case .readyToPlay:
                    self.isReady = true
                    self.seek(to: self.trimStart)
                case .failed:
                    self.isReady = false
                    self.loadError = item.error?.localizedDescription ?? "Preview failed to load."
                default:
                    break
                }
            }
        }
        player.replaceCurrentItem(with: item)
        player.isMuted = isMuted
    }

    func updateTrim(start: Double, end: Double) {
        trimStart = start
        trimEnd = end
        if currentTime < start || currentTime > end {
            seek(to: start)
        }
    }

    func togglePlayback() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        if currentTime >= trimEnd - 0.05 {
            seek(to: trimStart)
        }
        player.play()
        isPlaying = true
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

    func toggleMute() {
        isMuted.toggle()
        player.isMuted = isMuted
    }

    func seek(to seconds: Double) {
        let clamped = min(max(seconds, trimStart), max(trimEnd, trimStart))
        currentTime = clamped
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func scrub(to seconds: Double) {
        pause()
        seek(to: seconds)
    }

    func reset() {
        pause()
        player.replaceCurrentItem(with: nil)
        isReady = false
        currentTime = 0
        loadError = nil
    }

    private func handleTick(_ seconds: Double) {
        guard seconds.isFinite else { return }
        currentTime = seconds
        if isPlaying && seconds >= trimEnd - 0.03 {
            pause()
            seek(to: trimEnd)
        }
    }
}
