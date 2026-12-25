import XCTest
@testable import CozyClipCore

final class FFmpegE2ETests: XCTestCase {
    func testRealFFmpegFadeAndAudioExports() throws {
        let tools = DependencyLocator.locate()
        guard let ffmpeg = tools.ffmpeg else {
            throw XCTSkip("ffmpeg is required for the end-to-end export test.")
        }

        let work = FileManager.default.temporaryDirectory
            .appendingPathComponent("CozyClipE2E-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: work) }

        let source = work.appendingPathComponent("source.mp4")
        try generateTestClip(ffmpeg: ffmpeg, output: source)

        let pipeline = ExportPipeline(tools: tools)
        let fade = FadeSettings(enabled: true, requestedDuration: 0.5)
        let clipDuration = 3.0

        let mp4 = work.appendingPathComponent("fade.mp4")
        try pipeline.encodeLocalFile(
            input: source,
            output: mp4,
            clipDuration: clipDuration,
            fade: fade,
            mode: .videoMP4
        )
        XCTAssertTrue(FileManager.default.fileExists(atPath: mp4.path))

        let startLuma = try MediaProbe.averageLuma(of: mp4.path, at: 0.02, ffmpeg: ffmpeg)
        let midLuma = try MediaProbe.averageLuma(of: mp4.path, at: 1.5, ffmpeg: ffmpeg)
        let endLuma = try MediaProbe.averageLuma(of: mp4.path, at: 2.95, ffmpeg: ffmpeg)
        XCTAssertLessThan(startLuma, 28, "Fade-in should start near black, got \(startLuma)")
        XCTAssertGreaterThan(midLuma, 40, "Middle of the clip should stay visible, got \(midLuma)")
        XCTAssertLessThan(endLuma, 28, "Fade-out should end near black, got \(endLuma)")
        XCTAssertGreaterThan(midLuma, startLuma + 15)
        XCTAssertGreaterThan(midLuma, endLuma + 15)

        let duration = try MediaProbe.durationSeconds(of: mp4.path, ffprobe: tools.ffprobe, ffmpeg: ffmpeg)
        XCTAssertEqual(duration, clipDuration, accuracy: 0.25)

        for format in AudioFormat.allCases {
            let output = work.appendingPathComponent("audio.\(format.fileExtension)")
            try pipeline.encodeLocalFile(
                input: source,
                output: output,
                clipDuration: clipDuration,
                fade: fade,
                mode: .audioOnly(format)
            )
            XCTAssertTrue(FileManager.default.fileExists(atPath: output.path), format.rawValue)
            let size = (try FileManager.default.attributesOfItem(atPath: output.path)[.size] as? NSNumber)?.intValue ?? 0
            XCTAssertGreaterThan(size, 1000, "\(format.rawValue) output was too small")
            let audioDuration = try MediaProbe.durationSeconds(of: output.path, ffprobe: tools.ffprobe, ffmpeg: ffmpeg)
            XCTAssertEqual(audioDuration, clipDuration, accuracy: 0.35, format.rawValue)
            XCTAssertTrue(MediaProbe.hasAudioStream(path: output.path, ffprobe: tools.ffprobe, ffmpeg: ffmpeg), format.rawValue)
        }

        let trimmed = work.appendingPathComponent("trimmed.mp4")
        let trim = TrimRange(start: 0.6, end: 2.2, mediaDuration: 3.0)
        _ = try pipeline.exportLocalFile(
            input: source,
            title: "Trim Check",
            trim: trim,
            fade: FadeSettings(enabled: false, requestedDuration: 1),
            mode: .videoMP4,
            destinationDirectory: work,
            progress: { _ in }
        )
        let trimmedOut = work.appendingPathComponent("Trim Check.mp4")
        XCTAssertTrue(FileManager.default.fileExists(atPath: trimmedOut.path))
        let trimmedDuration = try MediaProbe.durationSeconds(of: trimmedOut.path, ffprobe: tools.ffprobe, ffmpeg: ffmpeg)
        XCTAssertEqual(trimmedDuration, trim.duration, accuracy: 0.3)
        _ = trimmed
    }

    private func generateTestClip(ffmpeg: String, output: URL) throws {
        let session = ProcessSession()
        let result = try session.run(
            executable: ffmpeg,
            arguments: [
                "-y",
                "-f", "lavfi", "-i", "testsrc=size=320x240:rate=30:duration=3",
                "-f", "lavfi", "-i", "sine=frequency=880:duration=3",
                "-c:v", "libx264", "-pix_fmt", "yuv420p",
                "-c:a", "aac",
                "-shortest",
                output.path
            ]
        )
        XCTAssertEqual(result.exitCode, 0, result.stderr)
        XCTAssertTrue(FileManager.default.fileExists(atPath: output.path))
    }
}
