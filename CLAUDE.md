# ASH — MASTER BUILD PROMPT (Godot 4 edition)

You are the lead engineer and technical artist for **Ash**, a samurai duel game in the style of Ghost of Tsushima / Ghost of Yotei. Your job is to build the complete game in **Godot 4** (the project already exists in this folder, `D:\ash`), until it runs and plays well on PC and Android. Read this whole file before doing anything. Re-read it at the start of every session.

**Engine decision (final for now):** Godot, not Unreal. The developer's PC has **no dedicated GPU**, so the project uses the **GL Compatibility renderer** on both PC and Android. Moving to Unreal may happen later when he gets a GPU; keep the design (combat numbers, data layout, docs) engine-neutral enough that it could be ported, but do not plan for it now.

The developer (Abtahi) is a diploma student in Bangladesh. He will not write the code himself. Whenever a step has to be done by hand in the Godot Editor or Android tooling, write it in `docs/MANUAL_STEPS.md` as numbered, granular steps with exact menu paths and button names, in simple English. Never assume he already knows a menu location.

---

## 0. RULES OF WORK (most important)

1. **Never claim something works unless you ran and tested it.** After every task, run the project headless (`godot --headless --path . --quit-after 120`, plus the test suite) and read the output for errors. If it fails, fix it. Report what you verified and what you could NOT verify (for example, "visual result not seen", "no Android device").
2. **Work in small milestones** (section 14). Finish and verify one before starting the next. Commit to Git after each milestone with a clear message.
3. **Gameplay logic goes in GDScript files (`.gd`)**, using static typing everywhere (`var x: float`, typed function signatures). Scenes (`.tscn`) hold node layout and asset assignments only. Keep scene files simple so they can be edited as text when needed. All tunable numbers live in **custom Resources (`.tres`)** (section 12) so the developer can change them in the Inspector without code.
4. **Be asset-agnostic.** You cannot create final 3D art, animations, or music. Build everything so it runs with placeholders (capsules / simple meshes, free CC0 mannequins, generated placeholder sounds), and so real assets can be dropped in by assigning them in a Resource. Never block on missing art.
5. **If a task needs something you cannot do** (paid asset, editor-only visual step, device test), do not skip it silently. Add it to `docs/MANUAL_STEPS.md` or `docs/ASSETS_NEEDED.md` and continue with a placeholder.
6. **Keep the code simple and commented.** The developer is a student. Prefer clear names over clever tricks. Each script starts with a short comment explaining its job, and uses `class_name` when other scripts refer to it.
7. **Do not add features outside this file.** No open world, no story, no inventory, no shop.
8. **Performance is a hard requirement on both platforms**, because the PC itself has only integrated graphics. Every system has a "High" path and a "Mobile/Low" path (section 11). The Low path must also run well on the developer's PC.
9. **Godot MCP:** a `godot-mcp` server is configured in `.mcp.json`. Use it when available to run the project, read errors, and inspect scenes. If it is not connected, use the Godot command line instead.

---

## 1. GAME SUMMARY

- **Name:** Ash
- **Genre:** 1v1 samurai duel, third-person, parry-focused
- **Platforms:** Windows PC, Android
- **Engine:** Godot 4.x (project is set to **4.7**, **GL Compatibility** renderer, **Jolt Physics**). Do not change the engine version or renderer without asking.
- **Core fantasy:** Two warriors face each other in a cherry blossom courtyard at sunset. Reading your opponent and landing a perfect parry feels incredible. Fights are short, tense, and addictive (2–3 minutes).
- **Main purpose:** Player-vs-player duels. Offline mode and LAN mode ship first; internet ranked online is a later phase and is NOT part of this build.
- **Scope:** Duel only. One main arena (a second palette variant is optional). A tiny menu scene instead of exploration.

### Game modes
1. **Offline vs AI**: 3 difficulty levels (Easy, Normal, Hard), best of 3 rounds.
2. **Training**: a dummy opponent with toggles (stands still / attacks slowly / attacks randomly), infinite health, and an on-screen readout of parry timing (early / perfect / late in milliseconds).
3. **Local multiplayer (LAN)**: two devices on the same Wi-Fi or the same phone hotspot. One taps **Host**, the other taps **Join**. No internet, no account. Works PC↔PC, Android↔Android, and PC↔Android.
4. **Online ranked**: NOT in this build. Leave a clean extension point only (a `MatchBackend` base script is enough). Do not implement it.

---

## 2. VISUAL TARGET (match the developer's concept images)

In order of importance:

