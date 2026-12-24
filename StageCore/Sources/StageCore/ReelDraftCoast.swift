import Foundation

// The reel maker's coast (RM5b, FORMAT-2 §16): a vehicle's `coast` action reads its slope (`down`), who rides
// (`riders`), where it ends (`to`) and how (`ends`), and the edits the bar inspector makes to the last three. Each edit
// changes only the key it names, placed in the format's order (HouseReel.actionKeys); a default removes its key.

extension ReelDraft {
    /// A coast action's own fields, as written.
    public struct CoastFields: Equatable {
        /// The piece id `down` names, or nil when it is a written line (or something else).
        public let down: String?
        /// Whether `down` is written at all.
        public let hasDown: Bool
        /// `riders`, front first, as written (text entries only).
        public let riders: [String]
        /// `ends` is `cut` (`rest`, the default, otherwise).
        public let cut: Bool
        /// `to`, an x on the slope; nil: the foot.
        public let to: Double?
    }

    /// Whether action k of scene i is a coast.
    public func isCoast(_ scene: Int, _ k: Int) -> Bool {
        HouseCoast.isCoast(fields(scene, k)["verb"]?.string ?? "")
    }

    public func coastFields(_ scene: Int, _ k: Int) -> CoastFields {
        let f = fields(scene, k)
        return CoastFields(down: f["down"]?.string, hasDown: f["down"] != nil,
                           riders: (f["riders"]?.elements ?? []).compactMap { $0.value.string },
                           cut: f["ends"]?.string == "cut", to: f["to"]?.number)
    }

    /// Sets who rides coast k of scene i: the riders already written keep their order (front first, as written); a
    /// new rider goes behind them, in the order the scene's `actors` has them. None removes the key. Only actors the
    /// scene has are written. Refused for an action that isn't a coast.
    @discardableResult
    public mutating func setCoastRiders(_ scene: Int, _ k: Int, _ names: Set<String>) -> Bool {
        guard isCoast(scene, k) else { return false }
        let all = actors(scene).map(\.name)
        let kept = coastFields(scene, k).riders.filter { names.contains($0) && all.contains($0) }
        var ordered: [String] = []
        for n in kept where !ordered.contains(n) { ordered.append(n) }
        for n in all where names.contains(n) && !ordered.contains(n) { ordered.append(n) }
        if ordered == coastFields(scene, k).riders, fields(scene, k)["riders"] != nil || ordered.isEmpty { return false }   // as written: no change
        if ordered.isEmpty { return setAction(scene, k, "riders", nil) }
        return setAction(scene, k, "riders", .array(ordered.map { .string($0) }))
    }

    /// Sets how coast k ends: `rest` (the default, so the key is removed) or `cut`.
    @discardableResult
    public mutating func setCoastEnds(_ scene: Int, _ k: Int, cut: Bool) -> Bool {
        guard isCoast(scene, k) else { return false }
        return setAction(scene, k, "ends", cut ? .string("cut") : nil)
    }

    /// Sets the x coast k ends at, in whole units; nil removes the key (the foot of the slope).
    @discardableResult
    public mutating func setCoastTo(_ scene: Int, _ k: Int, _ x: Double?) -> Bool {
        guard isCoast(scene, k) else { return false }
        guard let x else { return setAction(scene, k, "to", nil) }
        guard x.isFinite else { return false }
        return setAction(scene, k, "to", .int(Self.unit(x)))
    }
}
