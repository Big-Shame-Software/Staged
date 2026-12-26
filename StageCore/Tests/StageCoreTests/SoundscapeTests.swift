import XCTest
@testable import StageCore

/// The soundscape for Export Video (VX1b, D-0078): made in code, the same every time, levelled to its targets, never
/// over its ceiling, with equal-power crossfades.
final class SoundscapeTests: XCTestCase {
    static let packs = VideoExportTests.root.appendingPathComponent("Resources/Packs")
    static func trailer(_ pack: String) throws -> HouseReel {
        try HouseReel(path: packs.appendingPathComponent("\(pack).stagedreel/reels/trailer.reel").path)
    }

    /// The whole of a soundscape, made a chunk at a time as the export makes it.
    static func all(_ s: Soundscape, chunk: Int = 4800) -> [Float] {
        var out: [Float] = []
        out.reserveCapacity(2 * s.sampleCount)
        while s.position < s.sampleCount { out += s.next(chunk) }
        return out
    }

    static func place(_ frame: String, _ time: String, rain: Bool = false, snow: Bool = false) -> Soundscape.Place {
        Soundscape.Place(frame: frame, time: time, rain: rain, snow: snow)
    }

    /// A made-up reel of one scene for each kind of place: every family, storms included.
    static let everyPlace: [Soundscape.Place] = [
        place("open", "day"), place("open", "dawn"), place("open", "sunset"), place("open", "night"),
        place("open", "day", rain: true), place("open", "night", snow: true), place("open", "storm"),
        place("street", "day"), place("street", "sunset"), place("street", "night"), place("street", "night", snow: true),
        place("street", "storm"),
        place("room", "dim"), place("room", "lit"), place("room", "day", rain: true), place("room", "storm"),
    ]
    static func everyPlaceReel(seconds: Double) -> Soundscape {
        let scenes = everyPlace.enumerated().map { Soundscape.Scene(id: "p\($0.offset)", place: $0.element, duration: seconds) }
        return Soundscape(title: "every place", scenes: scenes, seconds: seconds * Double(scenes.count))
    }

    // MARK: the seed rule and determinism

    /// VX1's seed rule, unchanged: these are the seeds VX1's trial reported for Plan 9's trailer.
    func testTheSeedRuleIsVX1s() {
        XCTAssertEqual(Soundscape.seed(title: "Plan 9 from Outer Space (trailer)", scene: "u3"), 0xfa110878aac4db98)
        XCTAssertEqual(Soundscape.seed(title: "Plan 9 from Outer Space (trailer)", scene: "u6"), 0xfa110d78aac4e417)
        // each family has a generator of its own
        let s = Soundscape.seed(title: "x", scene: "y")
        XCTAssertEqual(Set(Soundscape.Family.allCases.map { Soundscape.familySeed(s, $0) }).count, Soundscape.Family.allCases.count)
    }

    /// The same reel makes the same sound, byte for byte, made twice and in chunks of a different size.
    func testTheSameBytesTwice() throws {
        let reel = try Self.trailer("Street Scene")
        let a = Self.all(Soundscape(reel: reel, seconds: 12))
        let b = Self.all(Soundscape(reel: reel, seconds: 12), chunk: 1777)
        XCTAssertEqual(a.count, 12 * 48_000 * 2)
        XCTAssertTrue(a.withUnsafeBytes { x in b.withUnsafeBytes { y in x.elementsEqual(y) } }, "byte for byte")
        // another title gives another sound
        let other = Soundscape(title: "another", scenes: [Soundscape.Scene(id: "u5", place: Self.place("street", "sunset"), duration: 12)], seconds: 12)
        XCTAssertNotEqual(Array(Self.all(other)[100_000..<100_100]), Array(a[100_000..<100_100]))
    }

    /// A clip of the reel makes the same samples as the same stretch of the whole reel (away from the clip's own fades).
    func testAClipMatchesTheWholeReel() {
        let scenes = [Soundscape.Scene(id: "a", place: Self.place("street", "sunset"), duration: 8),
                      Soundscape.Scene(id: "b", place: Self.place("open", "day"), duration: 8)]
        let whole = Self.all(Soundscape(title: "clip", scenes: scenes, seconds: 16))
        let clip = Self.all(Soundscape(title: "clip", scenes: scenes, from: 3, seconds: 10))   // starts inside a, crosses the cut at 8 s
        let r = 48_000
        var same = 0
        for k in (2 * r)..<(8 * r) where clip[2 * k] == whole[2 * (3 * r + k)] && clip[2 * k + 1] == whole[2 * (3 * r + k) + 1] { same += 1 }
        XCTAssertEqual(same, 6 * r, "every sample of the clip's middle is the whole reel's")
    }

