import Foundation

// A reel's JSON text kept as it was written (the reel maker, RM1, D-0061). Every value keeps its own text (a number,
// a string with its escapes) and every gap keeps its own white space, so writing the tree back gives the same bytes.
// An edit changes only the values it touches: a new value is written in the file's own style (its indent, its colon,
// and `\u` escapes when the file has no other non-ASCII text), and a new member or element copies the gaps of its
// neighbours. Nothing else in the file moves, so unknown keys, key order and hand-made layout are kept. It reads and
// writes text only: it never decides what a reel means (HouseReel does that).

public struct ReelSource: Equatable {
    /// A value as written.
    public indirect enum Node: Equatable {
        /// A number, a quoted string, `true`, `false` or `null`, exactly as written.
        case scalar(String)
        /// An object's members in file order; `inner` is the white space between the braces when it has none.
        case object([Member], inner: String)
        /// An array's elements in order; `inner` is the white space between the brackets when it has none.
        case array([Element], inner: String)
    }

    /// One member of an object: the gap before its key, the key as written, the text from the key to the value (white
    /// space, the colon, white space), the value, and the gap before the comma or the closing brace.
    public struct Member: Equatable {
        public var lead: String
        public var keyText: String
        public var key: String
        public var colon: String
        public var value: Node
        public var tail: String
    }

    /// One element of an array, with the gaps either side of it.
    public struct Element: Equatable {
        public var lead: String
        public var value: Node
        public var tail: String
    }

    /// How the file writes JSON, read from its own text, for the values an edit adds.
    public struct Style: Equatable {
        /// The indent of one level ("\t", " ", "  "…), or nil when the file is written on one line.
        public var unit: String?
        /// The text between a key and its value.
        public var colon: String
        /// The gap after a comma in a one-line file.
        public var gap: String
        /// Whether text beyond ASCII is written as `\u` escapes (as Python's json writes it by default).
        public var ascii: Bool
        /// The file's line ending ("\n", or "\r\n" for a file written on Windows).
        public var newline: String = "\n"

        /// HouseStyle's own (Python's `json.dump(…, indent=1)`): the style of a new reel.
        public static let house = Style(unit: " ", colon: ": ", gap: " ", ascii: true)
    }

    public struct ParseError: Error, Equatable {
        public let message: String
    }

    public var head: String
    public var root: Node
    public var foot: String
    public let style: Style

    public static let maxDepth = 200

    // MARK: reading

    public init(data: Data) throws {
        // the bytes themselves: String(data:encoding:) would drop a byte-order mark
        guard let text = String(data: data, encoding: .utf8) else { throw ParseError(message: "the file is not UTF-8 text") }
        var p = Parser(bytes: Array(data))
        // a byte-order mark at the start is kept, as written, in front of the first gap
        if p.bytes.starts(with: [0xEF, 0xBB, 0xBF]) { p.i = 3 }
        head = p.slice(0, p.i) + p.space()
        guard p.i < p.bytes.count else { throw ParseError(message: "the file is empty") }
        root = try p.value(depth: 0)
        foot = p.space()
        guard p.i == p.bytes.count else { throw ParseError(message: "there is text after the end of the JSON (\(p.where_))") }
        style = Self.readStyle(root, text: text)
    }

    /// The text again, as bytes.
    public var data: Data { Data(text.utf8) }

    public var text: String {
        var out = head
        Self.write(root, into: &out)
        out += foot
        return out
    }

    static func write(_ n: Node, into out: inout String) {
        switch n {
        case .scalar(let s): out += s
        case .object(let ms, let inner):
            out += "{"
            if ms.isEmpty { out += inner }
            for (k, m) in ms.enumerated() {
                if k > 0 { out += "," }
                out += m.lead; out += m.keyText; out += m.colon
                write(m.value, into: &out)
                out += m.tail
            }
            out += "}"
        case .array(let es, let inner):
            out += "["
            if es.isEmpty { out += inner }
            for (k, e) in es.enumerated() {
                if k > 0 { out += "," }
                out += e.lead
                write(e.value, into: &out)
                out += e.tail
            }
            out += "]"
        }
    }

