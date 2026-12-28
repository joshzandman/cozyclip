import XCTest
@testable import CozyClipCore

final class DependencyLocatorTests: XCTestCase {
    func testBundledBinariesArePreferredOverHomebrewAndPATH() throws {
        let bundled = try makeToolDirectory(named: "bundled")
        let pathDir = try makeToolDirectory(named: "path")
        defer {
            try? FileManager.default.removeItem(at: bundled)
            try? FileManager.default.removeItem(at: pathDir)
        }

        let tools = DependencyLocator.locate(
            environment: ["PATH": pathDir.path],
            bundledBinDirectory: bundled
        )

        XCTAssertEqual(tools.ytdlp, bundled.appendingPathComponent("yt-dlp").path)
        XCTAssertEqual(tools.ffmpeg, bundled.appendingPathComponent("ffmpeg").path)
        XCTAssertEqual(tools.ffprobe, bundled.appendingPathComponent("ffprobe").path)
        XCTAssertEqual(tools.ffmpegDirectory, bundled.path)
        XCTAssertTrue(tools.isReady)
    }

    func testFallsBackWhenBundledBinariesAreMissing() throws {
        let missingBundle = FileManager.default.temporaryDirectory
            .appendingPathComponent("CozyClipMissingBin-\(UUID().uuidString)", isDirectory: true)
        let pathDir = try makeToolDirectory(named: "fallback")
        defer { try? FileManager.default.removeItem(at: pathDir) }

        let ffmpeg = DependencyLocator.find(
            "ffmpeg",
            environment: ["PATH": pathDir.path],
            bundledBinDirectory: missingBundle
        )
        XCTAssertNotNil(ffmpeg)
        XCTAssertFalse(ffmpeg?.hasPrefix(missingBundle.path) ?? true)
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: ffmpeg ?? ""))

        let uniqueName = "cozyclip-test-tool-\(UUID().uuidString)"
        let uniqueBinary = pathDir.appendingPathComponent(uniqueName)
        try "#!/bin/sh\nexit 0\n".write(to: uniqueBinary, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: uniqueBinary.path)

        XCTAssertEqual(
            DependencyLocator.find(
                uniqueName,
                environment: ["PATH": pathDir.path],
                bundledBinDirectory: missingBundle
            ),
            uniqueBinary.path
        )
    }

    func testBundledBinaryPathUsesResourcesBinLayout() {
        let resourceURL = URL(fileURLWithPath: "/Applications/CozyClip.app/Contents/Resources", isDirectory: true)
        XCTAssertEqual(
            DependencyLocator.bundledBinaryPath(named: "yt-dlp", resourceURL: resourceURL),
            "/Applications/CozyClip.app/Contents/Resources/bin/yt-dlp"
        )
        XCTAssertEqual(
            DependencyLocator.bundledBinaryPath(named: "ffmpeg", resourceURL: resourceURL),
            "/Applications/CozyClip.app/Contents/Resources/bin/ffmpeg"
        )
        XCTAssertEqual(
            DependencyLocator.bundledBinaryPath(named: "ffprobe", resourceURL: resourceURL),
            "/Applications/CozyClip.app/Contents/Resources/bin/ffprobe"
        )
        XCTAssertEqual(
            DependencyLocator.bundledBinDirectory(resourceURL: resourceURL)?.path,
            "/Applications/CozyClip.app/Contents/Resources/bin"
        )
    }

    private func makeToolDirectory(named label: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CozyClipTools-\(label)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for name in ["yt-dlp", "ffmpeg", "ffprobe"] {
            let file = directory.appendingPathComponent(name)
            try "#!/bin/sh\nexit 0\n".write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }
        return directory
    }
}
