# Manual Steps (things you do by hand)

Simple, numbered steps for anything Claude cannot do for you.
Each section says which milestone needs it. Do them in order.

---

## A. Make the `godot` command work in PowerShell (Milestone 1, recommended)

Your Godot is at `D:\Godot_v4.7.2-stable_win64.exe\` (this is a **folder** that
contains the two `.exe` files). Claude can already find it, but adding it to PATH
lets you (and the docs) type plain `godot`.

1. Press the **Windows key**, type `environment`, click **Edit the system environment variables**.
2. Click the **Environment Variables...** button (bottom right).
3. In the top list (**User variables for Abtah**), click **Path**, then **Edit...**.
4. Click **New** and paste: `D:\Godot_v4.7.2-stable_win64.exe`
5. Click **OK**, **OK**, **OK**.
6. In that folder there is a small file `godot.cmd` (already created for you). It runs
   `Godot_v4.7.2-stable_win64_console.exe`, the version that prints errors into PowerShell.
   **Do not rename** `Godot_v4.7.2-stable_win64_console.exe` — it finds the main Godot program by its own
   name, and renamed it fails with "Invalid wrapper executable name".
7. Close and reopen PowerShell. Type `godot --version`. You should see `4.7.2.stable.official...`.

## B. Open the project in the Godot Editor (Milestone 1)

1. Double-click `D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe`.
2. In the **Project Manager**, click **Import** (top left).
3. Browse to `D:\ash`, select `project.godot`, click **Open**, then **Import** (or **Import & Edit**).
4. The project opens. Press **F5** (or the ▶ **Run Project** button, top right) to run it.
   You should see a sunset sky and a flat grey ground with a lighter circle (the 14 m duel ring).
5. Close the game window with the **X** button.

## C. Run the unit tests (Milestone 1)

**Option 1 — inside the editor:**
1. At the bottom of the editor, click the **GUT** tab (next to Output / Debugger).
2. Click **Run All**. All tests should show green.

**Option 2 — in PowerShell** (needs step A):
```powershell
cd D:\ash
godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
```
The last line should say `---- All tests passed! ----`.

## D. Change controls (any time)

1. In the editor: **Project** menu → **Project Settings...** → **Input Map** tab.
2. Find the action (for example `attack_heavy`), click the **+** on its row, press the new key, click **OK**.
3. Do not rename actions; the code uses those exact names.

If you ever break the Input Map, you can restore the defaults from PowerShell:
```powershell
cd D:\ash
godot --headless --path . -s tools/setup_project.gd
```

## E. Try movement, camera and lock-on (Milestone 2)

1. Open the project in the editor (section B) and press **F5**.
2. You are the **black-robed** samurai. The **red** one with the straw hat is a dummy that stands still.
3. The mouse is captured by the game window. Controls:
   - **W A S D** — move. **Mouse** — turn the camera.
   - **Q** — lock on to the dummy (press again to release). While locked on, A / D circle around it.
   - **Esc** — free the mouse (to click other windows). **Click** inside the game to capture it again.
4. **Gamepad:** left stick move, right stick camera, click the right stick (R3) to lock on.
5. The top-left line shows your state (IDLE / MOVING), lock-on target, speed and FPS.
6. Close the window with the **X** button (Esc does not quit yet; the pause menu comes in Milestone 9).

**Hands-free demo** (walks forward, locks on, strafes — useful for checking the camera):
```powershell
cd D:\ash
godot --path . -- --demo
```

## E2. Try attacking (Milestone 3)

1. Press **F5**. Walk up to the red dummy and press **Q** to lock on.
2. **Left mouse button** = light attack. Click 3 times in a rhythm for the 3-hit chain.
3. **E** (or **Shift + left mouse**) = heavy attack (slow wind-up, big damage).
4. Combos: **light → heavy** = Rising Cut, **light → light → heavy** = Whirlwind.
   Press the next button just as the previous swing finishes.
5. Press **T** to change the dummy: *Stand still* → *Attack slowly* (one light attack every 1.5 s)
   → *Attack randomly* (lights, heavies, combos). Press T again to cycle back.
6. The text at the top shows both health values and the last hit. Both of you have infinite health
   here (health refills when it would reach 0).
7. Gamepad: **X / Square** light, **Y / Triangle** heavy, **View / Select** changes the dummy mode.

## E3. Try parry, block and dodge (Milestone 4)

1. Press **F5**, walk to the dummy, press **Q** to lock on.
2. Press **T** once → dummy mode **Attack slowly** (one light attack every 1.5 s).
3. **Right mouse button** = parry. Press it just before the dummy's sword reaches you
   (up to 0.2 s before). The big text in the middle tells you how you did:
   - **PERFECT  85 ms before impact** (gold) — sparks, clang, slow motion. Now press
     **left mouse** quickly: that is a **counter** (x1.5 damage).
   - **EARLY by 40 ms** (orange) — you pressed too soon and got hit.
   - **LATE … (blocked)** (blue) — you pressed just after the hit; it became a block.
   - **MISSED** (grey) — nothing to parry; costs 10 stamina and you are briefly stuck.
4. **Hold** right mouse = **block**: takes 40% damage, drains stamina, fills posture.
5. **Space** = **dodge** (backwards if you don't hold a direction). You are invincible at
   the start of the dodge. The katana's **Light → Light → Heavy** (Whirlwind) has a
   **red glowing blade**: it cannot be parried or blocked — dodge it.
6. Parry the dummy several times: its posture fills (30+ per parry) and at 100 it is
   **posture broken** (hunched over for 2.5 s). The finisher for that comes in Milestone 5.
7. Gamepad: **LB** parry / hold to block, **B / Circle** dodge.
8. **Sound:** you should hear a metal clang on a perfect parry. Make sure your PC volume is on.
   These are generated placeholder sounds (see `ASSETS_NEEDED.md`).

**Regenerate the placeholder sounds** (only if you deleted them):
```powershell
cd D:\ash
python tools/generate_placeholder_audio.py
godot --headless --path . --import
godot --headless --path . -s tools/build_audio_catalog.gd -- --force
```

## E4. Play a best-of-3 duel and do a finisher (Milestone 5)

1. Press **F5**. The game now opens on a simple menu (the real menu comes in Milestone 9).
2. Click **Duel vs AI - Easy / Normal / Hard**.
   - Both fighters bow (2 s, you can't move), "ROUND 1", then **FIGHT**.
   - You start locked on. The opponent is the AI (Milestone 6). It circles, probes, attacks in
     chains, guards, parries, dodges heavies, punishes your missed attacks and uses finishers.
   - Top corners: health (red) and posture (thin yellow, glows when nearly full).
     Small squares under them = rounds won. Bottom: your stamina.
3. Break the opponent's posture (perfect parries, or make them block a lot). When it breaks,
   **FINISH! [F]** appears. Walk within 3 m and press **F** (gamepad: **RB**).
   - A cinematic plays (about 2.5 s). It always does **50 damage**: it only wins the round
     if their health is 50 or less. Otherwise they get up and the fight goes on.
4. First to win **2 rounds** wins. The **VICTORY / DEFEAT** screen has **Rematch** and **Back to Menu**.
5. **Training** in the menu opens the old practice scene (dummy, T to change mode, parry readout).
   You can also do finishers there. To leave Training for now, close the window.

## E5. Check or tune the AI (Milestone 6)

Each difficulty is a file: `data/ai/ai_difficulty_easy.tres`, `_normal.tres`, `_hard.tres`.
Open one and change values in the Inspector (hover for explanations; see `DESIGN_TUNING.md`).

To measure a difficulty without playing (runs fast, no window), in PowerShell:
```powershell
cd D:\ash
godot --headless --path . --fixed-fps 60 -s tools/ai_defence_probe.gd -- level=1
```
(`level=0` Easy, `1` Normal, `2` Hard.) It prints how the AI defended against 15 minutes of scripted attacks.

To watch the AI fight itself and print round times and outcomes:
```powershell
godot --headless --path . --fixed-fps 60 -s tools/ai_sim.gd -- p1=hard p2=normal matches=3 seed=1
```

## E6. The sakura arena and Blender (Milestone 7)

The duel and Training now take place in the sakura courtyard (`scenes/arena/arena_sakura.tscn`).
- **F3** in a duel shows FPS, draw calls, triangles and the petal count (press again to hide).
- To see the whole arena in the editor: **FileSystem** → `scenes/arena/arena_sakura.tscn` → double-click,
  then press **F6** (Run Current Scene) — it shows the wide "overview" camera.

**Where things come from** (all placeholders made by code; real art can replace any piece):
- 3D models: Blender script `tools/blender/build_arena_props.py` → `assets/arena/models/*.glb`.
- Textures (blossoms, petals, mist, crest...): `tools/generate_arena_textures.gd` → `assets/arena/textures/`.
- Materials (editable colours): `assets/arena/materials/*.tres` (made by `tools/build_arena_materials.gd`).
- Positions of trees, pagoda, torii, lanterns, banners: `tools/make_arena_scene.py` (or move them in the editor).

**Rebuild the models after changing the Blender script** (Blender is at `D:\blender.exe`):
```powershell
cd D:\ash
D:\blender.exe --background --factory-startup --python tools/blender/build_arena_props.py -- assets/arena/models
```
Then open the Godot editor once (it re-imports the .glb files automatically).

**Rebuild the arena layout** after editing positions in `tools/make_arena_scene.py`:
```powershell
python tools/make_arena_scene.py
```
(Warning: this overwrites `arena_sakura.tscn`, so changes you made to that scene in the editor are lost.)

**Switch quality to test the phone look on PC:** Settings menu comes in Milestone 9. For now, in
`autoload/settings.gd` change `var quality: Quality = Quality.AUTO` to `Quality.LOW`, run, then change it back.

## E7. Weapons: katana, sword, spear (Milestone 8)

1. In the menu, click **Weapon: Katana** to cycle **Katana → Sword → Spear**. Then start a duel.
   The AI picks a random weapon each match.
2. In **Training**, press **G** to switch your weapon on the spot.
3. How they differ:
   - **Katana** — balanced. Light chain + Rising Cut (L-H) + unparryable Whirlwind (L-L-H).
   - **Sword** — slower (lights 0.85×) but hits harder (heavy 30, more posture damage). Tighter
     parry window (0.18 s). Unparryable mix-up: Earthsplitter (L-L-H).
   - **Spear** — longest reach (≈1.35×): thrusts that hit from about 3 m. Weak up close: inside 1.2 m
     its hits do only 60% damage. Widest parry window (0.22 s). Unparryable: Whirling Sweep (L-L-H).
4. Each weapon has 2 finishers of its own.

**Rebuild the weapon models** (after editing `tools/blender/build_weapons.py`):
```powershell
cd D:\ash
D:\blender.exe --background --factory-startup --python tools/blender/build_weapons.py -- assets/weapons/models
```
**Weapon numbers** (damage, timing, reach...) are in `data/weapons/katana.tres`, `sword.tres`, `spear.tres`
— edit them in the Inspector. (`python tools/make_weapon_data.py --force` rebuilds all three from the
script's tables and **overwrites** your Inspector edits — only use it if you want to start over.)

## E8. Menus, settings, customise, pause (Milestone 9)

1. **F5** opens the real main menu over the sakura arena (the camera slowly circles, petals fall).
   - **Play vs AI** → choose Easy / Normal / Hard.
   - **Training** — practice scene (T dummy mode, G weapon, parry readout).
   - **Local Multiplayer** — Host / Join over Wi-Fi or a hotspot (see E10).
   - **Customize**, **Settings**, **Quit**.
2. **Customize:** change name, body (A / B), fighting style (follows the body, or force Ronin / Kage),
   hair, robe and its colour, hat / oni mask, clan crest and its colour, weapon, handle and sheath colours.
   Drag on the fighter to turn it. **Save & Back** keeps it (file `user://profile.tres`, slot "AshProfile");
   **Cancel** throws the changes away. Your crest also appears on the arena banners.
3. **Settings:** graphics quality, frame-rate cap, petal density, volumes, camera shake, vibration,
   mouse sensitivity, invert camera. Saved when you press Back (`user://settings.cfg`).
   Graphics quality / petal density apply from the next match.
4. **Pause:** press **Esc** (gamepad **Start**) in a duel or Training → Resume / Settings / Back to Menu.
   (Esc no longer just frees the mouse; clicking the game window still grabs it again.)

**Where are the save files?** In Godot: **Project** menu → **Open User Data Folder**. Delete `profile.tres` to
get the default look back, or `settings.cfg` to reset settings.

**Change the menu look:** double-click `assets/ui/ash_theme.tres` (colours, button styles, font size).
To add a proper calligraphic font: put a `.ttf` in `assets/fonts/`, open the theme, set **Default Font**.

## E9. The samurai characters (made in Blender)

The fighters are real skinned characters built entirely by a Blender script (no downloads):
one skeleton, Body A / Body B, three robes, five hairstyles, the kasa and the oni mask, and
12 animation clips (idle stance, walk forward / back / left / right, run, dodge, hit, kneel,
death, bow, victory). In the game the arms hold the sword with IK, and sleeves, coat and
ponytail swing (spring bones).

**Look at them in Blender:**
1. Open Blender (`D:\blender.exe`).
2. **File** → **Open…** → `D:\ash\assets\characters\source\samurai.blend`.
3. Every part is in the scene at once (both bodies, all robes and hair overlap) — in the
   **Outliner** (top right) click the eye icons to hide parts.
4. To play a clip: click the skeleton **SamuraiRig**, switch the bottom area to **Dope Sheet** →
   **Action Editor**, pick a clip (idle, walk_f, death...) and press **Space**.
   (This file is only for looking / experimenting. The game uses `assets/characters/samurai.glb`.)

**Change the characters:** edit `tools/blender/build_character.py` (shapes, robes, hair) or
`tools/blender/anim_clips.py` (animations), then rebuild:
```powershell
cd D:\ash
D:\blender.exe --background --factory-startup --python tools/blender/build_character.py -- assets/characters
```
Then open the Godot editor. If the change doesn't show: close Godot, delete the files
`D:\ash\.godot\imported\samurai.glb-*`, open Godot again (it re-imports the model).

**Back to the old shape bodies** (for comparison): open `scenes/fighters/fighter.tscn`, click **Body**,
untick **Use Skinned Model** in the Inspector.

## E9b. Download the Quaternius animations (free, CC0) for smoother movement

Claude retargets these onto our samurai (in Blender), so walking, running, rolling, getting hit,
dying and celebrating look like real motion instead of code-made poses. The sword arms stay as they are.

1. In your browser open **quaternius.com/packs/universalanimationlibrary.html**.
2. Click the big **Download** button. It opens the **itch.io** page of the Universal Animation Library.
3. On itch.io click **Download Now**. A box asks for money: click
   **"No thanks, just take me to the downloads"** (the free part costs nothing).
4. Download the **free / Standard** file (a .zip). If several are listed, take the one that is **not**
   marked "Source" or "Pro" (those need Patreon).
5. Open the zip and **extract everything** into the folder `D:\ash\assets\characters\quaternius`
   (it already exists; keep the `.gdignore` file that is in it).
6. Tell Claude **"Quaternius animations done"**.

**Status (2026-12-05):** done — the free pack is in that folder and the character build uses it
automatically (idle, walk, run, hit, heavy hit and death come from it). If you ever delete the folder,
the build falls back to the code-made clips.

## E9c. Download real sound effects (free, CC0)

The game's sounds are made by code and sound artificial. These two free packs have real recordings
(licence CC0: free for any use, no credit needed).

1. In your browser open **kenney.nl/assets/impact-sounds**.
2. Click **Download**. A box asks for a donation: click **Continue without donating...** (it is free).
   A zip file downloads (kenney_impact-sounds.zip).
3. Open **kenney.nl/assets/rpg-audio** and do the same (kenney_rpg-audio.zip).
4. Unzip BOTH zips into the folder D:\ash\assets\audio\kenney (it already exists; keep the .gdignore file in it).
   You should then have two folders inside it, one per pack.
5. Tell Claude **sounds done**.

## E10. Local multiplayer (LAN) — Milestone 10

**How it works:** one player taps **Host**, the other taps **Join**. Both devices must be on the **same Wi-Fi**
or the **same phone hotspot**. No internet and no account are needed. The host is player 1, the joiner is player 2.

### Play it
1. On both devices: main menu → **Local Multiplayer**.
2. Device 1: press **Host**. It shows **"Your IP: 192.168.x.x"** and "Waiting for opponent…".
3. Device 2: press **Join**. After 1–2 seconds the host appears in the list → press it.
   If the list stays empty: type the IP shown on the host's screen into **"Or enter the host's IP address"** → **Join**.
4. When they connect, the host shows "… joined! Starting the duel…" and the duel starts on both devices.
5. **Rematch** on either device restarts the match. **Back to Menu** (or Esc → Back to Menu) leaves the game;
   the other player sees **"OPPONENT LEFT"** and goes back to the menu.
   (In LAN games Esc does **not** freeze the game — the other player keeps playing.)
6. Press **F3** in the duel to see the **ping**.

### Test it on ONE PC (two game windows)
1. Open the project in Godot.
2. Top menu **Debug** → **Customize Run Instances…**
3. Tick **Enable Multiple Instances**, set the number to **2** → **OK**.
4. Press **F5**. Two game windows open.
5. Window 1: Local Multiplayer → **Host**. Window 2: Local Multiplayer → **Join** → pick the game in the list
   (or type **127.0.0.1** and press **Join**).
6. When finished, set the number back to **1** in the same dialog.

Automatic version (Claude uses this; you can too). In **Git Bash** inside `D:\ash`:
`GODOT=/d/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe sh tools/run_lan_test.sh 90`
It starts a hidden host and a hidden client that fight a scripted duel and prints `PASS` / `FAIL` lines.

### Two PCs, or a PC and a phone
1. Connect both to the **same Wi-Fi** (or the PC to the phone's hotspot).
2. On Windows, make the network **Private**: **Start** → **Settings** → **Network & internet** → **Wi-Fi** →
   click your network's name (**… properties**) → **Network profile type** → **Private network**.
3. **Allow Godot / Ash through Windows Firewall** (otherwise the other device can't find or join the PC):
   - The first time you press **Host**, Windows may show **"Windows Security Alert"**. Tick **Private networks**
     → **Allow access**. Done.
   - If you missed it: **Start** → type **Windows Defender Firewall** → open it → left side **Advanced settings** →
     **Inbound Rules** → right side **New Rule…** → **Port** → **Next** → **UDP**, **Specific local ports:**
     `7777, 7778` → **Next** → **Allow the connection** → **Next** → tick only **Private** → **Next** →
     Name: `Ash LAN` → **Finish**.
4. Host on one device, Join on the other (as above).

### Two phones on a hotspot
1. Phone A: **Settings** → **Network & internet** (or **Connections**) → **Hotspot & tethering** → turn on
   **Wi-Fi hotspot**. Note its name and password.
2. Phone B: connect to Phone A's hotspot in its Wi-Fi settings.
3. Open Ash on both → Local Multiplayer. One taps **Host**, the other **Join**.
4. **Phones often block the "find games" broadcast.** If the list stays empty, type the IP that the host shows.
   (When phone A is the hotspot *and* the host, its IP is often `192.168.43.1`, but always use the one on screen.)
5. Mobile data is not used; the hotspot works even without a SIM data plan.

### Android permissions
Already set in the Android export preset (**Project** → **Export…** → **Android** → **Permissions**):
**Internet**, **Access Network State**, **Access Wifi State**, **Change Wifi Multicast State**.
Don't untick **Internet**: without it the game can't host or join on a phone.

**Honest limit:** Android may drop broadcast packets unless the app holds a "multicast lock", which Godot does not do
by itself. So the **auto list may stay empty on phones** — Join by IP always works. Not tested on a real phone yet.

## E11. Phones: touch controls, quality, and making the Android APK (Milestone 11)

### Touch controls (how to play on a phone)
- **Left thumb:** touch anywhere on the left side — a stick appears under your thumb. Slide to move.
- **Right thumb:** **PARRY** (big; tap = parry, hold = block), **ATTACK** (tap = light, hold = heavy),
  **DODGE**, small **LOCK**, and a red **FINISH** that only appears when you can finish.
- **Drag on empty space on the right** to turn the camera (when not locked on).
- **II** at the top = pause. The phone's **Back** button also pauses / goes back.
- **Three-finger tap** = performance numbers (FPS, draw calls, ping).
- In Training, the **Dummy mode** and **Weapon** buttons replace the T and G keys.

**Try them on your PC:** Settings → **Touch controls** → **On**. The mouse then acts as a finger
(left-click on the left side = stick, click the buttons). Set it back to **Auto (phones)** afterwards.

**Change size / see-through / positions:** Settings → **Touch button size**, **Touch button opacity**,
**Touch camera speed**, and **Edit touch layout** (drag each button where you like → **Done**; **Reset** = default).

### Quality settings
- **Graphics quality → Auto:** the first time the menu opens, the game measures your device for about 4 seconds
  and picks Low / Medium / High (phones always get Low). Choose Auto again to measure again.
- **Battery saver:** Low quality + 30 FPS.
- **3D resolution:** draws the 3D world at fewer pixels (menus stay sharp). Phones start at 75 %.
- **Frame rate cap:** phones start at 30 FPS; 60 is possible on strong phones.

### Install the tools for exporting (one time, about 3–4 GB of downloads)
You need three things. Claude cannot install them for you.

**1. Godot export templates**
1. Open the project in Godot.
2. Top menu **Editor** → **Manage Export Templates…**
3. Click **Download and Install** (pick the first mirror). Wait until it says **Installed**. Close the window.

**2. Java (JDK 17)**
1. In your browser open **adoptium.net** → **Other platforms and versions** (or "Temurin 17").
2. Choose **Operating system: Windows**, **Architecture: x64**, **Package type: JDK**, **Version: 17 - LTS**.
3. Download the **.msi** and install it with the default options.
   It installs to a folder like `C:\Program Files\Eclipse Adoptium\jdk-17.0.x.x-hotspot`.

**3. Android SDK (through Android Studio)**
1. Download **Android Studio** from **developer.android.com/studio** and install it (default options).
2. Open Android Studio. On the welcome screen click **More Actions** → **SDK Manager**.
3. Tab **SDK Platforms**: tick the newest **Android** version (API 35 or newer).
4. Tab **SDK Tools**: tick **Android SDK Build-Tools**, **Android SDK Platform-Tools** and
   **Android SDK Command-line Tools (latest)** → **Apply** → **OK**. Wait for the downloads.
5. At the top of the SDK Manager window, copy the **Android SDK Location**
   (usually `C:\Users\<your name>\AppData\Local\Android\Sdk`).

**4. Tell Godot where they are**
1. In Godot: **Editor** → **Editor Settings…** → in the left list scroll to **Export** → **Android**.
2. **Java SDK Path:** click the folder icon → choose the `jdk-17…` folder from step 2.
3. **Android SDK Path:** click the folder icon → choose the SDK folder from step 3.5.
4. Close the window and **restart Godot** (Godot then creates a debug key for signing by itself).

### Export
- **Windows:** **Project** → **Export…** → select **Windows Desktop** → **Export Project…** →
  it suggests `build/windows/Ash.exe` → untick **Export With Debug** → **Save**.
  Run `build\windows\Ash.exe` to test.
- **Android (test build):** **Project** → **Export…** → select **Android**. If there is red text at the bottom,
  read it (it says what's missing). Click **Export Project…** → `build/ash.apk` → keep **Export With Debug**
  ticked → **Save**.
- Or tell Claude **"Android tools installed"** — Claude runs both exports from the command line and checks them.

### Put the APK on your phone
1. Copy `build\ash.apk` to the phone (USB cable, Google Drive, or send it to yourself).
2. On the phone, open the file. Android asks to **allow installing unknown apps** for that app
   (Files / Drive) → **Settings** → turn on **Allow from this source** → back → **Install**.
3. Open **Ash**. It starts in landscape.

**What to check on the phone** (and tell Claude): Is it smooth? (three-finger tap shows FPS; the goal is 30.)
Are the buttons comfortable? Does parry feel on time? Does Local Multiplayer find the other device
(if not, does Join by IP work)?

## E12. Skills: "Way of the Blade"

1. Main menu → **Skills**.
2. Win duels against the AI to earn **skill points**: Easy +1, Normal +2, Hard +3 (shown on the victory screen).
3. Click a skill to read it, then **Learn**. A skill needs the one above it first.
4. The new moves:
   - **Wind Step:** dodge, then press **Light attack** during the dodge → dash slash.
     (Phone: tap DODGE, then tap ATTACK quickly.)
   - **Crescent Finale:** Light, Light, Light, then **Heavy** right after the third hit → spinning finisher.
     (Phone: tap, tap, tap, then hold ATTACK.)
   - **Riposte:** after a **perfect parry**, press **Heavy** within about a second → heavy counter.
5. Boosts (Deep Breath, Still Mind, Patient Blade) only work against the AI and in Training.
   In LAN duels both players always have all three moves and no boosts.

**Start over:** delete `progress.tres` in the user data folder (**Project** → **Open User Data Folder** in Godot).
**Give yourself points for testing:** open `progress.tres` there with Godot and change **Points**.


## E13. Sound and music (Milestone 12)

**What you should hear:** calm koto music + soft wind in the menu; in a duel a different calm track, which gets a
drum heartbeat when someone is below 30 % health; a temple bell now and then; footsteps on stone; a click on every
button; a petal rustle on dodges and perfect parries. All of these are **placeholders made by code**
(`tools/generate_placeholder_audio.py`) — they sound synthetic.

**Change loudness:** Settings → Master / Music / SFX volume.

**Use real sounds instead (no code):**
1. Copy the new `.wav` or `.ogg` file into `assets/audio/` (any sub-folder).
2. For music or the wind (they must loop): click the file in the **FileSystem** panel → **Import** tab (top left,
   next to Scene) → **Loop Mode: Forward** (for `.ogg`: tick **Loop**) → **Reimport**.
3. Double-click `data/audio/audio_catalog.tres` → in the Inspector open **Cues** → open the one you want
   (the **Category** field says which) → drag your file onto **Stream**.
   For sounds with variations (parry, footsteps) the Stream is an *AudioStreamRandomizer*: open it and drag your
   files into its **Streams** list instead.
4. Save (**Ctrl + S**) and press **F5**.

## E14. The finished build (Milestone 12)

**Play the release on Windows:** double-click `D:\ash\build\windows\Ash.exe` (one file, about 120 MB; copy it
anywhere, no install needed). To make it again: **Project → Export… → Windows Desktop → Export Project…**, or ask
Claude to export.

**Android APK:** `D:\ash\build\ash.apk` (about 38 MB, version 1.0, for 64-bit phones, Android 7 or newer).
Put it on your phone as in **E11 → "Put the APK on your phone"**. To make it again after changes:
**Project → Export… → Android → Export Project…** (keep **Export With Debug** ticked), or ask Claude.
(All Android tools are installed now: JDK 17, SDK command-line tools, Platform-Tools, Build-Tools 37.0.0,
Android platform 36, Godot export templates, debug key.)

**The release tag:** Git has a tag `v1.0` on the finished version. To go back to it later:
`git checkout v1.0` (and `git checkout main` to come back).

## E15. Logo, icons and start screen

All made by code: `tools/make_branding.gd`. To change colours or text, edit the colours at the top of that file
(or the words in `_title`), then run it **with a window** (not headless) from PowerShell in `D:\ash`:

1. ```
   godot --path . -s tools/make_branding.gd
   ```
2. It saves `icon.png`, `assets/ui/branding/splash.png` and the Android icons. Export again (E14) so the
   builds pick them up.

## F. Change how movement or the camera feels (Milestone 2)

1. In the **FileSystem** panel (bottom left), open `data` → `combat`.
2. Double-click `combat_tuning.tres` (movement, lock-on, health, attack feel), or
   `data/weapons/katana.tres` (each attack's timing, damage, combo links, parry window), or
   `camera_tuning.tres` (camera distance, height, angle, lock-on framing).
3. Change numbers in the **Inspector** (right side). Hover a value to read what it does.
4. Press **Ctrl+S** to save, then **F5** to try it.
   See `docs/DESIGN_TUNING.md` for what each number does.

## G. Git basics (Milestone 1)

The project is a Git repository (branch `main`). Claude commits after each milestone.
To see the history: open PowerShell in `D:\ash` and run `git log --oneline`.
Nothing is pushed to the internet. If you later want a GitHub backup, ask Claude for the steps.