    static func readStyle(_ root: Node, text: String) -> Style {
        var s = Style.house
        // an escape for text beyond ASCII, or none at all: Python's default; raw text beyond ASCII: keep it raw
        s.ascii = !text.unicodeScalars.contains { $0.value > 0x7f && $0.value != 0xFEFF }
        if text.utf8.contains(0x0d) && text.contains("\r\n") { s.newline = "\r\n" }
        guard case .object(let ms, _) = root, let first = ms.first else { return s }
        s.colon = first.colon
        // read as scalars: in a Swift String "\r\n" is one Character, not "\n"
        let lead = first.lead.unicodeScalars
        if let nl = lead.lastIndex(of: "\n") {
            s.unit = String(lead[lead.index(after: nl)...])
        } else {
            s.unit = nil
            s.gap = ms.count > 1 ? ms[1].lead : " "
        }
        return s
    }

    struct Parser {
        let bytes: [UInt8]
        var i = 0

        var where_: String {
            let before = bytes[..<min(i, bytes.count)]
            let line = before.filter { $0 == 0x0a }.count + 1
            return "line \(line)"
        }

        func slice(_ a: Int, _ b: Int) -> String { String(decoding: bytes[a..<b], as: UTF8.self) }

        mutating func space() -> String {
            let a = i
            while i < bytes.count, [0x20, 0x09, 0x0a, 0x0d].contains(bytes[i]) { i += 1 }
            return slice(a, i)
        }

        func fail(_ what: String) -> ParseError { ParseError(message: "\(what) (\(where_))") }

        mutating func value(depth: Int) throws -> Node {
            guard depth < ReelSource.maxDepth else { throw fail("the JSON is nested too deeply") }
            guard i < bytes.count else { throw fail("the JSON ends too soon") }
            switch bytes[i] {
            case UInt8(ascii: "{"): return try object(depth: depth)
            case UInt8(ascii: "["): return try array(depth: depth)
            case UInt8(ascii: "\""): let a = i; _ = try string(); return .scalar(slice(a, i))
            case UInt8(ascii: "t"): return try word("true")
            case UInt8(ascii: "f"): return try word("false")
            case UInt8(ascii: "n"): return try word("null")
            default: return try number()
            }
        }

        mutating func word(_ w: String) throws -> Node {
            let u = Array(w.utf8)
            guard i + u.count <= bytes.count, Array(bytes[i..<i + u.count]) == u else { throw fail("a value is not JSON") }
            i += u.count
            return .scalar(w)
        }

        mutating func number() throws -> Node {
            let a = i
            func digits() -> Int { let s = i; while i < bytes.count, (0x30...0x39).contains(bytes[i]) { i += 1 }; return i - s }
            if i < bytes.count, bytes[i] == UInt8(ascii: "-") { i += 1 }
            guard i < bytes.count else { throw fail("a value is not JSON") }
            if bytes[i] == UInt8(ascii: "0") { i += 1 } else { guard digits() > 0 else { throw fail("a value is not JSON") } }
            if i < bytes.count, bytes[i] == UInt8(ascii: ".") { i += 1; guard digits() > 0 else { throw fail("a number is not JSON") } }
            if i < bytes.count, bytes[i] == UInt8(ascii: "e") || bytes[i] == UInt8(ascii: "E") {
                i += 1
                if i < bytes.count, bytes[i] == UInt8(ascii: "+") || bytes[i] == UInt8(ascii: "-") { i += 1 }
                guard digits() > 0 else { throw fail("a number is not JSON") }
            }
            return .scalar(slice(a, i))
        }

