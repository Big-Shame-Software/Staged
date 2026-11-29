import XCTest
import CoreGraphics
import Foundation
@testable import StageCore

final class StageBuildTests: XCTestCase {
    let reel = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tests/reels/build-house.reel").path

    /// The length of the segments of a path, summed in the order they are drawn.
    func length(_ path: CGPath) -> CGFloat {
        var total: CGFloat = 0
        var last: CGPoint? = nil
        var first: CGPoint? = nil
        path.applyWithBlock { el in
            let e = el.pointee
            switch e.type {
            case .moveToPoint:
                last = e.points[0]; first = e.points[0]
            case .addLineToPoint:
                if let l = last { total += hypot(e.points[0].x - l.x, e.points[0].y - l.y) }
                last = e.points[0]
            case .closeSubpath:
                if let l = last, let f = first { total += hypot(f.x - l.x, f.y - l.y) }
                last = first
            default:
                break
            }
        }
        return total
    }

    func testTracingHalfAPerimeterDrawsHalfTheLength() {
        let rect = rectP(0, 0, 10, 10)            // perimeter 40
        XCTAssertEqual(length(rect), 40, accuracy: 1e-6)
        XCTAssertEqual(length(StageTrim.prefix(rect, 0.5)), 20, accuracy: 1e-3)
        XCTAssertEqual(length(StageTrim.prefix(rect, 0.25)), 10, accuracy: 1e-3)
    }

    func testTrimZeroIsNothingAndOneIsTheWholeOutline() {
        let rect = rectP(0, 0, 10, 10)
        XCTAssertTrue(StageTrim.prefix(rect, 0).isEmpty)
        XCTAssertEqual(StageTrim.prefix(rect, 1).boundingBoxOfPath, rect.boundingBoxOfPath)
        XCTAssertEqual(length(StageTrim.prefix(rect, 1)), 40, accuracy: 1e-3)
    }

    func testPartsDrawInTheirOwnShares() throws {
        let scenes = try StagePlay.load(reel).scenes
        let b1 = scenes[0]
        // the build starts after the walk (a quarter of the 8 seconds): base 2 to 3.5, walls 3.5 to 5, roof 5 to 6.5, door 6.5 to 8
        XCTAssertEqual(StageHouse.trims(b1, t: 1, builtBefore: [])["base"] ?? 0, 0, accuracy: 1e-9)
        XCTAssertEqual(StageHouse.trims(b1, t: 2.75, builtBefore: [])["base"] ?? 0, 0.5, accuracy: 1e-9)
        XCTAssertEqual(StageHouse.trims(b1, t: 3.5, builtBefore: [])["base"] ?? 0, 1, accuracy: 1e-9)
        XCTAssertEqual(StageHouse.trims(b1, t: 3.5, builtBefore: [])["walls"] ?? 0, 0, accuracy: 1e-9)
        XCTAssertEqual(StageHouse.trims(b1, t: 4.25, builtBefore: [])["walls"] ?? 0, 1.0 / 3.0, accuracy: 1e-9)   // the walls walk 0.375 s first
        XCTAssertEqual(StageHouse.trims(b1, t: 9, builtBefore: [])["door"] ?? 0, 1, accuracy: 1e-9)
    }

    func testTheHouseStaysBuiltInTheNextScene() throws {
        _ = try StageRunner.open(reel)
        XCTAssertEqual(StageRunner.builtBefore(sceneIndex: 0), [])
        XCTAssertEqual(StageRunner.builtBefore(sceneIndex: 1), ["base", "walls", "roof", "door"])
        let scenes = try StagePlay.load(reel).scenes
        let trims = StageHouse.trims(scenes[1], t: 0, builtBefore: StageHouse.builtBy(scenes[0]))
        for part in ["base", "walls", "roof", "door"] {
            XCTAssertEqual(trims[part] ?? 0, 1, accuracy: 1e-9, part)
        }
        XCTAssertEqual(trims["chimney"] ?? 0, 0, accuracy: 1e-9)
    }

    func testAPartBuiltBeforeNeverRedraws() throws {
        let scenes = try StagePlay.load(reel).scenes
        // the second scene draws the finished house: a part built earlier is at 1 whatever the time
        let t0 = StageHouse.trims(scenes[1], t: 0, builtBefore: ["roof"])
        let t5 = StageHouse.trims(scenes[1], t: 5, builtBefore: ["roof"])
        XCTAssertEqual(t0["roof"] ?? 0, 1, accuracy: 1e-9)
        XCTAssertEqual(t5["roof"] ?? 0, 1, accuracy: 1e-9)
    }

    func testEveryPartReachesOneByTheEndOfItsShare() throws {
        let scenes = try StagePlay.load(reel).scenes
        let b1 = scenes[0]
        let end = StageHouse.trims(b1, t: 8, builtBefore: [])
        for part in ["base", "walls", "roof", "door"] {
            XCTAssertEqual(end[part] ?? 0, 1, accuracy: 1e-9, part)
        }
    }

    func testTheBuilderStandsAtEachSpotWhenItsDrawStarts() {
        let parts = ["base", "walls", "roof", "door"]
        let sch = StageHouse.schedule(parts, seconds: 8)
        for (k, part) in parts.enumerated() {
            let b = StageHouse.builder(parts, seconds: 8, t: sch[k].drawStart)
            XCTAssertEqual(b.x, StageHouse.spotX(part), accuracy: 1e-6, "builder x when \(part) starts to draw")
            XCTAssertFalse(b.walking, part)
        }
    }

    func testTheBuilderWalksBetweenSpotsBeforeEachPartAfterTheFirst() {
        let parts = ["base", "walls", "roof", "door"]
        let sch = StageHouse.schedule(parts, seconds: 8)
        // in the middle of the walk to the walls, the builder is between the base (0) and the walls (-130)
        let mid = (sch[1].walkStart + sch[1].walkEnd) / 2
        let b = StageHouse.builder(parts, seconds: 8, t: mid)
        XCTAssertTrue(b.walking)
        XCTAssertLessThan(b.x, 0)
        XCTAssertGreaterThan(b.x, StageHouse.spotX("walls"))
        XCTAssertEqual(b.facing, -1)
    }

    func testTheWalkIsAQuarterOfAPartsShareAtMost() {
        let sch = StageHouse.schedule(["base", "walls", "roof", "door"], seconds: 8)
        let share = 8 * (1 - StageHouse.travelShare) / 4
        for k in 1..<4 {
            XCTAssertLessThanOrEqual(sch[k].walkEnd - sch[k].walkStart, 0.25 * share + 1e-9)
            XCTAssertEqual(sch[k].drawEnd - sch[k].walkEnd, share - (sch[k].walkEnd - sch[k].walkStart), accuracy: 1e-9)
        }
    }
}
