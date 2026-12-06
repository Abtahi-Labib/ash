# Test Report

Honest record of what was tested, how, and what was **not** tested.

Machine: Windows 11, AMD Radeon integrated graphics (OpenGL 3.3, Compatibility renderer), Godot 4.7.2-stable.

---

## Milestone 1 — Project foundation (2026-12-02)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Headless start, zero script errors | `godot --headless --path . --quit-after 120` | ✅ Prints "main scene ready", no errors or warnings |
| Unit tests (GUT 9.7.1) | `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit` | ✅ 9/9 tests, 61 asserts |
| Windowed start on this PC's GPU | short Movie Maker capture (20 frames) | ✅ Compatibility renderer on AMD iGPU, ~1.3 ms GPU per frame; sky, sun and ring visible |
| Input Map: all 16 actions present, each with events, any-device | unit test + reading `project.godot` | ✅ |
| Autoloads (6) load | unit test | ✅ |
| Audio buses Master/Music/SFX/UI | unit test | ✅ |
| HitStop per-fighter time scale, never touches `Engine.time_scale` | unit test | ✅ |

### Not tested (Milestone 1)
- Real keyboard/mouse/gamepad presses (nothing used input yet).
- Godot Editor UI (the GUT panel inside the editor): opened only from the command line.
- Android: no export or device test yet (Milestone 11).

---

## Milestone 2 — Character, camera, movement (2026-12-02)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Headless start, zero script errors | `godot --headless --path . --quit-after 120` | ✅ |
| Unit + physics tests | GUT, all of `res://tests` | ✅ 26/26 tests, 105 asserts |
| Camera-relative movement math (forward/right/yaw, length ≤ 1) | unit tests | ✅ |
| Fighter walks ~`move_speed` m in 1 s, stops to IDLE, turns to face movement | physics tests (real `move_and_slide`) | ✅ |
| Kage moves faster than Ronin | physics test | ✅ |
| Lock-on picks opponent, faces it, releases on 2nd press, breaks beyond 26 m, ignores targets beyond 20 m | physics tests | ✅ |
| Locked-on strafe circles the target at constant distance | physics test | ✅ |
| HitStop freezes only the chosen fighter | physics test | ✅ |
| Camera framing, free and locked | `--demo` run recorded with Movie Maker, frames inspected by eye (`docs/screenshots/m2_*.png`) | ✅ after a fix: the first version hid the opponent behind the player; fixed by a 20° lock-on yaw offset, tighter lock smoothing, and target-relative strafing |

### Not tested
- **Real keyboard, mouse and gamepad by hand.** I can only feed input from code (ScriptedController). The
  Input Map bindings are checked by test, but someone needs to press the keys: see `MANUAL_STEPS.md` section E.
- Mouse capture / Esc / click-to-recapture behaviour (needs a person at the window).
- How it *feels* (speeds, camera smoothness) — numbers are first guesses, tune in `camera_tuning.tres`.
- Real frame rate in normal play (the Movie Maker FPS readout is not meaningful). Earlier GPU timing: ~1.3 ms/frame.

---

## Milestone 3 — Basic combat (2026-12-02)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Headless start, zero script errors | `godot --headless --path . --quit-after 120` | ✅ |
| All tests | GUT, `res://tests` | ✅ 49/49 tests, 174 asserts |
| Katana data matches design (6 attacks, 10 / 25 damage, 0.20 s parry window) | unit test | ✅ |
| Cancel table (light recovery dodge-cancelable, heavy wind-up not, no actions in hit stun / dead) | unit test | ✅ |
| Chain logic L→L→L, L→H, L→L→H, chain ends after L3, nothing outside the window | unit test | ✅ |
| One swing hits a target only once (10 dmg, not 10 per tick) | physics test | ✅ |
| Out-of-range swing misses; normal spacing (2.3 m) connects for light and heavy | physics tests | ✅ |
| Heavy damage includes style multiplier (Ronin 27.5) | physics test | ✅ |
| Mashing light gives L1-L2-L3 and 30 damage; L-H and L-L-H produce the right attacks | physics tests | ✅ |
| Missing the window restarts at L1; an early press is buffered | physics tests | ✅ |
| A fast light interrupts a slower heavy (victim goes to HIT_STUN, heavy never lands) | physics test | ✅ |
| Hit-stop freezes both fighters on hit | physics test | ✅ |
| Lethal hit → DEAD, `died` signal, dead fighter ignores input; infinite health refills; revive | physics tests | ✅ |
| Training dummy: slow mode attacks ~every 1.5 s and hits; random mode uses heavies and combos | physics tests (fixed random seed) | ✅ |
| Swings look like swings, hits register in the scene | `--demo` recording, frames + hit log inspected (`docs/screenshots/m3_*.png`) | ✅ after a fix: first version missed most swings at normal spacing (reach too short). Fixed with longer reach + attack magnetism. Now 6/7 demo swings hit; the miss was started from 3.0 m, which should miss. |