        /// Reads a string and returns its value; `i` ends after the closing quote.
        mutating func string() throws -> String {
            i += 1
            var out = String.UnicodeScalarView()
            var runStart = i
            func flush() { out.append(contentsOf: String(decoding: bytes[runStart..<i], as: UTF8.self).unicodeScalars) }
            while true {
                guard i < bytes.count else { throw fail("a string is not closed") }
                let c = bytes[i]
                if c == UInt8(ascii: "\"") { flush(); i += 1; return String(out) }
                if c < 0x20 { throw fail("a string holds a control character") }
                if c != UInt8(ascii: "\\") { i += 1; continue }
                flush()
                i += 1
                guard i < bytes.count else { throw fail("a string is not closed") }
                let e = bytes[i]; i += 1
                switch e {
                case UInt8(ascii: "\""): out.append("\"")
                case UInt8(ascii: "\\"): out.append("\\")
                case UInt8(ascii: "/"): out.append("/")
                case UInt8(ascii: "b"): out.append("\u{08}")
                case UInt8(ascii: "f"): out.append("\u{0C}")
                case UInt8(ascii: "n"): out.append("\n")
                case UInt8(ascii: "r"): out.append("\r")
                case UInt8(ascii: "t"): out.append("\t")
                case UInt8(ascii: "u"):
                    var u = try hex4()
                    if (0xD800...0xDBFF).contains(u), i + 1 < bytes.count, bytes[i] == UInt8(ascii: "\\"), bytes[i + 1] == UInt8(ascii: "u") {
                        let save = i
                        i += 2
                        let lo = try hex4()
                        if (0xDC00...0xDFFF).contains(lo) { u = 0x10000 + ((u - 0xD800) << 10) + (lo - 0xDC00) } else { i = save }
                    }
                    out.append(Unicode.Scalar(u) ?? "\u{FFFD}")
                default: throw fail("a string has an unknown escape")
                }
                runStart = i
            }
        }

        mutating func hex4() throws -> UInt32 {
            guard i + 4 <= bytes.count, let v = UInt32(slice(i, i + 4), radix: 16) else { throw fail("a \\u escape is not four hex digits") }
            i += 4
            return v
        }

        mutating func object(depth: Int) throws -> Node {
            i += 1
            var ms: [Member] = []
            var lead = space()
            if i < bytes.count, bytes[i] == UInt8(ascii: "}") { i += 1; return .object([], inner: lead) }
            while true {
                guard i < bytes.count, bytes[i] == UInt8(ascii: "\"") else { throw fail("a key is not a quoted string") }
                let a = i
                let key = try string()
                let keyText = slice(a, i)
                let c0 = i
                _ = space()
                guard i < bytes.count, bytes[i] == UInt8(ascii: ":") else { throw fail("a key has no colon") }
                i += 1
                _ = space()
                let colon = slice(c0, i)
                let v = try value(depth: depth + 1)
                let tail = space()
                ms.append(Member(lead: lead, keyText: keyText, key: key, colon: colon, value: v, tail: tail))
                guard i < bytes.count else { throw fail("an object is not closed") }
                if bytes[i] == UInt8(ascii: "}") { i += 1; return .object(ms, inner: "") }
                guard bytes[i] == UInt8(ascii: ",") else { throw fail("an object needs a comma or a closing brace") }
                i += 1
                lead = space()
            }
        }

        mutating func array(depth: Int) throws -> Node {
            i += 1
            var es: [Element] = []
            var lead = space()
            if i < bytes.count, bytes[i] == UInt8(ascii: "]") { i += 1; return .array([], inner: lead) }
            while true {
                let v = try value(depth: depth + 1)
                let tail = space()
                es.append(Element(lead: lead, value: v, tail: tail))
                guard i < bytes.count else { throw fail("a list is not closed") }
                if bytes[i] == UInt8(ascii: "]") { i += 1; return .array(es, inner: "") }
                guard bytes[i] == UInt8(ascii: ",") else { throw fail("a list needs a comma or a closing bracket") }
                i += 1
                lead = space()
            }
        }
    }

    // MARK: writing new values

    /// A plain value to add to a reel: written in the file's style by `node(_:depth:)`.
    public indirect enum Value: Equatable {
        case string(String)
        case int(Int)
        /// A number with a fraction (RM2: a scale, a lean), written in its shortest form; a whole number is written
        /// as an int.
        case double(Double)
        case bool(Bool)
        case object([(String, Value)])
        case array([Value])

        public static func == (a: Value, b: Value) -> Bool {
            switch (a, b) {
            case (.string(let x), .string(let y)): return x == y
            case (.int(let x), .int(let y)): return x == y
            case (.double(let x), .double(let y)): return x == y
            case (.bool(let x), .bool(let y)): return x == y
            case (.array(let x), .array(let y)): return x == y
            case (.object(let x), .object(let y)): return x.count == y.count && zip(x, y).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
            default: return false
            }
        }
    }

