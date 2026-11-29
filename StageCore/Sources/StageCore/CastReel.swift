import CoreGraphics
import Foundation

/// The `cast` block of a reel (cast plan, Phase 3). An actor's value is either a preset name (`"dolly"`) or an object
/// with a `cast` block of traits. Every trait is a closed list. An unknown value is a problem: `StageRender --check`
/// reports it and the reel still plays, with that trait's default. A scale outside 0.8 to 1.6 is clamped and noted.
///
/// A cast is stored in the scene under a key (`cast:build=woman;...`), so the scene keeps one look name per actor and
/// the drawing decodes the key back into a cast.
public enum CastReel {
    /// The reel format a reel names when it uses cast blocks. Reels without a cast block need no change.
    public static let format = "staging/1"

    /// The traits in the order the reference lists them, with their allowed values and defaults.
    public static let traitList: [(name: String, values: String, fallback: String)] = [
        ("build", "man, woman, child, neutral", "man"),
        ("skin", "tone1, tone2, tone3, tone4, tone5", "tone2"),
        ("hair", "bald, short, long, bob, bun", "short"),
        ("hairInk", inkList, "plum"),
        ("facial", "none, moustache (man and neutral only)", "none"),
        ("top", inkList, "ochre"),
        ("bottom", "trousers, skirt, dress", "trousers"),
        ("bottomInk", inkList, "plum"),
        ("hat", "none, brim, cap", "none"),
        ("hatInk", inkList, "red"),
        ("scale", "a number from 0.8 to 1.6", "1"),
    ]
    static let inkList = "plum, ochre, grey, red, blue, green, purple"
    static let inks: [(name: String, ink: Ink)] = [
        ("plum", .plum), ("ochre", .ochre), ("grey", .grey), ("red", .red),
        ("blue", .blue), ("green", .green), ("purple", .purple),
    ]
    static let keyPrefix = "cast:"

    /// The scene's look name for each actor: the preset name, or the key of a cast block. Anything else is left out
    /// and reported by `castProblems`, for the scene named `label`.
    /// `quiet` gives the same looks without recording anything: the check reads the actors before it opens the file.
    public static func actorLooks(_ raw: [String: Any], label: String, quiet: Bool = false) -> [String: String] {
        var out: [String: String] = [:]
        for actor in raw.keys.sorted() {
            let value = raw[actor]
            if let look = value as? String {
                out[actor] = look
            } else if let d = value as? [String: Any], let block = d["cast"] as? [String: Any] {
                let r = read(block, actor: actor)
                out[actor] = key(r.cast)
                if !quiet {
                    stageCastProblems += r.problems.map { "\(label): \($0)" }
                    stageFallbackLog += r.notes.map { "fallback: \(label): \($0)" }
                }
            } else if let d = value as? [String: Any], d["kind"] as? String == "dog" {
                out[actor] = "dog"   // an animal: one dog look (Phase 4)
            } else {
                // kept as an actor with the default cast, so its start and actions still resolve
                out[actor] = key(Cast())
                if !quiet { stageCastProblems.append("\(label): actor \(actor) needs a preset name or a cast block; the default cast is used") }
            }
        }
        return out
    }

