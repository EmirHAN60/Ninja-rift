/// One kind of section of Endless mode. (0, 0) is the floor where it begins, `rise` the floor where it ends.
/// Widths of blocks are multiples of 30, so that all of them can be cut from the same picture.
/// `SECTIONS` in Web/index.html holds the same places.
struct RiftSection {
    typealias Solid = LevelLayout.Solid
    typealias Spot = LevelLayout.Spot

    let name: String
    let width: Double
    let rise: Double
    let solids: [Solid]
    /// From left to right. The ink always lies 75 below the floor.
    var ink: [ClosedRange<Double>] = []
    /// Guards stand at the first of these; at more of them the deeper the run gets.
    let spots: [Spot]
    /// Only a guard post has a screen. It opens with the last cut.
    var door: Solid?

    static let all = [
        RiftSection(
            name: "field", width: 900, rise: 0,
            solids: [
                Solid(left: 0, bottom: -520, right: 900, top: 0)
            ],
            spots: [
                Spot(x: 420, y: 0), Spot(x: 560, y: 0), Spot(x: 800, y: 0), Spot(x: 700, y: 0)
            ]
        ),
        RiftSection(
            name: "pools", width: 930, rise: 0,
            solids: [
                Solid(left: 0, bottom: -520, right: 270, top: 0),
                Solid(left: 390, bottom: -520, right: 660, top: 0),
                Solid(left: 780, bottom: -520, right: 930, top: 0)
            ],
            ink: [270...390, 660...780],
            spots: [
                Spot(x: 590, y: 0), Spot(x: 480, y: 0), Spot(x: 870, y: 0)
            ]
        ),
        RiftSection(
            name: "shelf", width: 990, rise: 0,
            solids: [
                Solid(left: 0, bottom: -520, right: 990, top: 0),
                Solid(left: 420, bottom: 95, right: 720, top: 108)
            ],
            spots: [
                Spot(x: 480, y: 0), Spot(x: 570, y: 108), Spot(x: 660, y: 0), Spot(x: 870, y: 0),
                Spot(x: 670, y: 108)
            ]
        ),
        RiftSection(
            name: "climb", width: 1050, rise: 380,
            solids: [
                Solid(left: 0, bottom: -520, right: 660, top: 0),
                Solid(left: 480, bottom: 130, right: 510, top: 640),
                Solid(left: 660, bottom: -140, right: 1050, top: 380)
            ],
            spots: [
                Spot(x: 730, y: 380), Spot(x: 330, y: 0), Spot(x: 870, y: 380), Spot(x: 990, y: 380)
            ]
        ),
        RiftSection(
            name: "tower", width: 1200, rise: 640,
            solids: [
                Solid(left: 0, bottom: -520, right: 510, top: 0),
                Solid(left: 330, bottom: 130, right: 360, top: 560),
                Solid(left: 510, bottom: -200, right: 990, top: 320),
                Solid(left: 810, bottom: 450, right: 840, top: 900),
                Solid(left: 990, bottom: 120, right: 1200, top: 640)
            ],
            spots: [
                Spot(x: 580, y: 320), Spot(x: 720, y: 320), Spot(x: 1060, y: 640), Spot(x: 250, y: 0)
            ]
        ),
        RiftSection(
            name: "drop", width: 960, rise: -260,
            solids: [
                Solid(left: 0, bottom: -520, right: 360, top: 0),
                Solid(left: 360, bottom: -780, right: 960, top: -260)
            ],
            spots: [
                Spot(x: 560, y: -260), Spot(x: 700, y: -260), Spot(x: 860, y: -260)
            ]
        ),
        RiftSection(
            name: "steps", width: 1020, rise: 180,
            solids: [
                Solid(left: 0, bottom: -520, right: 240, top: 0),
                Solid(left: 330, bottom: -460, right: 480, top: 60),
                Solid(left: 570, bottom: -400, right: 720, top: 120),
                Solid(left: 810, bottom: -340, right: 1020, top: 180)
            ],
            ink: [240...330, 480...570, 720...810],
            spots: [
                Spot(x: 405, y: 60), Spot(x: 645, y: 120), Spot(x: 930, y: 180)
            ]
        ),
        RiftSection(
            name: "tunnel", width: 990, rise: 0,
            solids: [
                Solid(left: 0, bottom: -520, right: 990, top: 0),
                Solid(left: 330, bottom: 160, right: 750, top: 520)
            ],
            spots: [
                Spot(x: 420, y: 0), Spot(x: 560, y: 0), Spot(x: 880, y: 0), Spot(x: 700, y: 0)
            ]
        ),
        RiftSection(
            name: "ledges", width: 1080, rise: 380,
            solids: [
                Solid(left: 0, bottom: -520, right: 690, top: 0),
                Solid(left: 270, bottom: 95, right: 420, top: 108),
                Solid(left: 510, bottom: 130, right: 540, top: 640),
                Solid(left: 690, bottom: -140, right: 1080, top: 380),
                Solid(left: 840, bottom: 475, right: 990, top: 488)
            ],
            spots: [
                Spot(x: 345, y: 108), Spot(x: 760, y: 380), Spot(x: 900, y: 380), Spot(x: 400, y: 0),
                Spot(x: 915, y: 488)
            ]
        ),
        RiftSection(
            name: "post", width: 1050, rise: 0,
            solids: [
                Solid(left: 0, bottom: -520, right: 1050, top: 0),
                Solid(left: 330, bottom: 95, right: 570, top: 108)
            ],
            spots: [
                Spot(x: 420, y: 0), Spot(x: 560, y: 0), Spot(x: 450, y: 108), Spot(x: 700, y: 0),
                Spot(x: 840, y: 0), Spot(x: 300, y: 0)
            ],
            door: Solid(left: 990, bottom: 0, right: 1020, top: 900)
        ),
        RiftSection(
            name: "high post", width: 1230, rise: 380,
            solids: [
                Solid(left: 0, bottom: -520, right: 480, top: 0),
                Solid(left: 300, bottom: 130, right: 330, top: 640),
                Solid(left: 480, bottom: -140, right: 1230, top: 380),
                Solid(left: 660, bottom: 475, right: 900, top: 488)
            ],
            spots: [
                Spot(x: 620, y: 380), Spot(x: 760, y: 380), Spot(x: 780, y: 488), Spot(x: 900, y: 380),
                Spot(x: 1040, y: 380), Spot(x: 230, y: 0)
            ],
            door: Solid(left: 1170, bottom: 380, right: 1200, top: 1280)
        )
    ]
}
