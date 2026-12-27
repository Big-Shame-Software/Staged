// ReleaseCheck's two export verbs (AC4): check 10's video and check 11's web page. Like the others, each prints one
// verdict line and exits 0 on a pass, 1 on a fail, 2 on a usage error. The expected facts come from StageCore's own
// reading of the reel (its timeline, its words, its notice) and from the pack's pack.json, never from the export's
// numbers: the file is read as a player reads it (AVFoundation) and the page as a browser runs it (WebKit).
import AppKit
import AVFoundation
import Foundation
import StageCore
import WebKit

/// Runs async work to the end from this command-line tool's synchronous code.
func blocking<T>(_ body: @escaping () async throws -> T) throws -> T {
    var out: Result<T, Error>? = nil
    let done = DispatchSemaphore(value: 0)
    Task.detached { do { out = .success(try await body()) } catch { out = .failure(error) }; done.signal() }
    done.wait()
    return try out!.get()
}

func savePNG(_ image: CGImage, _ path: String) {
    guard let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, "public.png" as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(d, image, nil); CGImageDestinationFinalize(d)
}

/// The word items the player shows, as spans of reel time at Standard (to a tenth of a second), with their words.
func wordSpans(total: Double) -> [(from: Double, to: Double, words: [String])] {
    var out: [(from: Double, to: Double, words: [String])] = []
    var previous: [String] = []
    for k in 0..<Int((total * 10).rounded(.down)) {
        let t = Double(k) / 10
        let w = StageRunner.words(atReelTime: t, speed: .standard)
        if !w.isEmpty && w == previous { out[out.count - 1].to = t } else if !w.isEmpty { out.append((t, t, w)) }
        previous = w
    }
    return out
}

// MARK: - video (check 10)

