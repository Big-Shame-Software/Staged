import Foundation

// The soundscape for Export Video (VX1b, D-0078): a background sound made in code from noise, filters and tones, which
// follows each scene's place (its frame, its time of day, its rain and snowfall). No recordings, no samples, no speech,
// no music, no network. VX1's nine families, as the owner accepted them (VX1's deck, question 2), each from its own
// seeded generator:
//
//   air bed (every scene), wind (open, a little on a street, stronger in a storm), rain (rain or storm), thunder
//   (storm), snow hush (snowfall: the wind darkened, and no birds or crickets), traffic (street), birds (open, day or
//   dawn), crickets (open, sunset or night, dry), lamp hum (room, lit).
//
// The same reel always makes the same sound, byte for byte (VX1's seed rule): each scene is seeded with FNV-1a 64 of
// "staged-vx1" NUL <reel title> NUL <scene id>, and each family runs its own xorshift64* generator from that seed. A
// clip of the reel makes the same samples as the same stretch of the whole reel.
//
// Levels (VX1b): each scene's families are levelled to a target, not given fixed gains. Before a scene plays, each of
// its families is run once on its own to measure its level over what the scene will play, and given the gain that puts
// it at its target. The bed is at −30 dBFS RMS (VX1's plan), and every other family keeps the balance against the bed
// that VX1 gave it and the owner accepted, with the seed's swing taken out. Outdoors that is 8.6 dB down from VX1, which
// brings Street Scene's traffic down about 9 dB (VX1's Street Scene was about 10 dB louder than planned).
//
// Mixing: equal-power 1.5 s crossfades at the cuts, 2 s fades at the start and end of the video, and a soft limit
// (tanh) whose ceiling is −6 dBFS, so no sample can reach it. The sound is made in order, a chunk at a time: only the
// scenes sounding at the moment are held, never the whole reel (swift-mac-memory-this-mac).

public final class Soundscape {
    /// 48 kHz stereo (the video's AAC track).
    public static let rate = 48_000.0
    /// Seconds: the crossfade at a cut (shorter when a scene is shorter than it), and the fades at the ends.
    public static let crossfade = 1.5, endFade = 2.0
    /// The soft limit's ceiling, −6 dBFS: no sample reaches it.
    public static let ceiling: Float = 0.5
    /// An event family (traffic, birds, crickets, thunder) is measured over at least this many seconds, so a short scene
    /// with no car passing isn't turned up until the next car is loud.
    public static let eventWindow = 30.0
    /// The most a family's level is corrected, either way, from VX1's own level (dB).
    public static let maxCorrection: Float = 10

    /// What a scene's place says about its sound.
    public struct Place: Equatable, Sendable {
        public var frame: String, time: String, rain: Bool, snow: Bool
        public init(frame: String, time: String, rain: Bool, snow: Bool) {
            self.frame = frame; self.time = time; self.rain = rain; self.snow = snow
        }
        var outdoor: Bool { frame != "room" }
        var storm: Bool { time == "storm" }
    }

    /// The nine families.
    public enum Family: String, CaseIterable, Sendable {
        case bed = "air bed", wind, rain, thunder, snowHush = "snow hush", traffic, birds, crickets, hum = "lamp hum"
        /// Families made of events (a car, a chirp, a pulse train, a clap) rather than a steady sound.
        var isEvents: Bool { [.thunder, .traffic, .birds, .crickets].contains(self) }
    }

    /// A family in a place: VX1's gain for it there (its fixed gain in the trial, the trial's +9.5 dB master folded in),
    /// VX1's level with that gain (dBFS RMS before the limit: the mean over 32 seeds of 60 s), and VX1b's change (dB).
    public struct Level: Sendable {
        public let family: Family
        public let vx1Gain: Float, vx1Level: Float, change: Float
        /// The level this family is set to in a scene there (dBFS RMS, before the soft limit).
        public var target: Float { vx1Level + change }
    }

    /// The bed's level in every place (dBFS RMS): VX1's plan.
    public static let bedTarget: Float = -30

