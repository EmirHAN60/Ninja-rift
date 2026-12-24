/// Every number that shapes how the game feels. These are starting values for playtesting.
/// Units are points, seconds and points per second; the view is always 420 points tall and y points up.
/// `CONFIG` in Web/index.html holds the same numbers. Change both.
struct GameConfig {
    /// The rules advance in fixed steps, so they do not depend on the frame rate.
    var tick = 1.0 / 120

    var body = Body()
    var run = Run()
    var air = Air()
    var jump = Jump()
    var wall = Wall()
    var slam = Slam()
    var attack = Attack()
    var dash = Dash()
    var combo = Combo()
    var target = Target()
    var enemy = Enemy()
    var entrance = Entrance()
    var ink = Ink()
    var finish = Finish()
    var camera = Camera()
    var input = Input()
    var test = Test()

    static let standard = GameConfig()

    struct Body {
        var width = 26.0
        var height = 52.0
    }

    struct Run {
        /// Speed at full steering. Less steering means a slower walk.
        var speed = 260.0
        var acceleration = 1800.0
        /// How quickly the ninja stops without steering.
        var braking = 2200.0
        var turning = 3000.0
        /// How slowly speed above the running speed, as after a dash, fades while the direction is held.
        var easing = 500.0
    }

    struct Air {
        var gravity = 1700.0
        var fallLimit = 760.0
        /// How quickly steering changes the speed in the air.
        var acceleration = 900.0
        /// How quickly a jump loses forward speed without steering.
        var drag = 500.0
    }

    struct Jump {
        var velocity = 620.0
        /// A jump pressed this long before it is possible still counts.
        var buffer = 0.13
        /// A jump still works this long after running off an edge.
        var coyote = 0.10
    }

    struct Wall {
        var slideSpeed = 110.0
        /// How long the ninja can hold on to a wall while sliding down.
        var slideWindow = 0.9
        /// A wall jump still works this long after letting go.
        var coyote = 0.12
        /// How much of the body must touch the wall to grip it.
        var minimumOverlap = 12.0
        var jumpAway = 300.0
        var jumpUp = 600.0
        /// Steering makes a fresh wall jump this much faster or slower, but cannot turn it around.
        var steering = 60.0
        /// After this long, steering works as in any other jump.
        var steerLock = 0.55
        /// A new push away from the wall lets go after this long.
        var release = 0.12
    }

    struct Slam {
        /// A short stop in the air before the dive.
        var hang = 0.05
        var speed = 1000.0
        /// The part of the forward speed that is kept.
        var drift = 0.25
        /// Targets this close to the landing are cut.
        var reach = 90.0
    }

    struct Attack {
        /// One slash of the chain: the cut itself, when it starts to hit, and a recovery that any new press interrupts.
        struct Slash {
            let cut, hitFrom, recovery, reach: Double
        }

        var slashes = [
            Slash(cut: 0.16, hitFrom: 0.03, recovery: 0.12, reach: 62),
            Slash(cut: 0.15, hitFrom: 0.03, recovery: 0.12, reach: 62),
            Slash(cut: 0.15, hitFrom: 0.03, recovery: 0.12, reach: 68),
            Slash(cut: 0.22, hitFrom: 0.05, recovery: 0.18, reach: 76)
        ]
        /// A press this long after a slash still continues the chain.
        var chainWindow = 0.45
        var buffer = 0.12
        /// Once a slash has hit, a waiting press starts the next one this much later, before the cut is over.
        var afterHit = 0.05
        var below = 8.0
        var above = 14.0
    }

