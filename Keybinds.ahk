; ===== Roblox Keybinds =====
; One window to set everything up:
;   Profile  - pick a saved setup (e.g. one per character); New / Rename / Delete
;   Hotbar   - what's in each hotbar slot, and which moves pause the Clicker while equipped
;   Keybinds - your key -> a move (follows the move if you change slots)
;   Macros   - a key -> a list of moves / waits / clicks (keys can be left empty = unbound)
;   Settings - also start Clicker.ahk and the Mana Overlay with this, backwards mana run on/off, chat pause info
; Everything is saved in Keybinds.ini next to this script.
; Closing the window keeps it running; double-click the tray icon to open it again. Exit from the tray menu.
; Needs AutoHotkey v1 (1.1.30 or newer).
#NoEnv
#SingleInstance Force
#MaxHotkeysPerInterval 9999
#KeyHistory 300                 ; remember the last 300 key events (tray icon > Open > View > Key history) for troubleshooting
SendMode Input
SetMouseDelay, -1
SetWorkingDir %A_ScriptDir%

iniFile    := A_ScriptDir "\Keybinds.ini"
slotKeys   := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
bindRows   := 8
macroRows  := 4
clickerPath := A_ScriptDir "\Clicker.ahk"
manaPath    := FileExist(A_ScriptDir "\Mana Overlay\ManaOverlay.ahk") ? A_ScriptDir "\Mana Overlay\ManaOverlay.ahk" : A_ScriptDir "\ManaOverlay.ahk"

IniRead, Enabled,     %iniFile%, General, enabled, 1
IniRead, LaunchClick, %iniFile%, General, launchClicker, 1
IniRead, LaunchMana,  %iniFile%, General, launchMana, 1
IniRead, ManaRun,     %iniFile%, General, manaRun, 1      ; backwards mana run (double-tap S)
IniRead, ManaRunSide, %iniFile%, General, manaRunSide, 1  ; sideways mana run (double-tap A / D)
taps := {s: 0, a: 0, d: 0}, held := {w: false, a: false, s: false, d: false}   ; double-tap counters / keys you're holding
IniRead, SprintCarry, %iniFile%, General, sprintCarry, 1  ; keep sprinting sideways after letting go of W
wTaps := 0, sprinting := false, runActive := false, runArrow := ""             ; running state (see "Running" below)
IniRead, DebugBeeps, %iniFile%, General, debugBeeps, 0   ; sound feedback for testing the sprint/mana-run detection
IniRead, DashKey,    %iniFile%, General, dashKey, q      ; your dash key (so dashes during a run go the right way)
dashOn := "", dashing := false
MakeTone(A_Temp "\kb_low.wav", 600, 70, 45)              ; low beep
MakeTone(A_Temp "\kb_high.wav", 1300, 70, 45)            ; high beep
MakeTone(A_Temp "\kb_end.wav", 400, 140, 45)             ; long low beep
IniRead, profList,    %iniFile%, General, profiles, Main|Moktari
IniRead, curProf,     %iniFile%, General, current, Main

OnExit("OnQuit")

; ================= Window =================
Gui, +MinimizeBox
Gui, Font, s10, Segoe UI
Gui, Margin, 12, 10
Gui, Add, Text, xm ym+4, Profile:
Gui, Add, DropDownList, x+8 ym w220 vProfSel gProfChanged
Gui, Add, Button, x+10 ym-1 w70 gProfNew, New
Gui, Add, Button, x+6 w70 gProfRename, Rename
Gui, Add, Button, x+6 w70 gProfDelete, Delete
Gui, Add, Tab3, xm y+10 w640 h420 vTabs, Hotbar|Keybinds|Macros|Settings