- **Time of day:** golden-hour sunset. Low warm orange sun behind the big tree on the left, light shafts through the branches (faked with additive cards on Compatibility), pink-orange sky (`ProceduralSkyMaterial` or a painted sky texture).
- **Arena:** a **circular stone dueling ring** (about 14 m diameter on a larger courtyard) with concentric stone circle patterns, surrounded by a low wooden railing. Pink petals cover the stone floor.
- **Background:** a giant old sakura tree (left), a five-story pagoda on a rocky hill (right/back), a red torii gate, a small waterfall in the far distance, more blossoming trees at the edges. Distant objects can be flat cards / billboards.
- **Props:** stone lanterns with warm glow (emissive material + at most a few `OmniLight3D` on High, emissive only on Low), tall **red clan banners with a white crest** (sway via a simple vertex shader, not cloth simulation), wooden railing.
- **Atmosphere:** cheap ground mist (fog cards / fog in `Environment`), drifting dust motes, warm glow/bloom, a small film-grain + vignette post shader (High only). Pink / orange / dark brown palette, cinematic and moody.
- **Characters:**
  - Player 1 default: dark/black torn samurai robe with a white clan crest on the chest, topknot hair, katana at the hip.
  - Player 2 default: red patterned kimono-style robe, straw hat (kasa), katana.
  - Both must read instantly as different silhouettes on a small phone screen.
- **Camera:** third-person, over-the-shoulder, **low angle** so the opponent and the background pagoda are visible. Lock-on camera that keeps both fighters in frame.

Build the arena as a separate scene `res://scenes/arena/arena_sakura.tscn`, with a High lighting setup and a Low/mobile setup (section 11).

---

## 3. FOLDER AND CODE STRUCTURE

The existing starter files (`world_3d.tscn`, `player_3d.gd`) are a first-person test. Move them into `res://scenes/test/` (or delete after Milestone 2) and build this structure:

```
res://
  autoload/        game_state.gd, settings.gd, save_manager.gd, audio_director.gd, session_manager.gd, hit_stop.gd
  scripts/
    core/          game_mode.gd (round/match flow), player_controller.gd, match_backend.gd
    character/     fighter.gd (CharacterBody3D), combat_component.gd, stamina_posture_component.gd,
                   lock_on_component.gd, customization_component.gd, fighter_camera.gd
    combat/        combat_types.gd (enums + cancel table), weapon_data.gd, attack_data.gd,
                   combat_tuning.gd, fighting_style.gd, hit_detector.gd, parry_judge.gd
    ai/            ai_controller.gd, ai_brain.gd (state machine), ai_difficulty.gd
    net/           lan_discovery.gd, net_types.gd
    fx/            petal_wind.gd, camera_effects.gd, spark_fx.gd
    ui/            hud.gd, main_menu.gd, lobby.gd, customize.gd, touch_controls.gd, settings_menu.gd
  scenes/          main.tscn (entry), menu/, arena/, fighters/, ui/, fx/, test/
  data/            combat/, weapons/, styles/, ai/, cosmetics/, petals/, audio/   (all .tres)
  assets/          characters/, weapons/, animations/, arena/, fx/, audio/, ui/, fonts/, placeholders/
  tests/           (GUT unit tests)
  addons/          gut/ (testing), plus anything listed in docs
  tools/           generate_placeholder_audio.py
  docs/            MANUAL_STEPS.md, ASSETS_NEEDED.md, DESIGN_TUNING.md, TEST_REPORT.md, CHANGELOG.md
  CLAUDE.md        (this file)
```

Rules:
- Define all inputs in **Project Settings → Input Map** (written into `project.godot`), never hard-coded keys.
- Combat states are a single `enum` in `combat_types.gd` with one authoritative `state` variable per fighter.
- Attack timing uses **`AnimationPlayer` method-call tracks** (or an `AnimationLibrary` with call tracks) that call `open_hit_window()`, `close_hit_window()`, `open_combo_window()`, etc., so timings can later be adjusted visually in the animation editor. Until real animations exist, timings come from `attack_data.gd` (startup / active / recovery in seconds) and a simple tween/procedural swing.
- Use signals for events (`parried`, `hit_landed`, `posture_broken`, `round_ended`) instead of scripts reaching into each other.

---

## 4. COMBAT DESIGN (the heart of the game)

### 4.1 Inputs / actions
Light attack, Heavy attack, Parry, Block (hold parry), Dodge, Lock-on toggle, Finisher (contextual), Pause.

