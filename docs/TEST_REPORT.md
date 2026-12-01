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

### Not tested
- Real keyboard/mouse/gamepad presses (nothing uses input yet; that's Milestone 2).
- Godot Editor UI (the GUT panel inside the editor): opened only from the command line.
- Android: no export or device test yet (Milestone 11).