    /// The families a place calls for, with their levels. VX1's rules for which family sounds where are unchanged.
    ///
    /// The targets: the bed at −30 dBFS, indoors and out, and every other family where VX1 put it against the bed, the
    /// balance the owner accepted. With VX1's gains the bed was −21.4 dBFS outdoors and −30.2 in, so outdoors everything
    /// comes down 8.6 dB (Street Scene's traffic with it: about 9 dB) and indoors it goes up 0.2 dB.
    public static func levels(for p: Place) -> [Level] {
        let master: Float = 3   // VX1's +9.5 dB master, folded into each family's gain
        let bed = p.outdoor ? VX1.bedOut : VX1.bedIn, change = bedTarget - bed
        var out: [Level] = []
        func add(_ f: Family, _ g: Float, _ level: Float) {
            out.append(Level(family: f, vx1Gain: g * master, vx1Level: level, change: change))
        }
        add(.bed, p.outdoor ? 0.045 : 0.022, bed)
        let windFamily: Family = p.snow ? .snowHush : .wind
        if p.frame == "open" {
            add(windFamily, p.storm ? 0.11 : (p.snow ? 0.07 : 0.05),
                p.storm ? (p.snow ? VX1.windOpenStormSnow : VX1.windOpenStorm) : (p.snow ? VX1.windOpenSnow : VX1.windOpen))
        } else if p.frame == "street" {
            add(windFamily, p.storm ? 0.07 : 0.02,
                p.storm ? (p.snow ? VX1.windStreetStormSnow : VX1.windStreetStorm) : (p.snow ? VX1.windStreetSnow : VX1.windStreet))
        }
        if p.rain || p.storm { add(.rain, p.outdoor ? 0.035 : 0.012, p.outdoor ? VX1.rainOut : VX1.rainIn) }
        if p.storm { add(.thunder, p.outdoor ? 0.35 : 0.2, p.outdoor ? VX1.thunderOut : VX1.thunderIn) }
        if p.frame == "street" {
            let dusk = ["night", "sunset", "dim"].contains(p.time)
            add(.traffic, dusk ? 0.05 : 0.08, p.time == "night" ? VX1.trafficNight : (dusk ? VX1.trafficDusk : VX1.trafficDay))
        }
        if p.frame == "open" && ["day", "dawn"].contains(p.time) && !p.snow && !p.storm {
            add(.birds, 0.03, p.time == "dawn" ? VX1.birdsDawn : VX1.birdsDay)
        }
        if p.frame == "open" && ["sunset", "night"].contains(p.time) && !p.snow && !p.storm && !p.rain {
            add(.crickets, p.time == "night" ? 0.018 : 0.011, p.time == "night" ? VX1.cricketsNight : VX1.cricketsSunset)
        }
        if p.frame == "room" && p.time == "lit" { add(.hum, 0.006, VX1.hum) }
        return out
    }

    /// A place's target for the whole scene: its families' targets summed as power (dBFS RMS).
    public static func target(for p: Place) -> Float {
        10 * log10f(levels(for: p).reduce(0) { $0 + powf(10, $1.target / 10) })
    }

    /// VX1's levels with its fixed gains (dBFS RMS before the limit: the power mean over 32 seeds of 60 s each, measured
    /// on 2026-12-25 by `StageRender --sound-vx1`, which measures them again).
    enum VX1 {
        static let bedOut: Float = -21.4, bedIn: Float = -30.2
        static let windOpen: Float = -29.7, windOpenSnow: Float = -26.6, windOpenStorm: Float = -22.9, windOpenStormSnow: Float = -22.6
        static let windStreet: Float = -37.7, windStreetSnow: Float = -37.4, windStreetStorm: Float = -26.8, windStreetStormSnow: Float = -26.6
        static let rainOut: Float = -29.1, rainIn: Float = -51.9, thunderOut: Float = -11.0, thunderIn: Float = -15.9
        static let trafficDay: Float = -21.8, trafficDusk: Float = -25.8, trafficNight: Float = -28.0
        static let birdsDay: Float = -41.8, birdsDawn: Float = -40.6, cricketsNight: Float = -43.6, cricketsSunset: Float = -47.9
        static let hum: Float = -36.3
    }

    // MARK: the seed rule

    /// FNV-1a 64 of "staged-vx1", the reel's title and the scene's id, joined by NULs (VX1's rule).
    public static func seed(title: String, scene: String) -> UInt64 {
        var h: UInt64 = 0xcbf29ce484222325
        for b in Array("staged-vx1\u{0}\(title)\u{0}\(scene)".utf8) { h = (h ^ UInt64(b)) &* 0x100000001b3 }
        return h
    }