/// ReleaseCheck video <file.mp4> <reel> --catalogue <dir> --stills <dir> --width W --height H --fps N
///                    --rms-min A --rms-max B --max-mean M --max-over32 P [--bar-inset K] [--still-at S]
/// The file against the reel it was made from: H.264, W×H, N fps, its length within 0.1 s of the reel's at Standard,
/// one video and one audio track; the leftmost and rightmost columns black (ExportCheck.barLimit) in five frames; the frame in the middle
/// of the first balloon after the opening card against StageCore's still there (the middle region, with a tolerance);
/// the sound's RMS, the whole file, inside [A, B] dBFS. --bar-inset and --still-at (the still drawn at another reel time) move what is looked at (the
/// runner's proofs that the check can fail).
func runVideo(_ args: [String]) -> Never {
    var rest = args
    let catalogue = take("--catalogue", &rest), stills = take("--stills", &rest) ?? "."
    guard let W = take("--width", &rest).flatMap(Int.init), let H = take("--height", &rest).flatMap(Int.init),
          let fps = take("--fps", &rest).flatMap(Double.init),
          let rmsMin = take("--rms-min", &rest).flatMap(Double.init), let rmsMax = take("--rms-max", &rest).flatMap(Double.init),
          let maxMean = take("--max-mean", &rest).flatMap(Double.init), let maxOver = take("--max-over32", &rest).flatMap(Double.init)
    else { usage() }
    let inset = take("--bar-inset", &rest).flatMap(Int.init) ?? 0
    let stillAt = take("--still-at", &rest).flatMap(Double.init)
    guard rest.count == 2 else { usage() }
    let file = URL(fileURLWithPath: rest[0])
    guard FileManager.default.fileExists(atPath: file.path) else { verdict("video", ["no file at \(rest[0])"], pass: "") }
    openReel(rest[1], catalogue: catalogue)
    let tl = StageRunner.timeline(speed: .standard)
    var problems: [String] = [], said: [String] = []

    // 1. what the file says about itself
    let f: ExportCheck.Facts
    do { f = try blocking { try await ExportCheck.facts(file) } } catch { verdict("video", ["the file can't be read: \(error)"], pass: "") }
    if f.codec != "avc1" { problems.append("codec \(f.codec), not H.264 (avc1)") }
    if f.width != W || f.height != H { problems.append("\(f.width)×\(f.height), not \(W)×\(H)") }
    if abs(f.fps - fps) > 0.01 || abs(f.minFrameFps - fps) > 0.01 { problems.append(String(format: "%.3f fps (frames at %.3f), not %.0f", f.fps, f.minFrameFps, fps)) }
    if abs(f.duration - tl.total) > 0.1 { problems.append(String(format: "%.3f s long, the reel %.3f s", f.duration, tl.total)) }
    if f.videoTracks != 1 { problems.append("\(f.videoTracks) video tracks") }
    if f.audioTracks != 1 { problems.append("\(f.audioTracks) audio tracks, not one") }
    said.append(String(format: "%@ %d×%d at %.0f fps, %.3f s (the reel %.3f s), %d video and %d audio track(s)",
                       f.codec, f.width, f.height, f.fps, f.duration, tl.total, f.videoTracks, f.audioTracks))

    // 2. the bars: five frames through the file, frame-aligned
    var bars: [String] = []
    for q in [0.1, 0.3, 0.5, 0.7, 0.9] {
        let k = (q * f.duration * fps).rounded(.down), t = (k + 0.25) / fps
        guard let img = try? blocking({ try await ExportCheck.frame(file, at: t) }), let b = ExportCheck.bars(img, inset: inset) else {
            problems.append(String(format: "no frame at %.2f s", t)); continue
        }
        if q == 0.5 { savePNG(img, "\(stills)/video-frame-\(Int(k)).png") }
        if b.left > ExportCheck.barLimit || b.right > ExportCheck.barLimit { problems.append(String(format: "at %.2f s the %@ columns are not black (brightest %d and %d, at most %d)", t, inset == 0 ? "edge" : "column-\(inset)", b.left, b.right, ExportCheck.barLimit)) }
        bars.append(String(format: "%.1f", t))
    }
    said.append("edge columns black (at most \(ExportCheck.barLimit) of 255) at \(bars.joined(separator: ", ")) s")

    // 3. a frame at a balloon: the middle of the first word item after the opening card
    let spans = wordSpans(total: tl.total)
    if let span = spans.dropFirst().first ?? spans.first {
        let k = (((span.from + span.to) / 2) * fps).rounded(), t = k / fps
        let at = max(0, min(tl.total - 0.01, stillAt ?? t))
        let i = tl.index(at: at)
        // the picture's size in the video, as VideoExport fits it: the frame's shape at the video's height
        if let probe = StageRunner.image(sceneIndex: i, t: tl.localTime(at: at), clock: at, width: 640),
           case let fit = VideoExport.fit(frame: CGSize(width: probe.width, height: probe.height), width: W, height: H),
           let still = StageRunner.image(sceneIndex: i, t: tl.localTime(at: at), clock: at, width: CGFloat(fit.width)),
           let frame = try? blocking({ try await ExportCheck.frame(file, at: (k + 0.25) / fps) }) {
            savePNG(frame, "\(stills)/video-balloon-frame.png"); savePNG(still, "\(stills)/video-balloon-still.png")
            if let c = ExportCheck.compare(frame: frame, still: still) {
                let numbers = String(format: "balloon \"%@\" at %.2f s: picture %d×%d; mean %.2f (at most %.1f), over32 %.3f%% (at most %.2f%%)",
                                     String(span.words.joined(separator: " ").prefix(40)), t, still.width, still.height, c.mean, maxMean, 100 * c.over32, maxOver)
                if c.mean > maxMean || 100 * c.over32 > maxOver { problems.append(numbers) } else { said.append(numbers) }
            } else { problems.append("the still (\(still.width)×\(still.height)) doesn't fit the frame") }
        } else { problems.append(String(format: "no frame or still at %.2f s", t)) }
    } else { problems.append("the reel shows no words, so no balloon frame") }

    // 4. the sound: neither silent nor loud
    do {
        if let s = try blocking({ try await ExportCheck.level(file) }) {
            let n = String(format: "sound RMS %.1f dBFS (from %.0f to %.0f), peak %.1f dBFS, %.2f s", s.level.rmsDBFS, rmsMin, rmsMax,
                           s.level.peakDBFS, s.level.seconds(rate: s.rate, channels: s.channels))
            if !s.completed { problems.append("the sound doesn't decode to the end") }
            if !(s.level.rmsDBFS >= rmsMin && s.level.rmsDBFS <= rmsMax) { problems.append(n) } else { said.append(n) }
        } else { problems.append("no sound: no audio track") }
    } catch { problems.append("the sound can't be read: \(error)") }
    verdict("video", problems, pass: said.joined(separator: "; "))
}

// MARK: - web (check 11)

