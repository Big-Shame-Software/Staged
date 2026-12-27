// ReleaseCheck: readers for scripts/release-checks.sh (AC1, D-0081; AC3, D-0082). Each verb reads a log or file the
// runner made and prints one verdict line; it opens no window and touches no settings.
//   ReleaseCheck probe <log>
//       the Debug app's --end-probe log: did the reel play to its end and stop there?
//   ReleaseCheck step <log> <reel> --catalogue <dir> (--on | --off)
//       the driver's step-through log (check 9): with the mode on, a stop at every hold StageCore plans for the reel,
//       each moved on by the key or the click it was given; off, no stops; both play to the end
//   ReleaseCheck marked <reel> --catalogue <dir>
//       prints the reel time of the middle of each line marked with horns, as the player shows it (check 2's still)
//   ReleaseCheck reel-time <reel> --catalogue <dir> <scene> <seconds>
//       prints the reel time that many seconds into scene <scene> (from 1)
//   ReleaseCheck compare <reel> --catalogue <dir> <reel time> <shot.png> <still.png> --max-mean M --max-over32 P
//       the picture in a player-window shot against the still drawn at that time, inside the border (check 15)
//   ReleaseCheck catalogue <log> <catalogue.json> [--counts] [--select <id>] [--search <words> [--only-matching]]...
//                [--names <id,id,...>]
//       the driver's Catalogue log (checks 5 and 14) against the bundled catalogue's own list
//   ReleaseCheck get-more <log> <packs.json> <id> --lengths N
//       the driver's Get More Reels log (check 12) against the list it was given, read here on its own: the row's size
//       and N lengths, Download through to Installed, the app's "installed <id> version V" line, the pack on the shelf
//   ReleaseCheck find <reel> --catalogue <dir> <words>
//       prints "<first> <last>": the first stretch of reel time, to a tenth of a second, where a card, balloon or caption
//       up holds those words (checks 12 and 13); exit 1 if they are never up
//   ReleaseCheck video <file.mp4> <reel> --catalogue <dir> --stills <dir> --width W --height H --fps N --rms-min A
//                --rms-max B --max-mean M --max-over32 P [--bar-inset K] [--still-at S]
//       an exported video against its reel (check 10, AC4; Exports.swift)
//   ReleaseCheck web <page.html> <reel> <pack> --catalogue <dir> [--require notice|chapters]... [--break card|chapter|speed|about]
//                [--shot <png>]
//       an exported web page, run by WebKit off the screen (check 11, AC4; Exports.swift)
//   ReleaseCheck release-ui <Staged.app> <reel> --home <dir> --shots <dir> [--app-log <file>] [--break about|panel|speed|step|grant]
//       the Release build's real menus through Accessibility (AC6, ReleaseUI.swift): About, Export Video's save panel
//       (cancelled), Reading Speed's tick, Step Through Words; exit 3 ("not run") without the Accessibility grant
// Exit 0 on a pass, 1 on a fail, 2 on a usage error.
import Foundation
import CoreGraphics
import ImageIO
import StageCore

