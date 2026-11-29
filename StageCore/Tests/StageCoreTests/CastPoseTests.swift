import XCTest
import CoreGraphics
@testable import StageCore

// A person made from a cast block has a pose of their own for each action.
final class CastPoseTests: XCTestCase {
    let builds: [[String: Any]] = [["build": "woman", "bottom": "skirt"], ["build": "man"], ["build": "child"],
                                   ["build": "woman", "bottom": "dress"]]

    func person(_ traits: [String: Any]) throws -> Cast {
        let looks = CastReel.actorLooks(["a": ["cast": traits]], label: "test", quiet: true)
        return try XCTUnwrap(CastReel.cast(fromKey: try XCTUnwrap(looks["a"])))
    }

    func drawn(_ c: Cast, _ pose: Pose, facing: CGFloat = 1) -> [CGRect] {
        CastDraw.marks(c, pose: pose, anchor: pt(500, 900), facing: facing, dist: 0, t: 0, scale: 1).map { $0.bounds }
    }

    func testEveryActionPoseDiffersFromStanding() throws {
        for traits in builds {
            let c = try person(traits)
            let all: [Pose] = [.stand, .eat, .carry, .swing, .bend]
            let pictures = all.map { drawn(c, $0) }
            for i in all.indices {
                for j in all.indices where j > i { XCTAssertNotEqual(pictures[i], pictures[j], "\(traits) \(all[i]) \(all[j])") }
            }
        }
    }

    func testPosesKeepTheFeetOnTheGround() throws {
        for traits in builds {
            let c = try person(traits)
            let floor = drawn(c, .stand).map { $0.maxY }.max() ?? 0
            for pose: Pose in [.eat, .carry, .swing, .bend] {
                XCTAssertEqual(drawn(c, pose).map { $0.maxY }.max() ?? 0, floor, accuracy: 1, "\(traits) \(pose)")
            }
        }
    }

    func testABendGoesForwardTheWayTheyFace() throws {
        let c = try person(["build": "man"])
        let right = drawn(c, .bend).map { $0.maxX }.max() ?? 0, standing = drawn(c, .stand).map { $0.maxX }.max() ?? 0
        XCTAssertGreaterThan(right, standing)
        let left = drawn(c, .bend, facing: -1).map { $0.minX }.min() ?? 0
        XCTAssertEqual(500 - left, right - 500, accuracy: 1e-6)
    }
}
