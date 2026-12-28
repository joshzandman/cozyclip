import XCTest
@testable import CozyClipCore

final class PlaybackAndPreviewTests: XCTestCase {
    func testPlayAtOrPastOutJumpsToIn() {
        var state = TrimPlaybackState(trimStart: 2, trimEnd: 8, currentTime: 8)
        let start = state.play()
        XCTAssertEqual(start, 2, accuracy: 0.0001)
        XCTAssertTrue(state.isPlaying)
        XCTAssertTrue(state.isSeeking)
        XCTAssertEqual(state.currentTime, 2, accuracy: 0.0001)
    }

    func testPlayBeforeInJumpsToIn() {
        var state = TrimPlaybackState(trimStart: 3, trimEnd: 9, currentTime: 1)
        XCTAssertEqual(state.play(), 3, accuracy: 0.0001)
        XCTAssertTrue(state.isSeeking)
    }

    func testPlayNearOutJumpsToIn() {
        var state = TrimPlaybackState(trimStart: 0, trimEnd: 5, currentTime: 4.94)
        XCTAssertEqual(state.play(), 0, accuracy: 0.0001)
        XCTAssertTrue(state.isSeeking)
    }

    func testPlayInsideRangeKeepsPlayhead() {
        var state = TrimPlaybackState(trimStart: 2, trimEnd: 8, currentTime: 4.5)
        XCTAssertEqual(state.play(), 4.5, accuracy: 0.0001)
        XCTAssertFalse(state.isSeeking)
        XCTAssertTrue(state.isPlaying)
    }

    func testTickPausesAtOutOnlyWhilePlaying() {
        var paused = TrimPlaybackState(trimStart: 0, trimEnd: 5, currentTime: 4.99, isPlaying: false)
        XCTAssertFalse(paused.tick(4.99))
        XCTAssertFalse(paused.isPlaying)

        var playing = TrimPlaybackState(trimStart: 0, trimEnd: 5, currentTime: 4.2, isPlaying: true)
        XCTAssertFalse(playing.tick(4.2))
        XCTAssertTrue(playing.tick(4.98))
        XCTAssertFalse(playing.isPlaying)
        XCTAssertEqual(playing.currentTime, 5, accuracy: 0.0001)
    }

    func testTickDoesNotPauseWhileSeekingAfterOutDrag() {
        var state = TrimPlaybackState(trimStart: 1, trimEnd: 6, currentTime: 6, isPlaying: true, isSeeking: true)
        XCTAssertFalse(state.tick(6))
        XCTAssertTrue(state.isPlaying)
    }

    func testScrubPausesPlayback() {
        var state = TrimPlaybackState(trimStart: 0, trimEnd: 10, currentTime: 3, isPlaying: true)
        state.scrub(to: 7)
        XCTAssertFalse(state.isPlaying)
        XCTAssertTrue(state.isSeeking)
        XCTAssertEqual(state.currentTime, 7, accuracy: 0.0001)
    }

    func testReplayAfterPauseAtOut() {
        var state = TrimPlaybackState(trimStart: 1.5, trimEnd: 4, currentTime: 2, isPlaying: true)
        XCTAssertTrue(state.tick(4))
        state.finishSeek(at: 4)
        XCTAssertEqual(state.play(), 1.5, accuracy: 0.0001)
        XCTAssertTrue(state.isPlaying)
    }