let args = CommandLine.arguments
func usage() -> Never {
    FileHandle.standardError.write(Data("usage: ReleaseCheck probe|step|marked|reel-time|compare|catalogue|get-more|find|video|web|release-ui … (see the source)\n".utf8)); exit(2)
}
func verdict(_ name: String, _ problems: [String], pass: String) -> Never {
    if problems.isEmpty { print("\(name): PASS: \(pass)"); exit(0) }
    print("\(name): FAIL: " + problems.joined(separator: "; ")); exit(1)
}
func read(_ path: String, _ name: String) -> String {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { print("\(name): FAIL: cannot read \(path)"); exit(1) }
    return text
}
/// The value after a flag, and the arguments without the flag and its value.
func take(_ flag: String, _ a: inout [String]) -> String? {
    guard let i = a.firstIndex(of: flag), a.count > i + 1 else { return nil }
    let v = a[i + 1]; a.removeSubrange(i...(i + 1)); return v
}
/// Opens a reel as the app does: drawings from the app's own catalogue, as `HouseReel.macCatalogues` gives the player.
func openReel(_ path: String, catalogue: String?) {
    if let c = catalogue { HouseReel.catalogues = [URL(fileURLWithPath: c, isDirectory: true)] }
    do { _ = try StageRunner.open(path) } catch { print("open: FAIL: \(path): \(error)"); exit(1) }
}
func f3(_ x: Double) -> String { String(format: "%.3f", x) }
/// The `check:` lines of a driver log, without the time in front.
func checkLines(_ text: String) -> [String] {
    text.split(whereSeparator: \.isNewline).compactMap { l in
        l.range(of: " check: ").map { String(l[$0.upperBound...]) }
    }
}
/// `key=value` fields of a line, where a value runs to the next ` key=` (the last one to the end of the line).
func fields(_ line: String, _ keys: [String]) -> [String: String] {
    var out: [String: String] = [:]
    for (i, k) in keys.enumerated() {
        guard let a = line.range(of: " \(k)=") ?? (line.hasPrefix("\(k)=") ? line.range(of: "\(k)=") : nil) else { continue }
        var end = line.endIndex
        for n in keys[(i + 1)...] { if let b = line.range(of: " \(n)=", range: a.upperBound..<line.endIndex) { end = min(end, b.lowerBound) } }
        out[k] = String(line[a.upperBound..<end])
    }
    return out
}

guard args.count >= 3 else { usage() }
var rest = Array(args.dropFirst(2))

