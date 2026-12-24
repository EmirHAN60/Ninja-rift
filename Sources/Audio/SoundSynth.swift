import Foundation

/// Computes the sounds, in the same way as the browser version.
enum SoundSynth {
    static let rate = 32_000.0

    static func samples(for sound: Sound) -> [Float] {
        guard let recipe = SoundRecipe.all[sound] else { return [] }
        let seconds = recipe.layers.map { $0.start + $0.length }.max() ?? 0
        var out = [Double](repeating: 0, count: Int((seconds * rate).rounded(.up)))
        for (index, layer) in recipe.layers.enumerated() { add(layer, to: &out, seed: UInt64(11 + index)) }
        return levelled(out, to: recipe.level)
    }

    static func samples(for bed: SoundBed, seed: UInt64) -> [Float] {
        let count = Int(SoundBed.time * rate), tail = Int(rate)
        var out = [Double](repeating: 0, count: count)
        var random = PaperRandom(seed: seed)
        let step = 2 * sin(.pi * bed.wind / rate)
        var low = 0.0, band = 0.0
        for index in 0..<count + tail {
            low += step * band
            let high = Double(random.next()) * 2 - 1 - low - band / 0.7
            band += step * high
            let turn = 2 * .pi * Double(index) / Double(count)
            let gust = 0.6 + 0.25 * sin(turn * 2) + 0.15 * sin(turn * 5)
            // The last second runs over into the first one, so the loop has no seam.
            let share = index < tail ? Double(index) / rate : index >= count ? 1 - Double(index - count) / rate : 1
            out[index % count] += band * gust * share * bed.windGain
        }
        for note in bed.notes {
            add(.init(.pluck, start: note.time, length: 1.8, attack: 0.004, from: note.pitch, to: note.pitch, gain: note.gain * 0.8), to: &out, seed: 1)
        }
        for beat in bed.beats {
            add(.init(.sine, start: beat.time, length: 0.5, attack: 0.004, from: 82, to: 44, gain: beat.gain * 1.6), to: &out, seed: 1)
        }
        return levelled(out, to: SoundBed.level)
    }

    /// Past the end it goes on at the start, for the loops.
    private static func add(_ layer: SoundRecipe.Layer, to out: inout [Double], seed: UInt64) {
        guard !out.isEmpty else { return }
        var random = PaperRandom(seed: seed)
        let count = Int(layer.length * rate), first = Int(layer.start * rate)
        var turn = 0.0, low = 0.0, band = 0.0
        for index in 0..<count {
            let share = Double(index) / Double(count), rest = 1 - share
            let pitch = layer.from * pow(layer.to / layer.from, share)
            let fade = layer.kind == .pluck ? rest * rest * rest : rest * rest
            let value: Double
            if layer.kind == .noise {
                let step = 2 * sin(.pi * pitch / rate), white = Double(random.next()) * 2 - 1
                low += step * band
                let high = white - low - band / layer.ring
                band += step * high
                value = band
            } else {
                turn += pitch / rate
                turn -= turn.rounded(.down)
                let wave = sin(turn * 2 * .pi)
                switch layer.kind {
                case .triangle: value = 4 * abs(turn - 0.5) - 1
                case .pluck: value = wave + 0.5 * rest * sin(turn * 4 * .pi) + 0.25 * rest * rest * rest * sin(turn * 6 * .pi)
                case .sine, .noise: value = wave
                }
            }
            out[(first + index) % out.count] += value * min(1, Double(index) / rate / layer.attack) * fade * layer.gain
        }
    }

    private static func levelled(_ samples: [Double], to level: Double) -> [Float] {
        let peak = max(samples.reduce(0) { max($0, abs($1)) }, 1e-6)
        return samples.map { Float($0 * level / peak) }
    }
}
