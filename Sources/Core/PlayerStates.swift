/// How the ninja moves. Attacking never changes it.
enum MovementState {
    case run, jump, wallSlide, wallBounce, groundSlam, cleared
}

/// What the ninja does on top of moving.
enum ActionState {
    case none, attacking
}

enum EnemyState {
    case hidden, warning, standing, cut
}

/// One moment of input. `jump`, `attack` and `slam` are fresh presses, not held buttons.
struct PlayerInput {
    /// -1 is slower (left), 1 is faster (right).
    var steer = 0.0
    var jump = false
    var attack = false
    var slam = false
}

/// Something that happened in a step, for effects and tests.
struct PlayerEvent {
    enum Kind: String {
        case jumped, landed, wallTouched, wallLeft, wallJumped, slamStarted, slamLanded
        case attacked, targetCut, tearStarted, enemyEntered, enemyCut, stumbled, inked, cleared
    }

    let kind: Kind
    let x: Double
    let y: Double
    /// The side of the wall: -1 is left, 1 is right, 0 means no wall.
    var side = 0.0
}
