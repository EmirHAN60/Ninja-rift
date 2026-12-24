/// How the ninja moves. Attacking never changes it.
enum MovementState {
    /// `run` is everything on the ground, standing still included.
    case run, jump, wallSlide, wallBounce, groundSlam, cleared
}

/// What the ninja does on top of moving.
enum ActionState {
    case none, attacking
}

/// Always moves forwards, once per run. Only `standing` can hurt or be hurt.
enum EnemyState: Int {
    /// The four phases of the entrance are `blade` (its tip appears), `slit`, `curl` (the paper edges roll open)
    /// and `step` (the enemy steps forward).
    case hidden, blade, slit, curl, step, standing, cut
}

/// One enemy of the stage during a run.
struct Enemy {
    let x: Double
    let y: Double
    var phase = EnemyState.hidden
    /// Time in the current phase.
    var time = 0.0
    /// The way it looks: towards the ninja when it steps out.
    var facing = -1.0
}

/// One moment of input. `jump`, `attack` and `slam` are fresh presses, not held buttons.
struct PlayerInput {
    /// -1 is full speed to the left, 1 to the right.
    var steer = 0.0
    var jump = false
    var attack = false
    var slam = false
}

/// Something that happened in a step, for effects and tests.
struct PlayerEvent {
    enum Kind: String {
        case jumped, landed, wallTouched, wallLeft, wallJumped, slamStarted, slamLanded
        case attacked, targetCut, bladeShown, slitOpened, paperCurled, enemyStepped, enemyReady
        case enemyCut, stumbled, lanternLit, fell, returned, cleared
    }

    let kind: Kind
    let x: Double
    let y: Double
    /// The side of the wall: -1 is left, 1 is right, 0 means no wall.
    var side = 0.0
}
