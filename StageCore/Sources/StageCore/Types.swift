import CoreGraphics

// The generic frame types and the pose set: the engine's words for things in a scene. No story content.

public enum Pose { case stand, walk, run, sit, lie, wind, swing, bend, carry, wave, bow, eat, hidden }

/// Stable identity of one thing in a level. The same thing keeps the same ID at every time.
public struct ObjectID: Hashable {
    public let raw: String
    public init(_ raw: String) { self.raw = raw }
}

/// What kind of thing an object is. A renderer chooses its recipe from the kind and the variant.
public enum ObjectKind: String {
    case person, car, kayak, dog, horse, gull, fishingBoat, sailboat, building, prop, backdrop, landmark
}

/// One object's semantic state at one time.
public struct FrameObject {
    public let id: ObjectID
    public let kind: ObjectKind
    public let pose: Pose
    public let facing: CGFloat          // 1 = right, -1 = left
    public let variant: String          // costume, build, ink choice, by name (empty when none)
    public let anchor: CGPoint          // the ground point the object stands on or sits at
    public let dist: CGFloat            // distance travelled along its path so far
    public let speed: CGFloat
    public let visible: Bool
    public var size: CGSize? = nil      // bounds, for backdrops and landmarks

    public init(id: ObjectID, kind: ObjectKind, pose: Pose, facing: CGFloat, variant: String, anchor: CGPoint, dist: CGFloat,
                speed: CGFloat, visible: Bool, size: CGSize? = nil) {
        self.id = id; self.kind = kind; self.pose = pose; self.facing = facing; self.variant = variant; self.anchor = anchor
        self.dist = dist; self.speed = speed; self.visible = visible; self.size = size
    }
}

/// Everything in one level at one time.
public struct SceneFrame {
    public let t: Double
    public let objects: [FrameObject]
    public var camera: Camera? = nil    // the shot: the same camera for both styles

    public init(t: Double, objects: [FrameObject], camera: Camera? = nil) { self.t = t; self.objects = objects; self.camera = camera }

    public func object(_ id: ObjectID) -> FrameObject? { objects.first { $0.id == id } }
}
