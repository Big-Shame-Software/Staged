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
        /// Things worth a look that are no mistake (a house reel's walk through a chair, a seat that was taken); printed, never counted.
        public var notes: [String] = []
    }

    /// The named spots, grouped by the kind of place that has them. `needs` is the feature a spot comes with ("" when the
    /// place always has it). Kept in step with the anchors StageKit.build sets for each kind of place.
    static let anchorGroups: [(heading: String, spots: [(name: String, meaning: String, needs: String)])] = [
        ("Every place", [
            ("off-left", "just off the left edge of the picture; where a person starts or leaves", ""),
            ("off-right", "just off the right edge of the picture", ""),
            ("edge", "the left of the picture, on the ground", ""),
        ]),
        ("A room (`interior` `true`, kind `cabin` or `hall`)", [
            ("door", "the door of the room; without the feature `door`, a spot at the right of the room", ""),
            ("stove", "the stove", "stove"),
            ("table", "the floor in front of the middle of the table", "table"),
            ("table-top", "the top of the table, for props set on it", "table"),
            ("boot-plate", "the plate at the left end of the table", "table"),
            ("fork-at", "the place on the table where a fork can stand", "table"),
            ("roll-at", "the place on the table where a bread roll can sit", "table"),
            ("stool", "the first stool", "stool"),
            ("stool-2", "the second stool, when the place lists `stool` twice", "stool"),
            ("window", "the window", "window"),
            ("bar", "the bar", "bar"),
            ("dance-floor", "the middle of the dance floor", "dance-floor"),
            ("dance-1", "the first dancer's place on the dance floor", "dance-floor"),
            ("dance-2", "the second dancer's place on the dance floor", "dance-floor"),
            ("dance-3", "the third dancer's place on the dance floor", "dance-floor"),
        ]),
        ("Outside a cabin (`interior` `false`, kind `cabin` or `hall`)", [
            ("cliff-top", "the top of the cliff, where a person stands before the cabin", ""),
            ("cabin-floor", "the cliff top under the middle of the cabin", ""),
            ("door", "the cabin door", "door"),
            ("window", "the cabin window", "window"),
        ]),
        ("A pass or a claim (kind `pass` or `claim`)", [
            ("plot", "the plot where a house is built", "plot"),
            ("door", "the door of the house on the plot", "plot"),
            ("path-0", "the foot of the slope; `path-1` to `path-4` go up it, left to right", "slope"),
            ("mine-door", "the mine entrance", "mine"),
            ("sluice", "the sluice box", "sluice"),
            ("stake", "the claim stake", "stake"),
        ]),
    ]

    /// Every named spot, once (the anchorGroups flattened).
    static var anchorNames: [String] {
        var seen = Set<String>()
        return anchorGroups.flatMap { $0.spots.map { $0.name } }.filter { seen.insert($0).inserted }
    }

    /// What each preset look is drawn as. Every name in StagePerson.looks has one (ReferenceTests).
    static let lookNotes: [String: String] = [
        "prospector": "a man in an ochre tunic, with a battered ochre brim hat and a short beard",
        "partner": "a big man, 1.6 times the usual height, in a grey tunic, with a grey fur cap and a thick grey beard",
        "dolly": "a figure in a dark plum tunic, with a red pointed cap and a blue feather",
        "silas": "a figure in a grey tunic, with a red pointed cap and a blue feather",
        "dancer": "a figure in a blue tunic, with a red pointed cap and a blue feather, a little shorter than the others",
    ]

    static let propNotes: [(name: String, look: String)] = [
        ("fork", "a fork standing on the table"),
        ("chicken", "a chicken, about a man's height, wearing a brim hat"),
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
        out.append("- **actors**: who is in the scene: a name you choose for each, and a cast block, a preset look or a dog (see Actors).")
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
        out.append("- **to**: a named spot, or `[x, y]`. Every action needs one, `stand` included; an action with no spot is not acted.")
        out.append("- **at**: the same as `to`. Use one or the other.")
        out.append("- **seconds**: how long the action takes. Default 3, and at most \(Int(StagePlay.maxActionSeconds)).")
        out.append("- **into**: for `enter` only. An interior place the actor goes into (see Going indoors).")
        out.append("- **what**, **parts**: for `build` only (see Builds).")
        out.append("- **on**: not used. Nothing sits, so a `sit` with `on` is reported by `--check`.")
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
        out.append("### Actors")
        out.append("")
        out.append("An actor is one of three things: a person made from a `cast` block (below), one of the preset looks, or a dog (see Animals and extras). The names are yours to choose. For a person of your own, use a cast block.")
        out.append("")
        out.append("### Cast traits")
        out.append("")
        out.append("A person made from traits, for example")
        out.append("`\"mira\": { \"cast\": { \"build\": \"woman\", \"hair\": \"bob\", \"bottom\": \"skirt\" } }`.")
        out.append("A trait left out takes its default. An unknown value is reported by `--check`; the reel still plays with the default.")
        out.append("Reels that use a `cast` block name the format `\(CastReel.format)` in their `format` field.")
        out.append("")
        for t in CastReel.traitList {
            out.append("- `\(t.name)`: \(t.values); default `\(t.fallback)`")
        }
        out.append("")
        out.append("Any build takes any hair, bottom and hat. A `child` is drawn at about three quarters of the height of the other builds, before `scale`. A `moustache` on a `woman` or a `child` is reported by `--check`, and the person is drawn without one. A cast person's poses for eat, take, give, fight, use and build are drawn with elbows and hands.")
        out.append("")
        out.append("To see the traits drawn, run `StageRender --cast-sheet <folder>`. It writes pictures of every build, the hair styles, the five skin tones, the moustache and the preset looks into that folder.")
        out.append("")
        out.append("### Preset looks")
        out.append("")
        out.append("The preset looks are the people of *The Cabin on the Cliff*, drawn in their own way. An actor's value is the look's name, for example `\"sam\": \"prospector\"`. They do not take traits. Their poses for the actions are simpler than a cast person's.")
        out.append("")
        for name in StagePerson.looks.keys.sorted() {
            out.append("- `\(name)`: \(lookNotes[name] ?? "a preset look").")
        }
        out.append("")
        out.append("A look name the app does not know is reported by `--check`.")
        out.append("")
        out.append("### Props")
        out.append("")
        for p in propNotes { out.append("- `\(p.name)`: \(p.look).") }
        out.append("")
        out.append("### Named spots")
        out.append("")
        out.append("Names a scene can use for `start`, `to`, and a prop's `at`. Which spots a scene has depends on its place: its kind, whether it is `interior`, and its features. A spot the place does not have is dropped and logged, and the rest of the scene still plays, so check the list for your kind of place.")
        out.append("")
        out.append("In place of a name you can give a point, `[x, y]`. `x` runs from left to right: `off-left` is at -260 and `off-right` at 2300. `y` runs from top to bottom, and the ground line is at \(Int(StageKit.horizon)). A gag's `pivot` uses the same points.")
        for g in anchorGroups {
            out.append("")
            out.append("\(g.heading):")
            out.append("")
            for a in g.spots {
                let needs = a.needs.isEmpty ? "" : " Needs the feature `\(a.needs)`."
                out.append("- `\(a.name)`: \(a.meaning).\(needs)")
            }
        }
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
        out.append("A part an earlier scene in the same place built stands at the start of the scene. A scene can also start with parts already standing, under a `built` key. It names the scene's own place, and lists the parts. For a scene whose place is `yard`:")
        out.append("")
        out.append("```json")
        out.append("\"built\": { \"yard\": [\"base\", \"walls\", \"roof\"] }")
        out.append("```")
        out.append("")
        out.append("A part that is not in the list above is dropped and logged.")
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
        out.append("A scene's `gags` is a list. Times are seconds from the start of the scene.")
        out.append("")
        out.append("- **tilt**: things turn about a point, ease to an angle, and hold it to the end of the scene. `target` is `cabin` (the cabin, outside a cabin) or `room` (the whole room, indoors). `pivot` is the point they turn about, `[x, y]` (see Named spots). `angle` is in radians: `0.07` is a slight lean, and a minus value leans the other way. `from` (default 0) is when the turn starts, and `period` (default 1) is how long it takes to reach `angle`.")
        out.append("")
        out.append("```json")
        out.append("{ \"gag\": \"tilt\", \"target\": \"cabin\", \"pivot\": [1280, 1250], \"angle\": 0.07, \"from\": 2, \"period\": 3 }")
        out.append("```")
        out.append("")
        out.append("- **seen-as**: one actor is drawn as a prop from `from` to `to`, then as themselves again. `actor` is one of the scene's actors, and `as` is a prop name (see Props).")
        out.append("")
        out.append("```json")
        out.append("{ \"gag\": \"seen-as\", \"actor\": \"sam\", \"as\": \"chicken\", \"from\": 0, \"to\": 6 }")
        out.append("```")
        out.append("")
        out.append("- **prop-puppet**: props bob up and down on the spot, one after another, from `from` to the end of the scene. `props` lists prop names, and `at` gives one named spot for each, in the same order. `period` (default 1) is the seconds for one bob, and `amp` (default 10) is how high they bob, in the same units as `[x, y]`.")
        out.append("")
        out.append("```json")
        out.append("{ \"gag\": \"prop-puppet\", \"props\": [\"fork\", \"roll\"], \"at\": [\"fork-at\", \"roll-at\"], \"from\": 0, \"period\": 1.2, \"amp\": 10 }")
        out.append("```")
        out.append("")
        out.append("### Shots")
        out.append("")
        out.append("- `close`: tight on the middle of the scene.")
        out.append("- `middle`: the usual view, and the default for any other value.")
        out.append("- `wide` is not written in a reel; the app's Shot control shows it.")
        out.append("")
        out += houseReelSection()
        return out.joined(separator: "\n")
    }

    /// The house reels' part of the reference (a `staging/2` reel with framed places), from the loader's own tables.
    static func houseReelSection() -> [String] {
        func list(_ xs: [String]) -> String { xs.map { "`\($0)`" }.joined(separator: ", ") }
        var out: [String] = []
        out.append("### House reels (`staging/2`)")
        out.append("")
        out.append("A reel named `\(HouseReel.format)` whose places have a `frame` is a house reel: HouseStyle's world, with drawings from a catalogue. A `staging/2` reel with no framed place is read as before. Every field is checked: an unknown field is reported and ignored, a bad item is left out and reported, and a reel with no scene that can be drawn does not open.")
        out.append("")
        out.append("- **format**: `\(HouseReel.format)`. **title**, **credit**, **needs**: text. **places**, **scenes**: below. **opening** and **notes** are under Text on screen. **rights** and the `mark` and `marks` fields are under Marks and rights.")
        out.append("- **catalogue**: a folder holding `recipes/`, relative to the reel file. Without it, the folders the app has set are searched in order.")
        out.append("- **a drawing** is named by `use`, as `production/source/name` (for example `turk-street/cast/tai`): lower case letters, digits and hyphens, three names. Anything else is refused. A missing drawing is reported and its item left out.")
        out.append("- **licence**: a drawing may carry the licence and credit of the story it comes from. The app lists the distinct licences of every drawing the reel uses, pieces, actors and held props alike.")
        out.append("")
        out.append("Places: \(list(HouseReel.placeKeys)).")
        out.append("")
        out.append("- **frame**: \(list(HouseReel.frames)); the default is `open`.")
        out.append("- **time**: \(list(HouseReel.times)); the default is `day`. A scene may give its own `time`.")
        out.append("- **env**, **room**, **rain**, **snowfall**: as HouseStyle's scenes write them (the water, road and kerb of an outdoor place, the wall, floor and openings of a room, the weather).")
        out.append("")
        out.append("Scene fields: \(list(HouseReel.sceneKeys)). An `id` is different within the reel.")
        out.append("")
        out.append("- **camera**: `{ \"x\": 360, \"y\": 1360, \"w\": 880 }`, or `{ \"fit\": [ids] }` (with an optional `pad`), where an id names a piece or an actor. The picture shows exactly what the camera frames, in its own shape, as HouseStyle composes it.")
        out.append("- **pieces**: things that stand still. Keys: \(list(HouseReel.pieceKeys)). `x` is the drawing's left edge and `y` its ground line, in world units (a grown-up is about 115 tall). `on` names another piece's `id` and stands on its outline, `sink` units into it. `far` is read and changes nothing in the house style; HouseStyle's scenes write it for things in the distance.")
        out.append("- **actors**: a name for each, and a block with \(list(HouseReel.actorKeys)). `use` is any drawing: a person, a figure or an animal. `holds` is `{ \"use\": …, \"hand\": \"near\" or \"far\", \"glow\": … }` and is for people only.")
        out.append("- **head** on a piece or an actor that is a person: fields that change that person's house head for this item alone, over their drawing's own. `skin` is \(list(HouseRecipeDraw.skins.keys.sorted())); `top` is \(list(HouseHead.tops)); `moustache` and `child` are true or false; `colour` is a fedora's or a crown's own colour, `#rrggbb`; `hair` is only `\"grey\"`, grey hair and moustache under hats that stay black; `scar` true draws a short scar from the hairline down across the temple, on the side away from the gaze; `beard` is `\"short\"` or `\"full\"`, in the hair's colour (grey when the hair is). `top` may also be `\"own\"`, a principal's own head, with an `own` block: `shapes`, a list of 1 to \(HouseOwnHead.maxShapes) `{ \"layer\", \"ink\", \"d\" }`, and optional `about` (text) and `bald` (true or false). Shapes are in the head's own units: centre 0, 0, radius 9.5, facing right, y down, mirrored with the person, within x ±24 and y from -32 to 20. `d` is an absolute SVG path of `M`, `L`, `Q`, `C` and `Z` only, with at most \(HouseOwnHead.maxPoints) coordinate pairs across all the shapes. `layer` is `behind` (drawn before the face) or `over` (the default, drawn after it); `ink` is `hair` (the default, black or grey), `hat` (black) or `colour` (the head's own `colour`, which it then needs). A head with a bad field is reported and ignored.")
        out.append("- **start**: each actor's place: `[x, y]`, or `{ \"on\": a piece's id, \"x\": … }` to stand on that piece's outline.")
        out.append("- **actions**: in order for each actor, with \(list(HouseReel.actionKeys)). `seconds` defaults to \(Int(HouseReel.defaultSeconds)) and is at most \(Int(StagePlay.maxActionSeconds)). `facing` is `left` or `right`.")
        out.append("")
        out.append("A verb is read by meaning, as in `staging/1`. One that reads as `walk`, `enter` or `run` walks from where the actor is to `to`, in a straight line over `seconds`, facing the way it goes; `sit`, `take` and `give` are below; every other verb stands where the actor is, in the action's `pose`. Walk at about \(Int(HouseReel.pace)) units a second, as house reels do: a walk's `seconds` is its distance divided by \(Int(HouseReel.pace)). `--check` notes a walk or an enter below half or above double that pace. An actor keeps its last pose and facing after its last action. A scene lasts as long as its busiest actor's actions added together, and at least 1 second.")
        out.append("")
        out.append("**Poses hold and ease.** An actor keeps its pose until another action gives it one, and a pose change eases in over \(HouseReel.poseEase) seconds (a pose at time 0 is there at once). `stand` with no pose stands upright; `use`, `eat`, `fight`, `build` and `wag` change the pose only if they give one. A walk that starts from a pose first stands up in place for \(HouseReel.poseEase) seconds, as part of its `seconds`, and stops by easing out of its stride into the next pose. The foot on the ground stays where it landed, and the other leg lifts its knee as it swings through. An arm whose hand holds a prop keeps its angle through the stand-up and the walk, swaying a little, so a torch held up stays up.")
        out.append("")
        out.append("- **sit**: `on` is a piece's `id`, or `ground`. With a piece, the actor walks to it, turns to face as the piece does (or as `facing` says) and sits. Drawings under `interiors`, and props that are not under `cast`, `settings` or `animals`, are seats; so is any drawing with a `seats` block. With no block, the sitter stands on the seat piece's ground line, hips over the middle of its drawing, and a second sitter on a seat that is taken sits on the ground in front of it, and a note says so."
            + " With a block (FORMAT-2 §20), the hips go at the seat's point and the feet on its `feet` line (the drawing's ground when it has none), facing the seat's `face`, mirrored with the piece (or as `facing` says); standing up from a seat whose `feet` line is above the drawing's ground puts the feet down on the ground at the same place, eased over the stand-up, unless the seat has `step: true` (its `feet` line is a surface to stand on, such as a throne's step), which keeps them there; a walk up to a seat whose `feet` line is above the ground is drawn just over the piece all the way, so the walker never passes behind it; the sitter is drawn just over the piece, or just under it when the seat is `inside`, sorted at the piece's ground line so a lifted sitter never goes behind it. Sitters take seat 1, then the next free seat; when every seat is taken they sit on the ground in front, and a note says so. `seat` (a whole number from 1) asks for one seat; when it is taken they take the next free seat, and a note says so. `--check` reports a `seat` with no `on`, out of range, or on a piece without seats, and the sit plays as if it had none; it notes a seat whose top is more than \(Int(HouseReel.seatTolerance)) units from where the sit pose puts the thighs. A sit `on` a vehicle actor (something that drives) is reported; place the vehicle as a piece to sit in it. A drawing whose block is wrong, or has `face: front` (not supported yet), is refused. With no `on`, or `ground`, the actor sits where it is, in the `sit` pose or the action's `pose`. A seated actor stays seated through actions that give no pose, and stands up before it walks.")
        out.append("- **take**: `what` is a piece's `id`: an `interiors` or prop drawing with no `variant`, held by no one. If the actor's hip is farther than \(Int(HouseReel.takeReach)) units from the middle of the piece it first walks to it (a seated actor does not walk, and so must be within reach). Over the last \(HouseReel.reachSeconds) second(s) the near hand (a reach always uses the near arm) goes to the prop's grip, leaning or crouching if it must (a seated actor keeps its legs), and the prop is in the hand from the middle of the reach. A held prop is drawn at the actor's size, so give the piece the actor's `scale`: a note says when they differ. With no `what` it only reaches.")
        out.append("- **give**: `to` is another actor's name. At the middle of the reach the prop passes from the giver's hand to the receiver's, if the receiver is within \(Int(HouseReel.giveReach)) units and its hand is empty. Both reach to a point between them, and the receiver turns to face the giver until its next action. A receiver who is walking leaves the give a gesture. With no `to`, it only reaches. A giver never walks to its receiver.")
        out.append("- **hold**: a wait that keeps the pose the actor is in (FORMAT-2 §21), read only as written, and only in house reels. A sitter stays seated on the same seat, which stays theirs; someone standing stays where they stand, in the pose they hold; a climber stays on the ladder; a rider stays on the sled or in the vehicle; a swimmer keeps swimming. `facing` turns someone standing, swimming or flying; a sitter, a climber and a rider keep the way they face, and `--check` reports `facing` on a seated hold. It never moves anyone: `--check` reports a `to` or a `pose` on it, and they are ignored. `stand` is the wait that stands a sitter up. The move after a hold starts from the pose it kept, so a walk stands up first, as it would after the sit.")
        out.append("- **notes**: `--check` prints each note on its own line before the summary, and they are not problems. A note says a walk passes through a seat or prop (an `interiors` or prop piece on the same layer, within \(Int(HouseReel.onLine)) units of the walk's ground line), a seat was taken, a reach that falls short of its prop, or a taken piece whose scale is not the taker's.")
        out.append("")
        out.append("**Vehicles.** An actor whose drawing is a `vehicle` drives, parks and stops; people get in with `board` and out with `alight`. These five verbs are read only as written, never by meaning or typo. A vehicle is placed like any actor: `x` its left edge, `y` its ground line. One that rolls may also say, think and wait, but not walk or take a pose; one that flies (`moves_by: \"fly\"`) flies instead (below); one that does neither (a sleigh, a walking machine) acts as any actor does. `--check` reports each mistake, with the action left out or the field ignored.")
        out.append("")
        out.append("- **drive**: `to` is an x (the vehicle keeps its lane), an `[x, y]` (a y on the road changes lane; one off the road is moved to the nearer lane, and a note says so), or `road-left` or `road-right`, just past the camera's edge (past 0 or 1800 with a `fit` camera or none). It needs a road: a `street` place (the road is 1700 to 1880), or a place whose `env` has a `road` with `y0` and `y1`. The far lane is \(Int(HouseReel.farLaneInset)) units in from the road's back edge, the near lane \(Int(HouseReel.nearLaneInset)) in from its front; a vehicle that starts on the road keeps the y it starts at as its lane. It speeds up and slows down over \(HouseReel.driveRamp) seconds each, or a third of the drive if that is less, faces the way it goes, and its `wheel` pieces turn by the distance covered. Only a drawing that rolls drives: `moves_by` `roll`, or no `moves_by` and wheels.")
        out.append("- **park**: pulls in to the kerb, \(Int(HouseReel.parkInset)) units in from the road's back edge, moving along to `to` if it has one. The next `drive` goes back to the lane. **stop**: stays where it is for `seconds`; `facing` turns it.")
        out.append("- **driver**: on a vehicle actor, another actor's name. The driver starts inside and needs no `start`.")
        out.append("- **board**: `into` names a vehicle actor in the scene. The person walks to its door and gets in over the last \(HouseReel.doorSeconds) seconds; the vehicle must stand still then.")
        out.append("- **alight**: `from` names the vehicle they are in, and `to` is `[x, y]`. They step out at the door over the first \(HouseReel.doorSeconds) seconds, then walk to `to`; the vehicle must stand still then. Someone whose first action, after any `say`, `think` or wait, is an `alight` starts inside, and needs no `start`.")
        out.append("- **inside**: a person in a vehicle is drawn only as a head in one of its windows, and their balloons point there. They may `say`, `think`, wait and `alight`; anything else is reported and left out. The driver takes the driver's window; others take the free window nearest the back. The door is where people stand to get in and out, just behind the vehicle's ground line, so the vehicle is drawn in front of them.")
        out.append("- **the drawing's vehicle block**: a vehicle drawing may say which way it faces, name its windows and its driver's window, and give its door (FORMAT.md, `vehicle`). Without windows, people inside aren't shown and a note says so once; without a door, they get in and out at the drawing's middle.")
        out.append("")
        out.append("**Climbing** (FORMAT-2 §14.1). `climb` is read only as written, never by meaning or typo (a `staging/1` reel still reads it as a walk).")
        out.append("")
        out.append("- **climb**: `on` names a piece to climb, a ladder. Any drawing whose rungs Staged can find will do: crossbars wider than twice their height and than half the drawing, at least \(HouseClimb.firstHold) of them. `to` is the rung the hands end on, counted from the bottom rung as 1; without it, the top. The climber walks to the ladder's foot first if not there, at the house pace, in at most half the action's `seconds`. Then they step on, both hands on rung \(HouseClimb.firstHold) and both feet on rung 1. Then the near foot, the far foot, the near hand and the far hand each go up one rung in turn; the rest of `seconds` is shared equally between these moves (and the step on). A lower `to` than now climbs down, the same moves backwards. Hands and feet are fitted to the rungs by the figure's own joints, the hips a little off the ladder and the torso leaning with it. A climber faces the ladder: a ladder whose top leans left is climbed from its right. While on a ladder, the climber is drawn in front of it.")
        out.append("- **at the top**, the climber stays on the ladder until the next action. Only `climb`, `walk` (and `enter` and `run`), `say`, `think` and waits work there; a walk first climbs down and steps off at the ladder's foot, at the pace of the climb that got there, in at most half its `seconds`. Anything else is reported and left out.")
        out.append("- `--check` reports a climb whose `on` isn't a piece, a piece with no rungs (or fewer than \(HouseClimb.firstHold)), and a `to` past the top (the top is used). It notes a `to` below rung \(HouseClimb.firstHold) (the lowest hold), and a hand or foot that misses its rung by more than \(Int(HouseClimb.missNote)) units.")
        out.append("")
        out.append("```json")
        out.append("{ \"actor\": \"strutt\", \"verb\": \"climb\", \"on\": \"ladder\", \"to\": 6, \"seconds\": 4 }")
        out.append("```")
        out.append("")
        out.append("**Camera moves** (FORMAT-2 §14.2). A scene's `shots` is a list of camera moves: `{ \"at\": 0, \"pan\": { \"x\": 900, \"y\": 1100, \"w\": 1400 }, \"seconds\": 8 }` moves the camera from where it is at second `at` to the `pan` camera over `seconds`, easing in and out. The scene needs a camera to start from (`x`, `y` and `w`, or `fit`); after the move, the camera stays where it ended. Keep both ends at least \(Int(HouseReel.leastWidth.rounded(.up))) wide when a grown-up is in the scene: `w` moves evenly from one end to the other, so if both ends keep the 30% rule, every moment between does. A cut between shots (`shot`) is not in house reels. The app's Shot control, set to Wide, Middle or Close, holds the scene's own camera still through its moves; Scene's own plays them.")
        out.append("")
        out.append("- `--check` reports a move that runs past the end of the scene's actions (it is cut there) or starts after it, a `w` below 10, a move with no `pan` or `seconds`, and a scene with no camera. It notes a move where a grown-up would be more than 30% of the picture's height, and one that shows past the scene's pieces, where the ground is bare.")
        out.append("")
        out.append("```json")
        out.append("\"camera\": { \"x\": -400, \"y\": 1100, \"w\": 1400 },")
        out.append("\"shots\": [ { \"at\": 0, \"pan\": { \"x\": 900, \"y\": 1100, \"w\": 1400 }, \"seconds\": 8 } ]")
        out.append("```")
        out.append("")
        out.append("**Flying** (FORMAT-2 §15.2). `fly` is read only as written, never by meaning or typo. Only a vehicle whose drawing has `moves_by: \"fly\"` flies, such as Plan 9's saucer (`plan-9/settings/flying-saucer`).")
        out.append("")
        out.append("- **fly**: `to` is a point `[x, y]` anywhere in the picture, in the air or not, or `off-left`, `off-right` or `off-top` (just past that edge, the whole drawing gone). It goes there in a straight line over `seconds`, easing in and out, at any height and in no lane, with no wheels turning. While it moves it tilts into its travel, at most \(Int(HouseReel.flyTilt))° at the middle of the move when it flies straight across, and less as the move is more up or down.")
        out.append("- **hovering**: while it waits in the air (a `say`, a `think` or a wait), it rises and falls \(Int(HouseReel.hoverHeight)) units every \(Int(HouseReel.hoverSeconds)) seconds. It starts in the air when its `start` is above the ground (y \(Int(HouseWorld.horizon)) outdoors, \(Int(HouseWorld.wallLine)) in a room).")
        out.append("- **land**: `true` on a `fly` sets it down standing on the ground at `to`, drawn with its `LANDED` variant if it has one (the saucer's legs come down). A `to` above the ground is moved down to where the ground starts, with a note. The next `fly` lifts off and drops the variant. Only a landed flier can be boarded or left: `board` and `alight` on one in the air are reported and left out.")
        out.append("- A flier may also say, think and wait; `drive`, `park`, `stop`, a walk and a pose are reported and left out. A flier with no `fly` in its scene acts as before (as any actor does). The frame is laid out at the highest point the flier goes to in the picture, so it keeps one size while it flies.")
        out.append("- `--check` reports a `fly` by a drawing that isn't `moves_by: \"fly\"`, and a `drive`, `park` or `stop` by one that is. It reports a fly with no `to`, or a `to` it can't read (house drawings have no named spots yet), and a `land` on a fly off an edge. It reports a board or alight while the flier is in the air, and notes a `land` with no ground under `to`.")
        out.append("")
        out.append("```json")
        out.append("{ \"actor\": \"saucer\", \"verb\": \"fly\", \"to\": [700, 1640], \"land\": true, \"seconds\": 5 }")
        out.append("```")
        out.append("")
        out.append("**Coasting**. `coast` is read only as written, never by meaning or typo. A vehicle, such as a sled, coasts down a slope; any vehicle drawing that doesn't fly can.")
        out.append("")
        out.append("- **coast**: `down` is the slope: a piece whose drawing has a `slope` block (`\"slope\": { \"line\": [[x, y], …] }` in the drawing's own units, top first), or a line written in scene units, `[[x, y], …]`, top first, 2 to \(HouseCoast.maxPoints) points. The sled starts where it is, put on the nearest point of the line, and runs down it over `seconds`. The middle of its runners stays on the line, and it is turned to the line's slant across its length. `to` is an x on the slope where the run ends; without it, the foot. It speeds up as it goes, as a sled does.")
        out.append("- **ends**: `rest` (the default) slows to a stop over the last quarter of the time, and the sled stays there. `cut` is still going at `to`: the coast must then be the last thing in its scene, so the scene cuts away while the sled moves, to a card or the next scene. No stop against anything is drawn.")
        out.append("- **riders**: people in the scene, front first. From the run's start they sit on the sled (the house sit pose), facing the way it goes, spaced along its top, turned with it and drawn over it. They stay seated through `say`, `think` and waits, and after the run until a move, which stands them up where the sled stopped. A move before the run ends is reported and left out. Walk them to the sled first: one more than \(Int(HouseCoast.riderReach)) units away is put on it anyway, with a note.")
        out.append("- **in front of the hill**: with a slope piece, the sled and its riders are drawn in front of it. With a written line, give the sled a `layer` above the hill's.")
        out.append("- A vehicle that coasts in a scene may also say, think and wait; anything else it does there is reported and left out. The frame is laid out at the highest point it reaches, so it keeps one size.")
        out.append("- `--check` reports a coast by a person or by a flier, and a `down` that is missing, isn't a piece, is a piece with no slope, or isn't a line of points. It reports a line whose foot isn't lower than its top, and a `to` that isn't on the slope below the start. It reports riders who aren't people in the scene, are named twice, are inside a vehicle or on a ladder when the run starts, or ride two sleds at once. It reports an `ends` that isn't `rest` or `cut`, a `cut` with anything after it in its scene, a `pose` on a coast or on a rider's say, think or wait, and `down`, `riders` or `ends` on another verb. It notes a sled that starts more than \(Int(HouseCoast.offLine)) units off the line, and a rider who starts more than \(Int(HouseCoast.riderReach)) units from the sled. It notes more riders than fit (about \(Int(HouseCoast.riderRoom)) units of sled each), a slope steeper than \(Int(HouseCoast.steep))°, a line that turns back up or back across, and a coast of 0 seconds. A reel has at most \(HouseCoast.maxCoasts) coasts.")
        out.append("")
        out.append("```json")
        out.append("{ \"actor\": \"sled\", \"verb\": \"coast\", \"down\": \"slope\", \"riders\": [\"ethan\", \"mattie\"], \"seconds\": 6 }")
        out.append("```")
        out.append("")
        out.append("**In the water**. `sink` is read only as written; `swim` is read as `swim`, `bathe` or `tread-water`, never by meaning or typo. A vehicle sinks (a ship, a submarine); a person swims. The water is the place's `env.water` band, `[top, bottom]`, or a `surface` y written on the action for a place with none. The surface is the actor's own `y` where the action starts, which must be within \(Int(HouseWater.slack)) units of the band; a written `surface` wins and needs no band. Whatever is below the surface is not drawn (the water behind shows), and one short wave line is drawn across what shows. Only motion: nobody drowns and nobody is hurt.")
        out.append("")
        out.append("- **sink**: `how` is `plunge` (the default: bow first, settling slowly then faster, tipping \(Int(HouseWater.plungeTilt))° bow-down over the first \(Int(HouseWater.tiltShare * 100))% of the time about a point on the surface a third of its length from the bow, drifting ahead \(HouseWater.drift) of its length unless `to` says where) or `dive` (level, eased in and out, at most \(Int(HouseWater.diveTilt))° bow-down, moving ahead to `to`). `depth` is how far its ground line ends below the surface; with none it goes out of sight, and is not drawn after, and anything it does after is reported and left out. A `depth` less than its height holds it there, still clipped, with `say`, `think` and waits allowed. The bow is the way its drawing faces (its `faces`, default right, turned by a flip). Only a vehicle that doesn't fly sinks, and not one with anyone inside: alight them first. A second sink in a scene is reported.")
        out.append("- **swim**: `to` is an x (an `[x, y]` is read as its x); with none they stay on the spot. `start` is `in` (the default: in the water at the surface from the start), `jump` (a \(String(format: "%g", HouseWater.jumpSeconds)) s arc from where they stand to \(Int(HouseWater.jumpReach)) units ahead on the surface, standing, arms up, then down to the chin and back up; a jump must write its `surface`, the water it lands in, since where they stand is not in it) or `wade` (walking in from the edge, which must be within \(Int(HouseWater.wadeReach)) units of the surface, down to swim height over the first \(String(format: "%g", HouseWater.wadeSeconds)) s). Swimming, the figure is set so the surface crosses \(Int(HouseWater.shoulderBelow)) units under the shoulders, bobbing \(Int(HouseWater.bobHeight)) units every \(String(format: "%g", HouseWater.bobSeconds)) s: the arms crawl over in turn (up and over behind, forward, down into the water) leaning 10° into the travel, or sweep slowly at the sides on the spot. They face the way they go. A `say`, `think` or wait keeps them swimming.")
        out.append("- **getting out**: the next move (a `walk`, `enter`, `run`, a `sit`, a `take`) first rises them to stand at the surface, over \(String(format: "%g", HouseWater.riseSeconds)) s of its time, then plays as written. A `board` takes them into the boat from the water as it is, and a `climb` goes to the ladder from there.")
        out.append("- `--check` reports a sink by a person, an animal or a flier, and a swim by a vehicle or an animal; a place with no water and no `surface`; a start outside the band; a `how`, `start`, `depth`, `surface` or `to` it can't read; a `depth` of 0 or less; a sink with anyone inside, and anything a ship does once it is gone or a second sink; a swim by someone inside a vehicle, on a ladder, seated or on a sled run; a jump with no `surface`; a wade that doesn't start at the surface; `facing` on a sink; and `how`, `depth`, `start` or `surface` on another verb, and a `pose` on either. It notes a jump from more than \(Int(HouseWater.jumpNote)) units above the water, a swimmer put in more than \(Int(HouseWater.dropNote)) units above it (they drop in), a plunge under \(Int(HouseWater.shortPlunge)) seconds, a walk out to a target more than \(Int(HouseWater.walkOut)) units from the surface, a `depth` that leaves a plunging ship's stern above the water, and a sink or swim of 0 seconds. At most \(HouseWater.maxSinks) sinks and \(HouseWater.maxSwims) swims in a reel.")
        out.append("")
        out.append("```json")
        out.append("{ \"actor\": \"liner\", \"verb\": \"sink\", \"how\": \"plunge\", \"seconds\": 12 }")
        out.append("{ \"actor\": \"u-33\", \"verb\": \"sink\", \"how\": \"dive\", \"to\": 1400, \"depth\": 40, \"seconds\": 6 }")
        out.append("{ \"actor\": \"lys\", \"verb\": \"swim\", \"start\": \"jump\", \"surface\": 1640, \"to\": 700, \"seconds\": 5 }")
        out.append("```")
        out.append("")
        out.append("**Words on signs** (FORMAT-2 §17). A drawing carries no words. One with a `sign` block (`\"sign\": { \"boards\": [ { \"box\": [x, y, w, h], \"colour\": \"body\" } ] }`, 1 to \(HouseSign.maxBoards) boards in the drawing's own units, the inner panel of each) takes words from a piece's `sign`.")
        out.append("")
        out.append("- **sign**: a string letters the first board; a list of strings letters the boards in turn, `\"\"` leaving one blank. Only pieces take it. A piece without it draws its boards blank.")
        out.append("- **the lettering**: Courier Prime, one line, centred, the capitals centred on the board's middle. The largest size makes the capitals half the board's height; a longer line is set smaller to leave a quarter of the board's height clear at each end, down to half the largest size. Words that would need less aren't drawn.")
        out.append("- **colour**: the house ink (#222222) or paper (#f4efe1), whichever stands out more from the board's own colour, then lit by the scene as the board is. A piece's `glow` lights it; a `LIT` look doesn't.")
        out.append("- **flipped, scaled, leaning**: the board moves, scales and mirrors with the piece, and the words are laid out again in it, so they never read backwards. A `lean` turns them with the board. They are drawn just over the piece, under anything drawn after it.")
        out.append("- **limits**: at most \(HouseSign.maxCharacters) characters a board: printable ASCII, accented Latin letters (U+00A1 to U+017F but the soft hyphen, ĸ, ŉ and ſ), and ‘ ’ “ ” – — €. No space at either end, and no two in a row.")
        out.append("- `--check` reports a `sign` that isn't words or a list of words, an empty one, more words than boards, a drawing with no boards, too many characters, a character a sign can't use, a space at an end or two in a row, and words too long for their board at the smallest size (saying how many fit). A sign with a problem isn't drawn. It notes capitals under \(Int(HouseSign.readableCap)) units tall in the scene, and a list that leaves every board blank.")
        out.append("")
        out.append("```json")
        out.append("{ \"id\": \"grocer\", \"use\": \"my-reel/settings/grocer\", \"x\": 300, \"y\": 1450, \"sign\": \"Hartley's Grocer\" }")
        out.append("```")
        out.append("")
        out.append("**Text on screen.** House reels show text drawn over the picture, in the paper and plum of the house style, in a bundled monospaced face (Courier Prime; italic for sound captions). Text is never drawn into a drawing. The words are `say` and `think` (verbs), `card` and `captions` (scene fields), `opening` and `notes` (reel fields), and `text`, `offstage`, `say` and `caption` (action keys). `--check` reports each mistake with the field left out or ignored.")
        out.append("")
        out.append("- **say**, **think**: a speech balloon (with a tail to the speaker's head) or a thought balloon (with three rings). `text` is required and not empty. `to` is another actor's name in the scene: the speaker turns to face that actor (toward where it stands when the action starts) for the action and after, unless `facing` is given, which wins. `offstage` is `left` or `right`: the voice comes from off the picture, and the tail points to that edge. `seconds`, `pose` and `facing` work as for any action. With no `pose`, the actor keeps its pose and seat, as `use` does. `text`, `offstage` and a name in `to` on any other verb are ignored and reported; `say` and `caption` on a `say` or `think` are ignored and reported.")
        out.append("- **offstage voices**: an action with `offstage` may name an actor who is not in the scene. That voice is never drawn and has a clock of its own (its actions follow one another); its balloon's tail points to the edge. The scene lasts as long as the busiest clock, voices included.")
        out.append("- **reading time**: a text with n characters (trimmed) takes `max(2, 1.5 + n / 14)` seconds to read. A `say` or `think` with no `seconds` lasts its reading time.")
        out.append("- **the split**: one balloon holds at most \(HouseText.maxBalloonChars) characters. A longer text is split at sentence ends (`.`, `!`, `?` or `…` followed by white space), packed greedily up to that size; a sentence that is itself longer is split at the last white space at or before the limit, and a run with no white space is cut at the limit. The balloons follow one another, each for its own reading time (with `seconds`, that is the total, shared in proportion to the reading times). A note says how many balloons a split made.")
        out.append("- **say** and **caption** on an action: any other action may carry `\"say\": \"…\"`, a speech balloon shown from the action's start for the text's reading time (balloons in turn if split), which does not change the action's length, and `\"caption\": \"…\"`, a caption shown for the action's own `seconds` from its start.")
        out.append("- **balloons** sit centred over the speaker's head, above it, and move to stay in the picture (below the paper header band, above any caption). Two at once never overlap: the later one moves up, or goes beside the other if there is no room above; if nothing fits, a note says so and the nearest place is kept.")
        out.append("- **card**: on a scene, `{ \"title\": text, \"lines\": [text], \"seconds\": n }`. It shows full frame, paper with a plum border, before the scene: `seconds` defaults to \(Int(HouseText.defaultCardSeconds)) and is from 0.5 to 60. A card with no title is no card. The scene's actions, captions and balloons start after it. The title wraps at word breaks, centred, every line at one size. A title over \(HouseText.shortTitleChars) characters that doesn't fit the card with its lines is made smaller, only as far as it must and never smaller than the lines; the lines keep their size. If it still doesn't fit (a frame far wider than tall), `--check` gives a note. The reel's **opening** has the same shape and shows before the first scene's card. A scene lasts its lead (the opening's seconds, for the first scene, and the card's) plus its action time.")
        out.append("- **captions**: on a scene, a list of `{ \"text\", \"at\", \"seconds\", \"sound\" }`. `at` (default 0) counts from the end of the lead; `seconds` defaults to the reading time; `sound` (default false) shows the text in square brackets and italic. Captions are a band along the bottom of the picture; two at once stack, the earlier above. A caption that runs past the scene's action time is reported and cut at the end.")
        out.append("- **limits**: one text makes at most \(HouseText.maxPieces) balloons. A caption holds \(HouseText.maxCaptionChars) characters, a card or opening title \(HouseText.maxTitleChars), a card line \(HouseText.maxCardLineChars), and a card at most \(HouseText.maxCardLines) lines; more is reported and left out. A caption that starts at or after the scene's action time is reported and left out.")
        out.append("- **notes** (a reel field): any JSON value. The app keeps it and never shows it; it is never a problem. It is a different thing from the notes `--check` prints.")
        out.append("")
        out.append("**Marks and rights.** A mark calls out a line on the speaker's head; a reel's rights notice says where it may be shown.")
        out.append("")
        out.append("- **mark** on an action: `\"mark\": \"horns\"` (also read as `devil-ears` and `anti-halo`) puts two small red horns on the actor's head for the action's own `seconds` from its start. They follow the head standing, leaning, seated and in a vehicle's window, and the speaker's balloon wears the mark too: a horn at each end of its top edge and a red ring round it. Any other name is reported and ignored. The list is closed: 1.0 has only `horns`.")
        out.append("- **marks** on a scene: a list of `{ \"mark\", \"actor\", \"from\", \"to\" }` on the scene's clock (after the lead); `from` defaults to 0 and `to` to the end of the scene's action time. An unknown mark, an actor who isn't in the scene, or one with no house head (an animal, a vehicle, an offstage voice) is reported and left out. Times outside the scene are reported and cut to it.")
        out.append("- **rights** (a reel field): `{ \"notice\": text }`, at most \(HouseReel.maxNoticeChars) characters. The notice shows on the opening card, under its lines, or on a plain card with the reel's title when there is no opening. That card stays up for the longer of its own `seconds` and the reading time of all its text, and its letters get smaller if the notice needs the room. Help ▸ Credits shows the notice beside the reel's credit. A `rights` with no notice is reported.")
        out.append("")
        out.append("Person poses: \(list(HousePose.named.keys.sorted())). A pose is a name, or `{ \"name\": …, joint: degrees }`; the joints are \(list(HousePose.jointNames.sorted())).")
        out.append("")
        out.append("Animal poses: \(list(HouseAnimalPose.named.keys.sorted())). The joints are \(list(HouseAnimalPose.jointNames.sorted())), and `neck` may be `reach`, `pitch` may be `sit`.")
        out.append("")
        return out
    }

    /// Checks one reel file: its structure (`problems`), then a load and a draw of every scene (its fallbacks).
    public static func check(_ path: String) -> Check {
        if HouseReel.peekIsHouseReel(path) { return HouseReel.check(path) }      // read safely: never a FIFO or a device
        guard let data = FileManager.default.contents(atPath: path) else {
            return Check(problems: ["the file cannot be read"], fallbacks: [], scenes: 0)
        }
        guard let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return Check(problems: ["the file is not a JSON object"], fallbacks: [], scenes: 0)
        }
        if HouseReel.isHouseReel(top) { return HouseReel.check(path) }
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
