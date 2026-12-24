# Ninja Rift

The first full stage of a side-on ninja game for iPhone (iOS 17+, landscape), written in Swift and SpriteKit. The world is a layered Japanese paper diorama, drawn entirely in code.

**Cross the paper valley, beat the Oni and reach the red gate.** One stage with three wall climbs, nine ink gaps, narrow pillars, eight guards and the Oni. A clean run takes about 50 seconds.

There are no shops, ads, cosmetics, further stages, alternate routes or pursuers.

## Open and run it

You need a Mac with Xcode 16 or newer. Nothing has to be generated or downloaded.

1. Open `NinjaRift.xcodeproj`.
2. For the simulator, choose an iPhone and press Run.
3. For a real iPhone, select the **NinjaRift** target, open **Signing & Capabilities**, choose your own **Team** and change the **Bundle Identifier** from `com.example.ninjarift` to one you own.
4. Press Command-U to run the tests.

On Windows, open `Web/index.html` in a browser. It plays by the same rules.

## Controls

| Action | Keyboard and mouse | iPhone | Mouse only (test switch) |
| --- | --- | --- | --- |
| Move left, right | A, D | Drag on the left side | Point at an arrow, no click needed |
| Jump, wall jump | Space | Arrow button | Right click |
| Attack | Left click | Blade button | Left click |
| Ground slam in the air | S | Swipe down | Not available |
| Restart | R at any time | Round button at the top right | Click after the gate |

The mouse-only arrows are off by default. In the browser, tick **Mouse only** below the game. In Swift, set `GameConfig.Input.mouseArrows` to `true`. Pointing moves the ninja, so both mouse buttons stay free for attack and jump.

`GameConfig.Input.swipeUpJumps` is an experiment and also off.

## Files

| Path | What it holds |
| --- | --- |
| `Sources/Config/GameConfig.swift` | Every movement, wall, slam, attack, entrance, camera and touch value |
| `Sources/Config/LevelLayout.swift` | Positions in the stage |
| `Sources/Core/PlayerStates.swift` | `MovementState`, `ActionState`, `EnemyState`, input and events |
| `Sources/Core/PlayerController.swift` | The rules, with no drawing code |
| `Sources/Input/InputRouter.swift` | Touches, keys and mouse become one input |
| `Sources/App/TestLevelScene.swift` | The scene: game loop, camera, effects, start and restart |
| `Sources/App/GameView.swift` | Passes iOS touches, keys and mouse to the router |
| `Sources/App/DemoPilot.swift` | Debug builds only: plays to a chosen moment for screenshots |
| `Sources/Rendering/` | Paper, ninja, guards, Oni, tears, ink, lanterns and effects |
| `Resources/Localizable.xcstrings` | Player texts in English and Turkish |
| `Tests/` | Rules, input, and 26 runs recorded from the browser version |
| `Web/index.html` | The same stage for the browser |

`GameConfig.swift` and `LevelLayout.swift` hold the same numbers as `CONFIG` and `LEVEL` in `Web/index.html`. After a change to one, `testRecordedBrowserRunsMatch` fails until both agree and the runs are recorded again.

## Rules

**States.** `MovementState` and `ActionState` are separate. An attack never reads or changes the movement.

**Movement.** The ninja stands still without input, walks or runs, stops within about 0.12 s and turns at once. In the air, steering changes the speed more slowly than on the ground.

**Wall jumps.** Only a jump press makes one. It counts from 0.13 s before the wall is reached, while the ninja holds on (0.9 s of sliding), and until 0.12 s after letting go. For the first 0.55 s, steering only bends a wall jump, so holding A or D cannot break a climb. A new push away from the wall lets go of it.

**Ink and lanterns.** Falling into the ink leads back to the last lantern passed, or to the start. Beaten enemies stay beaten, the clock goes on, and the fall is counted. Restart begins the whole stage again.

**Enemy entrance.** Guards and the Oni follow the same rules; only the Oni wears the ornate mask. Each enemy has one fixed place and moves through `hidden`, `blade`, `slit`, `curl`, `step`, `standing` and `cut`, never backwards, so it can appear only once per run.

- Trigger distance = speed × (entrance 1.0 s + reaction 0.4 s) + 70. That is 434 points at full speed and 238 when standing or slow.
- The place must be in front of the ninja and on the same floor (at most 160 points below).
- If the ninja turns away, passes the place or comes closer than 70 points, the enemy waits inside the open tear. It steps out only when it is in front of the ninja again.
- It cannot hurt or be hurt before `standing`. Touching it then slows the ninja for 0.5 s.

## Review checklist for the next playtest video

- [ ] The ninja starts, stops and turns the moment you want it to.
- [ ] You climb the two walls on purpose, also while holding A or D.
- [ ] You attack while running, jumping and wall-jumping without losing speed.
- [ ] Ninja, sword and Oni are easy to tell apart at iPhone size.
- [ ] You can see all four steps of the entrance: blade tip, slit, curling paper, step forward.
- [ ] Run at the Oni at full speed: there is still time to react.
- [ ] Turn back during the entrance and return: the Oni never appears behind you or twice.
- [ ] The slam shows the ink ring, and the ledges stay visible.
- [ ] Restart in the middle of a run: everything is fresh at once.
- [ ] After a fall you are back at the last lantern before it annoys you.
- [ ] The stage gets harder step by step, with no sudden wall.
- [ ] Guards in straw hats and the Oni are easy to tell apart.

## What was checked, and what was not

**Checked:**

- V2 (commit `34b57b8`), on GitHub's Mac with Xcode 26: the unsigned release build for iPhone, all 23 tests (26 browser runs replayed exactly), and simulator screenshots of the start, slide, wall jump, slam, slit, step, waiting Oni and finish.
- The full stage, in the browser rules: 360 simulated runs from beginner to expert, all of which reached the gate, and 3,000 random runs. No enemy stepped out behind the ninja, closer than 70 points or twice.
- Several inputs at once with keyboard, mouse and touch in Chromium.
- The Swift version of the full stage: see the latest run under **Actions** on GitHub.

**Not checked:**

- Touch comfort, several fingers on real glass and steady frame pacing. These need Xcode on a Mac and a real iPhone.
- A keyboard or mouse connected to an iPhone.
- Whether the numbers feel right to a person. They are starting values.
