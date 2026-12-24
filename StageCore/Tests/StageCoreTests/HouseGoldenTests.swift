import XCTest
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
@testable import StageCore

/// Golden test for house-style recipes (D-0027, D-0029): every recipe in HouseStyle's export (Tests/house/, copied
/// unchanged from HouseStyle's export/staged/) is drawn by StageCore and compared with the last panel of its
/// reference step strip, which HouseStyle's render.py drew. The panel is rebuilt with render.py's own layout: a
/// 220 by 240 view at 2×, the drawing's ink box padded 8% (4% below), fitted and set on its bottom edge.
///
/// Compared: every pixel of the panel except its 3-pixel frame and its step number; a person's house head counts
/// (D-0031). A pixel differs when a channel is off by more than
/// `channelSlack`; a drawing passes when its differing pixels are at most `tolerance` of its ink pixels.
///
/// Set HOUSE_GOLDEN_OUT to a folder to get each drawing's render, the reference panel and a side-by-side there,
/// with report.tsv.
final class HouseGoldenTests: XCTestCase {
    static let channelSlack = 24
    static let tolerance = 0.005         // D-0029: half of one percent of the drawing's ink pixels
    /// Strips allowed more than `tolerance`, each by name with its reason (D-0055; BACKLOG `house-head-strip-aa`, which
    /// is to find the cause so these can go). A strip over its allowance still fails, and an allowance naming no strip
    /// fails too, so none can outlive its drawing.
    static let allowances: [String: (share: Double, why: String)] = [
        "street-scene/cast/willie-maurrant": (0.0085, "house-head outline anti-aliasing at a large (child) head size; measured 0.81%; heads matched by eye"),
        "street-scene/cast/abraham-kaplan": (0.0065, "house-head outline anti-aliasing at a large head size; measured 0.61%; heads matched by eye"),
        "stock/cast/pip-the-little-child": (0.0070, "house-head outline anti-aliasing at a large (small child) head size; measured 0.67%; heads matched by eye"),
        "stock/cast/ray-the-shopkeeper": (0.0055, "house-head outline anti-aliasing at a large head size; measured 0.50%; heads matched by eye"),
    ]

    static let house = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tests/house")
    static let paper: (UInt8, UInt8, UInt8) = (0xf4, 0xef, 0xe1)

    // render.py's strip layout, in its layout units (the PNG is twice this)
    static let RENDER: CGFloat = 2, DRAW_W: CGFloat = 220, DRAW_H: CGFloat = 240, PAD: CGFloat = 10, TOP: CGFloat = 28

    struct Result { let name: String; let path: String; let diff: Int; let ink: Int; var share: Double { Double(diff) / Double(max(ink, 1)) } }