    // MARK: safe samples

    /// No NaN or infinity, and no sample at or over the ceiling (−6 dBFS), in every kind of place, storms included,
    /// and in the two bundled trailers (Ethan Frome, a download since P5, is no longer here).
    func testNoNaNAndNothingOverTheCeiling() throws {
        var sources = [Self.everyPlaceReel(seconds: 6)]
        for p in ["Plan 9 from Outer Space", "Street Scene"] {
            let reel = try Self.trailer(p)
            sources.append(Soundscape(reel: reel, seconds: 15))
        }
        for s in sources {
            let x = Self.all(s)
            XCTAssertFalse(x.contains { !$0.isFinite }, "\(s.title): a NaN or infinity")
            let peak = x.map(abs).max() ?? 1
            XCTAssertLessThan(peak, Soundscape.ceiling, "\(s.title): over the ceiling")
            XCTAssertGreaterThan(peak, 0.01, "\(s.title): not silent")
        }
    }

    // MARK: crossfades

    /// At every cut the scene going out and the scene coming in have gains whose squares sum to 1 (equal power), over
    /// 1.5 s, or half the shorter scene when a scene is shorter than that; 1 inside a scene.
    func testCrossfadesAreEqualPower() {
        let durations = [10.0, 1.0, 4.0, 1.2, 20.0]
        let scenes = durations.enumerated().map { Soundscape.Scene(id: "s\($0.offset)", place: Self.place("open", "day"), duration: $0.element) }
        let s = Soundscape(title: "cuts", scenes: scenes, seconds: durations.reduce(0, +))
        XCTAssertEqual(s.half[1], 24_000, "half of the 1 s scene")
        XCTAssertEqual(s.half[3], 28_800, "half of the 1.2 s scene")
        XCTAssertEqual(s.half[4], 28_800)
        let full = Soundscape(title: "cuts", scenes: [scenes[0], scenes[4]], seconds: 30)
        XCTAssertEqual(full.half[1], 36_000, "0.75 s each side: 1.5 s")
        for t in [s, full] {
            for g in stride(from: 0, to: t.reelSamples, by: 7) {
                let sum = t.scenes.indices.reduce(Float(0)) { $0 + powf(t.sceneGain($1, at: g), 2) }
                XCTAssertEqual(sum, 1, accuracy: 1e-5, "power at sample \(g)")
                if abs(sum - 1) > 1e-5 { return }
            }
        }
        // inside a scene, away from its cuts, the gain is 1
        XCTAssertEqual(s.sceneGain(0, at: 48_000), 1)
        XCTAssertEqual(s.sceneGain(4, at: s.reelSamples - 48_000), 1)
    }

    // MARK: levels

    /// Each scene is levelled to its target: its steady middle's RMS, after the limit, within 1 dB of the target, in
    /// every kind of place. A storm only within 6 dB: VX1's thunder is loud and rare, so a short scene holds fewer claps
    /// than the 30 s it is measured over, and the limit takes the claps' peaks. No pack has a storm (D-0078).
    func testEachSceneIsAtItsTarget() {
        let s = Self.everyPlaceReel(seconds: 20)
        _ = Self.all(s)
        let report = s.report()
        XCTAssertEqual(report.count, Self.everyPlace.count)
        for r in report {
            let steady = try? XCTUnwrap(r.steadyRMS)
            let tolerance: Float = r.place.time == "storm" ? 6 : 1
            XCTAssertEqual(steady ?? 0, r.target, accuracy: tolerance, "\(r.place) \(r.families.map(\.rawValue))")
        }
    }

    /// The two bundled trailers' scenes at their targets (each scene with a steady middle of 10 s or more), and the targets
    /// themselves: the bed at −30 dBFS, and Street Scene's place about 8 dB under what VX1 made.
    func testTheTrailersAreAtTheirTargets() throws {
        for p in ["Plan 9 from Outer Space", "Street Scene"] {
            let reel = try Self.trailer(p)
            let total = StageTimeline(durations: (0..<reel.sceneCount).map { max(1, reel.duration(scene: $0)) }).total
            let s = Soundscape(reel: reel, seconds: min(total, 60))
            _ = Self.all(s)
            for r in s.report() where r.steadySeconds >= 10 {
                XCTAssertEqual(r.steadyRMS ?? 0, r.target, accuracy: 1, "\(p) \(r.id)")
            }
        }
        for p in Self.everyPlace {
            XCTAssertEqual(Soundscape.levels(for: p).first?.family, .bed)
            XCTAssertEqual(Soundscape.levels(for: p).first?.target ?? 0, -30, accuracy: 0.01)
        }
        let street = Self.place("street", "sunset")
        let vx1 = 10 * log10f(Soundscape.levels(for: street).reduce(0) { $0 + powf(10, $1.vx1Level / 10) })
        XCTAssertEqual(Soundscape.target(for: street) - vx1, -8.6, accuracy: 0.05)
        XCTAssertEqual(Soundscape.levels(for: street).first { $0.family == .traffic }?.change ?? 0, -8.6, accuracy: 0.05)
    }