switch args[1] {
case "probe":
    guard rest.count == 1 else { usage() }
    let log = EndProbeLog(read(rest[0], "probe"))
    let problems = log.endProblems
    if problems.isEmpty, let end = log.endedAt {
        print("probe: PASS: played, stopped at \(String(format: "%.2f", end)) s of \(String(format: "%.2f", log.samples.last!.total)) s; \(log.samples.count) samples\(log.controlsRead ? "; Play button and scrub bar agree" : "; the Play button and scrub bar were not readable, so not checked")")
        exit(0)
    }
    print("probe: FAIL: " + problems.joined(separator: "; "))
    exit(1)

case "step":
    let catalogue = take("--catalogue", &rest)
    let on = rest.contains("--on"), off = rest.contains("--off")
    rest.removeAll { $0 == "--on" || $0 == "--off" }
    guard rest.count == 2, on != off else { usage() }
    let text = read(rest[0], "step")
    openReel(rest[1], catalogue: catalogue)
    let holds = StageRunner.stepHolds(speed: .standard)
    let tl = StageRunner.timeline(speed: .standard)
    let lines = checkLines(text)
    var problems = lines.filter { $0.hasPrefix("FAIL ") }.map { "the driver: " + $0.dropFirst(5) }
    guard let head = lines.first(where: { $0.hasPrefix("step-through ") }) else { verdict("step", problems + ["no step-through line"], pass: "") }
    if !head.hasPrefix("step-through \(on ? "on" : "off") ") { problems.append("the mode was not \(on ? "on" : "off"): \(head)") }
    // "stop <k> at <time> hold=<bool> words=<n> cue=<bool>"
    let stops = lines.filter { $0.hasPrefix("stop ") }.map { l -> [String: String] in
        var f = fields(l, ["hold", "words", "cue"])
        let w = l.split(separator: " ")
        if w.count > 3, w[2] == "at" { f["at"] = String(w[3]) }
        return f
    }
    let presses = lines.filter { $0.hasPrefix("press ") && !$0.hasSuffix("(play)") }
    let keys = presses.filter { $0.contains(" key") }.count, clicks = presses.filter { $0.contains(" click") }.count
    // the player's own log says where each press came from: the key monitor's "key:" and the picture's "click:"
    let movedByKey = text.components(separatedBy: " key: next words from ").count - 1
    let movedByClick = text.components(separatedBy: " click: next words from ").count - 1
    let end = lines.first { $0.hasPrefix("end at ") }
    if end == nil { problems.append("it did not play to the end") }
    if let end, let at = end.split(separator: " ").dropFirst(2).first.flatMap({ Double($0) }), abs(at - tl.total) > 0.05 {
        problems.append("it ended at \(f3(at)) s, but the reel is \(f3(tl.total)) s")
    }
    let items = (0..<tl.count).map { StageRunner.wordClock(sceneIndex: $0).items.count }.reduce(0, +)
    if on {
        if stops.count != holds.times.count { problems.append("\(stops.count) stops, but StageCore plans \(holds.times.count) holds") }
        for (k, s) in stops.enumerated() {
            let at = s["at"].flatMap(Double.init) ?? -1
            if s["hold"] != "true" { problems.append("stop \(k + 1) at \(f3(at)) is not on a hold") }
            if s["words"] == "0" { problems.append("stop \(k + 1) at \(f3(at)) has no words up") }
            if k < holds.times.count, abs(holds.times[k] - at) > 0.01 { problems.append("stop \(k + 1) at \(f3(at)), StageCore's hold \(k + 1) is at \(f3(holds.times[k]))") }
        }
        if keys == 0 || clicks == 0 { problems.append("the presses were \(keys) by key and \(clicks) by the picture's click; both are needed") }
        if movedByKey != keys { problems.append("\(keys) Space presses, but the key monitor moved on \(movedByKey) times") }
        if movedByClick != clicks { problems.append("\(clicks) clicks, but the picture's click moved on \(movedByClick) times") }
    } else {
        if !stops.isEmpty { problems.append("\(stops.count) stops with the mode off") }
    }
    let shared = items - holds.times.count
    verdict("step", problems, pass: on
        ? "\(stops.count) stops, one at each of StageCore's \(holds.times.count) holds (\(items) cards, balloons and captions\(shared > 0 ? "; \(shared) share a hold with another" : "")); moved on \(movedByKey) times by Space through the key monitor and \(movedByClick) by the picture's click handler; ended at \(f3(tl.total)) s"
        : "no stops with the mode off; played to the end at \(f3(tl.total)) s")

case "marked":
    let catalogue = take("--catalogue", &rest)
    guard rest.count == 1 else { usage() }
    // the marked lines' words, from the reel itself
    guard let data = FileManager.default.contents(atPath: rest[0]),
          let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
          let scenes = top["scenes"] as? [[String: Any]] else { print("marked: FAIL: cannot read \(rest[0])"); exit(1) }
    let marked = scenes.flatMap { ($0["actions"] as? [[String: Any]]) ?? [] }
        .filter { ($0["mark"] as? String) == "horns" }.compactMap { $0["text"] as? String }
    openReel(rest[0], catalogue: catalogue)
    let tl = StageRunner.timeline(speed: .standard)
    var found = 0
    for text in marked {
        // where the player shows those words, to a tenth of a second
        var t = 0.0, first: Double? = nil, last: Double? = nil
        while t < tl.total {
            if StageRunner.words(atReelTime: t, speed: .standard).contains(text) { if first == nil { first = t }; last = t }
            else if first != nil { break }
            t += 0.1
        }
        if let a = first, let b = last { print(f3((a + b) / 2)); found += 1 }
        else { FileHandle.standardError.write(Data("marked: a marked line is never shown\n".utf8)) }
    }
    exit(found > 0 && found == marked.count ? 0 : 1)

case "reel-time":
    let catalogue = take("--catalogue", &rest)
    guard rest.count == 3, let scene = Int(rest[1]), let s = Double(rest[2]) else { usage() }
    openReel(rest[0], catalogue: catalogue)
    let tl = StageRunner.timeline(speed: .standard)
    guard scene >= 1, scene <= tl.count, s >= 0, s < tl.durations[scene - 1] else { print("reel-time: FAIL: no such moment"); exit(1) }
    print(f3(tl.start(of: scene - 1) + s))

case "compare":
    let catalogue = take("--catalogue", &rest)
    guard let maxMean = take("--max-mean", &rest).flatMap(Double.init), let maxOver = take("--max-over32", &rest).flatMap(Double.init),
          rest.count == 4, let at = Double(rest[1]) else { usage() }
    openReel(rest[0], catalogue: catalogue)
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: rest[2]) as CFURL, nil),
          let shot = CGImageSourceCreateImageAtIndex(src, 0, nil) else { print("compare: FAIL: cannot read the shot \(rest[2])"); exit(1) }
    var kept: CGImage? = nil
    let c = WindowShot.compare(shot: shot) { w, _ in
        // drawn as the player draws it at that width: the scene playing there, its own time, the reel clock
        let tl = StageRunner.timeline()
        let i = tl.index(at: at)
        kept = StageRunner.image(sceneIndex: i, t: tl.localTime(at: at), clock: at, width: CGFloat(w))
        return kept
    }
    if let kept, let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: rest[3]) as CFURL, "public.png" as CFString, 1, nil) {
        CGImageDestinationAddImage(dst, kept, nil); CGImageDestinationFinalize(dst)
    }
    guard let c else { verdict("compare", ["no picture found in the shot (no black border)"], pass: "") }
    let numbers = "picture \(Int(c.picture.width))x\(Int(c.picture.height)) at \(Int(c.picture.minX)),\(Int(c.picture.minY)); mean \(String(format: "%.2f", c.mean)) (at most \(maxMean)), over32 \(String(format: "%.3f", 100 * c.over32))% (at most \(maxOver)%)"
    var problems: [String] = []
    if c.mean > maxMean || 100 * c.over32 > maxOver { problems.append(numbers) }
    verdict("compare", problems, pass: numbers)

