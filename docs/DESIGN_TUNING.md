# Design Tuning Guide

How to change the game's feel **without touching code**: open a `.tres` file
in the Godot editor (double-click it in the **FileSystem** panel), and change
values in the **Inspector** on the right. Hover any value to see its tooltip.

The Resources below are created in the milestone shown. This file grows as
they are added.

| File | What it controls | Milestone |
|---|---|---|
| `data/combat/combat_tuning.tres` | Parry window, damage, stamina, posture, hit-stop, slow-mo, camera shake | 3–4 |
| `data/weapons/katana.tres`, `sword.tres`, `spear.tres` | Per-weapon speed, damage, reach, parry window, moveset | 3, 8 |
| `data/styles/ronin.tres`, `kage.tres` | Fighting style speed/damage modifiers and animations | 4–5 |
| `data/ai/ai_difficulty_easy/normal/hard.tres` | AI reaction time, parry chance, aggression | 6 |
| `data/cosmetics/cosmetic_catalog.tres` | Hair, robes, hats, crests, colors | 9 |
| `data/petals/petals_high.tres`, `petals_low.tres` | Petal count and wind | 7 |
| `data/audio/audio_catalog.tres` | Which sound plays for each event | 12 |

## Movement — `data/combat/combat_tuning.tres` (Milestone 2)
| Value | Default | What changing it does |
|---|---|---|
| `move_speed` | 4.2 m/s | Normal walk/run speed. Higher = faster fighters, bigger arena feel smaller. |
| `lock_on_strafe_speed` | 3.2 m/s | Speed while locked on. Slower than free movement so spacing matters. |
| `lock_on_backpedal_multiplier` | 0.8 | Walking away from the opponent is 20% slower, so running away is not free. |
| `acceleration` | 28 m/s² | How quickly you reach full speed / stop. Lower = floaty, higher = snappy. |
| `turn_speed` | 14 rad/s | How fast the fighter turns. Lower = heavy, committed turning. |
| `lock_on_range` | 20 m | Lock-on only works if the opponent is closer than this. |
| `lock_on_break_range` | 26 m | Lock releases if the opponent goes further than this. |

