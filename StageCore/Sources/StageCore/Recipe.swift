import CoreGraphics
import Foundation

// Recipes (format recipe/1, D-0024): a drawn thing written as data. A recipe is a list of named parts, each a list of
// shapes from a small alphabet (the engine's own path helpers), with traits, reuse and the spots a scene can use.
// This file reads recipes; RecipeDraw.swift draws them. No story content.

/// A number in a recipe: a plain number, or a length in standing heights, written `"0.45h"`, `"0.45h-14"` or `"h+2"`.
/// `h` is the standing height of the reference figure (StageHooks.standingHeight), so furniture keeps its size for every host.
public enum RecipeNumber: Equatable {
    case plain(CGFloat)
    case heights(CGFloat, CGFloat)       // k × h + c

    public func value(h: CGFloat) -> CGFloat {
        switch self {
        case .plain(let v): return v
        case .heights(let k, let c): return k * h + c
        }
    }

    /// Reads a number or a heights expression; nil when it is neither.
    public static func read(_ any: Any?) -> RecipeNumber? {
        if let n = any as? NSNumber {
            // true and false are numbers to JSONSerialization; they are not lengths
            guard CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite else { return nil }
            return .plain(CGFloat(n.doubleValue))
        }
        guard let raw = any as? String else { return nil }
        let s = raw.replacingOccurrences(of: " ", with: "")
        // only finite numbers: "nan" and "inf" parse as Doubles, and are not lengths
        func finite(_ t: String) -> Double? { Double(t).flatMap { $0.isFinite ? $0 : nil } }
        guard let hi = s.firstIndex(of: "h") else { return finite(s).map { .plain(CGFloat($0)) } }
        let head = String(s[s.startIndex..<hi]), tail = String(s[s.index(after: hi)...])
        let k: Double
        switch head {
        case "", "+": k = 1
        case "-": k = -1
        default: guard let v = finite(head) else { return nil }; k = v
        }
        if tail.isEmpty { return .heights(CGFloat(k), 0) }
        guard tail.first == "+" || tail.first == "-", let c = finite(tail) else { return nil }
        return .heights(CGFloat(k), CGFloat(c))
    }
}

/// One trait a recipe declares: a choice of words, any ink, a whole-number range or a number range, with a default.
public struct RecipeTrait {
    public enum Kind: Equatable { case choice([String]), ink, range(Int, Int), number(Double, Double) }
    public let kind: Kind
    public let fallback: String          // the default, or "vary" (the piece's seed picks)
}

/// One shape, as read: its alphabet key and numbers, and the fields that say how it is drawn.
public struct RecipeShape {
    public let key: String               // rect, oval, dome, poly, line, lines, smooth, arc, wave, ring, mound, asterisk, use, repeat, builtin
    public let raw: [String: Any]        // the whole shape object, for the alphabet's own numbers
}

/// A named group of shapes: the steps a build draws, in order.
public struct RecipePart {
    public let name: String
    public let shapes: [RecipeShape]
}

public struct Recipe {
    public let name: String
    public let about: String
    public let group: String
    public let size: CGSize
    public let traits: [String: RecipeTrait]
    public let parts: [RecipePart]
    public let spots: [String: [RecipeNumber]]
    public let seats: [String: (at: [RecipeNumber], face: String)]
    public let windows: [String: [RecipeNumber]]
    public let doors: [String: [RecipeNumber]]
}

/// Problems found while reading and drawing recipes, each recorded once, at most 200: read by the tests. (`--check`
/// reports them when reels can carry their own recipes.)
public var recipeProblems: [String] = []

/// Records a recipe problem once; a bad recipe drawn every frame does not grow the list.
func noteRecipeProblem(_ text: String) {
    RecipeBook.lock.lock(); defer { RecipeBook.lock.unlock() }
    guard recipeProblems.count < 200, !recipeProblems.contains(text) else { return }
    recipeProblems.append(text)
}

public enum RecipeBook {
    public static let format = "recipe/1"
    static var cache: [String: Recipe] = [:]
    static var loadedBundled = false
    /// Guards the cache and the problem list: pieces may be drawn off the main thread.
    static let lock = NSRecursiveLock()

    /// The recipe with this name: bundled, or added with `add`. nil when there is none (and the miss is recorded).
    public static func recipe(_ name: String) -> Recipe? {
        loadBundled()
        lock.lock(); let found = cache[name]; lock.unlock()
        if let r = found { return r }
        noteRecipeProblem("recipe \(name) is not known")
        return nil
    }

    /// Whether a recipe has this name, without recording a miss.
    public static func has(_ name: String) -> Bool { loadBundled(); lock.lock(); defer { lock.unlock() }; return cache[name] != nil }

    /// Every recipe name known, sorted.
    public static var names: [String] { loadBundled(); lock.lock(); defer { lock.unlock() }; return cache.keys.sorted() }

    /// Adds a recipe read from JSON. A name already bundled is refused, and the bundled one stays.
    @discardableResult
    public static func add(json: [String: Any]) -> Recipe? {
        loadBundled()
        guard let r = parse(json) else { return nil }
        lock.lock(); defer { lock.unlock() }
        if cache[r.name] != nil {
            noteRecipeProblem("recipe \(r.name) has the name of a recipe the app already has; the app's own is used")
            return nil
        }
        cache[r.name] = r
        return r
    }

