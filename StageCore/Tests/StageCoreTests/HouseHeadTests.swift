import XCTest
import CoreGraphics
import ImageIO
@testable import StageCore

/// Golden test for the house head (D-0031): each case in Tests/house/heads/ (every top at one skin, every skin at one
/// top, children, moustaches, a fedora's and a crown's own colour) is drawn by HouseHead and compared with HouseStyle's
/// own drawing of it (front_head.py's head_for_piece, rendered with rsvg-convert by scripts/house-head-refs.py). The
/// same rule as the recipes' golden test (D-0029): a pixel differs when a channel is off by more than 24, and a head
/// passes when at most 0.5% of its ink pixels differ.
final class HouseHeadTests: XCTestCase {
    static let heads = HouseGoldenTests.house.appendingPathComponent("heads")

    func testEveryHeadMatchesHouseStyle() throws {
        let index = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.heads.appendingPathComponent("heads.json"))) as! [String: Any]
        XCTAssertEqual(index["format"] as? String, "house-head-refs/1")
        let size = index["size"] as! Int, scale = index["scale"] as! Int
        let pc = index["piece"] as! [String: Double]
        let piece = HousePlacement(piece: "head", x: pc["x"]!, y: pc["y"]!, w: pc["w"]!, h: pc["h"]!, rotate: 0,
                                   colour: .body, part: "head", pivot: .zero)
        let accent = HouseRGB(hex: index["accent"] as! String)!
        let out = ProcessInfo.processInfo.environment["HOUSE_GOLDEN_OUT"].map { URL(fileURLWithPath: $0) }
        if let out { try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true) }
        let cases = index["cases"] as! [[String: Any]]
        XCTAssertEqual(cases.count, 32)
        var seenTops = Set<String>(), seenSkins = Set<String>(), worst = 0.0
        for c in cases {
            let id = c["id"] as! String
            let spec = try HouseHeadSpec(json: c["spec"] as! [String: Any])
            seenTops.insert(spec.top); seenSkins.insert(spec.skin)
            let W = size * scale
            let ctx = HouseGoldenTests.bitmap(W, W)
            ctx.setFillColor(CGColor(srgbRed: 0xf4 / 255.0, green: 0xef / 255.0, blue: 0xe1 / 255.0, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: W, height: W))
            ctx.translateBy(x: 0, y: CGFloat(W)); ctx.scaleBy(x: CGFloat(scale), y: -CGFloat(scale))
            let skin = HouseRecipeDraw.skins[spec.skin]!
            HouseRecipeDraw.draw(HouseHead.marks(spec, over: piece, colours: .plain(skin: skin, accent: accent)), in: ctx)

            let src = try XCTUnwrap(CGImageSourceCreateWithURL(Self.heads.appendingPathComponent(id + ".png") as CFURL, nil))
            let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(src, 0, nil))
            XCTAssertEqual(img.width, W, id)
            let ref = HouseGoldenTests.bitmap(W, W)
            ref.draw(img, in: CGRect(x: 0, y: 0, width: W, height: W))
            let (diff, ink, mask) = Self.compare(ref, ctx, W)
            let share = Double(diff) / Double(max(ink, 1))
            worst = max(worst, share)
            XCTAssertGreaterThan(ink, 500, id)
            XCTAssertLessThanOrEqual(share, HouseGoldenTests.tolerance, "\(id): \(diff) of \(ink) ink pixels differ")
            if let out {
                try HouseGoldenTests.writeSideBySide([ref.makeImage()!, ctx.makeImage()!, mask.makeImage()!],
                                                     to: out.appendingPathComponent("head--\(id).png"))
            }
        }
        XCTAssertEqual(seenTops, Set(HouseHead.tops))
        XCTAssertEqual(seenSkins, Set(HouseRecipeDraw.skins.keys))
        print("house heads: \(cases.count) cases; worst \(String(format: "%.4f", worst))")
    }

    static func compare(_ ra: CGContext, _ rb: CGContext, _ W: Int) -> (Int, Int, CGContext) {
        let a = ra.data!.assumingMemoryBound(to: UInt8.self), b = rb.data!.assumingMemoryBound(to: UInt8.self)
        let mask = HouseGoldenTests.bitmap(W, W), mk = mask.data!.assumingMemoryBound(to: UInt8.self)
        let p = HouseGoldenTests.paper, slack = HouseGoldenTests.channelSlack
        var diff = 0, ink = 0
        for y in 0..<W {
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

    func testHeadSpecIsStrictAndFollowsVariants() throws {
        XCTAssertThrowsError(try HouseHeadSpec(json: ["top": "mohawk"]))
        XCTAssertThrowsError(try HouseHeadSpec(json: ["skin": "skin9"]))
        XCTAssertThrowsError(try HouseHeadSpec(json: ["colour": "red"]))
        XCTAssertThrowsError(try HouseHeadSpec(json: ["child": 1]))
        XCTAssertThrowsError(try HouseHeadSpec(json: ["variants": ["HAT": ["top": "nope"]]]))
        let h = try HouseHeadSpec(json: ["skin": "skin5", "top": "short", "moustache": true,
                                         "variants": ["HAT": ["skin": "skin3", "top": "straw"]]])
        XCTAssertEqual(h.resolved(variants: []), h)
        XCTAssertEqual(h.resolved(variants: ["LIT"]), h)
        let hat = h.resolved(variants: ["LIT", "HAT"])
        XCTAssertEqual([hat.skin, hat.top], ["skin3", "straw"])
        XCTAssertTrue(hat.moustache)                 // merged over the plain head, as stage_people.py does
        XCTAssertEqual(try HouseHeadSpec(json: [:] as [String: Any]).top, "short")
    }

    func testAPersonGetsTheHouseHeadOverTheirHeadPiece() throws {
        let url = HouseGoldenTests.house.appendingPathComponent("catalogue/recipes/frankenstein/cast/villager.json")
        let r = try HouseRecipe(data: Data(contentsOf: url))
        let marks = HouseRecipeDraw.marks(r)
        let head = marks.filter { $0.source == nil }
        XCTAssertGreaterThan(head.count, 4)                                   // the disc, eyes, brows and hair
        XCTAssertTrue(marks.suffix(head.count).allSatisfy { $0.source == nil })   // painted last
        let hatted = HouseRecipeDraw.marks(r, variants: ["HAT"]).filter { $0.source == nil }
        XCTAssertNotEqual(hatted.count, head.count)                           // the straw hat's head, not the plain one
    }
}