    /// Each family's generator: the scene's seed with the family's own tag mixed in.
    static func familySeed(_ seed: UInt64, _ f: Family) -> UInt64 {
        var h = seed
        for b in Array(f.rawValue.utf8) { h = (h ^ UInt64(b)) &* 0x100000001b3 }
        return h
    }

    // MARK: the reel's scenes

    public struct Scene: Sendable {
        public var id: String, place: Place, duration: Double
        public init(id: String, place: Place, duration: Double) { self.id = id; self.place = place; self.duration = duration }
    }

    /// A scene's measured sound so far: post-limit RMS and peak over the samples it owns (from its cut to the next),
    /// and the same over its steady middle (no crossfade, no end fade), which is what its target is checked against.
    public struct SceneReport: Sendable {
        public var id: String, place: Place, families: [Family], seed: UInt64
        public var target: Float
        public var gains: [Float]
        public var rms: Float, peak: Float, steadyRMS: Float?, seconds: Double, steadySeconds: Double
    }

    public let title: String
    public let scenes: [Scene]
    /// The clip: its first sample on the reel, and its length in samples.
    public let firstSample: Int, sampleCount: Int
    /// Samples made so far (the next sample of the clip to make).
    public private(set) var position = 0
    /// False: VX1's fixed gains, not levelled (only to measure the change; an export always levels).
    public let levelled: Bool

    // scene i owns [starts[i], starts[i+1]); it sounds over [starts[i] - half[i], starts[i+1] + half[i+1])
    let starts: [Int], half: [Int], reelSamples: Int
    private var voices: [Int: Voice] = [:]
    private var stats: [Int: (sumSq: Double, n: Int, peak: Float, steadySq: Double, steadyN: Int)] = [:]
    private var gainsUsed: [Int: [Float]] = [:]

    /// The sound of `seconds` of the reel from `from` (seconds), in samples at `rate`.
    public init(title: String, scenes: [Scene], from: Double = 0, seconds: Double, levelled: Bool = true) {
        self.title = title
        self.levelled = levelled
        self.scenes = scenes
        let r = Self.rate
        var s: [Int] = [], acc = 0.0
        for sc in scenes { s.append(Int((acc * r).rounded())); acc += max(0, sc.duration) }
        reelSamples = Int((acc * r).rounded())
        s.append(reelSamples)
        starts = s
        // the crossfade's half at cut i (between scene i-1 and i): 0.75 s, or half the shorter scene
        var h = [Int](repeating: 0, count: scenes.count + 1)
        for i in 1..<max(1, scenes.count) {
            let a = s[i] - s[i - 1], b = s[i + 1] - s[i]
            h[i] = min(Int(Self.crossfade / 2 * r), a / 2, b / 2)
        }
        half = h
        firstSample = max(0, Int((from * r).rounded()))
        sampleCount = scenes.isEmpty ? 0 : max(0, Int((seconds * r).rounded()))   // no scene, no sound
    }

    /// Makes (and levels) the voices of the scenes sounding at the clip's first sample, so the first buffer comes at
    /// once. The export calls it before the sound's pull starts, so levelling the first scene isn't counted as the
    /// writer standing still.
    public func prepare() {
        guard sampleCount > 0 else { return }
        let g = firstSample + position
        for i in scenes.indices where span(i).contains(g) { _ = voice(i, at: g) }
    }

    /// How many scenes' voices are held now (at most the scenes sounding at once: two at a crossfade).
    var heldVoices: Int { voices.count }

    /// The sound of a house reel's scenes (each at least 1 s long, as the video's timeline has them).
    public convenience init(reel: HouseReel, from: Double = 0, seconds: Double, levelled: Bool = true) {
        let scenes = (0..<reel.sceneCount).map { i in
            Scene(id: reel.sceneIDs[i], place: reel.soundPlace(scene: i) ?? Place(frame: "open", time: "day", rain: false, snow: false),
                  duration: max(1, reel.duration(scene: i)))
        }
        self.init(title: reel.title, scenes: scenes, from: from, seconds: seconds, levelled: levelled)
    }

    /// Where scene i sounds on the reel, in samples: from the start of its crossfade in to the end of its crossfade out.
    func span(_ i: Int) -> Range<Int> {
        let a = i == 0 ? 0 : starts[i] - half[i]
        let b = i == scenes.count - 1 ? reelSamples : starts[i + 1] + half[i + 1]
        return a..<max(a, b)
    }

