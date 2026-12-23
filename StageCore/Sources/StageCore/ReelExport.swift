import Compression
import CoreGraphics
import CoreText
import Foundation

// Export as a web page (HT1, D-0060). A house reel baked into what a small hand-written player in the page needs: every
// shape the reel draws, once, as SVG path data; and per scene, time ranges of what each shape does (its place, turn and
// size as keyframes the player interpolates), which shapes are drawn in which order, the camera, and the text over the
// frame. The renderer is not ported: every frame here comes from the same calls the app draws through
// (HouseReel.houseFrame, textLayout, cardLayout), and only its finished marks are read.
//
// A shape is a path with its own middle at (0, 0). Every later mark whose path is the same shape turned, scaled or
// mirrored (a similarity) reuses it, so an actor's limbs are stored once and only their transforms change.
//
// Memory (swift-mac-memory-this-mac): scenes are baked a few at a time, each holding only its own tables and a short
// buffer per shape; a finished scene is written out at once, through gzip and base64, into the page on disk.

public enum ReelExport {
    public struct Options {
        /// Samples a second. The player interpolates between them, so any speed is smooth.
        public var fps: Double = 24
        /// The most a kept keyframe's interpolation may be off, in pixels at the player's 1280 width.
        public var tolerancePixels: CGFloat = 0.25
        /// The only word about the app in the file.
        public var madeWith: String = ReelExport.madeWith
        /// Scenes baked at once. Each holds one scene's frame and buffers (tens of MB at most).
        public var workers: Int = 4
        /// Find each step change (a balloon appearing, the draw order changing) to the millisecond. Off only in tests
        /// that look at nothing but the chapters.
        public var exactSteps = true
        /// A scene is baked in pieces this long, so a long scene is shared out among the workers.
        public var pieceSeconds: Double = 120
        public init() {}
    }

    public struct Length {
        public var name: String
        public var path: String
        public init(name: String, path: String) { self.name = name; self.path = path }
    }

    public struct Stats {
        public var shapes = 0, paints = 0, texts = 0, scenes = 0, tracks = 0, keyframes = 0, samples = 0
        public var seconds = 0.0
        /// The reel's data before and after gzip, and the whole page.
        public var dataBytes = 0, gzipBytes = 0, pageBytes = 0
    }

    /// Writes the page, one self-contained HTML file, to `url`. It is written beside it under a temporary name and moved
    /// into place only when finished, so a cancelled or failed export leaves nothing. `progress` is called with the
    /// fraction done (0 to 1) on the calling thread; `cancelled` is polled and stops the export with CancellationError.
    /// Without the licence check: use `write(_ source:…)`, which every caller does.
    static func write(to url: URL, title: String, credit: String, lengths: [Length], options: Options = Options(),
                      progress: ((Double) -> Void)? = nil, cancelled: (() -> Bool)? = nil) throws -> Stats {
        let reels = try lengths.map { ($0, try HouseReel(path: $0.path)) }
        guard !reels.isEmpty else { throw StageError("there is nothing to export") }
        let notice = reels.lazy.compactMap { $0.1.rightsNotice }.first
        let (head, tail) = try pageParts(title: title)
        let temp = url.deletingLastPathComponent().appendingPathComponent(".\(url.lastPathComponent).part")
        try? FileManager.default.removeItem(at: temp)
        guard FileManager.default.createFile(atPath: temp.path, contents: nil) else { throw StageError("the file could not be written there") }
        var finished = false
        defer { if !finished { try? FileManager.default.removeItem(at: temp) } }
        let fh = try FileHandle(forWritingTo: temp)
        defer { try? fh.close() }
        try fh.write(contentsOf: Data(head.utf8))
        let w = try GzipBase64Writer(fh)
        var stats = Stats()
        var shapes = Table(), paints = Table(), texts = Table()
        w.write("{\"format\":\"staged-web/1\",\"title\":\(J.str(title)),\"credit\":\(J.str(credit)),\"notice\":\(notice.map(J.str) ?? "null"),\"made\":\(J.str(options.madeWith)),\n\"lengths\":[")
        // every scene of every length, in pieces of about two minutes, baked a few at a time and written in order: a long
        // scene is shared out like the short ones. Neighbouring pieces share their boundary sample.
        struct Job { var length: Int; var reel: HouseReel; var scene: Int; var times: ArraySlice<Int>; var last: Bool }
        var jobs: [Job] = []
        let piece = max(2, Int(options.pieceSeconds * options.fps))
        for (li, r) in reels.enumerated() {
            for i in 0..<r.1.sceneCount {
                let times = SceneBaker.sampleTimes(duration: max(1, r.1.duration(scene: i)), fps: options.fps)
                var a = 0
                repeat {
                    let b = min(a + piece, times.count - 1)
                    jobs.append(Job(length: li, reel: r.1, scene: i, times: times[a...b], last: b == times.count - 1))
                    a = b
                } while a < times.count - 1
            }
        }
        let total = reels.reduce(0.0) { acc, r in acc + (0..<r.1.sceneCount).reduce(0.0) { $0 + max(1, r.1.duration(scene: $1)) } }
        var lastLength = -1
        var parts: [SceneOut] = []
        try Runner.run(count: jobs.count, workers: max(1, options.workers), cancelled: cancelled, progress: { done in
            progress?(total > 0 ? min(1, done / total) : 1)
        }, bake: { j, tick in
            try SceneBaker(reel: jobs[j].reel, scene: jobs[j].scene, options: options, tick: tick, cancelled: cancelled).run(jobs[j].times)
        }, emit: { j, out in
            parts.append(out)
            guard jobs[j].last else { return }
            let li = jobs[j].length
            if li != lastLength {
                if lastLength >= 0 { w.write("]},\n") }
                w.write("{\"name\":\(J.str(reels[li].0.name)),\"title\":\(J.str(reels[li].1.title)),\"scenes\":[\n")
                lastLength = li
            } else { w.write(",\n") }
            w.write(SceneOut.json(parts, shapes: &shapes, paints: &paints, texts: &texts))
            stats.scenes += 1
            for p in parts { stats.tracks += p.tracks.count; stats.keyframes += p.keyframes; stats.samples += p.samples }
            stats.seconds += out.dur
            parts = []
        })
        w.write("]}],\n\"shapes\":[\(shapes.list.map(J.str).joined(separator: ",\n"))],\n")
        w.write("\"paints\":[\(paints.list.joined(separator: ","))],\n")
        w.write("\"texts\":[\(texts.list.map(J.str).joined(separator: ",\n"))]}")
        try w.finish()
        try fh.write(contentsOf: Data(tail.utf8))
        try fh.synchronize()
        try fh.close()
        stats.shapes = shapes.list.count; stats.paints = paints.list.count; stats.texts = texts.list.count
        stats.dataBytes = w.rawBytes; stats.gzipBytes = w.gzipBytes
        stats.pageBytes = head.utf8.count + w.base64Bytes + tail.utf8.count
        if cancelled?() == true { throw CancellationError() }
        if FileManager.default.fileExists(atPath: url.path) {
            _ = try FileManager.default.replaceItemAt(url, withItemAt: temp)
        } else {
            try FileManager.default.moveItem(at: temp, to: url)
        }
        finished = true
        return stats
    }

