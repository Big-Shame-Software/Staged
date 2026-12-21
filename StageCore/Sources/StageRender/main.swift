import Foundation
import CoreGraphics
import StageCore

// StageRender: renders every scene of a staging file with NO host (the default hooks only). It is the parity
// check's other side: a host that renders the same scenes at the same times can compare its pictures with these.
// usage: StageRender <staging.json> <outdir> [--clock S] [--samples N] [--width W] [--t S]
let args = CommandLine.arguments
// --reference: the reference as Markdown (the guide's generated part). --check <file>: the problems and fallbacks of one reel.
if args.count == 2 && args[1] == "--reference" {
    print(StageReference.markdown(), terminator: "")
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
    FileHandle.standardError.write(Data("usage: StageRender <staging.json> <outdir> [--clock S] [--samples N] [--width W] [--t S] | StageRender --check <reel> | StageRender --reference | StageRender --cast-sheet <dir>\n".utf8))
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
