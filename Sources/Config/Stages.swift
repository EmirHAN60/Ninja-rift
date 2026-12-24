/// The later stages. Every gap, wall and shelf fits the jumps and the dash of the first one.
extension LevelLayout {
    static let stages = [firstStage, secondStage, thirdStage, fourthStage, oniStage]

    /// Stage 2: bridges over the ink, the first spears, archers and shields.
    static let secondStage = LevelLayout(
        start: Spot(x: 80, y: 0),
        solids: [
            Solid(left: -600, bottom: -400, right: -60, top: 900),
            // A first chain, then an archer on a shelf.
            Solid(left: -60, bottom: -400, right: 1500, top: 0),
            Solid(left: 1080, bottom: 95, right: 1280, top: 108),
            Solid(left: 1610, bottom: -400, right: 2050, top: 0),
            Solid(left: 2170, bottom: -400, right: 2700, top: 60),
            // The climb.
            Solid(left: 2820, bottom: -400, right: 3300, top: 60),
            Solid(left: 3120, bottom: 190, right: 3150, top: 640),
            Solid(left: 3300, bottom: -400, right: 4700, top: 380),
            Solid(left: 3760, bottom: 475, right: 3920, top: 488),
            // The first shields.
            Solid(left: 4820, bottom: -20, right: 6100, top: 380),
            // Steps, a chain and the second climb.
            Solid(left: 6220, bottom: -20, right: 6380, top: 410),
            Solid(left: 6490, bottom: -20, right: 6640, top: 440),
            Solid(left: 6750, bottom: -20, right: 7710, top: 440),
            Solid(left: 7530, bottom: 570, right: 7560, top: 1080),
            Solid(left: 7710, bottom: 100, right: 9600, top: 820),
            Solid(left: 8260, bottom: 915, right: 8420, top: 928)
        ],
        ink: [
            Ink(left: 1500, right: 1610, surface: -75),
            Ink(left: 2050, right: 2170, surface: -75),
            Ink(left: 2700, right: 2820, surface: -15),
            Ink(left: 4700, right: 4820, surface: 305),
            Ink(left: 6100, right: 6220, surface: 305),
            Ink(left: 6380, right: 6490, surface: 335),
            Ink(left: 6640, right: 6750, surface: 365)
        ],
        lanterns: [
            Spot(x: 1660, y: 0),
            Spot(x: 2210, y: 60),
            Spot(x: 2870, y: 60),
            Spot(x: 3390, y: 380),
            Spot(x: 4880, y: 380),
            Spot(x: 6810, y: 440),
            Spot(x: 7800, y: 820)
        ],
        target: Spot(x: 330, y: 0),
        enemies: [
            EnemySpot(x: 600, y: 0),
            EnemySpot(x: 740, y: 0),
            EnemySpot(x: 880, y: 0, role: .spear),
            EnemySpot(x: 1180, y: 108, role: .archer),
            EnemySpot(x: 1360, y: 0),
            EnemySpot(x: 1820, y: 0, role: .spear),
            EnemySpot(x: 1950, y: 0),
            EnemySpot(x: 2430, y: 60),
            EnemySpot(x: 2590, y: 60, role: .archer),
            EnemySpot(x: 3700, y: 380),
            EnemySpot(x: 3840, y: 380, role: .spear),
            EnemySpot(x: 3840, y: 488),
            EnemySpot(x: 3980, y: 380),
            EnemySpot(x: 4180, y: 380, role: .archer),
            EnemySpot(x: 5200, y: 380, role: .shield),
            EnemySpot(x: 5340, y: 380),
            EnemySpot(x: 5500, y: 380, role: .shield),
            EnemySpot(x: 7080, y: 440, role: .spear),
            EnemySpot(x: 7220, y: 440),
            EnemySpot(x: 7360, y: 440, role: .archer),
            EnemySpot(x: 8200, y: 820),
            EnemySpot(x: 8340, y: 820, role: .shield),
            EnemySpot(x: 8340, y: 928, role: .archer),
            EnemySpot(x: 8480, y: 820, role: .spear),
            EnemySpot(x: 8620, y: 820),
            EnemySpot(x: 1120, y: 0),
            EnemySpot(x: 4320, y: 380),
            EnemySpot(x: 5640, y: 380),
            EnemySpot(x: 5780, y: 380, role: .spear),
            EnemySpot(x: 8060, y: 820),
            EnemySpot(x: 8760, y: 820, role: .shield)
        ],
        finish: Spot(x: 9050, y: 820),
        below: 130,
        stage: Stage(number: 2, par: 60, stars: [5800, 8600]),
        moves: true
    )