### Not tested
- **Pressing the buttons by hand** (mouse, E, Shift+LMB, gamepad X/Y, T). Input Map is checked; the feel is not.
- Whether combo timing *feels* right for a human (windows are 0.30 s wide, buffer 0.15 s).
- The hit flash and red unparryable glow were not visible in the frames I checked (they last ~0.15 s).

---

## Milestone 4 — Parry, block, dodge, stamina, posture (2026-12-02)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Headless start, zero errors/warnings | `godot --headless --path . --quit-after 120` | ✅ |
| Clean exit with real audio (WASAPI) during a 10 s demo full of sounds | windowed `--demo` run | ✅ no leaks |
| All tests | GUT, `res://tests` | ✅ 88/88 tests, 371 asserts |
| ParryJudge pure function: 0–200 ms PERFECT, >200 EARLY, ≤80 ms late = LATE block, no press = MISS, float rounding at the edge, latency allowance | unit tests | ✅ |
| **Parry feel test** (CLAUDE.md §13): scripted light attack, parry pressed exactly 0,17,33…200 ms before impact (exact physics ticks) | physics test | ✅ all 13 = PERFECT, judge measured the exact offsets (0.0 … 200.0 ms); 233 ms = EARLY and hit |
| Early parry → hit + EARLY readout; late (50 ms) → block, 4 damage; 200 ms late → full hit | physics tests | ✅ |
| Perfect parry: attacker staggered, +33 posture (30 x 1.1), counter window, counter does 15, window expires after 1 s | physics tests | ✅ |
| Block: 60% reduction, +8.8 / +22 posture for light / heavy, stamina drain; block from behind fails | physics tests | ✅ |
| Holding block is not a "failed parry"; a released whiff costs 10 stamina + 0.35 s lock | physics tests | ✅ |
| Anti-spam: mashing parry every tick for 0.5 s opens exactly one window | physics test | ✅ after a fix (see below) |
| Unparryable Whirlwind goes through parry and block | physics test | ✅ |
| Dodge: ~3 m, backwards with no input, -15 stamina, Kage further, i-frames avoid a swing, cancels light recovery, not heavy wind-up | physics tests | ✅ after a fix (see below) |
| Exhaustion at 0 stamina blocks attacks/dodges until 30 | physics test | ✅ |
| Posture break at 100 → helpless 2.5 s → bar empties | physics test | ✅ |
| Parry hit-stop (both frozen) then 0.35x slow-mo; `Engine.time_scale` untouched | physics test | ✅ |
| Audio catalog: 3 parry variations + block/hit/swings/dodge | unit test | ✅ |
| Spark effect spawns on parry | physics test | ✅ |
| Visuals: spark burst, ring flash, light flash, readout text, block pose, posture-broken slump | `--demo` recording, frames inspected (`docs/screenshots/m4_*.png`) | ✅ after a fix (ring was on the defender's head; moved between the blades) |

### Bugs found by these checks and fixed
- Dodge slid ~5.3 m instead of 3 m (dash speed carried into recovery) → dash now eases to a stop.
- Parry anti-spam hole: hold into block → release → press gave a fresh window with no cooldown → cooldown now starts after every window.
- Holding block showed "MISSED" and cost failed-parry stamina → only a released whiff is a failure now.
- Any sound still ringing at quit caused "resources still in use at exit" in headless / Movie Maker runs (Godot's silent Dummy audio driver never releases them) → AudioDirector stays silent when the driver is Dummy.
- Stamina/posture delay timers lost a little time on the tick they ended → leftover time carries over.

### Not tested / honest limits
- **I have not heard the sounds.** They are generated by math (`tools/generate_placeholder_audio.py`); I checked the files exist, load, and play without errors, but not how they sound. Please listen.
- **Parry feel by hand** (mouse / gamepad timing, whether the slow-mo and shake feel good) — needs a person.
- Phone vibration (no Android device) and gamepad rumble (no gamepad here).
- Petal burst on parry: the call is in place but the petal system arrives in Milestone 7.
- The red glow on unparryable attacks and the white hit flash are short; not caught in a frame.

---

## Milestone 5 — Finisher, posture break, match flow (2026-12-02)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Headless start (now opens the launcher menu), zero errors | `godot --headless --path . --quit-after 120` | ✅ |
| All tests | GUT, `res://tests` | ✅ 104/104 tests, 439 asserts |
| Katana has 2 finishers with valid timing (2–3 s, wind-up < strike < end, animation name set) | unit test | ✅ |
| Finisher prompt only for a posture-broken opponent within 3 m; gone when the break ends | physics tests | ✅ |
| Pressing finisher starts the cinematic; both fighters locked in FINISHER states | physics test | ✅ |
| Staged at the preset distance, facing each other; the victim's dodge/parry/move inputs do nothing | physics test | ✅ |
| Fixed 50 damage; survivor gets up with empty posture; ≤ 50 health → dies | physics tests | ✅ |
| Dramatic camera during the finisher, gameplay camera back afterwards; no double start | physics tests | ✅ |
| Round intro locks input, then FIGHT unlocks and auto-locks on | physics test | ✅ |
| Best of 3: 1-0, round 2 revives at spawns, 1-1, 2-1 → match_ended(0); draw scores nobody; rematch resets | physics tests | ✅ |
| Round-ending hit triggers slow-mo | physics test | ✅ |
| Full duel with HUD + victory screen runs; victory screen appears at match end | physics test | ✅ |
| Visual: ROUND 1 intro (camera pulled out), FIGHT, both finisher shots, K.O. + round pip | recorded frames inspected (`docs/screenshots/m5_*.png`) | ✅ after re-framing both finisher cameras (first version cut off heads) |

### Bugs found and fixed
- Finisher camera could not be created when there was no current scene (crash-safe fallback added).
- Fighters could keep drifting after a finisher's staging slide (motion now zeroed at the end).

### Not tested
- Playing a full match by hand; pressing F / RB for the finisher; clicking the victory-screen buttons
  (the buttons are wired and the screen appears, but nobody clicked them).
- The opponent is still the random training dummy — the real AI is Milestone 6.
- Finisher and round-start sounds not listened to.

---

## Milestone 6 — AI opponent (2026-12-02)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Headless start, zero errors | `godot --headless --path . --quit-after 120` | ✅ |
| All tests | GUT, `res://tests` | ✅ 113/113 tests, 470 asserts |
| Difficulty files match the CLAUDE.md table (reaction 0.45/0.30/0.18, parry 5/20/40%, dodge 20/45/70%, chains 1–2 / 2–3 / 2–4 + mixups) | unit test | ✅ |
| AI code never reads `Input` or the opponent's FighterInput | source check test | ✅ |
| Perception is delayed by exactly the reaction time; Easy can't see a light attack that just started | physics tests | ✅ |
| AI locks on, approaches, attacks; Hard parries some but never all; Easy can't reaction-parry lights; AI finishes a broken player; AI drops plans when hit | physics tests | ✅ |
| **AI defence vs a scripted attacker** (15 min of game time per level, fixed seed, `tools/ai_defence_probe.gd`) | headless probe | Easy: lights hit 84% / blocked 16% / parried 0%. Normal: 58 / 13 / 27%. Hard: 39 / 20 / 39%. Dodges of heavies 31 / 52 / 77. Punishes 75 / 249 / 371. |
| **AI vs AI** (4 matches each, `tools/ai_sim.gd`) | headless sim | Parry share Easy 1%, Normal 18%, Hard 39% (table: 5 / 20 / 40%). Hard beat Easy 4–0. Avg round: Easy 41 s, Normal 20 s, Hard 16 s. No stalemates. |
| Visual: AI duel with HUD (health, posture filling, stamina, guard stance) | recorded frames (`docs/screenshots/m6_ai_duel.png`) | ✅ |

### Problems found and fixed while building this
- AI never defended at first: light attacks landed faster than its reaction time → light wind-ups made longer
  (design decision, see DESIGN_TUNING.md).
- AI couldn't block fast attacks (a block pressed just before impact is a parry) → added a guard stance raised in advance.
- AIs traded hits and Easy-vs-Easy kited forever (240 s stalemate) → no attacking into a seen attack; gentle spacing.
- Easy got many lucky parries from raising guard at the right moment → Easy guards much less.
- My measuring tool first ignored the chosen difficulty (all numbers were Normal) → fixed before recording results.

### Not tested / honest limits
- **Is it fun?** Only a human can tell. AI-vs-AI rounds are on the short side (16–20 s at Normal/Hard); a human who
  defends will make rounds longer, but round length may need tuning after your playtest (CLAUDE.md target: whole
  fights of 2–3 minutes).
- Normal parries a bit more than 20% in the probe (27%) because guard raises sometimes become lucky parries.

---

## Milestone 7 — Sakura arena (2026-12-02)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Blender builds all 12 models headless | `D:\blender.exe --background ... build_arena_props.py` | ✅ in 1.7 s |
| Headless start + duel scene, zero errors | gate runs | ✅ |
| All tests | GUT, `res://tests` | ✅ 123/123 tests, 509 asserts |
| Arena has all pieces; every Blender preview material replaced | tests | ✅ |
| High vs Low setup (shadows, lantern lights, glow, post FX, petal budget 1500 vs ≤350) | tests | ✅ |
| Petals stay in bounds / no NaN; parry burst throws ≥60 petals outward; sword swing leaves a petal trail | tests | ✅ |
| Railing stops a fighter at the ring edge; blob shadow only on Low | tests | ✅ |
| **Performance on this PC** (AMD integrated GPU, AI-vs-AI duel, vsync off, `tools/perf_probe.gd`) | windowed, 12 s | High: **168 FPS avg**, 144 FPS 1% low, 213 draw calls, 198k triangles, petal update 1.9 ms. Low: **356 FPS**, 78 draw calls, 68k triangles, petal update 0.5 ms (targets: Low ≤150 calls, ≤300k tris ✅) |
| Looks like the concept (overview + gameplay + parry with petals) | recorded frames compared with `docs/concept/arena_concept.webp` (`docs/screenshots/m7_*.png`) | ✅ same layout, palette and mood — at placeholder detail |

### Bugs found and fixed
- Every rotation in the generated scene was mirrored (Godot's `.tscn` lists Transform3D rows, I wrote columns) →
  sun on the wrong side, overview camera wrong. Also silently made the old test-arena camera look up.
- Light shafts drew as hard white shards (a camera-facing shader that misbehaves on Compatibility) → replaced
  with crossed soft additive cards.
- First version was washed out pink (fog/ambient too strong) → moodier settings; floor petal speckles were blocky → smooth noise.
- Low quality still spawned 1500 petals (petals built before the arena's quality setting) → petals choose their own budget.

### Not tested / honest limits
- **Exact 1080p**: the window was capped at 1370×749 (your screen size, probably). 1080p untested, but with
  168 FPS at this size there is a lot of headroom.
- **Detail is placeholder**: generated low-poly models and textures. Layout, light and mood match the concept;
  painterly detail does not. Real models can replace any piece (same file names / material names).
- Android look/performance (Milestone 11). LightmapGI baking not tried (not needed so far).
- Petal disturbance was checked by tests and frames, not judged by a person in motion.

---

## Milestone 8 — Weapons (2026-12-02)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Blender builds katana, saya, sword, sword sheath, spear | `build_weapons.py` headless | ✅ |
| Headless start, duel, training — zero errors | gate runs | ✅ |
| All tests | GUT, `res://tests` | ✅ 136/136 tests, 589 asserts |
| Design table (light speed, heavy damage, reach, parry window per weapon) | unit test | ✅ |
| Each weapon: 6 attacks, valid chains, 1 unparryable, ≥2 finishers that run (fixed 50) | tests | ✅ |
| Reach from blade markers: sword ≈0.97×, spear 1.3–1.5× the katana | physics test | ✅ |
| Spear hits from 3 m where the katana can't; spear only 60% damage inside 1.2 m | physics tests | ✅ |
| Sword heavy = 33 (30 × Ronin 1.1); sword lights slower than katana | physics tests | ✅ |
| Parry window comes from the defender's weapon (210 ms: spear perfect, sword early) | test | ✅ |
| Spear thrust pushes the arms forward and back; runtime weapon swap rebuilds model, sheath, markers | tests | ✅ |
| Looks: all three models, idle and mid-swing, close-up | recorded frames | ✅ after toning down the steel (a mirror-like blade reflected the dusk sky and looked blue) |
| Performance (High, AI-vs-AI duel) | `tools/perf_probe.gd` | ✅ 180 FPS avg, 151 FPS 1% low, 225 draw calls |

### Bugs found and fixed
- **Hit detection gap:** a sweep ignores bodies the blade already overlaps when its active window opens (close-range
  spear stabs never hit). Added plain overlap checks at the blade points — this also protects the katana and sword at very close range.
- **Spawn push:** fighters were added at the origin and moved a moment later; two added together got pushed apart by
  physics (up to 0.6 m). Now placed before being added (game, training, tests).
- Spear could not hit at all inside ~1 m (only its head counted) → the front of the shaft counts too, with the close-range penalty.
- Headless-only engine error when swapping weapons ("Parameter material is null", Godot's dummy renderer) → override materials are cleared before the old model is freed. Not present with the real renderer.

### Not tested
- How each weapon *feels* to play (balance between them is a first guess) — needs playtesting.
- Weapon swing sounds not listened to.

---

## Milestone 9 — Menus, HUD, settings, customisation, save/load (2026-12-02)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Main menu, duel, training, customise start and exit with zero errors / leaks | headless runs of each screen | ✅ |
| All tests | GUT, `res://tests` | ✅ 149/149 tests, 666 asserts |
| Settings save → load roundtrip; apply sets bus volumes (0 = mute) and the FPS cap | tests | ✅ |
| Profile save → load roundtrip (user://profile.tres, "AshProfile"); default look when nothing saved | tests | ✅ |
| Style follows body (B → Kage) and can be decoupled; profile ↔ dictionary (for LAN) | tests | ✅ |
| Catalog: 2 bodies, 5 hair, 3 robes, kasa/mask/none, 4 crests with images, colour presets | test | ✅ |
| Profile dresses a fighter (style, weapon, parts); re-dressing in the scene works; handle colour applied | tests | ✅ |
| Main menu navigation (Play → difficulty, Back, Settings opens/closes) | test | ✅ |
| Customise: > changes the hair, weapon change updates the preview, Save writes the profile | test | ✅ |
| Pause menu pauses / resumes the tree and stays shut while blocked | test | ✅ |
| Visuals: main menu over the arena, customise with preview, settings, duel HUD with names | recorded frames (`docs/screenshots/m9_*.png`) | ✅ after fixes (preview camera too close; settings panel too tall for 720p; switches looked like red buttons) |

### Bugs found and fixed
- **Leak at exit** in Training: menus named the `Main` class while `Main` preloads the menu → a circle of script
  references kept scripts alive. Screens now switch through a scene-tree group (`Screens.goto`).
- A lambda as a member's default value (pause menu) is another source of such loops → replaced with an empty Callable.

### Not tested
- Clicking through the menus by hand, gamepad navigation (focus is set on the first button of each panel, not tried
  with a pad), the colour picker popup, typing a name.
- Volume changes heard (only checked as bus values).

## Milestone 10 — LAN multiplayer (2026-12-04)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Main menu, duel, training, customise start and exit with zero errors / leaks | headless runs of each screen | ✅ |
| All tests | GUT, `res://tests` | ✅ 171/171 tests (22 new in `test_net.gd`) |
| Discovery packet format, garbage packets ignored silently, private-IP detection, bad IP rejected | tests | ✅ |
| Latency allowance = ping/2 capped at 60 ms; press timestamps clamped (old / future / NaN) | tests | ✅ |
| Profile from the network is sanitised (bad weapon / body / style / types / long name) | test | ✅ |
| **Parry fairness:** press made 17 ms *before* the hit but arriving 33 ms *after* it → **PERFECT** with a 60 ms allowance; same message with no measured ping → only a block | physics tests | ✅ |
| A client can't fake a perfect parry: claim of "1 s ago" arriving 100 ms after the hit → block, never perfect; NaN timestamp → treated as arrival | physics tests | ✅ |
| Client puppet copies snapshots; own fighter sends presses + stick, predicts the swing / parry pose; stale snapshot doesn't cancel it; host's hit-stun does; unconfirmed prediction expires | tests | ✅ |
| Host waits for the client before round 1; client never advances rounds by itself, follows round start / FIGHT / round end / match end / rematch | tests | ✅ |
| **Two game processes on one PC** (`tools/run_lan_test.sh 90`): discovery broadcast found the host, join, cosmetics synced both ways (names, robe, weapon), 2750–3290 snapshots, **15 of 15 network parries perfect**, 13 client hits, 2 finishers, rounds, match end, **Rematch** from the client, client quits → host shows "opponent left" and returns to the menu | two headless instances, UDP 7777/7778 on 127.0.0.1 / LAN IP | ✅ 13/13 checks |
| Ping on the same PC | test log | ~10–14 ms (process frame polling) |
| Visuals: Host screen (IP, device name, waiting dots), Join screen (list, Refresh, IP field, red error text), client's duel view with both synced names | recorded frames | ✅ |

### Bugs found and fixed
- Exit leak: `FighterProfile.from_network` named `WeaponCatalog` → script reference loop. Now checks the data folder.
- Every stray UDP packet on port 7778 printed a JSON error (noisy LAN) → silent parser.
- `-s` test scripts are compiled before autoloads exist → the LAN test is a small launcher + runtime-loaded driver.

### Not tested / honest limits
- **No second real device**: PC↔PC over Wi-Fi, PC↔phone and phone↔phone were not tried. Windows Firewall
  popup / rules not tried. Android broadcast discovery probably needs a multicast lock (Join by IP works around it).
- Not tested with real packet loss / high ping (only same-PC). Client prediction hides LAN-sized delays; with
  100+ ms ping the opponent will look a little behind.
- Hand-play of a LAN duel (feel of prediction / corrections) not done — scripted players only.
- The "Customize Run Instances" editor path was not clicked through by me.

## Milestone 11 — Android: touch controls, Low path, export (2026-12-04)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| All screens start and exit with zero errors / leaks | headless runs | ✅ |
| All tests | GUT, `res://tests` | ✅ 194/194 tests, 883 asserts (23 new in `test_mobile.gd`) |
| Stick: dead zone, full tilt, thumb up = forward; stick + button at the same time | tests (simulated touches) | ✅ |
| Attack tap = light; hold 0.25 s = heavy while still held, no extra light on release | tests | ✅ |
| Parry tap = parry, hold = block, release ends block; dodge, lock, pause buttons | tests | ✅ |
| FINISH only shown when a finisher is possible; right-side drag turns the camera, isn't movement | tests | ✅ |
| Buttons on screen, not overlapping, PARRY the biggest; hidden controls release a held block | tests | ✅ |
| Layout editor drags a button and stores the offset; editing never presses buttons | test | ✅ |
| PlayerController receives touch presses; touch controls only added when the setting says so | tests | ✅ |
| Battery saver = Low + 30 FPS; Auto uses the benchmark result; render scale applied; new settings save/load | tests | ✅ |
| Auto-quality rule (PC 50+ FPS High, 30+ Medium, else Low; phones Low, slow phones 60 % 3D) | test | ✅ |
| Export presets: Windows + Android (arm64-v8a, 4 LAN permissions), ETC2/ASTC import on, back key doesn't quit | test | ✅ |
| LAN two-instance test still passes | `tools/run_lan_test.sh 50` | ✅ 13/13 |
| Visuals: touch controls in a duel at phone shape (1300×600) incl. stick + held parry, Training with touch buttons, layout editor | recorded frames | ✅ |
| Performance on this PC (AMD iGPU, 1280×720, AI vs AI) | `tools/perf_probe.gd` | Low: 353 FPS, **109 draw calls** (max 113), 77k triangles, 300 petals. Low + touch controls: 125 draw calls (max 138). High: 167 FPS, 252 draw calls, 207k triangles, 1500 petals |

### Bugs found and fixed
- Hold-to-heavy used the wall clock while the game uses frame time → now counts frame time.
- Recording frames ignores `--resolution`; phone-shaped captures need a temporary `override.cfg` (tooling only).

### Not done / blocked / honest limits
- **Exports not produced:** export templates, JDK 17 and the Android SDK are not installed on this PC. Both presets
  load correctly; `--export-release "Windows Desktop"` and `--export-debug "Android"` stop with "No export template
  found" (and "Java SDK path required" for Android). Steps for the developer are in MANUAL_STEPS E11.
- **No real phone tested:** 30 FPS on a mid-range phone, touch comfort, safe-area handling on a notched phone,
  vibration, the Back button and the three-finger tap are untested on hardware. PC numbers above are not phone numbers.
- The Auto benchmark has not run on a phone; on this PC the saved setting is High (manual), so it didn't run here.
- LightmapGI baking for the arena was not tried (Low uses no real-time environment shadows instead).

## Characters made in Blender (2026-12-04, between Milestones 11 and 12)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| Blender build of skeleton, 2 bodies, 3 robes, 5 hair, kasa, mask, 12 clips → `samurai.glb` (+ `.blend`) | `build_character.py` headless | ✅ |
| Import: 27 bones, 18 meshes, 12 clips, vertex colours | Godot inspection scripts | ✅ after fixing the colour export |
| All tests | GUT | ✅ 202/202 (8 new in `test_character.gd`) |
| Clips, loop flags, blend-space maths, states (loco / kneel / death / bow), IK + sway set up, bowing moves the sword, ≤ 20k triangles and ≤ 3 materials per look (heaviest 4.6k), shape fallback still works | tests | ✅ |
| Combat unchanged with the new body: parry-feel test (0–200 ms perfect), reach, hit detection, AI, LAN | existing tests + LAN two-process test 13/13 | ✅ |
| Visuals: duel AI vs AI (guard, overhead, strikes — hands on the handle), bow, kneel, death fall, face, collar + crests (chest and back), customise preview | recorded frames | ✅ after fixes (white hair/obi, eyes inside head, blotchy collar, hidden crest, wrist targets deleted on weapon swap) |
| Performance on this PC, 1280×720 AI vs AI | `perf_probe` | Low + touch: 282 FPS, 122 draw calls, 35k tris. High: 127 FPS (1% low 71), 219 draw calls, 98k tris. (Before: 383 / 167 FPS with shape bodies — skinning, IK, sway and animation cost CPU.) |

### Not tested / honest limits
- Animations are keyed by code: they read clearly but are stiffer than motion capture; the walk feet slide a little
  when speed and clip don't match exactly.
- Hands are simple mitts and their rotation isn't aligned to the handle yet.
- Cloth sway was not checked frame by frame (only that it is set up and nothing explodes).
- Not seen on a phone.

## Skill tree "Way of the Blade" (2026-12-05)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| All tests | GUT | ✅ 216/216 (14 new in `test_skills.gd`; 2 design tests updated to skip the technique attacks) |
| Tree data (2 branches of 3, valid requirements), unlock rules (points, order, once), progress save / load | tests | ✅ |
| Skill sets: player with / without boosts, LAN = all techniques no boosts, AI by difficulty | tests | ✅ |
| Real fights: Light during a dodge = dash slash (not without the skill), L-L-L-H = finale, Heavy in the counter window = riposte (uses up the counter), boosts change regen / decay / counter window | physics tests | ✅ |
| Points: Hard win +3, a loss +0; LAN fighters get all techniques and no boosts; Easy AI none | tests | ✅ |
| Skills screen learns a skill and saves it; the next one stays locked without points | test | ✅ |
| Scenes start clean; LAN two-process test | headless + `run_lan_test.sh` | ✅ 13/13 |
| Visuals: Skills screen, victory screen "+2 skill points", main menu with Skills button at 648 px height | recorded frames | ✅ after fixes (menu and Skills screen were too tall) |

### Not tested
- The new moves were not hand-played (feel, balance); the technique attack numbers are first guesses.
- The AI uses its techniques only by chance (it doesn't plan dash slashes or ripostes on purpose).

## Full-body combat animation (2026-12-05)
| Check | Command / method | Result |
|---|---|---|
| All tests (incl. reach, parry-feel, hit detection unchanged) | GUT | ✅ 218/218 (2 new: clip choice; attack + guard play on the body) |
| Scenes start clean; LAN two-process test | headless + `run_lan_test.sh` | ✅ 13/13 |
| Visual: Hard AI vs AI from the side — lunges, deep heavy stance, dodge crouch, guard, parry spark | recorded frames | ✅ |
| Performance, Low + touch, 1280×720 | `perf_probe` | 425 FPS, 108 draw calls (no slowdown) |
Not checked: how it feels by hand; foot sliding during lunges (the game moves the fighter, the clip only steps).

## Quaternius animations retargeted (2026-12-05)
| Check | Command / method | Result |
|---|---|---|
| Zip checked (only .glb / .fbx / .png / .txt), CC0 licence file present | `unzip -Z1`, License.txt | ✅ |
| Retarget of 6 clips; speeds from the root-motion file (walk 0.97 m/s, jog 5.36 m/s before scaling) | Blender build + measurement script | ✅ |
| All tests; scenes start clean; LAN two-process test | GUT, headless, `run_lan_test.sh` | ✅ 218/218, 13/13 |
| Visual: Blender previews (walk, jog, hits, death) and a Normal AI duel from the side | recorded frames | ✅ after fixing the run (feet were forced down during the airborne moment) |
| Performance High, 1280×720 | `perf_probe` | 188 FPS, 216 draw calls |
Not checked: hand-play; diagonal moves blend a Quaternius walk with a code-made side step (different rhythms).

## Detailed sakura trees (2026-12-05)
| Check | Command / method | Result |
|---|---|---|
| All tests; scenes start clean | GUT, headless | ✅ 219/219 |
| Visual: overview, close-up, under the canopy, gameplay view | recorded frames | ✅ |
| Performance 1280×720 AI vs AI | `perf_probe` | Low + touch: 414 FPS, 120 draw calls, 51k triangles. High: 227 FPS, 233 draw calls, 155k triangles |
Not checked: overdraw cost on a real phone (thousands of alpha-scissor cards) — if a phone struggles, lower the tree
`density` in `build_arena_props.py` or add a Low tree variant.

## Stylized sakura trees (2026-12-05)
| Check | Command / method | Result |
|---|---|---|
| All tests; scenes start clean | GUT, headless | ✅ 219/219 |
| Visual: 5 pictures at 1600×900 (wide, low angle, into the crown, trunk, fighters under the tree), compared with the developer's reference | recorded frames | ✅ after 5 iterations (too big clumps, claw roots, white then dark-red colour, shaded side too dark) |
| Performance Low + touch, 1280×720 | `perf_probe` | 448 FPS, 125 draw calls, 47k triangles |

## Fluffy sakura + photo horizon (2026-12-05)
| Check | Command / method | Result |
|---|---|---|
| All tests; scenes start clean | GUT, headless | ✅ 220/220 |
| Visual: tree photos in neutral light, arena views (wide, low, side, back, fighters) | recorded frames | ✅ after fixes (crimson cores, floating horizon cards) |
| Performance 1280×720 AI vs AI | `perf_probe` | Low + touch: 314 FPS, 127 draw calls (max 139), 65k tris. High: 154 FPS, 236 draw calls, 236k tris |
Honest note: the fluffy cards cost more (overlapping transparent cards): Low went from ~448 to ~314 FPS on this PC.
On a weak phone, lowering the card count per clump (`count` in `Tree.clump`) is the first thing to try.

## GoT-shaped trees + landscape (2026-12-05)
| Check | Command / method | Result |
|---|---|---|
| All tests; scenes start clean | GUT, headless | ✅ 221/221 |
| Visual: wide, side, back, under-the-tree views | recorded frames | ✅ after fixes (Fuji spike too tall, faceted slopes, dark rocks, horizon trees sunk into hills) |
| Performance 1280×720 AI vs AI | `perf_probe` | Low + touch: 314 FPS, 122 draw calls, 144k tris. High: 120 FPS, 219 draw calls, 461k tris |
Not checked on a phone. The mountains are still fairly low-poly up close (they are always far away in play).

## New outfits (2026-12-06)
| Check | Command / method | Result |
|---|---|---|
| Blender build of the 2 outfits + 2 headwear into `samurai.glb` | `build_character.py` headless | ✅ |
| All tests incl. new-outfit test and budget over all 5 robes | GUT | ✅ (heaviest look 13.9k triangles, ≤ 3 materials) |
| Visual: 4 fighters front + back in Godot; Blender poses (run, heavy attack, dodge, guard, kneel) | recorded frames | ✅ after fixes (fur collar drawn inside-out, colours too dark, legs through the skirt panels) |
Not checked: the cloth sway of the new panels frame by frame in a real duel; how the outfits look on a phone.

---

## Milestone 12 — Polish and handoff (2026-12-06)

### Ran and passed
| Check | Command / method | Result |
|---|---|---|
| All tests | GUT, `res://tests` | ✅ 229/229, 1279 asserts (7 new in `test_audio.gd`) |
| Every sound category has a sound; music + wind are plain WAVs set to loop forward; duel layers same length; UI click on the UI bus | tests | ✅ |
| Tension rule (tense below 30 %), music switching, ambience on/off, duel scene starts duel music, every Button gets the click, footstep stride | tests | ✅ |
| Headless start: main menu, duel, Training, Training `--demo`, Customize | `--headless --quit-after 300/600` | ✅ no errors, warnings or leaks |
| Same scenes with a real window and the real audio driver (WASAPI) | `--quit-after 400` | ✅ no errors; probe: menu music playing at −9 dB, wind playing |
| LAN two-instance test | `tools/run_lan_test.sh 75` | ✅ 13/13 (a 50 s run failed only the rematch check because the match had not finished in time → default now 75 s) |
| Windows release export | `--export-release "Windows Desktop" build/windows/Ash.exe` | ✅ 119 MB single exe; it starts, prints "main scene ready", no errors, exits cleanly |
| Performance, 1280×720, AI vs AI | `tools/perf_probe.gd` | High: 113 FPS (1 % low 89), 228 draw calls, 487k tris, 1500 petals. Low + touch: 290–311 FPS, 123–130 draw calls (max 136), 143–155k tris, 300 petals |

### Bugs found and fixed
- MultiMesh physics-interpolation warning (petals, grass, far trees) → interpolation off for those nodes.
- Legs poking through hanging outfit panels → panels partly follow the thighs.
- LAN test script time limit too tight for a full match + rematch.

### Not done / blocked / honest limits
- **Android APK built, but never run on a phone:** after the developer's OK, Build-Tools 37.0.0 and platform
  android-36 were installed; `--export-debug "Android" build/ash.apk` then succeeded (see the next section). No phone
  or emulator was available (`adb devices` empty), so start-up, 30 FPS, touch comfort and LAN on a phone are untested.
- **Audio not listened to:** I cannot hear. The sounds are checked by tests and the music/wind players are verified
  to be playing, but how good the placeholder music and footsteps *sound* (and their loudness balance) is unchecked.
  They are synthetic placeholders; real recordings are listed in ASSETS_NEEDED.
- **No human playtest of the whole game by me:** feel, balance and fun need the developer's playtest.
- High quality draws 487k triangles at 1280×720 (fine on this PC at 113 FPS); the ≤ 300k triangle target is for
  the Low/phone path, which is at ~150k.

### Definition of Done (CLAUDE.md section 15)
| Item | Status |
|---|---|
| Runs with zero script errors and opens straight into the main menu on PC | ✅ (editor run and exported `Ash.exe`) |
| Offline duel vs AI fully playable, best of 3, all weapons, parry feel excellent | ✅ playable and tested by code; "excellent feel" needs the developer's verdict |
| Training mode works with the parry timing readout | ✅ |
| LAN host/join between two instances (documented for two phones on a hotspot) | ✅ two instances on one PC (13/13); phones documented, not tried |
| Android APK exports, runs at 30 FPS on a mid-range phone, comfortable touch controls | 🟨 APK exports and is valid (signed, arm64-v8a, 4 LAN permissions); **not run on a phone yet** |
| Arena matches the visual target on PC, lighter version on Android | ✅ PC (High) and Low path checked on PC; not seen on a phone |
| Customisation (bodies, hair, robes, hat/mask, colours, crest) works and saves | ✅ |
| All tuning in Resources and documented | ✅ (DESIGN_TUNING.md; network constants are in code on purpose) |
| Docs complete and honest | ✅ MANUAL_STEPS, ASSETS_NEEDED, DESIGN_TUNING, TEST_REPORT, CHANGELOG |

### Android export (2026-12-06, after installing Build-Tools 37.0.0 + platform android-36)
| Check | Command / method | Result |
|---|---|---|
| Debug APK export | `--export-debug "Android" build/ash.apk` | ✅ 38 MB, signed with the debug key |
| Signature | `apksigner verify build/ash.apk` | ✅ |
| Package facts | `aapt2 dump badging` | ✅ `com.ashduel.ash` v1.0 (code 1), min SDK 24, target SDK 36, `arm64-v8a`, permissions INTERNET, ACCESS_NETWORK_STATE, ACCESS_WIFI_STATE, CHANGE_WIFI_MULTICAST_STATE |
| Runs on a phone | — | ⬜ no device connected (`adb devices` empty), no emulator |
Note: a harmless build warning about a missing themed-icon XML (Godot's default monochrome icon); the normal icon is present.
A release (Play Store) APK needs your own release keystore — not needed for installing on your own phones.

## Logo, icons, start and loading screens (2026-12-06)
| Check | Command / method | Result |
|---|---|---|
| All tests | GUT | ✅ 232/232 |
| Logo / splash / Android icon renders | looked at the PNGs | ✅ after one redo (black ink on a dark background was invisible → rice paper) |
| Loading screen during a real menu → Training switch, at 1280×720 and 1100×500 | recorded frames | ✅ after fixes (tip cut off, tip over the subtitle); switch takes ~0.7 s on this PC |
| No leaks at exit after a switch | windowed run × 2 | ✅ (the background-thread version leaked 3 objects → replaced) |
| Windows exe has the icon + version info | System.Drawing icon extract, file properties | ✅ icon is the logo; Product "Ash", version 1.0.0.0 |
| APK has the icons | unzip `res/mipmap/*`, `splash_icon.webp` | ✅ launcher, adaptive foreground, monochrome, Android 12 splash icon |
Not seen: the boot splash on a real phone or in the exported exe at start-up (the setting and image are checked by test).
