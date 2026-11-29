import CoreGraphics
import Foundation

/// Trait study images drawn by StageCore itself (cast plan, Phase 2): every build with the bob, long and short hair with a
/// skirt and with trousers, the five tones, and the five current presets beside them. The images are the same drawing
/// that `CastDraw` makes; `StageRender --cast-sheet <dir>` writes them.
public enum CastSheet {
    /// The cell width and height, and where the feet stand in a cell (the study's layout).
    static let cellW: CGFloat = 170, cellH: CGFloat = 230, feetY: CGFloat = 150
    /// The figure scale of the study sheet (its images were drawn at 1.25).
    static let studyScale: CGFloat = 1.25

    /// One row: each cast in order, one cell each, the feet centred in its cell.
    static func row(_ casts: [Cast], scale: CGFloat = studyScale) -> (marks: [Mark], width: CGFloat) {
        var marks: [Mark] = []
        for (i, c) in casts.enumerated() {
            let anchor = pt(CGFloat(i) * cellW + cellW / 2, feetY)
            marks += CastDraw.marks(c, pose: .stand, anchor: anchor, facing: 1, dist: 0, t: 0, scale: scale)
        }
        return (marks, CGFloat(casts.count) * cellW)
    }

    /// Every build, then a girl: a child with a bob and a skirt. The woman has the bob; the men and the boy have a short cut.
    public static var builds: [Cast] {
        var out: [Cast] = Cast.Build.allCases.map { b in
            Cast(build: b, skin: .tone2, hair: b == .woman ? .bob : .short, hairInk: .plum, top: b == .woman ? .purple : .ochre,
                 bottom: b == .woman ? .skirt : .trousers, bottomInk: b == .woman ? .blue : .plum)
        }
        out.append(Cast(build: .child, skin: .tone2, hair: .bob, hairInk: .plum, top: .purple, bottom: .skirt, bottomInk: .blue))
        return out
    }

    /// Long and short hair, each with a skirt and with trousers.
    public static var hair: [Cast] {
        var out: [Cast] = []
        out.append(Cast(build: .woman, hair: .long, hairInk: .ochre, top: .plum, bottom: .skirt, bottomInk: .purple))
        out.append(Cast(build: .woman, hair: .short, hairInk: .plum, top: .plum, bottom: .skirt, bottomInk: .purple))
        out.append(Cast(build: .man, hair: .long, hairInk: .ochre, top: .grey, bottom: .trousers, bottomInk: .blue))
        out.append(Cast(build: .man, hair: .short, hairInk: .plum, top: .grey, bottom: .trousers, bottomInk: .blue))
        return out
    }

    /// The five tones on the same man, short hair, trousers.
    public static var tones: [Cast] {
        Cast.Skin.allCases.map { s in
            Cast(build: .man, skin: s, hair: .short, hairInk: .plum, top: .ochre, bottom: .trousers, bottomInk: .plum)
        }
    }

    /// The five current roles, each with its own drawing.
    public static var presets: [Cast] {
        ["prospector", "partner", "dolly", "silas", "dancer"].compactMap { Cast.preset($0) }
    }

    /// Writes the sheets as PNG into `dir`: builds, hair, tones and presets as rows, and the woman's bob close up at 4x.
    public static func write(to dir: String) {
        let sets: [(String, [Cast])] = [("builds-p2.png", builds), ("hair-p2.png", hair),
                                        ("skin-p2.png", tones), ("presets-p2.png", presets)]
        for (name, casts) in sets {
            let r = row(casts)
            save(marks: r.marks, width: r.width, height: cellH, to: dir + "/" + name)
        }
        // the woman's bob close up: four times the study scale, the feet at the bottom of the frame
        let zoom: CGFloat = 4
        let closeW: CGFloat = 520, closeH: CGFloat = 600
        let bob = Cast(build: .woman, skin: .tone2, hair: .bob, hairInk: .plum, top: .purple, bottom: .skirt, bottomInk: .blue)
        let marks = CastDraw.marks(bob, pose: .stand, anchor: pt(closeW / 2, closeH - 60), facing: 1, dist: 0, t: 0,
                                   scale: studyScale * zoom)
        save(marks: marks, width: closeW, height: closeH, to: dir + "/bob-p2.png")
        // the two beards close up, the same way: the full beard and the goatee on the same man
        for (name, facial) in [("moustache-p3.png", Cast.Facial.moustache)] {
            let man = Cast(build: .man, skin: .tone2, hair: .short, hairInk: .plum, facial: facial, top: .grey,
                           bottom: .trousers, bottomInk: .plum)
            let beard = CastDraw.marks(man, pose: .stand, anchor: pt(closeW / 2, closeH - 60), facing: 1, dist: 0, t: 0,
                                       scale: studyScale * zoom)
            save(marks: beard, width: closeW, height: closeH, to: dir + "/" + name)
        }
    }

    static func save(marks: [Mark], width: CGFloat, height: CGFloat, to path: String) {
        guard let ctx = makeBitmap(width: Int(width), height: Int(height), aa: true) else { return }
        // world units are pixels here: the camera centres the image, and the bitmap is y-down
        render(ctx, size: CGSize(width: width, height: height),
               cam: Camera(cx: width / 2, cy: height / 2, w: width), marks: marks, opts: RenderOptions(stage: 9))
        if let img = ctx.makeImage() { writePNG(img, to: path) }
    }
}