    /// A string as this file writes one: `"`, `\` and control characters escaped as Python's json escapes them, and
    /// text beyond ASCII as `\u` escapes when the file's style says so.
    public func quoted(_ s: String) -> String { Self.quoted(s, ascii: style.ascii) }

    public static func quoted(_ s: String, ascii: Bool) -> String {
        var out = "\""
        for u in s.unicodeScalars {
            switch u {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case "\u{08}": out += "\\b"
            case "\u{0C}": out += "\\f"
            default:
                if u.value < 0x20 || (ascii && u.value > 0x7f) {
                    if u.value > 0xFFFF {
                        let v = u.value - 0x10000
                        out += String(format: "\\u%04x\\u%04x", 0xD800 + (v >> 10), 0xDC00 + (v & 0x3FF))
                    } else {
                        out += String(format: "\\u%04x", u.value)
                    }
                } else {
                    out.unicodeScalars.append(u)
                }
            }
        }
        return out + "\""
    }

    /// A finite number as JSON text: a whole number as an int ("900"), any other in Swift's shortest round-trip form
    /// ("0.55"). Not finite: 0 (a reel never holds one; the maker never writes one).
    public static func number(_ d: Double) -> String {
        guard d.isFinite else { return "0" }
        if d == d.rounded(), abs(d) < 1e15 { return String(Int(d)) }
        return "\(d)"
    }

    /// The indent of a level, in this file's style ("" for a one-line file).
    func indent(_ depth: Int) -> String { String(repeating: style.unit ?? "", count: max(0, depth)) }

    /// A new value as a node at `depth` (the root is 0), laid out as the file lays out its own.
    public func node(_ v: Value, depth: Int) -> Node {
        switch v {
        case .string(let s): return .scalar(quoted(s))
        case .int(let n): return .scalar(String(n))
        case .double(let d): return .scalar(Self.number(d))
        case .bool(let b): return .scalar(b ? "true" : "false")
        case .object(let pairs):
            let ms = pairs.enumerated().map { k, p in
                Member(lead: lead(first: k == 0, depth: depth + 1), keyText: quoted(p.0), key: p.0, colon: style.colon,
                       value: node(p.1, depth: depth + 1), tail: k == pairs.count - 1 ? closing(depth) : "")
            }
            return .object(ms, inner: "")
        case .array(let list):
            let es = list.enumerated().map { k, x in
                Element(lead: lead(first: k == 0, depth: depth + 1), value: node(x, depth: depth + 1),
                        tail: k == list.count - 1 ? closing(depth) : "")
            }
            return .array(es, inner: "")
        }
    }

    /// A new value laid out like a neighbour (RM2): an object next to one written on one line
    /// (`{ "use": …, "x": 900 }`) is written on one line with that neighbour's gaps and colon; anything else as
    /// `node(_:depth:)` lays it out.
    public func node(_ v: Value, depth: Int, like sibling: Node?) -> Node {
        // an array beside one written on one line (`[500, 1840]`, RM3's starts) is written on one line with its gaps
        if case .array(let list) = v, !list.isEmpty, case .array(let se, _)? = sibling, let first = se.first,
           !se.contains(where: { ($0.lead + $0.tail).contains(where: \.isNewline) }) {
            var flat = style
            flat.unit = nil
            let one = ReelSource(style: flat)
            let gap = se.count > 1 ? se[1].lead : " "
            let es = list.enumerated().map { k, x in
                Element(lead: k == 0 ? first.lead : gap, value: one.node(x, depth: depth + 1),
                        tail: k == list.count - 1 ? se[se.count - 1].tail : (se.count > 1 ? se[0].tail : ""))
            }
            return .array(es, inner: "")
        }
        guard case .object(let pairs) = v, !pairs.isEmpty, case .object(let sm, _)? = sibling, let first = sm.first,
              !sm.contains(where: { ($0.lead + $0.colon + $0.tail).contains(where: \.isNewline) }) else { return node(v, depth: depth) }
        var flat = style
        flat.unit = nil
        flat.colon = first.colon
        flat.gap = sm.count > 1 ? sm[1].lead : " "
        let one = ReelSource(style: flat)
        let ms = pairs.enumerated().map { k, p in
            Member(lead: k == 0 ? first.lead : flat.gap, keyText: quoted(p.0), key: p.0, colon: first.colon,
                   value: one.node(p.1, depth: depth + 1), tail: k == pairs.count - 1 ? sm[sm.count - 1].tail : (sm.count > 1 ? sm[0].tail : ""))
        }
        return .object(ms, inner: "")
    }