    /// Scene i's gain at reel sample g: 1 inside it, and equal power across each crossfade (the scene going out takes
    /// the cosine of the same angle as the scene coming in takes the sine, so their squares sum to 1).
    func sceneGain(_ i: Int, at g: Int) -> Float {
        let sp = span(i)
        guard sp.contains(g) else { return 0 }
        if i > 0, half[i] > 0, g < starts[i] + half[i] {
            return Float(sin(Double.pi / 2 * Self.fadeAngle(g, cut: starts[i], half: half[i])))
        }
        if i < scenes.count - 1, half[i + 1] > 0, g >= starts[i + 1] - half[i + 1] {
            return Float(cos(Double.pi / 2 * Self.fadeAngle(g, cut: starts[i + 1], half: half[i + 1])))
        }
        return 1
    }

    /// How far sample g is through the crossfade around `cut`: 0 to 1, at the sample's middle.
    static func fadeAngle(_ g: Int, cut: Int, half: Int) -> Double {
        (Double(g - (cut - half)) + 0.5) / Double(2 * half)
    }

    /// The fade at the clip's start and end: 2 s each, shorter when the clip is short.
    func endFade(_ k: Int) -> Float {
        let f = min(Self.endFade * Self.rate, Double(sampleCount) / 2)
        guard f >= 1 else { return 1 }
        return Float(min(1, (Double(k) + 0.5) / f, (Double(sampleCount - k) - 0.5) / f))
    }

    /// The soft limit: tanh, scaled so its ceiling is −6 dBFS.
    @inline(__always) static func limit(_ x: Float) -> Float { ceiling * tanhf(x / ceiling) }

    /// The next `count` samples of the clip (fewer at its end), stereo interleaved, left first.
    public func next(_ count: Int) -> [Float] {
        let n = max(0, min(count, sampleCount - position))
        var L = [Float](repeating: 0, count: n), R = [Float](repeating: 0, count: n)
        guard n > 0 else { return [] }
        let g0 = firstSample + position
        mix(from: g0, count: n, &L, &R)
        var out = [Float](repeating: 0, count: 2 * n)
        for k in 0..<n {
            let fade = endFade(position + k)
            let l = Self.limit(L[k] * fade), r = Self.limit(R[k] * fade)
            out[2 * k] = l; out[2 * k + 1] = r
            let g = g0 + k, i = scene(owning: g)
            var st = stats[i] ?? (0, 0, 0, 0, 0)
            let p = Double(l * l + r * r) / 2
            st.sumSq += p; st.n += 1; st.peak = max(st.peak, abs(l), abs(r))
            if fade >= 1, isSteady(i, g) { st.steadySq += p; st.steadyN += 1 }
            stats[i] = st
        }
        position += n
        // let go of the scenes that have finished sounding
        for i in Array(voices.keys) where span(i).upperBound <= g0 + n { voices[i] = nil }
        return out
    }

    /// The raw mix (before the end fades and the limit) of reel samples g0 ..< g0 + n, added into L and R.
    func mix(from g0: Int, count n: Int, _ L: inout [Float], _ R: inout [Float]) {
        var env = [Float](repeating: 0, count: n)
        for i in scenes.indices {
            let sp = span(i)
            guard sp.lowerBound < g0 + n, sp.upperBound > g0 else { continue }
            for k in 0..<n { env[k] = sceneGain(i, at: g0 + k) }
            let v = voice(i, at: max(g0, sp.lowerBound))
            // the voice is at sample `max(g0, start)`: render only the part of the chunk where it sounds
            let a = max(0, sp.lowerBound - g0), b = min(n, sp.upperBound - g0)
            L.withUnsafeMutableBufferPointer { lp in R.withUnsafeMutableBufferPointer { rp in env.withUnsafeBufferPointer { ep in
                v.render(lp.baseAddress! + a, rp.baseAddress! + a, count: b - a, env: ep.baseAddress! + a)
            } } }
        }
    }

    /// The scene that owns reel sample g (from its cut to the next).
    func scene(owning g: Int) -> Int {
        var lo = 0, hi = scenes.count - 1
        while lo < hi { let m = (lo + hi + 1) / 2; if starts[m] <= g { lo = m } else { hi = m - 1 } }
        return lo
    }

    /// True when sample g is in scene i's steady middle: no crossfade on either side.
    func isSteady(_ i: Int, _ g: Int) -> Bool {
        g >= starts[i] + half[i] && g < starts[i + 1] - half[i + 1]
    }

