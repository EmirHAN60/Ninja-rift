import Foundation

/// Every sound of the game. They are computed from layers; there are no recordings.
enum Sound: String, CaseIterable {
    case slash1, slash2, slash3, slash4, dash, cut, straw, shield, clang, arrow
    case jump, wallJump, land, dive, slam, hurt, warn, strike, tear, lantern, gate, fall, roar, oniOpen, wave, press
    case drum, stormReady, stormDraw, storm, wallCut
    /// A plate that takes the blow, the last plate, the warning of a charge, and the charge.
    case plate, plateBreak, growl, rush
    /// A ringing blade over each cut of a combo, one step higher every time.
    case note1, note2, note3, note4, note5, note6, note7, note8

    static let notes = [Sound.note1, .note2, .note3, .note4, .note5, .note6, .note7, .note8]

    /// What matters most sounds first. Warnings come before cuts: they can save a life.
    var weight: Int {
        switch self {
        case .storm: 9
        case .warn, .growl, .hurt, .roar: 8
        case .slam, .stormDraw: 7
        case .stormReady, .wallCut: 6
        case .clang, .plate, .plateBreak, .shield, .cut, .oniOpen, .gate: 5
        case .drum, .straw, .arrow, .note1, .note2, .note3, .note4, .note5, .note6, .note7, .note8: 4
        default: 2
        }
    }
}

/// What happens when many sounds meet in one frame. `SOUND_LIMITS` in Web/index.html holds the same numbers.
enum SoundMix {
    /// How many new sounds one frame may start, and how many play at once.
    static let starts = 4
    static let voices = 12
    /// The same sound never starts twice within this time.
    static let gap = 0.045

    /// The few that matter most, with only the highest note of the chain among them.
    static func choose(_ asked: Set<Sound>) -> [Sound] {
        let top = Sound.notes.last(where: asked.contains)
        let left = asked.filter { !Sound.notes.contains($0) || $0 == top }
        return Array(left.sorted { ($0.weight, $1.rawValue) > ($1.weight, $0.rawValue) }.prefix(starts))
    }

    /// Which voice plays a new sound: a free one, or else the oldest of the least important ones, or none if all matter more.
    static func voice(for sound: Sound, among playing: [(weight: Int, start: Double, end: Double)], at now: Double) -> Int? {
        if let free = playing.firstIndex(where: { $0.end <= now }) { return free }
        let oldest = playing.indices.min { (playing[$0].weight, playing[$0].start) < (playing[$1].weight, playing[$1].start) }
        return oldest.flatMap { playing[$0].weight > sound.weight ? nil : $0 }
    }
}

/// How each sound is made. `SOUNDS` and `BEDS` in Web/index.html hold the same numbers.
struct SoundRecipe {
    enum Kind {
        case sine, triangle, noise, pluck
        /// Rings like struck steel.
        case metal
        /// The bright tick of steel: noise with everything but its highest part taken away. It has no pitch.
        case edge
    }

    struct Layer {
        let kind: Kind
        /// Seconds.
        let start, length, attack: Double
        /// Hertz. For noise it is the middle of the band that passes, and `ring` its resonance.
        let from, to: Double
        let gain, ring: Double

        init(_ kind: Kind, start: Double, length: Double, attack: Double, from: Double = 1, to: Double = 1, gain: Double, ring: Double = 1) {
            self.kind = kind
            self.start = start
            self.length = length
            self.attack = attack
            self.from = from
            self.to = to
            self.gain = gain
            self.ring = ring
        }
    }

    /// The highest peak. This is the balance of the mix.
    let level: Double
    /// Pushes the sum against a soft ceiling, which makes it denser and harder.
    var drive: Double?
    let layers: [Layer]