case "catalogue":
    let logPath = rest.removeFirst()
    guard !rest.isEmpty else { usage() }
    let manifestPath = rest.removeFirst()
    let lines = checkLines(read(logPath, "catalogue"))
    var problems = lines.filter { $0.hasPrefix("FAIL ") }.map { "the driver: " + $0.dropFirst(5) }
    // the bundled catalogue's own list: the stock production's drawings, by source
    guard let data = FileManager.default.contents(atPath: manifestPath),
          let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
          let prods = top["productions"] as? [[String: Any]],
          let stock = prods.first(where: { ($0["id"] as? String) == "stock" })?["drawings"] as? [[String: Any]] else {
        print("catalogue: FAIL: cannot read \(manifestPath)"); exit(1)
    }
    var manifest: [String: (name: String, source: String, kind: String?, size: String?)] = [:]
    for d in stock {
        guard let rel = d["recipe"] as? String, rel.hasPrefix("recipes/"), rel.hasSuffix(".json"), let name = d["name"] as? String else { continue }
        let id = String(rel.dropFirst("recipes/".count).dropLast(".json".count))
        let parts = id.split(separator: "/")
        let source = (d["source"] as? String) ?? (parts.count == 3 ? String(parts[1]) : "")
        var size: String? = nil
        if let s = d["size"] as? [String: Any], let w = s["w"] as? Double, let h = s["h"] as? Double {
            size = "\(Int(w.rounded())) × \(Int(h.rounded())) house units"
        }
        manifest[id] = (name, source, d["kind"] as? String, size)
    }
    // the window's groups and drawings, from the driver
    var groups: [String: Int] = [:], drawings: [String: [String]] = [:]   // group → count; group → drawing ids
    for l in lines {
        let w = l.split(separator: " ", maxSplits: 3).map(String.init)
        if w.first == "group", w.count >= 3, let n = Int(w[2].replacingOccurrences(of: "count=", with: "")) { groups[w[1]] = n }
        if w.first == "drawing", w.count >= 3 { drawings[w[1], default: []].append(w[2]) }
    }
    if groups.isEmpty { problems.append("the driver logged no groups") }
    var passed: [String] = []
    if rest.contains("--counts") {
        rest.removeAll { $0 == "--counts" }
        let bySource = Dictionary(grouping: manifest.keys, by: { manifest[$0]!.source }).mapValues(\.count)
        for (s, n) in bySource.sorted(by: { $0.key < $1.key }) {
            let shown = groups["stock:\(s)"]
            if shown != n { problems.append("House stock \(s): the window shows \(shown.map(String.init) ?? "no group"), the catalogue lists \(n)") }
            let ids = Set(drawings["stock:\(s)"] ?? []), want = Set(manifest.keys.filter { manifest[$0]!.source == s })
            if ids != want, shown == n { problems.append("House stock \(s): \(ids.subtracting(want).count) drawings not in the catalogue, \(want.subtracting(ids).count) missing") }
        }
        for g in groups.keys where g.hasPrefix("stock:") && bySource[String(g.dropFirst(6))] == nil { problems.append("the window has a stock group \(g) the catalogue doesn't list") }
        passed.append("House stock " + bySource.sorted(by: { $0.key < $1.key }).map { "\($0.key) \($0.value)" }.joined(separator: ", ") + " as the catalogue lists")
    }
    if let id = take("--select", &rest) {
        if let s = lines.first(where: { $0.hasPrefix("selected ") }) {
            let f = fields(s, ["id", "kind", "size", "group", "shown"])
            let m = manifest[id]
            if f["id"] != id { problems.append("the inspector shows \(f["id"] ?? "no ID"), not \(id)") }
            if f["shown"] != "true" { problems.append("the chosen drawing is not in the grid") }
            if let k = m?.kind, !(f["kind"] ?? "").contains(k) { problems.append("the inspector's kind \"\(f["kind"] ?? "")\" doesn't say \(k)") }
            if (f["kind"] ?? "").isEmpty { problems.append("the inspector shows no kind") }
            if let sz = m?.size, f["size"] != sz { problems.append("the inspector's size \"\(f["size"] ?? "-")\", the catalogue's \"\(sz)\"") }
            if m == nil { problems.append("\(id) is not in the catalogue") }
            passed.append("chosen \(id): ID, kind \"\(f["kind"] ?? "")\" and size \"\(f["size"] ?? "")\"")
        } else { problems.append("no drawing was chosen") }
    }
    if let raw = take("--names", &rest) {
        let all = Set(drawings.values.joined())
        let missing = raw.split(separator: ",").map(String.init).filter { id in
            let parts = id.split(separator: "/")
            return !(parts.count == 3 && (drawings["stock:\(parts[1])"] ?? []).contains(id)) || !all.contains(id)
        }
        if !missing.isEmpty { problems.append("not in their House stock group: " + missing.joined(separator: ", ")) }
        passed.append("\(raw.split(separator: ",").count) named drawings in their groups")
    }
    let onlyMatching = rest.contains("--only-matching")
    rest.removeAll { $0 == "--only-matching" }
    while let q = take("--search", &rest) {
        let found = lines.filter { $0.hasPrefix("found \"\(q)\" ") }.map { String($0.dropFirst("found \"\(q)\" ".count)) }
        if found.isEmpty { problems.append("the search \"\(q)\" found nothing") }
        if onlyMatching {
            let words = q.lowercased()
            // "<group> <drawing id> name=<name>": the drawing's ID or its name must hold the words
            let wrong = found.filter { f in
                let w = f.split(separator: " ", maxSplits: 2).map(String.init)
                guard w.count == 3 else { return true }
                let id = w[1].lowercased(), name = w[2].dropFirst("name=".count).lowercased()
                return !(id.contains(words) || id.replacingOccurrences(of: "-", with: " ").contains(words) || name.contains(words))
            }
            if !wrong.isEmpty { problems.append("the search \"\(q)\" also found: " + wrong.prefix(4).joined(separator: "; ")) }
        }
        passed.append("\"\(q)\" finds \(found.count)")
    }
    guard rest.isEmpty else { usage() }
    verdict("catalogue", problems, pass: passed.joined(separator: "; "))