    /// Scene i's voice, made (levelled, and moved on to reel sample `at`) the first time it is needed.
    func voice(_ i: Int, at g: Int) -> Voice {
        if let v = voices[i] { return v }
        let sc = scenes[i], sp = span(i)
        let v = Voice(place: sc.place, seed: Self.seed(title: title, scene: sc.id), playSamples: sp.count, levelled: levelled)
        gainsUsed[i] = v.gains
        v.skip(g - sp.lowerBound)
        voices[i] = v
        return v
    }

    /// What was made so far, scene by scene.
    public func report() -> [SceneReport] {
        scenes.indices.compactMap { i in
            guard let st = stats[i], st.n > 0 else { return nil }
            let sc = scenes[i]
            func db(_ x: Double) -> Float { Float(10 * log10(max(1e-12, x))) }
            return SceneReport(id: sc.id, place: sc.place, families: Self.levels(for: sc.place).map(\.family),
                               seed: Self.seed(title: title, scene: sc.id), target: Self.target(for: sc.place),
                               gains: gainsUsed[i] ?? [], rms: db(st.sumSq / Double(st.n)),
                               peak: Float(20 * log10(max(1e-9, Double(st.peak)))),
                               steadyRMS: st.steadyN > 0 ? db(st.steadySq / Double(st.steadyN)) : nil,
                               seconds: Double(st.n) / Self.rate, steadySeconds: Double(st.steadyN) / Self.rate)
        }
    }

    /// A family's level (dBFS RMS) in a place with VX1's fixed gain, over `seconds` from a seed: what `VX1` holds.
    public static func vx1Level(_ f: Family, place: Place, seed: UInt64, seconds: Double = 60) -> Float? {
        guard let lv = levels(for: place).first(where: { $0.family == f }) else { return nil }
        var s = Source(f, place: place, seed: familySeed(seed, f))
        let rms = s.measure(Int(seconds * rate))
        return 20 * log10f(max(1e-9, lv.vx1Gain * rms))
    }
}

// MARK: - A scene's voice

extension Soundscape {
    /// One scene's sound: each family its place calls for, from its own generator, at its levelled gain.
    final class Voice {
        var sources: [Source]
        let gains: [Float]

        /// `playSamples`: how long the scene sounds, which its families are measured over.
        init(place: Place, seed: UInt64, playSamples: Int, levelled: Bool = true) {
            let lv = Soundscape.levels(for: place)
            sources = lv.map { Source($0.family, place: place, seed: Soundscape.familySeed(seed, $0.family)) }
            var g: [Float] = []
            for (k, l) in lv.enumerated() {
                guard levelled else { g.append(l.vx1Gain); continue }
                // measure a copy of the family from its first sample, over what the scene plays (an event family over
                // at least `eventWindow`), and set its gain so it sits at its target
                var probe = sources[k]
                let n = l.family.isEvents ? max(playSamples, Int(Soundscape.eventWindow * Soundscape.rate)) : max(playSamples, 1)
                let rms = probe.measure(n)
                let vx1 = 20 * log10f(max(1e-9, l.vx1Gain * rms))
                let correction = min(Soundscape.maxCorrection, max(-Soundscape.maxCorrection, l.vx1Level - vx1))
                g.append(l.vx1Gain * powf(10, (l.change + correction) / 20))
            }
            gains = g
        }

        /// Moves every family on by n samples without sounding them (a clip that starts inside the scene).
        func skip(_ n: Int) {
            guard n > 0 else { return }
            var scratchL = [Float](repeating: 0, count: 4800), scratchR = scratchL
            let ones = [Float](repeating: 1, count: 4800)
            var left = n
            while left > 0 {
                let c = min(left, 4800)
                scratchL.withUnsafeMutableBufferPointer { lp in scratchR.withUnsafeMutableBufferPointer { rp in ones.withUnsafeBufferPointer { ep in
                    for k in sources.indices { sources[k].render(lp.baseAddress!, rp.baseAddress!, count: c, gain: 0, env: ep.baseAddress!) }
                } } }
                left -= c
            }
        }

        /// Adds `count` samples of the scene, times `env` (its crossfade gain), into L and R.
        func render(_ L: UnsafeMutablePointer<Float>, _ R: UnsafeMutablePointer<Float>, count: Int, env: UnsafePointer<Float>) {
            for k in sources.indices { sources[k].render(L, R, count: count, gain: gains[k], env: env) }
        }
    }
}

