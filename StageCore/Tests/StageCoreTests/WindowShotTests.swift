import XCTest
import CoreGraphics
@testable import StageCore

/// The release checks' window-shot reader (AC3, D-0082): it finds the player's picture by its black border and
/// compares only what is inside it with a still, within a tolerance.
final class WindowShotTests: XCTestCase {
    /// A window-like picture: grey chrome, a dark band like a toolbar, and the picture `still` inside a black border
    /// `border` pixels wide drawn over its edge, at `box` (y from the top).
    func shot(width: Int = 900, height: Int = 700, box: CGRect, border: Int = 4, still: CGImage? = nil,
              darkBand: Bool = true, clearFrame: Int = 0) -> CGImage {
        let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0.9, green: 0.9, blue: 0.9, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        // CoreGraphics' y is up; the box is given from the top
        let r = CGRect(x: box.minX, y: CGFloat(height) - box.maxY, width: box.width, height: box.height)
        if clearFrame > 0 {                            // a transparent frame round the shot, as the window's chrome
            let f = CGFloat(clearFrame), W = CGFloat(width), H = CGFloat(height)
            for r in [CGRect(x: 0, y: H - f, width: W, height: f), CGRect(x: 0, y: 0, width: W, height: f),
                      CGRect(x: 0, y: 0, width: f, height: H), CGRect(x: W - f, y: 0, width: f, height: H)] { ctx.clear(r) }
        }
        if darkBand {                                  // two long dark bands, full width: a naive finder makes them a rectangle
            ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            ctx.fill(CGRect(x: 0, y: CGFloat(height) - 20, width: CGFloat(width), height: 3))
            ctx.fill(CGRect(x: 0, y: 10, width: CGFloat(width), height: 3))
        }
        if let still { ctx.draw(still, in: r) }
        ctx.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        ctx.setLineWidth(CGFloat(border))
        ctx.stroke(r.insetBy(dx: CGFloat(border) / 2, dy: CGFloat(border) / 2))
        return ctx.makeImage()!
    }

    /// A still with some shape to it: a sky, a ground and a red block.
    func still(_ w: Int, _ h: Int, shift: CGFloat = 0) -> CGImage {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0.6, green: 0.75, blue: 0.95, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setFillColor(CGColor(red: 0.4, green: 0.6, blue: 0.3, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h / 3))
        ctx.setFillColor(CGColor(red: 0.8, green: 0.1, blue: 0.1, alpha: 1))
        ctx.fill(CGRect(x: CGFloat(w) * 0.3 + shift, y: CGFloat(h) * 0.3, width: CGFloat(w) * 0.2, height: CGFloat(h) * 0.3))
        return ctx.makeImage()!
    }

    func testFindsTheBorderNotTheToolbar() {
        let box = CGRect(x: 120, y: 80, width: 600, height: 400)
        let p = WindowShot.Pixels(shot(box: box, still: still(600, 400)))!
        XCTAssertEqual(WindowShot.border(p), box)
    }

    func testTransparentPartsAreNotBlack() {
        // a window's shot leaves the system's parts transparent (0, 0, 0, 0): a transparent frame round the whole shot
        // is a rectangle of "black" runs, larger than the picture, if alpha is not looked at (AC3's first run)
        let box = CGRect(x: 120, y: 80, width: 600, height: 400)
        let p = WindowShot.Pixels(shot(box: box, still: still(600, 400), darkBand: false, clearFrame: 30))!
        XCTAssertEqual(WindowShot.border(p), box)
        XCTAssertFalse(p.dark(5, 5), "a transparent pixel is not the border's black")
        XCTAssertTrue(p.dark(Int(box.minX) + 1, Int(box.midY)), "the border itself is")
    }

    func testNoPictureNoBorder() {
        let p = WindowShot.Pixels(shot(box: CGRect(x: 120, y: 80, width: 600, height: 400), border: 0))!
        XCTAssertNil(WindowShot.border(p))
    }

    func testTheSameStillMatchesClosely() {
        let box = CGRect(x: 120, y: 80, width: 600, height: 400)
        let c = WindowShot.compare(shot: shot(box: box, still: still(600, 400))) { w, h in self.still(w, h) }
        XCTAssertEqual(c?.picture, box)
        XCTAssertLessThan(c?.mean ?? 99, 0.5)
        XCTAssertLessThan(c?.over32 ?? 1, 0.001)
    }

    func testADifferentStillDoesNot() {
        let box = CGRect(x: 120, y: 80, width: 600, height: 400)
        let c = WindowShot.compare(shot: shot(box: box, still: still(600, 400))) { w, h in self.still(w, h, shift: 150) }
        XCTAssertGreaterThan(c?.over32 ?? 0, 0.05)
        XCTAssertGreaterThan(c?.mean ?? 0, 6)
    }

    func testAStillAPixelOffInSizeIsFitted() {
        let box = CGRect(x: 50, y: 60, width: 601, height: 399)
        let c = WindowShot.compare(shot: shot(box: box, still: still(601, 399))) { w, _ in self.still(w, 400) }
        XCTAssertLessThan(c?.mean ?? 99, 1.5)
    }
}
