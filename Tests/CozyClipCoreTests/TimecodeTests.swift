import XCTest
@testable import CozyClipCore

final class TimecodeTests: XCTestCase {
    func testPlayerFormattingUsesTenthsAndPadding() {
        XCTAssertEqual(Timecode.formatPlayer(54.2), "00:54.2")
        XCTAssertEqual(Timecode.formatPlayer(252.0), "04:12.0")
        XCTAssertEqual(Timecode.formatPlayer(78.5), "01:18.5")
        XCTAssertEqual(Timecode.formatPlayer(3723.4), "1:02:03.4")
    }

    func testBadgeAndTickFormatting() {
        XCTAssertEqual(Timecode.formatBadge(42.0), "00:42.0")
        XCTAssertEqual(Timecode.formatBadge(36.5), "00:36.5")
        XCTAssertEqual(Timecode.formatTick(0), "0:00")
        XCTAssertEqual(Timecode.formatTick(42), "0:42")
        XCTAssertEqual(Timecode.formatTick(84), "1:24")
        XCTAssertEqual(Timecode.formatTick(3723), "1:02:03")
    }

    func testYTDLPAndFFmpegFormatting() {
        XCTAssertEqual(Timecode.formatYTDLP(78.5), "00:01:18.500")
        XCTAssertEqual(Timecode.formatYTDLP(0), "00:00:00.000")
        XCTAssertEqual(Timecode.formatFFmpeg(1.5), "1.500")
    }

    func testParsingAcceptsCommonForms() {
        XCTAssertEqual(Timecode.parse("01:18.5"), 78.5)
        XCTAssertEqual(Timecode.parse("00:54.2"), 54.2)
        XCTAssertEqual(Timecode.parse("1:02:03.4"), 3723.4)
        XCTAssertEqual(Timecode.parse("4:12"), 252)
        XCTAssertEqual(Timecode.parse("78.5"), 78.5)
        XCTAssertNil(Timecode.parse(""))
        XCTAssertNil(Timecode.parse("nope"))
        XCTAssertNil(Timecode.parse("01:99"))
    }
}