// MARK: - The families (VX1's trial, each now on its own generator)

/// xorshift64*: the only randomness.
struct SoundRng {
    var s: UInt64
    init(_ seed: UInt64) { s = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    @inline(__always) mutating func next() -> UInt64 { s ^= s >> 12; s ^= s << 25; s ^= s >> 27; return s &* 2685821657736338717 }
    @inline(__always) mutating func unit() -> Float { Float(next() >> 40) / Float(1 << 24) }   // 0 ..< 1
    @inline(__always) mutating func white() -> Float { unit() * 2 - 1 }
}

/// A one-pole low-pass; a high-pass is x − lp(x).
struct OnePole {
    var a: Float, z: Float = 0
    init(_ hz: Float, _ rate: Float) { a = 1 - expf(-2 * .pi * hz / rate) }
    @inline(__always) mutating func lp(_ x: Float) -> Float { z += a * (x - z); return z }
}

/// RBJ band-pass (a constant 0 dB peak).
struct BandPass {
    var b0: Float = 0, b2: Float = 0, a1: Float = 0, a2: Float = 0, x1: Float = 0, x2: Float = 0, y1: Float = 0, y2: Float = 0
    init(_ hz: Float, q: Float, _ rate: Float) { set(hz, q: q, rate) }
    mutating func set(_ hz: Float, q: Float, _ rate: Float) {
        let w = 2 * .pi * hz / rate, al = sinf(w) / (2 * q), a0 = 1 + al
        b0 = al / a0; b2 = -al / a0; a1 = -2 * cosf(w) / a0; a2 = (1 - al) / a0
    }
    @inline(__always) mutating func run(_ x: Float) -> Float {
        let y = b0 * x + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = x; y2 = y1; y1 = y; return y
    }
}

/// Paul Kellet's economy pink filter.
struct Pink {
    var b0: Float = 0, b1: Float = 0, b2: Float = 0
    @inline(__always) mutating func run(_ w: Float) -> Float {
        b0 = 0.99765 * b0 + w * 0.0990460; b1 = 0.96300 * b1 + w * 0.2965164; b2 = 0.57000 * b2 + w * 1.0526913
        return (b0 + b1 + b2 + w * 0.1848) * 0.2
    }
}

/// Leaky integrated white noise.
struct Brown {
    var z: Float = 0
    @inline(__always) mutating func run(_ w: Float) -> Float { z = (z + 0.02 * w) * 0.998; return z * 3.5 }
}

/// A slow random level from 0 to 1: a new target every `every` seconds, glided to.
struct Gust {
    var rng: SoundRng, value: Float = 0.5, target: Float = 0.5, left = 0, every: Int, glide: Float
    init(_ seed: UInt64, every seconds: Float, _ rate: Float) { rng = SoundRng(seed); every = Int(seconds * rate); glide = 1 / (seconds * rate) }
    @inline(__always) mutating func run() -> Float {
        if left <= 0 { target = rng.unit(); left = every }
        left -= 1; value += (target - value) * glide * 3; return value
    }
}

extension Soundscape {
    /// One family's sound in one scene, at unit gain (VX1's family gain left out): what VX1's trial made, unchanged,
    /// except that each family draws from its own generator. A value type, so a copy can be run to measure it.
    struct Source {
        let family: Family, place: Place, rate: Float
        var r: SoundRng
        var n = 0
        // air bed
        var bedL = Brown(), bedR = Brown(), bedLP_L: OnePole, bedLP_R: OnePole
        // wind and snow hush
        var windPink = Pink(), windBP: BandPass, gust: Gust
        // rain
        var rainHP1: OnePole, rainHP2: OnePole, dropBP: BandPass, rainLP: OnePole
        // thunder
        var thunderBrown = Brown(), thunderLP: OnePole, thunderEnv: Float = 0, thunderPeak: Float = 0, thunderWait = 0
        // traffic: up to three passing cars
        var cars: [(t: Int, len: Int, dir: Float, f: Float)] = [], carWait = 0, carBrown = Brown(), carLP: OnePole, carPhase: Float = 0
        // birds
        var chirps: [(t: Int, len: Int, f0: Float, f1: Float, pan: Float, phase: Float)] = [], birdWait = 0
        // crickets
        var cricketPhase: [Float] = [0, 0], cricketT: [Int] = [0, 0]
        // lamp hum
        var humPhase: Float = 0