    /// The gap before an item at `depth` that has no neighbour to copy.
    func lead(first: Bool, depth: Int) -> String {
        style.unit == nil ? (first ? "" : style.gap) : style.newline + indent(depth)
    }

    /// The gap before the closing brace or bracket of a container at `depth`.
    func closing(_ depth: Int) -> String { style.unit == nil ? "" : style.newline + indent(depth) }
}

// MARK: reading and changing nodes

extension ReelSource.Node {
    /// The members of an object (nil for any other value).
    public var members: [ReelSource.Member]? { if case .object(let ms, _) = self { return ms }; return nil }
    /// The elements of an array (nil for any other value).
    public var elements: [ReelSource.Element]? { if case .array(let es, _) = self { return es }; return nil }

    /// The value of a key: its last occurrence, as JSONSerialization reads a key written twice.
    public subscript(key: String) -> ReelSource.Node? { members?.last { $0.key == key }?.value }

    /// A string value, decoded; nil for any other value.
    public var string: String? {
        guard case .scalar(let s) = self, s.hasPrefix("\"") else { return nil }
        var p = ReelSource.Parser(bytes: Array(s.utf8))
        return try? p.string()
    }
}

extension ReelSource {
    /// A path to a value: object keys and array indexes, from the root.
    public enum Step: Equatable { case key(String), index(Int) }

    public func node(at path: [Step]) -> Node? {
        var n = root
        for s in path {
            switch s {
            case .key(let k): guard let v = n[k] else { return nil }; n = v
            case .index(let i): guard let es = n.elements, es.indices.contains(i) else { return nil }; n = es[i].value
            }
        }
        return n
    }

    /// Changes the value at a path in place. False if the path isn't there.
    @discardableResult
    public mutating func update(_ path: [Step], _ change: (inout Node) -> Bool) -> Bool {
        Self.update(&root, path[...], change)
    }

    static func update(_ n: inout Node, _ path: ArraySlice<Step>, _ change: (inout Node) -> Bool) -> Bool {
        guard let s = path.first else { return change(&n) }
        switch (s, n) {
        case (.key(let k), .object(var ms, let inner)):
            guard let i = ms.lastIndex(where: { $0.key == k }) else { return false }
            let ok = update(&ms[i].value, path.dropFirst(), change)
            n = .object(ms, inner: inner)
            return ok
        case (.index(let i), .array(var es, let inner)):
            guard es.indices.contains(i) else { return false }
            let ok = update(&es[i].value, path.dropFirst(), change)
            n = .array(es, inner: inner)
            return ok
        default: return false
        }
    }

    /// Sets a key of the object at `path` (depth: that object's depth). An existing key keeps its place and gaps; a
    /// new one goes after the last key `after` names, or else before the first key `before` names, or else last, with
    /// its neighbours' gaps.
    @discardableResult
    public mutating func set(_ key: String, _ value: Value, in path: [Step], after: [String] = [], before: [String] = []) -> Bool {
        set(key, node: node(value, depth: path.count + 1), in: path, after: after, before: before)
    }

    /// `set`, with the value's text already made (RM3: laid out like a sibling, by `node(_:depth:like:)`).
    @discardableResult
    public mutating func set(_ key: String, node new: Node, in path: [Step], after: [String] = [], before: [String] = []) -> Bool {
        let depth = path.count
        let st = style, q = quoted(key)
        return update(path) { n in
            guard case .object(var ms, let inner) = n else { return false }
            if let i = ms.lastIndex(where: { $0.key == key }) {
                ms[i].value = new
            } else {
                let at = after.compactMap { a in ms.lastIndex { $0.key == a } }.max().map { $0 + 1 }
                    ?? before.compactMap { b in ms.firstIndex { $0.key == b } }.min() ?? ms.count
                var m = Member(lead: "", keyText: q, key: key, colon: ms.first?.colon ?? st.colon, value: new, tail: "")
                Self.insertSlot(&ms, &m, at: at, depth: depth, style: st, inner: inner)
            }
            n = .object(ms, inner: "")
            return true
        }
    }

