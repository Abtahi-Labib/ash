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

## 2026-12-02 — Milestone 4: Parry, block, dodge, stamina, posture
- `ParryJudge` (pure function): EARLY / PERFECT / LATE_BLOCK / MISS + offset in ms; network latency allowance parameter ready for Milestone 10.
- `DefenseComponent`: parry window (weapon `parry_window`, 0.20 s katana), hold-to-block, late parry (0.08 s grace),
  0.35 s anti-spam cooldown after every window, failed-parry stamina cost, dodge with 0.15 s invincibility and
  eased dash, buffered dodge, counter window after a perfect parry, guard angle (no blocking from behind).
- `Fighter.receive_attack()` resolves hit / block / parry / dodge. Perfect parry: hit-stop 0.06 s + 0.35x slow-mo
  on both fighters only, attacker staggered 0.8 s and +30 posture, defender gets a 1 s counter (x1.5 damage, faster).
- Stamina (attack/dodge/block/failed-parry costs, regen with delay, exhaustion until 30) and posture (block / parry
  damage, decay, posture break → 2.5 s helpless) in `StaminaPostureComponent`.
- Katana Whirlwind (L-L-H) is now unparryable (red blade glow) — the answer is to dodge.
- Parry feel package: `SparkFx` (spark burst + ring + light flash), `CameraEffects` (shake + FOV punch),
  `CombatFeedback` (wires sparks, sounds, shake, haptics, petal-burst call), phone vibration / gamepad rumble.
- Audio: generated placeholder WAVs (3 layered parry clangs, block, hit, swings, dodge, posture break),
  `AudioCue` / `AudioCatalog` resources, `data/audio/audio_catalog.tres` with AudioStreamRandomizers,
  working `AudioDirector` with pooled 3D/2D players.
- Training readout in the sandbox: PERFECT / EARLY / LATE / MISSED with milliseconds; stamina and posture shown.
- Placeholder body: parry / block / posture-broken arm poses, dodge duck-and-lean, slump when broken.
- 39 new tests including the parry feel test (88 total).