    static func loadBundled() {
        lock.lock(); defer { lock.unlock() }    // a second caller waits for the load to finish
        guard !loadedBundled else { return }
        loadedBundled = true
        guard let root = Bundle.module.url(forResource: "Recipes", withExtension: nil),
              let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { return }
        var urls: [URL] = []
        for case let u as URL in files where u.pathExtension == "recipe" { urls.append(u) }
        for u in urls.sorted(by: { $0.path < $1.path }) {
            guard let data = try? Data(contentsOf: u),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                noteRecipeProblem("recipe file \(u.lastPathComponent) is not a JSON object")
                continue
            }
            if let r = parse(obj) {
                if cache[r.name] != nil { noteRecipeProblem("recipe \(r.name) is bundled twice; the first is used"); continue }
                cache[r.name] = r
            }
        }
    }

    /// Reads one recipe object. Returns nil, with the problem recorded, when it has no name or no parts.
    public static func parse(_ o: [String: Any]) -> Recipe? {
        guard let name = o["name"] as? String, !name.isEmpty else { noteRecipeProblem("a recipe has no name"); return nil }
        if let f = o["format"] as? String, f != format { noteRecipeProblem("recipe \(name): format \(f) is not \(format)") }
        var traits: [String: RecipeTrait] = [:]
        for (k, v) in o["traits"] as? [String: Any] ?? [:] {
            guard let d = v as? [String: Any] else { noteRecipeProblem("recipe \(name): trait \(k) is not a block"); continue }
            let fallback = (d["default"] as? String) ?? (d["default"] as? NSNumber)?.stringValue ?? ""
            if let words = d["one of"] as? [String], words.isEmpty { noteRecipeProblem("recipe \(name): trait \(k) has an empty one of"); continue }
            if let words = d["one of"] as? [String] { traits[k] = RecipeTrait(kind: .choice(words), fallback: fallback.isEmpty ? (words.first ?? "") : fallback) }
            else if d["ink"] as? Bool == true { traits[k] = RecipeTrait(kind: .ink, fallback: fallback.isEmpty ? "plum" : fallback) }
            else if let r = d["range"] as? [Int], r.count == 2, r[0] <= r[1], r[0] >= -1_000_000, r[1] <= 1_000_000 { traits[k] = RecipeTrait(kind: .range(r[0], r[1]), fallback: fallback.isEmpty ? String(r[0]) : fallback) }
            else if let r = d["number"] as? [Double], r.count == 2, r[0] <= r[1], r[0].isFinite, r[1].isFinite { traits[k] = RecipeTrait(kind: .number(r[0], r[1]), fallback: fallback.isEmpty ? String(r[0]) : fallback) }
            else { noteRecipeProblem("recipe \(name): trait \(k) needs one of, ink, range [low, high] or number [low, high]") }
        }
        var parts: [RecipePart] = []
        for p in o["parts"] as? [[String: Any]] ?? [] {
            guard let pn = p["part"] as? String else { noteRecipeProblem("recipe \(name): a part has no name"); continue }
            parts.append(RecipePart(name: pn, shapes: shapes(p["shapes"], recipe: name)))
        }
        if parts.isEmpty { noteRecipeProblem("recipe \(name) has no parts"); return nil }
        func nums(_ any: Any?) -> [RecipeNumber]? {
            guard let a = any as? [Any] else { return nil }
            let r = a.compactMap { RecipeNumber.read($0) }
            return r.count == a.count ? r : nil
        }
        func table(_ key: String, _ n: Int) -> [String: [RecipeNumber]] {
            var out: [String: [RecipeNumber]] = [:]
            for (k, v) in o[key] as? [String: Any] ?? [:] {
                if let p = nums(v), p.count == n { out[k] = p } else { noteRecipeProblem("recipe \(name): \(key) \(k) needs \(n) numbers") }
            }
            return out
        }
        var seats: [String: (at: [RecipeNumber], face: String)] = [:]
        for (k, v) in o["seats"] as? [String: Any] ?? [:] {
            if let d = v as? [String: Any], let p = nums(d["at"]), p.count == 2 { seats[k] = (p, d["face"] as? String ?? "front") }
            else { noteRecipeProblem("recipe \(name): seat \(k) needs at [x, up]") }
        }
        // the size may be written in standing heights; it is read at the default figure (it is for placement and thumbnails)
        let size = nums(o["size"]).flatMap { $0.count == 2 ? CGSize(width: $0[0].value(h: 115.5), height: $0[1].value(h: 115.5)) : nil } ?? .zero
        return Recipe(name: name, about: o["about"] as? String ?? "", group: o["group"] as? String ?? "part", size: size,
                      traits: traits, parts: parts, spots: table("spots", 2), seats: seats,
                      windows: table("windows", 4), doors: table("doors", 2))
    }

    static func shapes(_ any: Any?, recipe name: String) -> [RecipeShape] {
        var out: [RecipeShape] = []
        for s in any as? [[String: Any]] ?? [] {
            guard let key = RecipeDraw.alphabet.first(where: { s[$0] != nil }) else {
                noteRecipeProblem("recipe \(name): a shape has none of \(RecipeDraw.alphabet.joined(separator: ", "))")
                continue
            }
            out.append(RecipeShape(key: key, raw: s))
        }
        return out
    }
}
