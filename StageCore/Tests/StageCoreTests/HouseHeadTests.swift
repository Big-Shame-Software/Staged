import XCTest
import CoreGraphics
import ImageIO
@testable import StageCore

/// Golden test for the house head (D-0031): each case in Tests/house/heads/ (every top at one skin, every skin at one
/// top, children, moustaches, a fedora's and a crown's own colour,
/// grey hair and the scar, HouseStyle's six study own heads, beards and a grey own head) is drawn by HouseHead and compared with HouseStyle's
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
        XCTAssertEqual(cases.count, 46)
        var seenTops = Set<String>(), seenSkins = Set<String>(), worst = 0.0, differing = 0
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
            worst = max(worst, share); differing += diff
            XCTAssertGreaterThan(ink, 500, id)
            XCTAssertLessThanOrEqual(share, HouseGoldenTests.tolerance, "\(id): \(diff) of \(ink) ink pixels differ")
            if let out {
                try HouseGoldenTests.writeSideBySide([ref.makeImage()!, ctx.makeImage()!, mask.makeImage()!],
                                                     to: out.appendingPathComponent("head--\(id).png"))
            }
        }
        XCTAssertEqual(seenTops, Set(HouseHead.tops + [HouseHead.own]))
        XCTAssertEqual(seenSkins, Set(HouseRecipeDraw.skins.keys))
        XCTAssertTrue(cases.contains { ($0["spec"] as? [String: Any])?["hair"] as? String == "grey" })
        XCTAssertTrue(cases.contains { ($0["spec"] as? [String: Any])?["scar"] as? Bool == true })
        for b in HouseHead.beards.keys {
            XCTAssertTrue(cases.contains { ($0["spec"] as? [String: Any])?["beard"] as? String == b }, b)
        }
        XCTAssertGreaterThanOrEqual(cases.filter { ($0["spec"] as? [String: Any])?["top"] as? String == "own" }.count, 7)
        print("house heads: \(cases.count) cases; worst \(String(format: "%.4f", worst)); \(differing) differing pixels")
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

    /// Grey hair and the scar (HouseStyle D-0145, D-0066): read strictly, kept through variants and a scene's own
    /// head, and anything else refused with a plain message.
    func testGreyHairAndScarAreReadStrictly() throws {
        for bad: [String: Any] in [["hair": "white"], ["hair": "Grey"], ["hair": true], ["hair": 1], ["scar": "yes"],
                                   ["scar": 1], ["variants": ["OLD": ["hair": "silver"]]], ["variants": ["OLD": ["scar": "true"]]]] {
            XCTAssertThrowsError(try HouseHeadSpec(json: bad), "\(bad)")
        }
        do { _ = try HouseHeadSpec(json: ["hair": "white"]); XCTFail() } catch {
            XCTAssertEqual("\(error)", "bad house_head hair (only \"grey\")")
        }
        do { _ = try HouseHeadSpec(json: ["scar": "yes"]); XCTFail() } catch { XCTAssertEqual("\(error)", "bad house_head scar") }
        let plain = try HouseHeadSpec(json: ["top": "peak"])
        XCTAssertFalse(plain.greyHair); XCTAssertFalse(plain.scar)
        let old = try HouseHeadSpec(json: ["top": "peak", "hair": "grey", "scar": true, "variants": ["YOUNG": ["top": "short"]]])
        XCTAssertTrue(old.greyHair); XCTAssertTrue(old.scar)
        let young = old.resolved(variants: ["YOUNG"])
        XCTAssertEqual(young.top, "short"); XCTAssertTrue(young.greyHair); XCTAssertTrue(young.scar)   // merged over the plain head
        let merged = try old.merging(json: ["skin": "skin4"])
        XCTAssertTrue(merged.greyHair); XCTAssertTrue(merged.scar); XCTAssertEqual(merged.skin, "skin4")
        XCTAssertFalse(try old.merging(json: ["scar": false]).scar)
        XCTAssertThrowsError(try old.merging(json: ["hair": "black"]))
        XCTAssertEqual(try HouseHeadSpec(json: ["scar": false]), HouseHeadSpec())
    }

    /// Grey replaces the hair and the moustache only: hats and the outline stay the house black, and the scar is
    /// one open stroke drawn last in the skin mixed 70% toward #8c3a3a.
    func testGreyHairLeavesHatsBlackAndTheScarIsLast() throws {
        let c = HouseHead.Colours.plain(skin: HouseRecipeDraw.skins["skin2"]!, accent: .ink)
        func fills(_ s: HouseHeadSpec) -> [HouseRGB?] {
            HouseHead.shapes(s, colours: c, gaze: HouseHead.gaze).map { if case .pen(let f, _, _, _) = $0.paint { return f }; return nil }
        }
        // a peak: the dome is hair (grey), the cap is a hat (black)
        let peak = fills(HouseHeadSpec(top: "peak", greyHair: true))
        XCTAssertTrue(peak.contains(HouseHead.grey)); XCTAssertTrue(peak.contains(.ink))
        XCTAssertEqual(fills(HouseHeadSpec(top: "peak")).filter { $0 == HouseHead.grey }.count, 0)
        for hatOnly in ["tricorn", "beanie", "bowler"] {     // drawn over the grey dome, still black
            let f = fills(HouseHeadSpec(top: hatOnly, greyHair: true))
            XCTAssertEqual(f.last ?? nil, .ink, hatOnly)
        }
        // the moustache is hair
        XCTAssertEqual(fills(HouseHeadSpec(top: "bald", moustache: true, greyHair: true)).last ?? nil, HouseHead.grey)
        // the scar: last, unfilled, 1.6 wide, round, in the mixed skin (#e8b98c toward #8c3a3a: #a86053)
        let s = HouseHead.shapes(HouseHeadSpec(top: "fedora", moustache: true, scar: true), colours: c, gaze: HouseHead.gaze)
        guard case .pen(let fill, let stroke, let w, let round) = s.last!.paint else { return XCTFail() }
        XCTAssertNil(fill); XCTAssertEqual(stroke, HouseRGB(hex: "#a86053")); XCTAssertEqual(w, 1.6); XCTAssertTrue(round)
        XCTAssertEqual(HouseHead.shapes(HouseHeadSpec(top: "fedora", moustache: true), colours: c, gaze: HouseHead.gaze).count,
                       s.count - 1)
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

    // MARK: own heads and beards (HouseStyle D-0160, D-0083)

    static let shape: [String: Any] = ["layer": "over", "ink": "hair", "d": "M-9,-2 Q0,-14 9,-2 L7,-3 Q0,-8 -7,-3 Z"]
    static func ownHead(_ shapes: [Any], extra: [String: Any] = [:]) -> [String: Any] {
        ["top": "own", "own": ["shapes": shapes]].merging(extra) { $1 }
    }

    /// Bad own heads and bad beards are refused with a plain message, in a recipe's head and in its variants.
    func testBadOwnHeadsAndBeardsAreRefused() throws {
        func refused(_ d: [String: Any], _ message: String, file: StaticString = #filePath, line: UInt = #line) {
            do { _ = try HouseHeadSpec(json: d); XCTFail("accepted: \(d)", file: file, line: line) } catch {
                XCTAssertEqual("\(error)", message, file: file, line: line)
            }
        }
        func d(_ path: String) -> [String: Any] { Self.ownHead([["d": path]]) }
        refused(d("m-9,-2 l9,-12 l9,12 z"), "bad house_head own shape 1 d: relative coordinates (`m`) are not allowed; use absolute M, L, Q, C and Z")
        refused(d("M-9,-2 l9,-12 Z"), "bad house_head own shape 1 d: relative coordinates (`l`) are not allowed; use absolute M, L, Q, C and Z")
        refused(d("M-9,-2 H9 Z"), "bad house_head own shape 1 d: unknown path command `H`; only absolute M, L, Q, C and Z")
        refused(d("M-9,-2 A3,3 0 0 1 9,-2 Z"), "bad house_head own shape 1 d: unknown path command `A`; only absolute M, L, Q, C and Z")
        refused(d("M-9,-2 S1,2 3,4 Z"), "bad house_head own shape 1 d: unknown path command `S`; only absolute M, L, Q, C and Z")
        refused(d("L-9,-2 L9,-2 Z"), "bad house_head own shape 1 d: a path must start with M")
        refused(d("-9,-2 L9,-2"), "bad house_head own shape 1 d: a path must start with M")
        refused(d("M-9,-2 Q0,-14 9 Z"), "bad house_head own shape 1 d: a number is expected at character 17")
        refused(d("M-9,-2 L9,-2 Z 3,4"), "bad house_head own shape 1 d: numbers after Z; start a new shape with M")
        refused(d("M-9,-2 L9;-2 Z"), "bad house_head own shape 1 d: unexpected character at 10; only absolute M, L, Q, C and Z, numbers, spaces and commas")
        refused(d("M1e,2 L3,4 Z"), "bad house_head own shape 1 d: a number's exponent has no digits at character 2")
        refused(d(""), "bad house_head own shape 1 d: an empty path")
        refused(d("M0,0 L1,1 L"), "bad house_head own shape 1 d: `L` needs 2 numbers")
        refused(d("M0,0 L Z"), "bad house_head own shape 1 d: `L` needs 2 numbers")
        refused(d("M0,0 Q1,1 2,2 C Z"), "bad house_head own shape 1 d: `C` needs 6 numbers")
        refused(d("M"), "bad house_head own shape 1 d: `M` needs 2 numbers")
        refused(d("M-9,-2 L30,-2 Z"), "bad house_head own shape 1 d: goes outside the head's box (x within ±24, y from -32 to 20)")
        refused(d("M-9,-2 Q0,-70 9,-2 Z"), "bad house_head own shape 1 d: goes outside the head's box (x within ±24, y from -32 to 20)")
        refused(Self.ownHead(Array(repeating: Self.shape, count: 9)), "bad house_head own shapes: 9 shapes; at most 8")
        let long = "M0,0 " + (1...24).map { "L\($0 % 9),\($0 % 7)" }.joined(separator: " ") + " Z"      // 25 pairs
        refused(Self.ownHead([["d": long], ["d": long]]), "bad house_head own shapes: 50 points in all; at most 48")
        XCTAssertNoThrow(try HouseHeadSpec(json: Self.ownHead([["d": long]])))
        refused(Self.ownHead([["layer": "under", "d": "M0,0 L1,1 Z"]]), "bad house_head own shape 1 layer (\"behind\" or \"over\")")
        refused(Self.ownHead([["ink": "red", "d": "M0,0 L1,1 Z"]]), "bad house_head own shape 1 ink (\"hair\", \"hat\" or \"colour\")")
        refused(Self.ownHead([["ink": "colour", "d": "M0,0 L1,1 Z"]]), "bad house_head own (the colour ink needs the head's own \"colour\": \"#rrggbb\")")
        refused(Self.ownHead([["d": "M0,0 L1,1 Z", "fill": "#fff"]]), "bad house_head own shape 1 fill (only layer, ink and d)")
        refused(Self.ownHead([["d": 3]]), "bad house_head own shape 1 d (path text)")
        refused(Self.ownHead([]), "bad house_head own shapes (a list of {layer, ink, d})")
        refused(Self.ownHead(["M0,0 L1,1 Z"]), "bad house_head own shape 1 (a block of layer, ink and d)")
        refused(["top": "own"], "bad house_head own (a top of \"own\" needs an own block with shapes)")
        refused(["top": "own", "own": "hair"], "bad house_head own (a block of about, shapes and bald)")
        refused(["top": "own", "own": ["shapes": [Self.shape], "beard": "short"]], "bad house_head own beard (only about, shapes and bald)")
        refused(["top": "own", "own": ["shapes": [Self.shape], "bald": "no"]], "bad house_head own bald (true or false)")
        refused(["top": "own", "own": ["shapes": [Self.shape], "about": 7]], "bad house_head own about (text)")
        refused(["top": "short", "own": ["shapes": [["d": "c1,2"]]]], "bad house_head own shape 1 d: relative coordinates (`c`) are not allowed; use absolute M, L, Q, C and Z")
        for b: Any in ["long", "Short", true, 1] {
            refused(["beard": b], "bad house_head beard (\"short\" or \"full\")")
        }
        refused(["variants": ["CAP": ["beard": "goatee"]]], "bad house_head variants CAP beard (\"short\" or \"full\")")
        refused(["variants": ["CAP": Self.ownHead([["d": "M0,0 h1 Z"]])]],
                "bad house_head variants CAP own shape 1 d: relative coordinates (`h`) are not allowed; use absolute M, L, Q, C and Z")
        XCTAssertEqual(try HouseHeadSpec(json: ["beard": NSNull()]), HouseHeadSpec())
        XCTAssertNoThrow(try HouseHeadSpec(json: Self.ownHead([["ink": "colour", "d": "M0,0 L1,1 Z"]], extra: ["colour": "#e8e4d8"])))
    }

    /// An own head and a beard are kept through variants and a scene's own head, as the other keys are.
    func testOwnHeadsAndBeardsFollowVariantsAndMerging() throws {
        let h = try HouseHeadSpec(json: Self.ownHead([Self.shape], extra: ["beard": "full", "hair": "grey",
                                                                         "variants": ["HAT": ["top": "bowler"], "OLD": ["beard": "short"]]]))
        XCTAssertEqual(h.top, "own"); XCTAssertEqual(h.beard, "full"); XCTAssertEqual(h.own?.shapes.count, 1)
        XCTAssertEqual(h.own?.shapes.first?.layer, "over"); XCTAssertEqual(h.own?.shapes.first?.ink, "hair")
        let hat = h.resolved(variants: ["HAT"])
        XCTAssertEqual(hat.top, "bowler"); XCTAssertEqual(hat.beard, "full"); XCTAssertNotNil(hat.own)
        XCTAssertEqual(h.resolved(variants: ["OLD"]).beard, "short")
        let merged = try h.merging(json: ["skin": "skin4"])
        XCTAssertEqual(merged.own, h.own); XCTAssertEqual(merged.beard, "full"); XCTAssertEqual(merged.top, "own")
        XCTAssertNil(try h.merging(json: ["beard": NSNull()]).beard)
        XCTAssertEqual(try h.merging(json: ["top": "short"]).top, "short")
        XCTAssertThrowsError(try HouseHeadSpec().merging(json: ["top": "own"]))
        let fromScene = try HouseHeadSpec().merging(json: Self.ownHead([Self.shape], extra: ["beard": "short"]))
        XCTAssertEqual(fromScene.top, "own"); XCTAssertEqual(fromScene.beard, "short")
    }

    /// The order front_head.py paints in: `behind` shapes before the disc, `over` shapes after the face, then the
    /// beard and the moustache in the hair's ink (grey when the hair is), the scar last; hats black, `colour` its own.
    func testOwnHeadsAndBeardsPaintInFrontHeadsOrder() throws {
        let c = HouseHead.Colours.plain(skin: HouseRecipeDraw.skins["skin2"]!, accent: .ink)
        let colour = HouseRGB(hex: "#e8e4d8")!
        let spec = try HouseHeadSpec(json: Self.ownHead([
            ["layer": "behind", "ink": "hat", "d": "M-8,-10 L-12.6,4.4 L-10.4,5.6 L-6,-9 Z"],
            ["d": "M-9,-2 Q0,-14 9,-2 L7,-3 Q0,-8 -7,-3 Z"],
            ["ink": "colour", "d": "M-10.4,-12 L-13.8,-16.2 Q0,-19.6 13.8,-16.2 L10.4,-12 Z"],
            ["layer": "over", "ink": "hat", "d": "M2,-8.8 L10.4,-8.8 Q14.4,-8.4 15.2,-6.4 Q8,-5.6 2,-7.2 Z"],
        ], extra: ["colour": "#e8e4d8", "hair": "grey", "beard": "short", "moustache": true, "scar": true]))
        let s = HouseHead.shapes(spec, colours: c, gaze: HouseHead.gaze)
        func fill(_ i: Int) -> HouseRGB? { if case .pen(let f, _, _, _) = s[i].paint { return f }; return nil }
        // behind (hat), the disc, 2 eyes and 2 brows, three over shapes, the beard, the moustache's line and shape, the scar
        XCTAssertEqual(s.count, 1 + 1 + 4 + 3 + 1 + 2 + 1)
        XCTAssertEqual(fill(0), .ink)                                  // behind, hat ink
        XCTAssertEqual(fill(1), c.skin)                                // the disc
        XCTAssertEqual([fill(6), fill(7), fill(8)], [HouseHead.grey, colour, .ink])   // hair (grey), colour, hat
        XCTAssertEqual(fill(9), HouseHead.grey)                        // the beard, in the hair's ink
        XCTAssertEqual(s[9].path.boundingBoxOfPath, HouseHead.beardPaths["short"]!.boundingBoxOfPath)
        XCTAssertEqual(fill(11), HouseHead.grey)                       // the moustache
        XCTAssertNil(fill(12))                                         // the scar, last
        // a named top's shapes are unchanged by an own block it doesn't use, and a beard adds one shape
        let plain = HouseHead.shapes(HouseHeadSpec(top: "fedora"), colours: c, gaze: HouseHead.gaze)
        XCTAssertEqual(HouseHead.shapes(HouseHeadSpec(top: "fedora", own: spec.own), colours: c, gaze: HouseHead.gaze).count, plain.count)
        let bearded = HouseHead.shapes(HouseHeadSpec(top: "fedora", beard: "full"), colours: c, gaze: HouseHead.gaze)
        XCTAssertEqual(bearded.count, plain.count + 1)
        XCTAssertEqual(bearded.last?.path.boundingBoxOfPath, HouseHead.beardPaths["full"]!.boundingBoxOfPath)
        // the beards' own paths parse, and reach the chin
        for (name, d) in HouseHead.beards {
            let p = try HouseOwnHead.parse(d)
            XCTAssertGreaterThan(p.path.boundingBoxOfPath.maxY, 10, name)
        }
    }

    /// The path text is read as SVG reads it: numbers after a command repeat it, numbers after M are lines, a minus
    /// sign or a second point starts a new number, exponents work; pairs and flattened points are counted as
    /// head_check.py counts them.
    func testOwnPathsAreReadAsSVGReadsThem() throws {
        func read(_ d: String) throws -> (pairs: Int, points: [CGPoint], box: CGRect) {
            let p = try HouseOwnHead.parse(d)
            return (p.pairs, p.points, p.path.boundingBoxOfPath)
        }
        let lines = try read("M0,0 1,1 2,2")                     // implicit lines after M
        XCTAssertEqual(lines.pairs, 3); XCTAssertEqual(lines.points, [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 2, y: 2)])
        let packed = try read("M1-2L3.5.5")                      // "1-2" is 1 and -2; "3.5.5" is 3.5 and .5
        XCTAssertEqual(packed.points, [CGPoint(x: 1, y: -2), CGPoint(x: 3.5, y: 0.5)])
        let curves = try read("M1e1,2 Q1 2 3 4 5 6 7 8")          // an exponent, and a repeated Q
        XCTAssertEqual(curves.pairs, 1 + 2 + 2)
        XCTAssertEqual(curves.points.count, 1 + 8 + 8)
        XCTAssertEqual(curves.points.first, CGPoint(x: 10, y: 2))
        XCTAssertEqual(curves.points.last, CGPoint(x: 7, y: 8))
        let cubic = try read("M0,0 C0,-4 4,-4 4,0 4,4 8,4 8,0 Z M-1,1 L-2,2 Z")   // a repeated C, and a second subpath
        XCTAssertEqual(cubic.pairs, 1 + 3 + 3 + 2)
        XCTAssertEqual(cubic.points.count, 1 + 8 + 8 + 2)
        XCTAssertEqual(cubic.box.minX, -2, accuracy: 1e-9); XCTAssertEqual(cubic.box.maxX, 8, accuracy: 1e-9)
        XCTAssertEqual(try read("M+1,.5 L-.5,1E1").points, [CGPoint(x: 1, y: 0.5), CGPoint(x: -0.5, y: 10)])
    }
}
