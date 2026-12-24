# Ash

A 1v1 samurai duel game about reading your opponent and landing the perfect parry, made in
**Godot 4.7** (GL Compatibility renderer, so it runs on integrated graphics and phones).
Two warriors, a sakura courtyard at sunset, best of 3 rounds.

> **Copyright (c) 2026 Abtahi Labib. All rights reserved.** Playing the game is free. Copying the code, models, music or
> other parts, or publishing the game under another name, is not allowed. See [LICENSE.md](LICENSE.md).

## Download and play

Scan with your phone camera:

![QR codes: phone APK, Windows EXE, download page](docs/qr/ash_qr_card.png)

Or go to **[Releases](../../releases/latest)** and download:

| Device | File | How to run |
|---|---|---|
| Windows PC | `Ash.exe` | Double-click it. No install needed. If Windows SmartScreen warns, click **More info** → **Run anyway**. |
| Android phone (64-bit, Android 7+) | `ash.apk` | Open the file on the phone → allow **Install unknown apps** for your browser / Files → **Install**. |

## Modes
- **Offline vs AI**: Easy, Normal, Hard, best of 3.
- **Training**: a dummy that stands still, attacks slowly or attacks randomly, with a parry timing readout
  (early / perfect / late in milliseconds).
- **Local multiplayer (LAN)**: two devices on the same Wi-Fi or phone hotspot: one taps **Host**, the other
  **Join** (or Join by IP). PC and Android can play each other.
- **Customize**: body, hair, five outfits, hats and masks, colours and clan crest.
- **Way of the Blade**: a small skill tree unlocked by beating the AI.

## Controls (PC)
| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | WASD | Left stick |
| Light attack | Left mouse | X / Square |
| Heavy attack | E (or Shift + left mouse) | Y / Triangle |
| Parry (tap) / Block (hold) | Right mouse | LB |
| Dodge | Space | B / Circle |
| Lock on | Q | Right stick click |
| Finisher | F | RB |
| Pause | Esc | Start |

On phones: left thumb = floating stick, right side = Parry (big), Attack (tap light, hold heavy), Dodge, Lock.

## Status
Version 1.0. Art, animation, sound and music are **made by code or are placeholders**
(characters and props built with Blender Python scripts, sounds generated in Python). See
[docs/ASSETS_NEEDED.md](docs/ASSETS_NEEDED.md). Honest test notes: [docs/TEST_REPORT.md](docs/TEST_REPORT.md).

## For developers
- Open the folder in Godot 4.7.2 and press F5.
- Tests (GUT): `godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`
- Tuning lives in Resources under `data/` (explained in [docs/DESIGN_TUNING.md](docs/DESIGN_TUNING.md)).
- Step-by-step guides: [docs/MANUAL_STEPS.md](docs/MANUAL_STEPS.md).

## Credits
- Animation clips retargeted from Quaternius' *Universal Animation Library* (CC0).
- Unit tests: [GUT](https://github.com/bitwes/Gut) (MIT).
- Built with [Godot Engine](https://godotengine.org) (MIT).
