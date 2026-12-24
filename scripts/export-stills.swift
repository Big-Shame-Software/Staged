// export-stills.swift: stills from an exported web page (HT1), drawn by WebKit, compared with StageRender's.
//   usage: swift scripts/export-stills.swift <page.html> <StageRender --samples N output dir> <out dir> [length index] [N]
// For every scene of the length it seeks the page's player to StageRender's sample times (--samples N: 0 and evenly
// through the scene to just before its end), takes WebKit's picture of the frame at StageRender's size, writes it as
// <scene>@<k>.png in <out dir>, and compares it with StageRender's still of the same name, top-left aligned over the
// pixels both have (never stretched; more than a pixel apart in size fails). Per still it prints the mean
// difference (0-255, all channels) and the share of pixels whose largest channel difference is over 32 and over 96,
// and at the end the worst of each. It exits 1 if any still is over the tolerance the PM accepted for HT1 (mean at most
// 1.0, at most 2% of pixels over 32 and at most 0.1% over 96), or if a still is missing. Nothing is sent anywhere: the
// page is loaded from its file.
import AppKit
import WebKit

let args = CommandLine.arguments
guard args.count >= 4 else {
    FileHandle.standardError.write(Data("usage: swift export-stills.swift <page.html> <ref dir> <out dir> [length] [samples]\n".utf8)); exit(2)
}
let page = URL(fileURLWithPath: args[1]), refDir = URL(fileURLWithPath: args[2]), outDir = URL(fileURLWithPath: args[3])
let lengthIndex = args.count > 4 ? Int(args[4]) ?? 0 : 0
let samples = args.count > 5 ? Int(args[5]) ?? 9 : 9
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

/// The picture's pixels at its own size, top-left at (0, 0), in a w x h buffer: never stretched. (HT2: a frame whose
/// height isn't a whole number of pixels comes back from WebKit one row shorter; stretching it to the reference's
/// height slid every row and failed Street Scene's and Ethan Frome's cards.)
func rgba(_ img: CGImage, _ w: Int, _ h: Int) -> [UInt8] {
    var buf = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .none
    ctx.draw(img, in: CGRect(x: 0, y: h - img.height, width: img.width, height: img.height))
    return buf
}
func loadPNG(_ url: URL) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}
func save(_ img: CGImage, _ url: URL) {
    let d = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d)
}

