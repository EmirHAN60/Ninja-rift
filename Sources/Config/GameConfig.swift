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
    var arc = Arc()
    var wallCut = WallCut()
    var ultimate = Ultimate()
    var walk = Walk()
    var rift = Rift()
    var hunt = Hunt()
    var armor = Armor()
    var themes = Themes()
    var target = Target()
    var enemy = Enemy()
    var roles = Roles()
    var shield = Shield()
    var arrow = Arrow()
    var oni = Oni()
    var hearts = Hearts()
    var score = Score()
    var entrance = Entrance()
    var ink = Ink()
    var finish = Finish()
    var camera = Camera()
    var input = Input()

    static let standard = GameConfig()

    /// The part of the Oni's fight, from 0 to 2.
    func part(of enemy: NinjaRift.Enemy) -> Int { min(2, (roles.oni.hits - enemy.hits) / oni.part) }

    /// How high the Oni is above the floor, for drawing.
    func height(of enemy: NinjaRift.Enemy) -> Double {
        guard enemy.move == .air else { return 0 }
        let share = min(1, enemy.moveTime / oni.leap.air)
        return 4 * share * (1 - share) * oni.leap.rise
    }

    /// How many plates a guard has left. They break before the paper shield does.
    func plates(of enemy: NinjaRift.Enemy) -> Int { enemy.role == .oni ? 0 : max(0, enemy.hits - roles[enemy.role].hits) }

    /// The rules of one enemy: the plain guard's, changed by its role.
    func rules(for role: EnemyRole) -> Enemy {
        var rules = enemy
        let own = roles[role]
        rules.range = own.range ?? rules.range
        rules.windup = own.windup ?? rules.windup
        rules.strike = own.strike ?? rules.strike
        rules.rest = own.rest ?? rules.rest
        rules.strikeReach = own.strikeReach ?? rules.strikeReach
        return rules
    }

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

    /// The ink arc of a slash that dashes to its guard. It runs `ahead` past the tip of the blade, cuts arrows and breaks off
    /// warnings, which costs a guard `stagger`. It never cuts a guard: every guard still needs its own press.
    struct Arc {
        var ahead = 46.0
        var stagger = 0.6
    }

    /// A slash from a wall, or within `window` seconds of one while in the air. Its ink reaches farther and cuts everyone it meets once.
    /// `reach` and `height` are for a slash on the spot, `ahead` lengthens the arc of a dash.
    struct WallCut {
        var window = 0.35
        var reach = 150.0
        var height = 56.0
        var ahead = 110.0
        /// What one of its cuts adds to the ring, and how long the combo lasts after it.
        var charge = 2
        var combo = 8.0
    }

    /// Fills with every cut guard. The world stands still while it is drawn: `windup` until the cut, `rest` after it.
    struct Ultimate {
        var kills = 10
        var windup = 0.22
        var rest = 0.26
        var ahead = 420.0
        var behind = 110.0
        var height = 170.0
        /// The ninja cannot be hurt for this long after it.
        var grace = 0.6
    }

    /// How guards walk, only in levels with `moves`. They stand still while they warn, strike and rest.
    struct Walk {
        struct Role {
            let speed: Double
            /// How close they come to the ninja, and how far they leave their place.
            let keep, leash: Double
            /// Whether they give way to a ninja that is closer than that.
            var backs = false
        }

        var sight = 340.0
        var height = 120.0
        var patrol = 45.0
        var patrolSpeed = 0.55
        var wait = 0.7
        /// The room to an edge or a wall, and to the next guard.
        var margin = 24.0
        var spacing = 74.0
        var sword = Role(speed: 62, keep: 66, leash: 130)
        var shield = Role(speed: 48, keep: 60, leash: 150)
        var spear = Role(speed: 46, keep: 112, leash: 90, backs: true)
        var archer = Role(speed: 52, keep: 200, leash: 80, backs: true)

        subscript(role: EnemyRole) -> Role {
            switch role {
            case .sword, .oni: sword
            case .spear: spear
            case .shield: shield
            case .archer: archer
            }
        }
    }

    /// Endless mode: sections follow each other to the right. Every `post`-th one is a guard post whose screen opens with
    /// the last cut, and each post makes the next guards a little harder.
    struct Rift {
        struct Share {
            let role: EnemyRole
            /// The depth from which it joins, and how often it is picked.
            let from: Int
            let share: Double
        }

        /// The same few guards are used over and over.
        var slots = 22
        /// How long a cut guard keeps its place, so its halves can fall.
        var clear = 0.9
        /// Sections are added this far ahead, and dropped this far behind.
        var ahead = 1500.0
        var behind = 900.0
        var post = 4
        var bonus = 100
        var metre = 40.0
        var perMetre = 2
        var archers = 2
        /// The way never leads below or above this.
        var low = -1200.0
        var high = 1600.0
        /// The share of its places that a section fills, and how much more with every depth.
        var crowd = 0.55
        var crowdMore = 0.1
        var roles = [
            Share(role: .sword, from: 1, share: 5), Share(role: .spear, from: 1, share: 1.5),
            Share(role: .archer, from: 2, share: 1.5), Share(role: .shield, from: 2, share: 2)
        ]
        /// The warnings keep their length up to depth `hasty` and then shrink slowly, never below `windLeast` of it.
        var hasty = 6
        var windLess = 0.03
        var windLeast = 0.7
        /// Guards rest less and walk faster with every depth.
        var restLess = 0.05
        var restLeast = 0.55
        var faster = 0.05
        var fastest = 1.5
        /// From these depths on a second, a third and a fourth guard may attack, but never two at the same moment.
        var second = 3
        var third = 6
        var fourth = 11
        var warnGap = 0.35
    }

    /// How guards hunt in Endless mode. They see farther, run until they are close, and then walk up as everywhere else.
    struct Hunt {
        /// The guard leans back for `windup`, runs along the floor, and then needs a long rest.
        struct Rush {
            /// The depths from which these roles charge. The others never do.
            var sword = 1
            var shield = 3
            var nearest = 130.0
            var farthest = 300.0
            var windup = 0.6
            var speed = 420.0
            var time = 0.62
            var reach = 44.0
            var rest = 1.4
            /// The time until the next charge or leap.
            var again = 3.0

            func from(_ role: EnemyRole) -> Int? {
                switch role {
                case .sword: sword
                case .shield: shield
                case .spear, .archer, .oni: nil
                }
            }
        }

        /// From depth `from` on, a guard that cannot walk to the ninja crouches and jumps to its floor, `near` points away from it.
        struct Leap {
            var from = 2
            var near = 120.0
            var farthest = 380.0
            /// The largest differences in height.
            var up = 200.0
            var down = 330.0
            var windup = 0.45
            var air = 0.5
            var rise = 70.0
            var rest = 0.5
            var again = 2.5
        }

        var sight = 620.0
        var height = 260.0
        /// This much farther away than its usual distance a guard stops running and walks.
        var slow = 70.0
        /// An archer comes this close.
        var shootFrom = 300.0
        var sword = 135.0
        var shield = 95.0
        var spear = 110.0
        var archer = 80.0
        var rush = Rush()
        var leap = Leap()

        /// How fast a role runs.
        subscript(role: EnemyRole) -> Double {
            switch role {
            case .sword, .oni: sword
            case .shield: shield
            case .spear: spear
            case .archer: archer
            }
        }
    }

    /// Plates in Endless mode: each takes one more hit. The growth is 1 after `metres` or `kills`, whichever is farther.
    /// One plate shows up from the growth `from` on, two from `veteranFrom` on, each up to its share of all guards.
    struct Armor {
        var metres = 1000.0
        var kills = 160.0
        var from = 0.12
        var slope = 0.8
        var most = 0.48
        var veteranFrom = 0.5
        var veteranSlope = 0.45
        var veteranMost = 0.4
        var hitsMost = 3
        var stagger = 0.6
        var score = 50
    }

    /// The light of Endless mode changes after so many metres or cut guards.
    struct Themes {
        var metres = 250.0
        var kills = 30.0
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

    /// What each role does differently from the plain sword guard above. An empty value stays the same.
    struct Roles {
        struct Role {
            let hits, score: Int
            var range, windup, strike, rest, strikeReach: Double?
        }

        var sword = Role(hits: 1, score: 100)
        /// Keeps the ninja away with a long, slow thrust.
        var spear = Role(hits: 1, score: 150, range: 130, windup: 0.75, strike: 0.16, rest: 1.5, strikeReach: 122)
        /// The first hit only tears the paper shield. A ground slam cuts straight through.
        var shield = Role(hits: 2, score: 200, windup: 0.65, rest: 1.4)
        /// Shoots one level arrow. A slash cuts it in the air.
        var archer = Role(hits: 1, score: 150, range: 420, windup: 0.8, strike: 0.1, rest: 2)
        /// The boss. Its own rules are in `Oni`.
        var oni = Role(hits: 27, score: 1000)

        subscript(role: EnemyRole) -> Role {
            switch role {
            case .sword: sword
            case .spear: spear
            case .shield: shield
            case .archer: archer
            case .oni: oni
            }
        }
    }

    struct Shield {
        /// A torn shield keeps its guard from attacking for this long.
        var stagger = 0.9
        var score = 50
    }

    struct Arrow {
        var speed = 330.0
        var length = 26.0
        /// How high above the archer's floor it flies.
        var height = 44.0
        var life = 1.6
        /// How many may be in the air at once.
        var most = 1
        var score = 25
    }

    /// The Oni warns, attacks and then stands open. Only then a hit counts. Lists hold one value for each of its three parts.
    struct Oni {
        struct Sweep {
            var range = 100.0
            var windup = 0.75
            var strike = 0.18
            var reach = 122.0
            var height = 50.0
        }

        struct Leap {
            var windup = 0.6
            var air = 0.65
            var rise = 95.0
            var reach = 84.0
            var height = 30.0
            var land = 0.12
        }

        /// Waves run along the floor until they meet a wall. In the last part one runs each way.
        struct Wave {
            var windup = 0.8
            var strike = 0.16
            var speed = 300.0
            var width = 34.0
            var height = 30.0
        }

        var width = 64.0
        var height = 110.0
        var walk = 80.0
        /// Each part ends after this many hits, and one opening takes at most `most`.
        var part = 9
        var most = 3
        var score = 50
        var order: [[OniAttack]] = [[.sweep, .leap], [.sweep, .wave, .leap], [.leap, .wave, .sweep]]
        var pause = [0.9, 0.75, 0.6]
        var open = [1.4, 1.25, 1.1]
        /// The pause when a part ends. The ninja gets a heart back.
        var roar = 1.2
        /// After this long without getting close enough for a sweep it leaps instead.
        var approach = 2.2
        var sweep = Sweep()
        var leap = Leap()
        var wave = Wave()

        func windup(_ attack: OniAttack) -> Double {
            switch attack {
            case .sweep: sweep.windup
            case .leap: leap.windup
            case .wave: wave.windup
            }
        }

        func strike(_ attack: OniAttack) -> Double {
            switch attack {
            case .sweep: sweep.strike
            case .leap: leap.land
            case .wave: wave.strike
            }
        }
    }

    /// Only in the stages. Every lantern fills them again.
    struct Hearts {
        var most = 3
        /// After losing the last one, nothing hurts for this long.
        var grace = 1.5
    }

    struct Score {
        var target = 50
        /// Each hit of a combo is worth this much more, up to `most` times the points.
        var step = 0.25
        var most = 3.0
        /// For every second under the time of the stage.
        var second = 20.0
        /// For a run without being hit.
        var unhurt = 500
        /// What a fall costs.
        var fall = 150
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
        /// How far the view looks up during a climb. It stays over the middle of a shaft up to this wide,
        /// and holds still while the ninja slides down less than `climbroom` between two jumps.
        var climbLead = 0.0
        var shaft = 300.0
        var climbroom = 25.0
        /// How far the view looks down during a long fall.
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
}