case "get-more":
    guard let lengths = take("--lengths", &rest).flatMap(Int.init), rest.count == 3 else { usage() }
    let text = read(rest[0], "get-more"), id = rest[2]
    let lines = checkLines(text)
    var problems = lines.filter { $0.hasPrefix("FAIL ") }.map { "the driver: " + $0.dropFirst(5) }
    // the list, read here on its own
    guard let data = FileManager.default.contents(atPath: rest[1]),
          let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
          let packs = top["packs"] as? [[String: Any]],
          let entry = packs.first(where: { ($0["id"] as? String) == id }),
          let size = entry["size"] as? Int, let version = entry["version"] as? Int,
          let listed = entry["lengths"] as? [[String: Any]] else { print("get-more: FAIL: no entry \(id) in \(rest[1])"); exit(1) }
    let sizeText = ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    let names = listed.compactMap { $0["length"] as? String }
    if names.count != lengths { problems.append("the list gives \(names.count) lengths, the check wants \(lengths)") }
    // "row <id> version=V size=S offer=O details=<size> · <Length> <n> min · …"
    var details = ""
    if let row = lines.first(where: { $0.hasPrefix("row \(id) version=") }) {
        let f = fields(row, ["version", "size", "offer", "details"])
        details = f["details"] ?? ""
        if f["size"] != String(size) { problems.append("the row's size is \(f["size"] ?? "-"), the list's \(size)") }
        if f["version"] != String(version) { problems.append("the row's version is \(f["version"] ?? "-"), the list's \(version)") }
        if f["offer"] != "download" { problems.append("the row offers \(f["offer"] ?? "-"), not Download") }
        let parts = details.components(separatedBy: " · ")
        if parts.first != sizeText { problems.append("the row says \"\(parts.first ?? "")\", the list's size is \(sizeText)") }
        // each length as the list gives it: its name, and its seconds as the row rounds them (under a minute in
        // seconds, else whole minutes)
        let want = listed.compactMap { l -> String? in
            guard let n = l["length"] as? String, let sec = (l["seconds"] as? NSNumber)?.doubleValue else { return nil }
            return "\(n.capitalized) " + (sec < 60 ? "\(Int(sec.rounded())) s" : "\(Int((sec / 60).rounded())) min")
        }
        let shown = Array(parts.dropFirst())
        if shown != want || shown.count != lengths {
            problems.append("the row shows the lengths \(shown.joined(separator: ", ")), the list \(want.joined(separator: ", "))")
        }
    } else { problems.append("no row \(id)") }
    // Download, then the states it went through, to Installed
    let states = lines.filter { $0.hasPrefix("state \(id) ") }.map { String($0.dropFirst("state \(id) ".count)) }
    if !lines.contains("press Download \(id)") { problems.append("Download was not pressed") }
    if !(states.first ?? "").hasPrefix("downloading ") { problems.append("the row did not start by downloading (\(states.first ?? "no state"))") }
    if states.last != "idle offer=installed-\(version)" { problems.append("the row ended \"\(states.last ?? "-")\", not Installed at version \(version)") }
    if !lines.contains("row \(id) installed version=\(version) label=Installed") { problems.append("the row never said Installed") }
    let installedLine = " packs: installed \(id) version \(version)"
    if !text.contains(installedLine + "\n") && !text.hasSuffix(installedLine) { problems.append("the log has no \"packs: installed \(id) version \(version)\"") }
    if !lines.contains(where: { $0.hasPrefix("shelf pack:\(id) kind=added ") }) { problems.append("pack:\(id) is not on the shelf under Added") }
    // the states in order, as "downloading", "installing", "Download" (idle offering Download) and "Installed"
    let path = states.map { st -> String in
        if st.hasPrefix("idle offer=download") { return "Download" }
        if st.hasPrefix("idle offer=installed") { return "Installed" }
        return st.split(separator: " ").first.map(String.init) ?? ""
    }
    // noted, not failed: the row offering Download again between installing and Installed (BACKLOG get-more-download-flash)
    let flash = path.firstIndex(of: "installing").map { path[$0...].contains("Download") } ?? false
    verdict("get-more", problems, pass: "the row read \"\(details)\"; Download, then \(path.joined(separator: " → ")); \"packs: installed \(id) version \(version)\"; on the shelf under Added" + (flash ? " (note: after installing, the row offered Download again before it said Installed)" : ""))

case "find":
    let catalogue = take("--catalogue", &rest)
    guard rest.count == 2 else { usage() }
    openReel(rest[0], catalogue: catalogue)
    let tl = StageRunner.timeline(speed: .standard)
    var t = 0.0, first: Double? = nil, last: Double? = nil
    while t < tl.total {
        if StageRunner.words(atReelTime: t, speed: .standard).contains(where: { $0.contains(rest[1]) }) { if first == nil { first = t }; last = t }
        else if first != nil { break }
        t += 0.1
    }
    guard let a = first, let b = last else { FileHandle.standardError.write(Data("find: the words are never up\n".utf8)); exit(1) }
    print("\(f3(a)) \(f3(b))")
case "video":
    runVideo(rest)

case "web":
    runWeb(rest)

case "release-ui":
    runReleaseUI(rest)

default:
    usage()
}