final class Runner: NSObject, WKNavigationDelegate {
    let web: WKWebView
    let window: NSWindow
    var worst = (mean: 0.0, over32: 0.0, over96: 0.0, name32: "", name96: "", nameMean: "")
    var count = 0
    var failed: [String] = []
    override init() {
        let cfg = WKWebViewConfiguration()
        web = WKWebView(frame: NSRect(x: 0, y: 0, width: 1280, height: 900), configuration: cfg)
        window = NSWindow(contentRect: NSRect(x: -4000, y: -4000, width: 1280, height: 900), styleMask: [.borderless], backing: .buffered, defer: false)
        super.init()
        window.contentView = web
        window.orderBack(nil)
        web.navigationDelegate = self
        web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
    }
    func js(_ s: String) async throws -> Any? { try await web.evaluateJavaScript(s) }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        Task { @MainActor in
            do { try await self.run() } catch { print("error: \(error)"); exit(1) }
        }
    }
    @MainActor func run() async throws {
        // the frame alone, 1280 CSS pixels wide
        _ = try await js("document.head.insertAdjacentHTML('beforeend','<style>#player{padding:0;max-width:none}#bar{display:none}body{margin:0}</style>'); 1")
        _ = try await web.callAsyncJavaScript("await window.StagedPlayerReady; return 1", contentWorld: .page)
        let lengths = try await js("JSON.stringify(StagedPlayer.lengths())") as! String
        let L = (try JSONSerialization.jsonObject(with: Data(lengths.utf8)) as! [[String: Any]])[lengthIndex]
        let starts = L["starts"] as! [Double], total = L["total"] as! Double
        let ids = try await js("JSON.stringify(StagedPlayer.scenes(\(lengthIndex)))") as! String
        let scenes = try JSONSerialization.jsonObject(with: Data(ids.utf8)) as! [[Any]]
        _ = total
        for (i, sc) in scenes.enumerated() {
            let id = sc[0] as! String, d = (sc[1] as! NSNumber).doubleValue
            _ = starts
            for k in 0..<samples {
                let t = k == samples - 1 ? max(0, d - 0.01) : d * Double(k) / Double(samples - 1)
                let name = "\(id)@\(k).png"
                guard let ref = loadPNG(refDir.appendingPathComponent(name)) else { print("no reference \(name)"); failed.append(name); continue }
                _ = try await js("StagedPlayer.seekScene(\(lengthIndex), \(i), \(t)); 1")
                let r = try await js("JSON.stringify(document.getElementById('stage').getBoundingClientRect())") as! String
                let rect = try JSONSerialization.jsonObject(with: Data(r.utf8)) as! [String: Double]
                let cfg = WKSnapshotConfiguration()
                cfg.rect = NSRect(x: rect["x"]!, y: rect["y"]!, width: rect["width"]!, height: rect["height"]!)
                cfg.afterScreenUpdates = true
                // WebKit's picture at the reference's own pixels: on a 2x screen, half as many points
                let scale = window.backingScaleFactor
                cfg.snapshotWidth = NSNumber(value: Double(ref.width) / Double(scale))
                let img = try await web.takeSnapshot(configuration: cfg)
                guard let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { print("no snapshot \(name)"); failed.append(name); continue }
                // compared where both pictures have pixels, top-left aligned; more than a pixel apart is a failure
                if abs(cg.width - ref.width) > 1 || abs(cg.height - ref.height) > 1 {
                    print("\(name) WebKit gave \(cg.width)x\(cg.height), reference \(ref.width)x\(ref.height)"); failed.append(name); continue
                }
                let w = min(ref.width, cg.width), h = min(ref.height, cg.height)
                let a = rgba(ref, w, h), b = rgba(cg, w, h)
                if cg.width != ref.width || cg.height != ref.height { print("note: \(name) WebKit gave \(cg.width)x\(cg.height), reference \(ref.width)x\(ref.height); compared over \(w)x\(h), top-left aligned") }
                var sum = 0, o32 = 0, o96 = 0
                for p in 0..<(w * h) {
                    var m = 0
                    for c in 0..<3 { let dd = abs(Int(a[4 * p + c]) - Int(b[4 * p + c])); sum += dd; m = max(m, dd) }
                    if m > 32 { o32 += 1 }
                    if m > 96 { o96 += 1 }
                }
                let mean = Double(sum) / Double(w * h * 3), p32 = 100 * Double(o32) / Double(w * h), p96 = 100 * Double(o96) / Double(w * h)
                save(cg, outDir.appendingPathComponent(name))
                print(String(format: "%@  mean %.2f  over32 %.3f%%  over96 %.3f%%", name, mean, p32, p96))
                if mean > 1.0 || p32 > 2.0 || p96 > 0.1 { failed.append(name) }
                if mean > worst.mean { worst.mean = mean; worst.nameMean = name }
                if p32 > worst.over32 { worst.over32 = p32; worst.name32 = name }
                if p96 > worst.over96 { worst.over96 = p96; worst.name96 = name }
                count += 1
            }
        }
        print(String(format: "stills: %d; worst mean %.2f (%@), worst over32 %.3f%% (%@), worst over96 %.3f%% (%@)",
                     count, worst.mean, worst.nameMean, worst.over32, worst.name32, worst.over96, worst.name96))
        if count == 0 { failed.append("no stills") }
        print(failed.isEmpty ? "export-stills: PASS" : "export-stills: FAIL: \(failed.joined(separator: ", "))")
        exit(failed.isEmpty ? 0 : 1)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let runner = Runner()
app.run()
