import XCTest
@testable import CozyClipCore

final class TrimAndFadeTests: XCTestCase {
    func testTrimValidationClampsAndOrdersHandles() {
        let swapped = TrimRange.validated(start: 10, end: 4, mediaDuration: 20)
        XCTAssertEqual(swapped.start, 4, accuracy: 0.0001)
        XCTAssertEqual(swapped.end, 10, accuracy: 0.0001)

        let clamped = TrimRange.validated(start: -3, end: 40, mediaDuration: 12)
        XCTAssertEqual(clamped.start, 0, accuracy: 0.0001)
        XCTAssertEqual(clamped.end, 12, accuracy: 0.0001)
    }

    func testTrimEnforcesMinimumDuration() {
        let range = TrimRange(start: 5, end: 5.05, mediaDuration: 10)
        XCTAssertGreaterThanOrEqual(range.duration, TrimRange.minimumDuration - 0.0001)
        XCTAssertLessThanOrEqual(range.end, 10)
    }

    func testMovingHandlesKeepsOrder() {
        let current = TrimRange(start: 2, end: 8, mediaDuration: 10)
        let movedIn = TrimRange.movingIn(9, current: current)
        XCTAssertLessThan(movedIn.start, movedIn.end)
        XCTAssertEqual(movedIn.end, 8, accuracy: 0.0001)

        let movedOut = TrimRange.movingOut(1, current: current)
        XCTAssertGreaterThan(movedOut.end, movedOut.start)
        XCTAssertEqual(movedOut.start, 2, accuracy: 0.0001)
    }

    func testFullRangeDetection() {
        let full = TrimRange(start: 0, end: 30, mediaDuration: 30)
        XCTAssertTrue(full.isFullRange)
        let trimmed = TrimRange(start: 2, end: 10, mediaDuration: 30)
        XCTAssertFalse(trimmed.isFullRange)
    }

    func testFadeDurationClampsWhenClipIsShort() {
        let fade = FadeSettings(enabled: true, requestedDuration: 2)
        XCTAssertEqual(fade.clampedDuration(forClipDuration: 10), 2, accuracy: 0.0001)
        XCTAssertEqual(fade.clampedDuration(forClipDuration: 1.5), 0.75, accuracy: 0.0001)
        XCTAssertEqual(fade.clampedDuration(forClipDuration: 0.4), 0.2, accuracy: 0.0001)

        let disabled = FadeSettings(enabled: false, requestedDuration: 1)
        XCTAssertEqual(disabled.clampedDuration(forClipDuration: 10), 0, accuracy: 0.0001)
    }

    func testFadeDurationSnapsToAllowedPills() {
        XCTAssertEqual(FadeSettings.normalizedDuration(0.6), 0.5)
        XCTAssertEqual(FadeSettings.normalizedDuration(1.1), 1.0)
        XCTAssertEqual(FadeSettings.normalizedDuration(1.8), 2.0)
    }
}