    /// Stage 3: narrow steps over the ink between longer chains.
    static let thirdStage = LevelLayout(
        start: Spot(x: 80, y: 0),
        solids: [
            Solid(left: -600, bottom: -400, right: -60, top: 900),
            Solid(left: -60, bottom: -400, right: 900, top: 0),
            // Steps over the ink, with room to fight between them.
            Solid(left: 1010, bottom: -400, right: 1130, top: 0),
            Solid(left: 1240, bottom: -400, right: 1350, top: 30),
            Solid(left: 1460, bottom: -400, right: 1580, top: 60),
            Solid(left: 1690, bottom: -400, right: 2200, top: 60),
            Solid(left: 2310, bottom: -400, right: 2430, top: 90),
            Solid(left: 2540, bottom: -400, right: 2650, top: 120),
            Solid(left: 2760, bottom: -400, right: 3420, top: 120),
            Solid(left: 3530, bottom: -400, right: 3640, top: 120),
            Solid(left: 3750, bottom: -400, right: 3850, top: 150),
            Solid(left: 3960, bottom: -400, right: 4880, top: 150),
            Solid(left: 4700, bottom: 280, right: 4730, top: 800),
            Solid(left: 4880, bottom: -400, right: 6300, top: 550),
            Solid(left: 5200, bottom: 645, right: 5360, top: 658),
            // Narrow steps again, then the last and longest chain.
            Solid(left: 6420, bottom: 0, right: 6530, top: 580),
            Solid(left: 6640, bottom: 0, right: 6750, top: 610),
            Solid(left: 6860, bottom: 0, right: 7560, top: 610),
            Solid(left: 7680, bottom: 0, right: 7790, top: 640),
            Solid(left: 7900, bottom: 0, right: 9800, top: 640),
            Solid(left: 8300, bottom: 735, right: 8460, top: 748),
            Solid(left: 8580, bottom: 735, right: 8740, top: 748)
        ],
        ink: [
            Ink(left: 900, right: 1010, surface: -75),
            Ink(left: 1130, right: 1240, surface: -75),
            Ink(left: 1350, right: 1460, surface: -45),
            Ink(left: 1580, right: 1690, surface: -15),
            Ink(left: 2200, right: 2310, surface: -15),
            Ink(left: 2430, right: 2540, surface: 15),
            Ink(left: 2650, right: 2760, surface: 45),
            Ink(left: 3420, right: 3530, surface: 45),
            Ink(left: 3640, right: 3750, surface: 45),
            Ink(left: 3850, right: 3960, surface: 75),
            Ink(left: 6300, right: 6420, surface: 475),
            Ink(left: 6530, right: 6640, surface: 505),
            Ink(left: 6750, right: 6860, surface: 535),
            Ink(left: 7560, right: 7680, surface: 535),
            Ink(left: 7790, right: 7900, surface: 565)
        ],
        lanterns: [
            Spot(x: 1740, y: 60),
            Spot(x: 2810, y: 120),
            Spot(x: 4010, y: 150),
            Spot(x: 4970, y: 550),
            Spot(x: 6910, y: 610),
            Spot(x: 7950, y: 640)
        ],
        target: Spot(x: 330, y: 0),
        enemies: [
            EnemySpot(x: 560, y: 0),
            EnemySpot(x: 760, y: 0, role: .archer),
            EnemySpot(x: 1950, y: 60, role: .shield),
            EnemySpot(x: 2090, y: 60, role: .archer),
            EnemySpot(x: 3040, y: 120, role: .spear),
            EnemySpot(x: 3180, y: 120),
            EnemySpot(x: 3320, y: 120, role: .spear),
            EnemySpot(x: 4290, y: 150, role: .shield),
            EnemySpot(x: 4430, y: 150, role: .archer),
            EnemySpot(x: 5280, y: 550, role: .shield),
            EnemySpot(x: 5280, y: 658, role: .archer),
            EnemySpot(x: 5420, y: 550, role: .spear),
            EnemySpot(x: 5560, y: 550),
            EnemySpot(x: 5880, y: 550, role: .shield),
            EnemySpot(x: 6020, y: 550, role: .spear),
            EnemySpot(x: 7160, y: 610, role: .shield),
            EnemySpot(x: 7300, y: 610),
            EnemySpot(x: 7440, y: 610, role: .archer),
            EnemySpot(x: 8240, y: 640),
            EnemySpot(x: 8380, y: 640, role: .spear),
            EnemySpot(x: 8380, y: 748, role: .archer),
            EnemySpot(x: 8520, y: 640, role: .shield),
            EnemySpot(x: 8660, y: 640),
            EnemySpot(x: 8660, y: 748),
            EnemySpot(x: 8800, y: 640, role: .spear),
            EnemySpot(x: 4570, y: 150),
            EnemySpot(x: 5720, y: 550),
            EnemySpot(x: 6160, y: 550, role: .archer),
            EnemySpot(x: 8100, y: 640),
            EnemySpot(x: 8940, y: 640, role: .shield),
            EnemySpot(x: 9080, y: 640)
        ],
        finish: Spot(x: 9250, y: 640),
        below: 130,
        stage: Stage(number: 3, par: 60, stars: [7400, 12000]),
        moves: true
    )