    /// The short dash that a slash makes towards an enemy.
    struct Dash {
        /// The farthest enemy that can be reached, and the largest difference in height.
        var range = 230.0
        var height = 150.0
        var speed = 900.0
        var longest = 0.28
        /// The dash meets the enemy this far in front of it.
        var stop = 46.0
        /// An enemy this close is cut without a dash.
        var nearest = 58.0
        /// The speed after a dash. It is never slower than the ninja was before.
        var exitSpeed = 360.0
        /// The cut carries the ninja this far past the enemy, if there is a floor and no paper in the way.
        var through = 50.0
        /// The free room it needs beyond that, and how far it stays from the next enemy.
        var margin = 10.0
        var spacing = 60.0
        /// After a hit, touching an enemy or its strike does nothing for this long.
        var grace = 0.25
        /// A small lift after a dash in the air leaves time for the next slash.
        var exitRise = 170.0
        /// Ink afterimages: one every so many points of the path, how long each lasts, and how many at most.
        var trailSpacing = 24.0
        var trailLife = 0.3
        var trailMost = 14
    }

    struct Combo {
        /// The combo ends this long after the last hit.
        var timeout = 5.0
    }

    struct Target {
        var width = 30.0
        var height = 54.0
    }

    struct Enemy {
        var width = 40.0
        var height = 84.0
        /// Running into the enemy slows the ninja down for this long.
        var stumble = 0.5
        var stumbleSpeed = 0.35
        /// Time before touching the enemy counts again.
        var contactPause = 1.0
        /// The enemy attacks a ninja this close: a warning, a strike, a rest.
        var range = 80.0
        var windup = 0.55
        var strike = 0.14
        var rest = 1.1
        var strikeReach = 72.0
        var push = 220.0
        /// How many enemies may attack at the same time, and the pause between two attacks.
        var attackers = 1
        var attackGap = 0.35
    }

    /// The enemy cuts its way through the paper in four phases.
    struct Entrance {
        var blade = 0.25
        var slit = 0.25
        var curl = 0.20
        var step = 0.30
        /// Time to react after the entrance is complete.
        var reaction = 0.65
        /// The enemy never steps out closer to the ninja than this.
        var clearance = 70.0
        /// A slower or standing ninja counts as this fast for the trigger distance.
        var slowest = 120.0
        /// The ninja may be this far above the enemy's floor.
        var above = 160.0

        var duration: Double { blade + slit + curl + step }
    }

    struct Ink {
        /// How deep the feet sink before the fall counts.
        var depth = 24.0
    }

    struct Finish {
        /// Keeps a late button press from skipping the result.
        var restartDelay = 0.5
        var braking = 420.0
    }

    struct Camera {
        var viewHeight = 420.0
        /// How far the view looks ahead of the ninja.
        var ahead = 110.0
        /// How quickly the view turns when the ninja turns.
        var followLook = 2.0
        /// How high the floor sits above the bottom of the view.
        var lift = 105.0
        /// The view starts to rise when the ninja is this far above the last floor.
        var headroom = 170.0
        /// The view starts to sink when the ninja is this far below the last floor.
        var footroom = 20.0
        /// The view never leaves less room than this below the feet and above the head.
        var roomBelow = 80.0
        var roomAbove = 50.0
        var followX = 5.0
        var followY = 7.0
        /// The view looks up during a climb and down during a long fall.
        var climbLead = 60.0
        var fallLead = 80.0
        var leadFollow = 5.0
        var slamShake = 5.0
        var wallShake = 1.5
        var shakeTime = 0.18
    }

    struct Input {
        /// How far the left thumb drags for full speed. The middle follows a thumb that drags further.
        var steerRadius = 40.0
        /// The left part of the screen that steers.
        var steerZone = 0.45
        var swipeDistance = 44.0
        var swipeTime = 0.25
        /// Experimental: a swipe up also jumps.
        var swipeUpJumps = false
        /// Test switch: arrows that move the ninja while the mouse points at them, so both mouse buttons stay free.
        var mouseArrows = false
    }

    struct Test {
        enum Level: String {
            /// Four guards close together, the run through the combat test with its gate, or the full stage.
            case chain, combat, stage
        }

        /// The level the game opens with.
        var opening = Level.chain
    }
}