    /// A string table: each distinct string once, by first use.
    struct Table {
        var list: [String] = []
        var ids: [String: Int] = [:]
        mutating func id(_ s: String) -> Int {
            if let i = ids[s] { return i }
            list.append(s); ids[s] = list.count - 1
            return list.count - 1
        }
    }

    // MARK: running scenes a few at a time, written in order

    enum Runner {
        /// Bakes jobs 0..<count with at most `workers` at once and at most twice that many started ahead of the next one
        /// written, and hands each result to `emit` on the calling thread, in order. The first error stops it: no new
        /// job starts, the running ones finish, and the error is thrown.
        static func run<T>(count: Int, workers: Int, cancelled: (() -> Bool)?, progress: (Double) -> Void,
                           bake: @escaping (Int, @escaping (Double) -> Void) throws -> T, emit: (Int, T) throws -> Void) throws {
            let cond = NSCondition()
            var results: [Int: T] = [:]
            var running = 0, nextStart = 0, nextEmit = 0
            var failure: Error? = nil
            var done = 0.0
            let tick: (Double) -> Void = { s in cond.lock(); done += s; cond.unlock() }
            let queue = DispatchQueue(label: "staged.export", qos: .utility, attributes: .concurrent)
            cond.lock()
            defer { cond.unlock() }
            while nextEmit < count {
                if failure == nil, cancelled?() == true { failure = CancellationError() }
                while failure == nil && nextStart < count && running < workers && nextStart - nextEmit < 2 * workers {
                    let j = nextStart
                    nextStart += 1; running += 1
                    queue.async {
                        let r = Result { try autoreleasepool { try bake(j, tick) } }
                        cond.lock()
                        running -= 1
                        switch r {
                        case .success(let v): results[j] = v
                        case .failure(let e): if failure == nil { failure = e }
                        }
                        cond.broadcast()
                        cond.unlock()
                    }
                }
                if let f = failure {
                    while running > 0 { cond.wait() }
                    throw f
                }
                if let r = results.removeValue(forKey: nextEmit) {
                    let k = nextEmit
                    nextEmit += 1
                    cond.unlock()
                    defer { cond.lock() }
                    try emit(k, r)
                    continue
                }
                _ = cond.wait(until: Date().addingTimeInterval(0.25))
                let d = done
                cond.unlock(); progress(d); cond.lock()
            }
        }
    }

    // MARK: the page

