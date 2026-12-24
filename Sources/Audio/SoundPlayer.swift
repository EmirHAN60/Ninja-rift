import AVFoundation
import OSLog

/// Plays the computed sounds. If audio is not available, the game stays silent and keeps working.
@MainActor
final class SoundPlayer {
    private static let volume: Float = 0.75

    var isOn = true {
        didSet {
            guard !voices.isEmpty else { return }
            engine.mainMixerNode.outputVolume = isOn ? Self.volume : 0
        }
    }

    private let engine = AVAudioEngine()
    private var voices: [AVAudioPlayerNode] = []
    private let bedVoice = AVAudioPlayerNode()
    /// All effects meet here and pass a limiter, which holds back the peaks when many of them play.
    private let effects = AVAudioMixerNode()
    private let limiter = AVAudioUnitEffect(audioComponentDescription: AudioComponentDescription(
        componentType: kAudioUnitType_Effect, componentSubType: kAudioUnitSubType_PeakLimiter,
        componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0
    ))
    private var buffers: [Sound: AVAudioPCMBuffer] = [:]
    private var beds: [Int: AVAudioPCMBuffer] = [:]
    private var bed = 0
    private var isQuiet = true
    private var isAwake = true
    /// What each voice plays, and until when.
    private var playing: [(weight: Int, start: Double, end: Double)] = []
    private var asked: Set<Sound> = []
    private var last: [Sound: TimeInterval] = [:]
    private var lastStart = -Double.infinity
    private let log = Logger(subsystem: "NinjaRift", category: "sound")

    /// Computes the sounds in the background, then starts the audio engine. Call it once.
    func prepare() {
        Task {
            let samples = await Task.detached(priority: .userInitiated) {
                Dictionary(uniqueKeysWithValues: Sound.allCases.map { ($0, SoundSynth.samples(for: $0)) })
            }.value
            connect(samples)
            loadBed()
        }
    }

    /// Sounds of one frame are collected first. They start together right after it, and only those that matter most.
    func play(_ sound: Sound) {
        guard isOn else { return }
        if asked.isEmpty { DispatchQueue.main.async { [weak self] in self?.startAsked() } }
        asked.insert(sound)
    }

    private func startAsked() {
        let now = ProcessInfo.processInfo.systemUptime
        let ready = asked.filter { buffers[$0] != nil && now - (last[$0] ?? -1) >= SoundMix.gap }
        asked = []
        guard isOn, !ready.isEmpty, startIfNeeded() else { return }
        for sound in SoundMix.choose(ready) {
            guard let buffer = buffers[sound], let index = SoundMix.voice(for: sound, among: playing, at: now) else { continue }
            last[sound] = now
            playing[index] = (sound.weight, now, now + Double(buffer.frameLength) / SoundSynth.rate)
            voices[index].scheduleBuffer(buffer, at: nil, options: .interrupts)
            voices[index].play()
        }
    }

    /// The bed of a stage, counted from 0. It is half as loud under a menu.
    func setBed(_ index: Int, isQuiet: Bool) {
        self.isQuiet = isQuiet
        if !voices.isEmpty { bedVoice.volume = isQuiet ? 0.5 : 1 }
        guard bed != index else { return }
        bed = index
        loadBed()
    }

    /// Silent while the app is not in front.
    func setAwake(_ isAwake: Bool) {
        self.isAwake = isAwake
        if isAwake {
            _ = startIfNeeded()
        } else if engine.isRunning {
            engine.pause()
        }
    }

    // MARK: Setting up

    private func connect(_ samples: [Sound: [Float]]) {
        // Ambient follows the silent switch and leaves the player's own music running.
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient)
        } catch {
            log.error("Audio session: \(error.localizedDescription)")
        }
        let output = engine.outputNode.outputFormat(forBus: 0)
        guard output.sampleRate > 0, output.channelCount > 0, let format = Self.format else {
            log.info("No audio output, playing without sound")
            return
        }
        voices = (0..<SoundMix.voices).map { _ in AVAudioPlayerNode() }
        playing = Array(repeating: (weight: 0, start: 0, end: 0), count: voices.count)
        engine.attach(effects)
        engine.attach(limiter)
        for voice in voices {
            engine.attach(voice)
            engine.connect(voice, to: effects, format: format)
        }
        engine.attach(bedVoice)
        engine.connect(bedVoice, to: engine.mainMixerNode, format: format)
        // The main mixer fits everything to the speaker, so new headphones do not concern the limiter.
        let wide = AVAudioFormat(standardFormatWithSampleRate: SoundSynth.rate, channels: 2)
        engine.connect(effects, to: limiter, format: wide)
        engine.connect(limiter, to: engine.mainMixerNode, format: wide)
        AudioUnitSetParameter(limiter.audioUnit, kLimiterParam_AttackTime, kAudioUnitScope_Global, 0, 0.002, 0)
        AudioUnitSetParameter(limiter.audioUnit, kLimiterParam_DecayTime, kAudioUnitScope_Global, 0, 0.06, 0)
        engine.mainMixerNode.outputVolume = isOn ? Self.volume : 0
        buffers = samples.compactMapValues { Self.buffer($0) }
        _ = startIfNeeded()
    }

    private func loadBed() {
        guard !voices.isEmpty else { return }
        let index = bed
        guard beds[index] == nil, SoundBed.all.indices.contains(index) else {
            playBed()
            return
        }
        Task {
            let samples = await Task.detached(priority: .utility) {
                SoundSynth.samples(for: SoundBed.all[index], seed: UInt64(77 + index))
            }.value
            beds = beds.filter { $0.key == bed }
            beds[index] = Self.buffer(samples)
            if bed == index { playBed() }
        }
    }

    private func playBed() {
        guard let buffer = beds[bed], startIfNeeded() else { return }
        bedVoice.volume = isQuiet ? 0.5 : 1
        bedVoice.scheduleBuffer(buffer, at: nil, options: [.interrupts, .loops])
        bedVoice.play()
    }

    /// Phone calls and new headphones can stop the engine. This starts it again, at most once a second.
    private func startIfNeeded() -> Bool {
        if engine.isRunning { return true }
        let now = ProcessInfo.processInfo.systemUptime
        guard isAwake, !voices.isEmpty, now - lastStart > 1 else { return false }
        lastStart = now
        do {
            try engine.start()
        } catch {
            log.error("Sound did not start: \(error.localizedDescription)")
        }
        if engine.isRunning { playBed() }
        return engine.isRunning
    }

    private static var format: AVAudioFormat? { AVAudioFormat(standardFormatWithSampleRate: SoundSynth.rate, channels: 1) }

    private static func buffer(_ samples: [Float]) -> AVAudioPCMBuffer? {
        let length = AVAudioFrameCount(samples.count)
        guard length > 0, let format, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: length),
              let channel = buffer.floatChannelData?[0] else { return nil }
        for (index, sample) in samples.enumerated() { channel[index] = sample }
        buffer.frameLength = length
        return buffer
    }
}
