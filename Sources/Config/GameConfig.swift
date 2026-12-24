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
    var target = Target()
    var enemy = Enemy()
    var entrance = Entrance()
    var ink = Ink()
    var finish = Finish()
    var camera = Camera()
    var input = Input()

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
        var duration = 0.28
        var hitFrom = 0.03
        var hitUntil = 0.20
        var buffer = 0.12
        var reach = 62.0
        var below = 8.0
        var above = 14.0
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
    }

    /// The enemy cuts its way through the paper in four phases.
    struct Entrance {
        var blade = 0.25
        var slit = 0.25
        var curl = 0.20
        var step = 0.30
        /// Time to react after the entrance is complete.
        var reaction = 0.40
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
        var footroom = 60.0
        var followX = 5.0
        var followY = 5.0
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
}
