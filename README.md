# Ninja Rift

A side-on ninja game for iPhone (iOS 17+, landscape), written in Swift and SpriteKit. The world is a layered Japanese paper diorama, drawn entirely in code.

**Cut your way through the paper world to the red gate.** The main menu leads to the stages. Each one opens when the one before it is done, and the best score, time and stars are saved on the device. **Endless Rift**, also in the main menu, is an optional run that never ends. Practice is always open: the **chain test** (four guards close together, all ready at once), the **combat run** and the **Oni fight** (the same as stage 5).

| Stage | What it brings |
| --- | --- |
| 1 Paper Valley | Climbs, jumps over ink, sword guards |
| 2 Crane Bridges | Spears, archers and shields, one after the other |
| 3 Ink Steps | Narrow steps over ink between longer chains |
| 4 Lantern Tower | Three climbs with a fight on every floor |
| 5 The Oni's Gate | The boss, alone in one arena. The gate opens once it is cut |

| Guard | How it fights | How to beat it |
| --- | --- | --- |
| Sword (brown, straw hat) | Short strike, 72 points | Any slash |
| Spear (blue, pointed hat) | Long, slow thrust, 122 points | Dash through it, or wait for the thrust |
| Shield (paper shield with a red sun) | Like the sword | Two slashes, or one ground slam |
| Archer (hood and bow) | One level arrow from up to 420 points, only when on screen | Cut the arrow, jump over it or dash through it |

In the stages only one guard attacks at a time, whatever their number, with 0.35 s between two attacks, and only one arrow is in the air.

**Guards walk** in the stages and in Endless Rift, never in the chain test or the combat run. Unseen, they patrol 45 points around their place. Within 340 points on about the same height they come closer; spears and archers keep their distance and step back. They stay on their floor and near their place, keep 74 points to each other, and stand still while they warn, strike, rest, or are the target of a dash. All of it is in `GameConfig.Walk`.

**The ink arc.** Where guards walk, a dash slash runs on ahead of the blade as an arc of ink. It cuts arrows and breaks the warnings of the next guards, but never cuts a guard: each one still needs its own press.

**The ultimate (ink storm).** Every cut guard fills the ring by a tenth, and so does every hit on the Oni. Full, press E or tap the ring: the world stands still for 0.48 s, and everyone on the screen up to 420 points ahead, 110 behind and 170 above or below is cut. With nobody in reach it stays ready. On the Oni it breaks the guard and lands one hit. Its own cuts do not fill the ring, and movement goes on exactly as it was before.

**The wall cut.** A slash from a wall, or within 0.35 s after leaving one, throws a longer and sharper stroke. On the spot it reaches 150 points away from the wall, and as part of a dash 110 points farther than the ink arc. It cuts everyone it meets once, not through paper, and shields only tear. Its cuts fill the ring twice as fast and the combo lasts 8 s instead of 5. The dash itself is the same as ever, and the practice levels do not have it. All of it is in `GameConfig.WallCut`.

**Endless Rift.** A run to the right through sections that follow each other without end: fields, pools, shelves, climbs, towers, ledges, steps, drops and tunnels, 11 in all (`RiftSection.swift`). Every fourth one is a guard post. Its paper screen tears open with the last cut, gives a heart and 100 points times the depth, and makes the guards after it a little harder: more of them, less rest, faster steps. Archers and shields join at depth 2. Two guards may attack from depth 3 and three from depth 6, but their warnings always begin 0.35 s apart, keep their full length up to depth 6 and never fall below 70 % of it. Falling into the ink costs a heart and leads back to the start of the section, and without hearts the run is over. Every metre (40 points of the world) is worth 2 points. Best distance, cuts and score are saved. It gives no gems and shows no ads, except the chosen video to stand up once.

