import Foundation

/// The places of everything in a level. `LEVEL`, `COMBAT` and `CHAIN` in Web/index.html hold the same positions.
struct LevelLayout {
    struct Solid {
        let left, bottom, right, top: Double
    }

    struct Ink {
        let left, right, surface: Double
    }

    struct Spot {
        let x, y: Double
    }

    struct EnemySpot {
        let x, y: Double
        /// Wears the ornate Oni mask. The rules are the same for all enemies.
        var isElite = false
    }

    let start: Spot
    let solids: [Solid]
    let ink: [Ink]
    /// Passing a lantern lights it. A fall into the ink leads back to the last one.
    let lanterns: [Spot]
    let target: Spot?
    let enemies: [EnemySpot]
    let finish: Spot?
    /// How far below an enemy's floor its entrance can start.
    var below = 1.0
    /// The pause before all enemies come back once every one is cut. Without a value they never do.
    var returnAfter: Double?
    /// All enemies stand there from the start, without an entrance.
    var isReady = false
    /// The view holds still around this place. Without a value it follows the ninja.
    var viewCenter: Double?

    /// The level the game opens with.
    static var opening: LevelLayout {
        var level = GameConfig.standard.test.opening
        #if DEBUG
        // For screenshots: `-level stage`, `-level combat` or `-level chain`.
        if let name = UserDefaults.standard.string(forKey: "level") { level = GameConfig.Test.Level(rawValue: name) ?? level }
        #endif
        switch level {
        case .chain: return chainTest
        case .combat: return combatTest
        case .stage: return firstStage
        }
    }

    /// The first stage: climbs, jumps over ink, pillars, guards and the Oni in front of the gate.
    static let firstStage = LevelLayout(
        start: Spot(x: 80, y: 0),
        solids: [
            Solid(left: -600, bottom: -400, right: -60, top: 900),
            // Learn: a target and the first climb.
            Solid(left: -60, bottom: -400, right: 1340, top: 0),
            Solid(left: 1160, bottom: 130, right: 1190, top: 660),
            Solid(left: 1340, bottom: -400, right: 2500, top: 400),
            // Three jumps over the ink.
            Solid(left: 2600, bottom: 60, right: 3000, top: 400),
            Solid(left: 3130, bottom: 60, right: 3450, top: 430),
            Solid(left: 3580, bottom: 60, right: 4860, top: 400),
            // The second climb and two guards in a row.
            Solid(left: 4680, bottom: 530, right: 4710, top: 1120),
            Solid(left: 4860, bottom: 220, right: 5900, top: 860),
            // Narrow pillars.
            Solid(left: 6040, bottom: 520, right: 6170, top: 800),
            Solid(left: 6310, bottom: 520, right: 6420, top: 820),
            Solid(left: 6560, bottom: 520, right: 6660, top: 800),
            // Guards close to the edge.
            Solid(left: 6800, bottom: 440, right: 7490, top: 760),
            Solid(left: 7640, bottom: 440, right: 8000, top: 760),
            // The third climb, above ink.
            Solid(left: 8160, bottom: 440, right: 8400, top: 760),
            Solid(left: 8370, bottom: 910, right: 8400, top: 1560),
            Solid(left: 8520, bottom: 440, right: 9130, top: 1300),
            // The last jumps, a guard and the Oni.
            Solid(left: 9270, bottom: 980, right: 9480, top: 1300),
            Solid(left: 9630, bottom: 980, right: 11400, top: 1300)
        ],
        ink: [
            Ink(left: 2500, right: 2600, surface: 325),
            Ink(left: 3000, right: 3130, surface: 325),
            Ink(left: 3450, right: 3580, surface: 325),
            Ink(left: 5900, right: 6800, surface: 720),
            Ink(left: 7490, right: 7640, surface: 685),
            Ink(left: 8000, right: 8160, surface: 685),
            Ink(left: 8400, right: 8520, surface: 685),
            Ink(left: 9130, right: 9270, surface: 1225),
            Ink(left: 9480, right: 9630, surface: 1225)
        ],
        lanterns: [
            Spot(x: 1480, y: 400),
            Spot(x: 3650, y: 400),
            Spot(x: 4960, y: 860),
            Spot(x: 6880, y: 760),
            Spot(x: 8230, y: 760),
            Spot(x: 8620, y: 1300),
            Spot(x: 9700, y: 1300)
        ],
        target: Spot(x: 620, y: 0),
        enemies: [
            EnemySpot(x: 2060, y: 400),
            EnemySpot(x: 4250, y: 400),
            EnemySpot(x: 5400, y: 860),
            EnemySpot(x: 5720, y: 860),
            EnemySpot(x: 7350, y: 760),
            EnemySpot(x: 7890, y: 760),
            EnemySpot(x: 8990, y: 1300),
            EnemySpot(x: 10090, y: 1300),
            EnemySpot(x: 10370, y: 1300, isElite: true)
        ],
        finish: Spot(x: 10740, y: 1300)
    )

    /// The combat test: four enemies at different heights, a climb and a gate.
    static let combatTest = LevelLayout(
        start: Spot(x: 80, y: 0),
        solids: [
            Solid(left: -600, bottom: -400, right: -60, top: 900),
            Solid(left: -60, bottom: -400, right: 1640, top: 0),
            Solid(left: 700, bottom: 69, right: 940, top: 95),
            Solid(left: 1060, bottom: 164, right: 1320, top: 190),
            Solid(left: 1460, bottom: 130, right: 1490, top: 560),
            Solid(left: 1640, bottom: -400, right: 3000, top: 380)
        ],
        ink: [],
        lanterns: [],
        target: Spot(x: 330, y: 0),
        enemies: [
            EnemySpot(x: 500, y: 0),
            EnemySpot(x: 830, y: 95),
            EnemySpot(x: 1200, y: 190),
            EnemySpot(x: 1840, y: 380)
        ],
        finish: Spot(x: 2250, y: 380),
        below: 400,
        returnAfter: 1.5
    )

    /// The chain test: four enemies close together, all ready from the start and in view at once.
    /// It has no gate; a restart sets it up again.
    static let chainTest = LevelLayout(
        start: Spot(x: 70, y: 0),
        solids: [
            Solid(left: -400, bottom: -400, right: 0, top: 900),
            Solid(left: 0, bottom: -400, right: 680, top: 0),
            Solid(left: 680, bottom: -400, right: 1080, top: 900),
            Solid(left: 315, bottom: 95, right: 445, top: 108)
        ],
        ink: [],
        lanterns: [],
        target: nil,
        enemies: [
            EnemySpot(x: 240, y: 0),
            EnemySpot(x: 380, y: 0),
            EnemySpot(x: 520, y: 0),
            EnemySpot(x: 380, y: 108)
        ],
        finish: nil,
        isReady: true,
        viewCenter: 340
    )
}
