ROBLOX MACROS - how to set up

1. Install AutoHotkey version 1 (NOT version 2): https://www.autohotkey.com
   (on the download page pick "v1.1", the older version).
2. Unzip this whole folder somewhere (e.g. your Desktop). Keep the files together.
3. Double-click Keybinds.ahk. A window opens:
   - Profile: pick or make a setup (one per character works well).
   - Hotbar tab: type what's in each of your hotbar slots.
   - Keybinds tab: pick a key and the move it should use.
   - Macros tab: a key and a list of steps (move names, wait 200, click 10, clicker on).
   - Settings tab: also start the Clicker and the Mana Overlay.
   Click "Save & apply" after changes.
4. Closing the window keeps it running (green H in the tray). Double-click the tray icon to reopen it.
   Right-click the tray icon > Exit to stop everything.

In Roblox:
- / or [ pauses all keys (for chat). ] Enter or Esc turns them back on.
- Clicker: toggle key (default: forward side mouse button), then HOLD left click to click.
  ` (backtick) pauses it. Change the key/speed in the Clicker window.
  It pauses by itself while your inventory is open (Keybinds reads the screen; Settings tab >
  Screen detection). If your Roblox window size changes, click Calibrate on the Settings tab.
  (ScreenWatch.ahk does the screen reading; Keybinds starts and closes it.)
- Cooldown numbers: a countdown shows over a hotbar slot after you use its move (left-click; right-click = snap
  for the spells in your snap list). Cooldowns fill in by themselves for every known move (CooldownData.ahk);
  change any box on the Hotbar tab. It guesses from your clicks.
- Backwards mana run: double-tap S and keep holding it (turn it off on the Settings tab).
  Sideways mana run: double-tap A or D and keep holding it (also on the Settings tab).
  Keep sprinting: sprint with W W, hold A/D (sideways) or S (backwards), let go of W.
  During any run, switch direction by holding W (forward), S (backwards) or only A/D (sideways).
  Dashing during a run goes the way you're holding; set your dash key on the Settings tab (default Q).
- Mana Overlay: Ctrl+Alt+M to move/resize it over your mana bar, Ctrl+Alt+M again to save.
  Ctrl+Alt+O for the opacity slider.