    /// Stage 4: a tower of three climbs, with a fight on every floor.
    static let fourthStage = LevelLayout(
        start: Spot(x: 80, y: 0),
        solids: [
            Solid(left: -600, bottom: -400, right: -60, top: 900),
            // Three climbs, each with a fight on top.
            Solid(left: -60, bottom: -400, right: 660, top: 0),
            Solid(left: 480, bottom: 130, right: 510, top: 760),
            Solid(left: 660, bottom: -400, right: 1800, top: 500),
            Solid(left: 1620, bottom: 630, right: 1650, top: 1260),
            Solid(left: 1800, bottom: 100, right: 2800, top: 1000),
            Solid(left: 2160, bottom: 1095, right: 2320, top: 1108),
            Solid(left: 2920, bottom: 600, right: 3700, top: 1000),
            Solid(left: 3520, bottom: 1130, right: 3550, top: 1760),
            Solid(left: 3700, bottom: 600, right: 5200, top: 1500),
            Solid(left: 4160, bottom: 1595, right: 4320, top: 1608),
            // One step over the ink and the last climb.
            Solid(left: 5310, bottom: 1000, right: 5430, top: 1530),
            Solid(left: 5540, bottom: 1000, right: 6300, top: 1530),
            Solid(left: 6120, bottom: 1660, right: 6150, top: 2300),
            Solid(left: 6300, bottom: 1000, right: 8200, top: 1980),
            Solid(left: 6760, bottom: 2075, right: 6920, top: 2088)
        ],
        ink: [
            Ink(left: 2800, right: 2920, surface: 925),
            Ink(left: 5200, right: 5310, surface: 1425),
            Ink(left: 5430, right: 5540, surface: 1455)
        ],
        lanterns: [
            Spot(x: 750, y: 500),
            Spot(x: 1890, y: 1000),
            Spot(x: 2970, y: 1000),
            Spot(x: 3790, y: 1500),
            Spot(x: 5590, y: 1530),
            Spot(x: 6390, y: 1980)
        ],
        target: Spot(x: 280, y: 0),
        enemies: [
            EnemySpot(x: 1060, y: 500),
            EnemySpot(x: 1200, y: 500, role: .shield),
            EnemySpot(x: 1340, y: 500, role: .archer),
            EnemySpot(x: 2160, y: 1000, role: .spear),
            EnemySpot(x: 2240, y: 1108, role: .archer),
            EnemySpot(x: 2300, y: 1000),
            EnemySpot(x: 2440, y: 1000, role: .spear),
            EnemySpot(x: 3240, y: 1000, role: .shield),
            EnemySpot(x: 3380, y: 1000, role: .shield),
            EnemySpot(x: 4100, y: 1500),
            EnemySpot(x: 4240, y: 1500, role: .spear),
            EnemySpot(x: 4240, y: 1608),
            EnemySpot(x: 4380, y: 1500, role: .shield),
            EnemySpot(x: 4540, y: 1500, role: .archer),
            EnemySpot(x: 4820, y: 1500, role: .shield),
            EnemySpot(x: 5840, y: 1530, role: .shield),
            EnemySpot(x: 5980, y: 1530, role: .archer),
            EnemySpot(x: 6700, y: 1980, role: .spear),
            EnemySpot(x: 6840, y: 1980, role: .shield),
            EnemySpot(x: 6840, y: 2088),
            EnemySpot(x: 6980, y: 1980),
            EnemySpot(x: 7120, y: 1980, role: .archer),
            EnemySpot(x: 7340, y: 1980, role: .shield),
            EnemySpot(x: 920, y: 500),
            EnemySpot(x: 1480, y: 500, role: .spear),
            EnemySpot(x: 2580, y: 1000),
            EnemySpot(x: 4680, y: 1500),
            EnemySpot(x: 4960, y: 1500, role: .spear),
            EnemySpot(x: 6560, y: 1980),
            EnemySpot(x: 7480, y: 1980)
        ],
        finish: Spot(x: 7650, y: 1980),
        below: 130,
        stage: Stage(number: 4, par: 60, stars: [5200, 10000]),
        moves: true
    )

    /// Stage 5: the Oni on one flat floor between two walls. The gate opens once the Oni is cut.
    static let oniStage = LevelLayout(
        start: Spot(x: 90, y: 0),
        solids: [
            Solid(left: -600, bottom: -400, right: 0, top: 900),
            Solid(left: 0, bottom: -400, right: 960, top: 0),
            Solid(left: 960, bottom: -400, right: 1560, top: 900)
        ],
        ink: [],
        lanterns: [],
        target: nil,
        enemies: [EnemySpot(x: 620, y: 0, role: .oni)],
        finish: Spot(x: 800, y: 0),
        stage: Stage(number: 5, par: 75, stars: [5000, 6500]),
        viewRange: -100...1000,
        moves: true
    )
}