**Hunting guards.** In Endless Rift the guards do not wait. Within 620 points they run at the ninja, and a sword, spear or archer slows down once it has its distance. From depth 1 a sword (a shield from depth 3) may charge along the floor: 0.6 s of warning with red arrows as far as it will run, then the run, then a long rest. From depth 2 a sword or spear may leap to the ninja's floor: it crouches for 0.45 s while a red ring shows where it will land, which is always 120 points away from the ninja. Only one leaps at a time, guards never stand in each other, guards of a post stay in their post, and all of them hold back for a moment after a fall. The numbers are in `GameConfig.Hunt`.

**Plates.** From about 120 metres on, more and more guards wear steel plates (2 hits), and from halfway to 1000 metres or 160 cuts also dark, gilded ones with a golden crest (3 hits). Diamonds over the head count what is left: steel for a plate, paper for a shield, red for the last hit. Every press takes one, the slam breaks two plates at once, and the ultimate still cuts everyone. The stages have no plates. The numbers are in `GameConfig.Armor`.

**Changing light.** Every 250 metres or 30 cuts, whichever comes first, the sections ahead are cut from the paper of the next light, and their guards wear its color: lantern night, blood moon, jade rain, violet snow, golden ash, and round again. Sky, hills and mist turn over 3 s once the ninja gets there. The next light is drawn and loaded ahead beside the main thread (`Backdrop.swift`).

**Sound.** All sounds are computed. In one frame at most 4 start, the most important first, with only the highest note of the chain; 12 play at once, and a limiter holds back their peaks (`SoundMix`, `SoundPlayer`).

**Numbers beside a cut guard** (×2, ×3 …) show the combo. At most four are visible, one after the other, and they stay below the hearts and score.

**Hearts and score, in the stages only.** Three hits lead back to the last lantern, and every lantern fills the hearts again. Each cut gives points, and each further hit of a combo is worth 25 % more, up to three times. At the gate, every second under the stage's time gives 20 points, a run without being hit gives 500, and each fall costs 150.

**The Oni.** It walks closer, warns, attacks and then stands open with a golden glow. Only then a hit counts, at most three per opening. At any other time it blocks, but the dash still goes through.

| Attack | Warning | Way out |
| --- | --- | --- |
| Sweep | 0.75 s, red band on the floor in front of it | Step back, jump, or dash through |
| Leap | 0.6 s and 0.65 s in the air, red circle where it lands | Leave the circle |
| Ink waves (from the second part) | 0.8 s, red arrows along the floor | Jump or dash. In the last part they run both ways |

The fight has three parts of nine hits, with openings of 1.4, 1.25 and 1.1 s. Each finished part gives a heart back, and losing all hearts repeats only the current part. All of it is in `GameConfig.Oni`.

**Light and sound.** Every stage has its own light, hills and scenery: morning, day, dusk, night, and a red evening for the Oni. All sounds and the quiet background of each stage are computed in the app, so there are no sound files. They can be switched off in the main menu and in the pause menu, and the choice is remembered.

## Shop, gems, purchases and ads

The shop opens from the main menu. The ninja stands beside the list and wears and swings whatever is chosen. **Clothes and blades change only the picture, never speed, reach or timing.**

| Outfits | Gems | | Blades (sword, slash, afterimages) | Gems |
| --- | --- | --- | --- | --- |
| Ink Classic | free | | Crimson Ink | free |
| Crimson Ronin | 300 | | Sakura Petals | 250 |
| Ghost White | 450 | | Azure Lightning | 400 |
| Gold Shadow | 700 | | Gold Arc | 600 |

**Preview before buying.** Every blade, outfit and bundle that is not owned yet has a Preview button. The ninja beside the list then wears it and swings it at once. A second press takes it off. An outfit and a blade can be tried together. Nothing is saved, and the preview ends with the shop.

**Gems from playing.** The first clear of stages 1 to 5 gives 60, 70, 80, 100 and 150, every new star gives 20, and a replay gives 10. Whoever has cleared a stage also finds a gift of 20 gems in the main menu once a day (`GemReward.daily`). A new day begins at midnight, and missed days are not paid later. The day comes from the iPhone's clock, because there is no server: setting the clock back gives nothing, but setting it forward opens the next gift early. Practice gives nothing, except that the Oni fight counts as stage 5.

