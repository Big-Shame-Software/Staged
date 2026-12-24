import Foundation
import CoreGraphics

// What the Catalogue window shows (G3, D-0044), read only. Three sections:
//   - House stock: the app's own stock drawings (the bundled catalogue's `stock` production), one group per kind;
//   - From reels: the stock drawings installed packs added to the on-device catalogue (FORMAT-2 13.3), one group per
//     pack, read through `PackStore.stockByPack(root:)`. A pack's specific drawings never join that catalogue, and
//     anything outside `stock/` or `house/` is left out here as well;
//   - The house productions: the bundled productions' drawings, one group per production, shown as examples of the
//     house style. A reel you make can't use them (it resolves in the on-device catalogue only).
// Nothing here writes, installs or removes anything.

public struct CatalogueDrawing: Identifiable, Hashable {
    /// What the drawing is for, shown in words in the window.
    public enum Use: Hashable {
        /// Stock: a reel can use it.
        case stock
        /// One of a bundled production's own drawings, shown as an example of the house style.
        case example(production: String)
    }

    /// The catalogue path a reel names it by (`stock/interiors/television`).
    public let drawingID: String
    /// The group it is shown in; with `drawingID`, unique in the window (a shared drawing is listed under each pack).
    public let groupID: String
    public let name: String
    /// The catalogue's source folder: cast, settings, interiors or animals.
    public let source: String
    /// The recipe's own kind (person, prop, building, vehicle, animal, scenery, figure), when known.
    public let shape: String?
    /// Width and height in house units, when known.
    public let size: CGSize?
    public let file: URL
    public let use: Use

    public var id: String { groupID + "|" + drawingID }
}

public struct CatalogueGroup: Identifiable, Hashable {
    public enum Section: Int, CaseIterable, Hashable {
        case houseStock, fromReels, productions
        public var title: String {
            switch self {
            case .houseStock: return "House stock"
            case .fromReels: return "From reels"
            case .productions: return "The house productions"
            }
        }
    }

    public let id: String
    public let section: Section
    public let title: String
    public let drawings: [CatalogueDrawing]

    public init(id: String, section: Section, title: String, drawings: [CatalogueDrawing]) {
        self.id = id; self.section = section; self.title = title; self.drawings = drawings
    }
}

public struct CatalogueBrowser {
    public let groups: [CatalogueGroup]

    public init(groups: [CatalogueGroup]) { self.groups = groups }

    /// The kinds in the order shown, with the words used for them.
    public static let sources = ["cast", "settings", "interiors", "animals"]
    public static func sourceTitle(_ s: String) -> String {
        switch s {
        case "cast": return "Cast"
        case "settings": return "Settings"
        case "interiors": return "Interiors"
        case "animals": return "Animals"
        default: return s.prefix(1).uppercased() + s.dropFirst()
        }
    }

    public func groups(in section: CatalogueGroup.Section) -> [CatalogueGroup] { groups.filter { $0.section == section } }

    public func count(in section: CatalogueGroup.Section) -> Int { groups(in: section).reduce(0) { $0 + $1.drawings.count } }