    func testPreviewSelectorPrefersProgressiveH264AACAndRejectsWebM() {
        let formats: [[String: Any]] = [
            [
                "format_id": "247",
                "url": "https://example.com/video.webm",
                "ext": "webm",
                "vcodec": "vp9",
                "acodec": "none",
                "protocol": "https",
                "height": 720
            ],
            [
                "format_id": "251",
                "url": "https://example.com/audio.webm",
                "ext": "webm",
                "vcodec": "none",
                "acodec": "opus",
                "protocol": "https"
            ],
            [
                "format_id": "18",
                "url": "https://example.com/18.mp4",
                "ext": "mp4",
                "vcodec": "avc1.42001E",
                "acodec": "mp4a.40.2",
                "protocol": "https",
                "width": 640,
                "height": 360,
                "fps": 30
            ],
            [
                "format_id": "hls-1080",
                "url": "https://example.com/index.m3u8",
                "ext": "mp4",
                "vcodec": "avc1.640028",
                "acodec": "mp4a.40.2",
                "protocol": "m3u8_native",
                "height": 1080
            ]
        ]

        let selected = PreviewStreamSelector.select(from: formats)
        XCTAssertEqual(selected?.formatID, "18")
        XCTAssertEqual(selected?.url.absoluteString, "https://example.com/18.mp4")
        XCTAssertFalse(selected?.isHLS ?? true)
        XCTAssertEqual(selected?.headers["Referer"], "https://www.youtube.com/")
        XCTAssertFalse(PreviewStreamSelector.isAVPlayerCompatible(ext: "webm", vcodec: "vp9", acodec: "opus", protocolName: "https"))
        XCTAssertTrue(PreviewStreamSelector.isAVPlayerCompatible(ext: "mp4", vcodec: "avc1.42001E", acodec: "mp4a.40.2", protocolName: "https"))
        XCTAssertTrue(PreviewStreamSelector.isAVPlayerCompatible(ext: "mp4", vcodec: "avc1.4d401f", acodec: "mp4a.40.2", protocolName: "m3u8_native"))
    }

    func testPreviewSelectorFallsBackToHLSWhenNoProgressiveMP4() {
        let formats: [[String: Any]] = [
            [
                "format_id": "313",
                "url": "https://example.com/vp9.webm",
                "ext": "webm",
                "vcodec": "vp9",
                "acodec": "none",
                "protocol": "https",
                "height": 2160
            ],
            [
                "format_id": "hls-720",
                "url": "https://example.com/720.m3u8",
                "ext": "mp4",
                "vcodec": "avc1.4d401f",
                "acodec": "mp4a.40.2",
                "protocol": "m3u8_native",
                "height": 720,
                "http_headers": ["User-Agent": "TestAgent"]
            ]
        ]
        let selected = PreviewStreamSelector.select(from: formats)
        XCTAssertEqual(selected?.formatID, "hls-720")
        XCTAssertTrue(selected?.isHLS ?? false)
        XCTAssertEqual(selected?.headers["User-Agent"], "TestAgent")
    }

    func testMergedHeadersDropNavigationHeadersAndKeepMediaHeaders() {
        let merged = PreviewStreamSelector.mergedHeaders([
            "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
            "SEC-FETCH-MODE": "navigate",
            "Sec-Fetch-Dest": "document",
            "sec-fetch-site": "none",
            "User-Agent": "TestAgent",
            "Referer": "https://www.youtube.com/",
            "Accept-Language": "en-US,en;q=0.9",
            "Cookie": "VISITOR_INFO1_LIVE=abc"
        ])

        XCTAssertNil(merged["Accept"])
        XCTAssertNil(merged["SEC-FETCH-MODE"])
        XCTAssertNil(merged["Sec-Fetch-Dest"])
        XCTAssertNil(merged["sec-fetch-site"])
        XCTAssertFalse(merged.keys.contains { $0.lowercased() == "accept" })
        XCTAssertFalse(merged.keys.contains { $0.lowercased().hasPrefix("sec-fetch-") })
        XCTAssertEqual(merged["User-Agent"], "TestAgent")
        XCTAssertEqual(merged["Referer"], "https://www.youtube.com/")
        XCTAssertEqual(merged["Accept-Language"], "en-US,en;q=0.9")
        XCTAssertEqual(merged["Cookie"], "VISITOR_INFO1_LIVE=abc")
    }