; ----- Hotbar tab -----
Gui, Tab, Hotbar
Gui, Font, s9 c666666
Gui, Add, Text, x30 y88 w600, Type what's in each slot. Keybinds and macros use these names, so if you move a move to another slot just change it here.
Gui, Font, s10 cDefault
Loop, 12 {
    col := (A_Index <= 6) ? 0 : 1
    row := Mod(A_Index - 1, 6)
    x := 40 + col * 300, y := 130 + row * 38
    Gui, Add, Text, x%x% y%y% w30 Right, % slotKeys[A_Index]
    Gui, Add, Edit, x+10 yp-3 w220 vHot%A_Index%
}
Gui, Add, Text, x40 y370 w560, Pause the Clicker while one of these is equipped (separate with commas):
Gui, Add, Edit, x40 y+6 w560 vNoClick
Gui, Font, s9 c666666
Gui, Add, Text, x40 y+4 w560, It turns back on when you switch to another slot (only if it was on). Works for number keys and for your binds/macros.
Gui, Font, s10 cDefault

; ----- Keybinds tab -----
Gui, Tab, Keybinds
Gui, Font, s9 bold
Gui, Add, Text, x40 y88 w120, Your key
Gui, Add, Text, x+12 w220, Move it uses
Gui, Font, s10 norm
Loop, %bindRows% {
    Gui, Add, Hotkey, x40 y+8 w120 vBindKey%A_Index%
    Gui, Add, DropDownList, x+12 yp w260 vBindMove%A_Index%
}
Gui, Font, s9 c666666
Gui, Add, Text, x40 y+14 w580, Click a key box and press the key (Ctrl/Shift/Alt combos work). Backspace in the box = no key. "Carry (v)" sends a plain v.
Gui, Font, s10 cDefault

; ----- Macros tab -----
Gui, Tab, Macros
Gui, Font, s9 bold
Gui, Add, Text, x30 y88 w130, Name
Gui, Add, Text, x+8 w90, Key
Gui, Add, Text, x+8 w370, Steps (in order)
Gui, Font, s10 norm
Loop, %macroRows% {
    Gui, Add, Edit, x30 y+8 w130 vMacName%A_Index%
    Gui, Add, Hotkey, x+8 yp w90 vMacKey%A_Index%
    Gui, Add, Edit, x+8 yp w370 vMacSteps%A_Index%
}
Gui, Font, s9 c444444
Gui, Add, Text, x30 y+16 w590
    , % "Steps are separated by commas:`n"
    . "   a move name from your Hotbar tab (e.g. Lethality) = press that slot`n"
    . "   wait 200 = pause 200 ms`n"
    . "   click 10 = click 10 times very fast`n"
    . "   spam 300 = keep clicking (about every 10 ms) for 300 ms, so the move still comes out if you were busy`n"
    . "   clicker on = turn on the Clicker (if it's running)`n"
    . "Leave the Key box empty to keep a macro but not bind it."
Gui, Font, s10 cDefault

; ----- Settings tab (shared by all profiles) -----
Gui, Tab, Settings
Gui, Add, Checkbox, x40 y95 vEnabled Checked%Enabled%, Keybinds and macros on (they only work inside Roblox)
Gui, Add, Checkbox, x40 y+14 vLaunchClick Checked%LaunchClick%, Also start the Clicker (Clicker.ahk in this folder)
Gui, Add, Checkbox, x40 y+10 vLaunchMana Checked%LaunchMana%, Also start the Mana Overlay (Mana Overlay folder)
Gui, Add, Checkbox, x40 y+10 vManaRun Checked%ManaRun%, Backwards mana run: double-tap S, keep holding S (holds W + Down arrow)
Gui, Add, Checkbox, x40 y+10 vManaRunSide Checked%ManaRunSide%, Sideways mana run: double-tap A or D, keep holding (holds W, no camera turn)
Gui, Add, Checkbox, x40 y+10 vSprintCarry Checked%SprintCarry%, Keep sprinting: W W, hold A/D/S, let go of W. Runs switch direction with W/A/S/D
Gui, Add, Checkbox, x40 y+10 vDebugBeeps Checked%DebugBeeps%, Debug beeps: low = W W seen, high = sprint restarted or run started, long = released
Gui, Add, Text, x40 y+12, Dash key (so a dash during a run goes the direction you hold):
Gui, Add, Hotkey, x+8 yp-3 w80 vDashKey, %DashKey%
Gui, Font, s9 c444444
Gui, Add, Text, x40 y+20 w560
    , % "Chat: / or [ pauses all keybinds and macros. ] Enter or Esc turns them back on.`n`n"
    . "Closing this window keeps everything running (double-click the tray icon to reopen).`n"
    . "Exit from the tray menu also closes the Clicker and Mana Overlay it started.`n`n"
    . "These settings are shared by all profiles."
