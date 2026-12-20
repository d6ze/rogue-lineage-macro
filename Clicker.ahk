; ===== Clicker (replacement for 7Clicker) =====
; Toggle key (forward side mouse button by default, changeable in the window) = turn the clicker on/off (only inside Roblox).
; While it's ON, it only clicks while you HOLD left click (like 7Clicker).
; Only clicks while Roblox is the active window.
; ` (backtick) = pause/unpause while it's ON (e.g. while your inventory is open).
; Settings window shows ON/OFF/PAUSED; a small overlay appears on top of Roblox while it's ON.
#NoEnv
#SingleInstance Force
#MaxHotkeysPerInterval 9999
SendMode Input
; (Our clicks stay invisible to hotkeys - including our own "~LButton Up", which would think you let go. ScreenWatch
;  learns about clicking from a message instead: see TellWatch.)
SetBatchLines -1
SetMouseDelay, -1

; ----- Settings: change them in the window; they're saved in Clicker.ini next to this script -----
; (the numbers below are only the defaults used the first time)
iniFile := A_ScriptDir "\Clicker.ini"
IniRead, cps,        %iniFile%, Settings, cps, 60         ; clicks per second (at most maxCps)
IniRead, debounceMs, %iniFile%, Settings, debounceMs, 150 ; ignore a second toggle press within this many ms
IniRead, beep,       %iniFile%, Settings, beep, 1         ; short beep on toggle: high = on, low = off
IniRead, beepVol,    %iniFile%, Settings, beepVolume, 50  ; beep volume 0-100
IniRead, overlay,    %iniFile%, Settings, overlay, 1      ; show the overlay on top of Roblox
IniRead, cursorPause, %iniFile%, Settings, cursorPause, 1 ; pause while the mouse cursor is visible (menus / inventory)
IniRead, toggleKey,  %iniFile%, Settings, toggleKey, XButton2
; -------------------------------------------------------------------------------------------------

; Roblox only reads input once per frame, so clicks faster than its frame rate do nothing but
; pile up in its input queue (and fire the game's click code over and over): that's what made
; the client lag at 200 CPS. Capped at 60 (one click per frame at 60 FPS).
maxCps := 60
if (cps > maxCps)
    cps := maxCps
if (cps < 1)
    cps := 1

clicking := false   ; = clicker is ON (armed)
moving := false     ; = overlay is being moved
paused := false     ; = paused with ` (only used when cursor pausing is off)
curVis := false     ; = paused because the mouse cursor is visible in Roblox (inventory / a menu is open)
running := false    ; = the clicking loop is currently going
startHeld := false  ; = the loop was started by StartIfHeld (not by a press), so re-check the button once raw input is on
invOpen := false    ; = your inventory is open (Keybinds reads it off the screen)
invDetect := false  ; = Keybinds' screen detection is on (then the backtick does nothing: it could get out of sync)
suppressed := false ; = paused because a "no clicker" move is equipped (Keybinds tells us)
IniRead, ovX, %iniFile%, Overlay, x, 20
IniRead, ovY, %iniFile%, Overlay, y, 20
holding := false    ; = you are physically holding left click (from AutoHotkey's mouse hook)
pausedHold := false ; = got paused while you held the button: raw input stays on to know when you let go
physDown := false   ; = you are physically holding left click (from Windows raw input, a second independent check)
kbHold := false     ; = Keybinds says you're holding left click (its Cast Run / click block keeps the click from this script)
lastToggle := 0

; Second, independent way to see your REAL left button: Windows raw input.
; It reports the physical mouse (the script's own clicks have no device, so they're ignored),
; and unlike a hook, Windows never silently switches it off.
; It's only switched on WHILE clicking (it reports every mouse movement, so leaving it on all the time is wasteful).
OnMessage(0x00FF, "OnRawInput")              ; WM_INPUT

; ----- Settings window -----
Gui, Main:New, +MinimizeBox, Clicker
Gui, Main:Font, s10, Segoe UI
Gui, Main:Margin, 14, 12
Gui, Main:Font, s20 bold
Gui, Main:Add, Text, vStatusText w220 Center cC0392B, OFF
Gui, Main:Font, s9 norm
Gui, Main:Add, Text, vKeyText w220 Center c666666, % "Toggle: " KeyName(toggleKey) " | hold left click to click"
Gui, Main:Font, s10
Gui, Main:Add, Text, xm y+14 w110, Clicks per second
Gui, Main:Add, Edit, x+0 yp-3 w60 Number vcps gApplySettings, %cps%
Gui, Main:Add, UpDown, Range1-%maxCps%, %cps%
Gui, Main:Add, Text, xm y+10 w110, Debounce (ms)
Gui, Main:Add, Edit, x+0 yp-3 w60 Number vdebounceMs gApplySettings, %debounceMs%
Gui, Main:Add, UpDown, Range0-1000, %debounceMs%
Gui, Main:Add, Checkbox, xm y+12 vbeep gApplySettings Checked%beep%, Beep on toggle
Gui, Main:Add, Text, xm+18 y+8, Volume
Gui, Main:Add, Slider, x+6 yp-4 w150 Range0-100 TickInterval25 ToolTip vbeepVol gBeepVolChanged, %beepVol%
Gui, Main:Add, Checkbox, xm y+6 voverlay gApplySettings Checked%overlay%, Show overlay on top of Roblox
Gui, Main:Add, Checkbox, xm y+6 vcursorPause gApplySettings Checked%cursorPause%, Pause while the mouse cursor is visible`n(inventory / menus; needs shift lock)
Gui, Main:Add, Button, xm y+12 w220 vKeyBtn gCaptureKey, Change toggle key
Gui, Main:Add, Button, xm y+6 w220 vMoveBtn gMoveOverlay, Move overlay
Gui, Main:Show, AutoSize
MakeBeeps()

; ----- Overlay (click-through, never steals focus from Roblox) -----
CreateOverlay()
OnMessage(0x201, "OvDrag")   ; left-click on the overlay while moving = drag it
OnMessage(0x5555, "RemoteOn")  ; RogueKeyboard's z sends this to turn the clicker on
OnMessage(0x5557, "RemoteInv")       ; Keybinds' screen detection: 1 = inventory open, 0 = closed, 2 = detection off
OnMessage(0x5566, "ComboMsg")         ; Keybinds' combo: 1 = turn on if off (answers 1 if it did), 0 = turn back off
OnMessage(0x5565, "KeybindsHeld")     ; Keybinds: 1 = you're holding left click (it took the click), 0 = you let go
OnMessage(0x5556, "RemoteSuppress")  ; Keybinds: 1 = a "no clicker" move is equipped, 0 = switched to something else
SetTimer, CursorCheck, 30          ; watch whether the mouse cursor is showing (inventory / menus open)
SetTimer, KeepOnTop, 5000          ; re-apply always-on-top every 5 seconds (Windows sometimes drops it)

; Turn on the saved toggle key (only works while Roblox is the active window)
Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
Hotkey, %toggleKey%, ToggleKey, On
Hotkey, IfWinActive
return

; ----- "Change toggle key" button: waits for the next key or mouse button you press -----
CaptureKey:
GuiControl, Main:, KeyBtn, Press a key or mouse button... (Esc = cancel)
newKey := ""
ih := InputHook("T10")              ; give up after 10 seconds
ih.KeyOpt("{All}", "E")             ; any keyboard key ends it
ih.Start()
while (ih.InProgress) {
    for i, btn in ["XButton1", "XButton2", "MButton"] {   ; mouse buttons (left/right click not allowed)
        if GetKeyState(btn, "P") {
            newKey := btn
            ih.Stop()
            KeyWait, %btn%
            break
        }
    }
    Sleep, 10
}
if (newKey = "")
    newKey := ih.EndKey
if (newKey != "" && newKey != "Escape" && newKey != toggleKey) {
    Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
    Hotkey, %toggleKey%, Off
    Hotkey, %newKey%, ToggleKey, On
    Hotkey, IfWinActive
    toggleKey := newKey
    IniWrite, %toggleKey%, %iniFile%, Settings, toggleKey
    GuiControl, Main:, KeyText, % "Toggle: " KeyName(toggleKey) " | hold left click to click"
}
GuiControl, Main:, KeyBtn, Change toggle key
return

MoveOverlay:
if (!moving) {
    moving := true
    if !DllCall("IsWindowVisible", "Ptr", OvHwnd)
        CreateOverlay()                              ; fresh box (same as restarting the script)
    Gui, Ov:-E0x20                                   ; stop being click-through so it can be dragged
    Gui, Ov:Show, x%ovX% y%ovY% NoActivate
    GuiControl, Main:, MoveBtn, Done (drag the green box first)
} else {
    moving := false
    WinGetPos, ovX, ovY,,, ahk_id %OvHwnd%
    IniWrite, %ovX%, %iniFile%, Overlay, x
    IniWrite, %ovY%, %iniFile%, Overlay, y
    Gui, Ov:+E0x20                                   ; click-through again
    if (!clicking || !overlay)
        Gui, Ov:Hide
    GuiControl, Main:, MoveBtn, Move overlay
}
return

MainGuiClose:
ExitApp

KeepOnTop:
if ((clicking && !paused && !curVis && !suppressed && overlay) || moving)
    DllCall("SetWindowPos", "Ptr", OvHwnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)  ; topmost, no move/size/activate
return

; Every 30 ms: is the mouse cursor showing in Roblox? With shift lock it's hidden while you fight and shows up when your
; inventory or a menu opens, so the clicker pauses then (and resumes by itself when the cursor hides again).
CursorCheck:
v := (WinActive("ahk_exe RobloxPlayerBeta.exe") && (invOpen || (cursorPause && !invDetect && CursorShowing()))) ? true : false
if (v != curVis) {
    Log(v ? "PAUSE: " (invOpen ? "inventory open" : "mouse cursor visible") : "un-pause (cursor / inventory)")
    curVis := v
    UpdateDisplay()
    if (!curVis)
        StartIfHeld()
}
return

ApplySettings:
Gui, Main:Submit, NoHide
if (cps < 1)
    cps := 1
if (cps > maxCps) {
    cps := maxCps
    GuiControl, Main:, cps, %cps%
}
IniWrite, %cps%, %iniFile%, Settings, cps
IniWrite, %debounceMs%, %iniFile%, Settings, debounceMs
IniWrite, %beep%, %iniFile%, Settings, beep
IniWrite, %beepVol%, %iniFile%, Settings, beepVolume
IniWrite, %overlay%, %iniFile%, Settings, overlay
IniWrite, %cursorPause%, %iniFile%, Settings, cursorPause
UpdateDisplay()
return

; Volume slider moved: rebuild the beep sounds at the new volume and play a preview
BeepVolChanged:
Gui, Main:Submit, NoHide
IniWrite, %beepVol%, %iniFile%, Settings, beepVolume
MakeBeeps()
PlayBeep(true)
return

; (No "#If <expression>" mouse hotkeys in this script: Windows would wait on this script for every click, including
;  the ones it sends itself, and freeze all input for a second at a time. The Snarvindur click block is in Keybinds.)
#IfWinActive, ahk_exe RobloxPlayerBeta.exe
; Backtick: pause/unpause (still opens/closes your inventory in Roblox)
*~`::
if (!clicking || invDetect || cursorPause)   ; with cursor pausing on, the visible cursor already pauses it (no flip-flop to get out of sync)
    return
paused := !paused
UpdateDisplay()
if (!paused)
    StartIfHeld()
return

ToggleKey:                     ; runs when you press your toggle key (set with "Change toggle key")
if (A_TickCount - lastToggle < debounceMs)
    return                     ; bounce from a worn button: ignore it
lastToggle := A_TickCount
comboOwned := false            ; you switched it yourself: the combo won't switch it back off
SetClicking(!clicking)
return

; Holding left click: spam-click only while the clicker is ON and the button is physically held
~LButton::
holding := true
pressT := A_TickCount
startHeld := false                              ; a real press: the hook just saw it, no extra check needed
Gosub, RunClicks
return

; The clicking loop. Starts when you press left click, or when the clicker turns on / resumes while you're already holding it.
RunClicks:
if (!clicking || paused || curVis || invOpen || suppressed || running) {
    Log("left click: NOT clicking (" (!clicking ? "clicker off" : paused ? "paused with backtick" : curVis ? (invOpen ? "inventory open" : "mouse cursor visible") : invOpen ? "inventory open" : suppressed ? "no-clicker move equipped" : "already clicking") ")")
    return
}
Log("clicking START" (startHeld ? " (you were already holding)" : ""))
TellWatch(1)
running := true
physDown := true                                ; you're holding it right now (the hook saw it, or StartIfHeld checked)
RawMouse(true)                                  ; from now on raw input reports when you let go
if (startHeld && !LButtonDown() && !pausedHold && !kbHold)  ; started by StartIfHeld but you let go before raw input was on
    physDown := false
pausedHold := false
startHeld := false
interval := 1000 / cps
next := Now()
DllCall("Winmm.dll\timeBeginPeriod", "UInt", 1)    ; precise 1ms sleeps, only while clicking
; Keep clicking only while EVERY check agrees you're still holding the button: if any one sees you let go, it stops
; (Not AutoHotkey's own "released" flag: it sometimes gets a release you didn't make, which stopped the clicking
;  after one click while you were still holding. Raw input + the physical state only count your real mouse button.)
while (clicking && !paused && !curVis && !invOpen && !suppressed && physDown && HeldP() && WinActive("ahk_exe RobloxPlayerBeta.exe") && !(cursorPause && !invDetect && CursorShowing()))
{
    Click
    next += interval
    wait := Round(next - Now())
    Sleep, % (wait > 0 ? wait : 0)                 ; AutoHotkey's own Sleep keeps the mouse/keyboard responsive (no busy-waiting)
    if (Now() - next > 50)                         ; fell way behind (e.g. lag spike): don't burst-catch-up
        next := Now()
}
DllCall("Winmm.dll\timeEndPeriod", "UInt", 1)
Log("clicking STOP: " (!clicking ? "clicker off" : paused ? "backtick pause" : curVis ? "mouse cursor visible / inventory" : invOpen ? "inventory open" : suppressed ? "no-clicker move" : !physDown ? "you let go (raw input)" : !HeldP() ? "you let go (physical state)" : !WinActive("ahk_exe RobloxPlayerBeta.exe") ? "Roblox not active" : "cursor visible"))
; Paused (Snarvindur / a spell equipped, inventory, ...) while you still hold the button? Keep raw input on so we
; keep knowing when you really let go: Windows' own button state says "up" now (our last click let go of it),
; so on resume that's the only way to tell you're still holding.
pausedHold := physDown && (holding || kbHold) && HeldP() && clicking
    && (paused || curVis || invOpen || suppressed) && WinActive("ahk_exe RobloxPlayerBeta.exe")
TellWatch(0)
if (!pausedHold)
    RawMouse(false)
else
    Log("  still holding while paused: watching the button to resume")
running := false
if (clicking && !WinActive("ahk_exe RobloxPlayerBeta.exe"))
    SetClicking(false)         ; left Roblox: switch off and update the display
return

~LButton Up::
holding := false
kbHold := false                                 ; the release reached this script: you let go
if (clicking && GetKeyState("LButton", "P"))
    Log("!! a button RELEASE arrived but you're still holding it (fake release) - this would stop the clicking")
else if (clicking)
    Log("you let go after " (A_TickCount - pressT) " ms")
return
#IfWinActive

SetClicking(on) {
    global clicking, beep, paused
    Log("clicker " (on ? "ON" : "OFF"))
    clicking := on
    paused := false            ; turning on/off always clears the pause
    UpdateDisplay()
    if (beep)
        PlayBeep(on)
    if (on)
        StartIfHeld()
}

UpdateDisplay() {
    global clicking, paused, curVis, suppressed, overlay, ovX, ovY, moving, OvHwnd
    if (clicking && (paused || curVis || suppressed)) {
        GuiControl, Main:+cD68910, StatusText
        GuiControl, Main:, StatusText, PAUSED
    } else if (clicking) {
        GuiControl, Main:+c1E8449, StatusText
        GuiControl, Main:, StatusText, ON
    } else {
        GuiControl, Main:+cC0392B, StatusText
        GuiControl, Main:, StatusText, OFF
    }
    if (clicking && !paused && !curVis && !suppressed && overlay) {
        if !DllCall("IsWindowVisible", "Ptr", OvHwnd)
            CreateOverlay()                          ; fresh box every time it appears (same as restarting the script)
        Gui, Ov:Show, x%ovX% y%ovY% NoActivate
    }
    else if (!moving)
        Gui, Ov:Hide
}

Now() {
    static freq := 0
    if (!freq)
        DllCall("QueryPerformanceFrequency", "Int64*", freq)
    DllCall("QueryPerformanceCounter", "Int64*", t)
    return t * 1000 / freq
}

RestoreTimer() {
    DllCall("Winmm.dll\timeEndPeriod", "UInt", 1)
}

OvDrag(wParam, lParam, msg, hwnd) {
    global OvHwnd, moving
    if (moving && (hwnd = OvHwnd || DllCall("GetParent", "Ptr", hwnd, "Ptr") = OvHwnd))
        PostMessage, 0xA1, 2,,, ahk_id %OvHwnd%      ; let Windows drag the box
}

; Keybinds read the screen: wParam 1 = inventory open, 0 = closed, 2 = screen detection off
; (CursorCheck turns invOpen into the pause within 30 ms; the clicking loop also stops on it right away)
RemoteInv(wParam, lParam, msg, hwnd) {
    global invOpen, invDetect, paused
    if ((wParam = 1) != invOpen || (wParam != 2) != invDetect)
        Log("ScreenWatch: " (wParam = 1 ? "inventory OPEN" : wParam = 0 ? "inventory closed" : "screen detection OFF"))
    invDetect := (wParam != 2)
    invOpen := (wParam = 1)
    if (invDetect && paused) {
        paused := false                ; the screen decides now, not the backtick
        UpdateDisplay()
    }
}

RemoteOn(wParam, lParam, msg, hwnd) {
    global clicking
    if (!clicking)
        SetClicking(true)
}

KeyName(k) {
    static names := {XButton2: "Mouse forward button", XButton1: "Mouse back button", MButton: "Middle mouse button"}
    return names.HasKey(k) ? names[k] : k
}

; Build (or rebuild) the green "CLICKER ON" box
CreateOverlay() {
    global OvHwnd
    Gui, Ov:Destroy
    Gui, Ov:New, +AlwaysOnTop -Caption +ToolWindow +E0x20 +HwndOvHwnd
    Gui, Ov:Color, 1E8449
    Gui, Ov:Font, s11 bold cWhite, Segoe UI
    Gui, Ov:Margin, 10, 4
    Gui, Ov:Add, Text,, CLICKER ON
}

; Raw input from the physical mouse: track the real left button (ignores the script's own clicks)
; This runs for EVERY mouse movement while you hold the button (1000+ times a second on a gaming
; mouse), so it's kept as cheap as possible: one buffer made once, one call per message.
OnRawInput(wParam, lParam) {
    global physDown, pausedHold, running, kbHold
    static hdr := 8 + 2 * A_PtrSize          ; size of RAWINPUTHEADER
    static full := hdr + 24                  ; + RAWMOUSE: a mouse report is always this size
    static raw, made := VarSetCapacity(raw, 8 + 2 * A_PtrSize + 24, 0)
    size := full
    if (DllCall("GetRawInputData", "Ptr", lParam, "UInt", 0x10000003, "Ptr", &raw, "UInt*", size, "UInt", hdr, "Int") <= 0)
        return
    if (NumGet(raw, 0, "UInt") != 0)          ; not a mouse event
        return
    if (!NumGet(raw, 8, "Ptr"))               ; no device = generated by a program (like this script): ignore
        return
    flags := NumGet(raw, hdr + 4, "UShort")   ; usButtonFlags
    if (flags & 0x0002) {                     ; left button released
        physDown := false
        kbHold := false
        if (pausedHold && !running) {          ; let go while paused: stop listening until the next clicking starts
            pausedHold := false
            RawMouse(false)
        }
    }
    else if (flags & 0x0001)                  ; left button pressed
        physDown := true
}

; Switch raw mouse input on (while clicking) or off
RawMouse(on) {
    VarSetCapacity(rid, 8 + A_PtrSize, 0)
    NumPut(0x01, rid, 0, "UShort")                      ; usage page: generic desktop
    NumPut(0x02, rid, 2, "UShort")                      ; usage: mouse
    NumPut(on ? 0x100 : 0x1, rid, 4, "UInt")            ; on: RIDEV_INPUTSINK, off: RIDEV_REMOVE
    NumPut(on ? A_ScriptHwnd : 0, rid, 8, "Ptr")
    DllCall("RegisterRawInputDevices", "Ptr", &rid, "UInt", 1, "UInt", 8 + A_PtrSize)
}

; Keybinds: wParam 1 = a "no clicker" move (e.g. Snarvindur) was equipped, 0 = switched to something else.
; This never turns the clicker on or off: it only pauses it, and it resumes only if it was on.
; Keybinds waits for this answer before equipping Snarvindur, so set the flag and answer at once
; (the clicking loop stops at its next check); the window update happens right after.
RemoteSuppress(wParam, lParam, msg, hwnd) {
    global suppressed
    if ((wParam != 0) != suppressed)
        Log("Keybinds: " (wParam ? "no-clicker move equipped: PAUSE" : "other move equipped: RESUME"))
    suppressed := (wParam != 0)
    SetTimer, SuppressFollowUp, -1
    return 1
}

SuppressFollowUp:
UpdateDisplay()
if (!suppressed)
    StartIfHeld()
return

; ----- Beeps with adjustable volume -----
; Windows' built-in beep can't change volume, so the clicker writes two tiny sound files
; (high = on, low = off) at the chosen volume and plays those instead.
MakeBeeps() {
    global beepVol
    MakeTone(A_Temp "\clicker_on.wav",  1200, 60, beepVol)
    MakeTone(A_Temp "\clicker_off.wav",  600, 60, beepVol)
}

PlayBeep(on) {
    global beepVol
    if (beepVol <= 0)
        return
    SoundPlay, % A_Temp (on ? "\clicker_on.wav" : "\clicker_off.wav")
}

; Write a short sine-wave tone as a .wav file (16-bit mono), with a quick fade in/out so it doesn't pop
MakeTone(path, freq, ms, vol) {
    rate := 22050
    n := Round(rate * ms / 1000)
    amp := 30000 * (vol / 100) ** 2          ; squared so the slider feels even to the ear
    fade := Round(rate * 0.005)
    f := FileOpen(path, "w", "CP0")
    if !IsObject(f)
        return
    f.Write("RIFF"), f.WriteUInt(36 + n * 2), f.Write("WAVE")
    f.Write("fmt "), f.WriteUInt(16), f.WriteUShort(1), f.WriteUShort(1)
    f.WriteUInt(rate), f.WriteUInt(rate * 2), f.WriteUShort(2), f.WriteUShort(16)
    f.Write("data"), f.WriteUInt(n * 2)
    Loop, %n% {
        i := A_Index - 1
        env := Min(1, i / fade, (n - 1 - i) / fade)
        f.WriteShort(Round(amp * env * Sin(6.2831853 * freq * i / rate)))
    }
    f.Close()
}

; If you're already holding left click (in Roblox) when the clicker turns on or resumes, start clicking right away.
; The hook's "physically down" can get stuck on down (Windows silently dropped the hook, or you let go over an
; admin window / Ctrl+Alt+Del), so Windows' own button state must agree too. Otherwise it would start clicking
; with nothing to stop it until your next click.
StartIfHeld() {
    global holding, running, startHeld, pausedHold, physDown, kbHold
    Log("resume check: " (running ? "already clicking" : !HeldP() ? "not holding (hook)" : !WinActive("ahk_exe RobloxPlayerBeta.exe") ? "Roblox not active" : kbHold ? "holding (Keybinds says) -> start" : LButtonDown() ? "holding -> start" : (pausedHold && physDown) ? "still holding since the pause -> start" : "Windows says not holding -> wait for your next click"))
    ; held = Windows says the button is down, or we were clicking, got paused, and raw input hasn't seen you let go,
    ; or Keybinds took the click and says you're holding it
    if (!running && HeldP() && WinActive("ahk_exe RobloxPlayerBeta.exe")
        && (kbHold || LButtonDown() || (pausedHold && physDown))) {
        holding := true
        startHeld := true
        SetTimer, RunClicks, -1
    }
}

; Keybinds said "holding", but you tabbed out: the release happened outside Roblox where neither script sees it.
; Forget the hold, or tabbing back in would start clicking with nobody holding the button.
KbHoldWatch:
if (!kbHold) {
    SetTimer, KbHoldWatch, Off
    return
}
if (!WinActive("ahk_exe RobloxPlayerBeta.exe")) {
    kbHold := false
    physDown := false
    SetTimer, KbHoldWatch, Off
    Log("left Roblox: forgot Keybinds' 'holding left click'")
}
return

ComboTurnOn:
Log("combo started: ON")
SetClicking(true)
return

ComboTurnOff:
SetClicking(false)
return

; Holding left click, by this script's hook - or by Keybinds when its hotkey kept the click from this script
HeldP() {
    global kbHold
    return kbHold || GetKeyState("LButton", "P")
}

ComboMsg(wParam, lParam, msg, hwnd) {
    global clicking, comboOwned
    if (wParam) {
        if (clicking)
            return 0                      ; already on (you turned it on): leave it alone
        comboOwned := true
        SetTimer, ComboTurnOn, -1         ; answer right away, switch on just after
        return 1
    }
    if (comboOwned && clicking) {
        Log("combo done: OFF")
        SetTimer, ComboTurnOff, -1
    }
    comboOwned := false
    return 0
}

KeybindsHeld(wParam, lParam, msg, hwnd) {
    global kbHold, physDown
    kbHold := (wParam != 0)
    if (kbHold) {
        physDown := true                      ; raw input never saw this press (Keybinds kept it)
        SetTimer, KbHoldWatch, 200            ; if you let go outside Roblox, Keybinds never hears it: forget it then
    }
    Log("Keybinds: you're " (kbHold ? "holding" : "letting go of") " left click")
    return 1
}

; Windows' own left-button state (doesn't depend on AutoHotkey's hook). Only trustworthy while this script
; isn't clicking: its own clicks change it.
LButtonDown() {
    return DllCall("GetAsyncKeyState", "Int", 0x01, "Short") < 0
}

; Is the mouse cursor currently shown? (GetCursorInfo, CURSOR_SHOWING flag)
CursorShowing() {
    static size := 16 + A_PtrSize
    VarSetCapacity(ci, size, 0)
    NumPut(size, ci, 0, "UInt")
    if !DllCall("GetCursorInfo", "Ptr", &ci)
        return false
    return NumGet(ci, 4, "UInt") & 1
}

; Tell ScreenWatch we're clicking (1) / stopped (0): while we click, the equipped move counts as used (cooldowns)
TellWatch(on) {
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5564, %on%,,, ScreenWatch.ahk ahk_class AutoHotkey
}

; ----- Log: F9 (same key as Keybinds / ScreenWatch) saves Clicker_log.txt next to this script -----
Log(msg) {
    global ckLog
    static last := 0
    if !IsObject(ckLog)
        ckLog := []
    now := A_TickCount
    ckLog.Push(A_Hour ":" A_Min ":" A_Sec "." A_MSec "  (+" (last ? now - last : 0) " ms)  " msg)
    last := now
    if (ckLog.Length() > 300)
        ckLog.RemoveAt(1)
}

#If
~F9::
t := "Clicker, saved " A_Hour ":" A_Min ":" A_Sec "`n"
t .= "Right now: clicker " (clicking ? "ON" : "OFF") ", clicking " (running ? "yes" : "no") ", backtick pause " paused ", cursor/inventory pause " curVis
    . ", inventory " invOpen ", screen detection " invDetect ", no-clicker move " suppressed ", cursor setting " cursorPause
    . "`nButton: hook " holding ", raw " physDown ", GetKeyState P " GetKeyState("LButton", "P") ", Windows " LButtonDown() ", paused-while-holding " pausedHold
t .= "`n`nLast actions, oldest first:`n"
if IsObject(ckLog)
    for _, line in ckLog
        t .= line "`n"
f := FileOpen(A_ScriptDir "\Clicker_log.txt", "w")
f.Write(t), f.Close()
return