/// ReleaseCheck web <page.html> <reel> <pack folder> --catalogue <dir> [--require notice] [--require chapters]
///                  [--break card|chapter|speed|about]
/// The page, run by WebKit in a window off the screen, against the reel and the pack: the opening card's words and the
/// rights notice in the picture at the start; the Chapter menu one entry per scene, and choosing one moves the time to
/// that scene's start; Speed 2× and 0.5× play at those rates (measured with the page's own clock, within 10%);
/// "About this reel" opens and shows the pack's credit and the notice. A reel with no notice, or one scene, skips those
/// parts unless --require names them. --break spoils one of those in the loaded page
/// (the runner's proofs that each can fail). Nothing is sent anywhere: the page is loaded from its file.
func runWeb(_ args: [String]) -> Never {
    var rest = args
    let catalogue = take("--catalogue", &rest), spoil = take("--break", &rest), shot = take("--shot", &rest)
    var required = Set<String>()
    while let r = take("--require", &rest) { required.insert(r) }
    guard rest.count == 3 else { usage() }
    let page = URL(fileURLWithPath: rest[0])
    openReel(rest[1], catalogue: catalogue)
    let tl = StageRunner.timeline(speed: .standard)
    let notice = (try? HouseReel(path: rest[1]))?.rightsNotice
    guard let data = FileManager.default.contents(atPath: rest[2] + "/pack.json"),
          let pack = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let credit = pack["credit"] as? String
    else { verdict("web", ["cannot read the pack's credit from \(rest[2])/pack.json"], pass: "") }
    let card = wordSpans(total: min(tl.total, 30)).first
    let checker = WebCheck(page: page, starts: (0..<tl.count).map { tl.start(of: $0) }, card: card?.words ?? [],
                           cardAt: card.map { ($0.from + $0.to) / 2 } ?? 0, notice: notice, credit: credit, spoil: spoil,
                           required: required, shot: shot)
    let app = NSApplication.shared
    app.setActivationPolicy(.prohibited)
    _ = checker
    // a deadline: a page that never starts, or a screen that paints no frames (locked, asleep), fails instead of hanging
    // the run and its lock (from the review)
    DispatchQueue.main.asyncAfter(deadline: .now() + 90) { print("web: FAIL: timed out after 90 s (no frames painted?)"); exit(1) }
    app.run()
    exit(2)
}

/// Text with only its letters and digits, so words split over the card's lines still match, and StageCore's joining of
/// the card's title to its lines (". ") doesn't count.
func squeezed(_ s: String) -> String { s.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(String.init).joined() }

final class WebCheck: NSObject, WKNavigationDelegate {
    let web: WKWebView, window: NSWindow
    let starts: [Double], card: [String], cardAt: Double, notice: String?, credit: String, spoil: String?, required: Set<String>
    let shot: String?