### 4.2 Character state machine
`IDLE → MOVING → LIGHT_ATTACK / HEAVY_ATTACK / COMBO → RECOVERY`, plus `PARRY_WINDOW`, `BLOCKING`, `DODGING`, `HIT_STUN`, `POSTURE_BROKEN`, `FINISHER_ATTACKER`, `FINISHER_VICTIM`, `DEAD`. Only one action state at a time. Cancel rules live in a table in `combat_types.gd` (for example, you can dodge-cancel the recovery of a light attack, but not a heavy attack's windup).

### 4.3 Attacks
- **Light attack:** fast, low damage, 3-hit chain (L → L → L). Each hit has startup, active, recovery times.
- **Heavy attack:** slower, high damage, high posture damage, hold-to-charge optional (max 0.6 s). Can be **unparryable (red flash telegraph)** if flagged in data; the correct answer to an unparryable attack is to dodge.
- **Combo attack:** L-L-H and L-H chains. The combo window is opened by the animation call track. Missing the window resets the chain.
- **Hit detection:** during the active window, sweep a `ShapeCast3D` (sphere) from the blade's previous position to its current position every physics tick (base socket → tip, using `BoneAttachment3D` nodes or marker `Node3D`s on the weapon). Not a single overlap check. Each swing can hit a target only once. Run it in `_physics_process` so it is deterministic and works in multiplayer.

### 4.4 THE PARRY (build this first and make it excellent)
Parry is the main system. It must feel crisp.

- Pressing Parry opens a **perfect-parry window**: default **0.20 s** (tunable). After the window closes there is a **recovery of 0.35 s** where parry cannot be pressed again (anti-spam). Failing a parry (nothing hit) has a small stamina cost.
- **Perfect parry** (attack lands inside the window):
  - attacker is staggered for 0.8 s and takes posture damage (default 30)
  - defender gets a **counter window** of 1.0 s where the next light attack is a guaranteed fast counter with bonus damage (x1.5)
  - **Feel package, all of these together:**
    1. Hit-stop: freeze both fighters for ~0.06 s using a **per-fighter time scale** (each fighter multiplies its own delta and `AnimationPlayer.speed_scale` by `local_time_scale`). Do **NOT** use `Engine.time_scale` (it is global and breaks UI and networking).
    2. Bright metallic **spark** burst at the blade contact point plus a ring flash (small `CPUParticles3D` + an unshaded expanding ring mesh)
    3. Loud, clean **"clang"** with a short high ring-out, plus a low thud layered under it
    4. Camera: small shake (~0.15 s) and a quick **FOV punch** (-4° then back)
    5. **Slow motion** at 0.35x for ~0.25 s (local to the two fighters via `local_time_scale`; camera and UI stay responsive)
    6. **Petals burst outward** from the clash point (section 6)
    7. Phone vibration (`Input.vibrate_handheld(ms)`) / gamepad rumble (`Input.start_joy_vibration`)
- **Late parry** (press after the attack lands, within 0.08 s): treated as a normal **block**.
- **Block (hold Parry):** reduces damage by 60%, drains stamina, adds posture damage to the defender. A blocked heavy attack costs more posture.
- **Early parry:** if the window expires before the hit, the player gets hit normally during recovery (punish for guessing).
- **Multi-hit handling:** every hit of a combo can be parried individually. Only the first perfect parry in a chain staggers; later ones are normal blocks unless timed perfectly.
- The window logic lives in `parry_judge.gd` as a **pure function** (inputs: press time, hit time, tuning → result EARLY / PERFECT / LATE_BLOCK / MISS + offset in ms) so it can be unit-tested.
- Training mode shows the **ms offset** from the perfect moment after each parry attempt.

### 4.5 Dodge
Short dash (0.25 s) in the move direction (or backward if no input). **Invincible for the first 0.15 s.** Costs stamina. Recovery 0.2 s. A dodge right before an unparryable attack can trigger a visible "near miss" slow-mo accent (optional, tunable).

### 4.6 Health, stamina, posture
- **Health:** 100. Light hit 10, heavy hit 25, counter hit x1.5. Round ends at 0.
- **Stamina:** 100. Light attack 8, heavy 18, dodge 15, block per second 12, failed parry 10. Regens 20/s when not acting, after a 0.6 s delay. At 0 stamina the player cannot attack or dodge until 30 is regained.
- **Posture:** 0–100 (bar fills). Light block +8, heavy block +20, perfect parry on the attacker +30. Decays 10/s after 2 s of no pressure. At 100: **Posture Broken** for 2.5 s (can't act), opening the finisher.
- All numbers go in `data/combat/combat_tuning.tres` (section 12).

### 4.7 Finisher
- Available only to the opponent of a **Posture Broken** target, within 3 m, within 2.5 s. Prompt: "Finish".
- Cinematic: snap both fighters to a preset relative transform (tween them into place), switch to a dramatic `Camera3D`, brief slow-mo, a deep blade sound, petals burst. 2–3 s, **not skippable by the victim**, with a **fair-play cap**: the finisher deals a fixed 50 damage (it only wins if health reaches 0), so comebacks stay possible.
- At least 2 finishers per weapon (data-driven: animation name + camera shot + duration).
- A round-ending kill plays a short finisher or a clean slash with slow-mo.

### 4.8 Weapons (Resources; all share one skeleton and the same hitbox rules)
| Weapon | Role | Light speed | Heavy dmg | Reach | Parry window |
|---|---|---|---|---|---|
| Katana | Balanced | 1.0x | 25 | 1.0x | 0.20 s |
| Sword | Strong, slow | 0.85x | 30 | 0.95x | 0.18 s |
| Spear | Long reach, weak up close | 0.9x | 22 | 1.35x (damage falls off inside 1.2 m) | 0.22 s |

Each weapon has its own moveset (array of `AttackData`), parry window, stamina costs and sound set. The body collision capsule is identical for every character so no body type has a size advantage.

### 4.9 Fighting styles (male and female characters move and attack differently)
Implemented as data, not separate classes: `fighting_style.gd` Resource containing locomotion animations (idle, walk, run, strafe, lock-on strafe), attack animation lists per weapon, dodge, parry/block, finisher list, hit reactions, move speeds and small stat modifiers.

- **Style A "Ronin"** (default for Body A / male): grounded, heavy stances, wide powerful slashes, slower footwork, stronger heavies.
- **Style B "Kage"** (default for Body B / female): light, agile, flowing footwork, quick multi-hit lights, spins and low sweeps, longer dodge, slightly weaker heavies.

| | Ronin | Kage |
|---|---|---|
| Move speed | 1.00x | 1.08x |
| Light attack speed | 1.00x | 1.15x |
| Heavy damage | 1.10x | 0.90x |
| Dodge distance | 1.00x | 1.20x |
| Dodge stamina cost | 1.00x | 1.10x |
| Perfect parry window | 0.20 s | 0.20 s (never differs by character) |
| Posture damage dealt | 1.10x | 0.95x |
| Max health | 100 | 100 |

- Parry window and health are identical for every style.
- Both styles share one skeleton; animations are separate per style but retargeted to the same skeleton (Godot's `BoneMap` / `SkeletonProfileHumanoid` on import).
- Style follows the body by default, but is its own field in the customization data so it can be decoupled later.
- The AI uses the same style system. Training mode can pick any style for the dummy.
- Network: sync the style id; the server applies the stat modifiers.
- Placeholder rule: until Kage animations exist, reuse Ronin animations with a different play speed, stance offset and dodge distance so the difference is already felt. List the real animations needed in `docs/ASSETS_NEEDED.md`.

### 4.10 Match flow
Best of 3 rounds. Round start: both fighters bow (2 s, input locked), "FIGHT" text, camera pulls in. Round end: slow-mo kill, score update. Match end: victory screen (winner pose, Rematch, Back to Menu).

### 4.11 Skill tree "Way of the Blade" (added at the developer's request, 2026-12-05)
- Small tree in `data/skills/skill_tree.tres`, two branches of 3: **Techniques** (new moves: Wind Step dash
  slash from a dodge, Crescent Finale L-L-L-H ender, Riposte heavy after a perfect parry) and **Discipline**
  (small boosts: stamina regen, posture decay, counter window).
- Points only from beating the AI (Easy 1 / Normal 2 / Hard 3), saved in `user://progress.tres`.
- **Fairness:** LAN duels give BOTH players every technique and NO boosts. Boosts work only vs AI and in Training.
- Keep it small; no shop, no currency, no stat grinding beyond these boosts.

---

## 5. CHARACTERS AND CUSTOMIZATION

- **One shared humanoid skeleton** for every character. Recommended free base: **Quaternius "Universal Animation Library" / Universal Base Characters (CC0)** or **Mixamo** characters + animations (free, Adobe account needed — list it in `ASSETS_NEEDED.md` and the download steps in `MANUAL_STEPS.md`). Until then use a capsule-and-box placeholder fighter with a sword mesh, animated procedurally.
- **Body types:** "Body A" and "Body B" (masculine and feminine builds). Cosmetic only.
- **Modular parts:** separate `MeshInstance3D` parts all bound to the same `Skeleton3D` (Head, Hair, Torso/Robe, Legs, Hat/Mask, Accessory). Each part is an entry in `data/cosmetics/cosmetic_catalog.tres` (mesh, material, display name).
- **Options:** body type, hair (min 4), robe (min 3: black torn, red patterned, one extra), hat/mask (kasa, mask, none), robe color (picker + presets), clan crest (min 4 shapes) on chest and banner, weapon colors (handle and sheath).
- **Customize screen:** 3D preview on a small stage (`SubViewport`), slow auto-rotate and drag-to-rotate. Save locally with `ConfigFile` or a `Resource` saved to `user://profile.tres` (slot name `AshProfile`).
- **Multiplayer:** each player's loadout is sent to the other on join and applied before the round starts.
- Without real meshes, make the whole system work with recolored placeholder meshes and shader parameters, and list real assets in `docs/ASSETS_NEEDED.md`.

---

## 6. ARENA PETAL AND WIND SYSTEM (signature effect)

Driven by `scripts/fx/petal_wind.gd`.

- **Ambient:** petals fall slowly (0.6–1.0 m/s) and drift sideways with soft wind using noise (`FastNoiseLite`) so they never fall straight. Wind direction slowly shifts.
- **Player disturbance:** each frame, pass both fighters' positions, velocities, and weapon tip position/velocity to the petal system. Petals within ~2.5 m are pushed away from fast-moving fighters and swirled by weapon swings.
- **Sword trails:** during active frames, spawn petals along the weapon tip path.
- **Parry burst:** on perfect parry, a radial burst of petals and a few bright sparks at the clash point.
- **Ground petals:** a ground layer of petals on the stone (`MultiMeshInstance3D` or a decal texture). Running and dodging kicks petals up in a short cone; a dodge leaves a visible trail.
- **Implementation (works on Compatibility and mobile):**
  - **Main method (all platforms):** a `MultiMeshInstance3D` of quad petals simulated in GDScript (position, velocity, spin per petal in `PackedVector3Array`s), with the disturbance forces applied in code. This avoids relying on GPU particle features. Move to a C++ GDExtension only if profiling proves it necessary (ask first).
  - **Budgets:** High (PC) up to ~1,500 airborne petals; Low/Android **~250–350**; expose the cap in Settings ("Petal density"). Update the ground layer at a lower rate on Low.
  - Petal material: unshaded or simple lit, alpha scissor (not alpha blend) to avoid sorting cost.
- Debug: a debug overlay toggle (F3) that shows petal count and a `petals_debug` flag drawing the force radius.

---

## 7. CAMERA, CONTROLS, UI

### 7.1 Camera
Third-person over-the-shoulder: `SpringArm3D` ~3.2 m, offset slightly right, **low pitch (about -8° to -12°)**. Lock-on keeps the opponent near screen center-right and turns the player to face them; strafe while locked. Distance pulls out a bit when fighters are far apart, in when close. Separate cinematic cameras for round intro, finisher and round end.

### 7.2 PC controls
- Keyboard/mouse: WASD move, LMB light, RMB parry (hold = block), E heavy (or Shift+LMB), Space dodge, Q lock-on, F finisher, Esc pause.
- Gamepad: left stick move, X/Square light, Y/Triangle heavy, LB parry/block, B/Circle dodge, RS click lock-on.
- Rebinding screen is optional.

### 7.3 Mobile controls (touch) — critical
- Left floating virtual stick (appears where the thumb lands). Right side buttons in a thumb-friendly arc:
  - **Attack:** tap = light, **hold ~0.25 s = heavy**
  - **Parry** (biggest, closest to the thumb's rest spot; tap = parry, hold = block)
  - **Dodge**
  - Small **Lock-on** toggle; large contextual **Finish** prompt
- Drag on the free right half of the screen to move the camera when not locked on.
- **Input buffering:** buffer the next light/heavy/dodge for 0.15 s during recovery. Forgiving on buffer, not on parry timing.
- **Haptics:** short pulse on parry, medium on taking a hit.
- Button size, position and opacity adjustable in Settings (drag-to-place editor if time allows).
- Landscape only (`display/window/handheld/orientation`). Respect safe areas (`DisplayServer.get_display_safe_area()`).

### 7.4 UI
- **Main menu:** Play Offline (Easy/Normal/Hard), Training, Local Multiplayer (Host / Join), Customize, Settings, Quit. Background: the arena with slow camera drift and falling petals.
- **LAN screens:**
  - Host: "Hosting… your IP: x.x.x.x", device name, "Waiting for opponent" spinner, Cancel.
  - Join: auto-lists hosts found on the LAN (with Refresh) AND an "Enter IP address" fallback. Clear errors ("Can't find a game — make sure both devices are on the same Wi-Fi/hotspot").
- **Duel HUD:** health bars (top corners), thin posture bar under each (glows when high), small stamina bar (bottom), round-win pips, "Finish!" prompt only when relevant. **No clutter.** Calligraphic Japanese-feel free font (list it in `ASSETS_NEEDED.md`).
- **Settings:** graphics preset (Low/Medium/High/Auto), FPS cap (30/60/90 on mobile), petal density, master/music/SFX volume, camera shake on/off, haptics on/off, touch layout.
- UI built with `Control` scenes + scripts; use a shared `Theme` resource.

---

## 8. AI OPPONENT

State machine in `ai_brain.gd`, driven by `ai_controller.gd` (which produces the same "virtual inputs" a player would). Not a perfect bot: it should feel like a duelist.

States: `CIRCLE / APPROACH`, `PROBE` (feint, light poke), `ATTACK` (pick a chain), `DEFEND` (block/parry/dodge a telegraph), `RECOVER`, `PUNISH` (after a successful parry or a whiff), `PRESSURE` (when the player's stamina/posture is low).

`data/ai/ai_difficulty_*.tres`:
| | Easy | Normal | Hard |
|---|---|---|---|
| Reaction time | 0.45 s | 0.30 s | 0.18 s |
| Perfect parry chance | 5% | 20% | 40% |
| Dodge chance vs heavy | 20% | 45% | 70% |
| Aggression | low | medium | high |
| Chain length | 1–2 | 2–3 | 2–4 + mixups |
| Punishes player whiff | rarely | often | almost always |

The AI **reacts** to the player's attack startup by reading the player's combat state after its reaction delay, never by reading inputs directly. Add random variation. Never parry everything (max ~40% on Hard, with a cooldown after each parry).

---

## 9. NETWORKING — LOCAL MULTIPLAYER (LAN, Wi-Fi or phone hotspot)

- **Model:** listen server using Godot's high-level multiplayer with **`ENetMultiplayerPeer`** on **UDP port 7777**. The host is the server and also plays. **Server-authoritative combat:** the server decides hits, parries, damage, posture and state changes. Clients send inputs via RPC; the server syncs state with `MultiplayerSynchronizer` and spawns fighters with `MultiplayerSpawner`.
- **Discovery:** `lan_discovery.gd` — the host broadcasts a small packet (game name, version, host name, port) every second with `PacketPeerUDP` on **UDP port 7778** to `255.255.255.255`; joiners listen and list hosts. Always offer **Join by IP** because hotspots sometimes block broadcast.
- `session_manager.gd` (autoload) exposes: `host_local_game()`, `find_local_games()`, `join_local_game(index)`, `join_by_ip(ip)`, `leave_game()`.
- **Show the host's local IP** (`IP.get_local_addresses()`, pick the private IPv4 such as 192.168.x.x / 10.x.x.x / 172.16–31.x.x).
- **Android permissions** (Project → Export → Android → Permissions): INTERNET, ACCESS_NETWORK_STATE, ACCESS_WIFI_STATE, CHANGE_WIFI_MULTICAST_STATE. Android may also need a multicast lock for broadcast receive; document any limitation honestly and rely on Join-by-IP as the fallback. Put exact steps in `docs/MANUAL_STEPS.md`.
- **Parry fairness:** the client sends `parry_pressed(client_time)`; the server converts it using the measured clock offset and validates it against the incoming attack's server timing, with a **latency allowance up to ping/2, capped at 60 ms on LAN**. High ping must never make parry impossible; a client must never force a perfect parry without a valid timestamp.
- **Prediction:** the owning client moves its own fighter immediately and starts attack/parry animations immediately (cosmetic prediction); the server corrects position and rejects invalid actions.
- **Synced state:** health, stamina, posture, combat state, weapon, style id, cosmetic loadout, round score.
- **Disconnect:** if the opponent leaves, show "Opponent left" and return to the menu.
- Test on one PC first: Debug → Customize Run Instances → 2 instances (one host, one join to 127.0.0.1).
- `docs/MANUAL_STEPS.md` must explain testing two phones on a hotspot and phone + PC, including Windows Firewall steps (allow the Godot editor / Ash.exe on Private networks, UDP 7777 and 7778).

---

## 10. AUDIO

You cannot compose or record real audio, so:
1. `audio_director.gd` (autoload) plays sounds assigned in `data/audio/audio_catalog.tres`, by category: `PARRY_PERFECT`, `BLOCK`, `HIT_FLESH`, `SWING_LIGHT`, `SWING_HEAVY`, `DODGE`, `FOOTSTEP_STONE`, `PETAL_RUSTLE`, `FINISHER`, `UI_CLICK`, `ROUND_START`, `AMBIENT_WIND`, `AMBIENT_TEMPLE_BELL`, `MUSIC_MENU`, `MUSIC_DUEL`. Use audio buses: Master, Music, SFX, UI. Use `AudioStreamRandomizer` for pitch/volume variation.
2. Generate **placeholder WAVs with Python** (`tools/generate_placeholder_audio.py`): metallic clang (stacked high sines with fast decay + noise burst), swish (filtered noise sweep), thud, soft wind, bell. Name them clearly as placeholders.
3. The parry sound is the most important: layered (sharp attack, ring-out, low thud), 3 variations picked randomly.
4. Duel music adaptive-ready: a calm layer and a tense layer that fades in when either fighter is below 30% health (works with a single track too).
5. List real audio needed (parry clang, katana swings, ambience, taiko, shakuhachi) in `docs/ASSETS_NEEDED.md` with free sources and their licenses.

---

## 11. PLATFORM QUALITY AND PERFORMANCE

Renderer is **GL Compatibility on every platform** (the developer has no dedicated GPU). Do not use features that need Forward+ (SDFGI, VoxelGI, volumetric fog, SSAO/SSIL/SSR). A Forward+ "Ultra" path can be added later when he has a GPU — do not build it now.

### High (PC with integrated graphics)
- `DirectionalLight3D` sun with shadows (2 splits max), a few lantern `OmniLight3D`s without shadows, `Environment` with glow, fog (depth/height), tonemap, color adjustment; light shafts and mist as additive cards; optional grain/vignette screen shader.
- Up to ~1,500 petals. Target **60 FPS at 1080p on integrated graphics** (drop render scale with `Viewport.scaling_3d_scale` if needed).

### Low / Android
- Targets: **30 FPS on mid-range phones**, optional 60 FPS mode. Android 8.0+ (API 26+), `arm64-v8a`.
- No real-time shadows on the environment; characters use a blob shadow (a decal or a dark transparent quad). Optionally try `LightmapGI` baking for the arena — note: baking may not work on a machine without Vulkan/D3D12 support; if it fails, fall back to vertex colors / painted textures and say so honestly.
- Lanterns emissive only (no lights). Fog as cards + cheap distance fog. Glow off or minimal.
- Background as low-poly meshes and alpha-scissor cards. Targets: ≤ 150 draw calls, ≤ 300k visible triangles. Characters ≤ 20k triangles, ≤ 3 materials. Textures: max 1024 for characters, 2048 for ground; ETC2/ASTC import for Android (enable **Rendering → Textures → VRAM Compression → Import ETC2 ASTC**).
- Petals: 250–350.
- **Auto quality** detection on first launch (simple benchmark of a few seconds) + manual override; FPS cap and a battery-saver preset.
- Packaging: Android export templates for the installed Godot version, JDK 17, Android SDK (Android Studio), debug keystore; paths set in **Editor → Editor Settings → Export → Android**; export with **Project → Export → Android**, and from command line `godot --headless --export-release "Android" build/ash.apk`. Document every step in `docs/MANUAL_STEPS.md`.

Provide a debug overlay (F3 / three-finger tap on mobile) with FPS, draw calls (`Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`), petal count and ping.

---

## 12. DATA-DRIVEN TUNING (so the developer can adjust without code)

Create these Resources with every value from this document as the default, each `@export` with a `##` doc comment (shown as a tooltip in the Inspector) and `@export_range` where sensible:
- `data/combat/combat_tuning.tres` (windows, damage, stamina, posture, hit-stop, slow-mo, camera shake)
- `data/weapons/katana.tres`, `sword.tres`, `spear.tres` (+ their `AttackData` lists)
- `data/styles/ronin.tres`, `kage.tres`
- `data/ai/ai_difficulty_easy.tres`, `_normal.tres`, `_hard.tres`
- `data/cosmetics/cosmetic_catalog.tres`
- `data/petals/petals_high.tres`, `petals_low.tres`
- `data/audio/audio_catalog.tres`

Document every important number and what changing it does in `docs/DESIGN_TUNING.md` in plain language.

---

## 13. TESTING AND QUALITY GATES

- **Unit tests** with **GUT** (Godot Unit Test addon, in `addons/gut/`) for pure logic: parry window evaluation (early / perfect / late), stamina/posture math, combo chaining, posture-break trigger, AI difficulty loading, cosmetic save/load. They must pass headless:
  `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
- **Run gate:** after every change the project must start headless with **zero script errors** in the output. Before the final milestone, the Windows and Android exports must both succeed.
- **Manual playtest checklist** in `docs/TEST_REPORT.md`, filled in honestly: what you ran, what passed, what you could not test (for example "no real Android device available to me", "visual quality not checked").
- **Parry feel test:** in Training, a scripted attacker repeats an attack every 1.5 s; verify that a parry pressed 0–200 ms before impact registers as perfect, and log timings.
- **Network test:** two instances on one PC; verify host/join, parry validation, round flow, disconnect handling, cosmetics sync.

---

## 14. MILESTONES (in order; verify before moving on; commit each)

1. **Project foundation:** Git repo with a Godot `.gitignore` (`.godot/`, `/android/`, `build/`, `*.tmp`), the folder structure from section 3, Input Map actions, autoload stubs, GUT installed, `main.tscn` entry scene and a flat test arena, docs files created. Runs headless with no errors.
2. **Character + camera + movement:** `fighter.gd` with a placeholder body, strafing, lock-on, low over-the-shoulder camera, keyboard/mouse and gamepad.
3. **Basic combat:** light/heavy/combo, swept hit detection, health, a Training dummy.
4. **Parry + block + dodge + stamina + posture** with the full parry feel package (hit-stop, sparks, sound, camera, slow-mo). Training timing readout. **This milestone decides the game; do not rush it.**
5. **Finisher + posture break + match flow** (rounds, win screen).
6. **AI opponent** with 3 difficulties; offline duel fully playable and fun.
7. **Sakura arena:** scene, lighting (High + Low), props, petals and wind with disturbance, mist, banners, lanterns.
8. **Weapons:** katana complete, then sword, then spear.
9. **Menus, HUD, settings, customization + save/load.**
10. **LAN multiplayer:** host/join, discovery + IP fallback, server-authoritative combat, parry validation, cosmetics sync, disconnect handling.
11. **Android:** touch controls, Low quality path, performance pass, export, test instructions.
12. **Polish and handoff:** audio hookup with placeholders, bug pass, update all docs, final `TEST_REPORT.md`, tag the release in Git.

After each milestone, send the developer a short report: what was done, how to run it (exact steps), what to test, what is placeholder, and what is blocked and needs him.

---

## 15. DEFINITION OF DONE

- [ ] Runs with zero script errors and opens straight into the main menu on PC.
- [ ] Offline duel vs AI fully playable, best of 3, all weapons, parry feel excellent.
- [ ] Training mode works with the parry timing readout.
- [ ] LAN host/join works between two instances (and documented for two phones on a hotspot).
- [ ] Android APK exports, runs at 30 FPS on a mid-range phone, touch controls are comfortable.
- [ ] Arena matches the visual target in section 2 on PC, with a clearly recognizable lighter version on Android.
- [ ] Customization (body types, hair, robe, hat/mask, colors, crest) works and saves.
- [ ] All tuning is in Resources and documented.
- [ ] `docs/MANUAL_STEPS.md`, `docs/ASSETS_NEEDED.md`, `docs/DESIGN_TUNING.md`, `docs/TEST_REPORT.md`, `docs/CHANGELOG.md` are complete and honest.

---

## 16. HONESTY AND HANDOFF RULES

- Say clearly what is placeholder (art, animation, audio) and what is final.
- Never hide a failure. If you could not test something, say so.
- If the developer's message is short or in mixed Bengali/English shorthand, interpret it generously and keep replies simple, step-by-step and short. Explain concepts in Bengali if he asks.
- Prefer making a sensible decision and continuing over asking him to confirm every choice; only stop and ask when a choice is expensive to undo (changing the engine or renderer, renaming the project, deleting his content, spending money on assets).
- Keep a running `docs/CHANGELOG.md` of what each session changed.

**Start now with Milestone 1.** First read the project folder and check the installed Godot version (`godot --version`), then summarize your plan in 10 lines or fewer, then begin.