    func testEveryExportedRecipeMatchesItsReference() throws {
        let cat = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.house.appendingPathComponent("catalogue/catalogue.json"))) as! [String: Any]
        let out = ProcessInfo.processInfo.environment["HOUSE_GOLDEN_OUT"].map { URL(fileURLWithPath: $0) }
        if let out { try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true) }
        var results: [Result] = []
        for p in cat["productions"] as! [[String: Any]] {
            let pid = p["id"] as! String
            for d in p["drawings"] as! [[String: Any]] {
                let rel = d["recipe"] as! String                              // recipes/<production>/<source>/<name>.json
                let recipe = try HouseRecipe(data: Data(contentsOf: Self.house.appendingPathComponent("catalogue").appendingPathComponent(rel)))
                let ref = Self.house.appendingPathComponent("reference").appendingPathComponent(rel)
                    .deletingPathExtension().appendingPathExtension("png")
                XCTAssertTrue(rel.hasPrefix("recipes/\(pid)/"))
                let key = String(rel.dropFirst("recipes/".count).dropLast(5))
                results.append(try compare(recipe, reference: ref, key: key, out: out))
            }
        }
        XCTAssertEqual(results.count, 491)
        let failed = results.filter { $0.share > (Self.allowances[$0.path]?.share ?? Self.tolerance) }
        for name in Self.allowances.keys.sorted() where !results.contains(where: { $0.path == name }) {
            XCTFail("the allowance for \(name) names no strip in the bundle; remove it")
        }
        var report = "drawing\tdiffering px\tink px\tshare\n"
        for r in results.sorted(by: { $0.share > $1.share }) {
            report += "\(r.path)\t\(r.diff)\t\(r.ink)\t\(String(format: "%.4f", r.share))\n"
        }
        if let out { try report.write(to: out.appendingPathComponent("report.tsv"), atomically: true, encoding: .utf8) }
        let worst = results.map(\.share).max() ?? 0
        print("house golden: \(results.count - failed.count) of \(results.count) within \(Self.tolerance) or their named allowance; worst \(String(format: "%.4f", worst))")
        for f in failed {
            XCTFail("\(f.path): \(f.diff) of \(f.ink) ink pixels differ (\(String(format: "%.2f", f.share * 100))%)")
        }
    }

    func compare(_ r: HouseRecipe, reference: URL, key: String, out: URL?) throws -> Result {
        // the last panel and its view, as render.py lays them out
        let n = r.steps.count
        var box = HouseRecipeDraw.extent(r)
        let pw = box.width * 0.08, ph = box.height * 0.08
        box = CGRect(x: box.minX - pw, y: box.minY - ph, width: box.width + 2 * pw, height: box.height + ph * 1.5)
        let W = Int(Self.DRAW_W * Self.RENDER), H = Int(Self.DRAW_H * Self.RENDER)
        let ox = Int((Self.PAD + CGFloat(n - 1) * (Self.DRAW_W + 20)) * Self.RENDER), oy = Int(Self.TOP * Self.RENDER)
        // render.py prints the viewBox to one decimal place
        let vb = CGRect(x: Self.r1(box.minX), y: Self.r1(box.minY), width: Self.r1(box.width), height: Self.r1(box.height))
        let k = min(Self.DRAW_W / vb.width, Self.DRAW_H / vb.height)
        let s = k * Self.RENDER                                                  // device pixels per canvas unit
        let tx = (CGFloat(W) - vb.width * s) / 2 - vb.minX * s, ty = CGFloat(H) - vb.height * s - vb.minY * s

        // the reference panel
        let src = try XCTUnwrap(CGImageSourceCreateWithURL(reference as CFURL, nil))
        let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(src, 0, nil))
        XCTAssertEqual(img.width, Int((Self.PAD + CGFloat(n) * (Self.DRAW_W + 20)) * Self.RENDER), key)
        let refCtx = Self.bitmap(W, H)
        refCtx.draw(img, in: CGRect(x: -ox, y: -(img.height - oy - H), width: img.width, height: img.height))

        // ours: paper, the dashed ground line, the drawing (the last step's variant when the strip ends on one)
        let ctx = Self.bitmap(W, H)
        ctx.setFillColor(CGColor(srgbRed: 0xf4 / 255.0, green: 0xef / 255.0, blue: 0xe1 / 255.0, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        ctx.translateBy(x: 0, y: CGFloat(H)); ctx.scaleBy(x: 1, y: -1)          // y down, device pixels
        let gy = ty + r.ground * s
        ctx.setStrokeColor(CGColor(srgbRed: 0xbb / 255.0, green: 0xbb / 255.0, blue: 0xbb / 255.0, alpha: 1))
        ctx.setLineWidth(Self.RENDER)
        ctx.setLineDash(phase: 0, lengths: [4 * Self.RENDER, 6 * Self.RENDER])
        ctx.move(to: CGPoint(x: tx + (box.minX - box.width) * s, y: gy)); ctx.addLine(to: CGPoint(x: tx + (box.maxX + box.width) * s, y: gy))
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])
        ctx.saveGState()
        ctx.translateBy(x: tx, y: ty); ctx.scaleBy(x: s, y: s)
        let last = r.steps.last!
        let marks = HouseRecipeDraw.marks(r, look: .strip, variants: last.variant ? [last.label] : [], place: Self.printed)
        HouseRecipeDraw.draw(marks, in: ctx, look: .strip)
        ctx.restoreGState()

        // what isn't compared: the frame and the step number
        let skip: [CGRect] = [CGRect(x: 0, y: 0, width: 34, height: 30)]
        let a = refCtx.data!.assumingMemoryBound(to: UInt8.self), b = ctx.data!.assumingMemoryBound(to: UInt8.self)
        let rowA = refCtx.bytesPerRow, rowB = ctx.bytesPerRow
        // sanity: the reference was read as drawn (paper by the left edge reads exactly #f4efe1)
        XCTAssertEqual([a[rowA * 40 + 4 * 8], a[rowA * 40 + 4 * 8 + 1], a[rowA * 40 + 4 * 8 + 2]], [0xf4, 0xef, 0xe1], key)
        var diff = 0, ink = 0
        let mask = Self.bitmap(W, H)                                              // differences, for the side-by-side
        let mk = mask.data!.assumingMemoryBound(to: UInt8.self)
        for y in 3..<(H - 3) {
            for x in 3..<(W - 3) {
                let pt = CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)
                if skip.contains(where: { $0.contains(pt) }) { continue }
                let i = y * rowA + 4 * x, j = y * rowB + 4 * x
                let pa = (Int(a[i]), Int(a[i + 1]), Int(a[i + 2])), pb = (Int(b[j]), Int(b[j + 1]), Int(b[j + 2]))
                func inked(_ p: (Int, Int, Int)) -> Bool {
                    max(abs(p.0 - Int(Self.paper.0)), abs(p.1 - Int(Self.paper.1)), abs(p.2 - Int(Self.paper.2))) > Self.channelSlack
                }
                if inked(pa) || inked(pb) { ink += 1 }
                if max(abs(pa.0 - pb.0), abs(pa.1 - pb.1), abs(pa.2 - pb.2)) > Self.channelSlack {
                    diff += 1
                    let m = y * mask.bytesPerRow + 4 * x
                    mk[m] = 255; mk[m + 3] = 255
                }
            }
        }
        if let out {
            let name = key.replacingOccurrences(of: "/", with: "--")
            try Self.writeSideBySide([refCtx.makeImage()!, ctx.makeImage()!, mask.makeImage()!],
                                     to: out.appendingPathComponent(name + ".png"))
        }
        return Result(name: r.name, path: key, diff: diff, ink: ink)
    }

    static func r1(_ v: CGFloat) -> CGFloat { CGFloat(Double(String(format: "%.1f", Double(v)))!) }
    static func r4(_ v: CGFloat) -> CGFloat { CGFloat(Double(String(format: "%.4f", Double(v)))!) }

    /// A placed piece's transform as render.py prints it: `translate(x,y) rotate(r, w/2, h/2)` to one decimal place
    /// and `scale(w/100, h/100)` to four.
    static func printed(_ a: HousePlacement) -> CGAffineTransform {
        let cx = r1(a.w / 2), cy = r1(a.h / 2)
        return CGAffineTransform(translationX: r1(a.x) + cx, y: r1(a.y) + cy)
            .rotated(by: r1(a.rotate) * .pi / 180)
            .translatedBy(x: -cx, y: -cy)
            .scaledBy(x: r4(a.w / 100), y: r4(a.h / 100))
    }

    /// An sRGB RGBA bitmap whose rows run top to bottom in memory.
    static func bitmap(_ w: Int, _ h: Int) -> CGContext {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    static func writeSideBySide(_ imgs: [CGImage], to url: URL) throws {
        let gap = 16, w = imgs.map(\.width).reduce(0, +) + gap * (imgs.count - 1), h = imgs.map(\.height).max()!
        let c = bitmap(w, h)
        c.setFillColor(CGColor(gray: 1, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: w, height: h))
        var x = 0
        for i in imgs { c.draw(i, in: CGRect(x: x, y: h - i.height, width: i.width, height: i.height)); x += i.width + gap }
        let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, c.makeImage()!, nil)
        if !CGImageDestinationFinalize(dest) { throw CocoaError(.fileWriteUnknown) }
    }
}
