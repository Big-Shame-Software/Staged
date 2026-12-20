import XCTest
import CoreGraphics
import ImageIO
@testable import StageCore

/// Golden test for the house people rig (D-0032): each case in Tests/house/rig/ (three people from public-domain
/// productions in every pose, two holding props, a flip and a changed joint) is posed by HouseRig and compared with
/// HouseStyle's own drawing of it (stage_people.py, as compose.py draws an item, rendered with rsvg-convert by
/// scripts/house-rig-refs.py). The same rule as the other golden tests (D-0029): a pixel differs when a channel is
/// off by more than 24, and a figure passes when at most 0.5% of its ink pixels differ.
final class HouseRigTests: XCTestCase {
    static let rig = HouseGoldenTests.house.appendingPathComponent("rig")

    static func recipe(_ key: String) throws -> HouseRecipe {
        try HouseRecipe(data: Data(contentsOf: HouseGoldenTests.house.appendingPathComponent("catalogue/recipes/\(key).json")))
    }

    static func r2(_ v: CGFloat) -> CGFloat { CGFloat(Double(String(format: "%.2f", Double(v)))!) }

    /// A placed piece's transform as stage_draw.py prints it: translate and the turn's centre to two places, the
    /// turn to one, the scale to four.
    static func printed(_ a: HousePlacement) -> CGAffineTransform {
        let cx = r2(a.w / 2), cy = r2(a.h / 2)
        return CGAffineTransform(translationX: r2(a.x) + cx, y: r2(a.y) + cy)
            .rotated(by: HouseGoldenTests.r1(a.rotate) * .pi / 180)
            .translatedBy(x: -cx, y: -cy)
            .scaledBy(x: HouseGoldenTests.r4(a.w / 100), y: HouseGoldenTests.r4(a.h / 100))
    }

