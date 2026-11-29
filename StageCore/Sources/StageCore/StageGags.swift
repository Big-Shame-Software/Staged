import CoreGraphics

// Staged gag library. Three general forms. Each is written for one story and
// noted with a second story it could serve, so the "two stories" rule is visible. Every gag is a pure function of
// time: the same t gives the same marks. `check()` proves that in headless form.
public enum StageGags {

    // MARK: seen-as
    // One actor is drawn as another shape for a set time, then switches back.
    // Here: the hungry partner sees Wilf as a giant chicken (the chase, beat 5); the shape is a bird prop for now.
    // Second story: a disguise (a man dressed as a bird to get past a guard), or a dream in which a friend is a horse.
    /// The shape an actor is drawn as at time t, or nil when it is drawn as itself.
    public static func seenAs(actor: String, as shape: String, of who: String, t: Double, from: Double, to: Double) -> String? {
        (who == actor && t >= from && t < to) ? shape : nil
    }

    // MARK: tilt
    // A group of marks rotates about a pivot, with an ease, by a small angle. The angle is zero before `start`, eases to
    // `amplitude` over `period` seconds, and then holds.
    // Here: the cabin teeters over the drop as the weight shifts (beat 7, outside); the room slopes (beat 7, inside).
    // Second story: a ship in a storm, rolling to one side and holding.
    public static func tiltAngle(t: Double, start: Double, period: Double, amplitude: CGFloat) -> CGFloat {
        guard t >= start else { return 0 }
        let k = min(1, (t - start) / max(0.001, period))
        return amplitude * CGFloat(sin(k * Double.pi / 2))
    }

    /// The marks whose centre lies in `rect` turned by `angle` about `pivot`; the rest are returned as they are.
    public static func tilt(_ marks: [Mark], pivot: CGPoint, angle: CGFloat, inside rect: CGRect) -> [Mark] {
        guard angle != 0 else { return marks }
        let tf = CGAffineTransform(translationX: -pivot.x, y: -pivot.y)
            .concatenating(CGAffineTransform(rotationAngle: angle))
            .concatenating(CGAffineTransform(translationX: pivot.x, y: pivot.y))
        return marks.map { mk in
            let b = mk.path.boundingBoxOfPath
            guard rect.contains(CGPoint(x: b.midX, y: b.midY)) else { return mk }
            var k = mk
            k.path = transformed(mk.path, tf)
            k.bounds = k.path.boundingBoxOfPath
            return k
        }
    }

    /// Where a point moves under the same turn (used by the check: a point on the pivot must not move).
    public static func turned(_ p: CGPoint, about pivot: CGPoint, angle: CGFloat) -> CGPoint {
        let tf = CGAffineTransform(translationX: -pivot.x, y: -pivot.y)
            .concatenating(CGAffineTransform(rotationAngle: angle))
            .concatenating(CGAffineTransform(translationX: pivot.x, y: pivot.y))
        return p.applying(tf)
    }

    /// The shared lean and slide rule: a figure standing on a tilted floor turns with the floor about the pivot, and then
    /// scrambles uphill (the high side) at a steady pace over `uphill` seconds, up to 60 units. It is the same rule for
    /// every figure and every place; the staging file names only the pivot, the angle and the timing.
    public static func slide(_ p: CGPoint, pivot: CGPoint, angle: CGFloat, elapsed: Double, uphill: Double) -> CGPoint {
        let q = turned(p, about: pivot, angle: angle)
        guard angle != 0 else { return q }
        let dir: CGFloat = angle < 0 ? 1 : -1                  // the high side: right when the angle is negative
        let k = CGFloat(min(1, max(0, elapsed) / max(0.01, uphill)))
        return CGPoint(x: q.x + dir * 60 * k, y: q.y)
    }

    // MARK: prop-puppet
    // Props move as if a hand worked them: each one hops and sways on a period, with a phase per prop, close shot.
    // Here: the forks and the bread rolls dance on the table (beat 6). The motion is periodic in `period` seconds.
    // Second story: a puppet show, where a stick puppet hops and sways on a string.
    public static func puppetOffset(t: Double, index: Int, start: Double, period: Double, amplitude: CGFloat) -> CGPoint {
        guard t >= start else { return .zero }
        let u = (t - start) / max(0.001, period)
        let phase = Double(index) * 0.5
        let hop = CGFloat(abs(sin(u * Double.pi + phase))) * amplitude
        let sway = CGFloat(cos(u * 2 * Double.pi + phase)) * amplitude * 0.4
        return CGPoint(x: sway, y: -hop)
    }

    // MARK: checks

