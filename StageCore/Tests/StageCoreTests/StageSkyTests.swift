import XCTest
@testable import StageCore

final class StageSkyTests: XCTestCase {
    func place(_ time: String, kind: String = "pass", interior: Bool = false) -> PlaceSpec {
        PlaceSpec(name: "field", interior: interior, kind: kind, material: "rock", ground: "grass",
                  weather: "clear", time: time, features: [])
    }

    func testSkyInkFollowsTheTimeOfDay() {
        XCTAssertEqual(StageKit.skyInk(place("night")), .nightSky)
        XCTAssertEqual(StageKit.skyInk(place("dusk")), .peach)
        XCTAssertEqual(StageKit.skyInk(place("day")), .sky)
    }

    func testMoonMovesAlongItsArcOverTheReel() {
        let s = StageSky(object: "moon", shape: "full", from: "low-left", to: "low-right", over: nil)
        let a = StageSkyBlock.spot("low-left")!, b = StageSkyBlock.spot("low-right")!
        XCTAssertEqual(StageSkyBlock.position(s, clock: 0, reelTotal: 100), a)
        XCTAssertEqual(StageSkyBlock.position(s, clock: 100, reelTotal: 100), b)
        let mid = StageSkyBlock.position(s, clock: 50, reelTotal: 100)!
        XCTAssertEqual(mid.x, (a.x + b.x) / 2, accuracy: 1e-6)
        XCTAssertEqual(mid.y, a.y, accuracy: 1e-6)
        // clamped to the reel
        XCTAssertEqual(StageSkyBlock.position(s, clock: 500, reelTotal: 100), b)
    }

    func testParseAcceptsAMoonInFormat12() {
        let top: [String: Any] = ["format": "staging/1",
                                  "sky": [["object": "moon", "shape": "crescent", "from": "low-left", "to": "low-right", "over": "reel"]]]
        let r = StageSkyBlock.parse(top)
        XCTAssertEqual(r.problems, [])
        XCTAssertEqual(r.skies.count, 1)
        XCTAssertEqual(r.skies.first?.shape, "crescent")
        XCTAssertNil(r.skies.first?.over)
    }

    func testSkyIsIgnoredUnlessTheReelIsFormat12() {
        let top: [String: Any] = ["format": "staging/2", "sky": [["object": "moon"]]]
        let r = StageSkyBlock.parse(top)
        XCTAssertTrue(r.skies.isEmpty)
        XCTAssertEqual(r.problems.count, 1)
    }

    func testUnknownShapeIsDrawnFullAndReported() {
        let top: [String: Any] = ["format": "staging/1", "sky": [["shape": "star"]]]
        let r = StageSkyBlock.parse(top)
        XCTAssertEqual(r.skies.first?.shape, "full")
        XCTAssertEqual(r.problems.count, 1)
    }

    func testUnknownSpotDropsTheObjectAndReportsIt() {
        let top: [String: Any] = ["format": "staging/1", "sky": [["from": "middle", "to": "low-right"]]]
        let r = StageSkyBlock.parse(top)
        XCTAssertTrue(r.skies.isEmpty)
        XCTAssertEqual(r.problems.count, 1)
    }

    func testMoonMarksPerShape() {
        let s = StageSky(object: "moon", shape: "full", from: "low-left", to: "low-right", over: nil)
        let c = pt(500, 500)
        XCTAssertEqual(StageSkyBlock.marks(s, at: c, ink: .paper, sky: .nightSky).count, 1)
        XCTAssertEqual(StageSkyBlock.marks(StageSky(object: "moon", shape: "half", from: "low-left", to: "low-right", over: nil), at: c, ink: .paper, sky: .nightSky).count, 1)
        XCTAssertEqual(StageSkyBlock.marks(StageSky(object: "moon", shape: "crescent", from: "low-left", to: "low-right", over: nil), at: c, ink: .paper, sky: .nightSky).count, 2)
    }

    func testTheOlderFormatNamesStillRead() {
        for name in ["staging/1", "staging/1.1", "staging/1.2"] {
            XCTAssertTrue(StageSkyBlock.accepts(name), name)
        }
        XCTAssertFalse(StageSkyBlock.accepts("staging/2"))
        XCTAssertFalse(StageSkyBlock.accepts(nil))
    }
}
