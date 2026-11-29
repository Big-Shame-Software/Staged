import CoreGraphics

// Snow for the engine: six-arm asterisks in paper ink, each with a plum hairline outline so they show on a pale sky.
// Deterministic from the seed and the time. The same generator the block prints use.
public enum Snow {
    public static func marks(t: Double, rect: CGRect, seed: UInt64, count: Int = 60) -> [Mark] {
        var rng = PrintRNG(printMix(seed, 0xA2))
        let inner = CGMutablePath(), outline = CGMutablePath()
        for i in 0..<count {
            let x0 = rect.minX + rng.range(0, rect.width)
            let y0 = rng.range(0, rect.height)
            let speed = rng.range(0.4, 0.7) * rect.height * 0.5
            let y = rect.minY + (y0 + speed * CGFloat(t)).truncatingRemainder(dividingBy: rect.height)
            let x = x0 + 6 * sin(CGFloat(t) * 0.9 + CGFloat(i))
            let arm = rng.range(3.5, 5)
            for a in 0..<3 {
                let ang = CGFloat(a) * CGFloat.pi / 3
                let dx = cos(ang) * arm, dy = sin(ang) * arm
                for path in [inner, outline] {
                    path.move(to: pt(x - dx, y - dy))
                    path.addLine(to: pt(x + dx, y + dy))
                }
            }
        }
        return [M(outline, fill: nil, stroke: .plum, layer: 7, sortY: 5000, line: 2.6),
                M(inner, fill: nil, stroke: .paper, layer: 7, sortY: 5000, line: 1.0)]
    }
}
