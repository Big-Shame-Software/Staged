import XCTest
import CoreGraphics
import ImageIO
@testable import StageCore

/// Golden test for the house animal rig (D-0033): Bremen's four animals in every animal pose, a flip and a changed
/// joint (Tests/house/animals/), posed by HouseAnimalRig and compared with HouseStyle's own drawing of each
/// (stage_animals.py's animal_svg, rendered with rsvg-convert by scripts/house-animal-refs.py), by the golden rule of
/// D-0029.
final class HouseAnimalTests: XCTestCase {
    static let dir = HouseGoldenTests.house.appendingPathComponent("animals")

    func testEveryAnimalPoseMatchesHouseStyle() throws {
        let index = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.dir.appendingPathComponent("animals.json"))) as! [String: Any]
        XCTAssertEqual(index["format"] as? String, "house-animal-refs/1")
        let size = index["size"] as! [Int], scale = CGFloat(index["scale"] as! Int)
        let groundY = CGFloat(index["ground_y"] as! Double), leftX = CGFloat(index["left_x"] as! Double)
        let out = ProcessInfo.processInfo.environment["HOUSE_GOLDEN_OUT"].map { URL(fileURLWithPath: $0) }
        if let out { try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true) }
        let cases = index["cases"] as! [[String: Any]]
        XCTAssertEqual(cases.count, 42)
        var poses = Set<String>(), worst = 0.0, report = "case\tdiffering px\tink px\tshare\n"
        for c in cases {
            let id = c["id"] as! String
            let r = try HouseRigTests.recipe(c["recipe"] as! String)
            let name = c["pose"] as! String
            poses.insert(name)
            let pose = try HouseAnimalPose(named: name, keys: (c["joints"] as? [String: Any]) ?? [:])
            let W = Int(CGFloat(size[0]) * scale), H = Int(CGFloat(size[1]) * scale)
            let ctx = HouseGoldenTests.bitmap(W, H)
            ctx.setFillColor(CGColor(srgbRed: 0xf4 / 255.0, green: 0xef / 255.0, blue: 0xe1 / 255.0, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
            ctx.translateBy(x: 0, y: CGFloat(H)); ctx.scaleBy(x: scale, y: -scale)
            let left = HouseRig.span(r).left
            ctx.translateBy(x: leftX - HouseGoldenTests.r1(left), y: groundY - HouseGoldenTests.r1(r.ground))
            let marks = HouseAnimalRig.marks(r, pose: pose, flip: (c["flip"] as? Bool) ?? false, place: HouseRigTests.printed)
            HouseRecipeDraw.draw(marks, in: ctx, look: .scene)

            let src = try XCTUnwrap(CGImageSourceCreateWithURL(Self.dir.appendingPathComponent(id + ".png") as CFURL, nil))
            let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(src, 0, nil))
            XCTAssertEqual([img.width, img.height], [W, H], id)
            let ref = HouseGoldenTests.bitmap(W, H)
            ref.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
            let (diff, ink, mask) = HouseRigTests.compare(ref, ctx, W, H)
            let share = Double(diff) / Double(max(ink, 1))
            worst = max(worst, share)
            report += "\(id)\t\(diff)\t\(ink)\t\(String(format: "%.4f", share))\n"
            XCTAssertGreaterThan(ink, 1000, id)
            XCTAssertLessThanOrEqual(share, HouseGoldenTests.tolerance, "\(id): \(diff) of \(ink) ink pixels differ")
            if let out {
                try HouseGoldenTests.writeSideBySide([ref.makeImage()!, ctx.makeImage()!, mask.makeImage()!],
                                                     to: out.appendingPathComponent("animal--\(id).png"))
            }
        }
        if let out { try report.write(to: out.appendingPathComponent("animal-report.tsv"), atomically: true, encoding: .utf8) }
        XCTAssertEqual(poses, Set(HouseAnimalPose.named.keys))
        print("house animals: \(cases.count) cases; worst \(String(format: "%.4f", worst))")
    }

    func testAnimalPosesAreStrict() throws {
        XCTAssertThrowsError(try HouseAnimalPose(named: "gallop"))
        XCTAssertThrowsError(try HouseAnimalPose(keys: ["leg-middle": 10]))
        XCTAssertThrowsError(try HouseAnimalPose(keys: ["neck": "sit"]))
        XCTAssertThrowsError(try HouseAnimalPose(keys: ["tail": Double.nan]))
        XCTAssertThrowsError(try HouseAnimalPose(keys: ["tail": 1000]))
        XCTAssertThrowsError(try HouseAnimalPose(keys: ["settle": 1]))
        XCTAssertTrue(try HouseAnimalPose(named: "stand").isEmpty)
        // as read from a reel's JSON: a number is not a boolean, and a pose naming only settle is a pose
        let one = try JSONSerialization.jsonObject(with: Data(#"{"settle": 1}"#.utf8)) as! [String: Any]
        XCTAssertThrowsError(try HouseAnimalPose(keys: one))
        let yes = try JSONSerialization.jsonObject(with: Data(#"{"settle": true}"#.utf8)) as! [String: Any]
        XCTAssertFalse(try HouseAnimalPose(keys: yes).isEmpty)
        let fly = try HouseAnimalPose(named: "fly")
        XCTAssertFalse(fly.settle); XCTAssertEqual(fly.joints["wing-near"], 80)
        let g = try HouseAnimalPose(named: "graze", keys: ["tail": 30])
        XCTAssertTrue(g.neckReach); XCTAssertEqual(g.joints["tail"], 30)
        // path_points reads every command as absolute, skips an arc's numbers and closes on the first point
        XCTAssertEqual(HouseAnimalRig.pathPoints("M10 20 l5 5 H40 V50 A5 5 0 0 1 60 60 Z"),
                       [CGPoint(x: 10, y: 20), CGPoint(x: 5, y: 5), CGPoint(x: 40, y: 5), CGPoint(x: 40, y: 50), CGPoint(x: 10, y: 20)])
    }

    func testGrazingReachesTheGround() throws {
        let r = try HouseRigTests.recipe("bremen/animals/donkey")
        let p = HouseAnimalRig.posed(r, pose: try HouseAnimalPose(named: "graze"), variants: [])
        // the neck is lowered and the animal settled onto the ground: its lowest mark sits on the ground line
        let marks = HouseAnimalRig.marks(r, pose: try HouseAnimalPose(named: "graze"))
        let bottom = marks.filter { $0.part != "tail" }.map { $0.path.boundingBoxOfPath.maxY }.max()!
        XCTAssertEqual(bottom, r.ground, accuracy: 3)
        XCTAssertTrue(p.ops.contains { $0.contains { $0.deg > 0 } })
        // a pose of only {"settle": true} settles like any other pose that moves nothing (stage_animals.py settles
        // whenever the pose names anything); standing, with no keys, is never settled
        let onlySettle = HouseAnimalRig.posed(r, pose: try HouseAnimalPose(keys: ["settle": true]), variants: []).settle
        let still = HouseAnimalRig.posed(r, pose: try HouseAnimalPose(keys: ["tail": 0.0]), variants: []).settle
        XCTAssertEqual(onlySettle, still)
        XCTAssertEqual(HouseAnimalRig.posed(r, pose: try HouseAnimalPose(named: "stand"), variants: []).settle, 0)
    }

    func testAnimalsWalkInDiagonalPairs() throws {
        let donkey = try HouseRigTests.recipe("bremen/animals/donkey")
        let legs = HouseRecipeDraw.placements(donkey).map(\.add).filter { $0.part.hasPrefix("leg-") }
        let L = legs.map { donkey.ground - $0.pivot.y }.reduce(0, +) / CGFloat(legs.count)
        let q = HouseAnimalRig.walk(donkey, distance: .pi / 2 * L * sin(HouseRig.swing * .pi / 180))
        XCTAssertEqual(q.joints["leg-front-near"]!, HouseRig.swing, accuracy: 1e-9)
        XCTAssertEqual(q.joints["leg-back-far"]!, HouseRig.swing, accuracy: 1e-9)
        XCTAssertEqual(q.joints["leg-front-far"]!, -HouseRig.swing, accuracy: 1e-9)
        XCTAssertEqual(q.joints["leg-back-near"]!, -HouseRig.swing, accuracy: 1e-9)
        XCTAssertFalse(q.settle)
        // the near fore foot, drawn by the rig, swings forward while the near hind foot swings back
        func footX(_ part: String, _ d: CGFloat) -> CGFloat {
            HouseAnimalRig.marks(donkey, pose: HouseAnimalRig.walk(donkey, distance: d)).first { $0.part == part }!.path.boundingBoxOfPath.midX
        }
        XCTAssertGreaterThan(footX("foot-front-near", 2) - footX("foot-front-near", 0), 0)
        XCTAssertLessThan(footX("foot-back-near", 2) - footX("foot-back-near", 0), 0)
        // the body bobs; the feet stay on the ground
        let still = HouseAnimalRig.marks(donkey), w0 = HouseAnimalRig.marks(donkey, pose: HouseAnimalRig.walk(donkey, distance: 0))
        let body = { (m: [HouseMark]) in m.first { $0.part == "body" }!.path.boundingBoxOfPath.minY }
        XCTAssertEqual(body(w0) - body(still), -1.5, accuracy: 1e-9)
        let rooster = try HouseRigTests.recipe("bremen/animals/rooster")
        let rq = HouseAnimalRig.walk(rooster, distance: 1)
        XCTAssertEqual(rq.joints["leg-near"]!, -rq.joints["leg-far"]!, accuracy: 1e-9)
    }
}