    static let all: [Sound: SoundRecipe] = [
        .slash1: SoundRecipe(level: 0.5, drive: 1.5, layers: [
            Layer(.edge, start: 0, length: 0.016, attack: 0.0003, gain: 1),
            Layer(.edge, start: 0.006, length: 0.075, attack: 0.01, gain: 0.42),
            Layer(.noise, start: 0.002, length: 0.07, attack: 0.004, from: 3800, to: 5900, gain: 0.5, ring: 2.2),
            Layer(.metal, start: 0, length: 0.13, attack: 0.0005, from: 2350, to: 2300, gain: 0.26)
        ]),
        .slash2: SoundRecipe(level: 0.5, drive: 1.5, layers: [
            Layer(.edge, start: 0, length: 0.016, attack: 0.0003, gain: 1),
            Layer(.edge, start: 0.004, length: 0.08, attack: 0.006, gain: 0.42),
            Layer(.noise, start: 0.002, length: 0.07, attack: 0.004, from: 5900, to: 3400, gain: 0.5, ring: 2.2),
            Layer(.metal, start: 0, length: 0.13, attack: 0.0005, from: 2620, to: 2560, gain: 0.26)
        ]),
        .slash3: SoundRecipe(level: 0.52, drive: 1.5, layers: [
            Layer(.edge, start: 0, length: 0.014, attack: 0.0003, gain: 1.1),
            Layer(.edge, start: 0.004, length: 0.065, attack: 0.004, gain: 0.5),
            Layer(.noise, start: 0.002, length: 0.06, attack: 0.003, from: 4600, to: 6200, gain: 0.45, ring: 2.4),
            Layer(.metal, start: 0, length: 0.15, attack: 0.0005, from: 2950, to: 2880, gain: 0.28)
        ]),
        .slash4: SoundRecipe(level: 0.62, drive: 1.9, layers: [
            Layer(.edge, start: 0, length: 0.02, attack: 0.0003, gain: 1.1),
            Layer(.edge, start: 0.008, length: 0.14, attack: 0.014, gain: 0.45),
            Layer(.noise, start: 0.003, length: 0.13, attack: 0.008, from: 2200, to: 5800, gain: 0.6, ring: 1.8),
            Layer(.sine, start: 0, length: 0.09, attack: 0.002, from: 230, to: 80, gain: 0.45),
            Layer(.metal, start: 0, length: 0.24, attack: 0.0005, from: 1960, to: 1900, gain: 0.3)
        ]),
        .dash: SoundRecipe(level: 0.52, drive: 1.4, layers: [
            Layer(.edge, start: 0, length: 0.018, attack: 0.0003, gain: 0.9),
            Layer(.edge, start: 0.01, length: 0.13, attack: 0.03, gain: 0.4),
            Layer(.noise, start: 0.004, length: 0.14, attack: 0.01, from: 1800, to: 5800, gain: 0.8, ring: 1.8),
            Layer(.metal, start: 0, length: 0.12, attack: 0.0005, from: 2100, to: 2350, gain: 0.18),
            Layer(.sine, start: 0, length: 0.07, attack: 0.003, from: 300, to: 120, gain: 0.25)
        ]),
        .cut: SoundRecipe(level: 0.88, drive: 2.6, layers: [
            Layer(.edge, start: 0, length: 0.014, attack: 0.0002, gain: 1.5),
            Layer(.edge, start: 0.012, length: 0.07, attack: 0.002, gain: 0.6),
            Layer(.noise, start: 0.002, length: 0.085, attack: 0.0005, from: 5600, to: 1100, gain: 0.8, ring: 0.9),
            Layer(.triangle, start: 0, length: 0.035, attack: 0.0005, from: 760, to: 150, gain: 0.5),
            Layer(.sine, start: 0, length: 0.09, attack: 0.001, from: 190, to: 55, gain: 0.7),
            Layer(.metal, start: 0, length: 0.2, attack: 0.0005, from: 2480, to: 2420, gain: 0.32)
        ]),
        .wallCut: SoundRecipe(level: 0.84, drive: 2.1, layers: [
            Layer(.edge, start: 0, length: 0.02, attack: 0.0003, gain: 1.4),
            Layer(.edge, start: 0.01, length: 0.2, attack: 0.012, gain: 0.55),
            Layer(.noise, start: 0.003, length: 0.18, attack: 0.004, from: 6200, to: 1500, gain: 0.7, ring: 1.6),
            Layer(.metal, start: 0, length: 0.42, attack: 0.0005, from: 1760, to: 1700, gain: 0.36),
            Layer(.metal, start: 0.004, length: 0.3, attack: 0.0005, from: 2637, to: 2570, gain: 0.2),
            Layer(.sine, start: 0, length: 0.12, attack: 0.001, from: 210, to: 58, gain: 0.55)
        ]),
        .straw: SoundRecipe(level: 0.66, drive: 1.6, layers: [
            Layer(.noise, start: 0, length: 0.02, attack: 0.0005, from: 6500, to: 4000, gain: 0.9, ring: 0.9),
            Layer(.noise, start: 0.002, length: 0.1, attack: 0.001, from: 2800, to: 1300, gain: 1, ring: 0.8),
            Layer(.triangle, start: 0, length: 0.07, attack: 0.001, from: 360, to: 170, gain: 0.6)
        ]),
        .shield: SoundRecipe(level: 0.8, drive: 1.9, layers: [
            Layer(.noise, start: 0, length: 0.025, attack: 0.0005, from: 5000, to: 2600, gain: 1, ring: 0.8),
            Layer(.noise, start: 0.004, length: 0.2, attack: 0.002, from: 2000, to: 500, gain: 0.8, ring: 0.7),
            Layer(.triangle, start: 0, length: 0.12, attack: 0.001, from: 300, to: 95, gain: 0.8),
            Layer(.metal, start: 0, length: 0.3, attack: 0.001, from: 430, to: 425, gain: 0.35)
        ]),
        .clang: SoundRecipe(level: 0.68, drive: 1.8, layers: [
            Layer(.edge, start: 0, length: 0.012, attack: 0.0002, gain: 1.2),
            Layer(.metal, start: 0, length: 0.46, attack: 0.0003, from: 1190, to: 1180, gain: 0.5),
            Layer(.metal, start: 0.001, length: 0.36, attack: 0.0003, from: 1683, to: 1672, gain: 0.36),
            Layer(.triangle, start: 0, length: 0.04, attack: 0.0005, from: 520, to: 180, gain: 0.5)
        ]),
        .plate: SoundRecipe(level: 0.8, drive: 2.3, layers: [
            Layer(.edge, start: 0, length: 0.012, attack: 0.0002, gain: 1.3),
            Layer(.metal, start: 0, length: 0.24, attack: 0.0003, from: 905, to: 890, gain: 0.55),
            Layer(.metal, start: 0.001, length: 0.17, attack: 0.0003, from: 1427, to: 1405, gain: 0.4),
            Layer(.triangle, start: 0, length: 0.055, attack: 0.0005, from: 310, to: 120, gain: 0.8),
            Layer(.noise, start: 0.001, length: 0.05, attack: 0.0005, from: 3000, to: 1500, gain: 0.6, ring: 0.9)
        ]),
        .plateBreak: SoundRecipe(level: 0.84, drive: 2.4, layers: [
            Layer(.edge, start: 0, length: 0.016, attack: 0.0002, gain: 1.4),
            Layer(.metal, start: 0, length: 0.16, attack: 0.0003, from: 640, to: 600, gain: 0.45),
            Layer(.noise, start: 0.001, length: 0.15, attack: 0.0005, from: 4200, to: 700, gain: 0.9, ring: 0.8),
            Layer(.triangle, start: 0, length: 0.07, attack: 0.0005, from: 260, to: 85, gain: 0.8),
            Layer(.metal, start: 0.035, length: 0.22, attack: 0.0005, from: 2210, to: 2170, gain: 0.2),
            Layer(.metal, start: 0.075, length: 0.2, attack: 0.0005, from: 2790, to: 2740, gain: 0.14)
        ]),
        .growl: SoundRecipe(level: 0.5, drive: 1.6, layers: [
            Layer(.sine, start: 0, length: 0.07, attack: 0.001, from: 880, to: 820, gain: 0.9),
            Layer(.sine, start: 0.1, length: 0.07, attack: 0.001, from: 988, to: 920, gain: 0.9),
            Layer(.sine, start: 0.2, length: 0.1, attack: 0.001, from: 1109, to: 1030, gain: 0.9),
            Layer(.triangle, start: 0, length: 0.34, attack: 0.05, from: 90, to: 150, gain: 0.5)
        ]),
        .rush: SoundRecipe(level: 0.46, layers: [
            Layer(.noise, start: 0, length: 0.36, attack: 0.05, from: 900, to: 3800, gain: 1, ring: 1.2),
            Layer(.sine, start: 0, length: 0.09, attack: 0.002, from: 130, to: 70, gain: 0.7),
            Layer(.sine, start: 0.13, length: 0.09, attack: 0.002, from: 130, to: 70, gain: 0.6),
            Layer(.sine, start: 0.26, length: 0.09, attack: 0.002, from: 130, to: 70, gain: 0.5)
        ]),
        .arrow: SoundRecipe(level: 0.46, layers: [
            Layer(.noise, start: 0, length: 0.015, attack: 0.0005, from: 6500, to: 4000, gain: 1, ring: 0.9),
            Layer(.triangle, start: 0, length: 0.06, attack: 0.0005, from: 1500, to: 700, gain: 0.8),
            Layer(.noise, start: 0.002, length: 0.05, attack: 0.001, from: 3600, to: 2000, gain: 0.7, ring: 1)
        ]),
        .jump: SoundRecipe(level: 0.2, layers: [
            Layer(.noise, start: 0, length: 0.13, attack: 0.02, from: 500, to: 1500, gain: 1, ring: 1.2),
            Layer(.sine, start: 0, length: 0.1, attack: 0.01, from: 260, to: 430, gain: 0.5)
        ]),
        .wallJump: SoundRecipe(level: 0.34, layers: [
            Layer(.sine, start: 0, length: 0.12, attack: 0.002, from: 150, to: 60, gain: 1),
            Layer(.noise, start: 0, length: 0.1, attack: 0.002, from: 1100, to: 420, gain: 0.8, ring: 0.9)
        ]),
        .land: SoundRecipe(level: 0.2, layers: [
            Layer(.sine, start: 0, length: 0.08, attack: 0.002, from: 120, to: 60, gain: 1),
            Layer(.noise, start: 0, length: 0.07, attack: 0.002, from: 500, to: 240, gain: 0.8, ring: 0.8)
        ]),
        .dive: SoundRecipe(level: 0.32, layers: [
            Layer(.noise, start: 0, length: 0.22, attack: 0.03, from: 3200, to: 600, gain: 1, ring: 1.4)
        ]),
        .slam: SoundRecipe(level: 0.96, drive: 2.8, layers: [
            Layer(.noise, start: 0, length: 0.03, attack: 0.0005, from: 3600, to: 1200, gain: 0.9, ring: 0.8),
            Layer(.sine, start: 0, length: 0.5, attack: 0.001, from: 120, to: 31, gain: 1.2),
            Layer(.triangle, start: 0, length: 0.1, attack: 0.001, from: 260, to: 60, gain: 0.7),
            Layer(.noise, start: 0.002, length: 0.26, attack: 0.001, from: 950, to: 130, gain: 0.9, ring: 0.7),
            Layer(.noise, start: 0.06, length: 0.34, attack: 0.02, from: 420, to: 110, gain: 0.35, ring: 0.9)
        ]),
        .hurt: SoundRecipe(level: 0.7, drive: 1.8, layers: [
            Layer(.noise, start: 0, length: 0.02, attack: 0.0005, from: 4000, to: 2000, gain: 0.8, ring: 0.8),
            Layer(.triangle, start: 0, length: 0.2, attack: 0.001, from: 240, to: 75, gain: 1),
            Layer(.noise, start: 0.002, length: 0.14, attack: 0.001, from: 1400, to: 400, gain: 0.8, ring: 0.8)
        ]),
        .warn: SoundRecipe(level: 0.46, layers: [
            Layer(.sine, start: 0, length: 0.06, attack: 0.001, from: 1240, to: 1160, gain: 1),
            Layer(.sine, start: 0.09, length: 0.08, attack: 0.001, from: 1240, to: 1160, gain: 1),
            Layer(.noise, start: 0, length: 0.02, attack: 0.001, from: 2500, to: 2200, gain: 0.5, ring: 1)
        ]),
        .strike: SoundRecipe(level: 0.4, layers: [
            Layer(.noise, start: 0, length: 0.02, attack: 0.001, from: 6000, to: 4000, gain: 0.7, ring: 1),
            Layer(.noise, start: 0.003, length: 0.12, attack: 0.01, from: 1700, to: 4600, gain: 1, ring: 1.4)
        ]),
        .tear: SoundRecipe(level: 0.24, layers: [
            Layer(.noise, start: 0, length: 0.3, attack: 0.12, from: 1800, to: 4600, gain: 1, ring: 0.9)
        ]),
        .lantern: SoundRecipe(level: 0.4, layers: [
            Layer(.pluck, start: 0, length: 0.7, attack: 0.002, from: 587.3, to: 587.3, gain: 1),
            Layer(.pluck, start: 0.09, length: 0.8, attack: 0.002, from: 880, to: 880, gain: 0.9)
        ]),
        .gate: SoundRecipe(level: 0.55, layers: [
            Layer(.pluck, start: 0, length: 1, attack: 0.002, from: 293.7, to: 293.7, gain: 1),
            Layer(.pluck, start: 0.12, length: 1, attack: 0.002, from: 440, to: 440, gain: 0.9),
            Layer(.pluck, start: 0.24, length: 1, attack: 0.002, from: 587.3, to: 587.3, gain: 0.9),
            Layer(.pluck, start: 0.36, length: 1.2, attack: 0.002, from: 880, to: 880, gain: 0.9)
        ]),
        .fall: SoundRecipe(level: 0.5, layers: [
            Layer(.noise, start: 0, length: 0.42, attack: 0.01, from: 520, to: 140, gain: 1, ring: 0.8),
            Layer(.sine, start: 0, length: 0.3, attack: 0.01, from: 210, to: 55, gain: 0.8)
        ]),
        .roar: SoundRecipe(level: 0.62, layers: [
            Layer(.triangle, start: 0, length: 0.95, attack: 0.12, from: 98, to: 58, gain: 1),
            Layer(.triangle, start: 0, length: 0.95, attack: 0.12, from: 104, to: 55, gain: 0.9),
            Layer(.noise, start: 0, length: 0.9, attack: 0.1, from: 380, to: 170, gain: 0.8, ring: 1.2)
        ]),
        .oniOpen: SoundRecipe(level: 0.42, layers: [
            Layer(.sine, start: 0, length: 0.9, attack: 0.003, from: 659.3, to: 659.3, gain: 1),
            Layer(.sine, start: 0, length: 0.7, attack: 0.003, from: 1322, to: 1322, gain: 0.5),
            Layer(.sine, start: 0, length: 0.45, attack: 0.003, from: 1980, to: 1980, gain: 0.3)
        ]),
        .wave: SoundRecipe(level: 0.36, layers: [
            Layer(.noise, start: 0, length: 0.42, attack: 0.12, from: 260, to: 900, gain: 1, ring: 1)
        ]),
        .drum: SoundRecipe(level: 0.6, layers: [
            Layer(.sine, start: 0, length: 0.34, attack: 0.002, from: 150, to: 62, gain: 1),
            Layer(.noise, start: 0, length: 0.08, attack: 0.001, from: 900, to: 300, gain: 0.5, ring: 0.8),
            Layer(.sine, start: 0.16, length: 0.4, attack: 0.002, from: 130, to: 55, gain: 1)
        ]),
        .stormReady: SoundRecipe(level: 0.42, layers: [
            Layer(.pluck, start: 0, length: 0.6, attack: 0.002, from: 659.3, to: 659.3, gain: 1),
            Layer(.pluck, start: 0.07, length: 0.7, attack: 0.002, from: 987.8, to: 987.8, gain: 0.9),
            Layer(.pluck, start: 0.14, length: 0.8, attack: 0.002, from: 1318.5, to: 1318.5, gain: 0.7)
        ]),
        .stormDraw: SoundRecipe(level: 0.5, layers: [
            Layer(.noise, start: 0, length: 0.24, attack: 0.18, from: 700, to: 8000, gain: 1, ring: 1.6),
            Layer(.metal, start: 0, length: 0.24, attack: 0.16, from: 520, to: 1040, gain: 0.3),
            Layer(.sine, start: 0, length: 0.24, attack: 0.16, from: 90, to: 420, gain: 0.5)
        ]),
        .storm: SoundRecipe(level: 0.98, drive: 2.6, layers: [
            Layer(.noise, start: 0, length: 0.04, attack: 0.0005, from: 9000, to: 5000, gain: 1.1, ring: 0.8),
            Layer(.noise, start: 0.003, length: 0.5, attack: 0.002, from: 7000, to: 260, gain: 1, ring: 0.8),
            Layer(.sine, start: 0, length: 0.85, attack: 0.001, from: 150, to: 27, gain: 1.3),
            Layer(.triangle, start: 0, length: 0.16, attack: 0.001, from: 700, to: 90, gain: 0.6),
            Layer(.metal, start: 0.01, length: 0.95, attack: 0.001, from: 392, to: 388, gain: 0.32),
            Layer(.metal, start: 0.02, length: 0.8, attack: 0.001, from: 587.3, to: 582, gain: 0.24)
        ]),
        .press: SoundRecipe(level: 0.26, layers: [
            Layer(.sine, start: 0, length: 0.05, attack: 0.001, from: 720, to: 640, gain: 1),
            Layer(.noise, start: 0, length: 0.02, attack: 0.001, from: 1800, to: 1500, gain: 0.4, ring: 1)
        ]),
        .note1: SoundRecipe(level: 0.3, layers: [
            Layer(.metal, start: 0, length: 0.4, attack: 0.001, from: 587.3, to: 587.3, gain: 0.7),
            Layer(.pluck, start: 0, length: 0.3, attack: 0.001, from: 587.3, to: 587.3, gain: 0.6)
        ]),
        .note2: SoundRecipe(level: 0.3, layers: [
            Layer(.metal, start: 0, length: 0.4, attack: 0.001, from: 698.5, to: 698.5, gain: 0.7),
            Layer(.pluck, start: 0, length: 0.3, attack: 0.001, from: 698.5, to: 698.5, gain: 0.6)
        ]),
        .note3: SoundRecipe(level: 0.3, layers: [
            Layer(.metal, start: 0, length: 0.4, attack: 0.001, from: 784, to: 784, gain: 0.7),
            Layer(.pluck, start: 0, length: 0.3, attack: 0.001, from: 784, to: 784, gain: 0.6)
        ]),
        .note4: SoundRecipe(level: 0.3, layers: [
            Layer(.metal, start: 0, length: 0.4, attack: 0.001, from: 880, to: 880, gain: 0.7),
            Layer(.pluck, start: 0, length: 0.3, attack: 0.001, from: 880, to: 880, gain: 0.6)
        ]),
        .note5: SoundRecipe(level: 0.3, layers: [
            Layer(.metal, start: 0, length: 0.4, attack: 0.001, from: 1046.5, to: 1046.5, gain: 0.7),
            Layer(.pluck, start: 0, length: 0.3, attack: 0.001, from: 1046.5, to: 1046.5, gain: 0.6)
        ]),
        .note6: SoundRecipe(level: 0.3, layers: [
            Layer(.metal, start: 0, length: 0.4, attack: 0.001, from: 1174.7, to: 1174.7, gain: 0.7),
            Layer(.pluck, start: 0, length: 0.3, attack: 0.001, from: 1174.7, to: 1174.7, gain: 0.6)
        ]),
        .note7: SoundRecipe(level: 0.3, layers: [
            Layer(.metal, start: 0, length: 0.4, attack: 0.001, from: 1396.9, to: 1396.9, gain: 0.7),
            Layer(.pluck, start: 0, length: 0.3, attack: 0.001, from: 1396.9, to: 1396.9, gain: 0.6)
        ]),
        .note8: SoundRecipe(level: 0.3, layers: [
            Layer(.metal, start: 0, length: 0.4, attack: 0.001, from: 1568, to: 1568, gain: 0.7),
            Layer(.pluck, start: 0, length: 0.3, attack: 0.001, from: 1568, to: 1568, gain: 0.6)
        ])
    ]
}

