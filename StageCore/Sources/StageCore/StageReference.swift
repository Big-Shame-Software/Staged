import Foundation

// The reference for writing a reel, and the check a builder runs on one (StageRender --reference, StageRender --check).
// The word lists come from the engine's own tables, so the reference cannot drift from what the drawing accepts. The
// short notes beside the lists (what a prop looks like, what an anchor is for) are kept here, beside the list they describe.

public enum StageReference {

    /// The result of checking one reel. `problems` must be fixed: the reel will not play as the writer meant. `fallbacks`
    /// are words the app replaces or drops, and the reel still plays; each is listed so the writer can choose a known word.
    public struct Check {
        public let problems: [String]
        public let fallbacks: [String]
        public let scenes: Int
    }

    static let anchorNotes: [(name: String, meaning: String)] = [
        ("off-left", "just off the left edge of the picture; where a person starts or leaves"),
        ("off-right", "just off the right edge of the picture"),
        ("edge", "the edge of the ground at the left of an outdoor place"),
        ("door", "the cabin door, or the door of a room"),
        ("window", "the window"),
        ("cabin-floor", "the floor just inside the cabin door"),
        ("cliff-top", "the top of the cliff, where a person stands before the cabin"),
        ("stove", "the stove"),
        ("table", "the middle of the table"),
        ("table-top", "the top of the table, for props set on it"),
        ("boot-plate", "the plate at the left end of the table"),
        ("fork-at", "the place on the table where a fork can stand"),
        ("roll-at", "the place on the table where a bread roll can sit"),
        ("bar", "the bar"),
        ("dance-floor", "the middle of the dance floor"),
        ("dance-1", "the first dancer's place on the dance floor"),
        ("dance-2", "the second dancer's place on the dance floor"),
        ("dance-3", "the third dancer's place on the dance floor"),
        ("sluice", "the sluice box at the claim"),
        ("stake", "the claim stake"),
        ("mine-door", "the mine entrance"),
    ]

    static let propNotes: [(name: String, look: String)] = [
        ("fork", "a fork standing on the table"),
        ("chicken", "an Emberley chicken, about a man's height, wearing a brim hat"),
        ("roll", "a small bread roll"),
        ("boot", "a boot on a plate"),
    ]

    static let gagNotes: [(kind: String, look: String)] = [
        ("tilt", "a group of things turns about a point, slowly, and holds"),
        ("seen-as", "one person is drawn as a prop for a set time, then drawn as themselves again"),
        ("prop-puppet", "props bob up and down on the spot, one after another"),
    ]

