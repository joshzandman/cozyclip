import XCTest
@testable import CozyClipCore

final class CommandBuilderTests: XCTestCase {
    private let trim = TrimRange(start: 42, end: 78.5, mediaDuration: 252)

    func testMetadataArguments() {
        let args = CommandBuilder.metadataArguments(url: "https://youtu.be/dQw4w9wgGcQ")
        XCTAssertTrue(args.contains("-J"))
        XCTAssertEqual(args.last, "https://youtu.be/dQw4w9wgGcQ")
    }

    func testFFmpegLocationIsForwardedToYTDLPFromBundledBin() {
        let ffmpegPath = "/Applications/CozyClip.app/Contents/Resources/bin/ffmpeg"
        let metadata = CommandBuilder.withFFmpegLocation(
            CommandBuilder.metadataArguments(url: "https://youtu.be/dQw4w9wgGcQ"),
            ffmpegPath: ffmpegPath
        )
        XCTAssertEqual(Array(metadata.prefix(2)), ["--ffmpeg-location", "/Applications/CozyClip.app/Contents/Resources/bin"])
        XCTAssertEqual(metadata.last, "https://youtu.be/dQw4w9wgGcQ")

        let preview = CommandBuilder.withFFmpegLocation(
            CommandBuilder.previewDownloadArguments(
                url: "https://youtu.be/dQw4w9wgGcQ",
                outputTemplate: "/tmp/preview.%(ext)s"
            ),
            ffmpegPath: ffmpegPath
        )
        XCTAssertEqual(Array(preview.prefix(2)), ["--ffmpeg-location", "/Applications/CozyClip.app/Contents/Resources/bin"])

        let download = CommandBuilder.withFFmpegLocation(
            CommandBuilder.downloadArguments(
                url: "https://youtu.be/dQw4w9wgGcQ",
                outputTemplate: "/tmp/source.%(ext)s",
                trim: trim,
                mode: .videoMP4
            ),
            ffmpegPath: ffmpegPath
        )
        XCTAssertEqual(Array(download.prefix(2)), ["--ffmpeg-location", "/Applications/CozyClip.app/Contents/Resources/bin"])
        XCTAssertTrue(download.contains("--download-sections"))
    }

    func testFFmpegLocationIsOmittedWhenFFmpegIsMissing() {
        let args = CommandBuilder.metadataArguments(url: "https://youtu.be/dQw4w9wgGcQ")
        XCTAssertEqual(CommandBuilder.withFFmpegLocation(args, ffmpegPath: nil), args)
        XCTAssertFalse(CommandBuilder.withFFmpegLocation(args, ffmpegPath: nil).contains("--ffmpeg-location"))
    }

    func testDownloadSectionsAreIncludedWhenTrimmed() {
        let args = CommandBuilder.downloadArguments(
            url: "https://youtu.be/dQw4w9wgGcQ",
            outputTemplate: "/tmp/source.%(ext)s",
            trim: trim,
            mode: .videoMP4
        )
        XCTAssertTrue(args.contains("--download-sections"))
        XCTAssertTrue(args.contains("*00:00:42.000-00:01:18.500"))
        XCTAssertTrue(args.contains("--merge-output-format"))
        XCTAssertTrue(args.contains("mp4"))
    }

    func testFullRangeDownloadOmitsSections() {
        let full = TrimRange(start: 0, end: 252, mediaDuration: 252)
        let args = CommandBuilder.downloadArguments(
            url: "https://youtu.be/dQw4w9wgGcQ",
            outputTemplate: "/tmp/source.%(ext)s",
            trim: full,
            mode: .videoMP4
        )
        XCTAssertFalse(args.contains("--download-sections"))
    }

    func testVideoFadeOnUsesVideotoolboxAndFadeFilters() {
        let args = CommandBuilder.ffmpegArguments(
            inputPath: "/tmp/in.mp4",
            outputPath: "/tmp/out.mp4",
            clipDuration: 36.5,
            fade: FadeSettings(enabled: true, requestedDuration: 1),
            mode: .videoMP4,
            encoder: .videotoolbox
        )
        let joined = args.joined(separator: " ")
        XCTAssertTrue(joined.contains("fade=t=in:st=0:d=1.000"))
        XCTAssertTrue(joined.contains("fade=t=out:st=35.500:d=1.000"))
        XCTAssertTrue(joined.contains("afade=t=in:st=0:d=1.000"))
        XCTAssertTrue(joined.contains("afade=t=out:st=35.500:d=1.000"))
        XCTAssertTrue(joined.contains("h264_videotoolbox"))
        XCTAssertTrue(args.contains("-progress"))
    }