## 2026-12-02 — Milestone 5: Finisher, posture break, match flow
- `FinisherData` resource; katana gets 2 finishers (Iaido Cut, Heaven's Judgement) with timing,
  staging distance, placeholder poses, camera shot and slow-mo.
- `FinisherDirector`: not-skippable cinematic — fighters slide into place, dramatic camera, wind-up,
  fixed 50 damage (fair-play cap), slow-mo, deep blade sound, sparks, petal-burst call, camera returns.
- Fighter: finisher request (F / RB) next to a posture-broken opponent within 3 m, input lock,
  pose override, kill slow-mo on the round-ending hit.
- `GameMode` (`scenes/duel.tscn`): best of 3 — bow intro with camera pull-in, FIGHT, K.O. + score,
  draw handling, match end with victory pose, rematch.
- HUD (`scenes/ui/hud.tscn`): health, posture (glows when high), stamina, round pips, center text,
  FINISH prompt; fades during finishers. Victory screen with Rematch / Back to Menu.
- Temporary launcher menu (Duel / Training / Quit) is now the start screen; `Main.instance` switches screens.
- Placeholder sounds: finisher slash, round-start taiko. Body: bow, slump as finisher victim.
- 16 new tests (104 total).

## 2026-12-02 — Milestone 6: AI opponent
- `AIDifficulty` resource + `data/ai/ai_difficulty_easy/normal/hard.tres` (values from the CLAUDE.md table plus
  block, mistake, punish, finisher, spacing and rhythm settings).
- `AIController` (eyes + hands): records the opponent's combat state every tick and only lets the brain see it
  `reaction_time` late; turns decisions into ordinary FighterInput (never reads Input).
- `AIBrain` state machine: CIRCLE / APPROACH / PROBE / ATTACK / DEFEND / RECOVER / PUNISH / PRESSURE, plus guard
  stance, one defence decision per seen attack (parry with cooldown / early block / dodge / mistake), punishes,
  finishers, chains with mixups, random variation.
- Duel uses the AI as player 2; launcher menu has Duel vs AI Easy / Normal / Hard.
- Katana light wind-ups lengthened (0.22 → 0.30 s etc.) so attacks are readable; combo windows shifted.
- Tools: `tools/ai_sim.gd` (AI vs AI statistics), `tools/ai_defence_probe.gd` (AI defence per level).
- 9 new tests (113 total); older timing tests updated for the new wind-ups.

## 2026-12-02 — Milestone 7: Sakura arena
- Blender is now part of the workflow (`D:\blender.exe`, driven headless by Python):
  `tools/blender/bkit.py` + `build_arena_props.py` generate the big gnarled sakura tree, 2 smaller sakura trees,
  five-story pagoda, torii, stone lantern, swaying banner, railing ring with stone curb, rock hill, cliff with
  waterfall, rocks and distant mountains as `.glb` files.
- Generated textures (blossom atlas, petal, mist, light shaft, glow, clan crest, waterfall).
- Shaders: procedural stone ring + courtyard floor with fallen-petal patches, banner sway with crest,
  scrolling waterfall, grain + vignette. Editable materials in `assets/arena/materials/`.
- `scenes/arena/arena_sakura.tscn` (layout from `tools/make_arena_scene.py`) + `ArenaSakura` script: material
  swap, lantern lights/halos, mist cards, light shafts, dust motes, distant blossom tree line, railing collision
  (new physics layer 3 "arena_bounds"), High / Low quality paths.
- `PetalWind`: MultiMesh petals simulated in GDScript — wandering FastNoiseLite wind, swirl, fighter push,
  sword drag + trails, running/dodge kick-up, parry burst, static ground petals; `data/petals/petals_high/low.tres`.
- Duel and Training use the sakura arena. Low quality adds blob shadows under fighters.
- F3 debug overlay (FPS, draw calls, triangles, petals, quality). `tools/perf_probe.gd` for performance runs.
- 10 new tests (123 total).

## 2026-12-02 — Milestone 8: Weapons
- Blender-built weapon models: curved katana with saya, heavy straight sword with sheath, yari spear
  (`tools/blender/build_weapons.py` → `assets/weapons/models/`), weapon materials in `assets/weapons/materials/`.
- `WeaponData`: model, sheath, blade start/end (hit markers), ideal distance, close-range penalty, guard pitch,
  per-weapon swing sounds. `MaterialSwap` helper shared by arena and weapons.
- Sword and spear movesets (6 attacks each incl. an unparryable L-L-H) and 2 finishers each; spear thrusts
  (`AttackData.thrust_distance`). All three generated from `tools/make_weapon_data.py`.
- Weapon choice: menu button, **G** in Training, random AI weapon; AI keeps its weapon's distance.
- Hit detection also checks overlaps (close-range fix); fighters are placed before being added (no spawn push).
- New generated sounds: sword swings, spear thrust and sweep.
- 13 new tests (136 total).

## 2026-12-02 — Milestone 9: Menus, HUD, settings, customisation, save/load
- Real main menu over the live sakura arena (orbiting camera): Play vs AI (Easy/Normal/Hard), Training,
  Local Multiplayer (Host/Join placeholders for Milestone 10), Customize, Settings, Quit.
- Settings screen (quality, FPS cap, petal density, volumes, camera shake, vibration, mouse sensitivity, invert Y,
  touch layout placeholder) — `Settings.apply()` drives bus volumes and the FPS cap; saved to `user://settings.cfg`.
- Pause menu (Esc / Start): Resume, Settings, Back to Menu.
- Customize screen with a 3D preview (auto-turn + drag), name, body A/B, style (follows body or forced), 5 hair
  styles, 3 robes (black torn with ragged hem, red patterned kimono shader, traveller), robe colour, kasa / oni mask,
  4 clan crests + colour (also on the arena banners), weapon, handle and sheath colours.
- `FighterProfile` (saved as `user://profile.tres`, slot AshProfile), `CosmeticCatalog` / `CosmeticPart`
  (`data/cosmetics/cosmetic_catalog.tres`), `CustomizationComponent` (also makes varied AI opponents).
- Shared UI theme `assets/ui/ash_theme.tres`; HUD shows fighter names.
- Screen switching through `Screens.goto()` (fixes a script-reference leak).
- 13 new tests (149 total).

## 2026-12-04 — Milestone 10: LAN multiplayer
- `SessionManager` (autoload): host / find / join (list or IP) / leave over ENet UDP 7777, version check, profile
  exchange, ping + clock-offset sync every 0.5 s, all duel messages. `LanDiscovery`: broadcast on UDP 7778.
- Server-authoritative duel (`NetDuel`): the host simulates everything; player 2 is a `NetRemoteController`.
  60 snapshots/s of both fighters, combat + round events replayed on the client (sparks, sounds, hit-stop, slow-mo).
- Client side `NetPuppet`: copies snapshots; own fighter sends stick + timestamped presses and predicts movement,
  the swing start and the parry pose; the host corrects it.
- Parry fairness: presses carry the host-clock time; trusted up to ping/2 (max 60 ms); late-arriving honest
  presses still count as perfect; fake timestamps can't.
- Lobby screen (Host: IP, device name, waiting; Join: found games, Refresh, Join by IP, clear errors), Local
  Multiplayer buttons enabled, "Opponent left" → menu with a note, Rematch over the network, no pause freeze in
  LAN, ping in the F3 overlay, finisher cinematic shown on the client.
- `tools/lan_test.gd` + `tools/run_lan_test.sh`: two-process LAN test. 22 new unit tests (171 total).

## 2026-12-04 — Milestone 11: Android (touch controls, Low path, export setup)
- `TouchControls`: floating left stick, PARRY (tap / hold block), ATTACK (tap light / hold heavy), DODGE, LOCK,
  contextual FINISH, pause button, right-side camera drag, safe-area aware, size / opacity / drag-to-place layout
  editor (Settings). Used in duels and Training (plus Dummy mode / Weapon buttons).
- Phone glue: Back button acts like Esc (pause / back, quits only from the main menu), three-finger tap opens the
  debug overlay, keyboard help hidden on touch.
- Settings: touch mode (Auto / On / Off), touch size / opacity / camera speed / layout, battery saver (Low + 30 FPS),
  3D resolution (render scale; phones start at 75 % and 30 FPS), Medium renders 3D at 85 %.
- `QualityBenchmark`: Auto quality measures ~4 s at the first menu and stores Low / Medium / High.
- `export_presets.cfg`: Windows Desktop + Android (arm64-v8a, LAN permissions, immersive). `perf_probe` can include
  the touch layer. 23 new tests (194 total).

## 2026-12-04 — Samurai characters made in Blender
- `tools/blender/build_character.py` + `anim_clips.py`: skeleton, Body A / B, 3 robes (kimono top, hakama, obi,
  crossed collar), 5 hairstyles, kasa, oni mask, 12 clips (idle, walk ×4, run, dodge, hit, kneel, death, bow,
  victory) with feet planted automatically; exports `assets/characters/samurai.glb` and `source/samurai.blend`.
- `SamuraiModel`: dresses the model from the profile (robe colour, red wave pattern, chest + back crests),
  AnimationTree (speed-matched footwork blend space, state machine, hit / dodge one-shots) on each fighter's own
  clock, two-bone arm IK on the sword handle, spring-bone sway for sleeves / coat / ponytail.
- `TorsoFollowModifier`: the sword follows the animated chest; shoulders twist into swings; lean into movement.
- `PlaceholderBody` uses the model by default (`use_skinned_model`), shape body kept as fallback. Victory pose at
  match end. 8 new tests (202 total). `tools/contact_sheet.gd` for checking renders.

## 2026-12-05 — Skill tree "Way of the Blade"
- `SkillData` / `SkillTree` (`data/skills/skill_tree.tres`), `PlayerProgress` (saved to `user://progress.tres`),
  `SkillSet` (what a fighter may use in this match).
- Techniques: Wind Step (Light during a dodge → dash slash), Crescent Finale (L-L-L-H ender), Riposte (Heavy after a
  perfect parry) — new attacks 7–9 for katana, sword and spear (`AttackData.requires_skill`, `WeaponData.dash_attack`
  / `riposte_attack`). Discipline boosts: stamina regen, posture decay, counter window (vs AI / Training only).
- Points from beating the AI (1/2/3), shown on the victory screen. LAN: everyone has all techniques, no boosts.
  AI: techniques by difficulty.
- Skills screen in the main menu. CLAUDE.md section 4.11 records the feature. 14 new tests (216 total).
- Quaternius download steps (MANUAL_STEPS E9b) and an ignored folder for the pack.

## 2026-12-05 — Full-body combat animation
- 11 new Blender clips (`anim_clips.py`): attack bodies (light step-in, heavy deep stance, thrust lunge, spin,
  dash), low guard stance, dodges forward / back / left / right, heavy-hit stagger (23 clips in total).
- `SamuraiModel`: attack one-shot synced so the step lands when the blade becomes dangerous; guard stance blended in
  while blocking / parrying; dodge clip by direction; heavy hits stagger harder. Sword swing and hit boxes unchanged.
- 2 new tests (218 total).

## 2026-12-05 — Quaternius animations retargeted
- Downloaded the free Quaternius Universal Animation Library (Standard, 15 MB, CC0) into
  `assets/characters/quaternius/` (not in Git).
- `tools/blender/retarget_ual.py`: copies their motion onto our rig bone by bone (matching bone directions, so their
  T-pose fits our A-pose; turned 180° for our facing), then plants the feet. Replaces idle (Sword_Idle), walk_f
  (Walk_Loop), run (Jog_Fwd_Loop), hit (Hit_Chest), hit_heavy (Hit_Head), death (Death01).
- Clip speeds measured from their root-motion version: walk 0.96 m/s, jog 5.5 m/s (`SamuraiModel`).

## 2026-12-05 — Detailed sakura trees
- `tools/blender/sakura_tree.py`: smooth curved branches (swept tubes with bark UVs), lobed flared trunk, roots,
  5 levels of branching, dense shaded blossom clusters along the outer branches, weeping strands (big tree and one
  small tree). Big tree ~3,100 cards / 17k triangles, small ones ~700 cards / 6k.
- Textures: 2x2 blossom atlas of 512 px clusters (twigs, buds), cherry bark with lenticel stripes + normal map.
- `assets/arena/shaders/blossom.gdshader`: wind sway growing with height, sunset glow, light through the petals.
- 1 new test (219 total).

## 2026-12-05 — Stylized sakura trees (developer's reference picture 4)
- `sakura_tree.py` rewritten: short twisted trunk with spiral ridges and short rooted base, wide spreading limbs,
  the crown built from rounded lumpy blossom clumps (+ petal-card fringes) with gaps so the branches show.
- New `blossom_clump.gdshader` / `M_BlossomClump`: soft wrapped light, fine blossom pattern, pink inner glow and
  backlight (the sunset sun is behind the big tree in most views), wind sway matching the petal cards.
- Fix: `bkit.export_glb` exported vertex colours as white ("ACTIVE" mode) — arena tree shading / tints never reached
  the game before. Now exported by name. (Other arena props pick this up the next time they are rebuilt.)
- `build/.gdignore` so Godot doesn't import screenshots.

## 2026-12-05 — Fluffy sakura (Ghost of Tsushima-style foliage) + photo horizon
- Blossom clumps rebuilt with the stylized-foliage technique: many overlapping blossom cards per clump whose normals
  point out of the clump centre (soft ball shading, petal outline), a small darker core, paler pink-white colour with
  deeper pink in the shadows, extra clumps along the branches for fuller crowns. `blossom.gdshader` undoes Godot's
  back-face normal flip so both sides of a card shade the same.
- Horizon: `tools/bake_tree_impostors.gd` photographs the 3 trees from 2 sides into `far_trees.png`; the arena shows
  48 (Low 24) camera-facing cards in loose groups (`far_trees.gdshader`, one draw call). Old flat blossom cards gone.
- 1 new test (220 total).

## 2026-12-05 — Ghost-of-Tsushima-style landscape
- `tools/blender/env_props.py` (build with `build_arena_props.py -- assets/arena/models env`):
  three layered mountain ranges with ridged peaks and a gentle Fuji-like summit (hazier further away), rolling
  grassy terrain around the courtyard (flat under the pagoda hill and the waterfall), weathered mossy boulder
  clusters, the pagoda hill as stacked rocky terraces. Replaces the pyramid mountains and blob rocks.
- Materials M_Mountain / M_Rock / new M_Terrain use the meshes' colours.
- Arena: swaying grass tufts on the hills (`grass.gdshader`, one MultiMesh, 2600 / Low 900), horizon trees placed on
  the hills via `ArenaSakura.ground_height()`.
- 1 new test (221 total).

## 2026-12-06 — Two new outfits + headband and face guard (from the developer's mood board)
- `tools/blender/outfits.py` (called by `build_character.py`), original designs, not copies of the references:
  - **Wanderer's armour** (`robe_ronin_armor`): dark inner kimono, sleeveless vest in the player's robe colour,
    lacquered lamellar shoulder guards with rust lacing and brass edges, forearm guards, chest plate, armoured
    skirt panels, shin guards over leg wraps, a rope across the chest and rope wraps at the waist and shins.
  - **Fur-collar kimono** (`robe_wanderer_fur`): patterned kimono (robe colour, brown wave pattern), grey fur
    mantle, dark half-cape at the back-left, wide navy hakama with a pale hem band, cream obi with a long sash
    (abstract brush marks) and a gourd on the hip.
  - **Headband (hachigane)**: red cloth band with a steel forehead plate; its tails swing on the ponytail bones.
  - **Face guard (menpo)**: dark red lacquer lower-face guard with a throat guard.
- Same skeleton, same 3 materials, heaviest look 13.9k triangles (limit 20k). Armour plates are rigid on their bone;
  vest panels, skirt panels, cape and sash ride the existing sway bones.
- `SamuraiModel`: any `Hat_<id>` headwear, a pattern colour per patterned robe, crest positions per outfit.
- Catalog: 2 robes + 2 headwear (21 parts), 2 robe colour presets; the AI's random looks can use them.
- Tests: new-outfit test + budget test over all 5 robes (222 total).

## 2026-12-06 — Milestone 12: polish and handoff
- **Outfit fix:** the hanging panels of the new outfits (vest skirt, armoured skirt, fur cape, sash) now follow the
  thighs partly (`LEG_SHARE` in `outfits.py`), so the legs no longer poke through them when running or lunging.
- **Audio, all 17 categories hooked up** (placeholders made by `tools/generate_placeholder_audio.py`):
  - new sounds: 3 stone footsteps, petal rustle, UI click, temple bell, wind loop;
  - music: menu loop, duel calm loop + duel tense loop (same tempo and length, koto on a Japanese "in" scale,
    drone, taiko heartbeat on the tense layer). New category `MUSIC_DUEL_TENSE`.
  - `AudioDirector`: `play_music()` cross-fades tracks, `set_tension()` fades the tense layer in when a fighter is
    below 30 % health, `set_ambience()` = wind + a bell every 25–50 s, every Button clicks automatically, music keeps
    playing in the pause menu.
  - Footsteps every stride (`PlaceholderBody.step_length`), petal rustle on dodges and perfect parries, the skill
    screen rings the bell when you learn a skill.
- **Bug pass:** petal / grass / far-tree MultiMeshes had physics interpolation on while being updated every frame
  ("MultiMesh interpolation triggered from outside physics process" warning) → turned off for them.
  `run_lan_test.sh` default raised to 75 s (a 50 s run could end before the rematch check).
- **Windows release export:** `build/windows/Ash.exe` (one file, 119 MB) built and started cleanly.
- **Android export:** with the developer's OK, installed Build-Tools 37.0.0 + platform android-36 (sdkmanager), then
  built `build/ash.apk` (38 MB, v1.0, arm64-v8a, signed, verified). Not run on a phone yet (none connected).
  Export version name set to 1.0.
- Docs: MANUAL_STEPS E13 (sound) + E14 (release build, Android fix), ASSETS_NEEDED audio rows, DESIGN_TUNING
  background-sound section, final TEST_REPORT with the Definition of Done checklist.
- Tests: `test_audio.gd` (7 new, 229 total). Git tag `v1.0`.

## 2026-12-06 — Logo, app icons, start screen, loading screen
- `tools/make_branding.gd` draws Ash's own logo with code: a sunset sun inside an ink-brush circle (ensō), a katana
  crossing it and sakura petals, on rice paper. Outputs `icon.png` (1024², project + Windows .exe icon),
  `assets/ui/branding/splash.png` (start screen with "ASH", "The way of the parry" and a red 灰 seal) and the
  Android launcher set (192 px icon, adaptive foreground / background, monochrome themed icon).
- Project: icon → `icon.png` (old Godot `icon.svg` removed), boot splash = the start screen (paper colour, shown
  at least 1.2 s). Export presets: Windows icon + file/product version 1.0.0.0; Android launcher icons.
- `LoadingScreen` (`scripts/ui/loading_screen.gd`): menu → duel / Training / Customize and back now go through a
  loading screen with the start-screen art, a turning ink ring and a random gameplay tip. A background-thread load
  was tried first but left 3 objects leaked at exit, so it draws first, then loads normally.
- Tests: `test_branding.gd` (3) + main-scene test updated (232 total). Both builds re-exported and uploaded.

## 2026-12-25 — Copyright notice
- Added `LICENSE.md` (all rights reserved: playing is free, copying code or parts is not) and a notice at the top of the README.
- No game file changed.
