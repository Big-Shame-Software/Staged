import CoreGraphics
import Foundation

/// Going indoors (Phase 5 of the 1.0 features). There is no sitting: no figure sits anywhere.
///
/// An `enter` with `into` walks the actor to the door; the door opens as they go in, and once inside they are no longer
/// drawn. The next scene at that interior starts them at its door. At night, someone inside a house shows as a dark
/// silhouette in the lit window of that house, in the later outdoor scenes at that place.
public enum StageSeat {
    /// How long the door stays open around the moment the actor goes in (seconds before and after).
    public static let doorBefore = 0.5, doorAfter = 1.0

    /// The start and length of each action of a scene, per actor (seconds from the scene start).
    static func timings(_ scene: StageScene) -> [(action: StageAction, start: Double)] {
        var clock: [String: Double] = [:]
        var out: [(action: StageAction, start: Double)] = []
        for a in scene.actions {
            let start = clock[a.actor] ?? 0
            clock[a.actor] = start + max(0.01, a.seconds)
            out.append((a, start))
        }
        return out
    }

    /// Whether a house door is open at scene time t: while an actor goes in.
    public static func doorOpen(_ scene: StageScene, t: Double) -> Bool {
        for (a, start) in timings(scene) where !a.into.isEmpty {
            let end = start + max(0.01, a.seconds)
            if t >= end - doorBefore && t < end + doorAfter { return true }
        }
        return false
    }

    /// The actors who go into a house during this scene.
    public static func entered(_ scene: StageScene) -> Set<String> {
        Set(scene.actions.filter { !$0.into.isEmpty }.map { $0.actor })
    }

    /// Actors who came in from the previous scene: they start this scene at its door.
    public static func arrivals(_ scenes: [StageScene], _ i: Int) -> Set<String> {
        guard i > 0, scenes.indices.contains(i) else { return [] }
        let prev = scenes[i - 1]
        return Set(prev.actions.filter { $0.into == scenes[i].place.name }.map { $0.actor })
    }

    /// Actors inside a house at this place, from the scenes before scene i (they stay in until the reel says otherwise).
    public static func inside(_ scenes: [StageScene], _ i: Int) -> Set<String> {
        guard scenes.indices.contains(i) else { return [] }
        var out = Set<String>()
        for j in 0..<i where scenes[j].place.name == scenes[i].place.name { out.formUnion(entered(scenes[j])) }
        return out
    }

    /// Dark silhouettes in the lit window of a house (the pane is at plot + (70, -150), 60 across and high), one for each
    /// person inside: the head and the shoulders, on the sill, spread across the pane.
    public static func silhouettes(_ names: [String], plot: CGPoint) -> [Mark] {
        var out: [Mark] = []
        let cx = plot.x + 70, bottom = plot.y - 120
        let n = CGFloat(names.count)
        for j in names.indices {
            let x = cx + (CGFloat(j) - (n - 1) / 2) * (60 / max(1, n))
            out.append(M(ovalP(x, bottom - 24, 8, 8), fill: .plum, stroke: nil, layer: 6, sortY: 4000))
            out.append(M(polyP([pt(x - 13, bottom), pt(x - 13, bottom - 12), pt(x + 13, bottom - 12), pt(x + 13, bottom)]),
                         fill: .plum, stroke: nil, layer: 6, sortY: 4000))
        }
        return out
    }

    /// The reel's checks for entries: an `on` (there is no sitting), an `into` that names no place, an `into` outside a
    /// house, and `into` on a verb that is not enter.
    static func check(_ scenes: [StageScene], places: [String: PlaceSpec]) {
        // a house is drawn only in the open places; an outdoor cabin or hall has the cabin on the cliff there already
        for (name, place) in places.sorted(by: { $0.key < $1.key })
        where place.features.contains(where: { StageKit.resolveFeature($0)?.0 == "plot" }) && !StageKit.openKinds.contains(place.kind) {
            stageCastProblems.append("place \(name): a house is built only in a \(StageKit.openKinds.joined(separator: " or ")) place, so its plot is not used")
        }
        for sc in scenes {
            for a in sc.actions {
                if !a.on.isEmpty {
                    stageCastProblems.append("scene \(sc.id): on \"\(a.on)\" is not supported; no figure sits, so \(a.actor) stands")
                }
                if !a.into.isEmpty {
                    if places[a.into] == nil {
                        stageCastProblems.append("scene \(sc.id): \(a.actor) goes into \(a.into), which this reel does not have")
                    }
                    if StagePlay.resolveVerb(a.verb).0 != "enter" {
                        stageCastProblems.append("scene \(sc.id): into is for enter, and \(a.actor) does not enter")
                    }
                    if !sc.place.interior && !sc.place.features.contains("plot") {
                        stageCastProblems.append("scene \(sc.id): \(a.actor) goes into a house, and this place has no house (no plot)")
                    }
                }
            }
        }
    }
}
