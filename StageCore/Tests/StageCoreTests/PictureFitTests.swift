import XCTest
import CoreGraphics
@testable import StageCore

/// The player's picture box (D-0047): the picture's own shape, fitted in the free space, never stretched; and the
/// width a house frame is drawn at. No pixels are drawn.
final class PictureFitTests: XCTestCase {
    func assertBox(_ space: CGSize, _ image: CGSize?, _ want: CGSize, file: StaticString = #filePath, line: UInt = #line) {
        let b = PictureFit.box(space: space, image: image)
        XCTAssertEqual(b.width, want.width, accuracy: 0.001, "width", file: file, line: line)
        XCTAssertEqual(b.height, want.height, accuracy: 0.001, "height", file: file, line: line)
        XCTAssertLessThanOrEqual(b.width, space.width + 0.001, file: file, line: line)
        XCTAssertLessThanOrEqual(b.height, space.height + 0.001, file: file, line: line)
        // it fills one dimension
        XCTAssertTrue(abs(b.width - space.width) < 0.001 || abs(b.height - space.height) < 0.001, file: file, line: line)
        // never stretched: the box keeps the picture's shape
        if let i = image, i.width > 0, i.height > 0 {
            XCTAssertEqual(b.width / b.height, i.width / i.height, accuracy: 0.0001, file: file, line: line)
        }
    }

    func testFourByThreeIsAsBefore() {
        // the old rule: w = min(W, H * 4/3), h = w * 3/4
        for space in [CGSize(width: 900, height: 500), CGSize(width: 600, height: 900), CGSize(width: 800, height: 600)] {
            let oldW = min(space.width, space.height * 4 / 3)
            assertBox(space, CGSize(width: 1024, height: 768), CGSize(width: oldW, height: oldW * 3 / 4))
            assertBox(space, nil, CGSize(width: oldW, height: oldW * 3 / 4))     // no picture yet: 4:3, as before
        }
    }

    func testWideHouseFrameKeepsItsShape() {
        // Plan 9's introduction at 1280 x 770 (about 1.66:1)
        let img = CGSize(width: 1280, height: 770)
        assertBox(CGSize(width: 1000, height: 700), img, CGSize(width: 1000, height: 1000.0 * 770 / 1280))
        assertBox(CGSize(width: 1600, height: 500), img, CGSize(width: 500.0 * 1280 / 770, height: 500))
        // 1.7:1 in the old 4:3 box would have been 22% narrower than its true shape
        let old = CGSize(width: 900 * 0.75 * 4 / 3, height: 900 * 0.75)
        let new = PictureFit.box(space: CGSize(width: 1400, height: 675), image: CGSize(width: 1700, height: 1000))
        XCTAssertEqual(new.height, old.height, accuracy: 0.001)
        XCTAssertGreaterThan(new.width, old.width * 1.25)
    }

    func testTallAndSquare() {
        assertBox(CGSize(width: 800, height: 600), CGSize(width: 500, height: 1000), CGSize(width: 300, height: 600))
        assertBox(CGSize(width: 800, height: 600), CGSize(width: 700, height: 700), CGSize(width: 600, height: 600))
        assertBox(CGSize(width: 400, height: 900), CGSize(width: 700, height: 700), CGSize(width: 400, height: 400))
    }

    func testEmptyOrBadInputs() {
        XCTAssertEqual(PictureFit.box(space: .zero, image: CGSize(width: 4, height: 3)), .zero)
        XCTAssertEqual(PictureFit.box(space: CGSize(width: 100, height: -1), image: nil), .zero)
        assertBox(CGSize(width: 800, height: 300), CGSize(width: 0, height: 300), CGSize(width: 400, height: 300))
    }

    func testRenderWidthFollowsBoxAndScaleAndIsCapped() {
        XCTAssertEqual(PictureFit.renderWidth(boxWidth: 1000, scale: 2), 2000)
        XCTAssertEqual(PictureFit.renderWidth(boxWidth: 1000, scale: 1), 1000)
        XCTAssertEqual(PictureFit.renderWidth(boxWidth: 640.2, scale: 2), 1281)          // rounded up, never soft
        XCTAssertEqual(PictureFit.renderWidth(boxWidth: 5000, scale: 2), 8192)           // X1s's limit
        XCTAssertEqual(PictureFit.renderWidth(boxWidth: 3000, scale: 2, cap: 4096), 4096)
        XCTAssertEqual(PictureFit.renderWidth(boxWidth: 3000, scale: 2, cap: 99_999), 6000)
        XCTAssertEqual(PictureFit.renderWidth(boxWidth: 0.1, scale: 1), 1)
        // the player's own cap
        XCTAssertEqual(PictureFit.playerCap, 2560)
        XCTAssertEqual(PictureFit.renderWidth(boxWidth: 1021, scale: 2, cap: PictureFit.playerCap), 2042)
        XCTAssertEqual(PictureFit.renderWidth(boxWidth: 1600, scale: 2, cap: PictureFit.playerCap), 2560)
        XCTAssertNil(PictureFit.renderWidth(boxWidth: 0, scale: 2))
        XCTAssertNil(PictureFit.renderWidth(boxWidth: 500, scale: 0))
        XCTAssertNil(PictureFit.renderWidth(boxWidth: .infinity, scale: 2))
    }
}
