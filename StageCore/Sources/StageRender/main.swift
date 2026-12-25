import Foundation
import CoreGraphics
import StageCore

// StageRender: renders every scene of a staging file with NO host (the default hooks only). It is the parity
// check's other side: a host that renders the same scenes at the same times can compare its pictures with these.
// usage: StageRender <staging.json> <outdir> [--clock S] [--samples N] [--width W] [--t S]; the pack commands are below.
let args = CommandLine.arguments
// --reference: the reference as Markdown (the guide's generated part). --check <file>: the problems and fallbacks of one reel.
if args.count == 2 && args[1] == "--reference" {
    print(StageReference.markdown(), terminator: "")
    exit(0)
}
// Reel packs (FORMAT-2 §13, D-0043). `--check <pack>` runs the pack checks; `--root <folder>` names a pack store (there is
// no default: tests and scripts always name one) and, with `--check`, also checks for stock clashes against it.
func fail2(_ s: String) -> Never { FileHandle.standardError.write(Data("StageRender: \(s)\n".utf8)); exit(2) }
func rootArg(_ a: [String]) -> URL? {
    guard a.count == 2, a[0] == "--root", !a[1].isEmpty else { return nil }
    return URL(fileURLWithPath: a[1], isDirectory: true)
}
func openStore(_ root: URL) -> PackStore {
    do { return try PackStore(root: root) } catch { fail2("can't open the pack store at \(root.path): \(error)") }
}
/// A store that already exists: list and remove never make one where `--root` points by mistake.
func existingStore(_ root: URL) -> PackStore {
    guard PackStore.isStore(root) else { fail2("no pack store at \(root.path)") }
    return openStore(root)
}
func printProblems(_ problems: [String]) { for p in problems { print("problem: \(p)") } }
let packUsage = [
    "--pack-install": (5, "usage: StageRender --pack-install <pack> --root <folder>"),
    "--pack-remove": (5, "usage: StageRender --pack-remove <id> --root <folder>"),
    "--pack-list": (4, "usage: StageRender --pack-list --root <folder>"),
]
if args.count >= 2, let (count, usage) = packUsage[args[1]], args.count != count { fail2(usage) }
var isFolder: ObjCBool = false
if args.count >= 3 && args[1] == "--check" && FileManager.default.fileExists(atPath: args[2], isDirectory: &isFolder) && isFolder.boolValue {
    var installed: [String: String] = [:]
    if args.count > 3 {
        guard let root = rootArg(Array(args.dropFirst(3))) else { fail2("usage: StageRender --check <pack> [--root <folder>]") }
        // read only: the store's index, with nothing created, locked or cleared
        guard let stock = PackStore.installedStock(root: root) else { fail2("no pack store at \(root.path)") }
        installed = stock
    }
    let r = ReelPack.check(URL(fileURLWithPath: args[2], isDirectory: true), installedStock: installed)
    printProblems(r.problems)
    for n in r.notes { print("note: \(n)") }
    let stock = r.drawings.filter { $0.share == .stock }.count
    let about = r.info.map { "pack \($0.id) version \($0.version), \($0.lengths.count) length(s), " } ?? ""
    print(r.ok ? "ok: \(about)\(r.drawings.count) drawing(s) (\(stock) stock, \(r.drawings.count - stock) specific), no problems"
               : "not ok: \(r.problems.count) problem(s)")
    exit(r.ok ? 0 : 1)
}
if args.count == 5 && args[1] == "--pack-install" {
    guard let root = rootArg(Array(args.dropFirst(3))) else { fail2(packUsage["--pack-install"]!.1) }
    let store = openStore(root)
    do {
        switch try store.install(URL(fileURLWithPath: args[2], isDirectory: true)) {
        case .installed(let e): print("installed: \(e.id) version \(e.version)")
        case .updated(let e, let from): print("updated: \(e.id) from version \(from) to \(e.version)")
        case .alreadyInstalled(let e): print("already installed: \(e.id) version \(e.version)")
        }
        exit(0)
    } catch let r as PackStore.Refused {
        printProblems(r.problems)
        print("refused: \(r.problems.count) problem(s); nothing was installed")
        exit(1)
    } catch { fail2("install failed: \(error)") }
}
if args.count == 5 && args[1] == "--pack-remove" {
    guard let root = rootArg(Array(args.dropFirst(3))) else { fail2(packUsage["--pack-remove"]!.1) }
    do {
        // no saved reels yet (the reel maker comes later), so none are passed (D-0043)
        let r = try existingStore(root).remove(args[2])
        print("removed: \(args[2]); stock kept \(r.kept.count), dropped \(r.dropped.count)")
        for k in r.kept { print("  kept    \(k)") }
        for d in r.dropped { print("  dropped \(d)") }
        exit(0)
    } catch let r as PackStore.Refused {
        printProblems(r.problems)
        print("not removed")
        exit(1)
    } catch { fail2("remove failed: \(error)") }
}
if args.count == 4 && args[1] == "--pack-list" {
    guard let root = rootArg(Array(args.dropFirst(2))) else { fail2(packUsage["--pack-list"]!.1) }
    let store = existingStore(root)
    let packs = store.list()
    for e in packs {
        print("\(e.id)  version \(e.version)  \"\(e.title)\"  \(e.lengths.map(\.length).joined(separator: ", "))\(e.readInPlace ? "  (bundled)" : "")")
    }
    print("packs: \(packs.count), catalogue: \(store.catalogue().count) stock drawing(s)")
    exit(0)
}
if args.count == 3 && args[1] == "--check" {
    let c = StageReference.check(args[2])
    for p in c.problems { print("problem: \(p)") }
    for f in c.fallbacks { print(f) }
    for n in c.notes { print(n) }
    print(c.problems.isEmpty ? "ok: \(c.scenes) scene(s), no problems, \(c.fallbacks.count) fallback(s)"
                             : "not ok: \(c.problems.count) problem(s), \(c.fallbacks.count) fallback(s)")
    exit(c.problems.isEmpty ? 0 : 1)
}
// --export-html <reel or pack> [--length L] -o <file>: the reel as one self-contained web page (HT1). A pack gives all
// its lengths, or the one named.
if args.count >= 2 && args[1] == "--export-html" {
    var a = Array(args.dropFirst(2))
    var length: String? = nil, out: String? = nil, fps: Double? = nil, workers: String? = nil
    func take(_ flag: String) -> String? {
        guard let k = a.firstIndex(of: flag), a.count > k + 1 else { return nil }
        let v = a[k + 1]; a.removeSubrange(k...(k + 1)); return v
    }
    length = take("--length"); out = take("-o"); fps = take("--fps").flatMap(Double.init); workers = take("--workers")
    guard a.count == 1, let o = out else { fail2("usage: StageRender --export-html <reel or pack> [--length L] -o <file>") }
    let source: ReelExport.Source
    do { source = try ReelExport.source(URL(fileURLWithPath: a[0]), length: length) }
    catch let r as ReelExport.Refused { print("refused: \(r.message)"); exit(1) }
    catch { fail2("export failed: \(error)") }
    var opts = ReelExport.Options()
    if let f = fps { guard f.isFinite, f >= 1, f <= 120 else { fail2("--fps needs a number from 1 to 120") }; opts.fps = f }
    if let w = workers.flatMap(Int.init), w >= 1, w <= 16 { opts.workers = w }
    do {
        let start = Date()
        let s = try ReelExport.write(source, to: URL(fileURLWithPath: o), options: opts)
        print("wrote \(o): \(s.pageBytes) bytes (data \(s.dataBytes), gzip \(s.gzipBytes)); \(s.scenes) scene(s), \(String(format: "%.1f", s.seconds)) s; \(s.shapes) shapes, \(s.paints) paints, \(s.texts) texts, \(s.tracks) tracks, \(s.keyframes) keyframes from \(s.samples) samples; \(String(format: "%.1f", Date().timeIntervalSince(start))) s to bake with \(opts.workers) worker(s)")
        exit(0)
    } catch let r as ReelExport.Refused { print("refused: \(r.message)"); exit(1)
    } catch { fail2("export failed: \((error as? StageError)?.message ?? "\(error)")") }
}
// --export-video <reel or pack> [--length L] [--height 720|1080] [--workers N] [-o file]: one length as a silent .mp4
// (VX1a). A pack gives the length named, else its trailer, else its first. For tests and clips: --from S and --limit S
// (seconds of the reel), --fps N, --watchdog S, --hashes <file> (each frame's picture hash, one a line).
if args.count >= 2 && args[1] == "--export-video" {
    var a = Array(args.dropFirst(2))
    func take(_ flag: String) -> String? {
        guard let k = a.firstIndex(of: flag), a.count > k + 1 else { return nil }
        let v = a[k + 1]; a.removeSubrange(k...(k + 1)); return v
    }
    let usage = "usage: StageRender --export-video <reel or pack> [--length L] [--height 720|1080] [--workers N] [-o file] [--from S] [--limit S] [--fps N] [--watchdog S] [--hashes file]"
    let length = take("--length"), out = take("-o"), hashes = take("--hashes")
    var opts = VideoExport.Options()
    if let h = take("--height") { guard let v = Int(h), let s = VideoExport.Size(rawValue: v) else { fail2("--height is 720 or 1080") }; opts.size = s }
    if let w = take("--workers") { guard let v = Int(w), (1...16).contains(v) else { fail2("--workers needs a whole number from 1 to 16") }; opts.workers = v }
    if let f = take("--fps") { guard let v = Int(f), (1...60).contains(v) else { fail2("--fps needs a whole number from 1 to 60") }; opts.fps = v }
    if let s = take("--from") { guard let v = Double(s), v.isFinite, v >= 0 else { fail2("--from needs seconds, 0 or more") }; opts.from = v }
    if let s = take("--limit") { guard let v = Double(s), v.isFinite, v > 0 else { fail2("--limit needs seconds, more than 0") }; opts.limit = v }
    if let s = take("--watchdog") { guard let v = Double(s), v.isFinite, v >= 1 else { fail2("--watchdog needs seconds, 1 or more") }; opts.watchdogSeconds = v }
    opts.hashes = hashes != nil
    guard a.count == 1 else { fail2(usage) }
    let source: ReelExport.Source
    do { source = try VideoExport.source(URL(fileURLWithPath: a[0]), length: length) }
    catch let r as ReelExport.Refused { print("refused: \(r.message)"); exit(1) }
    catch { fail2("export failed: \((error as? StageError)?.message ?? "\(error)")") }
    let name = (source.title.isEmpty ? "Reel" : source.title).components(separatedBy: CharacterSet(charactersIn: "/:\\")).joined(separator: " ")
    let o = out ?? "\(name) \(source.lengths[0].name) \(opts.size.rawValue)p.mp4"
    do {
        let start = Date()
        let s = try VideoExport.write(source, to: URL(fileURLWithPath: o), options: opts)
        if let hp = hashes {
            let lines = s.hashes.enumerated().map { String(format: "%06d %016llx", $0.offset, $0.element) }
            try (lines.joined(separator: "\n") + "\n").write(toFile: hp, atomically: true, encoding: .utf8)
        }
        print(String(format: "wrote %@: %d bytes; %dx%d H.264 at %d fps, %d frames, %.1f s, no sound; %@; %d worker(s); %.1f s to make",
                     o, s.bytes, s.width, s.height, s.fps, s.frames, s.seconds, source.lengths[0].name, opts.workers, Date().timeIntervalSince(start)))
        exit(0)
    } catch let r as ReelExport.Refused { print("refused: \(r.message)"); exit(1)
    } catch is CancellationError { fail2("export cancelled")
    } catch { fail2("export failed: \((error as? StageError)?.message ?? "\(error)")") }
}
// --cast-sheet <dir>: the cast trait study images, drawn by StageCore (cast plan, Phase 2)
if args.count == 3 && args[1] == "--cast-sheet" {
    try FileManager.default.createDirectory(atPath: args[2], withIntermediateDirectories: true)
    CastSheet.write(to: args[2])
    print("wrote the cast sheets to \(args[2])")
    exit(0)
}
// --clock S (optional, after the two paths): the reel clock for every still, in seconds. By default each still is drawn at
// its scene's place on the reel clock, the way the player draws it (the reel's moon sits where it would at that time).
var rest = Array(args.dropFirst())
var clockOverride: Double? = nil
if let k = rest.firstIndex(of: "--clock") {
    guard rest.count > k + 1, let v = Double(rest[k + 1]) else {
        FileHandle.standardError.write(Data("StageRender: --clock needs a number of seconds\n".utf8))
        exit(2)
    }
    clockOverride = v
    rest.removeSubrange(k...(k + 1))
}
// --samples N (optional): N stills per scene instead of one, at 0 and evenly through the scene to just before its end,
// each at its own place on the reel clock. Files are <scene>@<k>.png. The parity check compares these before and after.
var samples = 0
if let k = rest.firstIndex(of: "--samples") {
    guard rest.count > k + 1, let v = Int(rest[k + 1]), v >= 2, v <= 200 else {
        FileHandle.standardError.write(Data("StageRender: --samples needs a whole number from 2 to 200\n".utf8))
        exit(2)
    }
    samples = v
    rest.removeSubrange(k...(k + 1))
}
// --width W (optional): each still of a house reel W pixels wide, at the frame's own aspect (D-0039). By default the
// player's width. Only house reels have a width to set.
var width: CGFloat? = nil
if let k = rest.firstIndex(of: "--width") {
    guard rest.count > k + 1, let v = Int(rest[k + 1]), v >= 1, v <= 8192 else {
        FileHandle.standardError.write(Data("StageRender: --width needs a whole number from 1 to 8192\n".utf8))
        exit(2)
    }
    width = CGFloat(v)
    rest.removeSubrange(k...(k + 1))
}
// --t S (optional): every still at scene time S, in seconds, instead of the middle of its scene (D-0039).
var tOverride: Double? = nil
if let k = rest.firstIndex(of: "--t") {
    guard rest.count > k + 1, let v = Double(rest[k + 1]), v.isFinite, v >= 0 else {
        FileHandle.standardError.write(Data("StageRender: --t needs a number of seconds, 0 or more\n".utf8))
        exit(2)
    }
    tOverride = v
    rest.removeSubrange(k...(k + 1))
}
if tOverride != nil && samples > 0 {
    FileHandle.standardError.write(Data("StageRender: --t and --samples can't be used together\n".utf8))
    exit(2)
}
guard rest.count == 2 else {
    FileHandle.standardError.write(Data("usage: StageRender <staging.json> <outdir> [--clock S] [--samples N] [--width W] [--t S] | StageRender --check <reel> | StageRender --check <pack> [--root <folder>] | StageRender --pack-install <pack> --root <folder> | StageRender --pack-remove <id> --root <folder> | StageRender --pack-list --root <folder> | StageRender --reference | StageRender --cast-sheet <dir>\n".utf8))
    exit(2)
}
if width != nil && !HouseReel.peekIsHouseReel(rest[0]) {
    FileHandle.standardError.write(Data("StageRender: --width works only on a house reel\n".utf8))
    exit(2)
}
do {
    let ids = try StageRunner.open(rest[0])
    try FileManager.default.createDirectory(atPath: rest[1], withIntermediateDirectories: true)
    var fails = 0
    for (i, id) in ids.enumerated() where samples > 0 {
        let d = StageRunner.duration(sceneIndex: i)
        for k in 0..<samples {
            let t = k == samples - 1 ? max(0, d - 0.01) : d * Double(k) / Double(samples - 1)
            let clock = clockOverride ?? StageRunner.reelTime(sceneIndex: i, localT: t)
            if let img = StageRunner.image(sceneIndex: i, t: t, clock: clock, width: width) {
                writePNG(img, to: rest[1] + "/" + id + "@" + String(k) + ".png")
            } else {
                print("FAIL \(id) t=\(t)")
                fails += 1
            }
        }
        print("ok   \(id)  \(samples) stills")
    }
    for (i, id) in ids.enumerated() where samples == 0 {
        // a fixed time per scene: --t if given, else the middle of the scene's own time, at least half a second
        let t = tOverride ?? max(0.5, StageRunner.duration(sceneIndex: i) / 2)
        let clock = clockOverride ?? StageRunner.reelTime(sceneIndex: i, localT: t)
        if let img = StageRunner.image(sceneIndex: i, t: t, clock: clock, width: width) {
            writePNG(img, to: rest[1] + "/" + id + ".png")
            print("ok   \(id)  t=\(t)  clock=\(clock)")
        } else {
            print("FAIL \(id)")
            fails += 1
        }
    }
    print("scenes: \(ids.count), failed: \(fails)")
    exit(fails == 0 ? 0 : 1)
} catch {
    FileHandle.standardError.write(Data("StageRender: \(error)\n".utf8))
    exit(2)
}