**For real money (StoreKit 2).** The prices are examples; App Store Connect sets the real ones.

| Product ID, after the prefix | Type | Contents | Example |
| --- | --- | --- | --- |
| `starter` | Non-consumable | Crimson Ronin, Sakura Petals, 500 gems, Remove Ads | $4.99 |
| `golden` | Non-consumable | Gold Shadow, Gold Arc, 1000 gems | $7.99 |
| `noads` | Non-consumable | Remove Ads | $2.99 |
| `gems500`, `gems1200`, `gems3000` | Consumable | Gems | $1.99, $3.99, $7.99 |

**Restore purchases** in the Bundles tab brings back bundles and Remove Ads.

**Gems can be lost.** Gems, items bought with gems, scores and stages are kept only on this device, in `UserDefaults`. Deleting the app deletes them, and restoring does not bring back gems, not even those of a bundle. The shop says so in its Gems tab.

**Ads.**

- *Stand up*: when the hearts run out in a stage, once per run, a video lets the ninja go on where it fell. Otherwise it goes back to the lantern as always.
- *Double the gems*: once per result.
- *Between stages*: only after pressing Next stage or Main menu on a stage's result, after at least two cleared stages and three minutes since the last ad. Never during play, on a restart or around the chain test. Remove Ads ends them; the two chosen videos stay.

**Without a connection** the offers for videos are not there, the store says that it is not available, and everything else works, including items that are owned.

**Test mode.** While the ad units in `Config/Info.plist` are empty, debug builds show a countdown card instead of ads, and release builds show no ads at all. Runs from Xcode buy from `Config/NinjaRift.storekit`, where nothing costs money. If a debug build finds no products, it sells for pretend with the example prices. Start arguments for debug builds: `-offline YES` turns ads and store off, `-googleAds YES` shows Google's public test ads.

### Go live

1. **App Store Connect:** sign the Paid Apps Agreement, create the app with your own bundle ID, and create the six products above with your prefix. Upload a screenshot for each and submit them with the first version.
2. **AdMob:** create the app and two units, one interstitial and one rewarded. Set up the consent message under Privacy & messaging.
3. **`Config/Info.plist`:** set `GADApplicationIdentifier`, `InterstitialAdUnitID`, `RewardedAdUnitID` and `ProductPrefix`. For tests, use the same prefix in `Config/NinjaRift.storekit`.
4. **App privacy answers** in App Store Connect: AdMob collects data, so follow Google's page on App Store data disclosure. The app does not ask to track.

## Reminders

The iPhone reminds by itself: no server, no account, no push certificate. `Sources/Services/NotificationService.swift` holds all of it.

- **The question:** never at the first start. After the first cleared stage, once the player leaves the result, a small sheet explains the reminders. Only "Yes, remind me" opens the question of iOS. "Not now" is final: the game never asks again by itself. Endless Rift and practice do not ask.
- **Two reminders:** after one day ("Your daily gift of 20 gems is ready.", or "Clear a stage and earn gems." before the first cleared stage) and after three days (the next open stage, or Endless Rift once all are done). Then the game stays silent until it is opened again.
- **Never while playing regularly:** opening and leaving the game plan both anew, so they count from the last visit. They come between 10:00 and 21:00 only.
- **The bell in the main menu** turns them on and off. If iOS blocks them, it shows the way to the settings of iOS.
- A refusal or an error changes nothing else in the game.
- The browser version has the switch and the question as a preview. It sends nothing.

To try it quickly in a debug build, start with `-remindAfter 10`: the reminders come 10 and 30 seconds after you leave the game.

## Open and run it

You need a Mac with Xcode 16 or newer. On the first opening Xcode downloads one package, Google's ads SDK, so it needs a connection once.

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
| Attack, and dash to a guard in the pressed direction | Left click | Blade button | Left click |
| Ground slam in the air | S | Swipe down | Not available |
| Ultimate, once the ring is full | E | The ring above the two buttons | Not available |
| Restart | R at any time | Round button at the top right | Button in the menus |
| Pause | Esc or P | Pause button at the top right | Esc or P |