    /// Every word, and what it is for, as one Markdown document. The generated reference in the guide is this text.
    public static func markdown() -> String {
        var out: [String] = []
        out.append("This reference is generated from the engine by `StageRender --reference`. Do not edit it by hand.")
        out.append("")
        out.append("### Reel fields")
        out.append("")
        out.append("- **title**: the reel's title, shown in the list of reels.")
        out.append("- **credit**: the line under the title: what the reel is based on, or who made it.")
        out.append("- **film**: optional. The name of a film, shown in italics in Help ▸ Credits.")
        out.append("- **places**: named places. Each name is used by the scenes (see Places).")
        out.append("- **scenes**: the scenes, in order (see Scene fields).")
        out.append("- **format**: `staging/1`. The older names `staging/1.1` and `staging/1.2` still read as aliases of it.")
        out.append("- **sky**: optional, and only in a reel named `staging/1` (see Sky below).")
        out.append("")
        out.append("### Places")
        out.append("")
        out.append("- **name**: the place's name. The key in `places` is the name the scenes use.")
        out.append("- **interior**: `true` for a room, `false` for outdoors.")
        out.append("- **kind**: `cabin`, `hall`, `pass` or `claim`. A `pass` or a `claim` always draws outdoors; any other kind draws indoors or outdoors by `interior`.")
        out.append("- **material**: `log`, `plank`, `stone` or `rock`: the walls, or the rock outdoors.")
        out.append("- **ground**: `snow`, `plank`, `rock`, `earth` or `grass`.")
        out.append("- **weather**: `clear`, `snow` or `storm`. Drawn outdoors only; indoors the snow shows in the window.")
        out.append("- **time**: `day`, `dusk` or `night`. `night` draws the outdoor sky dark, with a darker band along the horizon and darker grass, and an exterior house's windows lit; an interior window shows the night sky. `dusk` gives the outdoor sky a peach tint. `day` is the default look.")
        out.append("- **features**: a list of feature words (below). Each one is placed in the order given.")
        out.append("")
        out.append("Feature words:")
        out.append("")
        for f in StageKit.knownFeatures {
            let others = StageKit.featureMeaning.filter { $0.value == f }.map { $0.key }.sorted()
            let extra = others.isEmpty ? "" : " Also read as: " + others.map { "`\($0)`" }.joined(separator: ", ") + "."
            out.append("- `\(f)`.\(extra)")
        }
        out.append("")
        out.append("Materials: " + StageKit.knownMaterials.map { "`\($0)`" }.joined(separator: ", ") + ". Grounds: " + StageKit.knownGrounds.map { "`\($0)`" }.joined(separator: ", ") + ".")
        out.append("")
        out.append("### Scene fields")
        out.append("")
        out.append("- **id**: the scene's name. Each one is different within the reel.")
        out.append("- **title**: optional. Shown in the list of scenes.")
        out.append("- **beat**: optional. A number for your own order; the app does not use it.")
        out.append("- **place**: the name of a place in `places`.")
        out.append("- **actors**: people in the scene, each with a look (below). Names are yours to choose.")
        out.append("- **start**: where each actor begins: a named spot, or `[x, y]`.")
        out.append("- **actions**: what the actors do, in order (see Action fields).")
        out.append("- **props**: things on the scene: `id`, `prop` (below), and `at` (a named spot).")
        out.append("- **shot**: `close` frames the scene tight. Anything else draws the middle shot. The Shot control in the app can override it.")
        out.append("- **door**: optional. `open` and `close` are the seconds the door opens and shuts; `fade` (default 1.5) is how long the snow in the doorway takes to fade after it shuts.")
        out.append("- **gags**: optional. Built-in effects (below).")
        out.append("")
        out.append("A scene lasts as long as its busiest actor's actions added together.")
        out.append("")
        out.append("### Action fields")
        out.append("")
        out.append("- **actor**: one of the scene's actors.")
        out.append("- **verb**: one of the verbs below.")
        out.append("- **to**: a named spot, or `[x, y]`.")
        out.append("- **seconds**: how long the action takes. Default 3, and at most \(Int(StagePlay.maxActionSeconds)).")
        out.append("")
        out.append("### Verbs")
        out.append("")
        for v in StageKit.knownVerbs {
            let others = StageKit.verbMeaning.filter { $0.value == v && $0.key != v }.map { $0.key }.sorted()
            let extra = others.isEmpty ? "" : " Also read as: " + others.map { "`\($0)`" }.joined(separator: ", ") + "."
            out.append("- `\(v)`.\(extra)")
        }
        out.append("")
        out.append("A verb the app does not know is walked instead, and logged.")
        out.append("")
        out.append("### Looks")
        out.append("")
        for name in StagePerson.looks.keys.sorted() {
            out.append("- `\(name)`")
        }
        out.append("")
        out.append("### Cast traits")
        out.append("")
        out.append("An actor's value is a look name, or an object with a `cast` block of traits, for example")
        out.append("`\"mira\": { \"cast\": { \"build\": \"woman\", \"hair\": \"bob\", \"bottom\": \"skirt\" } }`.")
        out.append("A trait left out takes its default. An unknown value is reported by `--check`; the reel still plays with the default.")
        out.append("Reels that use a `cast` block name the format `\(CastReel.format)` in their `format` field.")
        out.append("")
        for t in CastReel.traitList {
            out.append("- `\(t.name)`: \(t.values); default `\(t.fallback)`")
        }
        out.append("")
        out.append("### Props")
        out.append("")
        for p in propNotes { out.append("- `\(p.name)`: \(p.look).") }
        out.append("")
        out.append("### Named spots")
        out.append("")
        out.append("Names a scene can use for `start`, `to`, and a prop's `at`. A name the place does not have is dropped and logged; the rest of the scene still plays.")
        out.append("")
        for a in anchorNotes { out.append("- `\(a.name)`: \(a.meaning).") }
        out.append("")
        out.append("### Sky")
        out.append("")
        out.append("A reel named `\(StageSkyBlock.format)` may give a `sky` list. Each object is drawn behind every outdoor scene it covers, and moves along an arc across the whole reel, so it carries across the scene cuts.")
        out.append("")
        out.append("- **object**: \(StageSkyBlock.objects.map { "`\($0)`" }.joined(separator: ", ")).")
        out.append("- **shape**: \(StageSkyBlock.shapes.map { "`\($0)`" }.joined(separator: ", ")); the default is `full`.")
        out.append("- **from**, **to**: a spot: \(StageSkyBlock.spots.map { "`\($0)`" }.joined(separator: ", ")). The object moves from `from` to `to` over the reel. The default is `low-left` to `low-right`.")
        out.append("- **over**: `reel` (every scene; the default), or a list of scene ids.")
        out.append("")
        out.append("A word the app does not know is matched to a close one and logged; a word with no close match is reported by `--check`, and that object is not drawn. The sky is drawn in outdoor places only.")
        out.append("")
        out.append("### Builds")
        out.append("")
        out.append("A reel named `staging/1` may build a house, one part at a time, with the `build` verb:")
        out.append("")
        out.append("- **verb**: `build`. Also read as `construct` and `frame`. Not the same as the cast trait `build`, which sets a person's shape.")
        out.append("- **what**: `house`.")
        out.append("- **parts**: the parts, in the order they are built: \(StageHouse.parts.map { "`\($0)`" }.joined(separator: ", ")).")
        out.append("- **at**: the place's `plot` spot (a `pass` or `claim` place with the feature `plot`).")
        out.append("- **seconds**: the whole build. The builder walks to the plot for a quarter of it, then works on each part in turn, walking from one part's spot to the next. The walls take the place's `material`: log, plank or stone.")
        out.append("")
        out.append("A part a scene starts with, or one an earlier scene in the same place built, stands at the start of the scene. A scene can also start with parts standing under a `built` key, which names the place and its parts, for example `built` with the place's own name, such as `yard`, and the parts `walls` and `roof`.")
        out.append("")
        out.append("### Animals and extras")
        out.append("")
        out.append("- **a dog**: an actor may be `{ \"kind\": \"dog\" }` instead of a look or a cast block. There is one dog look. Its verbs are walk, stand and `wag` (the tail swings); a sit is drawn standing. Eat, take, give, fight and use are for people: `--check` reports them for a dog.")
        out.append("- **extras**: a scene may list `extras`, drawn in the picture. `{ \"kind\": \"birds\", \"count\": 3, \"every\": 40 }` sends a flock of gulls across the sky every 40 seconds (outdoor places only). A scene's birds entries have at most \(StagePlay.maxBirds) birds between them, and flocks are at least \(Int(StagePlay.minBirdInterval)) second apart. A scene has one smoke, a build lists each part once, and a place lists each feature once (two stools). `{ \"kind\": \"smoke\", \"from\": \"chimney\" }` sends smoke up from the built chimney of a house.")
        out.append("- **snow**: in a reel named `staging/1`, the snow falls on the reel clock; in older reels it is a fixed picture.")
        out.append("")
        out.append("### Going indoors")
        out.append("")
        out.append("- **sit**: nothing sits. A sit is drawn standing; the verb is kept so older reels still read. A sit with `on` is reported by `--check`.")
        out.append("- **enter** with `into`: an interior place. On a `pass` or `claim` place with a house (the feature `plot`), the actor walks to the door (`to` `door`), the door opens as they go in, and they are no longer drawn once inside.")
        out.append("- **arriving**: if the very next scene is at that interior, the actor starts at its door, unless the scene's `start` says otherwise.")
        out.append("- **the window**: at night, someone inside a house shows as a dark silhouette in the lit window of that house, in the later outdoor scenes at that place. Nothing takes them out again yet.")
        out.append("")
        out.append("### Gags")
        out.append("")
        out.append("- **tilt**: `gag` `tilt`, `target` `cabin` (outdoors) or `room` (indoors), `from` (seconds), `period` (seconds to ease), `angle` (radians; `0.1` is a slight lean), `pivot` `[x, y]`.")
        out.append("- **seen-as**: `gag` `seen-as`, `actor`, `as` (a prop name), `from` and `to` (seconds).")
        out.append("- **prop-puppet**: `gag` `prop-puppet`, `props` (prop names), `at` (one named spot per prop), `from`, `period`, `amp` (pixels).")
        out.append("")
        out.append("### Shots")
        out.append("")
        out.append("- `close`: tight on the middle of the scene.")
        out.append("- `middle`: the usual view, and the default for any other value.")
        out.append("- `wide` is not written in a reel; the app's Shot control shows it.")
        out.append("")
        return out.joined(separator: "\n")
    }