Gui, Font, s10 cDefault

Gui, Tab
Gui, Add, Button, xm y478 w160 Default gApply, Save && apply
Gui, Add, Text, x+12 yp+4 w440 vStatus c1E8449,

Menu, Tray, Add
Menu, Tray, Add, Open keybinds window, ShowWindow
Menu, Tray, Default, Open keybinds window

active := [], bindOf := {}, macroOf := {}
clickerPID := 0, manaPID := 0
FillProfileList()
LoadProfile(curProf)
Gui, Show, AutoSize, Roblox Keybinds
Gosub, Apply
return

ShowWindow:
Gui, Show
return

GuiClose:
Gui, Hide
TrayTip, Roblox Keybinds, Still running. Double-click the tray icon to open the window again.,, 1
return

; ================= Profiles =================
ProfChanged:
GuiControlGet, newProf,, ProfSel
if (newProf = curProf)
    return
Gui, Submit, NoHide
SaveAll()                         ; keep changes to the profile you're leaving
curProf := newProf
LoadProfile(curProf)
Gosub, Apply
return

ProfNew:
InputBox, name, New profile, Name for the new profile (it starts as a copy of "%curProf%"):,, 340, 150
if (ErrorLevel || !(name := CheckName(name)))
    return
Gui, Submit, NoHide
SaveAll()
curProf := name                   ; save the current settings under the new name = a copy
profList .= "|" name
Gosub, Apply
FillProfileList()
return

ProfRename:
InputBox, name, Rename profile, New name for "%curProf%":,, 340, 150,,,,, %curProf%
if (ErrorLevel || name = curProf || !(name := CheckName(name)))
    return
Gui, Submit, NoHide
old := curProf
curProf := name
SaveAll()
DeleteProfileData(old)
profList := ListReplace(profList, old, name)
FillProfileList()
Gosub, Apply
return

ProfDelete:
if !InStr(profList, "|") {
    MsgBox, 48, Roblox Keybinds, You need at least one profile.
    return
}
MsgBox, 36, Roblox Keybinds, Delete the profile "%curProf%"?
IfMsgBox, No
    return
DeleteProfileData(curProf)
profList := ListReplace(profList, curProf, "")
curProf := StrSplit(profList, "|")[1]
FillProfileList()
LoadProfile(curProf)
Gosub, Apply
return

; ================= Save & apply =================
Apply:
Gui, Submit, NoHide
RefreshMoveLists(false)           ; dropdowns pick up any renamed hotbar moves
Gui, Submit, NoHide

Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
for i, hk in active
    Hotkey, %hk%, Off             ; turn off the old ones first
active := [], bindOf := {}, macroOf := {}
problems := "", used := {}

if (Enabled) {
    Loop, %bindRows% {
        k := BindKey%A_Index%, m := BindMove%A_Index%
        if (k = "" || m = "" || m = "(none)")
            continue
        if !Register(k, "BindPressed", used, problems)
            continue
        bindOf["$" k] := m
    }
    Loop, %macroRows% {
        k := MacKey%A_Index%
        if (k = "" || Trim(MacSteps%A_Index%) = "")
            continue
        if !Register(k, "MacroPressed", used, problems)
            continue
        macroOf["$" k] := A_Index
    }
}
Hotkey, IfWinActive

; Check macro steps for names that aren't on the hotbar
Loop, %macroRows% {
    name := MacName%A_Index% != "" ? MacName%A_Index% : "Macro " A_Index
    stepsText := MacSteps%A_Index%
    Loop, Parse, stepsText, `,
    {
        st := Trim(A_LoopField)
        if (st = "" || RegExMatch(st, "i)^(wait|click|spam)\s*\d+$") || st = "clicker on" || StrLen(st) = 1)
            continue
        if (SlotFor(st) = "")
            problems .= name ": """ st """ isn't on your Hotbar tab`n"
    }
}

