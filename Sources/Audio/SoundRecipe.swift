import Foundation

/// Every sound of the game. They are computed from layers; there are no recordings.
enum Sound: String, CaseIterable {
    case slash1, slash2, slash3, slash4, dash, cut, straw, shield, clang, arrow
    case jump, wallJump, land, dive, slam, hurt, warn, strike, tear, lantern, gate, fall, roar, oniOpen, wave, press
    case drum, stormReady, stormDraw, storm
    /// A koto note over each cut of a combo, one step higher every time.
    case note1, note2, note3, note4, note5, note6
}

/// How each sound is made. `SOUNDS` and `BEDS` in Web/index.html hold the same numbers.
struct SoundRecipe {
    enum Kind {
        case sine, triangle, noise, pluck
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
    let layers: [Layer]

    static let all: [Sound: SoundRecipe] = [
        .slash1: SoundRecipe(level: 0.34, layers: [
            Layer(.noise, start: 0, length: 0.14, attack: 0.02, from: 2200, to: 5200, gain: 1, ring: 1.4)
        ]),
        .slash2: SoundRecipe(level: 0.34, layers: [
            Layer(.noise, start: 0, length: 0.14, attack: 0.02, from: 5000, to: 2000, gain: 1, ring: 1.4)
        ]),
        .slash3: SoundRecipe(level: 0.34, layers: [
            Layer(.noise, start: 0, length: 0.11, attack: 0.012, from: 3200, to: 6800, gain: 1, ring: 1.8)
        ]),
        .slash4: SoundRecipe(level: 0.46, layers: [
            Layer(.noise, start: 0, length: 0.22, attack: 0.04, from: 1100, to: 4200, gain: 1, ring: 1.2),
            Layer(.sine, start: 0, length: 0.16, attack: 0.02, from: 190, to: 90, gain: 0.45)
        ]),
        .dash: SoundRecipe(level: 0.4, layers: [
            Layer(.noise, start: 0, length: 0.24, attack: 0.05, from: 600, to: 2800, gain: 1, ring: 1.1),
            Layer(.sine, start: 0, length: 0.12, attack: 0.01, from: 240, to: 420, gain: 0.2)
        ]),
        .cut: SoundRecipe(level: 0.7, layers: [
            Layer(.noise, start: 0, length: 0.16, attack: 0.002, from: 3900, to: 1300, gain: 1, ring: 0.8),
            Layer(.triangle, start: 0, length: 0.09, attack: 0.002, from: 520, to: 170, gain: 0.45),
            Layer(.sine, start: 0, length: 0.16, attack: 0.003, from: 150, to: 62, gain: 0.8)
        ]),
        .straw: SoundRecipe(level: 0.55, layers: [
            Layer(.noise, start: 0, length: 0.12, attack: 0.002, from: 2600, to: 1500, gain: 1, ring: 0.8),
            Layer(.triangle, start: 0, length: 0.08, attack: 0.002, from: 330, to: 190, gain: 0.6)
        ]),
        .shield: SoundRecipe(level: 0.7, layers: [
            Layer(.noise, start: 0, length: 0.26, attack: 0.004, from: 1900, to: 600, gain: 1, ring: 0.7),
            Layer(.triangle, start: 0, length: 0.14, attack: 0.002, from: 280, to: 110, gain: 0.7)
        ]),
        .clang: SoundRecipe(level: 0.4, layers: [
            Layer(.sine, start: 0, length: 0.38, attack: 0.001, from: 2093, to: 2080, gain: 0.5),
            Layer(.sine, start: 0, length: 0.3, attack: 0.001, from: 3170, to: 3150, gain: 0.4),
            Layer(.sine, start: 0, length: 0.2, attack: 0.001, from: 4720, to: 4700, gain: 0.3),
            Layer(.noise, start: 0, length: 0.04, attack: 0.001, from: 5000, to: 3000, gain: 0.7, ring: 0.9)
        ]),
        .arrow: SoundRecipe(level: 0.38, layers: [
            Layer(.triangle, start: 0, length: 0.07, attack: 0.001, from: 1300, to: 820, gain: 0.8),
            Layer(.noise, start: 0, length: 0.06, attack: 0.001, from: 3600, to: 2400, gain: 0.8, ring: 1)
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
        .slam: SoundRecipe(level: 0.82, layers: [
            Layer(.sine, start: 0, length: 0.42, attack: 0.002, from: 130, to: 38, gain: 1),
            Layer(.noise, start: 0, length: 0.28, attack: 0.002, from: 750, to: 160, gain: 0.9, ring: 0.7),
            Layer(.noise, start: 0, length: 0.06, attack: 0.001, from: 3200, to: 1100, gain: 0.5, ring: 0.8)
        ]),
        .hurt: SoundRecipe(level: 0.62, layers: [
            Layer(.triangle, start: 0, length: 0.22, attack: 0.002, from: 230, to: 85, gain: 1),
            Layer(.noise, start: 0, length: 0.16, attack: 0.002, from: 1300, to: 450, gain: 0.8, ring: 0.8)
        ]),
        .warn: SoundRecipe(level: 0.46, layers: [
            Layer(.sine, start: 0, length: 0.06, attack: 0.001, from: 1240, to: 1160, gain: 1),
            Layer(.sine, start: 0.09, length: 0.08, attack: 0.001, from: 1240, to: 1160, gain: 1),
            Layer(.noise, start: 0, length: 0.02, attack: 0.001, from: 2500, to: 2200, gain: 0.5, ring: 1)
        ]),
        .strike: SoundRecipe(level: 0.32, layers: [
            Layer(.noise, start: 0, length: 0.14, attack: 0.015, from: 1500, to: 3600, gain: 1, ring: 1.2)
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
        .stormDraw: SoundRecipe(level: 0.42, layers: [
            Layer(.noise, start: 0, length: 0.24, attack: 0.16, from: 700, to: 5200, gain: 1, ring: 1.3),
            Layer(.sine, start: 0, length: 0.24, attack: 0.12, from: 180, to: 620, gain: 0.4)
        ]),
        .storm: SoundRecipe(level: 0.85, layers: [
            Layer(.noise, start: 0, length: 0.42, attack: 0.003, from: 5200, to: 500, gain: 1, ring: 0.8),
            Layer(.sine, start: 0, length: 0.55, attack: 0.003, from: 120, to: 34, gain: 1),
            Layer(.triangle, start: 0, length: 0.2, attack: 0.002, from: 620, to: 120, gain: 0.4)
        ]),
        .press: SoundRecipe(level: 0.26, layers: [
            Layer(.sine, start: 0, length: 0.05, attack: 0.001, from: 720, to: 640, gain: 1),
            Layer(.noise, start: 0, length: 0.02, attack: 0.001, from: 1800, to: 1500, gain: 0.4, ring: 1)
        ]),
        .note1: SoundRecipe(level: 0.22, layers: [
            Layer(.pluck, start: 0, length: 0.55, attack: 0.002, from: 293.7, to: 293.7, gain: 1)
        ]),
        .note2: SoundRecipe(level: 0.22, layers: [
            Layer(.pluck, start: 0, length: 0.55, attack: 0.002, from: 349.2, to: 349.2, gain: 1)
        ]),
        .note3: SoundRecipe(level: 0.22, layers: [
            Layer(.pluck, start: 0, length: 0.55, attack: 0.002, from: 392, to: 392, gain: 1)
        ]),
        .note4: SoundRecipe(level: 0.22, layers: [
            Layer(.pluck, start: 0, length: 0.55, attack: 0.002, from: 440, to: 440, gain: 1)
        ]),
        .note5: SoundRecipe(level: 0.22, layers: [
            Layer(.pluck, start: 0, length: 0.55, attack: 0.002, from: 523.3, to: 523.3, gain: 1)
        ]),
        .note6: SoundRecipe(level: 0.22, layers: [
            Layer(.pluck, start: 0, length: 0.55, attack: 0.002, from: 587.3, to: 587.3, gain: 1)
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