    func testVideoFadeOffOmitsFadeFiltersAndLibx264FallbackExists() {
        let args = CommandBuilder.ffmpegArguments(
            inputPath: "/tmp/in.mp4",
            outputPath: "/tmp/out.mp4",
            clipDuration: 10,
            fade: FadeSettings(enabled: false, requestedDuration: 1),
            mode: .videoMP4,
            encoder: .libx264
        )
        let joined = args.joined(separator: " ")
        XCTAssertFalse(joined.contains("fade=t="))
        XCTAssertFalse(joined.contains("afade=t="))
        XCTAssertTrue(joined.contains("libx264"))
    }

    func testAudioModesCoverFadeOnAndOff() {
        for format in AudioFormat.allCases {
            let on = CommandBuilder.ffmpegArguments(
                inputPath: "/tmp/in.m4a",
                outputPath: "/tmp/out.\(format.fileExtension)",
                clipDuration: 8,
                fade: FadeSettings(enabled: true, requestedDuration: 0.5),
                mode: .audioOnly(format),
                encoder: .libx264
            ).joined(separator: " ")
            XCTAssertTrue(on.contains("-vn"), format.rawValue)
            XCTAssertTrue(on.contains("afade=t=in:st=0:d=0.500"), format.rawValue)
            XCTAssertTrue(on.contains("afade=t=out:st=7.500:d=0.500"), format.rawValue)
            XCTAssertFalse(on.contains("-vf"), format.rawValue)
            XCTAssertFalse(on.contains("fade=t=in:st=0:d=0.500,fade=t=out"), format.rawValue)

            let off = CommandBuilder.ffmpegArguments(
                inputPath: "/tmp/in.m4a",
                outputPath: "/tmp/out.\(format.fileExtension)",
                clipDuration: 8,
                fade: FadeSettings(enabled: false, requestedDuration: 1),
                mode: .audioOnly(format),
                encoder: .libx264
            ).joined(separator: " ")
            XCTAssertFalse(off.contains("afade="), format.rawValue)
        }

        XCTAssertTrue(
            CommandBuilder.audioEncoderArguments(.mp3).contains("libmp3lame")
        )
        XCTAssertTrue(
            CommandBuilder.audioEncoderArguments(.wav).contains("pcm_s16le")
        )
        XCTAssertTrue(
            CommandBuilder.audioEncoderArguments(.m4a).contains("aac")
        )
    }

    func testAudioDownloadExtractsAudio() {
        let args = CommandBuilder.downloadArguments(
            url: "https://youtu.be/dQw4w9wgGcQ",
            outputTemplate: "/tmp/source.%(ext)s",
            trim: trim,
            mode: .audioOnly(.mp3)
        )
        XCTAssertTrue(args.contains("-x"))
        XCTAssertTrue(args.contains("--audio-format"))
    }

    func testYouTubeURLNormalization() {
        XCTAssertNotNil(YouTubeURL.normalize("https://www.youtube.com/watch?v=dQw4w9wgGcQ"))
        XCTAssertNotNil(YouTubeURL.normalize("youtu.be/dQw4w9wgGcQ"))
        XCTAssertNotNil(YouTubeURL.normalize("https://youtube.com/shorts/dQw4w9wgGcQ"))
        XCTAssertNil(YouTubeURL.normalize("https://example.com/watch?v=dQw4w9wgGcQ"))
        XCTAssertNil(YouTubeURL.normalize("not a url"))
    }

    func testProgressParser() {
        XCTAssertEqual(ProgressParser.ytdlpPercent(from: "[download]  45.2% of 12.00MiB") ?? -1, 0.452, accuracy: 0.0001)
        XCTAssertEqual(ProgressParser.ffmpegOutTimeSeconds(from: "out_time_ms=2500000") ?? -1, 2.5, accuracy: 0.0001)
        XCTAssertEqual(ProgressParser.ffmpegOutTimeSeconds(from: "out_time=00:00:03.250") ?? -1, 3.25, accuracy: 0.0001)
    }
}