    /// Removes a key (every occurrence) from the object at `path`. False if it wasn't there.
    @discardableResult
    public mutating func remove(_ key: String, in path: [Step]) -> Bool {
        update(path) { n in
            guard case .object(var ms, let inner) = n, ms.contains(where: { $0.key == key }) else { return false }
            while let i = ms.lastIndex(where: { $0.key == key }) { Self.removeSlot(&ms, at: i) }
            n = .object(ms, inner: ms.isEmpty ? "" : inner)
            return true
        }
    }

    /// Inserts a node into the array at `path`, with its neighbours' gaps.
    @discardableResult
    public mutating func insert(_ new: Node, at index: Int, in path: [Step]) -> Bool {
        let depth = path.count, st = style
        return update(path) { n in
            guard case .array(var es, let inner) = n, (0...es.count).contains(index) else { return false }
            var e = Element(lead: "", value: new, tail: "")
            Self.insertSlot(&es, &e, at: index, depth: depth, style: st, inner: inner)
            n = .array(es, inner: "")
            return true
        }
    }

    /// Removes the element at `index` of the array at `path`.
    @discardableResult
    public mutating func removeElement(at index: Int, in path: [Step]) -> Bool {
        update(path) { n in
            guard case .array(var es, let inner) = n, es.indices.contains(index) else { return false }
            Self.removeSlot(&es, at: index)
            n = .array(es, inner: es.isEmpty ? "" : inner)
            return true
        }
    }

    /// Moves an element's value within the array at `path`; the gaps stay where they are, so only the values move.
    @discardableResult
    public mutating func moveElement(from: Int, to: Int, in path: [Step]) -> Bool {
        update(path) { n in
            guard case .array(var es, let inner) = n, es.indices.contains(from), es.indices.contains(to) else { return false }
            var values = es.map(\.value)
            values.insert(values.remove(at: from), at: to)
            for k in es.indices { es[k].value = values[k] }
            n = .array(es, inner: inner)
            return true
        }
    }
}

/// An object member or array element: the gaps either side of it.
protocol ReelSlot { var lead: String { get set }; var tail: String { get set } }
extension ReelSource.Member: ReelSlot {}
extension ReelSource.Element: ReelSlot {}

extension ReelSource {
    /// Puts a slot into a list, keeping every other slot's gaps: a slot in the middle takes a middle slot's gaps; one
    /// at the front takes the first slot's lead (which then takes a middle lead); one at the end takes the last
    /// slot's tail (the old last then takes a middle tail).
    static func insertSlot<S: ReelSlot>(_ list: inout [S], _ s: inout S, at: Int, depth: Int, style: Style, inner: String) {
        let fresh = ReelSource(style: style)
        if list.isEmpty {
            s.lead = fresh.lead(first: true, depth: depth + 1)
            s.tail = fresh.closing(depth)
            list = [s]
            return
        }
        let midLead = list.count > 1 ? list[1].lead : (style.unit == nil ? style.gap : list[0].lead)
        let midTail = list.count > 1 ? list[0].tail : ""
        s.lead = midLead
        s.tail = midTail
        if at == 0 {
            s.lead = list[0].lead
            list[0].lead = midLead
        }
        if at == list.count {
            s.tail = list[list.count - 1].tail
            list[list.count - 1].tail = midTail
        }
        list.insert(s, at: at)
    }

    /// Takes a slot out, keeping the gaps at the ends: the first slot's lead and the last slot's tail stay.
    static func removeSlot<S: ReelSlot>(_ list: inout [S], at i: Int) {
        let gone = list.remove(at: i)
        guard !list.isEmpty else { return }
        if i == 0 { list[0].lead = gone.lead }
        if i == list.count { list[list.count - 1].tail = gone.tail }
    }

    /// An empty source in a given style, for laying out new values.
    init(style: Style) { head = ""; root = .object([], inner: ""); foot = ""; self.style = style }

    /// A new file: the value written whole in a style, with a newline at the end.
    public static func make(_ v: Value, style: Style = .house) -> ReelSource {
        var s = ReelSource(style: style)
        s.root = s.node(v, depth: 0)
        s.foot = style.unit == nil ? "" : style.newline
        return s
    }
}
