import Foundation
import CoreGraphics

// The public face of the staging road for the Staged app: open a staging file, play its scenes in order, and draw any
// frame of any scene. The fallback log is the same log the headless commands print. the host and the lead content is not
// involved here: the road takes whatever staging file it is given.
public enum StageRunner {
    private static var scenes: [StageScene] = []
    private static var titles: [String] = []
    private static var skies: [StageSky] = []
    private static var reelTotal: Double = 0
    private static var house: HouseReel? = nil   // set while a house reel (staging/2 with framed places) is open
    /// Each scene's words (RT1), read once when a house reel opens; empty for other reels, which have no words.
    private static var wordClocks: [WordClock] = []
    /// The open house reel, for the step-through mode's words (SP1); nil for other reels.
    static var houseReel: HouseReel? { house }
    /// Whether the open reel is a house reel, so `image(…, width:)` applies (D-0047).
    public static var isHouse: Bool { house != nil }
    private static var reelIs12 = false   // a staging/1 reel (or an alias): its snow follows the reel clock (Phase 4)

    /// Opens a staging file. Returns the scene ids in file order, or throws with a readable message.
    /// A failed open leaves the level that was playing untouched. The message names the problem only, not the path.
    public static func open(_ path: String) throws -> [String] {
        stageFallbackLog.removeAll()
        stageCastProblems.removeAll()
        if HouseReel.peekIsHouseReel(path) {
            do {
                let reel = try HouseReel(path: path)
                house = reel
                wordClocks = (0..<reel.sceneCount).map { reel.wordClock(scene: $0) }
                scenes = []; titles = reel.sceneTitles; skies = []; reelTotal = 0; reelIs12 = false
                stageCastProblems += reel.problems
                stageFallbackLog += reel.fallbacks
                return reel.sceneIDs
            } catch {
                throw StageRunnerError(message: (error as? StageError)?.message ?? "the file could not be read as a staging file")
            }
        }
        let loaded: [StageScene]
        do {
            loaded = try StagePlay.load(path).scenes
        } catch {
            throw StageRunnerError(message: (error as? StageError)?.message ?? "the file could not be read as a staging file")
        }
        guard !loaded.isEmpty else { throw StageRunnerError(message: "the staging file has no scenes") }
        house = nil
        wordClocks = []
        scenes = loaded
        titles = sceneTitles(path)
        // the reel's sky block (staging/1.2) and the reel's length, which the sky's arc is measured against
        skies = []
        if let data = FileManager.default.contents(atPath: path),
           let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            // the snow moves only in staging/1 and staging/1.2 reels; the other alias keeps the fixed snow of older reels
            reelIs12 = [StageSkyBlock.format, "staging/1.2"].contains(top["format"] as? String ?? "")
            let parsed = StageSkyBlock.parse(top)
            skies = parsed.skies
            stageCastProblems += parsed.problems
            stageFallbackLog += parsed.fallbacks
        }
        reelTotal = loaded.reduce(0) { $0 + StagePlay.duration($1) }
        return scenes.map { $0.id }
    }

    /// The optional "title" of each scene, in file order ("" where a scene has none). Read beside the scene loader, so it
    /// does not change how a scene is drawn.
    private static func sceneTitles(_ path: String) -> [String] {
        guard let data = FileManager.default.contents(atPath: path),
              let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = top["scenes"] as? [[String: Any]] else { return [] }
        return list.map { $0["title"] as? String ?? "" }
    }

    /// The scene's title, or "" if it has none.
    public static func title(sceneIndex i: Int) -> String {
        titles.indices.contains(i) ? titles[i] : ""
    }

    /// A top-level text field of a staging file ("title", "credit"), or "" if absent. It never changes how a scene is drawn.
    public static func field(_ key: String, path: String) -> String {
        guard let data = FileManager.default.contents(atPath: path),
              let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return "" }
        return top[key] as? String ?? ""
    }

    /// Seconds a scene takes (its longest actor's action time).
    public static func duration(sceneIndex i: Int) -> Double {
        if let h = house { return h.duration(scene: i) }
        guard scenes.indices.contains(i) else { return 0 }
        return StagePlay.duration(scenes[i])
    }

    /// The frame of a scene at scene time t, or nil if it cannot be drawn. `clock` is the reel clock (time since the reel
    /// started): the reel's sky is drawn only when it is given. `width` sets a house reel's picture width (nil: the
    /// player's default); other reels ignore it (D-0039). In a house reel a shot holds the scene's own camera through
    /// its camera moves; nil (the scene's own shot) plays them (M5, D-0056).
    public static func image(sceneIndex i: Int, t: Double, shot: StageShot? = nil, clock: Double? = nil,
                             width: CGFloat? = nil) -> CGImage? {
        if let h = house { return h.image(scene: i, t: t, width: width ?? 1280, pans: shot == nil) }
        guard scenes.indices.contains(i) else { return nil }
        return StagePlay.image(scenes[i], t: t, shot: shot, clock: clock, sky: skies, reelTotal: reelTotal,
                               builtBefore: builtBefore(sceneIndex: i), animateSnow: reelIs12,
                               arrivals: StageSeat.arrivals(scenes, i), inside: StageSeat.inside(scenes, i))
    }

    /// The house parts standing before scene i: those built by the earlier scenes at the same place, and those the
    /// earlier scenes and this scene's "built" key start with. A pure function of the reel, so scrubbing agrees.
    public static func builtBefore(sceneIndex i: Int) -> Set<String> {
        guard house == nil, scenes.indices.contains(i) else { return [] }
        let place = scenes[i].place.name
        var out = Set<String>()
        for j in 0..<i where scenes[j].place.name == place {
            out.formUnion(StageHouse.builtBy(scenes[j]))
        }
        return out
    }

    /// Scene i's words and the warp of its clock (RT1). A reel with no words, or a scene out of range, has no spans.
    public static func wordClock(sceneIndex i: Int) -> WordClock {
        wordClocks.indices.contains(i) ? wordClocks[i] : WordClock(length: duration(sceneIndex: i), spans: [])
    }

    /// Seconds scene i takes on the player's clock at a reading speed. At Standard, exactly `duration(sceneIndex:)`.
    public static func duration(sceneIndex i: Int, speed: ReadingSpeed) -> Double {
        speed == .standard ? duration(sceneIndex: i) : wordClock(sceneIndex: i).shownLength(factor: speed.factor)
    }

    /// The scene time to draw for the player's time `shown` into scene i at a reading speed. At Standard, `shown`.
    public static func sceneTime(sceneIndex i: Int, shown: Double, speed: ReadingSpeed) -> Double {
        speed == .standard ? shown : wordClock(sceneIndex: i).sceneTime(shown, factor: speed.factor)
    }

    /// The player's time into scene i for a scene time, at a reading speed: the inverse of `sceneTime`.
    public static func shownTime(sceneIndex i: Int, sceneTime t: Double, speed: ReadingSpeed) -> Double {
        speed == .standard ? t : wordClock(sceneIndex: i).shown(t, factor: speed.factor)
    }

    /// The same moment of the film at another reading speed: the reel time `t` at `from` (in the scene playing there,
    /// at the same scene time) as a reel time at `to`. The picture doesn't move when the reading speed changes.
    public static func reelTime(_ t: Double, from: ReadingSpeed, to: ReadingSpeed) -> Double {
        guard from != to else { return t }
        let a = timeline(speed: from), b = timeline(speed: to)
        guard a.count > 0, b.count == a.count else { return t }
        let i = a.index(at: t)
        let scene = sceneTime(sceneIndex: i, shown: a.localTime(at: t), speed: from)
        let local = min(shownTime(sceneIndex: i, sceneTime: scene, speed: to), b.durations[i])
        return min(b.start(of: i) + local, b.total)
    }

    /// The film as one timeline at a reading speed, each scene at least a second long. At Standard, `timeline()`.
    public static func timeline(speed: ReadingSpeed) -> StageTimeline {
        StageTimeline(durations: (0..<(house?.sceneCount ?? scenes.count)).map { max(1, duration(sceneIndex: $0, speed: speed)) })
    }

    /// The film as one timeline: each scene at least a second long, the same rule the app's player uses.
    public static func timeline() -> StageTimeline {
        StageTimeline(durations: (0..<(house?.sceneCount ?? scenes.count)).map { max(1, duration(sceneIndex: $0)) })
    }

    /// The reel clock (time since the reel started) of scene i at its local time t.
    public static func reelTime(sceneIndex i: Int, localT t: Double) -> Double {
        timeline().reelClock(scene: i, local: t)
    }

    /// The frame at a reel time, drawn the way the player draws it: the scene playing there, its local time, and the
    /// reel clock. The app and StageRender both draw through here, so the same reel time gives the same picture.
    public static func frame(atReelTime c: Double, shot: StageShot? = nil) -> (image: CGImage?, scene: Int) {
        let tl = timeline()
        guard tl.count > 0 else { return (nil, 0) }
        let i = tl.index(at: c)
        return (image(sceneIndex: i, t: tl.localTime(at: c), shot: shot, clock: c), i)
    }

    /// The distinct licences of the drawings the open reel uses (a house reel's catalogue drawings), in first-use
    /// order; empty for a staging/1 reel.
    public static var licences: [String] { house?.licences ?? [] }

    /// Every fallback logged so far, in order (verbs and words replaced or dropped, and the print choices).
    public static var fallbackLog: [String] { stageFallbackLog }
    /// The problems in the cast blocks of the last file opened (an unknown trait value, for one): the reel still plays.
    public static var castProblems: [String] { stageCastProblems }
}

public struct StageRunnerError: Error {
    public let message: String
}
