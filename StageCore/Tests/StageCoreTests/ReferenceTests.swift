import XCTest
@testable import StageCore

final class ReferenceTests: XCTestCase {
    /// Every spot the kit sets, for each kind of place with every feature, is named in the reference, and every spot the
    /// reference names is set by some place. `path-1` to `path-4` are described under `path-0`.
    func testNamedSpotsMatchTheKit() {
        let all = StageKit.knownFeatures
        let places = [
            PlaceSpec(name: "room", interior: true, kind: "hall", material: "plank", ground: "plank", weather: "clear", time: "day", features: all + ["stool"]),
            PlaceSpec(name: "outside", interior: false, kind: "cabin", material: "log", ground: "snow", weather: "clear", time: "day", features: all),
            PlaceSpec(name: "pass", interior: false, kind: "pass", material: "rock", ground: "snow", weather: "clear", time: "day", features: all),
            PlaceSpec(name: "claim", interior: true, kind: "claim", material: "rock", ground: "earth", weather: "clear", time: "day", features: all),
        ]
        var setByKit = Set<String>()
        for p in places { setByKit.formUnion(StageKit.build(p).anchors.keys) }
        let documented = Set(StageReference.anchorNames)
        func covered(_ name: String) -> Bool {
            documented.contains(name) || (name.hasPrefix("path-") && documented.contains("path-0"))
        }
        for name in setByKit.sorted() { XCTAssertTrue(covered(name), "the kit sets \(name), but the reference does not list it") }
        for name in documented.sorted() { XCTAssertTrue(setByKit.contains(name), "the reference lists \(name), but no place sets it") }
    }

    /// Every preset look is described, and no description is left over from a look that is gone.
    func testEveryPresetLookIsDescribed() {
        XCTAssertEqual(Set(StageReference.lookNotes.keys), Set(StagePerson.looks.keys))
    }
}