    func testEveryPoseMatchesHouseStyle() throws {
        let index = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.rig.appendingPathComponent("rig.json"))) as! [String: Any]
        XCTAssertEqual(index["format"] as? String, "house-rig-refs/1")
        let size = index["size"] as! [Int], scale = CGFloat(index["scale"] as! Int)
        let groundY = CGFloat(index["ground_y"] as! Double), leftX = CGFloat(index["left_x"] as! Double)
        let out = ProcessInfo.processInfo.environment["HOUSE_GOLDEN_OUT"].map { URL(fileURLWithPath: $0) }
        if let out { try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true) }
        let cases = index["cases"] as! [[String: Any]]
        XCTAssertEqual(cases.count, 38)
        var poses = Set<String>(), worst = 0.0, report = "case\tdiffering px\tink px\tshare\n"
        for c in cases {
            let id = c["id"] as! String
            let r = try Self.recipe(c["recipe"] as! String)
            let pose: HousePose
            if let name = c["pose"] as? String {
                pose = try HousePose(named: name, joints: (c["joints"] as? [String: Double]) ?? [:]); poses.insert(name)
            } else { pose = HousePose(); poses.insert("stand") }
            var holds: HouseHold? = nil
            if let h = c["holds"] as? [String: String] {
                holds = HouseHold(try Self.recipe(h["recipe"]!), hand: HouseSide(rawValue: h["hand"]!)!)
            }
            let W = Int(CGFloat(size[0]) * scale), H = Int(CGFloat(size[1]) * scale)
            let ctx = HouseGoldenTests.bitmap(W, H)
            ctx.setFillColor(CGColor(srgbRed: 0xf4 / 255.0, green: 0xef / 255.0, blue: 0xe1 / 255.0, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
            ctx.translateBy(x: 0, y: CGFloat(H)); ctx.scaleBy(x: scale, y: -scale)
            // compose.py: the drawing's left edge at the item's x, its ground line at the item's y
            let left = HouseRig.span(r, variants: (c["variant"] as? String).map { [$0] } ?? []).left
            ctx.translateBy(x: leftX - HouseGoldenTests.r1(left), y: groundY - HouseGoldenTests.r1(r.ground))
            let variants: Set<String> = (c["variant"] as? String).map { [$0] } ?? []
            let marks = HouseRig.marks(r, pose: pose, variants: variants, holds: holds, flip: (c["flip"] as? Bool) ?? false,
                                       place: Self.printed)
            HouseRecipeDraw.draw(marks, in: ctx, look: .scene)

            let src = try XCTUnwrap(CGImageSourceCreateWithURL(Self.rig.appendingPathComponent(id + ".png") as CFURL, nil))
            let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(src, 0, nil))
            XCTAssertEqual([img.width, img.height], [W, H], id)
            let ref = HouseGoldenTests.bitmap(W, H)
            ref.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
            let (diff, ink, mask) = Self.compare(ref, ctx, W, H)
            let share = Double(diff) / Double(max(ink, 1))
            worst = max(worst, share)
            report += "\(id)\t\(diff)\t\(ink)\t\(String(format: "%.4f", share))\n"
            XCTAssertGreaterThan(ink, 2000, id)
            XCTAssertLessThanOrEqual(share, HouseGoldenTests.tolerance, "\(id): \(diff) of \(ink) ink pixels differ")
            if let out {
                try HouseGoldenTests.writeSideBySide([ref.makeImage()!, ctx.makeImage()!, mask.makeImage()!],
                                                     to: out.appendingPathComponent("rig--\(id).png"))
            }
        }
        if let out { try report.write(to: out.appendingPathComponent("rig-report.tsv"), atomically: true, encoding: .utf8) }
        XCTAssertEqual(poses, Set(HousePose.named.keys).union(["stand"]))
        print("house rig: \(cases.count) cases; worst \(String(format: "%.4f", worst))")
    }

    static func compare(_ ra: CGContext, _ rb: CGContext, _ W: Int, _ H: Int) -> (Int, Int, CGContext) {
        let a = ra.data!.assumingMemoryBound(to: UInt8.self), b = rb.data!.assumingMemoryBound(to: UInt8.self)
        let mask = HouseGoldenTests.bitmap(W, H), mk = mask.data!.assumingMemoryBound(to: UInt8.self)
        let p = HouseGoldenTests.paper, slack = HouseGoldenTests.channelSlack
        var diff = 0, ink = 0
        for y in 0..<H {
            for x in 0..<W {
                let i = y * ra.bytesPerRow + 4 * x, j = y * rb.bytesPerRow + 4 * x
                let pa = (Int(a[i]), Int(a[i + 1]), Int(a[i + 2])), pb = (Int(b[j]), Int(b[j + 1]), Int(b[j + 2]))
                func inked(_ q: (Int, Int, Int)) -> Bool {
                    max(abs(q.0 - Int(p.0)), abs(q.1 - Int(p.1)), abs(q.2 - Int(p.2))) > slack
                }
                if inked(pa) || inked(pb) { ink += 1 }
                if max(abs(pa.0 - pb.0), abs(pa.1 - pb.1), abs(pa.2 - pb.2)) > slack {
                    diff += 1
                    let m = y * mask.bytesPerRow + 4 * x
                    mk[m] = 255; mk[m + 3] = 255
                }
            }
        }
        return (diff, ink, mask)
    }

    /// Frames of a walk laid out as HouseStyle's walk.py lays out its preview (three lanes, 1.4 pixels a unit, 30
    /// frames a second, 60 units a second, looping every 120 units), for the A3 deck. Runs only with HOUSE_WALK_OUT.
    func testWriteWalkFrames() throws {
        guard let dir = ProcessInfo.processInfo.environment["HOUSE_WALK_OUT"] else { throw XCTSkip("HOUSE_WALK_OUT not set") }
        let out = URL(fileURLWithPath: dir)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let walkers = try ["jim-hawkins", "mrs-hawkins", "billy-bones"].map { try Self.recipe("treasure-island/cast/\($0)") }
        let PX: CGFloat = 1.4, lane: CGFloat = 230
        let W = Int((40 + lane * CGFloat(walkers.count) + 60) * PX), H = Int(200 * PX), baseY: CGFloat = 170 * PX
        let look = HouseLook(shadeTouching: false, farParts: true, outlinePixels: 1.6)     // walk.py's outline
        for f in 0..<90 {
            let t = CGFloat(f) / 30, dist = 60 * t
            let ctx = HouseGoldenTests.bitmap(W, H)
            ctx.setFillColor(CGColor(srgbRed: 0xf4 / 255.0, green: 0xef / 255.0, blue: 0xe1 / 255.0, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
            ctx.translateBy(x: 0, y: CGFloat(H)); ctx.scaleBy(x: 1, y: -1)
            ctx.setStrokeColor(CGColor(srgbRed: 0x88 / 255.0, green: 0x88 / 255.0, blue: 0x88 / 255.0, alpha: 1)); ctx.setLineWidth(1.5)
            ctx.move(to: CGPoint(x: 0, y: baseY)); ctx.addLine(to: CGPoint(x: CGFloat(W), y: baseY)); ctx.strokePath()
            ctx.setStrokeColor(CGColor(srgbRed: 0xaa / 255.0, green: 0xaa / 255.0, blue: 0xaa / 255.0, alpha: 1)); ctx.setLineWidth(1)
            for gx in stride(from: 0, to: Int(CGFloat(W) / PX), by: 20) {
                ctx.move(to: CGPoint(x: CGFloat(gx) * PX, y: baseY)); ctx.addLine(to: CGPoint(x: CGFloat(gx) * PX, y: baseY + 6))
            }
            ctx.strokePath()
            for (i, r) in walkers.enumerated() {
                let ox = (40 + CGFloat(i) * lane) - HouseRig.span(r).left + dist.truncatingRemainder(dividingBy: 120)
                ctx.saveGState()
                ctx.scaleBy(x: PX, y: PX); ctx.translateBy(x: ox, y: baseY / PX - r.ground)
                HouseRecipeDraw.draw(HouseRig.marks(r, pose: HouseRig.walk(r, distance: dist), look: look), in: ctx, look: look)
                ctx.restoreGState()
            }
            let dest = CGImageDestinationCreateWithURL(out.appendingPathComponent(String(format: "f%04d.png", f)) as CFURL,
                                                       "public.png" as CFString, 1, nil)!
            CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
            XCTAssertTrue(CGImageDestinationFinalize(dest))
        }
    }

    func testPosesAreStrictAndTheWalkIsMatchedToTheLeg() throws {
        XCTAssertThrowsError(try HousePose(named: "dance"))
        XCTAssertThrowsError(try HousePose(joints: ["wrist-near": 10]))
        XCTAssertThrowsError(try HousePose(joints: ["arm-near": .infinity]))
        XCTAssertThrowsError(try HousePose(joints: ["lean": 400]))
        let p = try HousePose(named: "plead", joints: ["elbow-near": 80])
        XCTAssertEqual(p.elbow[.near], 80); XCTAssertEqual(p.arm[.near], 75); XCTAssertEqual(p.lean, 14)
        // the walk: at distance 0 the legs hang and the body is at its lowest; a quarter cycle on, the legs are
        // spread by the full swing and the body has risen
        let r = try Self.recipe("treasure-island/cast/jim-hawkins")
        let w0 = HouseRig.walk(r, distance: 0)
        XCTAssertEqual(w0.leg[.near]!, 0, accuracy: 1e-9); XCTAssertEqual(w0.bob, -1.5, accuracy: 1e-9)
        let legs = HouseRecipeDraw.placements(r).map(\.add).filter { $0.part.hasPrefix("leg-") }
        let L = legs.map { r.ground - $0.pivot.y }.reduce(0, +) / CGFloat(legs.count)
        let quarter = HouseRig.walk(r, distance: .pi / 2 * L * sin(HouseRig.swing * .pi / 180))
        XCTAssertEqual(quarter.leg[.far]!, HouseRig.swing, accuracy: 1e-9)
        XCTAssertEqual(quarter.leg[.near]!, -HouseRig.swing, accuracy: 1e-9)
        XCTAssertEqual(quarter.arm[.near]!, HouseRig.armSwing, accuracy: 1e-9)
        XCTAssertEqual(quarter.bob, 0, accuracy: 1e-9)
        // the planted foot, as drawn by the rig: while the near leg swings back, the near foot moves back against the
        // figure. walk.py's matched law makes that exactly as fast as the figure walks forward at mid-stance (phase
        // 0); away from it the foot slips forward by about (1 - cos phase) of the walking speed, as in walk.py
        let k = L * sin(HouseRig.swing * .pi / 180)                // distance per radian of the cycle
        func footX(_ dist: CGFloat) -> CGFloat {
            let foot = HouseRig.marks(r, pose: HouseRig.walk(r, distance: dist)).first { $0.part == "foot-near" }!
            return dist + foot.path.boundingBoxOfPath.midX
        }
        for phase: CGFloat in [-0.6, 0, 0.6] {
            let d0 = phase * k, step: CGFloat = 0.5
            XCTAssertEqual(footX(d0 + step) - footX(d0), step * (1 - cos(phase)), accuracy: step * 0.1, "phase \(phase)")
        }
        // and the far foot, swinging forward then, moves with the figure and more
        let far = { (d: CGFloat) in d + HouseRig.marks(r, pose: HouseRig.walk(r, distance: d)).first { $0.part == "foot-far" }!.path.boundingBoxOfPath.midX }
        XCTAssertGreaterThan(far(0.5) - far(0), 1.5 * 0.5)
    }
}