    func testMetadataParserMarksLocalPreviewWhenNoCompatibleStream() throws {
        let json = """
        {
          "id": "abc123",
          "title": "WebM Only",
          "duration": 12.5,
          "webpage_url": "https://www.youtube.com/watch?v=abc123",
          "formats": [
            {
              "format_id": "248",
              "url": "https://example.com/video.webm",
              "ext": "webm",
              "vcodec": "vp9",
              "acodec": "none",
              "protocol": "https",
              "height": 1080
            }
          ]
        }
        """.data(using: .utf8)!

        let metadata = try MetadataParser.parse(
            jsonData: json,
            fallbackURL: URL(string: "https://youtu.be/abc123")!
        )
        XCTAssertNil(metadata.previewURL)
        XCTAssertTrue(metadata.needsLocalPreview)
        XCTAssertEqual(metadata.duration, 12.5, accuracy: 0.0001)
    }

    func testMetadataParserUsesCompatiblePreviewStream() throws {
        let json = """
        {
          "id": "abc123",
          "title": "Playable",
          "duration": 20,
          "webpage_url": "https://www.youtube.com/watch?v=abc123",
          "formats": [
            {
              "format_id": "18",
              "url": "https://example.com/18.mp4",
              "ext": "mp4",
              "vcodec": "avc1.42001E",
              "acodec": "mp4a.40.2",
              "protocol": "https",
              "width": 640,
              "height": 360,
              "fps": 30
            }
          ]
        }
        """.data(using: .utf8)!

        let metadata = try MetadataParser.parse(
            jsonData: json,
            fallbackURL: URL(string: "https://youtu.be/abc123")!
        )
        XCTAssertEqual(metadata.previewURL?.absoluteString, "https://example.com/18.mp4")
        XCTAssertFalse(metadata.needsLocalPreview)
        XCTAssertEqual(metadata.resolutionLabel, "360p · 30fps")
    }

    func testSpacebarGateRequiresLoadedVideoAndPlainSpace() {
        XCTAssertTrue(SpacebarGate.shouldTogglePlayback(
            keyCode: 49, hasCommand: false, hasControl: false, hasOption: false, isEditingText: false, videoLoaded: true
        ))
        XCTAssertFalse(SpacebarGate.shouldTogglePlayback(
            keyCode: 49, hasCommand: false, hasControl: false, hasOption: false, isEditingText: true, videoLoaded: true
        ))
        XCTAssertFalse(SpacebarGate.shouldTogglePlayback(
            keyCode: 49, hasCommand: true, hasControl: false, hasOption: false, isEditingText: false, videoLoaded: true
        ))
        XCTAssertFalse(SpacebarGate.shouldTogglePlayback(
            keyCode: 49, hasCommand: false, hasControl: false, hasOption: false, isEditingText: false, videoLoaded: false
        ))
        XCTAssertFalse(SpacebarGate.shouldTogglePlayback(
            keyCode: 36, hasCommand: false, hasControl: false, hasOption: false, isEditingText: false, videoLoaded: true
        ))
    }

    func testPreviewDownloadAndTranscodeArguments() {
        let download = CommandBuilder.previewDownloadArguments(
            url: "https://youtu.be/dQw4w9wgGcQ",
            outputTemplate: "/tmp/preview.%(ext)s"
        )
        XCTAssertTrue(download.contains("-f"))
        XCTAssertTrue(download.joined(separator: " ").contains("height<=480"))
        XCTAssertEqual(download.last, "https://youtu.be/dQw4w9wgGcQ")

        let copy = CommandBuilder.previewTranscodeArguments(
            inputPath: "/tmp/in.mp4",
            outputPath: "/tmp/out.mp4",
            copyStreams: true
        ).joined(separator: " ")
        XCTAssertTrue(copy.contains("-c copy"))
        XCTAssertTrue(copy.contains("+faststart"))

        let encode = CommandBuilder.previewTranscodeArguments(
            inputPath: "/tmp/in.webm",
            outputPath: "/tmp/out.mp4",
            copyStreams: false
        ).joined(separator: " ")
        XCTAssertTrue(encode.contains("libx264"))
        XCTAssertTrue(encode.contains("aac"))
    }
}