    init(page: URL, starts: [Double], card: [String], cardAt: Double, notice: String?, credit: String, spoil: String?, required: Set<String>,
         shot: String? = nil) {
        self.starts = starts; self.card = card; self.cardAt = cardAt; self.notice = notice; self.credit = credit; self.spoil = spoil
        self.required = required; self.shot = shot
        // nothing kept between pages or runs (the page's own storage, caches)
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        web = WKWebView(frame: NSRect(x: 0, y: 0, width: 1280, height: 900), configuration: config)
        // on the screen, nearly clear, at the corner: WebKit runs no animation frames for a window off the screen, so
        // the page's clock never moved there (AC4's first run measured Speed 2× as 0×). It never takes the focus.
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 450), styleMask: [.borderless], backing: .buffered, defer: false)
        super.init()
        window.contentView = web
        window.alphaValue = 0.02
        window.level = .floating
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()
        web.navigationDelegate = self
        web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        Task { @MainActor in
            let problems = await self.run()
            print(problems.isEmpty ? "web: PASS: " + self.said.joined(separator: "; ") : "web: FAIL: " + problems.joined(separator: "; "))
            exit(problems.isEmpty ? 0 : 1)
        }
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { print("web: FAIL: the page didn't load: \(error)"); exit(1) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { print("web: FAIL: the page didn't load: \(error)"); exit(1) }

    var said: [String] = []
    @MainActor func js(_ s: String) async -> Any? { try? await web.evaluateJavaScript(s) }
    @MainActor func num(_ s: String) async -> Double { (await js(s) as? NSNumber)?.doubleValue ?? .nan }
    @MainActor func str(_ s: String) async -> String { (await js(s) as? String) ?? "" }
    /// The page's clock: the scrub bar's value, which the player sets from its time on every draw.
    @MainActor func now() async -> Double { await num("parseFloat(document.getElementById('time').value)") }

    @MainActor func run() async -> [String] {
        var p: [String] = []
        do { _ = try await web.callAsyncJavaScript("await window.StagedPlayerReady; return 1", contentWorld: .page) }
        catch { return ["the page's player didn't start: \(error)"] }
        // the proofs: one fact spoiled in the loaded page, after it started
        switch spoil {
        case "card": _ = await js("document.getElementById('words').textContent=''; StagedPlayer.seekScene=function(){}; 1")
        case "chapter": _ = await js("var c=document.getElementById('chapter'); c.remove(c.options.length-1); 1")
        case "speed": _ = await js("document.getElementById('speed').addEventListener('change', function(e){ e.stopImmediatePropagation(); }, true); 1")
        case "about": _ = await js("document.getElementById('a-credit').textContent=''; document.getElementById('a-notice').hidden=true; 1")
        default: break
        }

        // 1. the opening card's words and the notice, in the picture at the start
        _ = await js("StagedPlayer.seekScene(0, 0, \(cardAt)); 1")
        let shown = squeezed(await str("document.getElementById('words').textContent"))
        let missing = card.filter { !shown.contains(squeezed($0)) }
        if card.isEmpty { p.append("StageCore shows no opening card in the first 30 s") }
        else if !missing.isEmpty { p.append("the opening card at \(String(format: "%.1f", cardAt)) s lacks: " + missing.map { "\"\($0.prefix(40))\"" }.joined(separator: ", ")) }
        if let n = notice, !shown.contains(squeezed(n)) { p.append("the rights notice is not on the opening card") }
        if notice == nil && required.contains("notice") { p.append("the reel has no rights notice to look for") }
        // the page as it shows the card, for the owner's deck (AC6): WebKit's own snapshot of the 1280 × 900 view
        if let shot {
            if let img = try? await web.takeSnapshot(configuration: nil), let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                savePNG(cg, shot)
            } else { p.append("no snapshot of the page could be taken") }
        }
        said.append("the opening card's words\(notice == nil ? " (the reel has no rights notice)" : " and the rights notice") at \(String(format: "%.1f", cardAt)) s")

        // 2. the Chapter menu: one entry per scene, and choosing one moves the time to its start
        let count = Int(await num("document.getElementById('chapter').options.length"))
        if count != starts.count { p.append("the Chapter menu has \(count) entries, the reel \(starts.count) scenes") }
        if starts.count < 2 && required.contains("chapters") { p.append("the reel has one scene, so no chapter can be chosen") }
        var moved: [String] = []
        // the middle and the last chapter from inside the first scene, and the first from inside the last scene
        for k in Set([0, starts.count / 2, starts.count - 1]).sorted() where starts.count > 1 && k < count {
            let from = k == 0 ? (scene: starts.count - 1, at: 0.5) : (scene: 0, at: 0.2)
            _ = await js("StagedPlayer.seekScene(0, \(from.scene), \(from.at)); var c=document.getElementById('chapter'); c.value='\(k)'; c.dispatchEvent(new Event('change')); 1")
            let t = await now()
            if abs(t - starts[k]) > 0.01 { p.append(String(format: "choosing chapter %d gave %.2f s, not its start %.2f s", k + 1, t, starts[k])) }
            else { moved.append(String(format: "%d at %.2f s", k + 1, t)) }
        }
        said.append("\(count) chapter(s) for \(starts.count) scene(s)" + (moved.isEmpty ? "" : "; chosen: " + moved.joined(separator: ", ")))

        // 3. Speed: 2× and 0.5×, over 1.5 s of wall time each, from the second scene
        var rates: [String] = []
        for sp in [2.0, 0.5] {
            // timed inside the page: its clock (the scrub bar) against performance.now(), over 1.5 s
            let r = try? await web.callAsyncJavaScript("""
                var s = document.getElementById('speed'), time = document.getElementById('time');
                s.value = sp; s.dispatchEvent(new Event('change'));
                StagedPlayer.seekScene(0, scene, 0);
                document.getElementById('play').click();
                await new Promise(function (r) { requestAnimationFrame(function () { r(); }); });
                var t0 = parseFloat(time.value), w0 = performance.now();
                await new Promise(function (r) { setTimeout(r, 1500); });
                var t1 = parseFloat(time.value), w1 = performance.now();
                document.getElementById('play').click();
                return (t1 - t0) / ((w1 - w0) / 1000);
                """, arguments: ["sp": String(format: "%g", sp), "scene": min(1, starts.count - 1)], contentWorld: .page)
            let rate = (r as? NSNumber)?.doubleValue ?? .nan
            if !(abs(rate - sp) / sp < 0.1) { p.append(String(format: "Speed %g× played at %.3f×", sp, rate)) } else { rates.append(String(format: "%g× at %.3f×", sp, rate)) }
        }
        _ = await js("var s=document.getElementById('speed'); s.value='1'; s.dispatchEvent(new Event('change')); 1")
        said.append("Speed " + rates.joined(separator: ", "))

        // 4. About this reel: opens, with the credit and the notice
        _ = await js("document.getElementById('aboutbtn').click(); 1")
        let open = (await js("document.getElementById('about').open") as? Bool) ?? false
        let shownCredit = await str("document.getElementById('a-credit').textContent")
        let noticeShown = (await js("!document.getElementById('a-notice').hidden") as? Bool) ?? false
        let shownNotice = await str("document.getElementById('a-notice').textContent")
        if !open { p.append("About this reel didn't open") }
        if shownCredit != credit { p.append("About this reel's credit is \"\(shownCredit.prefix(40))\", not the pack's") }
        if let n = notice, !(noticeShown && shownNotice == n) { p.append("About this reel doesn't show the notice") }
        said.append("About this reel shows the credit" + (notice == nil ? "" : " and the notice"))
        return p
    }
}