    static func resource(_ name: String, _ ext: String) throws -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Export")
                ?? Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Fonts"),
              let d = try? Data(contentsOf: url) else { throw StageError("the export's \(name).\(ext) is missing") }
        return d
    }

    /// The page before and after its data.
    static func pageParts(title raw: String) throws -> (String, String) {
        let title = raw.replacingOccurrences(of: "\u{0}", with: "")
        let shell = String(decoding: try resource("shell", "html"), as: UTF8.self)
        let css = String(decoding: try resource("player", "css"), as: UTF8.self)
        let js = String(decoding: try resource("player", "js"), as: UTF8.self)
        let ofl = String(decoding: try resource("OFL", "txt"), as: UTF8.self)
        let regular = try resource("CourierPrime-Regular", "ttf").base64EncodedString()
        let italic = try resource("CourierPrime-Italic", "ttf").base64EncodedString()
        let fonts = "@font-face{font-family:'Courier Prime';font-style:normal;src:url(data:font/ttf;base64,\(regular)) format('truetype')}\n"
            + "@font-face{font-family:'Courier Prime';font-style:italic;src:url(data:font/ttf;base64,\(italic)) format('truetype')}\n"
        // each placeholder is replaced once, in a fixed order, and none of what goes in is scanned again
        var out = ""
        var rest = Substring(shell)
        let fills: [(String, String)] = [("{{TITLE}}", J.html(title)), ("{{FONTS}}", fonts), ("{{CSS}}", css), ("{{TITLE}}", J.html(title)),
                                         ("{{OFL}}", J.html(ofl)), ("{{DATA}}", "\u{0}"), ("{{JS}}", js)]
        for (key, value) in fills {
            guard let r = rest.range(of: key) else { throw StageError("the export's page is missing \(key)") }
            out += rest[..<r.lowerBound] + value
            rest = rest[r.upperBound...]
        }
        out += rest
        let parts = out.components(separatedBy: "\u{0}")
        guard parts.count == 2 else { throw StageError("the export's page is malformed") }
        return (parts[0], parts[1])
    }

    // MARK: gzip and base64, streamed

    /// Writes text through gzip (RFC 1952, its deflate from Apple's Compression) and base64 into a file, a piece at a time.
    final class GzipBase64Writer {
        let fh: FileHandle
        let stream: UnsafeMutablePointer<compression_stream>
        let dst: UnsafeMutablePointer<UInt8>
        let dstSize = 1 << 16
        var input: [UInt8] = []
        var pending: [UInt8] = []
        var crc: UInt32 = 0xffff_ffff
        var rawBytes = 0, gzipBytes = 0, base64Bytes = 0
        var failed: Error? = nil

        init(_ fh: FileHandle) throws {
            self.fh = fh
            stream = .allocate(capacity: 1)
            dst = .allocate(capacity: dstSize)
            guard compression_stream_init(stream, COMPRESSION_STREAM_ENCODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK else {
                stream.deallocate(); dst.deallocate()
                throw StageError("the export could not start its compression")
            }
            // the gzip header: deflate, no name, no time, unknown system
            pending = [0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 0xff]
            gzipBytes = pending.count
        }
        deinit {
            compression_stream_destroy(stream)
            stream.deallocate(); dst.deallocate()
        }

        func write(_ s: String) {
            input.append(contentsOf: s.utf8)
            if input.count >= 1 << 20 { feed(finalize: false) }
        }

        func finish() throws {
            feed(finalize: true)
            var tail: [UInt8] = []
            let c = crc ^ 0xffff_ffff, n = UInt32(truncatingIfNeeded: rawBytes)
            for k in 0..<4 { tail.append(UInt8(truncatingIfNeeded: c >> (8 * k))) }
            for k in 0..<4 { tail.append(UInt8(truncatingIfNeeded: n >> (8 * k))) }
            pending += tail; gzipBytes += tail.count
            flush(all: true)
            if let f = failed { throw f }
        }

        private func feed(finalize: Bool) {
            rawBytes += input.count
            crc = CRC32.update(crc, input)
            input.withUnsafeBufferPointer { src in
                stream.pointee.src_ptr = src.baseAddress ?? UnsafePointer(dst)
                stream.pointee.src_size = src.count
                while true {
                    stream.pointee.dst_ptr = dst
                    stream.pointee.dst_size = dstSize
                    let status = compression_stream_process(stream, finalize ? Int32(COMPRESSION_STREAM_FINALIZE.rawValue) : 0)
                    let made = dstSize - stream.pointee.dst_size
                    pending.append(contentsOf: UnsafeBufferPointer(start: dst, count: made))
                    gzipBytes += made
                    if status == COMPRESSION_STATUS_ERROR { failed = StageError("the export's compression failed"); return }
                    if status == COMPRESSION_STATUS_END { return }
                    if !finalize && stream.pointee.src_size == 0 && stream.pointee.dst_size > 0 { return }
                }
            }
            input.removeAll(keepingCapacity: true)
            flush(all: false)
        }

        /// Base64 of what is pending, in whole groups of three bytes (or all of it at the end).
        private func flush(all: Bool) {
            let n = all ? pending.count : pending.count - pending.count % 3
            guard n > 0 else { return }
            let b64 = Data(pending[0..<n]).base64EncodedData()
            base64Bytes += b64.count
            do { try fh.write(contentsOf: b64) } catch { if failed == nil { failed = error } }
            pending.removeFirst(n)
        }
    }

    enum CRC32 {
        static let table: [UInt32] = (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 { c = c & 1 != 0 ? 0xedb8_8320 ^ (c >> 1) : c >> 1 }
            return c
        }
        static func update(_ crc: UInt32, _ bytes: [UInt8]) -> UInt32 {
            var c = crc
            table.withUnsafeBufferPointer { t in
                for b in bytes { c = t[Int((c ^ UInt32(b)) & 0xff)] ^ (c >> 8) }
            }
            return c
        }
    }

    // MARK: the baker

    struct Affine: Equatable {
        var a, b, c, d, e, f: Double
        static let identity = Affine(a: 1, b: 0, c: 0, d: 1, e: 0, f: 0)
        var scale: Double { abs(a * d - b * c).squareRoot() }
        static func lerp(_ x: Affine, _ y: Affine, _ u: Double) -> Affine {
            Affine(a: x.a + (y.a - x.a) * u, b: x.b + (y.b - x.b) * u, c: x.c + (y.c - x.c) * u,
                   d: x.d + (y.d - x.d) * u, e: x.e + (y.e - x.e) * u, f: x.f + (y.f - x.f) * u)
        }
        /// How far apart the two move a point `radius` from the shape's middle, at most.
        func distance(_ o: Affine, radius r: Double) -> Double {
            abs(e - o.e) + abs(f - o.f) + r * (abs(a - o.a) + abs(b - o.b) + abs(c - o.c) + abs(d - o.d))
        }
    }

    /// A path's commands and points, as read from a CGPath.
    struct PathData: Hashable {
        var ops: [UInt8] = []
        var xy: [Double] = []
        init(_ p: CGPath) {
            var ops: [UInt8] = [], xy: [Double] = []
            p.applyWithBlock { e in
                let pts = e.pointee.points
                func add(_ n: Int) { for k in 0..<n { xy.append(Double(pts[k].x)); xy.append(Double(pts[k].y)) } }
                switch e.pointee.type {
                case .moveToPoint: ops.append(0); add(1)
                case .addLineToPoint: ops.append(1); add(1)
                case .addQuadCurveToPoint: ops.append(2); add(2)
                case .addCurveToPoint: ops.append(3); add(3)
                case .closeSubpath: ops.append(4)
                @unknown default: break
                }
            }
            self.ops = ops; self.xy = xy
        }
        var count: Int { xy.count / 2 }
    }

    /// Every shape of the export, once.
    struct ShapeLibrary {
        struct Shape { var ops: [UInt8]; var xy: [Double]; var far: Int; var radius: Double; var d: String }
        var shapes: [Shape] = []
        var byOps: [[UInt8]: [Int]] = [:]
        var exact: [PathData: (Int, Affine)] = [:]

        mutating func place(_ p: PathData) -> (id: Int, m: Affine) {
            if let hit = exact[p] { return hit }
            let r = find(p) ?? add(p)
            if exact.count > 20_000 { exact.removeAll(keepingCapacity: true) }      // a cache: bounded, rebuilt as frames repeat
            exact[p] = r
            return r
        }

        func find(_ p: PathData) -> (id: Int, m: Affine)? {
            guard let list = byOps[p.ops], p.count > 0 else { return nil }
            for id in list {
                let s = shapes[id]
                if let m = Self.fit(s, p) { return (id, m) }
            }
            return nil
        }

        /// The similarity (turn, scale, shift, perhaps mirrored) taking shape `s` onto the path's points, if one does.
        static func fit(_ s: Shape, _ p: PathData) -> Affine? {
            let n = p.count
            let lx0 = s.xy[0], ly0 = s.xy[1], qx0 = p.xy[0], qy0 = p.xy[1]
            let lx1 = s.xy[2 * s.far], ly1 = s.xy[2 * s.far + 1], qx1 = p.xy[2 * s.far], qy1 = p.xy[2 * s.far + 1]
            let dlx = lx1 - lx0, dly = ly1 - ly0, dqx = qx1 - qx0, dqy = qy1 - qy0
            let den = dlx * dlx + dly * dly
            var tries: [Affine] = []
            if den < 1e-12 {
                tries = [Affine(a: 1, b: 0, c: 0, d: 1, e: qx0 - lx0, f: qy0 - ly0)]
            } else {
                // direct: z = α l + β
                let ar = (dqx * dlx + dqy * dly) / den, ai = (dqy * dlx - dqx * dly) / den
                tries.append(Affine(a: ar, b: ai, c: -ai, d: ar, e: qx0 - (ar * lx0 - ai * ly0), f: qy0 - (ai * lx0 + ar * ly0)))
                // mirrored: z = α conj(l) + β
                let br = (dqx * dlx - dqy * dly) / den, bi = (dqy * dlx + dqx * dly) / den
                tries.append(Affine(a: br, b: bi, c: bi, d: -br, e: qx0 - (br * lx0 + bi * ly0), f: qy0 - (bi * lx0 - br * ly0)))
            }
            for m in tries {
                let k = m.scale
                guard k > 1e-3, k < 1e3 else { continue }
                let eps = 0.02 + 0.01 * k
                var ok = true
                for i in 0..<n {
                    let x = s.xy[2 * i], y = s.xy[2 * i + 1]
                    if abs(m.a * x + m.c * y + m.e - p.xy[2 * i]) > eps || abs(m.b * x + m.d * y + m.f - p.xy[2 * i + 1]) > eps { ok = false; break }
                }
                if ok { return m }
            }
            return nil
        }

        mutating func add(_ p: PathData) -> (id: Int, m: Affine) {
            var x0 = Double.infinity, x1 = -Double.infinity, y0 = Double.infinity, y1 = -Double.infinity
            for i in 0..<p.count { x0 = min(x0, p.xy[2 * i]); x1 = max(x1, p.xy[2 * i]); y0 = min(y0, p.xy[2 * i + 1]); y1 = max(y1, p.xy[2 * i + 1]) }
            if p.count == 0 { x0 = 0; x1 = 0; y0 = 0; y1 = 0 }
            let cx = J.round((x0 + x1) / 2, 2), cy = J.round((y0 + y1) / 2, 2)
            let local = (0..<p.xy.count).map { J.round(p.xy[$0] - ($0 % 2 == 0 ? cx : cy), 2) }
            var far = 0, best = -1.0, radius = 0.0
            for i in 0..<p.count {
                let dx = local[2 * i] - local[0], dy = local[2 * i + 1] - local[1]
                if dx * dx + dy * dy > best { best = dx * dx + dy * dy; far = i }
                radius = max(radius, (local[2 * i] * local[2 * i] + local[2 * i + 1] * local[2 * i + 1]).squareRoot())
            }
            var d = "", k = 0
            for op in p.ops {
                switch op {
                case 0: d += "M" + J.pts(local, k, 1); k += 1
                case 1: d += "L" + J.pts(local, k, 1); k += 1
                case 2: d += "Q" + J.pts(local, k, 2); k += 2
                case 3: d += "C" + J.pts(local, k, 3); k += 3
                default: d += "Z"
                }
            }
            shapes.append(Shape(ops: p.ops, xy: local, far: far, radius: radius, d: d))
            byOps[p.ops, default: []].append(shapes.count - 1)
            return (shapes.count - 1, Affine(a: 1, b: 0, c: 0, d: 1, e: cx, f: cy))
        }
    }

    /// Paints, as the player's CSS classes: fill, stroke, width, and whether the width is in pixels of HouseStyle's
    /// own frame (an outline that doesn't grow with the camera) or in world units.
    struct PaintTable {
        var list: [String] = []
        var ids: [String: Int] = [:]
        mutating func id(_ p: HouseMark.Paint) -> Int {
            let s: String
            func h(_ c: HouseRGB?) -> String { c.map { J.str(J.hex($0)) } ?? "null" }
            switch p {
            case .fill(let c, let edge):
                s = "{\"f\":\(h(c)),\"s\":\(h(edge)),\"w\":2.8,\"u\":1,\"cap\":\"butt\",\"join\":\"round\"}"
            case .stroke(let c, let w):
                s = "{\"f\":null,\"s\":\(h(c)),\"w\":\(J.num(Double(2 * w), 4)),\"u\":1,\"cap\":\"round\",\"join\":\"round\"}"
            case .pen(let f, let st, let px, let round):
                s = "{\"f\":\(h(f)),\"s\":\(h(st)),\"w\":\(J.num(Double(px), 4)),\"u\":1,\"cap\":\"\(round ? "round" : "butt")\",\"join\":\"\(round ? "round" : "miter")\"}"
            case .worldStroke(let c, let w):
                s = "{\"f\":null,\"s\":\(h(c)),\"w\":\(J.num(Double(w), 4)),\"u\":0,\"cap\":\"butt\",\"join\":\"miter\"}"
            case .worldPen(let f, let c, let w):
                s = "{\"f\":\(h(f)),\"s\":\(h(c)),\"w\":\(J.num(Double(w), 4)),\"u\":0,\"cap\":\"butt\",\"join\":\"miter\"}"
            }
            if let i = ids[s] { return i }
            list.append(s); ids[s] = list.count - 1
            return list.count - 1
        }
    }

    /// One moment of a scene as the app draws it.
    struct Snap {
        var viewBox: CGRect
        var size: CGSize
        var marks: [HouseMark]
        var text: String
        var card: Bool
    }

    /// A drawn mark, reduced to which shape, paint and clip it is, whether mirrored, and where.
    struct EntryKey: Hashable { var shape: Int32, paint: Int32, clip: Int32, mirrored: Bool }
    struct TrackKey: Hashable { var entry: EntryKey; var ordinal: Int32 }

    /// One baked scene, with its own tables; `json` renumbers them into the page's.
    struct SceneOut {
        struct Track { var shape: Int, paint: Int, clip: Int?; var k: [Int], ck: [Int] }
        var id: String, title: String, dur: Double, px: (Int, Int)
        var cam: String
        var orders: [[Int]], orderRuns: [(Int, Int)], textRuns: [(Int, Int)]
        var tracks: [Track]
        var shapes: [String], paints: [String], texts: [String]
        var keyframes: Int, samples: Int

        /// A scene from its pieces, in order, renumbered into the page's tables. Each piece keeps its own tracks.
        static func json(_ parts: [SceneOut], shapes gs: inout Table, paints gp: inout Table, texts gt: inout Table) -> String {
            let head = parts[0]
            var cams: [String] = [], orders: [String] = [], orderRuns: [String] = [], textRuns: [String] = [], tracks: [String] = []
            var trackBase = 0, orderBase = 0
            for p in parts {
                let sm = p.shapes.map { gs.id($0) }, pm = p.paints.map { gp.id($0) }, tm = p.texts.map { gt.id($0) }
                if !p.cam.isEmpty { cams.append(p.cam) }
                orders += p.orders.map { "[" + $0.map { String($0 + trackBase) }.joined(separator: ",") + "]" }
                orderRuns += p.orderRuns.map { "\($0.0),\($0.1 + orderBase)" }
                textRuns += p.textRuns.map { "\($0.0),\($0.1 < 0 ? -1 : tm[$0.1])" }
                for t in p.tracks {
                    var o = "{\"s\":\(sm[t.shape]),\"p\":\(pm[t.paint]),\"k\":[\(t.k.map(String.init).joined(separator: ","))]"
                    if let c = t.clip { o += ",\"c\":\(sm[c]),\"ck\":[\(t.ck.map(String.init).joined(separator: ","))]" }
                    tracks.append(o + "}")
                }
                trackBase += p.tracks.count; orderBase += p.orders.count
            }
            var o = "{\"id\":\(J.str(head.id)),\"title\":\(J.str(head.title)),\"dur\":\(J.num(head.dur, 3)),\"px\":[\(head.px.0),\(head.px.1)],"
            o += "\"cam\":[\(cams.joined(separator: ","))],\n\"orders\":[\(orders.joined(separator: ","))],\n"
            o += "\"or\":[\(orderRuns.joined(separator: ","))],\"tx\":[\(textRuns.joined(separator: ","))],\n\"tracks\":[\n"
            return o + tracks.joined(separator: ",\n") + "]}"
        }
    }

    /// One shape's keyframes as they are made: the last kept one and the samples since, never more than `cap` of them
    /// (a shape that doesn't move keeps only two). A sample is dropped when the straight line from the last kept one to
    /// the newest passes within the tolerance of every sample between.
    final class TrackState {
        let shape: Int, paint: Int, clip: Int?
        let radius: Double, clipRadius: Double
        var times: [Int] = [], ms: [ReelExport.Affine] = [], cms: [ReelExport.Affine] = []
        var still = true
        var k: [Int] = [], ck: [Int] = []
        var last = [Int](repeating: 0, count: 7), lastC = [Int](repeating: 0, count: 7)
        var lastSeen = -2
        var kept = 0
        static let cap = 48

        init(shape: Int, paint: Int, clip: Int?, radius: Double, clipRadius: Double) {
            self.shape = shape; self.paint = paint; self.clip = clip; self.radius = radius; self.clipRadius = clipRadius
        }

        func push(_ t: Int, _ m: Affine, _ cm: Affine, tol: Double) {
            let n = times.count
            if n == 0 { times = [t]; ms = [m]; cms = [cm]; still = true; keep(0); return }
            let same = m == ms[0] && cm == cms[0]
            if n == 1 { times.append(t); ms.append(m); cms.append(cm); still = same; return }
            if still && same { times[n - 1] = t; return }        // still: only the first and the latest are kept
            var ok = n < Self.cap
            if ok {
                let span = Double(max(1, t - times[0]))
                for b in 1..<n {
                    let u = Double(times[b] - times[0]) / span
                    if Affine.lerp(ms[0], m, u).distance(ms[b], radius: radius) > tol
                        || (clip != nil && Affine.lerp(cms[0], cm, u).distance(cms[b], radius: clipRadius) > tol) { ok = false; break }
                }
            }
            if ok { times.append(t); ms.append(m); cms.append(cm); still = false; return }
            keep(n - 1)
            times = [times[n - 1], t]; ms = [ms[n - 1], m]; cms = [cms[n - 1], cm]
            still = m == ms[0] && cm == cms[0]
        }

        /// The run ends: its latest sample is kept.
        func flush() {
            if times.count > 1 { keep(times.count - 1) }
            times.removeAll(keepingCapacity: true); ms.removeAll(keepingCapacity: true); cms.removeAll(keepingCapacity: true)
        }

        /// Kept as whole numbers (time in ms, turn and scale in 1/100000, place in 1/100), each less the one before.
        private func keep(_ j: Int) {
            func row(_ a: Affine) -> [Int] {
                [times[j], Int((a.a * 1e5).rounded()), Int((a.b * 1e5).rounded()), Int((a.c * 1e5).rounded()),
                 Int((a.d * 1e5).rounded()), Int((a.e * 100).rounded()), Int((a.f * 100).rounded())]
            }
            let r = row(ms[j])
            for q in 0..<7 { k.append(r[q] - last[q]) }
            last = r
            if clip != nil {
                let c = row(cms[j])
                for q in 0..<7 { ck.append(c[q] - lastC[q]) }
                lastC = c
            }
            kept += 1
        }
    }

    final class SceneBaker {
        let reel: HouseReel, i: Int, plan: HouseReel.Plan, options: Options
        let tick: (Double) -> Void, cancelled: (() -> Bool)?
        var lib = ShapeLibrary(), paints = PaintTable(), texts = Table()

        struct Frame {
            var ms: Int
            var entries: [(key: EntryKey, m: Affine, cm: Affine)]
            var text: Int
            var cam: [Double]
            var px: (Int, Int)
            var key: Int
        }

        init(reel: HouseReel, scene: Int, options: Options, tick: @escaping (Double) -> Void, cancelled: (() -> Bool)?) {
            self.reel = reel; i = scene; plan = reel.plans[scene]; self.options = options; self.tick = tick; self.cancelled = cancelled
        }

        /// Scene i at scene time t (with its lead), as `HouseReel.image` composes it.
        func snap(_ t: Double) -> Snap? {
            if t < plan.lead {
                let card = t < (plan.opening?.seconds ?? 0) ? plan.opening : plan.card
                guard let c = card, let f = try? HouseReel.render(plan, t: 0, recipes: reel.recipes, layoutOnly: true) else { return nil }
                let vb = f.viewBox
                return Snap(viewBox: vb, size: f.size, marks: [], text: SVGText.card(HouseText.cardLayout(view: vb, card: c), view: vb), card: true)
            }
            guard let f = try? reel.houseFrame(scene: i, t: t) else { return nil }
            var text = ""
            if !plan.balloons.isEmpty || !plan.captions.isEmpty {
                text = SVGText.text(HouseReel.textLayout(plan, at: max(0, t - plan.lead), view: f.viewBox), view: f.viewBox)
            }
            return Snap(viewBox: f.viewBox, size: f.size, marks: f.marks, text: text, card: false)
        }

        /// The frame at `ms`, its marks fitted to shapes. The key changes exactly when what is drawn, in which order,
        /// or the words change.
        func frame(_ ms: Int) -> Frame? {
            autoreleasepool {
                guard let s = snap(Double(ms) / 1000) else { return nil }
                let vb = s.viewBox
                let hsK = Double(min(s.size.width / vb.width, s.size.height / vb.height))
                var h = Hasher()
                let tid = s.text.isEmpty ? -1 : texts.id(s.text)
                h.combine(s.card); h.combine(tid)
                var entries: [(key: EntryKey, m: Affine, cm: Affine)] = []
                entries.reserveCapacity(s.marks.count)
                for m in s.marks {
                    let (sid, sm) = lib.place(PathData(m.path))
                    let pid = paints.id(m.paint)
                    var cid = -1, cm = Affine.identity
                    if let c = m.clip { let r = lib.place(PathData(c)); cid = r.id; cm = r.m }
                    let key = EntryKey(shape: Int32(sid), paint: Int32(pid), clip: Int32(cid), mirrored: sm.a * sm.d - sm.b * sm.c < 0)
                    h.combine(key)
                    entries.append((key, sm, cm))
                }
                return Frame(ms: ms, entries: entries, text: tid,
                             cam: [Double(vb.minX), Double(vb.minY), Double(vb.width), Double(vb.height), hsK > 0 ? 1 / hsK : 1],
                             px: (1280, Int((1280 * Double(s.size.height / s.size.width)).rounded())), key: h.finalize())
            }
        }

        // the scene's state as frames are recorded
        var tracks: [TrackState] = []
        var trackIndex: [TrackKey: Int] = [:]
        var orders: [[Int]] = [], orderIDs: [[Int]: Int] = [:]
        var orderRuns: [(Int, Int)] = [], textRuns: [(Int, Int)] = []
        var cams: [(Int, [Double])] = []
        var px: (Int, Int)? = nil
        var active: [Int] = []
        var sample = 0
        var tol = Double.infinity      // the finest seen so far, for the camera's own keyframes

        func record(_ f: Frame) {
            if px == nil { px = f.px }
            // the tolerance at this sample's camera: a close shot needs a finer one than a wide one
            let here = Double(options.tolerancePixels) * f.cam[2] / 1280
            tol = min(tol, here)
            cams.append((f.ms, f.cam))
            var seen: [EntryKey: Int32] = [:]
            var order: [Int] = []
            order.reserveCapacity(f.entries.count)
            for e in f.entries {
                let n = seen[e.key, default: 0]; seen[e.key] = n + 1
                let tk = TrackKey(entry: e.key, ordinal: n)
                let ti: Int
                if let x = trackIndex[tk] { ti = x } else {
                    let c = e.key.clip >= 0 ? Int(e.key.clip) : nil
                    tracks.append(TrackState(shape: Int(e.key.shape), paint: Int(e.key.paint), clip: c,
                                             radius: lib.shapes[Int(e.key.shape)].radius, clipRadius: c.map { lib.shapes[$0].radius } ?? 0))
                    ti = tracks.count - 1; trackIndex[tk] = ti
                }
                let tr = tracks[ti]
                if tr.lastSeen != sample - 1 { tr.flush() }        // back after a gap: a new run
                tr.push(f.ms, e.m, e.cm, tol: here)
                tr.lastSeen = sample
                order.append(ti)
            }
            for ti in active where tracks[ti].lastSeen != sample { tracks[ti].flush() }
            active = order
            let oid: Int
            if let x = orderIDs[order] { oid = x } else { orders.append(order); oid = orders.count - 1; orderIDs[order] = oid }
            if orderRuns.last?.1 != oid { orderRuns.append((f.ms, oid)) }
            if textRuns.last?.1 != f.text { textRuns.append((f.ms, f.text)) }
            sample += 1
        }

        /// The sample times of a scene, in whole milliseconds: `fps` a second, and the last just before its end.
        static func sampleTimes(duration dur: Double, fps: Double) -> [Int] {
            let endMs = max(0, Int((dur * 1000).rounded(.down)) - 1)
            var base: [Int] = []
            var k = 0
            while true {
                let ms = Int((Double(k) * 1000 / fps).rounded())
                if ms >= endMs { break }
                base.append(ms); k += 1
            }
            base.append(endMs)
            return base
        }

        /// One piece of the scene: the samples at `base`.
        func run(_ base: ArraySlice<Int>) throws -> SceneOut {
            let dur = max(1, reel.duration(scene: i))
            let endMs = base.last ?? 0
            var prev: Frame? = nil
            var lastTick = base.first ?? 0
            for (j, ms) in base.enumerated() {
                if j % 48 == 0 {
                    if cancelled?() == true { throw CancellationError() }
                    tick(Double(ms - lastTick) / 1000); lastTick = ms
                }
                guard let f = frame(ms) else { continue }
                if let p = prev, p.key != f.key, options.exactSteps {
                    // a step change between two samples: found to the millisecond, and both sides kept
                    var lo = p, hi = f
                    while hi.ms - lo.ms > 1 {
                        let mid = (lo.ms + hi.ms) / 2
                        guard let fm = frame(mid) else { break }
                        if fm.key == p.key { lo = fm } else { hi = fm }
                    }
                    if lo.ms != p.ms { record(lo) }
                    if hi.ms != f.ms { record(hi) }
                }
                record(f)
                prev = f
            }
            let isLast = endMs == SceneBaker.sampleTimes(duration: dur, fps: options.fps).last
            tick(Double(endMs - lastTick) / 1000 + (isLast ? max(0, dur - Double(endMs) / 1000) : 0))
            for t in tracks { t.flush() }
            // the camera: kept where a straight line would be off
            let camKeep = Self.reduce(cams.map(\.0)) { a, b, c, u in
                let x = self.cams[a].1, y = self.cams[c].1, m = self.cams[b].1
                for q in 0..<4 where abs(x[q] + (y[q] - x[q]) * u - m[q]) > self.tol { return false }
                return abs(x[4] + (y[4] - x[4]) * u - m[4]) <= 1e-4 * max(1, abs(m[4]))
            }
            let cam = camKeep.map { j in "\(cams[j].0)," + cams[j].1.enumerated().map { J.num($0.element, $0.offset == 4 ? 6 : 2) }.joined(separator: ",") }
                .joined(separator: ",")
            return SceneOut(id: plan.id, title: plan.title, dur: dur, px: px ?? (1280, 720), cam: cam, orders: orders,
                            orderRuns: orderRuns, textRuns: textRuns,
                            tracks: tracks.map { SceneOut.Track(shape: $0.shape, paint: $0.paint, clip: $0.clip, k: $0.k, ck: $0.ck) },
                            shapes: lib.shapes.map(\.d), paints: paints.list, texts: texts.list,
                            keyframes: tracks.reduce(0) { $0 + $1.kept }, samples: sample)
        }

        /// The indices kept from a run of samples: its ends and every sample a straight line between its kept
        /// neighbours can't stand in for.
        static func reduce(_ times: [Int], fits: (Int, Int, Int, Double) -> Bool) -> [Int] {
            guard times.count > 2 else { return Array(times.indices) }
            var keep = [0]
            var a = 0, c = 2
            while c < times.count {
                var ok = c - a < 400
                if ok {
                    for b in (a + 1)..<c {
                        let u = Double(times[b] - times[a]) / Double(max(1, times[c] - times[a]))
                        if !fits(a, b, c, u) { ok = false; break }
                    }
                }
                if ok { c += 1 } else { keep.append(c - 1); a = c - 1; c = a + 2 }
            }
            keep.append(times.count - 1)
            return keep
        }
    }

    // MARK: text over the frame, as SVG (HouseText.drawText and drawCard, the same layout)

    enum SVGText {
        static let paper = "#f6ecd6", plum = "#2a1633"

        static func d(_ p: CGPath) -> String {
            let q = PathData(p)
            var d = "", k = 0
            for op in q.ops {
                switch op {
                case 0: d += "M" + J.pts(q.xy, k, 1); k += 1
                case 1: d += "L" + J.pts(q.xy, k, 1); k += 1
                case 2: d += "Q" + J.pts(q.xy, k, 2); k += 2
                case 3: d += "C" + J.pts(q.xy, k, 3); k += 3
                default: d += "Z"
                }
            }
            return d
        }

        static func rect(_ r: CGRect) -> String {
            "x=\"\(J.num(Double(r.minX), 2))\" y=\"\(J.num(Double(r.minY), 2))\" width=\"\(J.num(Double(r.width), 2))\" height=\"\(J.num(Double(r.height), 2))\""
        }

        static func ellipse(_ r: CGRect) -> String {
            "cx=\"\(J.num(Double(r.midX), 2))\" cy=\"\(J.num(Double(r.midY), 2))\" rx=\"\(J.num(Double(r.width / 2), 2))\" ry=\"\(J.num(Double(r.height / 2), 2))\""
        }

        /// HouseText.drawLine: a line centred on `centreX` in a box from `top`, `lineHeight` tall.
        static func line(_ s: String, italic: Bool, size: CGFloat, centreX: CGFloat, top: CGFloat, lineHeight: CGFloat) -> String {
            let font = HouseText.font(italic ? .italic : .regular, size: size)
            let l = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]))
            var asc: CGFloat = 0, desc: CGFloat = 0
            let w = CGFloat(CTLineGetTypographicBounds(l, &asc, &desc, nil))
            let x = centreX - w / 2, y = top + (lineHeight - (asc + desc)) / 2 + asc
            return "<text x=\"\(J.num(Double(x), 2))\" y=\"\(J.num(Double(y), 2))\" font-size=\"\(J.num(Double(size), 3))\"\(italic ? " font-style=\"italic\"" : "")>\(J.xml(s))</text>"
        }

        static func text(_ lay: HouseText.Layout, view: CGRect) -> String {
            if lay.captions.isEmpty && lay.balloons.isEmpty { return "" }
            let M = HouseText.Metrics(view: view), L = M.letter
            var o = "<g class=\"tx\" stroke-width=\"\(J.num(Double(M.outline), 3))\">"
            for c in lay.captions {
                o += "<rect class=\"tpaper\" \(rect(c.rect))/>"
                o += "<path class=\"tline\" d=\"M\(J.num(Double(c.rect.minX), 2)) \(J.num(Double(c.rect.minY), 2))L\(J.num(Double(c.rect.maxX), 2)) \(J.num(Double(c.rect.minY), 2))\"/>"
                let pad = (c.rect.height - CGFloat(c.lines.count) * M.line) / 2
                for (i, s) in c.lines.enumerated() {
                    o += line(s, italic: c.spec.sound, size: L, centreX: c.rect.midX, top: c.rect.minY + pad + CGFloat(i) * M.line, lineHeight: M.line)
                }
            }
            for b in lay.balloons where b.spec.horns {
                o += "<g class=\"tring\" stroke-width=\"\(J.num(Double(3 * M.outline), 3))\"><path d=\"\(d(HouseText.balloonPath(b, letter: L)))\"/>"
                for r in b.rings { o += "<ellipse \(ellipse(r))/>" }
                o += "</g>"
            }
            for b in lay.balloons {
                if let t = HouseText.tailTriangle(b, letter: L) {
                    o += "<path class=\"tbody\" d=\"M\(J.pt(t[0]))L\(J.pt(t[1]))L\(J.pt(t[2]))Z\"/>"
                }
                for r in b.rings { o += "<ellipse class=\"tbody\" \(ellipse(r))/>" }
            }
            if lay.balloons.contains(where: \.spec.horns) {
                let clip = CGRect(x: view.minX, y: view.minY + HouseText.headerBand, width: view.width, height: view.height - HouseText.headerBand)
                o += "<clipPath id=\"hclip\"><rect \(rect(clip))/></clipPath><g class=\"thorn\" clip-path=\"url(#hclip)\">"
                for b in lay.balloons where b.spec.horns {
                    for h in HouseHorns.balloonHorns(b.rect, letter: L) { o += "<path d=\"\(d(h))\"/>" }
                }
                o += "</g>"
            }
            for b in lay.balloons {
                o += "<path class=\"tbody\" d=\"\(d(HouseText.balloonPath(b, letter: L, withTail: false)))\"/>"
                if let t = HouseText.tailTriangle(b, letter: L) {
                    let ow = M.outline
                    let patch: CGRect
                    switch b.attach {
                    case .bottom: patch = CGRect(x: t[0].x + ow, y: b.rect.maxY - ow, width: t[2].x - t[0].x - 2 * ow, height: 2 * ow)
                    case .left: patch = CGRect(x: b.rect.minX - ow, y: t[0].y + ow, width: 2 * ow, height: t[2].y - t[0].y - 2 * ow)
                    case .right: patch = CGRect(x: b.rect.maxX - ow, y: t[0].y + ow, width: 2 * ow, height: t[2].y - t[0].y - 2 * ow)
                    }
                    o += "<rect class=\"tpaper\" \(rect(patch.standardized))/>"
                }
            }
            for b in lay.balloons {
                for (i, s) in b.lines.enumerated() {
                    o += line(s, italic: false, size: L * b.scale, centreX: b.rect.midX, top: b.rect.minY + M.pad * b.scale + CGFloat(i) * M.line * b.scale, lineHeight: M.line * b.scale)
                }
            }
            return o + "</g>"
        }

        static func card(_ lay: HouseText.CardLayout, view: CGRect) -> String {
            var o = "<g class=\"tx\"><rect class=\"tpaper\" \(rect(view.insetBy(dx: -1, dy: -1)))/>"
            o += "<rect class=\"tborder\" stroke-width=\"\(J.num(Double(0.006 * view.width), 3))\" \(rect(lay.border))/>"
            for l in lay.lines { o += line(l.text, italic: false, size: l.size, centreX: l.rect.midX, top: l.rect.minY, lineHeight: l.rect.height) }
            return o + "</g>"
        }
    }

    // MARK: writing

    enum J {
        static func round(_ v: Double, _ places: Int) -> Double {
            let m = [1.0, 10, 100, 1000, 10_000, 100_000, 1_000_000][places]
            return (v * m).rounded() / m
        }
        static func num(_ v: Double, _ places: Int) -> String {
            guard v.isFinite else { return "0" }
            let r = round(v, places)
            if r == 0 { return "0" }
            if r == r.rounded(), abs(r) < 1e15 { return String(Int(r)) }
            var s = String(format: "%.\(places)f", r)
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
            return s
        }
        /// A number in SVG path data, where a leading zero can go.
        static func short(_ v: Double, _ places: Int) -> String {
            let s = num(v, places)
            if s.hasPrefix("0.") { return String(s.dropFirst()) }
            if s.hasPrefix("-0.") { return "-" + s.dropFirst(2) }
            return s
        }
        static func pt(_ p: CGPoint) -> String { num(Double(p.x), 2) + " " + num(Double(p.y), 2) }
        static func pts(_ xy: [Double], _ k: Int, _ n: Int) -> String {
            (k..<(k + n)).map { short(xy[2 * $0], 2) + " " + short(xy[2 * $0 + 1], 2) }.joined(separator: " ")
        }
        static func hex(_ c: HouseRGB) -> String { String(format: "#%02x%02x%02x", c.r, c.g, c.b) }
        static func str(_ s: String) -> String {
            var o = "\""
            for u in s.unicodeScalars {
                switch u {
                case "\"": o += "\\\""
                case "\\": o += "\\\\"
                case "\n": o += "\\n"
                case "\r": o += "\\r"
                case "\t": o += "\\t"
                default:
                    if u.value < 0x20 || u.value == 0x2028 || u.value == 0x2029 { o += String(format: "\\u%04x", u.value) } else { o.unicodeScalars.append(u) }
                }
            }
            return o + "\""
        }
        static func xml(_ s: String) -> String {
            s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
        }
        static func html(_ s: String) -> String { xml(s).replacingOccurrences(of: "\"", with: "&quot;") }
    }
}