The mouse-only arrows are off by default. In the browser, tick **Mouse only** below the game. In Swift, set `GameConfig.Input.mouseArrows` to `true`. Pointing moves the ninja, so both mouse buttons stay free for attack and jump.

`GameConfig.Input.swipeUpJumps` is an experiment and also off.

## Files

| Path | What it holds |
| --- | --- |
| `Sources/Config/GameConfig.swift` | Every movement, wall, slam, slash, dash, combo, enemy, camera and touch value |
| `Sources/Config/LevelLayout.swift` | Positions in the first stage, the combat run and the chain test |
| `Sources/Config/RiftSection.swift` | The sections of Endless Rift |
| `Sources/Config/Stages.swift` | Positions in stages 2 to 5 |
| `Sources/Core/PlayerStates.swift` | `MovementState`, `ActionState`, `EnemyState`, input and events |
| `Sources/Core/PlayerController.swift` | The rules, with no drawing code |
| `Sources/Input/InputRouter.swift` | Touches, keys and mouse become one input |
| `Sources/Core/Progress.swift` | Best results, and saving them |
| `Sources/Core/Wallet.swift` | Gems, items, what is worn, and saving them |
| `Sources/Config/Catalog.swift` | Items, prices in gems, products, gem rewards and the pace of ads |
| `Sources/Services/` | The store, the ad layer with Google and pretend ads, and consent |
| `Sources/Services/NotificationService.swift` | The reminders and their switch |
| `Sources/App/ShopView.swift` | The shop |
| `Config/Info.plist` | All IDs to swap before release |
| `Config/NinjaRift.storekit` | The six products for tests in Xcode |
| `Sources/App/GameModel.swift`, `MenuView.swift` | Menus, pause, result and which level is open |
| `Sources/App/LevelScene.swift` | The scene: game loop, camera, effects, start and restart |
| `Sources/App/GameView.swift` | Passes iOS touches, keys and mouse to the router |
| `Sources/App/DemoPilot.swift` | Debug builds only: plays to a chosen moment for screenshots |
| `Sources/Config/StageTone.swift` | Light and colors of each stage |
| `Sources/Audio/` | Sound recipes, how they are computed, and playing them |
| `Sources/App/TouchProbe.swift` | Debug builds only: reports to the finger tests what the game received |
| `Resources/PrivacyInfo.xcprivacy` | Apple's privacy file: nothing collected, no tracking |
| `Sources/Rendering/` | Paper, ninja, guards, Oni, tears, ink, lanterns and effects; `SectionLayer.swift` has the paper of Endless Rift and `Backdrop.swift` its changing light; `StormNodes.swift` has the ink arc, the ultimate, its ring and the combo numbers |
| `Resources/Localizable.xcstrings` | Player texts in English and Turkish |
| `Tests/` | Rules, input, the combat flow, stages, scoring, saving, the Oni, walking guards, the wall cut, the ultimate, Endless Rift, the choice of sounds, the shop, the reminders, and 78 runs recorded from the browser version |
| `UITests/` | Real screen touches, several at once, for layout, movement, dash, wall jumps and slam. They use a private part of Apple's test tools, which never goes into the app |
| `Web/index.html` | The same game for the browser |

`GameConfig.swift`, `LevelLayout.swift`, `RiftSection.swift` and `Stages.swift` hold the same numbers as `CONFIG`, `LEVEL` to `STAGE5`, `COMBAT`, `CHAIN` and `SECTIONS` in `Web/index.html`. After a change to one, `testRecordedBrowserRunsMatch` fails until both agree and the runs are recorded again. 59 of the runs come from the combat that was approved by hand, before guards walked. They are replayed on the stages as they were then and must never change.

## Rules

**States.** `MovementState` and `ActionState` are separate. An attack never slows or stops the movement; only a dash links the two.

**Movement.** The ninja stands still without input, walks or runs, stops within about 0.12 s and turns at once. In the air, steering changes the speed more slowly than on the ground.

