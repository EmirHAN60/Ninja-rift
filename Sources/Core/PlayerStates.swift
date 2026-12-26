/// How the ninja moves. Attacking never changes it.
enum MovementState {
    /// `run` is everything on the ground, standing still included.
    case run, jump, wallSlide, wallBounce, dash, groundSlam, cleared
}

/// What the ninja does on top of moving.
enum ActionState {
    /// A slash cuts first and then recovers. A new press interrupts the recovery.
    case none, slashing, recovering
}

/// Always moves forwards, once per run. Only `standing` can hurt or be hurt.
enum EnemyState: Int {
    /// The four phases of the entrance are `blade` (its tip appears), `slit`, `curl` (the paper edges roll open)
    /// and `step` (the enemy steps forward).
    case hidden, blade, slit, curl, step, standing, cut
}

/// How a standing enemy attacks. `windup` is the warning.
enum EnemyMove {
    case rest, windup, strike
    /// A leap. Guards of Endless mode `crouch` before it. The Oni also stands `open` after an attack, and roars
    /// between two parts of the fight.
    case crouch, air, open, roar
    /// Only guards of Endless mode: the run along the floor after the warning of a charge.
    case rush
}

enum OniAttack {
    case sweep, leap, wave
}

/// What an enemy fights with. The numbers of each role are in `GameConfig.Roles`.
enum EnemyRole: String {
    case sword, spear, shield, archer
    /// The boss. It fights by `GameConfig.Oni`.
    case oni
}

/// One enemy of the level during a run.
struct Enemy {
    var x: Double
    var y: Double
    var role = EnemyRole.sword
    /// Cut at least once in this run, also when a new round has brought it back.
    var isCounted = false
    /// How many hits it still takes.
    var hits = 1
    /// The last slash that hit it.
    var struckBy = -1
    var phase = EnemyState.hidden
    /// Time in the current phase.
    var time = 0.0
    /// The way it looks: towards the ninja when it steps out.
    var facing = -1.0
    var move = EnemyMove.rest
    var moveTime = 0.0
    /// The rest before the next attack.
    var pause = 0.0
    /// Only the Oni: its attack, how many it has made in this part, and the hits of this opening.
    var attack = OniAttack.sweep
    var turn = 0
    var taken = 0
    var leapFrom = 0.0
    var leapTo = 0.0
    /// Guards of Endless mode also leap from one floor to another.
    var leapFromFloor = 0.0
    var leapToFloor = 0.0
    /// The warning belongs to a charge, and the time until the next charge or leap.
    var isRushing = false
    var ready = 0.0
    /// Where a guard belongs, how fast it walks right now, and its patrol: the way it goes and the wait before it turns.
    var home = 0.0
    var walk = 0.0
    var way = 1.0
    var wait = 0.0
    /// Endless mode: the number of its section, and whether that is a guard post.
    var section = -1
    var isPost = false
    /// The light it steps out in, and how far it may go to either side.
    var theme = 0
    var left = -Double.infinity
    var right = Double.infinity

    /// Off the ground, or about to be, on its way to another floor.
    var isLeaping: Bool { role != .oni && (move == .crouch || move == .air) }
}

/// An arrow in flight.
struct Arrow {
    let way: Double
    let y: Double
    var x: Double
    var time = 0.0
}

/// An ink wave that runs along the floor.
struct Wave {
    let way: Double
    let y: Double
    var x: Double
}

/// A section of Endless mode at its place in the world.
struct PlacedSection {
    let id: Int
    let name: String
    /// Which light it lies in, counted up without end.
    let theme: Int
    let x, y, width, rise: Double
    let solids: [LevelLayout.Solid]
    let ink: [LevelLayout.Ink]
    /// The screen of a guard post, as long as it is shut.
    var door: LevelLayout.Solid?

    var end: Double { x + width }
}

/// One moment of input. `jump`, `attack`, `slam` and `ultimate` are fresh presses, not held buttons.
struct PlayerInput {
    /// -1 is full speed to the left, 1 to the right.
    var steer = 0.0
    var jump = false
    var attack = false
    var slam = false
    var ultimate = false
}

/// Something that happened in a step, for effects and tests.
struct PlayerEvent {
    enum Kind: String {
        case jumped, landed, wallTouched, wallLeft, wallJumped, slamStarted, slamLanded
        case attacked, targetCut, bladeShown, slitOpened, paperCurled, enemyStepped, enemyReady
        case dashed, dashEnded, dashStopped, enemyWarned, enemyStruck, wasHit, roundStarted
        case clanged, oniHit, oniRoared, oniLanded, oniOpened
        case ultimateReady, ultimateRefused, ultimateStarted, ultimateCut, ultimateEnded, staggered
        case wallCut, postOpened, riftEnded, themeChanged
        case armorHit, armorBroken, enemyRushed, enemyCrouched, enemyLanded
        case shieldTorn, arrowCut, enemyCut, stumbled, lanternLit, fell, returned, cleared
    }

    let kind: Kind
    let x: Double
    let y: Double
    /// The side of the wall: -1 is left, 1 is right, 0 means no wall.
    var side = 0.0
    /// The combo that this hit has reached, or 0.
    var combo = 0
}

/// The part of the level that the screen shows.
struct VisibleArea {
    var left = -Double.infinity
    var right = Double.infinity
    var bottom = -Double.infinity
    var top = Double.infinity
}
