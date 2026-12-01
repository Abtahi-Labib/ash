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
