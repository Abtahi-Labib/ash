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
