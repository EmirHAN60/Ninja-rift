/// The one small test level: target, twin walls, raised platform, paper-tear enemy, gate.
/// `LEVEL` in Web/index.html holds the same positions.
struct LevelLayout {
    struct Solid {
        let left, bottom, right, top: Double
    }

    struct Spot {
        let x, y: Double
    }

    let start = Spot(x: 80, y: 0)
    let solids = [
        Solid(left: -600, bottom: -400, right: 1340, top: 0),
        Solid(left: 1160, bottom: 130, right: 1190, top: 660),
        Solid(left: 1340, bottom: -400, right: 1900, top: 400),
        Solid(left: 1990, bottom: -400, right: 3700, top: 400)
    ]
    /// Falling below its top starts the run again.
    let ink = Solid(left: 1900, bottom: -400, right: 1990, top: 340)
    let target = Spot(x: 620, y: 0)
    let enemy = Spot(x: 2560, y: 400)
    /// The paper starts to tear when the ninja passes this point.
    let enemyTrigger = 2120.0
    let finish = 2960.0

    static let test = LevelLayout()
}
