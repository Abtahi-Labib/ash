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

## 2026-12-02 — Milestone 3: Basic combat
- `AttackData` and `WeaponData` Resources; `data/weapons/katana.tres` with 6 attacks:
  Light 1-2-3 chain, Heavy, Rising Cut (L-H), Whirlwind (L-L-H).
- `CombatComponent`: attack timeline (startup / active / recovery), combo windows, 0.15 s input
  buffer, chain reset when the window is missed, forward lunge with attack magnetism, soft
  targeting without lock-on. Window functions are public for future animation call tracks.
- `HitDetector`: swept-sphere blade detection (4 points guard → tip, previous → current position
  every physics tick), one hit per target per swing.
- Cancel table in `combat_types.gd`.
- Health in `StaminaPostureComponent` (`Vitals` node); hit stun, knockback, death, revive,
  infinite-health option for training.
- Hit-stop on every hit (both fighters, per-fighter time scale).
- Placeholder body: procedural swings, white hit flash + recoil, red blade glow for unparryable
  wind-ups, falls over when dead. Longer reach (0.9 m blade).
- `TrainingDummyController`: stand still / attack slowly (every 1.5 s) / attack randomly.
  Press **T** (new `training_cycle_dummy` action) in the sandbox to switch.
- 23 new tests (49 total).
