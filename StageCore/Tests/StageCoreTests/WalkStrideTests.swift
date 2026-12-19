import XCTest
import CoreGraphics
import Foundation
@testable import StageCore

// A walking figure strides with the ground: its distance travelled drives the stride, and the stride's phase runs at
// dist / 6k (k the figure's scale), so the foot that is down stops dead against the ground once a step and never slides back.
final class WalkStrideTests: XCTestCase {
    func points(_ p: CGPath) -> [CGPoint] {
        var out: [CGPoint] = []
        p.applyWithBlock { e in
            let el = e.pointee
            if el.type == .moveToPoint || el.type == .addLineToPoint { out.append(el.points[0]) }
        }
        return out
    }

    /// The two feet's x, from the first two marks (the legs): a leg's lowest point, or the mean of its points on the ground.
    func feet(_ marks: [Mark], groundY: CGFloat) -> [CGFloat] {
        marks.prefix(2).map { m in
            let pts = points(m.path)
            let low = pts.filter { abs($0.y - groundY) < 0.01 }
            return low.isEmpty ? pts.max(by: { $0.y < $1.y })!.x : low.map(\.x).reduce(0, +) / CGFloat(low.count)
        }
    }

    /// Walks a figure along the ground for `cycles` strides and returns the planted foot's slip as a share of walking
    /// speed: (least, mean) of the slower foot's ground speed, and the most either foot moves backward.
    func slip(_ draw: (CGPoint, CGFloat) -> [Mark], k: CGFloat, cycles: CGFloat = 2) -> (least: CGFloat, mean: CGFloat, back: CGFloat) {
        let ground: CGFloat = 900, h: CGFloat = 0.05
        let length = cycles * 2 * .pi * 6 * k
        var prev: [CGFloat]? = nil
        var least = CGFloat.infinity, sum: CGFloat = 0, n: CGFloat = 0, back: CGFloat = 0
        var d: CGFloat = 0
        while d <= length {
            let f = feet(draw(pt(100 + d, ground), d), groundY: ground)
            if let p = prev {
                let u = zip(f, p).map { ($0 - $1) / h }      // ground speed per unit walked: 1 is walking pace
                let slow = u.map(abs).min()!
                least = min(least, slow); sum += slow; n += 1
                back = max(back, -u.min()!)
            }
            prev = f
            d += h
        }
        return (least, sum / n, back)
    }

    func cast(_ build: Cast.Build) -> Cast { Cast(build: build) }

    func testCastFootStopsDeadAndNeverSlidesBack() {
        for build in [Cast.Build.man, .child] {
            let c = cast(build)
            let k = (build == .child ? 0.72 : 1) * StagePerson.figureScale
            let s = slip({ CastDraw.marks(c, pose: .walk, anchor: $0, facing: 1, dist: $1, t: 0, scale: StagePerson.figureScale) }, k: k)
            XCTAssertLessThan(s.least, 0.01, "\(build): the planted foot stops")
            XCTAssertLessThan(s.back, 0.01, "\(build): no foot slides backward")
            XCTAssertLessThan(s.mean, 0.4, "\(build)")
        }
    }

    func testPresetFootStopsDeadAndNeverSlidesBack() {
        for role in StagePerson.looks.keys.sorted() {
            let k = StagePerson.figureScale * StagePerson.looks[role]!.scale
            let s = slip({ StagePerson.draw(role: role, pose: .walk, anchor: $0, facing: 1, dist: $1, t: 0, scale: k) }, k: k)
            XCTAssertLessThan(s.least, 0.01, role)
            XCTAssertLessThan(s.back, 0.01, role)
        }
    }

    func testAStandingPresetKeepsItsFeetWhateverTheDistance() {
        for role in StagePerson.looks.keys.sorted() {
            let k = StagePerson.figureScale * StagePerson.looks[role]!.scale
            let a = StagePerson.draw(role: role, pose: .stand, anchor: pt(0, 0), facing: 1, dist: 0, t: 0, scale: k).map(\.bounds)
            let b = StagePerson.draw(role: role, pose: .stand, anchor: pt(0, 0), facing: 1, dist: 37, t: 0, scale: k).map(\.bounds)
            XCTAssertEqual(a, b, role)
        }
    }

    func testAWalkersDistanceIsTheGroundCovered() throws {
        let yard: [String: Any] = ["name": "yard", "interior": false, "kind": "pass", "material": "plank", "ground": "grass",
                                   "weather": "clear", "time": "day", "features": ["peaks", "plot"]]
        let scene: [String: Any] = ["id": "s1", "place": "yard", "actors": ["a": ["cast": ["build": "man"]]], "start": ["a": "100,900"],
                                    "actions": [["actor": "a", "verb": "walk", "to": "500,900", "seconds": 4],
                                                ["actor": "a", "verb": "walk", "to": "300,900", "seconds": 2]]]
        let obj: [String: Any] = ["format": "staging/1", "title": "Test", "credit": "A test", "places": ["yard": yard], "scenes": [scene]]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".reel")
        try JSONSerialization.data(withJSONObject: obj).write(to: url)
        let s = try StagePlay.load(url.path).scenes[0]
        let anchors = StageKit.build(s.place).anchors
        func at(_ t: Double) throws -> FrameObject { try XCTUnwrap(StagePlay.figures(s, anchors: anchors, t: t).first) }
        XCTAssertEqual(try at(2).dist, 200, accuracy: 0.01)       // halfway along the first walk
        XCTAssertEqual(try at(5).dist, 500, accuracy: 0.01)       // 400 out, then 100 of the 200 back
        XCTAssertEqual(try at(2).anchor.x, 300, accuracy: 0.01)
    }
}