    /// The groups with only the drawings whose name holds `query` (ignoring case and accents); groups left empty are
    /// dropped. An empty query keeps everything.
    public func search(_ query: String) -> [CatalogueGroup] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return groups }
        return groups.compactMap { g in
            let hits = g.drawings.filter { $0.name.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
            return hits.isEmpty ? nil : CatalogueGroup(id: g.id, section: g.section, title: g.title, drawings: hits)
        }
    }

    // MARK: loading

    /// Reads the bundled house folder (`catalogue/` and `productions/`, as the app bundles them) and, when given, the
    /// pack store at `store`. A missing or unreadable store gives an empty From reels section.
    public static func load(house: URL, store: URL?) -> CatalogueBrowser {
        let catalogue = house.appendingPathComponent("catalogue", isDirectory: true)
        var out: [CatalogueGroup] = []
        let bundled = readBundled(catalogue)

        // House stock, by kind
        let stock = bundled.first { $0.id == "stock" }?.drawings ?? []
        for s in sources {
            let gid = "stock:\(s)"
            let ds = stock.filter { $0.source == s }.map { $0.drawing(groupID: gid, catalogue: catalogue, use: .stock) }
            if !ds.isEmpty { out.append(CatalogueGroup(id: gid, section: .houseStock, title: sourceTitle(s), drawings: sorted(ds))) }
        }

        // From reels, by pack
        if let store, let packs = PackStore.stockByPack(root: store) {
            let recipes = store.appendingPathComponent("Catalogue/recipes", isDirectory: true)
            for p in packs {
                let gid = "pack:\(p.id)"
                let ds = p.drawings.compactMap { id -> CatalogueDrawing? in
                    guard isStockID(id) else { return nil }
                    let file = recipes.appendingPathComponent(id + ".json")
                    guard case .file = ReelPack.kind(of: file.path), let r = readRecipe(file) else { return nil }
                    let parts = id.split(separator: "/")
                    return CatalogueDrawing(drawingID: id, groupID: gid, name: r.name, source: String(parts[1]), shape: r.kind,
                                            size: r.size ?? HouseRecipeDraw.extent(r).size, file: file, use: .stock)
                }
                if !ds.isEmpty {
                    out.append(CatalogueGroup(id: gid, section: .fromReels, title: p.title ?? p.id, drawings: sorted(ds)))
                }
            }
        }

        // The house productions, as examples
        let productions = house.appendingPathComponent("productions", isDirectory: true)
        var made: [CatalogueGroup] = []
        for p in bundled where p.id != "stock" {
            let reel = productions.appendingPathComponent(p.id + ".reel").path
            let t = StageRunner.field("title", path: reel)
            let title = t.isEmpty ? p.id : t
            let gid = "production:\(p.id)"
            let ds = p.drawings.map { $0.drawing(groupID: gid, catalogue: catalogue, use: .example(production: title)) }
            if !ds.isEmpty { made.append(CatalogueGroup(id: gid, section: .productions, title: title, drawings: sorted(ds))) }
        }
        out += made.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        return CatalogueBrowser(groups: out)
    }

    /// A catalogue path a reel may make with: under `stock/` or `house/` (FORMAT-2 13.2), three plain parts.
    static func isStockID(_ id: String) -> Bool {
        let parts = id.split(separator: "/", omittingEmptySubsequences: false)
        return parts.count == 3 && (parts[0] == "stock" || parts[0] == "house") && isCataloguePath(id)
    }

    static func sorted(_ ds: [CatalogueDrawing]) -> [CatalogueDrawing] {
        ds.sorted { a, b in
            let ia = sources.firstIndex(of: a.source) ?? sources.count, ib = sources.firstIndex(of: b.source) ?? sources.count
            if ia != ib { return ia < ib }
            let c = a.name.localizedStandardCompare(b.name)
            return c == .orderedSame ? a.drawingID < b.drawingID : c == .orderedAscending
        }
    }

    struct Entry { let id: String; let name: String; let source: String; let shape: String?; let size: CGSize?; let recipe: String
        func drawing(groupID: String, catalogue: URL, use: CatalogueDrawing.Use) -> CatalogueDrawing {
            CatalogueDrawing(drawingID: id, groupID: groupID, name: name, source: source, shape: shape, size: size,
                             file: catalogue.appendingPathComponent(recipe), use: use)
        }
    }

    /// The bundled catalogue.json's productions and their drawings, in file order.
    static func readBundled(_ catalogue: URL) -> [(id: String, drawings: [Entry])] {
        guard let data = try? Data(contentsOf: catalogue.appendingPathComponent("catalogue.json")),
              let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let prods = top["productions"] as? [[String: Any]] else { return [] }
        return prods.compactMap { p in
            guard let pid = p["id"] as? String else { return nil }
            let ds: [Entry] = ((p["drawings"] as? [[String: Any]]) ?? []).compactMap { d in
                guard let rel = d["recipe"] as? String, rel.hasPrefix("recipes/"), rel.hasSuffix(".json"),
                      let name = d["name"] as? String else { return nil }
                let id = String(rel.dropFirst("recipes/".count).dropLast(".json".count))
                guard isCataloguePath(id) else { return nil }
                let parts = id.split(separator: "/")
                let source = (d["source"] as? String) ?? (parts.count == 3 ? String(parts[1]) : "")
                var size: CGSize? = nil
                if let s = d["size"] as? [String: Any], let w = s["w"] as? Double, let h = s["h"] as? Double { size = CGSize(width: w, height: h) }
                return Entry(id: id, name: name, source: source, shape: d["kind"] as? String, size: size, recipe: rel)
            }
            return (pid, ds)
        }
    }

    /// A drawing's recipe, within D-0035's size limit; nil if it can't be read.
    public static func readRecipe(_ file: URL) -> HouseRecipe? {
        guard case .file(let bytes) = ReelPack.kind(of: file.path), bytes <= HouseRecipe.maxBytes,
              let data = FileManager.default.contents(atPath: file.path) else { return nil }
        return try? HouseRecipe(data: data)
    }

    // MARK: pictures

    /// The finished drawing fitted into `pixels` (width and height), on a transparent ground with a margin, standing
    /// on the bottom edge as in HouseStyle's strips. Drawn by HouseRecipeDraw with the strip look.
    public static func picture(_ r: HouseRecipe, pixels: CGSize) -> CGImage? {
        let W = Int(pixels.width.rounded()), H = Int(pixels.height.rounded())
        guard W > 0, H > 0, W <= 4096, H <= 4096 else { return nil }
        let box = HouseRecipeDraw.extent(r)
        guard box.width > 0, box.height > 0,
              let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let margin = 0.08
        let k = min(CGFloat(W) * (1 - 2 * margin) / box.width, CGFloat(H) * (1 - 2 * margin) / box.height)
        ctx.translateBy(x: 0, y: CGFloat(H)); ctx.scaleBy(x: 1, y: -1)                    // y down, as the canvas
        let tx = (CGFloat(W) - box.width * k) / 2 - box.minX * k
        let ty = CGFloat(H) * (1 - margin) - box.maxY * k
        ctx.translateBy(x: tx, y: ty); ctx.scaleBy(x: k, y: k)
        HouseRecipeDraw.draw(r, in: ctx, look: .strip)
        return ctx.makeImage()
    }
}
