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

## Project-level settings (Milestone 1)
- **Controls:** Project → Project Settings → Input Map (see `MANUAL_STEPS.md` section D).
- **Audio buses:** Master, Music, SFX, UI — in the **Audio** tab at the bottom of the editor.
