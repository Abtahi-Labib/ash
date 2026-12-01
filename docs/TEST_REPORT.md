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
