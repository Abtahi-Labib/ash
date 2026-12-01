# Changelog

## 2026-12-02 — Milestone 1: Project foundation
- Git repository created (branch `main`) with a Godot `.gitignore`.
- Moved the original first-person test (`world_3d.tscn`, `player_3d.gd`) to `scenes/test/`.
- Created the full folder structure from CLAUDE.md section 3.
- Input Map: move, look (right stick), light/heavy attack, parry, dodge, lock-on,
  finisher, pause, debug overlay (F3), for keyboard/mouse and gamepad.
  Written by `tools/setup_project.gd` (re-runnable).
- Autoload stubs: GameState, Settings (save/load to `user://settings.cfg`), SaveManager,
  AudioDirector, SessionManager (with private-IP helper), HitStop (per-fighter time scale).
- Audio buses: Master, Music, SFX, UI (`default_bus_layout.tres`).
- Android prep: sensor-landscape orientation, ETC2/ASTC texture import enabled.
- New entry scene `scenes/main.tscn` that loads a flat test arena with a sunset sky
  and a 14 m ring (`scenes/arena/arena_test_flat.tscn`).
- GUT 9.7.1 installed in `addons/gut/` with 9 foundation tests (all pass).
- Docs created: MANUAL_STEPS, ASSETS_NEEDED, DESIGN_TUNING, TEST_REPORT, CHANGELOG.

## 2026-12-02 — Milestone 2: Character, camera, movement
- `Fighter` (CharacterBody3D): camera-relative movement, smooth acceleration, turning, gravity,
  one authoritative combat `state` (enum in `combat_types.gd`), per-fighter time scale via HitStop.
- Controllers: `FighterController` base, `PlayerController` (keyboard/mouse/gamepad, mouse capture,
  Esc frees mouse), `ScriptedController` (tests, `--demo`, later the training attacker).
- `LockOnComponent`: Q / R3 toggle, nearest opponent within 20 m, breaks beyond 26 m;
  while locked the fighter faces the target and strafes in a circle.
- `FighterCamera`: SpringArm over-the-shoulder camera, low pitch, mouse + right stick look,
  lock-on framing (player left, opponent center-right), pulls out/in with distance.
- Placeholder samurai bodies built from simple shapes: P1 black robe + topknot + white crest,
  P2 red robe + straw kasa; katana in guard stance with BladeBase/BladeTip markers;
  procedural walk bob, lean and breathing.
- New data: `combat_tuning.tres`, `camera_tuning.tres`, `styles/ronin.tres`, `styles/kage.tres`.
- `scenes/test/duel_sandbox.tscn` is the start screen for now (player + standing dummy).
- Physics interpolation on; physics layers named (1 world, 2 fighters).
- 17 new tests (26 total).
