# Rogue Lineage macros

AutoHotkey scripts for Rogue Lineage (Roblox): keybinds and macros, an auto clicker, a mana bar overlay, mana runs, and cooldown numbers over your hotbar.

## Setup

### 1. Install AutoHotkey v1.1

Download it from https://www.autohotkey.com and pick **v1.1** (the older version), not v2. These scripts are written for v1.1 and won't run on v2.

### 2. Get the files

No GitHub account or Git needed.

1. On the repo page (https://github.com/d6ze/rogue-lineage-macro), click the green **Code** button, then **Download ZIP**.
2. Unzip it somewhere you'll keep it, for example your Desktop. Keep all the files together in one folder.

**Updating:** open Keybinds and press **Update** (bottom right). It checks GitHub, downloads the new version, replaces the scripts and restarts. Your settings (`Keybinds.ini`, `Clicker.ini`, `ManaOverlay.ini`: profiles, calibration, everything) are never touched.

**If you use Git** (you make changes to the scripts): clone it instead, and update with `git pull`, not the Update button.

```
cd %USERPROFILE%\Desktop
git clone https://github.com/d6ze/rogue-lineage-macro.git "Roblox Macros"
```

### 3. Run it

Double-click **Keybinds.ahk**. It also starts the Clicker, the Mana Overlay and the screen reader (`ScreenWatch.ahk`) for you, depending on the options on the Settings tab. A window opens:

- **Profile:** pick or make a setup. One per character works well.
- **Hotbar tab:** type what's in each hotbar slot. Cooldowns fill in by themselves for known moves; change any number if it's wrong.
  - **Pause the Clicker while one of these is equipped:** starts with every spell. The **All spells** button refills it.
  - **Spells you snap:** right-clicking these starts the shared snap cooldown. Starts with Gate, Snarvindur, Gelidus.
- **Keybinds tab:** a key and the move it should use.
- **Macros tab:** **+ New** adds a macro (as many as you want), click one in the list to edit it, **Delete** removes it. Each has a key and a list of steps: move names, `wait 200`, `click 10`, `spam 100`, `clicker on`, a key to tap (`f`, `space`), `hold f 300`, `f down` / `f up`.
- **Settings tab:** what to start, the mana runs, dash and perfect block keys, screen detection, cooldown numbers, Verto.

Click **Save & apply** after changes.

Closing the window keeps everything running. Double-click the green **H** in the tray to reopen it, or right-click it and choose **Exit** to stop everything.

### 4. Screen setup (only if your window isn't 1920x1080 maximized)

The screen detection comes set up for Roblox maximized on a 1920x1080 monitor. If your window is a different size, the Settings tab will say so:

1. On the Settings tab, click **Calibrate screen...**
2. In Roblox, open your inventory and put the mouse on the hotbar, below the move names.
3. Press **F8**.

Do it again whenever your Roblox window size changes. If you keep Verto or Gate in your inventory, also click **Set Verto's inventory spot...** or **Set Gate's inventory spot...**, put the mouse on that item's card, and press **F8**. These spots are saved per profile (each character's inventory is different); redo them if the card moves.

## In Roblox

- **Chat:** `/` or `[` pauses all keybinds and macros. `]`, Enter or Esc turns them back on.
- **Clicker:**
  - Press the toggle key (default: the forward side mouse button), then **hold** left click to click.
  - It pauses by itself while your inventory is open. While a no-clicker move is equipped, it stops *before* the game switches to that move, so you don't misfire.
  - Change its key and speed in the Clicker window. If screen detection is off, `` ` `` (backtick) pauses it instead.
  - **Combo:** doing `Grapple > (Snarvindur) > Owl Slash > Shadowrush` (each move within 3 s of the last; the one in brackets is optional) turns the Clicker on at Owl Slash if it's off, and back off 1.5 s after Shadowrush. Grappling by itself does nothing. It's per profile: change the moves or turn it off at the bottom of the Macros tab. If you switch the Clicker yourself, it's left alone.
- **Cooldown numbers:** a countdown over a hotbar slot after you use its move. It guesses from your clicks, so a failed cast still counts.
  - Left-click = use, right-click = snap (spells in your snap list; snaps share one cooldown).
  - A normal Snarvindur cast puts all snaps on 4.5 s.
  - **Verto** (right-click): 21.5 s cooldown, and it resets your other moves except Grapple. Turn it off on the Settings tab.
    If Verto is in your inventory: left-click its card to take it out, close the inventory, then right-click to use it.
  - **Gate** in your inventory works the same way: take it out, then right-click (or R) to snap it (it's in the default snap list).
  - **R** counts the same as a right-click everywhere (snaps, Verto).
  - **Perfect block:** every press of F starts a 3 s countdown, shown left of the hotbar. You can change the key and time, or turn it off, on the Settings tab.
- **Mana runs** (each can be turned off on the Settings tab):
  - **Backwards:** double-tap S and keep holding it.
  - **Sideways:** double-tap A or D and keep holding it.
  - **Keep sprinting:** sprint with W W, hold A/D (sideways) or S (backwards), then let go of W.
  - **Switching direction during a run:** hold W (forward), S (backwards), or only A/D (sideways).
  - **Dashing during a run** goes the way you're holding. Set your dash key on the Settings tab (default Q).
  - **Block Run:** while sprinting (W W) or in a mana run, your block key (the perfect block key, default F) blocks without losing the run.
  - **Cast Run:** while sprinting or in a mana run, left-clicking with a spell in hand casts it without losing the run.
  - Cast Run works exactly like the Rogue Lineage Assist Tool's: any click with a spell while you hold W (or a run is on), however long you've been sprinting. For 1.5 s after a Cast Run, another click on the same spell is dropped (`castRunLock` in Keybinds.ini).
- **Mana Overlay:** Ctrl+Alt+M to move or resize it over your mana bar, then Ctrl+Alt+M again to save. Ctrl+Alt+O opens the opacity slider.

## If something goes wrong

Press **F9** right after it happens. Keybinds saves its last 500 actions to `Keybinds_log.txt` in this folder. Send that file to whoever is helping you.

## Files

| File | What it is |
|---|---|
| `Keybinds.ahk` | Start this one. Keybinds, macros, mana runs, settings window |
| `Clicker.ahk` | The auto clicker (started by Keybinds) |
| `ScreenWatch.ahk` | Reads the screen: inventory open, equipped slot, cooldown numbers (started by Keybinds) |
| `CooldownData.ahk` | Built-in cooldowns for every move, and the spell list |
| `Mana Overlay\` | The mana bar overlay (started by Keybinds) |
| `*.ini` | Your personal settings, made on first run (not shared) |