        init(_ f: Family, place: Place, seed: UInt64) {
            family = f; self.place = place
            let rate = Float(Soundscape.rate)
            self.rate = rate
            r = SoundRng(seed)
            let outdoor = place.outdoor
            bedLP_L = OnePole(outdoor ? 420 : 180, rate); bedLP_R = OnePole(outdoor ? 420 : 180, rate)
            windBP = BandPass(place.snow ? 240 : 420, q: 0.8, rate)
            gust = Gust(seed ^ 0x57494E44, every: 1.6, rate)
            rainHP1 = OnePole(1500, rate); rainHP2 = OnePole(1500, rate); dropBP = BandPass(3200, q: 4, rate); rainLP = OnePole(700, rate)
            thunderLP = OnePole(140, rate); carLP = OnePole(480, rate)
            // the first event's wait, from the family's own generator
            switch f {
            case .thunder: thunderWait = Int((8 + r.unit() * 20) * rate)
            case .traffic: carWait = Int((1 + r.unit() * 4) * rate)
            case .birds: birdWait = Int((0.3 + r.unit() * 1.5) * rate)
            case .crickets: cricketT = [Int(r.unit() * 0.6 * rate), Int(r.unit() * 0.6 * rate)]
            default: break
            }
        }

        /// RMS of the next n samples at unit gain (both channels), moving the source on.
        mutating func measure(_ n: Int) -> Float {
            var sum = 0.0, left = n
            var L = [Float](repeating: 0, count: 4800), R = L
            let ones = [Float](repeating: 1, count: 4800)
            while left > 0 {
                let c = min(left, 4800)
                for k in 0..<c { L[k] = 0; R[k] = 0 }
                L.withUnsafeMutableBufferPointer { lp in R.withUnsafeMutableBufferPointer { rp in ones.withUnsafeBufferPointer { ep in
                    render(lp.baseAddress!, rp.baseAddress!, count: c, gain: 1, env: ep.baseAddress!)
                } } }
                for k in 0..<c { sum += Double(L[k] * L[k] + R[k] * R[k]) / 2 }
                left -= c
            }
            return n > 0 ? Float((sum / Double(n)).squareRoot()) : 0
        }

