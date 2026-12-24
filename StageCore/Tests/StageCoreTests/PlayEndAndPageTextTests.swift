import XCTest
import CoreGraphics
import CoreText
@testable import StageCore

/// HT2: the web page draws its words in the player's colour, and the player's clock stops at a reel's end on its own.
final class PlayEndAndPageTextTests: XCTestCase {

    // MARK: the page's text colour (BACKLOG export-card-text-colour)

    /// The darkest colour the player's own drawing puts in a card's words, as `#rrggbb`. The player draws through
    /// `HouseText.drawCard`; CoreText draws in the line's own colour, which is black (the context's plum fill isn't used).
    func playersTextColour() throws -> String {
        let view = CGRect(x: 0, y: 0, width: 640, height: 360)
        let card = HouseCard(title: "Plan 9", lines: ["from Outer Space"])
        let lay = HouseText.cardLayout(view: view, card: card)
        let w = 640, h = 360
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)          // y down, as the player draws
        HouseText.drawCard(lay, view: view, in: ctx)
        // the darkest pixel inside the title's line box (the border lies outside it)
        let box = try XCTUnwrap(lay.lines.first).rect.integral
        var best = (sum: Int.max, rgb: (0, 0, 0))
        for y in max(0, Int(box.minY))..<min(h, Int(box.maxY)) {
            for x in max(0, Int(box.minX))..<min(w, Int(box.maxX)) {
                let p = 4 * (y * w + x)
                let s = Int(buf[p]) + Int(buf[p + 1]) + Int(buf[p + 2])
                if s < best.sum { best = (s, (Int(buf[p]), Int(buf[p + 1]), Int(buf[p + 2]))) }
            }
        }
        return String(format: "#%02x%02x%02x", best.rgb.0, best.rgb.1, best.rgb.2)
    }

    /// The fill the page's stylesheet gives every word in the frame (`#stage text`), as `#rrggbb`.
    func pagesTextColour() throws -> String {
        let css = String(decoding: try ReelExport.resource("player", "css"), as: UTF8.self)
        let rule = try XCTUnwrap(css.range(of: "#stage text{").map { css[$0.upperBound...].prefix { $0 != "}" } })
        let fill = try XCTUnwrap(rule.split(separator: ";").first { $0.hasPrefix("fill:") }).dropFirst(5)
        var hex = String(fill).lowercased()
        if hex.count == 4 { hex = "#" + hex.dropFirst().map { "\($0)\($0)" }.joined() }   // #000 -> #000000
        return hex
    }

    /// The words on the page are the colour the player draws them: black, not plum (HT2). Before HT2 the page's
    /// stylesheet gave them `#2a1633`, and check-export failed on Plan 9's trailer card.
    func testThePageDrawsWordsInThePlayersColour() throws {
        let player = try playersTextColour()
        XCTAssertEqual(player, "#000000", "the player draws a card's words black")
        XCTAssertEqual(try pagesTextColour(), player, "the page draws them the same colour")
    }

    /// No other rule in the frame gives the words their own fill: card, caption and balloon words are all plain
    /// `<text>` in a `tx` group, which sets only stroke joins.
    func testNoOtherRuleColoursThePagesWords() throws {
        let css = String(decoding: try ReelExport.resource("player", "css"), as: UTF8.self)
        let tx = try XCTUnwrap(css.range(of: "#stage .tx{").map { css[$0.upperBound...].prefix { $0 != "}" } })
        XCTAssertFalse(tx.contains("fill"), "the text group sets no fill")
        // of all the stylesheet's rules, the only one that selects text and gives a fill is `#stage text`
        let rules = try NSRegularExpression(pattern: "([^{}]+)\\{([^}]*)\\}")
        let textFills = rules.matches(in: css, range: NSRange(css.startIndex..., in: css)).compactMap { m -> String? in
            let sel = String(css[Range(m.range(at: 1), in: css)!]).trimmingCharacters(in: .whitespacesAndNewlines)
            let body = String(css[Range(m.range(at: 2), in: css)!])
            return sel.range(of: "\\btext\\b", options: .regularExpression) != nil && body.contains("fill:") ? sel : nil
        }
        XCTAssertEqual(textFills, ["#stage text"], "no other rule colours the words")
        let card = ReelExport.SVGText.card(HouseText.cardLayout(view: CGRect(x: 0, y: 0, width: 640, height: 360),
                                                                 card: HouseCard(title: "Plan 9")),
                                           view: CGRect(x: 0, y: 0, width: 640, height: 360))
        XCTAssertFalse(card.contains("<text class"), "the card's words carry no class")
        XCTAssertFalse(card.contains("fill="), "nor a fill of their own")
    }

    // MARK: the player's clock at the end (BACKLOG player-runs-past-end)

    let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)

    func testTheTimeIsClampedToTheReel() {
        var c = PlayClock(total: 13.5, at: 10.5)
        c.play(at: t0)
        XCTAssertEqual(c.time(at: t0.addingTimeInterval(1)), 11.5, accuracy: 1e-9)
        XCTAssertEqual(c.time(at: t0.addingTimeInterval(3)), 13.5, accuracy: 1e-9, "at the end")
        XCTAssertEqual(c.time(at: t0.addingTimeInterval(600)), 13.5, accuracy: 1e-9, "never past it")
        XCTAssertTrue(c.reachedEnd(at: t0.addingTimeInterval(3)))
        XCTAssertFalse(c.reachedEnd(at: t0.addingTimeInterval(2.9)))
    }

    /// Asking the time doesn't stop the clock or change it: the stop is its own step, so it can come on time with
    /// nothing drawing. (Before HT2, the only stop was inside the player's `now(_:)`, run when a frame was drawn.)
    func testAskingTheTimeChangesNothing() {
        var c = PlayClock(total: 13.5, at: 10.5)
        c.play(at: t0)
        let before = c
        _ = c.time(at: t0.addingTimeInterval(60))
        _ = c.reachedEnd(at: t0.addingTimeInterval(60))
        XCTAssertEqual(c, before)
    }

    func testTheClockSaysWhenItReachesTheEnd() {
        var c = PlayClock(total: 13.5, at: 10.5)
        XCTAssertNil(c.secondsToEnd(at: t0), "stopped: no end due")
        c.play(at: t0)
        XCTAssertEqual(c.secondsToEnd(at: t0)!, 3, accuracy: 1e-9)
        XCTAssertEqual(c.secondsToEnd(at: t0.addingTimeInterval(1))!, 2, accuracy: 1e-9)
        c.setSpeed(2, at: t0.addingTimeInterval(1))
        XCTAssertEqual(c.secondsToEnd(at: t0.addingTimeInterval(1))!, 1, accuracy: 1e-9, "at 2x, half the time")
        c.seek(to: 13.5, at: t0.addingTimeInterval(1))
        XCTAssertEqual(c.secondsToEnd(at: t0.addingTimeInterval(1))!, 0, accuracy: 1e-9, "a seek to the end is due at once")
    }

    /// At the end: stopped, the time reads the reel's length, and it stays there however late it's asked.
    func testStoppedAtTheEndItHolds() {
        var c = PlayClock(total: 13.5, at: 10.5)
        c.play(at: t0)
        c.stopAtEnd()
        XCTAssertFalse(c.playing)
        XCTAssertEqual(c.time(at: t0), 13.5)
        XCTAssertEqual(c.time(at: t0.addingTimeInterval(3600)), 13.5)
        XCTAssertNil(c.secondsToEnd(at: t0))
    }

    /// Play at the end starts the reel again from the beginning (the player's rule since 0.1.0, kept); Play anywhere
    /// else carries on from there.
    func testPlayAtTheEndStartsAgain() {
        var c = PlayClock(total: 13.5, at: 5)
        XCTAssertFalse(c.play(at: t0), "from the middle: no restart")
        XCTAssertEqual(c.time(at: t0), 5)
        c.pause(at: t0.addingTimeInterval(1))
        XCTAssertEqual(c.time(at: t0.addingTimeInterval(9)), 6, accuracy: 1e-9, "paused: holds")
        c.stopAtEnd()
        XCTAssertTrue(c.play(at: t0.addingTimeInterval(10)), "at the end: restart")
        XCTAssertEqual(c.time(at: t0.addingTimeInterval(10)), 0)
        XCTAssertEqual(c.time(at: t0.addingTimeInterval(11)), 1, accuracy: 1e-9)
    }

    /// The player's stop, set from a running clock, comes when the clock reaches the end, with nothing asking the time.
    func testTheStopComesWithNoOneAskingTheTime() {
        var c = PlayClock(total: 13.5, at: 13.3)
        let start = Date()
        c.play(at: start)
        let reached = expectation(description: "the end")
        var at: Date?
        let timer = PlayEndTimer(queue: .main) { at = Date(); reached.fulfill() }
        timer.set(c, now: start)
        wait(for: [reached], timeout: 5)
        let late = try! XCTUnwrap(at).timeIntervalSince(start)
        XCTAssertGreaterThanOrEqual(late, 0.19, "not before the end")
        XCTAssertTrue(c.reachedEnd(at: at!), "the clock is at the end when the stop comes")
    }

    /// A pause, or a new stop, cancels the last one.
    func testAPauseCancelsTheStop() {
        var c = PlayClock(total: 13.5, at: 13.4)
        c.play(at: Date())
        let none = expectation(description: "no stop")
        none.isInverted = true
        let timer = PlayEndTimer(queue: .main) { none.fulfill() }
        timer.set(c)
        c.pause(at: Date())
        timer.set(c)                       // stopped: cancels
        wait(for: [none], timeout: 0.4)
    }

    /// SL1's coast reel ends on a coast with `ends: "cut"`. What the player holds at the end is the frame at the reel's
    /// length; this checks that frame is drawn (not blank) and is the same picture as just before it. The clock's
    /// stop itself is in the tests above and in the Debug app (HT2's hand-back).
    func testACoastThatEndsOnACutHoldsItsLastFrame() throws {
        let url = ReelExportTests.houseReels.appendingPathComponent("sl1-coast.reel")
        let reel = try HouseReel(path: url.path)
        let last = try XCTUnwrap(reel.plans.last)
        XCTAssertTrue(try String(contentsOf: url, encoding: .utf8).contains("\"cut\""), "the fixture still ends on a cut")
        let atEnd = try HouseReel.render(last, t: last.duration, recipes: reel.recipes)
        let before = try HouseReel.render(last, t: max(0, last.duration - 0.05), recipes: reel.recipes)
        XCTAssertFalse(atEnd.marks.isEmpty, "the frame at the end is drawn")
        XCTAssertEqual(atEnd.marks.count, before.marks.count, "and is the same picture as just before it")
    }
}