    /// Reads one cast block. Returns the cast (defaults where a value is unknown), the problems, and the notes.
    public static func read(_ block: [String: Any], actor: String) -> (cast: Cast, problems: [String], notes: [String]) {
        var c = Cast()
        var problems: [String] = []
        var notes: [String] = []
        let names = traitList.map { $0.name }
        for k in block.keys.sorted() where !names.contains(k) {
            problems.append("actor \(actor): the cast has the trait \(k), which is not one of \(names.joined(separator: ", "))")
        }
        func text(_ name: String) -> String? {
            guard let v = block[name] else { return nil }
            guard let s = v as? String else {
                problems.append("actor \(actor): \(name) must be one of \(traitList.first { $0.name == name }?.values ?? "")")
                return nil
            }
            return s
        }
        func bad(_ name: String, _ value: String) {
            let t = traitList.first { $0.name == name }
            problems.append("actor \(actor): \(name) \"\(value)\" is not one of \(t?.values ?? ""); \(t?.fallback ?? "the default") is used")
        }
        if let s = text("build") { if let v = Cast.Build(rawValue: s) { c.build = v } else { bad("build", s) } }
        if let s = text("skin") { if let v = Cast.Skin(rawValue: s) { c.skin = v } else { bad("skin", s) } }
        if let s = text("hair") { if let v = Cast.Hair(rawValue: s) { c.hair = v } else { bad("hair", s) } }
        if let s = text("hairInk") { if let v = ink(s) { c.hairInk = v } else { bad("hairInk", s) } }
        if let s = text("facial") { if let v = Cast.Facial(rawValue: s) { c.facial = v } else { bad("facial", s) } }
        if let s = text("top") { if let v = ink(s) { c.top = v } else { bad("top", s) } }
        if let s = text("bottom") { if let v = Cast.Bottom(rawValue: s) { c.bottom = v } else { bad("bottom", s) } }
        if let s = text("bottomInk") { if let v = ink(s) { c.bottomInk = v } else { bad("bottomInk", s) } }
        if let s = text("hat") { if let v = Cast.Hat(rawValue: s) { c.hat = v } else { bad("hat", s) } }
        if let s = text("hatInk") { if let v = ink(s) { c.hatInk = v } else { bad("hatInk", s) } }
        // facial hair is for men and neutral only: anything else is a problem, and the beard is left off
        if c.facial != .none, c.build != .man, c.build != .neutral {
            problems.append("actor \(actor): facial hair is for man and neutral only, and the \(c.build.rawValue) has none")
            c.facial = .none
        }
        if let v = block["scale"] {
            if let n = v as? NSNumber {
                let d = CGFloat(n.doubleValue)
                if d < 0.8 || d > 1.6 {
                    let clamped = Swift.min(Swift.max(d, 0.8), 1.6)
                    notes.append("actor \(actor): scale \(n.doubleValue) is clamped to \(clamped)")
                    c.scale = clamped
                } else {
                    c.scale = d
                }
            } else {
                problems.append("actor \(actor): scale must be a number from 0.8 to 1.6")
            }
        }
        return (c, problems, notes)
    }

    /// The key a scene stores for a cast: every trait, in the reference's order.
    public static func key(_ c: Cast) -> String {
        let scale = String(format: "%.2f", Double(c.scale))
        return keyPrefix + "build=\(c.build.rawValue);skin=\(c.skin.rawValue);hair=\(c.hair.rawValue);hairInk=\(inkName(c.hairInk));"
            + "facial=\(c.facial.rawValue);top=\(inkName(c.top));bottom=\(c.bottom.rawValue);bottomInk=\(inkName(c.bottomInk));"
            + "hat=\(c.hat.rawValue);hatInk=\(inkName(c.hatInk));scale=\(scale)"
    }

    /// The cast a key stands for, or nil when the look is not a cast key.
    public static func cast(fromKey look: String) -> Cast? {
        guard look.hasPrefix(keyPrefix) else { return nil }
        var block: [String: Any] = [:]
        for pair in look.dropFirst(keyPrefix.count).split(separator: ";") {
            let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { return nil }
            if parts[0] == "scale" { block[parts[0]] = Double(parts[1]) ?? 1 } else { block[parts[0]] = parts[1] }
        }
        return read(block, actor: "key").cast
    }

    static func ink(_ name: String) -> Ink? { inks.first { $0.name == name }?.ink }
    static func inkName(_ ink: Ink) -> String { inks.first { $0.ink == ink }?.name ?? "plum" }
}

/// Problems found while loading a reel's cast blocks: read by `StageReference.check`, cleared by `StageRunner.open`.
public var stageCastProblems: [String] = []
