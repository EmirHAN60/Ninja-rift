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
        Solid(left: -600, bottom: -400, right: -60, top: 900),
        Solid(left: -60, bottom: -400, right: 1340, top: 0),
        Solid(left: 1160, bottom: 130, right: 1190, top: 660),
        Solid(left: 1340, bottom: -400, right: 3700, top: 400)
    ]
    let target = Spot(x: 620, y: 0)
    let enemy = Spot(x: 2460, y: 400)
    let finish = 2960.0

    static let test = LevelLayout()
}