SaveAll()
StartStopHelpers()
SlotUsed("")                      ; start fresh: Clicker not paused by an equipped move
SetDashKey(DashKey)
FormatTime, now,, h:mm:ss tt
GuiControl,, Status, Profile "%curProf%" saved %now%
if (problems != "")
    MsgBox, 48, Roblox Keybinds, Saved, but check these:`n`n%problems%
return

; ================= What the keys do =================
BindPressed:
slot := SlotFor(bindOf[A_ThisHotkey])
if (slot != "") {
    Send {%slot%}
    SlotUsed(slot)
}
return

MacroPressed:
idx := macroOf[A_ThisHotkey]
steps := MacSteps%idx%
SendMode Event                    ; how the original kick macro sent keys (the game catches these reliably)
SetKeyDelay, 10, -1
Loop, Parse, steps, `,
{
    st := Trim(A_LoopField)
    if (st = "")
        continue
    if RegExMatch(st, "i)^wait\s*(\d+)$", w)
        Sleep, %w1%
    else if RegExMatch(st, "i)^click\s*(\d+)$", c) {
        SendMode Input
        DllCall("Winmm.dll\timeBeginPeriod", "UInt", 1)   ; precise 1ms sleeps, only during the clicks
        Loop, %c1% {
            Click
            Sleep, 1                  ; AutoHotkey's own Sleep keeps the mouse/keyboard responsive
        }
        DllCall("Winmm.dll\timeEndPeriod", "UInt", 1)
        SendMode Event
    }
    else if RegExMatch(st, "i)^spam\s*(\d+)$", sp) {
        SendMode Input
        DllCall("Winmm.dll\timeBeginPeriod", "UInt", 1)
        t0 := A_TickCount
        while (A_TickCount - t0 < sp1) {   ; keep clicking about every 10 ms (one per frame) for that long
            Click
            Sleep, 10
        }
        DllCall("Winmm.dll\timeEndPeriod", "UInt", 1)
        SendMode Event
    }
    else if (st = "clicker on")
        ClickerOn()
    else if ((slot := SlotFor(st)) != "") {
        SendRaw, %slot%
        SlotUsed(slot)
    }
    else if (StrLen(st) = 1)
        SendRaw, %st%             ; a single key typed directly
}
return

; ----- Hotbar keys you press yourself (passed through to the game; only used to know what's equipped) -----
#IfWinActive, ahk_exe RobloxPlayerBeta.exe
~1::SlotUsed("1")
~2::SlotUsed("2")
~3::SlotUsed("3")
~4::SlotUsed("4")
~5::SlotUsed("5")
~6::SlotUsed("6")
~7::SlotUsed("7")
~8::SlotUsed("8")
~9::SlotUsed("9")
~0::SlotUsed("0")
~-::SlotUsed("-")
~=::SlotUsed("=")
#IfWinActive

; ----- Running: mana runs (double-tap S / A / D) and "keep sprinting" (W W, hold a direction, let go of W) -----
; It's all ONE run that can change direction. Once a run starts, the script holds W for the game and keeps holding it
; until you let go of all of W, A, S and D. The direction follows what you hold:
;   W held -> forward (holds the Up arrow)    S held -> backwards (taps + holds Down)    only A / D -> sideways (no arrow)
; Switching direction only swaps the arrow; the run's W is never released, so the run carries over.
#If (WinActive("ahk_exe RobloxPlayerBeta.exe") && (ManaRun || ManaRunSide || SprintCarry))
~$*w::RunKeyDown("w")
~$*a::RunKeyDown("a")
~$*s::RunKeyDown("s")
~$*d::RunKeyDown("d")
#If (held["a"] || runActive)
~$*a up::RunKeyUp("a")
#If (held["s"] || runActive)
~$*s up::RunKeyUp("s")
#If (held["d"] || runActive)
~$*d up::RunKeyUp("d")
; No ~ here: the script decides whether the game gets your W release (it doesn't while a run is going)
#If (held["w"] || runActive)
$*w up::RunWUp()
#If

RunKeyDown(k) {
    global
    if (held[k])                        ; holding a key repeats it: only the first press counts
        return
    held[k] := true
    if (k = "w") {
        wTaps := wTaps + 1
        SetTimer, RunResetW, -350       ; W W within 350 ms = sprint
        if (wTaps >= 2 && !sprinting) {
            sprinting := true
            DebugBeep("low")            ; W W seen
        }
        if (runActive)
            RunUpdateDir()
        return
    }
    taps[k] := taps[k] + 1
    fn := Func("RunResetTaps").Bind(k)
    SetTimer, % fn, -200                ; S / A / D double-tap within 200 ms = mana run
    if (taps[k] = 2 && ((k = "s" && ManaRun) || (k != "s" && ManaRunSide))) {
        if (!runActive)
            RunStart(false)
        RunUpdateDir()
        return
    }
    if (runActive)
        RunUpdateDir()
}

RunKeyUp(k) {
    global
    held[k] := false
    if (runActive)
        RunUpdateDir()
}

RunWUp() {
    global
    held["w"] := false
    if (runActive) {                    ; run going: the game doesn't get the release, the run keeps W held
        RunUpdateDir()
        return
    }
    if (SprintCarry && sprinting && (held["a"] || held["s"] || held["d"])) {
        RunStart(true)                  ; keep sprinting in the direction you're holding
        RunUpdateDir()
        return
    }
    Send {Blind}{w up}                  ; normal W release
    sprinting := false
}

; Start a run. fromSprint: you were sprinting and let go of W (the game sees that release, so restart the sprint
; instantly with two W re-presses). Otherwise (mana run): tap W, hold W. Both then tap Up, like the original macros.
RunStart(fromSprint) {
    global runActive, runArrow
    runActive := true, runArrow := ""
    if (fromSprint) {
        Send {w up}{w down}
        Sleep 10
        Send {w up}{w down}
    } else {
        Send {w}
        Sleep 10
        Send {w down}
    }
    Sleep 10
    Send {Up}
    DebugBeep("high")                   ; run started
    SetTimer, RunWatch, 50              ; safety net (see RunWatch)
}

; Point the run in the direction you're holding; end it when you're holding none of W, A, S, D
RunUpdateDir() {
    global held, runArrow
    if (!held["w"] && !held["a"] && !held["s"] && !held["d"]) {
        RunEnd()
        return
    }
    want := held["w"] ? "Up" : (held["s"] ? "Down" : "")
    if (want = runArrow)
        return
    if (runArrow != "")
        Send {%runArrow% up}
    if (want = "Down") {                ; like the backwards mana run: tap Down, then hold it
        Send {Down}
        Send {Down down}
    } else if (want = "Up")
        Send {Up down}
    runArrow := want
}

RunEnd() {
    global runActive, runArrow, sprinting
    SetTimer, RunWatch, Off
    if (runArrow != "")
        Send {%runArrow% up}
    Send {w up}
    runActive := false, runArrow := "", sprinting := false
    DebugBeep("end")                    ; run over, W released
}

RunResetW:
wTaps := 0
return

; ----- Dash during a run -----
; During a run the game sees W held, so a dash would go forward. When you press your dash key during a run and you're NOT
; really holding W, the script lets go of W (and the arrow) first, sends the dash, then restarts the run (the game saw W
; released, so it needs the same instant W re-press as "keep sprinting"). If you ARE holding W, it just dashes (forward).
#If (runActive && WinActive("ahk_exe RobloxPlayerBeta.exe"))
#If

SetDashKey(key) {
    global dashOn
    Hotkey, If, (runActive && WinActive("ahk_exe RobloxPlayerBeta.exe"))
    if (dashOn != "") {
        Hotkey, $*%dashOn%, Off, UseErrorLevel
        Hotkey, ~$*%dashOn% up, Off, UseErrorLevel
    }
    dashOn := ""
    if (key != "") {
        Hotkey, $*%key%, RunDash, On UseErrorLevel
        if !ErrorLevel {
            Hotkey, ~$*%key% up, RunDashUp, On UseErrorLevel
            dashOn := key
        }
    }
    Hotkey, If
}

RunDash:
if (dashing)                            ; holding the dash key repeats it: only the first press counts
    return
dashing := true
if (GetKeyState("w", "P")) {            ; you're really holding W: forward is the direction you want, so just dash
    Send {Blind}{%dashOn% down}
    return
}
if (runArrow != "")
    Send {%runArrow% up}
Send {w up}
Sleep 10
Send {Blind}{%dashOn% down}             ; the dash, now with only your real direction keys held
Sleep 50
Send {w up}{w down}                     ; restart the run (instant W re-press, like keep sprinting)
Sleep 10
Send {w up}{w down}
Sleep 10
Send {Up}
runArrow := ""
RunUpdateDir()                          ; put the direction arrow back (Down for S, Up for W)
return

RunDashUp:
dashing := false
return

RunResetTaps(k) {
    global taps
    taps[k] := 0
}

; Every 50 ms during a run (also while chat-paused): if you left Roblox, end it; if a key release was missed, catch up.
; This is what makes sure W / the arrows can never stay stuck down.
RunWatch:
if (!runActive) {
    SetTimer, RunWatch, Off
    return
}
if (!WinActive("ahk_exe RobloxPlayerBeta.exe")) {
    for k_ in held
        held[k_] := false
    RunEnd()
    return
}
for k_, v_ in held
    if (v_ && !GetKeyState(k_, "P"))
        held[k_] := false
RunUpdateDir()
return

; ----- Chat pause -----
#IfWinActive, ahk_exe RobloxPlayerBeta.exe
~/::Suspend on
~[::Suspend on
~]::Suspend off
~Enter::Suspend off
~Esc::Suspend off
#IfWinActive

; ================= Helpers =================
; Built-in starting setups for the two default profiles
Defaults(prof) {
    d := {}
    if (prof = "Moktari") {
        d.hot   := ["Dagger", "Grapple", "Owl Slash", "Shadowrush", "Cruel Wind", "Rising Cloud", "Autumn Rain", "Spellblade", "Lethality", "Tempest Soul", "Gelidus", "Triple Dagger Throw"]
        d.bkey  := ["z", "x", "c", "v", "t", "^v", "", ""]
        d.bmove := ["Spellblade", "Lethality", "Tempest Soul", "Gelidus", "Triple Dagger Throw", "Carry (v)", "(none)", "(none)"]
        d.mname := ["Kick", "", "", ""]
        d.mkey  := ["y", "", "", ""]
        d.msteps := ["Owl Slash, Owl Slash, wait 220, Triple Dagger Throw, wait 65, Lethality, wait 275, Lethality, wait 85, Dagger", "", "", ""]
    } else if (prof = "Main") {
        d.hot   := ["Dagger", "Grapple", "Owl Slash", "Shadowrush", "Lethality", "Triple Dagger Throw", "Viribus", "Agility", "Bane", "Tempest Soul", "Snarvindur", "Gelidus"]
        d.noclick := "Snarvindur"
        d.bkey  := ["c", "v", "x", "^v", "", "", "", ""]
        d.bmove := ["Tempest Soul", "Snarvindur", "Gelidus", "Carry (v)", "(none)", "(none)", "(none)", "(none)"]
        d.mname := ["Kick", "Agility + Bane", "Lethality", ""]
        d.mkey  := ["y", "z", "t", ""]
        d.msteps := ["Owl Slash, Owl Slash, wait 220, Triple Dagger Throw, wait 65, Lethality, wait 275, Lethality, wait 85, Dagger"
                   , "clicker on, Agility, wait 100, Bane"
                   , "wait 10, Lethality, click 10", ""]
    } else {
        d.hot := [], d.bkey := [], d.bmove := [], d.mname := [], d.mkey := [], d.msteps := []
    }
    return d
}

; Put a profile's saved settings (or its built-in defaults) into the window
LoadProfile(prof) {
    global
    local d, v
    d := Defaults(prof)
    Loop, 12 {
        v := IniGet("P " prof " Hotbar", "slot" A_Index, Val(d.hot[A_Index]))
        GuiControl,, Hot%A_Index%, %v%
    }
    v := IniGet("P " prof " Hotbar", "noClicker", Val(d.noclick))
    GuiControl,, NoClick, %v%
    Loop, %bindRows% {
        v := IniGet("P " prof " Bind" A_Index, "key", Val(d.bkey[A_Index]))
        GuiControl,, BindKey%A_Index%, %v%
        v := IniGet("P " prof " Bind" A_Index, "move", Val(d.bmove[A_Index], "(none)"))
        BindSel%A_Index% := v
    }
    Loop, %macroRows% {
        v := IniGet("P " prof " Macro" A_Index, "name", Val(d.mname[A_Index]))
        GuiControl,, MacName%A_Index%, %v%
        v := IniGet("P " prof " Macro" A_Index, "key", Val(d.mkey[A_Index]))
        GuiControl,, MacKey%A_Index%, %v%
        v := IniGet("P " prof " Macro" A_Index, "steps", Val(d.msteps[A_Index]))
        GuiControl,, MacSteps%A_Index%, %v%
    }
    RefreshMoveLists(true)
    ChooseProfile(prof)
}

SaveAll() {
    global
    local p
    p := "P " curProf
    IniWrite, %Enabled%, %iniFile%, General, enabled
    IniWrite, %LaunchClick%, %iniFile%, General, launchClicker
    IniWrite, %LaunchMana%, %iniFile%, General, launchMana
    IniWrite, %ManaRun%, %iniFile%, General, manaRun
    IniWrite, %ManaRunSide%, %iniFile%, General, manaRunSide
    IniWrite, %SprintCarry%, %iniFile%, General, sprintCarry
    IniWrite, %DebugBeeps%, %iniFile%, General, debugBeeps
    IniWrite, %DashKey%, %iniFile%, General, dashKey
    IniWrite, %profList%, %iniFile%, General, profiles
    IniWrite, %curProf%, %iniFile%, General, current
    Loop, 12
        IniWrite, % Hot%A_Index%, %iniFile%, %p% Hotbar, slot%A_Index%
    IniWrite, %NoClick%, %iniFile%, %p% Hotbar, noClicker
    Loop, %bindRows% {
        IniWrite, % BindKey%A_Index%, %iniFile%, %p% Bind%A_Index%, key
        IniWrite, % BindMove%A_Index%, %iniFile%, %p% Bind%A_Index%, move
    }
    Loop, %macroRows% {
        IniWrite, % MacName%A_Index%, %iniFile%, %p% Macro%A_Index%, name
        IniWrite, % MacKey%A_Index%, %iniFile%, %p% Macro%A_Index%, key
        IniWrite, % MacSteps%A_Index%, %iniFile%, %p% Macro%A_Index%, steps
    }
}

DeleteProfileData(prof) {
    global iniFile, bindRows, macroRows
    IniDelete, %iniFile%, P %prof% Hotbar
    Loop, %bindRows%
        IniDelete, %iniFile%, P %prof% Bind%A_Index%
    Loop, %macroRows%
        IniDelete, %iniFile%, P %prof% Macro%A_Index%
}

FillProfileList() {
    global profList, curProf
    GuiControl,, ProfSel, |%profList%
    ChooseProfile(curProf)
}

ChooseProfile(prof) {
    global profList
    Loop, Parse, profList, |
        if (A_LoopField = prof)
            GuiControl, Choose, ProfSel, %A_Index%
}

CheckName(name) {
    global profList
    name := Trim(name)
    if (name = "" || RegExMatch(name, "[^\w \-]")) {
        MsgBox, 48, Roblox Keybinds, Use only letters, numbers, spaces, - and _ in profile names.
        return ""
    }
    Loop, Parse, profList, |
        if (A_LoopField = name) {
            MsgBox, 48, Roblox Keybinds, There's already a profile called "%name%".
            return ""
        }
    return name
}

ListReplace(list, old, new) {
    out := ""
    Loop, Parse, list, |
    {
        item := (A_LoopField = old) ? new : A_LoopField
        if (item != "")
            out .= (out = "" ? "" : "|") item
    }
    return out
}

IniGet(section, key, def) {
    global iniFile
    IniRead, v, %iniFile%, %section%, %key%, __missing__
    return (v == "__missing__") ? def : v       ; not saved yet -> use the default
}

Val(v, fallback := "") {
    return (v = "") ? fallback : v
}

; Hotbar slot key for a move name ("" if it isn't on the hotbar)
SlotFor(name) {
    global
    local v
    name := Trim(name)
    if (name = "Carry (v)")
        return "v"
    Loop, 12 {
        v := Hot%A_Index%
        if (name != "" && Trim(v) = name)
            return slotKeys[A_Index]
    }
    return ""
}

Register(k, label, ByRef used, ByRef problems) {
    global active
    if used.HasKey(k) {
        problems .= "Key " k " is used twice (only the first one works)`n"
        return false
    }
    hk := "$" k
    Hotkey, %hk%, %label%, On UseErrorLevel
    if ErrorLevel {
        problems .= "Key " k " can't be used as a hotkey`n"
        return false
    }
    used[k] := true
    active.Push(hk)
    return true
}