        /// Adds `count` samples, times `gain` and `env`, into L and R.
        mutating func render(_ L: UnsafeMutablePointer<Float>, _ R: UnsafeMutablePointer<Float>, count: Int, gain: Float,
                             env: UnsafePointer<Float>) {
            let indoor = place.frame == "room"
            for i in 0..<count {
                var l: Float = 0, rr: Float = 0
                switch family {
                case .bed:
                    // brown noise, low-passed, left and right apart (narrower indoors)
                    let bl = bedLP_L.lp(bedL.run(r.white())), br = bedLP_R.lp(bedR.run(r.white()))
                    if indoor { l = 0.7 * bl + 0.3 * br; rr = 0.3 * bl + 0.7 * br } else { l = bl; rr = br }
                case .wind, .snowHush:
                    // pink noise through a band-pass that follows the gust (darker in snow)
                    let gv = gust.run()
                    if n % 64 == 0 { windBP.set((place.snow ? 180 : 300) + gv * (place.snow ? 160 : 500), q: 0.9, rate) }
                    let w = windBP.run(windPink.run(r.white())) * (0.25 + 1.2 * gv * gv) * 3
                    l = w * (0.6 + 0.4 * gv); rr = w * (1.0 - 0.4 * gv)
                case .rain:
                    // high-passed white noise, plus drop ticks rung through a band-pass; muffled indoors
                    let w = r.white()
                    var hiss = w - rainHP1.lp(w); hiss = hiss - rainHP2.lp(hiss)
                    let drop: Float = r.unit() < 40 / rate ? r.white() * 6 : 0
                    var x = hiss + dropBP.run(drop)
                    if indoor { x = rainLP.lp(x) * 2 }
                    let pan = r.unit()
                    l = x * (0.5 + 0.5 * pan); rr = x * (1 - 0.5 * pan)
                case .thunder:
                    // a rare burst of low-passed brown noise with a slow decay
                    thunderWait -= 1
                    if thunderWait <= 0 { thunderPeak = 0.5 + r.unit() * 0.5; thunderWait = Int((14 + r.unit() * 30) * rate) }
                    thunderEnv += (thunderPeak - thunderEnv) * (thunderPeak > thunderEnv ? 8 / rate : 0)
                    thunderPeak *= 1 - 0.7 / rate; if thunderPeak < thunderEnv { thunderEnv = thunderPeak }
                    let x = thunderLP.lp(thunderBrown.run(r.white())) * thunderEnv * 4
                    l = x; rr = x
                case .traffic:
                    // cars pass as swells of low-passed noise with a low engine tone, panned across; fewer at night
                    carWait -= 1
                    if carWait <= 0 && cars.count < 3 {
                        cars.append((0, Int((3 + r.unit() * 3) * rate), r.unit() < 0.5 ? -1 : 1, 45 + r.unit() * 30))
                        carWait = Int(((place.time == "night" ? 9 : 4) + r.unit() * 6) * rate)
                    }
                    let base = carLP.lp(carBrown.run(r.white()))
                    for c in cars.indices {
                        let p = Float(cars[c].t) / Float(cars[c].len)        // 0 to 1 along the pass
                        let e = expf(-powf((p - 0.5) * 4.5, 2))
                        carPhase += cars[c].f / rate; if carPhase > 1 { carPhase -= 1 }
                        let x = e * (base * 2.5 + 0.15 * sinf(2 * .pi * carPhase))
                        let pan = 0.5 + 0.5 * cars[c].dir * (p * 2 - 1)
                        l += x * (1 - pan); rr += x * pan
                        cars[c].t += 1
                    }
                    if cars.contains(where: { $0.t >= $0.len }) { cars.removeAll { $0.t >= $0.len } }
                case .birds:
                    // short sine sweeps, sometimes repeated
                    birdWait -= 1
                    if birdWait <= 0 && chirps.count < 4 {
                        let f0 = 2200 + r.unit() * 1800, reps = 1 + Int(r.unit() * 3), len = Int((0.06 + r.unit() * 0.08) * rate), pan = r.unit()
                        for k in 0..<reps { chirps.append((-k * Int(Float(len) * 1.6), len, f0, f0 * (1.2 + r.unit() * 0.5), pan, 0)) }
                        birdWait = Int(((place.time == "dawn" ? 0.5 : 1.0) + r.unit() * 2.0) * rate)
                    }
                    for c in chirps.indices {
                        chirps[c].t += 1
                        guard chirps[c].t > 0 else { continue }
                        let p = Float(chirps[c].t) / Float(chirps[c].len)
                        let f = chirps[c].f0 + (chirps[c].f1 - chirps[c].f0) * p
                        chirps[c].phase += f / rate; if chirps[c].phase > 1 { chirps[c].phase -= 1 }
                        let x = sinf(.pi * p) * sinf(2 * .pi * chirps[c].phase)
                        l += x * (1 - chirps[c].pan); rr += x * chirps[c].pan
                    }
                    if chirps.contains(where: { $0.t >= $0.len }) { chirps.removeAll { $0.t >= $0.len } }
                case .crickets:
                    // two tones near 4.5 kHz, gated in trains of three pulses
                    for c in 0..<2 {
                        let f: Float = c == 0 ? 4400 : 4750
                        cricketPhase[c] += f / rate; if cricketPhase[c] > 1 { cricketPhase[c] -= 1 }
                        let period = Int((c == 0 ? 0.62 : 0.71) * rate), pulse = Int(0.03 * rate), on = Int(0.016 * rate)
                        let t = cricketT[c] % period
                        let gate: Float = (t < pulse * 3 && t % pulse < on) ? sinf(.pi * Float(t % pulse) / Float(on)) : 0
                        let x = gate * sinf(2 * .pi * cricketPhase[c])
                        if c == 0 { l += x * 0.9; rr += x * 0.3 } else { l += x * 0.3; rr += x * 0.8 }
                        cricketT[c] += 1
                    }
                case .hum:
                    // 60 Hz with two harmonics
                    humPhase += 60 / rate; if humPhase > 1 { humPhase -= 1 }
                    let p = 2 * .pi * humPhase
                    l = sinf(p) + 0.6 * sinf(2 * p) + 0.3 * sinf(3 * p); rr = l
                }
                let g = gain * env[i]
                L[i] += l * g; R[i] += rr * g
                n += 1
            }
        }
    }
}