/// The quiet bed under a stage: wind, and a few plucked notes or drums. It loops without a seam.
struct SoundBed {
    struct Note {
        let time, pitch, gain: Double
    }

    let wind, windGain: Double
    var beats: [(time: Double, gain: Double)] = []
    let notes: [Note]

    static let time = 12.0
    static let level = 0.13

    /// In the order of the stages.
    static let all = [
        SoundBed(wind: 420, windGain: 0.5, notes: [
            Note(time: 0.5, pitch: 293.7, gain: 1),
            Note(time: 2, pitch: 440, gain: 0.7),
            Note(time: 3.5, pitch: 392, gain: 0.8),
            Note(time: 6.5, pitch: 349.2, gain: 0.8),
            Note(time: 8, pitch: 293.7, gain: 0.7),
            Note(time: 9.5, pitch: 220, gain: 0.9)
        ]),
        SoundBed(wind: 700, windGain: 0.6, notes: [
            Note(time: 0.5, pitch: 440, gain: 0.8),
            Note(time: 1.25, pitch: 493.9, gain: 0.6),
            Note(time: 2, pitch: 659.3, gain: 0.8),
            Note(time: 5, pitch: 587.3, gain: 0.7),
            Note(time: 5.75, pitch: 493.9, gain: 0.6),
            Note(time: 8.5, pitch: 329.6, gain: 0.9)
        ]),
        SoundBed(wind: 300, windGain: 0.9, notes: [
            Note(time: 1, pitch: 196, gain: 1),
            Note(time: 4, pitch: 233.1, gain: 0.7),
            Note(time: 4.75, pitch: 293.7, gain: 0.6),
            Note(time: 8, pitch: 174.6, gain: 0.9)
        ]),
        SoundBed(wind: 360, windGain: 0.45, beats: [
            (0, 0.5), (6, 0.5)
        ], notes: [
            Note(time: 1, pitch: 261.6, gain: 0.8),
            Note(time: 1.75, pitch: 311.1, gain: 0.7),
            Note(time: 2.5, pitch: 392, gain: 0.8),
            Note(time: 5.5, pitch: 523.3, gain: 0.6),
            Note(time: 7, pitch: 466.2, gain: 0.7),
            Note(time: 8.5, pitch: 392, gain: 0.7),
            Note(time: 10, pitch: 311.1, gain: 0.7)
        ]),
        SoundBed(wind: 220, windGain: 0.7, beats: [
            (0, 1), (0.75, 0.6), (1.5, 0.8), (3, 1), (4.5, 0.8), (6, 1), (6.75, 0.6), (7.5, 0.8), (9, 1), (10.5, 0.7), (11.25, 0.7)
        ], notes: [
            Note(time: 2.25, pitch: 146.8, gain: 0.8),
            Note(time: 5.25, pitch: 155.6, gain: 0.8),
            Note(time: 8.25, pitch: 146.8, gain: 0.8)
        ])
    ]
}