## Health and attack feel — `data/combat/combat_tuning.tres` (Milestone 3)
| Value | Default | What changing it does |
|---|---|---|
| `max_health` | 100 | Health of every fighter. Same for every style. |
| `input_buffer_time` | 0.15 s | An attack pressed this early is remembered and done as soon as possible. Higher = more forgiving mashing. |
| `attack_tracking_turn_speed` | 7 rad/s | How much you can still turn toward the opponent during a wind-up. Higher = attacks "home in" more. |
| `soft_target_range` | 3.5 m | Without lock-on, attacks still aim at an opponent this close. |
| `attack_ideal_distance` | 1.6 m | Swings from further than this get a longer lunge (magnetism). |
| `attack_magnet_max` | 0.6 m | Most extra lunge. 0 = no magnetism (you must be exactly in range). From ~2.1 m+ attacks whiff. |
| `lunge_min_distance` | 1.2 m | No lunge when this close (you don't push through the opponent). |
| `blade_hit_radius` | 0.09 m | Thickness of the invisible hit area along the blade. Bigger = easier to hit. |
| `knockback_deceleration` | 8 m/s² | How fast a hit fighter stops sliding back. |
| `hit_stop_light` / `hit_stop_heavy` | 0.04 / 0.07 s | Tiny freeze of both fighters on a hit, for impact. 0 = off. |

## Parry, block, dodge, stamina, posture — `combat_tuning.tres` (Milestone 4)
The **perfect-parry window** itself is on the weapon: `katana.tres` → `parry_window` = **0.20 s**
(sword 0.18, spear 0.22 later). It never changes with the fighting style.

| Value | Default | What changing it does |
|---|---|---|
| `parry_recovery` | 0.35 s | After a parry window closes you can't open another for this long; if you released the button you are also stuck (punish for guessing early). Lower = spammier parries. |
| `late_parry_grace` | 0.08 s | Pressing parry this long *after* being hit still converts the hit into a block. |
| `failed_parry_stamina` | 10 | Stamina lost when a parry window catches nothing (and you didn't hold into a block). |
| `parry_stagger` | 0.8 s | How long a parried attacker is helpless. Must be longer than a counter's wind-up. |
| `parry_posture_damage` | 30 | Posture the parried attacker takes (x defender style `posture_damage_mult`). 3–4 parries = posture break. |
| `counter_window` | 1.0 s | After a perfect parry, a light attack within this time is a counter. |
| `counter_damage_mult` | 1.5 | Counter damage (light 10 → 15). |
| `counter_speed_mult` | 1.6 | Counters swing this much faster, so they land during the stagger. |
| `block_damage_reduction` | 0.6 | Block takes 40% of the damage. 1.0 = blocks take no damage. |
| `block_stamina_per_second` | 12 | Stamina drain while holding block. |
| `block_move_mult` | 0.5 | You walk at half speed while blocking. |
| `guard_half_angle_deg` | 100° | Parry/block only work against attacks from the front ±100°. |
| `dodge_duration` / `dodge_distance` | 0.25 s / 3 m | The dash. It starts fast and slows to a stop (no sliding). Kage x1.2 distance. |
| `dodge_invincible_time` | 0.15 s | Invincible from the start of the dodge. |
| `dodge_recovery` | 0.2 s | Can't act after the dash. |
| `dodge_stamina` | 15 | Dodge cost (Kage x1.1). |
| `near_miss_slowmo` | on | Brief slow-mo when you dodge through an unparryable (red) attack. |
| `max_stamina` / `stamina_regen_per_second` / `stamina_regen_delay` | 100 / 20 / 0.6 s | Stamina pool and refill. |
| `exhausted_recover_at` | 30 | At 0 stamina you can't attack or dodge until it's back to 30. |
| `max_posture` / `posture_decay_per_second` / `posture_decay_delay` | 100 / 10 / 2 s | Posture bar and how it drains when not under pressure. |
| `posture_broken_time` | 2.5 s | How long a broken fighter is helpless (finisher opening). |

Stamina costs of attacks are on the weapon: `light_stamina_cost` 8, `heavy_stamina_cost` 18.
Posture damage of a **blocked** attack is each AttackData's `posture_damage` (light 8, heavy 20),
times the attacker's style `posture_damage_mult` (Ronin 1.1, Kage 0.95).

### Parry feel (the "juice")
| Value | Default | What it does |
|---|---|---|
| `parry_hit_stop` | 0.06 s | Both fighters freeze for a moment on a perfect parry. |
| `parry_slowmo_scale` / `parry_slowmo_time` | 0.35x / 0.25 s | Then they move in slow motion. Only the fighters slow down — UI, camera and network do not. |
| `block_hit_stop` | 0.03 s | Small freeze on a block. |
| `parry_shake_strength` / `parry_shake_time` | 0.06 / 0.15 s | Camera shake on a perfect parry. Off when Settings → camera shake is off. |
| `parry_fov_punch` / `parry_fov_punch_time` | -4° / 0.3 s | Quick zoom-in and back. |
| `hit_shake_strength`, `block_shake_strength`, `posture_break_shake_strength` | 0.035 / 0.02 / 0.08 | Other shakes. |
| `parry_haptic_ms` / `hit_haptic_ms` | 45 / 110 ms | Phone vibration and gamepad rumble (short on parry, medium when hit). |

## Finisher and match flow — `combat_tuning.tres` (Milestone 5)
| Value | Default | What changing it does |
|---|---|---|
| `finisher_damage` | 50 | Fixed finisher damage (fair-play cap). It only wins if health reaches 0, so comebacks stay possible. |
| `finisher_range` | 3 m | How close you must be to a posture-broken opponent for the FINISH prompt. |
| `kill_slowmo_scale` / `kill_slowmo_time` | 0.25x / 0.9 s | Slow motion on the hit that ends a round. |
| `rounds_to_win` | 2 | Rounds needed to win (2 = best of 3, 3 = best of 5). |
| `bow_time` | 2 s | Round intro: bow, input locked, camera pulls in. |
| `fight_text_time` | 0.9 s | How long "FIGHT" is shown. |
| `round_end_delay` | 3 s | Pause after a K.O. before the next round (or the victory screen). |

## Finishers — `data/weapons/katana.tres` → **Finishers** (Milestone 5)
Each weapon has a list of finishers (the katana has 2: *Iaido Cut* and *Heaven's Judgement*); one is
picked at random. Per finisher:
- `duration` (2–3 s), `windup_time`, `strike_time` (the moment of the cut: damage, sound, slow-mo).
- `attacker_distance` — how far apart the two fighters stand.
- `windup_pose` / `strike_pose` — placeholder arm angles until real paired animations exist
  (`animation_name` holds the future animation's name).
- `camera_offset` (x = side, y = up, z = + behind the attacker / − behind the victim), `camera_look_height`,
  `camera_fov` — the dramatic shot.
- `slowmo_scale` / `slowmo_time` — slow motion right after the cut.

## Sounds — `data/audio/audio_catalog.tres` (Milestone 4)
Each entry is one sound category. Expand **Cues**, click one, and drag a real `.wav`/`.ogg` into
its **Stream** (or into the AudioStreamRandomizer's list for several variations). `volume_db`
changes loudness. The parry clang has 3 variations that never repeat twice in a row.

**Background sound (Milestone 12)** — all in the same catalog:
- `MUSIC_MENU` (menu), `MUSIC_DUEL` (calm duel layer) and `MUSIC_DUEL_TENSE` (tense layer: taiko heartbeat and a
  restless low line). The two duel layers start together; the tense one fades in over 2 s when either fighter is
  below **30 % health** (`TENSE_HEALTH` in `autoload/audio_director.gd`) and out again after a new round.
  **Rule for real music:** both duel layers must be the same length and tempo, and their **Loop Mode** must be
  **Forward** (select the file → **Import** tab → Loop Mode → Reimport).
- `AMBIENT_WIND` (loop) plays in the menu, duels and Training; `AMBIENT_TEMPLE_BELL` rings every 25–50 s
  (`BELL_MIN` / `BELL_MAX`) and when you learn a skill.
- `FOOTSTEP_STONE` (3 variations, one per stride: `PlaceholderBody.step_length`), `PETAL_RUSTLE` (dodges and
  perfect parries), `UI_CLICK` (every button in the game, automatically).
- Loudness per group: the **Music / SFX** sliders in Settings (UI clicks follow Master).

## AI — `data/ai/ai_difficulty_easy / normal / hard.tres` (Milestone 6)
| Value | Easy | Normal | Hard | What it does |
|---|---|---|---|---|
| `reaction_time` | 0.45 s | 0.30 s | 0.18 s | How late the AI *sees* your combat state. It never reads your buttons. A light attack lands ~0.35 s after it starts, so Easy can't react to lights at all. |
| `perfect_parry_chance` | 5% | 20% | 40% | Chance to perfectly parry an attack it saw in time. |
| `parry_cooldown` | 1.5 s | 1.1 s | 0.9 s | No new parry attempt this soon after the last (so it can't parry everything). |
| `block_chance` | 0.10 | 0.35 | 0.60 | How often it raises its guard in advance when you're close (and blocks slow attacks it sees coming). Note: raising guard *just* before your hit lands also gives it a lucky perfect parry — same rule as for you. |
| `dodge_vs_heavy_chance` | 20% | 45% | 70% | Dodges your heavy / unparryable attacks. |
| `mistake_chance` | 25% | 15% | 8% | Sometimes parries far too early (EARLY) and gets hit — a human mistake. |
| `aggression` | 0.25 | 0.5 | 0.8 | How often it chooses to attack instead of waiting. |
| `chain_min` / `chain_max` | 1–2 | 2–3 | 2–4 | Length of its attack strings. |
| `mixups` | off | off | on | Ends strings with a heavy: Rising Cut (L-H) or the unparryable Whirlwind (L-L-H). |
| `heavy_chance` | 10% | 20% | 30% | Chance to open with a single heavy. |
| `punish_chance` | 15% | 60% | 92% | Hits back after your missed attack or after its own perfect parry (counter). |
| `finisher_chance` | 50% | 85% | 100% | Uses the finisher when your posture breaks. |
| `preferred_distance` | 2.9 m | 2.6 m | 2.4 m | Distance it circles at. |
| `think_min` / `think_max` | 1.6–3.0 s | 1.0–2.2 s | 0.6–1.5 s | Wait between its decisions (shorter with aggression / when you're tired). |

The AI's moods: CIRCLE, APPROACH, PROBE, ATTACK, DEFEND, RECOVER, PUNISH, PRESSURE (more aggressive when your
stamina is below 30 or your posture is above 60%).

## Sakura petals — `data/petals/petals_high.tres`, `petals_low.tres` (Milestone 7)
| Value | High | Low | What it does |
|---|---|---|---|
| `max_airborne` | 1500 | 300 | Petals in the air. The biggest performance knob. Also scaled by Settings → petal density. |
| `ground_count` | 4000 | 1200 | Flat petals on the stones (one draw call, never move). |
| `update_every` | 1 | 2 | Simulate every frame or every 2nd frame. |
| `fall_speed_min/max` | 0.6–1.0 m/s | same | How fast petals fall. |
| `base_wind` | (0.9, 0, 0.35) | same | Wind direction and strength; it slowly wanders (`wind_direction_wander`). |
| `turbulence` | 0.7 | same | Sideways swirling so petals never fall straight. |
| `drag` | 1.6 | same | How quickly petals follow the wind (higher = lighter petals). |
| `disturb_radius` | 2.5 m | same | Fighters and swords affect petals within this distance. |
| `body_push` | 4 | same | How strongly running fighters push petals away. |
| `sword_swirl` | 9 | same | How strongly a swinging blade drags petals along. |
| `trail_per_metre` | 6 | 3 | Petals spawned along the blade path during active frames. |
| `kick_per_metre`, `dodge_kick_mult` | 2, ×4 | same | Petals kicked up from the ground by running; dodges kick 4× more (the dodge trail). |
| `burst_count`, `burst_speed` | 90, 6 m/s | 45 | The petal burst from a perfect parry (also finishers / posture breaks). |

## Arena look — `scenes/arena/arena_sakura.tscn` + `assets/arena/materials/` (Milestone 7)
- **Sun**: the `Sun` node (colour, energy 1.8, shadows on High only). Moving it moves the sunset.
- **WorldEnvironment**: sky colours, fog (`fog_density` 0.0032 on High, 0.0045 on Low), glow (High only),
  saturation/contrast. Lower fog = clearer, higher = mistier.
- **Materials** (`assets/arena/materials/*.tres`): `M_Blossom` (canopy), `M_Stone`, `M_LacquerRed` (torii),
  `M_Banner` (banner colour + crest, sway strength/speed), `Floor` (the ring and courtyard: stone colours,
  `petal_amount` of fallen petals), `LightShaft` (sun rays: alpha in albedo colour), `Mist`.
- **High vs Low** (CLAUDE.md §11): High = sun shadows (2 splits), 6 lantern lights, glow, light shafts, dust motes,
  grain+vignette, 1500 petals, all background trees. Low = no real-time shadows (blob shadows under fighters),
  lanterns glow without lights, no glow/shafts/dust/post effect, fewer mist cards and trees, 300 petals.

## Weapons — `data/weapons/katana.tres`, `sword.tres`, `spear.tres` (Milestone 8)
| Value | Katana | Sword | Spear | What it does |
|---|---|---|---|---|
| `light_speed_mult` | 1.0 | 0.85 | 0.9 | Speed of light attacks. |
| heavy damage (Heavy attack) | 25 | 30 | 22 | Damage of the stand-alone heavy (and the L-H / L-L-H finishers of a chain). |
| light damage | 10 | 12–13 | 10 | Light attacks. Sword lights also deal more posture damage when blocked. |
| `reach_mult` | 1.0 | 0.95 | 1.35 | Reach (for reference; the real reach comes from `blade_start` / `blade_end`). |
| `blade_start` / `blade_end` | 0.17 / 0.97 m | 0.17 / 0.94 m | 0.45 / 1.36 m | The part of the weapon that hits, measured from the hands. The spear's front shaft counts too (weak hits up close). |
| `ideal_distance` | 1.6 m | 1.55 m | 2.1 m | Distance the weapon likes. Attack magnetism and the AI's spacing use it. |
| `close_range_distance` / `close_range_damage_mult` | – | – | 1.2 m / ×0.6 | Spear hits from closer than 1.2 m do 60% damage. |
| `parry_window` | 0.20 s | 0.18 s | 0.22 s | Perfect-parry window when DEFENDING with this weapon. |
| `light_stamina_cost` / `heavy_stamina_cost` | 8 / 18 | 10 / 22 | 8 / 18 | Stamina per attack. |
| `guard_pitch_deg` | 28° | 35° | 6° | How high the tip is held in the guard stance. |
| `swing_light_sound` / `swing_heavy_sound` | default | own | own | Swing sounds (empty = the catalog default). |
| `model` / `sheath_model` | katana / saya | sword / sheath | spear / – | The 3D models (from `tools/blender/build_weapons.py`). |

Spear attacks have `thrust_distance` (the arms push forward during the stab). Weapon colours (steel, handle, guard,
sheath) are in `assets/weapons/materials/*.tres`; the customisation screen will tint handle and sheath (Milestone 9).

## Customisation and UI (Milestone 9)
- `data/cosmetics/cosmetic_catalog.tres`: every option on the Customize screen — body types, hair (5), robes (5:
  black torn, red patterned, traveller, wanderer's armour, fur-collar kimono), hat / mask (none, kasa, oni mask,
  headband, face guard), crests (4, each with its image), colour presets for robes, handles, sheaths.
  The robe colour tints the vest of the armour and the kimono of the fur-collar outfit; armour, fur and rope keep
  their own colours (palette at the top of `tools/blender/outfits.py`, then rebuild the character).
  Each part has an optional **Mesh** / **Material**: when real art exists, assign it there (no code change).
- Robe pattern of the red kimono and the fur-collar kimono: `assets/characters/robe_pattern.gdshader` (`scale`);
  the pattern colour of each is in `PATTERNED` at the top of `scripts/character/samurai_model.gd`.
- UI look: `assets/ui/ash_theme.tres` (made by `tools/build_ui_theme.gd`).
- Default looks (P1 black torn robe, P2 red kimono + kasa) are in `scripts/character/fighter_profile.gd`.

## Skill tree (data/skills/skill_tree.tres)
- Each skill: name, description, branch, **cost** (points), **requires** (skill before it), **value** (boost size:
  Deep Breath 0.15 = +15% stamina regen, Still Mind 0.25 = +25% posture decay, Patient Blade 0.25 = +0.25 s
  counter window).
- `points_per_win`: points for beating Easy / Normal / Hard AI (1 / 2 / 3). Everything costs 10 points in total.
- The technique moves are attacks 7–9 of each weapon in `data/weapons/*.tres` (dash slash, finale, riposte):
  tune their damage / speed / lunge there like any attack. Their **Requires Skill** field locks them.
  Light 3's combo window now also leads to the finale.

## Sakura trees
- Shape: `sakura_tree_v2(...)` calls in `tools/blender/build_arena_props.py` — `scale`, `limbs` (main branches),
  `limb_length`, `trunk_height`, `trunk_radius`, `lean`. Clump colours: `Tree.shade()` in `sakura_tree.py`.
  Fluffiness: `count` (cards per clump) and `core_r` in `Tree.clump()`; colour: `Tree.shade()` / `core_shade()`.
  After rebuilding the trees, re-take the horizon photos: `godot --path . -s tools/bake_tree_impostors.gd`.
  Horizon layout: `ArenaSakura.far_tree_spots()` (groups, distance, size).
  Rebuild only the trees:
  `D:\blender.exe --background --factory-startup --python tools/blender/build_arena_props.py -- assets/arena/models trees`
- Clumps: `M_BlossomClump.tres` (shader `blossom_clump.gdshader`): `tint`, `flower_scale` / `flower_amount` /
  `flower_contrast` (little blossoms on the surface), `glow` + `glow_energy` (keeps the shaded side pink),
  `backlight`, `sway`.
- Petal cards: `assets/arena/materials/M_Blossom.tres` (shader `blossom.gdshader`): `sway` (metres the crown moves),
  `sway_speed`, `wind_dir`, `glow` / `glow_energy` (sunset warmth), `backlight` (light through petals), `alpha_cut`.
- Bark: `M_Bark.tres` (texture + bump strength `normal_scale`).

## Landscape (tools/blender/env_props.py)
- Mountains: `layers` in `mountain_ranges()` (distance, depth, base height, peak height, haze); Fuji: the `fuji`
  lines. Ground: `terrain_height()` (where hills start, how high), `FLAT_ZONES` (kept flat). Rocks / hill colours in
  `boulder()`. Rebuild: `D:\blender.exe --background --factory-startup --python tools/blender/build_arena_props.py -- assets/arena/models env`
- Grass: `_build_grass()` in `scripts/arena/arena_sakura.gd` (count, ring 26-62 m, size); look: `grass.gdshader`
  (`sway`, `tint`).

## Samurai characters (Blender model)
- Shapes and clothes: `tools/blender/build_character.py`; animation clips: `tools/blender/anim_clips.py`
  (each clip is a small function — angles in degrees). Rebuild with Blender (MANUAL_STEPS E9).
- `scripts/character/samurai_model.gd`:
  - `WALK_SPEED` 1.88, `SIDE_SPEED` 1.0, `RUN_SPEED` 3.57 m/s: how fast each clip walks at play speed 1.
    The game speeds the clip up / down to match the real movement (feet slide less).
  - Wrist targets on the handle (`WristR` / `WristL`) and elbow hints (`ElbowHintR/L`): where the hands
    hold the sword and which way the elbows point.
  - Cloth sway table (`chains`): stiffness (higher = stiffer, swings less), drag (higher = settles faster),
    gravity (how much it hangs) for sleeves, coat panels and ponytail.
- `scripts/character/torso_follow_modifier.gd`: `twist` 0.45 = how much the shoulders turn with sword swings.
- Combat is unchanged: the sword is still swung by the attack data; the body follows it.
- Attack body clips (`atk_*` in `anim_clips.py`): the step lands at `STRIKE_AT` (0.42) of the clip, and the game
  speeds the clip up / down to match each attack's wind-up. Change step size / lean / hip twist in `attack_body()`.
- Which clip an attack uses: `SamuraiModel.attack_clip()` (dash → atk_dash, thrust → atk_thrust, big sideways
  swing → atk_spin, heavy → atk_heavy, else atk_light).

## Phones and touch (Milestone 11)
- In the game's **Settings** screen (saved per device): touch controls Auto / On / Off, button size (0.7–1.4),
  opacity, camera drag speed, button positions (layout editor), battery saver, 3D resolution, frame-rate cap.
- `scripts/ui/touch_controls.gd`: `HEAVY_HOLD_TIME` (0.25 s hold = heavy), `STICK_RADIUS` (95 px), `STICK_DEADZONE`
  (0.12), `STICK_AREA` (left 42 % of the screen starts the stick), and the `BUTTONS` table (default position and
  size of every button). The input buffer (0.15 s) is in `combat_tuning.tres` as before.
- `scripts/core/quality_benchmark.gd`: the Auto rule — PC 50+ FPS → High, 30+ → Medium, lower → Low;
  phones → Low (below 26 FPS also 60 % 3D resolution).
- Budgets to keep on Low (CLAUDE.md 11): ≤ 150 draw calls, ≤ 300k triangles, 250–350 petals. Check with F3 /
  three-finger tap, or `tools/perf_probe.gd -- quality=low touch=1`.

## Network (Milestone 10) — fixed in code on purpose
These must be identical on both devices, so they are constants, not Inspector values:
- `scripts/net/net_types.gd`: game port **7777** (UDP), discovery port **7778** (UDP),
  `PROTOCOL_VERSION` (raise it when the network format changes — older copies then refuse to connect),
  `MAX_LATENCY_ALLOWANCE` **0.06 s**: how far back the host believes a client's parry timestamp
  (it uses half the ping, never more than this). Bigger = kinder to laggy players but easier to abuse.
- `autoload/session_manager.gd`: connect timeout **6 s**, ping every **0.5 s**.
- `scripts/net/net_puppet.gd`: how the client smooths and corrects positions (`SNAP_DISTANCE` 1.5 m,
  `LOCAL_CORRECTION`, `REMOTE_SMOOTHING`). Lower smoothing = softer but more delayed opponent.
- All combat numbers still come from the host's `.tres` files (the client only shows the result).

## Katana moveset — `data/weapons/katana.tres` (Milestone 3)
Open the file, expand **Attacks** in the Inspector, then click an attack to edit it.
| # | Attack | Startup | Active | Recovery | Damage | Light → | Heavy → |
|---|---|---|---|---|---|---|---|
| 0 | Light 1 | 0.30 | 0.10 | 0.30 | 10 | 1 | 4 |
| 1 | Light 2 | 0.26 | 0.10 | 0.30 | 10 | 2 | 5 |
| 2 | Light 3 | 0.32 | 0.12 | 0.42 | 10 | – | – |
| 3 | Heavy | 0.50 | 0.14 | 0.55 | 25 | – | – |
| 4 | Rising Cut (L-H) | 0.42 | 0.14 | 0.50 | 25 | – | – |
| 5 | Whirlwind (L-L-H) | 0.46 | 0.16 | 0.55 | 25 | – | – |

**Decision (Milestone 6):** light wind-ups were made longer (0.22 → 0.30 s). At 0.22 s a light landed ~0.27 s
after it started — faster than human reaction (~0.25 s) — so parrying lights could only be a guess, for players
and for the AI. A parry game needs readable attacks. Make them shorter again here if fights feel too slow.

- **Startup** = wind-up the opponent must read. Longer = easier to parry/dodge.
- **Active** = time the blade can hit. **Recovery** = you are open to punishment.
- **Combo window open/close** = seconds after the attack starts when the next press continues the chain
  (Light 1: 0.40–0.70, Light 2: 0.36–0.66). Narrower = harder combos.
- **Light → / Heavy →** (`next_on_light`, `next_on_heavy`) = which attack number comes next; -1 = chain ends.
- **Hit stun** (0.35 light, 0.45 Light 3, 0.6 heavies) and **knockback** control how long/far the victim reels.
- **Unparryable** makes the blade glow red during the wind-up; it can't be parried or blocked, only dodged.
  On the katana only **Whirlwind (L-L-H)** is unparryable — the mix-up at the end of a chain.
- **Swing from / to** = placeholder arm angles for the procedural swing (only until real animations exist).
- Heavy damage is multiplied by the attacker's style (`heavy_damage_mult`: Ronin 1.1 → 27.5, Kage 0.9 → 22.5).
- Katana `blade_length` is 0.9 m (placeholder reach).

## Fighting styles — `data/styles/ronin.tres`, `kage.tres` (Milestone 2)
Values from CLAUDE.md 4.9. Only `move_speed_mult` and the placeholder animation feel are used so far;
attack/dodge/posture multipliers start working in Milestones 3–4.
| Value | Ronin | Kage |
|---|---|---|
| `move_speed_mult` | 1.00 | 1.08 |
| `light_attack_speed_mult` | 1.00 | 1.15 |
| `heavy_damage_mult` | 1.10 | 0.90 |
| `dodge_distance_mult` | 1.00 | 1.20 |
| `dodge_stamina_mult` | 1.00 | 1.10 |
| `posture_damage_mult` | 1.10 | 0.95 |
| `placeholder_anim_speed` | 1.0 | 1.2 (quicker bob while there are no real animations) |
| `placeholder_stance_drop` | 0.08 m | 0.03 m (Ronin stands lower and heavier) |

## Camera — `data/combat/camera_tuning.tres` (Milestone 2)
| Value | Default | What changing it does |
|---|---|---|
| `arm_length` | 3.2 m | Distance behind the fighter. Shorter = more intimate, longer = see more. |
| `pivot_height` | 1.45 m | Height the camera orbits around (chest/shoulder). |
| `shoulder_offset` | 0.75 m | Moves the camera right so you look past the right shoulder. |
| `default_pitch_deg` | -10° | Low angle, looking slightly down. Closer to 0 = more sky/pagoda, more dramatic. |
| `fov` | 62° | Field of view. Wider shows more but looks less cinematic. |
| `min/max_pitch_deg` | -45° / 15° | Limits for looking down / up with mouse or stick. |
| `follow_sharpness` | 18 | How tightly the camera follows. Lower = smoother but laggy. |
| `lock_pitch_deg` | -9° | Camera angle while locked on. |
| `lock_yaw_offset_deg` | 20° | Swings the camera to your back-right so the opponent is center-right and **not hidden behind you**. Below ~12° the opponent gets blocked by your own body. |
| `lock_turn_sharpness` | 20 | How fast the lock-on camera keeps up. Below ~12 it lags when circling and the opponent slides behind you. |
| `near_distance`, `pull_out_per_metre`, `max_pull_out`, `max_pull_in` | 3 m, 0.12, 1.4 m, 0.4 m | Camera moves back when fighters are far apart and in when they are close. |

Mouse sensitivity, stick look speed and invert-Y are player options in the `Settings` autoload
(saved to `user://settings.cfg`); the settings menu for them comes in Milestone 9.

## Project-level settings (Milestone 1)
- **Controls:** Project → Project Settings → Input Map (see `MANUAL_STEPS.md` section D).
- **Audio buses:** Master, Music, SFX, UI — in the **Audio** tab at the bottom of the editor.