    /// Deterministic checks, one line each. A line that does not say PASS is a failure.
    public static func check() -> [String] {
        var out: [String] = []
        func line(_ name: String, _ ok: Bool) { out.append((ok ? "PASS " : "FAIL ") + name) }

        // seen-as: the shape only inside its window, for the one actor, and the same answer every time
        let inside = seenAs(actor: "wilf", as: "bird", of: "wilf", t: 3, from: 0, to: 6)
        let before = seenAs(actor: "wilf", as: "bird", of: "wilf", t: -1, from: 0, to: 6)
        let after = seenAs(actor: "wilf", as: "bird", of: "wilf", t: 6, from: 0, to: 6)
        let other = seenAs(actor: "wilf", as: "bird", of: "hal", t: 3, from: 0, to: 6)
        line("seen-as shows the shape inside its window only", inside == "bird" && before == nil && after == nil && other == nil)
        line("seen-as is the same at the same t", seenAs(actor: "wilf", as: "bird", of: "wilf", t: 3, from: 0, to: 6) == inside)

        // tilt: zero before the start, monotone, reaches the amplitude at start + period and holds
        let a: CGFloat = 0.07
        line("tilt is zero before its start", tiltAngle(t: 1.9, start: 2, period: 3, amplitude: a) == 0)
        var mono = true, last: CGFloat = -1
        for i in 0...60 {
            let v = tiltAngle(t: 2 + Double(i) * 0.05, start: 2, period: 3, amplitude: a)
            if v + 1e-9 < last { mono = false }
            last = v
        }
        line("tilt eases in monotonically", mono)
        line("tilt reaches its amplitude at start + period and holds", abs(tiltAngle(t: 5, start: 2, period: 3, amplitude: a) - a) < 1e-6 && abs(tiltAngle(t: 9, start: 2, period: 3, amplitude: a) - a) < 1e-6)
        let pivot = CGPoint(x: 1280, y: 1250)
        let moved = turned(pivot, about: pivot, angle: a)
        line("tilt keeps the pivot fixed", abs(moved.x - pivot.x) < 1e-6 && abs(moved.y - pivot.y) < 1e-6)
        let far = turned(CGPoint(x: 1560, y: 1250), about: pivot, angle: a)
        line("tilt moves a point off the pivot by the angle", abs(far.y - pivot.y) > 1 && abs(far.x - pivot.x) < 300)
        let sq = [M(rectP(1400, 1000, 40, 40), fill: .grey, layer: 4, sortY: 0)]
        line("tilt with zero angle leaves the marks as they were", tilt(sq, pivot: pivot, angle: 0, inside: CGRect(x: 0, y: 0, width: 3000, height: 3000))[0].path.boundingBoxOfPath == sq[0].path.boundingBoxOfPath)

        // lean and slide: a figure turns with the floor, then climbs the high side; the pivot itself does not move
        let pivotSlide = slide(pivot, pivot: pivot, angle: -0.05, elapsed: 0, uphill: 3)
        line("slide keeps the pivot fixed before any climb", abs(pivotSlide.x - pivot.x) < 1e-6 && abs(pivotSlide.y - pivot.y) < 1e-6)
        let f0 = CGPoint(x: 400, y: 1690)
        let s0 = slide(f0, pivot: CGPoint(x: -200, y: 1690), angle: -0.05, elapsed: 0, uphill: 3)
        let s3 = slide(f0, pivot: CGPoint(x: -200, y: 1690), angle: -0.05, elapsed: 3, uphill: 3)
        line("slide climbs the high side over its time, then holds", s3.x - s0.x > 59 && s0.x == turned(f0, about: CGPoint(x: -200, y: 1690), angle: -0.05).x)
        line("slide is the same at the same time", slide(f0, pivot: CGPoint(x: -200, y: 1690), angle: -0.05, elapsed: 1.5, uphill: 3) == slide(f0, pivot: CGPoint(x: -200, y: 1690), angle: -0.05, elapsed: 1.5, uphill: 3))

        // prop-puppet: periodic in its period, zero before its start, the same at the same t
        let p0 = puppetOffset(t: 4, index: 0, start: 1, period: 1.2, amplitude: 10)
        let p1 = puppetOffset(t: 4 + 1.2, index: 0, start: 1, period: 1.2, amplitude: 10)
        line("prop-puppet repeats every period", abs(p0.x - p1.x) < 1e-6 && abs(p0.y - p1.y) < 1e-6)
        line("prop-puppet is still before its start", puppetOffset(t: 0.5, index: 1, start: 1, period: 1.2, amplitude: 10) == .zero)
        line("prop-puppet stays within its amplitude", (0...40).allSatisfy { i in
            let q = puppetOffset(t: 1 + Double(i) * 0.05, index: 1, start: 1, period: 1.2, amplitude: 10)
            return abs(q.x) <= 4.0 + 1e-6 && q.y >= -10 - 1e-6 && q.y <= 1e-6
        })
        return out
    }
}