    /// A reel of one scene, a clip shorter than two end fades (its fades halve), and a reel with no scene (no sound).
    func testOneSceneAShortClipAndNoScene() {
        let one = Soundscape(title: "one", scenes: [Soundscape.Scene(id: "a", place: Self.place("room", "lit"), duration: 3)], seconds: 1)
        let x = Self.all(one)
        XCTAssertEqual(x.count, 2 * 48_000)
        XCTAssertEqual(one.endFade(24_000), 1, accuracy: 1e-4, "full at the middle of a 1 s clip")
        XCTAssertLessThan(one.endFade(0), 0.001)
        XCTAssertLessThan(one.endFade(47_999), 0.001)
        XCTAssertLessThan(abs(x[0]) + abs(x[x.count - 1]), 0.001, "faded in and out")
        XCTAssertFalse(x.contains { !$0.isFinite })
        let none = Soundscape(title: "none", scenes: [], seconds: 5)
        XCTAssertEqual(none.sampleCount, 0)
        XCTAssertEqual(none.next(4800), [])
        XCTAssertTrue(none.report().isEmpty)
    }

    /// Memory stays bounded: only the scenes sounding at the moment are held, two at most (at a crossfade).
    func testOnlyTheSoundingScenesAreHeld() {
        let scenes = (0..<20).map { Soundscape.Scene(id: "s\($0)", place: Self.place($0 % 2 == 0 ? "room" : "open", "dim"), duration: 1.3) }
        let s = Soundscape(title: "many", scenes: scenes, seconds: 26)
        s.prepare()
        XCTAssertEqual(s.heldVoices, 1)
        var most = 0
        while s.position < s.sampleCount { _ = s.next(4800); most = max(most, s.heldVoices) }
        XCTAssertEqual(most, 2)
        XCTAssertEqual(s.heldVoices, 0, "every voice let go at the end")
        XCTAssertEqual(s.report().count, 20)
    }

    /// The level table still matches what VX1's gains make (a loose check over two seeds of 20 s), so a change to a
    /// family's synthesis can't move its targets unseen behind the ±10 dB correction.
    func testTheLevelTableIsMeasured() {
        for (p, f, tolerance) in [(Self.place("open", "day"), Soundscape.Family.bed, Float(1)), (Self.place("room", "dim"), .bed, 1),
                                  (Self.place("open", "day"), .wind, 2.5), (Self.place("street", "day"), .traffic, 2.5)] {
            let v = (0..<2).compactMap { Soundscape.vx1Level(f, place: p, seed: Soundscape.seed(title: "table", scene: "s\($0)"), seconds: 20) }
            let mean = 10 * log10f(v.reduce(0) { $0 + powf(10, $1 / 10) } / Float(v.count))
            let table = Soundscape.levels(for: p).first { $0.family == f }?.vx1Level ?? 0
            XCTAssertEqual(mean, table, accuracy: tolerance, "\(f.rawValue) in \(p.frame) \(p.time)")
        }
    }

    /// The families each place calls for: VX1's rules.
    func testTheFamiliesFollowThePlace() {
        func f(_ p: Soundscape.Place) -> [Soundscape.Family] { Soundscape.levels(for: p).map(\.family) }
        XCTAssertEqual(f(Self.place("open", "day")), [.bed, .wind, .birds])
        XCTAssertEqual(f(Self.place("open", "night")), [.bed, .wind, .crickets])
        XCTAssertEqual(f(Self.place("open", "night", snow: true)), [.bed, .snowHush])
        XCTAssertEqual(f(Self.place("open", "storm")), [.bed, .wind, .rain, .thunder])
        XCTAssertEqual(f(Self.place("street", "sunset")), [.bed, .wind, .traffic])
        XCTAssertEqual(f(Self.place("room", "dim")), [.bed])
        XCTAssertEqual(f(Self.place("room", "lit")), [.bed, .hum])
        XCTAssertEqual(f(Self.place("room", "day", rain: true)), [.bed, .rain])
    }
}