    /// Checks one reel file: its structure (`problems`), then a load and a draw of every scene (its fallbacks).
    public static func check(_ path: String) -> Check {
        guard let data = FileManager.default.contents(atPath: path) else {
            return Check(problems: ["the file cannot be read"], fallbacks: [], scenes: 0)
        }
        guard let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return Check(problems: ["the file is not a JSON object"], fallbacks: [], scenes: 0)
        }
        var problems: [String] = []
        // the cast problems are found while the file loads (below); the shared reader gives the same actors as the loader
        var placeholders: [String] = []   // names the kit does not draw: drawn as a plain dome, so a fallback, not a problem
        let scenes = top["scenes"] as? [[String: Any]] ?? []
        if scenes.isEmpty { problems.append("the reel has no scenes") }
        var seen = Set<String>()
        for (i, s) in scenes.enumerated() {
            let id = s["id"] as? String ?? ""
            let label = id.isEmpty ? "scene \(i + 1)" : "scene \(id)"
            if id.isEmpty { problems.append("\(label): no id") }
            if seen.contains(id) { problems.append("\(label): the id is used by another scene") }
            seen.insert(id)
            let actors = CastReel.actorLooks(s["actors"] as? [String: Any] ?? [:], label: label, quiet: true)
            for (actor, look) in actors where StagePerson.looks[look] == nil && CastReel.cast(fromKey: look) == nil && look != "dog" {
                problems.append("\(label): actor \(actor) has the look \(look), which is not one of \(StagePerson.looks.keys.sorted().joined(separator: ", "))")
            }
            for actor in (s["start"] as? [String: Any] ?? [:]).keys where actors[actor] == nil {
                problems.append("\(label): start names \(actor), who is not an actor in this scene")
            }
            for a in s["actions"] as? [[String: Any]] ?? [] {
                let actor = a["actor"] as? String ?? ""
                if actors[actor] == nil { problems.append("\(label): an action names \(actor), who is not an actor in this scene") }
            }
            for p in s["props"] as? [[String: Any]] ?? [] {
                let name = p["prop"] as? String ?? ""
                if !propNotes.contains(where: { $0.name == name }) {
                    placeholders.append("\(label): prop \(name) is drawn as a plain placeholder dome; \(propNotes.map { $0.name }.joined(separator: ", ")) are drawn")
                }
            }
            for g in s["gags"] as? [[String: Any]] ?? [] {
                let kind = g["gag"] as? String ?? ""
                switch kind {
                case "tilt":
                    let target = g["target"] as? String ?? ""
                    if target != "cabin" && target != "room" { problems.append("\(label): tilt target must be cabin or room, not \(target)") }
                case "seen-as":
                    let actor = g["actor"] as? String ?? ""
                    if actors[actor] == nil { problems.append("\(label): seen-as names \(actor), who is not an actor in this scene") }
                    let shape = g["as"] as? String ?? ""
                    if !propNotes.contains(where: { $0.name == shape }) { placeholders.append("\(label): seen-as shape \(shape) is drawn as a plain placeholder dome") }
                case "prop-puppet":
                    let props = g["props"] as? [String] ?? []
                    let at = g["at"] as? [String] ?? []
                    for name in props where !propNotes.contains(where: { $0.name == name }) {
                        placeholders.append("\(label): prop-puppet prop \(name) is drawn as a plain placeholder dome")
                    }
                    if at.count < props.count { problems.append("\(label): prop-puppet has \(props.count) props but \(at.count) spots") }
                default:
                    problems.append("\(label): gag \(kind) is not one of \(gagNotes.map { $0.kind }.joined(separator: ", "))")
                }
            }
            if let d = s["door"] as? [String: Any], (d["open"] as? Double) == nil || (d["close"] as? Double) == nil {
                problems.append("\(label): door needs open and close, in seconds")
            }
        }
        var fallbacks: [String] = []
        do {
            let ids = try StageRunner.open(path)
            problems += StageRunner.castProblems
            for (i, _) in ids.enumerated() where StageRunner.image(sceneIndex: i, t: max(0.5, StageRunner.duration(sceneIndex: i) / 2)) == nil {
                problems.append("scene \(i + 1) could not be drawn")
            }
            // "fallback:" lines are words the writer chose that the app replaced or dropped; "print:" lines are the kit's own
            // print choices (a material it draws another way), which are notes, not mistakes in the reel.
            for f in StageRunner.fallbackLog where f.hasPrefix("fallback:") && !fallbacks.contains(f) { fallbacks.append(f) }
        } catch {
            problems.insert("the app will not open the file: \((error as? StageRunnerError)?.message ?? "\(error)")", at: 0)
        }
        return Check(problems: problems, fallbacks: placeholders + fallbacks, scenes: scenes.count)
    }
}