**Wall jumps.** Only a jump press makes one. It counts from 0.13 s before the wall is reached, while the ninja holds on (0.9 s of sliding), and until 0.12 s after letting go. For the first 0.55 s, steering only bends a wall jump, so holding A or D cannot break a climb. A new push away from the wall lets go of it.

**Slash chain.** Four slashes with their own animation and timing. `ActionState` goes from `slashing` to `recovering`. A press during a slash waits: it starts the next one 0.05 s after a hit, or when the cut ends if nothing was hit. A press during the recovery (0.12 s, 0.18 s after the fourth) interrupts it at once. Each press keeps the direction that was held when it was made, also while it waits. The chain continues for 0.45 s after a slash or slam, then starts again at the first.

**Attack dash.** Each press looks once for the nearest standing enemy in the pressed direction (or where the ninja faces). It must be on the screen, within 230 points and 150 points of height, with no solid on the straight line between them. Without one the press is a normal slash. The dash moves at 900 points per second, meets the enemy 46 points in front of it, and the cut lands there.

From below the enemy's floor, the dash rises beside the edge first and then goes level over it. Any other solid in the way still stops it.

**Pass-through.** The cut carries the ninja on, up to 50 points past the enemy. The place behind it needs a floor at the same height, 10 points of free room and 60 points to the next enemy. The pass gets shorter to fit, and without room the ninja stops in front as before. A dash can cut only the enemy it was aimed at, so every further enemy needs a new press.

**After a hit.** Nothing resets the speed: the ninja leaves with 360 points per second, or its own speed if that was higher, and this fades to the running speed while the direction is held. From the cut on, a jump or a turn ends the pass in the same step, and a jump pressed on the way in is used right then. A hit ends any slowdown, and for 0.25 s touching another enemy does nothing.

**Dash collisions.** Any solid stops the dash in the same step, and the ninja can be steered again at once. A jump pressed during the dash waits; at a wall it becomes a wall jump in that same step. A slam interrupts a dash in the air.

**Combo and enemy attacks.** The gate counts every guard once per run, also when a new round has brought it back, and names the ones never cut as skipped. Every cut adds a hit; the combo ends after 5 s without one, after a fall, or when an enemy hits. A standing sword guard attacks a ninja within 80 points: 0.55 s of warning, a 0.14 s strike, then a rest. Only one enemy attacks at a time (more deep in Endless Rift), with 0.35 s between two attacks. A hit pushes and slows the ninja, and costs a heart in the stages.

**Camera.** It follows climbs and dashes and looks 80 points down during a long fall. Between two climbing walls it rests on the middle of the shaft and rises without swinging from side to side. There are always at least 80 points below the feet and 50 above the head.

**Afterimages.** Ink copies lie on the real path of the dash, one every 24 points, placed by the rules' fixed steps and not by the frame rate.

**Ink and lanterns.** Falling into the ink leads back to the last lantern passed, or to the start. Beaten enemies stay beaten, the clock goes on, and the fall is counted. Restart begins the whole stage again.

**Enemy entrance.** Guards and the Oni step out by the same rules. Each enemy has one fixed place and moves through `hidden`, `blade`, `slit`, `curl`, `step`, `standing` and `cut`, never backwards, so it can appear only once per run.

- Trigger distance = speed × (entrance 1.0 s + reaction 0.65 s) + 70. That is 499 points at full speed and 268 when standing or slow.
- The place must be in front of the ninja and on the same floor (at most 160 points below).
- If the ninja turns away, passes the place or comes closer than 70 points, the enemy waits inside the open tear. It steps out only when it is in front of the ninja again.
- It cannot hurt or be hurt before `standing`. Touching it then slows the ninja for 0.5 s.

## Playtest checklist (1 to 2 minutes, combat run)

In the chain test first: hold D and click three times, then jump back and click towards the guard above. R starts again.

