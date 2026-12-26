import Foundation
import CoreGraphics

/// The release checks' reader for a shot of the player's window (AC3, D-0082). The player draws the picture inside a
/// 2-point black border (`.border(Color.black, width: 2)`), so the picture is found by that border, never by where the
/// window's chrome happens to sit, and only the picture inside it is compared with StageRender's still, with a
/// tolerance, never pixel for pixel (macOS draws its chrome a little differently from release to release). It reads
/// pixels only: no app, no window.
public enum WindowShot {
    /// An image as 8-bit RGBA in sRGB, top row first.
    public struct Pixels {
        public let width: Int, height: Int
        public let data: [UInt8]

        public init?(_ image: CGImage) {
            let w = image.width, h = image.height
            guard w > 0, h > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
            var bytes = [UInt8](repeating: 0, count: w * h * 4)
            let ok = bytes.withUnsafeMutableBytes { buf -> Bool in
                guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
                ctx.interpolationQuality = .high
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))   // a bitmap context's first row is the top
                return true
            }
            guard ok else { return nil }
            width = w; height = h; data = bytes
        }

        /// Whether the pixel at (x, y), y from the top, is black enough to be the border. A window's shot leaves the
        /// parts the system draws (the window's own background) transparent, which reads as black with no alpha: those
        /// never count.
        func dark(_ x: Int, _ y: Int) -> Bool {
            let i = (y * width + x) * 4
            return data[i + 3] >= 250 && data[i] < WindowShot.darkLevel && data[i + 1] < WindowShot.darkLevel
                && data[i + 2] < WindowShot.darkLevel
        }
    }

    /// A channel below this on all three counts as the border's black.
    public static let darkLevel: UInt8 = 40
    /// The border's runs are at least this many pixels long: the smallest picture the player draws is 300 points high.
    public static let minimumEdge = 120

    /// The outer edge of the picture's border in the shot, in pixels with y from the top: the largest rectangle whose
    /// four sides are unbroken black lines. Nil when there is none (no picture in the shot).
    public static func border(_ p: Pixels) -> CGRect? {
        // every long black run on every row: a top or bottom edge
        var runs: [(y: Int, x0: Int, x1: Int)] = []
        for y in 0..<p.height {
            var x = 0
            while x < p.width {
                guard p.dark(x, y) else { x += 1; continue }
                let s = x
                while x < p.width && p.dark(x, y) { x += 1 }
                if x - s >= minimumEdge { runs.append((y, s, x - 1)) }
            }
        }
        func column(_ x: Int, _ y0: Int, _ y1: Int) -> Bool {
            guard x >= 0, x < p.width else { return false }
            var y = y0
            while y <= y1 { if !p.dark(x, y) { return false }; y += 1 }
            return true
        }
        var best: CGRect? = nil
        var tried = Set<String>()
        for top in runs {
            // only the first row of a thick edge starts a rectangle
            if tried.contains("\(top.x0),\(top.x1)") { continue }
            for bottom in runs.reversed() where bottom.y - top.y >= minimumEdge {
                // the same span, give or take a pixel of antialiasing at the corners
                let x0 = max(top.x0, bottom.x0), x1 = min(top.x1, bottom.x1)
                guard abs(top.x0 - bottom.x0) <= 2, abs(top.x1 - bottom.x1) <= 2, x1 - x0 >= minimumEdge else { continue }
                guard column(x0, top.y, bottom.y), column(x1, top.y, bottom.y) else { continue }
                let r = CGRect(x: x0, y: top.y, width: x1 - x0 + 1, height: bottom.y - top.y + 1)
                if best.map({ r.width * r.height > $0.width * $0.height }) ?? true { best = r }
                tried.insert("\(top.x0),\(top.x1)")
                break
            }
        }
        return best
    }

    /// How a shot's picture compares with a still: the picture's box in the shot (the border's outer edge, y from the
    /// top), and over the part inside the margin, the mean difference per channel (0 to 255) and the share of pixels
    /// more than 32 apart on some channel.
    public struct Comparison: Equatable {
        public let picture: CGRect
        public let mean: Double
        public let over32: Double
    }

    /// Left out at each side of the picture: the border, which SwiftUI draws over the picture's own edge (2 points,
    /// 4 pixels on a Retina screen), with room to spare.
    public static let margin = 8

    /// Finds the picture's border in `shot`, draws the still at the picture's size with `still(width, height)` (the
    /// check draws it at the picture's own width, as the player does, and it is fitted to the box to the pixel), and
    /// compares the two inside the margin. Nil when the shot has no picture or the still can't be drawn.
    public static func compare(shot: CGImage, still: (Int, Int) -> CGImage?) -> Comparison? {
        guard let p = Pixels(shot), let box = border(p) else { return nil }
        let w = Int(box.width), h = Int(box.height)
        guard let s = still(w, h), let sp = Pixels(scaled(s, w, h)) else { return nil }
        var sum = 0, over = 0, n = 0
        let ox = Int(box.minX), oy = Int(box.minY)
        for y in margin..<(h - margin) {
            for x in margin..<(w - margin) {
                let a = ((oy + y) * p.width + ox + x) * 4, b = (y * w + x) * 4
                var worst = 0
                for c in 0..<3 {
                    let d = abs(Int(p.data[a + c]) - Int(sp.data[b + c]))
                    sum += d
                    worst = max(worst, d)
                }
                if worst > 32 { over += 1 }
                n += 1
            }
        }
        guard n > 0 else { return nil }
        return Comparison(picture: box, mean: Double(sum) / Double(n * 3), over32: Double(over) / Double(n))
    }

    /// `image` drawn at exactly w by h pixels (the still and the picture can differ by a pixel in shape).
    static func scaled(_ image: CGImage, _ w: Int, _ h: Int) -> CGImage {
        guard image.width != w || image.height != h, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return ctx.makeImage() ?? image
    }
}
