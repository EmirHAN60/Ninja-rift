import Foundation

/// Every sound of the game. They are computed from layers; there are no recordings.
enum Sound: String, CaseIterable {
    case slash1, slash2, slash3, slash4, dash, cut, straw, shield, clang, arrow
    case jump, wallJump, land, dive, slam, hurt, warn, strike, tear, lantern, gate, fall, roar, oniOpen, wave, press
    case drum, stormReady, stormDraw, storm, wallCut
    /// A ringing blade over each cut of a combo, one step higher every time.
    case note1, note2, note3, note4, note5, note6, note7, note8

    static let notes = [Sound.note1, .note2, .note3, .note4, .note5, .note6, .note7, .note8]

    /// What matters most sounds first. Warnings come before cuts: they can save a life.
    var weight: Int {
        switch self {
        case .storm: 9
        case .warn, .hurt, .roar: 8
        case .slam, .stormDraw: 7
        case .stormReady, .wallCut: 6
        case .clang, .shield, .cut, .oniOpen, .gate: 5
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
    }

    struct Layer {
        let kind: Kind
        /// Seconds.
        let start, length, attack: Double
        /// Hertz. For noise it is the middle of the band that passes, and `ring` its resonance.
        let from, to: Double
        let gain, ring: Double

        init(_ kind: Kind, start: Double, length: Double, attack: Double, from: Double, to: Double, gain: Double, ring: Double = 1) {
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
        .slash1: SoundRecipe(level: 0.42, layers: [
            Layer(.noise, start: 0, length: 0.025, attack: 0.0005, from: 7500, to: 5000, gain: 0.9, ring: 1),
            Layer(.noise, start: 0.004, length: 0.11, attack: 0.006, from: 3000, to: 7600, gain: 0.8, ring: 1.7),
            Layer(.metal, start: 0, length: 0.12, attack: 0.001, from: 1500, to: 1500, gain: 0.14)
        ]),
        .slash2: SoundRecipe(level: 0.42, layers: [
            Layer(.noise, start: 0, length: 0.025, attack: 0.0005, from: 8000, to: 5000, gain: 0.9, ring: 1),
            Layer(.noise, start: 0.004, length: 0.11, attack: 0.006, from: 7200, to: 2600, gain: 0.8, ring: 1.7),
            Layer(.metal, start: 0, length: 0.12, attack: 0.001, from: 1680, to: 1680, gain: 0.14)
        ]),
        .slash3: SoundRecipe(level: 0.44, layers: [
            Layer(.noise, start: 0, length: 0.02, attack: 0.0005, from: 8500, to: 6000, gain: 1, ring: 1),
            Layer(.noise, start: 0.003, length: 0.09, attack: 0.004, from: 4200, to: 9000, gain: 0.8, ring: 2),
            Layer(.metal, start: 0, length: 0.14, attack: 0.001, from: 1880, to: 1880, gain: 0.16)
        ]),
        .slash4: SoundRecipe(level: 0.56, drive: 1.6, layers: [
            Layer(.noise, start: 0, length: 0.03, attack: 0.0005, from: 7000, to: 3500, gain: 1, ring: 0.9),
            Layer(.noise, start: 0.004, length: 0.19, attack: 0.012, from: 1500, to: 6500, gain: 0.9, ring: 1.3),
            Layer(.sine, start: 0, length: 0.14, attack: 0.003, from: 230, to: 80, gain: 0.6),
            Layer(.metal, start: 0, length: 0.2, attack: 0.001, from: 1250, to: 1250, gain: 0.16)
        ]),
        .dash: SoundRecipe(level: 0.48, layers: [
            Layer(.noise, start: 0, length: 0.03, attack: 0.0005, from: 6500, to: 4000, gain: 0.8, ring: 1),
            Layer(.noise, start: 0.005, length: 0.18, attack: 0.012, from: 1200, to: 6200, gain: 1, ring: 1.4),
            Layer(.sine, start: 0, length: 0.1, attack: 0.004, from: 300, to: 120, gain: 0.35)
        ]),
        .cut: SoundRecipe(level: 0.84, drive: 2.2, layers: [
            Layer(.noise, start: 0, length: 0.022, attack: 0.0005, from: 8500, to: 5000, gain: 1, ring: 0.9),
            Layer(.noise, start: 0.003, length: 0.12, attack: 0.001, from: 4300, to: 900, gain: 0.85, ring: 0.7),
            Layer(.triangle, start: 0, length: 0.06, attack: 0.001, from: 640, to: 140, gain: 0.55),
            Layer(.sine, start: 0, length: 0.15, attack: 0.002, from: 180, to: 50, gain: 0.95),
            Layer(.metal, start: 0, length: 0.16, attack: 0.001, from: 1150, to: 1150, gain: 0.16)
        ]),
        .wallCut: SoundRecipe(level: 0.8, drive: 1.8, layers: [
            Layer(.noise, start: 0, length: 0.03, attack: 0.0005, from: 9000, to: 5500, gain: 1, ring: 0.9),
            Layer(.noise, start: 0.004, length: 0.24, attack: 0.006, from: 8500, to: 1400, gain: 0.9, ring: 1.3),
            Layer(.metal, start: 0, length: 0.36, attack: 0.001, from: 880, to: 860, gain: 0.3),
            Layer(.sine, start: 0, length: 0.18, attack: 0.002, from: 210, to: 58, gain: 0.8)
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
        .clang: SoundRecipe(level: 0.62, drive: 1.5, layers: [
            Layer(.noise, start: 0, length: 0.018, attack: 0.0005, from: 7000, to: 4500, gain: 1, ring: 0.9),
            Layer(.metal, start: 0, length: 0.42, attack: 0.0005, from: 790, to: 785, gain: 0.5),
            Layer(.metal, start: 0.002, length: 0.34, attack: 0.0005, from: 1185, to: 1178, gain: 0.35),
            Layer(.triangle, start: 0, length: 0.05, attack: 0.001, from: 420, to: 160, gain: 0.5)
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