- [ ] Click four times quickly: four different slashes, no waiting between them.
- [ ] Move and jump while slashing: nothing sticks.
- [ ] Hold right and attack towards a guard: you cut it, come out behind it and keep running.
- [ ] Press jump, or turn around, right at the hit: the ninja obeys at once.
- [ ] Chain the first three guards: attack, jump, attack, jump, attack, without letting go of right.
- [ ] Hold right without pressing attack again: the next guard is not cut.
- [ ] Attack with nobody near, or away from the guard: only a normal slash.
- [ ] Dash against the side of a shelf with jump pressed: a wall jump follows at once.
- [ ] Jump, dive onto a guard and slash on: the combo keeps counting.
- [ ] Wait beside a guard: the red mark leaves enough time to answer.
- [ ] Cut all four, wait for the new round, reach the gate: it says 5 of 5 if you cut the straw target too.
- [ ] Climb to the fourth guard: the ledge above is in view before you need it.
- [ ] Restart in the middle of a fight: everything is fresh at once.

## What was checked, and what was not

**Checked in the browser version only:**

- The approved combat is unchanged: all 59 runs recorded before guards walked play out identically on the old stages.
- Simulated players finish all four stages and the Oni. In Endless Rift with hunting guards, slow ones reach about 740 metres in the middle, medium ones 1900, and quick ones were still running after 8 minutes and about 2500 metres.
- Walking guards never overlap, leave their floor or walk while they attack, with six simulated players in every level.
- Hunting guards in 24 runs of up to 5 minutes: none stood in another, lost its floor, or attacked without its full warning.
- Menus, pause, results, saved and broken progress, shop, numbers and the ring on a desktop and a phone size, with keyboard, mouse and emulated touch in Chromium.

**Checked on GitHub's Macs (simulator only):**

- The unsigned release version builds on all three. All 78 recorded runs, old and new, play out the same in Swift as in the browser.
- All 124 rules tests pass on macOS 26, reminders, previews, the daily gift, and buying, restoring and refunding through Apple's test store included. That store test sometimes hangs on the Intel and macOS 15 Macs, where the test run then counts as failed; the cause is not proven.
- A real reminder in the simulator: the bell, the question of iOS, "Allow", home screen, and the message appears there. A debug switch shortened the wait from a day to seconds. It arrived in 5 of 6 tries on three sizes of iPhone; on the largest it did not appear once, and the cause is not proven. Since then the app asks iOS for the time it needs to plan reminders when it is left. With that change it arrived on the two smaller sizes; on the largest, Xcode could not start the app in time for this test, so it is not checked there.
- Two thumbs on three sizes of iPhone: steering, attacking, wall jumps, the menus, the shop with its preview, and the layout. All 30 passed in the last run on macOS 26. In each of the two runs before, a different one failed on one size only.
- Pictures of every stage, the Oni, the shop, and Endless Rift with armor, a charge, a leap and three of its five lights, played by a script.
- Main-thread work per frame: 0.3 to 0.4 ms usually on the newer Macs and 1.5 ms on the Intel Mac. Loading the next light once took about 100 ms; that now happens beside the main thread, and the worst frame of an Endless run on the Intel Mac was 17 ms, though a first run there still had one of 109 ms. These shared Macs cannot settle frame pacing. This leaves out the drawing itself and says nothing about an iPhone.

**Not checked:**

- Whether the reminders arrive on a real iPhone after one and three days, with Focus, Low Power Mode, a restart or a new time zone in between. The refusal and the way to the settings of iOS were tested only with a stand-in for iOS.
- Touch comfort, several fingers on real glass, and steady frame pacing at 120 Hz, above all while the light changes in Endless Rift. These need Xcode on a Mac and a real iPhone. The browser says nothing about them.
- Memory, heat and battery on an iPhone in a long Endless run: two or three lights are in memory at once.
- How the new blade and armor sounds come across on iPhone speakers and headphones.
- Real purchases and ads. They need the real IDs.
- The difficulty of stages 1 to 5 with walking guards, and of Endless Rift with hunting guards, for a person.
- A keyboard or mouse connected to an iPhone.
- Whether the numbers feel right to a person. They are starting values.
