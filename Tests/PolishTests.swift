import SpriteKit
import XCTest
@testable import NinjaRift

/// Sound, light, and a rough life for the app: many starts, pauses and random fingers.
@MainActor
final class PolishTests: XCTestCase {
    // MARK: Sound

    /// The average strength of each sound in the browser version.
    private let browserStrength: [Sound: Double] = [
        .slash1: 0.10064, .slash2: 0.09630, .slash3: 0.08092, .slash4: 0.12464, .dash: 0.10870,
        .cut: 0.17703, .wallCut: 0.17025, .straw: 0.12496, .shield: 0.14435, .clang: 0.10189,
        .plate: 0.15967, .plateBreak: 0.16297, .growl: 0.17691, .rush: 0.11870,
        .arrow: 0.06207, .jump: 0.05036, .wallJump: 0.09385, .land: 0.05751, .dive: 0.04576,
        .slam: 0.39824, .hurt: 0.22310, .warn: 0.11190, .strike: 0.05067, .tear: 0.05412,
        .lantern: 0.07701, .gate: 0.10188, .fall: 0.10781, .roar: 0.14838, .oniOpen: 0.10389,
        .wave: 0.06869, .drum: 0.19390, .stormReady: 0.07480, .stormDraw: 0.12153, .storm: 0.22472,
        .press: 0.07483, .note1: 0.05242, .note2: 0.05257, .note3: 0.05270, .note4: 0.05275,
        .note5: 0.05113, .note6: 0.05220, .note7: 0.05029, .note8: 0.05004
    ]

    func testSoundsMatchTheBrowserVersion() throws {
        for sound in Sound.allCases {
            let samples = SoundSynth.samples(for: sound), level = try XCTUnwrap(SoundRecipe.all[sound]).level
            XCTAssertTrue(samples.allSatisfy(\.isFinite), sound.rawValue)
            XCTAssertEqual(Double(samples.map(abs).max() ?? 0), level, accuracy: 0.001, sound.rawValue)
            XCTAssertLessThan(abs(samples.last ?? 1), 0.01, "\(sound.rawValue) ends without a click")
            XCTAssertEqual(strength(samples), try XCTUnwrap(browserStrength[sound]), accuracy: 0.002, sound.rawValue)
        }
    }

    func testBedsAreQuietAndLoop() {
        XCTAssertEqual(SoundBed.all.count, LevelLayout.stages.count)
        for (index, bed) in SoundBed.all.enumerated() {
            let samples = SoundSynth.samples(for: bed, seed: UInt64(77 + index))
            XCTAssertEqual(Double(samples.map(abs).max() ?? 0), SoundBed.level, accuracy: 0.001)
            XCTAssertLessThan(abs(samples[0] - samples[samples.count - 1]), 0.02, "No seam")
        }
    }

    private func strength(_ samples: [Float]) -> Double {
        sqrt(samples.reduce(0) { $0 + Double($1) * Double($1) } / Double(max(1, samples.count)))
    }

    // MARK: Light

    /// Dark figures need a much lighter ground: the nearest hills behind the mist, in every stage.
    func testFiguresStandOutInEveryStage() {
        XCTAssertEqual(StageTone.all.count, LevelLayout.stages.count)
        for tone in StageTone.all + StageTone.rift {
            for ridge in tone.ridges {
                let ground = zip(parts(ridge), parts(tone.mist)).map { $0 + ($1 - $0) * Double(tone.mistStrength) }
                for figure in [Theme.ink, Theme.robe] {
                    XCTAssertGreaterThan(contrast(ground, parts(figure)), 3, "\(tone.scenery)")
                }
            }
            XCTAssertGreaterThan(contrast(parts(tone.top), parts(tone.face)), 5, "The floor stands out from the block")
        }
    }

    private func parts(_ color: UIColor) -> [Double] {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: nil)
        return [red, green, blue].map { Double($0) }
    }

    /// The contrast of the web accessibility rules, from 1 to 21.
    private func contrast(_ one: [Double], _ two: [Double]) -> Double {
        func light(_ color: [Double]) -> Double {
            let linear = color.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        let lights = [light(one), light(two)].sorted()
        return (lights[1] + 0.05) / (lights[0] + 0.05)
    }

    // MARK: A rough life

    func testEveryLevelOpensQuicklyAndSurvivesRandomFingers() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "rough"))
        defaults.removePersistentDomain(forName: "rough")
        let model = GameModel(store: ProgressStore(defaults: defaults))
        let view = GameSKView(model: model)
        view.frame = CGRect(x: 0, y: 0, width: 874, height: 402)
        view.layoutIfNeeded()
        var random = PaperRandom(seed: 5), clock: TimeInterval = 100
        for level in LevelLayout.stages + [.chainTest, .combatTest, .rift] {
            // Work of the main thread, not time on the clock: GitHub's Macs are shared, and some stand still for half a minute.
            let start = Date(), work = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            model.open(level)
            let seconds = Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - work) / 1e9
            print("PROBE open \(level.stage?.number ?? 0): \(String(format: "%.2f s of work, %.2f s on the clock", seconds, Date().timeIntervalSince(start)))")
            XCTAssertLessThan(seconds, 8)
            for frame in 0..<1500 {
                let scene = try XCTUnwrap(view.levelScene)
                clock += 1.0 / 60
                let finger = Int(random.next() * 3), place = (x: Double(random.next()) * 900, y: Double(random.next()) * 420)
                switch random.next() {
                case ..<0.06: scene.router.touchBegan(finger, x: place.x, y: place.y, time: clock)
                case ..<0.3: scene.router.touchMoved(finger, x: place.x, y: place.y, time: clock)
                case ..<0.34: scene.router.touchEnded(finger)
                case ..<0.37: scene.router.touchBegan(9, x: 750, y: 360, time: clock)
                default: break
                }
                scene.update(clock)
                if frame % 400 == 399 { model.setAwake(false); model.setAwake(true) }
                switch model.screen {
                case .pause: model.resume()
                case .result: model.restart()
                case .revive: model.answerRevive(frame % 2 == 0)
                default: break
                }
                XCTAssertTrue(scene.isIntact, "Nothing runs away")
            }
            model.restart()
            model.showMenu()
        }
    }

    func testSoundSwitchIsRemembered() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "sound"))
        defaults.removePersistentDomain(forName: "sound")
        let model = GameModel(store: ProgressStore(defaults: defaults))
        XCTAssertTrue(model.isSoundOn)
        model.switchSound()
        XCTAssertFalse(GameModel(store: ProgressStore(defaults: defaults)).isSoundOn)
    }
}
