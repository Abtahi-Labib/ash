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
6. Go to that folder in File Explorer. Right-click `Godot_v4.7.2-stable_win64_console.exe` → **Copy**, then right-click empty space → **Paste**. Rename the copy to `godot.exe`.
   (The *console* version prints errors into the terminal, which is what we want.)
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

## E. Git basics (Milestone 1)

The project is a Git repository (branch `main`). Claude commits after each milestone.
To see the history: open PowerShell in `D:\ash` and run `git log --oneline`.
Nothing is pushed to the internet. If you later want a GitHub backup, ask Claude for the steps.