; Fill each keybind dropdown with the current hotbar moves.
; useSaved = pick the profile's saved choice; otherwise keep what's picked now.
RefreshMoveLists(useSaved) {
    global
    local list, v, cur, pick
    list := "(none)"
    Loop, 12 {
        GuiControlGet, v,, Hot%A_Index%
        if (Trim(v) != "")
            list .= "|" Trim(v)
    }
    list .= "|Carry (v)"
    Loop, %bindRows% {
        if (useSaved)
            cur := BindSel%A_Index%
        else
            GuiControlGet, cur,, BindMove%A_Index%
        GuiControl,, BindMove%A_Index%, |%list%
        pick := 1
        Loop, Parse, list, |
            if (A_LoopField = cur)
                pick := A_Index
        GuiControl, Choose, BindMove%A_Index%, %pick%
    }
}

StartStopHelpers() {
    global
    clickerPID := Helper(LaunchClick, clickerPath, clickerPID)
    manaPID    := Helper(LaunchMana, manaPath, manaPID)
}

Helper(want, path, pid) {
    Process, Exist, %pid%
    running := pid && ErrorLevel
    if (want && !running && FileExist(path)) {
        SplitPath, path,, dir
        Run, "%A_AhkPath%" "%path%", %dir%,, pid
        return pid
    }
    if (!want && running) {
        Process, Close, %pid%
        return 0
    }
    return running ? pid : 0
}

