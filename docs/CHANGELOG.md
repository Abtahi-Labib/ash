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