ClickerOn() {
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5555, 1,,, Clicker.ahk ahk_class AutoHotkey
}

OnQuit() {
    global clickerPID, manaPID
    if (clickerPID)
        Process, Close, %clickerPID%
    if (manaPID)
        Process, Close, %manaPID%
}

; A hotbar slot was just selected: pause the Clicker if that slot holds a "no clicker" move, otherwise let it resume.
; slot = "" means reset (not paused).
SlotUsed(slot) {
    global
    local name, want, item
    static lastWant := -1
    want := 0
    if (slot != "" && slot != "v") {
        Loop, 12
            if (slotKeys[A_Index] = slot)
                name := Trim(Hot%A_Index%)
        Loop, Parse, NoClick, `,
        {
            item := Trim(A_LoopField)
            if (item != "" && item = name)
                want := 1
        }
    }
    if (slot = "v")                    ; carry key isn't a hotbar slot: leave the current state alone
        return
    if (want = lastWant && slot != "")
        return
    lastWant := want
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5556, %want%,,, Clicker.ahk ahk_class AutoHotkey
}

; ----- Debug beeps (Settings tab) -----
DebugBeep(which) {
    global DebugBeeps
    if (DebugBeeps)
        SoundPlay, % A_Temp "\kb_" which ".wav"
}

; Write a short tone as a .wav file (same as the Clicker's beeps), with a quick fade so it doesn't pop
MakeTone(path, freq, ms, vol) {
    rate := 22050
    n := Round(rate * ms / 1000)
    amp := 30000 * (vol / 100) ** 2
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
