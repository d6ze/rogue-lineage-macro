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
#InstallMouseHook                ; knows your real mouse button even outside Roblox (the stuck-click safety net)
#MaxHotkeysPerInterval 9999
#KeyHistory 300                 ; remember the last 300 key events (tray icon > Open > View > Key history) for troubleshooting
SendMode Input
SetMouseDelay, -1
SetWorkingDir %A_ScriptDir%

iniFile    := A_ScriptDir "\Keybinds.ini"
slotKeys   := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
bindRows   := 8
macCount   := 0                 ; macros in the current profile (MacName1.., MacKey1.., MacSteps1..), no limit
macSel     := 0                 ; the one being edited on the Macros tab
clickerPath := A_ScriptDir "\Clicker.ahk"
watchPath   := A_ScriptDir "\ScreenWatch.ahk"   ; screen detection + cooldown numbers (own script: never slows down keys)
manaPath    := FileExist(A_ScriptDir "\Mana Overlay\ManaOverlay.ahk") ? A_ScriptDir "\Mana Overlay\ManaOverlay.ahk" : A_ScriptDir "\ManaOverlay.ahk"

IniRead, Enabled,     %iniFile%, General, enabled, 1
IniRead, LaunchClick, %iniFile%, General, launchClicker, 1
ComboAuto := 0, ComboSteps := ""    ; per profile (Macros tab), loaded with the profile
comboOn := false, comboEndSeen := false, comboPos := 0, comboTick := 0
IniRead, LaunchMana,  %iniFile%, General, launchMana, 1
IniRead, ManaRun,     %iniFile%, General, manaRun, 1      ; backwards mana run (double-tap S)
IniRead, ManaRunSide, %iniFile%, General, manaRunSide, 1  ; sideways mana run (double-tap A / D)
taps := {s: 0, a: 0, d: 0}, held := {w: false, a: false, s: false, d: false}   ; double-tap counters / keys you're holding
IniRead, SprintCarry, %iniFile%, General, sprintCarry, 1  ; keep sprinting sideways after letting go of W
IniRead, BlockRun, %iniFile%, General, blockRun, 1        ; sprinting / running + perfect block key = block without losing the run
IniRead, CastRun, %iniFile%, General, castRun, 1          ; sprinting / running + left-click cast with a spell = cast without losing the run
IniRead, CastRunAfter, %iniFile%, General, castRunAfter, 500 ; Cast Run only steps in once the sprint is this many ms old (or in a run)
IniRead, CastRunLock, %iniFile%, General, castRunLock, 1.5  ; seconds after a Cast Run that clicks on the same spell are dropped (0 = off)
blockUntil := 0, fHeld := false, passDown := false, brKey := "", crHold := false, crDrop := false, crLockUntil := 0, crLockSlot := "", crLockStart := 0, crWUntil := 0, wDownTick := 0, sprintTick := 0, wUpTick := 0, kbSent := false, snapUntil := 0, snapSlot := ""     ; Block Run / Cast Run / click block state
wTaps := 0, sprinting := false, runActive := false, runArrow := ""           ; running state (see "Running" below)
IniRead, DebugBeeps, %iniFile%, General, debugBeeps, 0   ; sound feedback for testing the sprint/mana-run detection
IniRead, DashKey,    %iniFile%, General, dashKey, q      ; your dash key (so dashes during a run go the right way)
IniRead, PbKey,      %iniFile%, General, pbKey, f        ; perfect block key (ScreenWatch shows its cooldown)
IniRead, PbCd,       %iniFile%, General, pbCd, 3         ; perfect block cooldown, seconds
IniRead, BlockMs,    %iniFile%, General, noClickerBlockMs, 500 ; after a no-clicker move is equipped: your left clicks are blocked this long
IniRead, PbTrack,    %iniFile%, General, pbTrack, 1      ; show the perfect block cooldown
IniRead, VertoTrack, %iniFile%, General, vertoTrack, 1   ; Verto: right-click cooldown + resets your moves
dashOn := "", dashing := false
IniRead, ScreenDetect, %iniFile%, General, screenDetect, 1   ; read the screen: inventory open? which slot is equipped?
scr := {}                                                  ; where to look (Roblox client-area pixels), from Calibrate
for kk, vv in {calW: 1920, calH: 1009, slotX: 585, slotY: 989, slotGap: 72, invL: 479, invR: 1440, invY1: 677, invY2: 827}
{
    IniRead, tmp, %iniFile%, Screen, %kk%, %vv%
    scr[kk] := tmp + 0
}
eqSlot := 0                                                ; equipped hotbar slot 1-12 (0 = none), from keys and the screen
IniRead, CdShow, %iniFile%, General, cdShow, 1             ; cooldown numbers over the hotbar
cdTable := {}                                              ; move name -> [normal ms, snap ms] (for the Hotbar tab boxes)
CdLoadTable()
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
Gui, Add, Tab3, xm y+10 w640 h580 vTabs, Hotbar|Keybinds|Macros|Settings

; ----- Hotbar tab -----
Gui, Tab, Hotbar
Gui, Font, s9 c666666
Gui, Add, Text, x30 y88 w600 h48, Type what's in each slot. Keybinds and macros use these names, so if you move a move to another slot just change it here.`nCooldown / Snap = seconds, for the cooldown numbers (empty = none). They stay with the move name.
Gui, Font, s8 c666666
Gui, Add, Text, x80 y142 w130, Move
Gui, Add, Text, x+5 w50 Center, Cooldown
Gui, Add, Text, x+5 w50 Center, Snap
Gui, Add, Text, x380 y142 w130, Move
Gui, Add, Text, x+5 w50 Center, Cooldown
Gui, Add, Text, x+5 w50 Center, Snap
Gui, Font, s10 cDefault
Loop, 12 {
    col := (A_Index <= 6) ? 0 : 1
    row := Mod(A_Index - 1, 6)
    x := 40 + col * 300, y := 165 + row * 36
    Gui, Add, Text, x%x% y%y% w30 Right, % slotKeys[A_Index]
    Gui, Add, Edit, x+10 yp-3 w130 vHot%A_Index% gHotEdit
    Gui, Add, Edit, x+5 w50 vCdN%A_Index%
    Gui, Add, Edit, x+5 w50 vCdS%A_Index%
}
Gui, Add, Text, x40 y382 w440, Pause the Clicker while one of these is equipped (separate with commas):
Gui, Add, Button, x+5 yp-4 w115 gNoClickAll, All spells
Gui, Add, Edit, x40 y+4 w560 vNoClick
Gui, Add, Text, x40 y+10 w440, Spells you snap (right-click starts their snap cooldown):
Gui, Add, Button, x+5 yp-4 w115 gSnapAll, All snappable
Gui, Add, Edit, x40 y+4 w560 vSnapList
Gui, Font, s9 c666666
Gui, Add, Text, x40 y+6 w440, Cooldowns fill in by themselves when you type a known move. Snaps share one cooldown.
Gui, Font, s10 cDefault
Gui, Add, Button, x+5 yp-4 w115 gCdReset, Reset cooldowns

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
Gui, Font, s10 norm
Gui, Add, ListView, x30 y88 w590 h120 vMacList gMacPick AltSubmit -Multi Grid NoSortHdr, Name|Key|Steps
LV_ModifyCol(1, 120), LV_ModifyCol(2, 70), LV_ModifyCol(3, 380)
Gui, Add, Button, x30 y+6 w90 gMacNew, + New
Gui, Add, Button, x+8 yp w90 gMacDel, Delete
Gui, Font, s9 bold
Gui, Add, Text, x30 y+10 w130, Name
Gui, Add, Text, x+8 w90, Key
Gui, Add, Text, x+8 w350, Steps (in order)
Gui, Font, s10 norm
Gui, Add, Edit, x30 y+4 w130 vMEName gMacEdit Disabled
Gui, Add, Hotkey, x+8 yp w90 vMEKey gMacEdit Disabled
Gui, Add, Edit, x+8 yp w350 r2 vMESteps gMacEdit Disabled
Gui, Font, s9 c444444
Gui, Add, Text, x30 y+10 w590
    , % "Steps are separated by commas:`n"
    . "   a move name from your Hotbar tab (e.g. Lethality) = press that slot`n"
    . "   wait 200 = pause 200 ms`n"
    . "   click 10 = click 10 times very fast`n"
    . "   spam 300 = keep clicking (about every 10 ms) for 300 ms, so the move still comes out if you were busy`n"
    . "   clicker on = turn on the Clicker (if it's running)`n"
    . "   f = tap a key (one letter, or a name like space)     hold f 300 = hold F for 300 ms (block)`n"
    . "   f down / f up = press F / let go of it (stays held in between, e.g. f down, wait 300, f up)`n"
    . "Leave the Key box empty to keep a macro but not bind it."
Gui, Font, s10 cDefault
Gui, Add, Checkbox, x30 y+14 vComboAuto, Clicker combo:
Gui, Add, Edit, x+6 yp-3 w465 vComboSteps
Gui, Font, s9 c444444
Gui, Add, Text, x30 y+4 w590, Doing these moves in order (each within 3 s; ( ) = can be skipped) turns the Clicker on from the 2nd move and back off after the last. Grappling alone does nothing.
Gui, Font, s10 cDefault

; ----- Settings tab (shared by all profiles) -----
Gui, Tab, Settings
; ----- General -----
Gui, Font, s9 bold c1F4E79
Gui, Add, Text, x30 y90 w590, General
Gui, Font, s10 norm cDefault
Gui, Add, Checkbox, x40 y+6 vEnabled Checked%Enabled%, Keybinds and macros on
Gui, Add, Checkbox, x+24 vLaunchClick Checked%LaunchClick%, Start the Clicker
Gui, Add, Checkbox, x+24 vLaunchMana Checked%LaunchMana%, Start the Mana Overlay
; ----- Movement -----
Gui, Font, s9 bold c1F4E79
Gui, Add, Text, x30 y+16 w590, Movement
Gui, Font, s10 norm cDefault
Gui, Add, Checkbox, x40 y+6 w270 vManaRun Checked%ManaRun%, Backwards mana run (S S, hold S)
Gui, Add, Checkbox, x+10 vManaRunSide Checked%ManaRunSide%, Sideways mana run (A A / D D, hold)
Gui, Add, Checkbox, x40 y+8 vSprintCarry Checked%SprintCarry%, Keep sprinting: W W, hold A/D/S, let go of W (runs switch with W/A/S/D)
Gui, Add, Checkbox, x40 y+8 w270 vBlockRun Checked%BlockRun%, Block Run (sprint + block key)
Gui, Add, Checkbox, x+10 vCastRun Checked%CastRun%, Cast Run (sprint + left-click a spell)
Gui, Add, Text, x40 y+10, Dash key (a dash during a run goes the way you hold):
Gui, Add, Hotkey, x+8 yp-3 w80 vDashKey, %DashKey%
; ----- Screen & cooldowns -----
Gui, Font, s9 bold c1F4E79
Gui, Add, Text, x30 y+16 w590, Screen && cooldowns
Gui, Font, s10 norm cDefault
Gui, Add, Checkbox, x40 y+6 vScreenDetect Checked%ScreenDetect%, Screen detection: inventory open pauses the Clicker, and it sees which slot is equipped
Gui, Add, Checkbox, x40 y+8 vCdShow Checked%CdShow%, Cooldown numbers over the hotbar (cooldowns are set on the Hotbar tab)
Gui, Add, Button, x40 y+8 w150 gCalibrate, Calibrate screen...
Gui, Add, Text, x+10 yp+5 w420 vScrStatus c444444, (shows what it sees while you're in Roblox)
Gui, Add, Checkbox, x40 y+12 vPbTrack Checked%PbTrack%, Perfect block cooldown (left of the hotbar). Key:
Gui, Add, Hotkey, x+8 yp-3 w60 vPbKey, %PbKey%
Gui, Add, Edit, x+8 w40 vPbCd, %PbCd%
Gui, Add, Text, x+4 yp+3, seconds
Gui, Add, Checkbox, x40 y+10 vVertoTrack Checked%VertoTrack%, Verto: its cooldown, and it resets your weapon moves
Gui, Add, Button, x40 y+6 w190 gVertoSpot, Set Verto's inventory spot...
Gui, Add, Button, x+8 w190 gGateSpot, Set Gate's inventory spot...
Gui, Font, s9 c444444
Gui, Add, Text, x+10 yp+5 w190, (only if you keep it in your inventory)
Gui, Font, s10 cDefault
; ----- Other -----
Gui, Font, s9 bold c1F4E79
Gui, Add, Text, x30 y+16 w590, Other
Gui, Font, s10 norm cDefault
Gui, Add, Checkbox, x40 y+6 vDebugBeeps Checked%DebugBeeps%, Debug beeps (low = W W seen, high = sprint restarted / run started, long = released)
Gui, Font, s9 c444444
Gui, Add, Text, x30 y+14 w590, These settings are shared by all profiles. Chat (/ or [) pauses keybinds and macros`; ] Enter or Esc turns them back on.
Gui, Font, s10 cDefault

Gui, Tab
Gui, Add, Button, xm y638 w160 Default gApply, Save && apply
Gui, Add, Text, x+12 yp+4 w330 vStatus c1E8449,
Gui, Add, Button, x+8 yp-4 w100 gUpdateNow, Update

Menu, Tray, Add
Menu, Tray, Add, Open keybinds window, ShowWindow
Menu, Tray, Default, Open keybinds window

active := [], bindOf := {}, macroOf := {}
clickerPID := 0, manaPID := 0, watchPID := 0
slotKeyTick := 0, watchSel := -1
GroupAdd, RobloxWin, ahk_exe RobloxPlayerBeta.exe
Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
Hotkey, ~*RButton, SnapRClick         ; right click with a spell = a snap: the next left click (cancel) stays a plain click
Hotkey, IfWinActive
SetTimer, LeftStuckWatch, 250         ; safety net: left click stuck down outside Roblox
FillProfileList()
LoadProfile(curProf)
Gui, Show, AutoSize, Roblox Keybinds
Gosub, Apply
OnMessage(0x5558, "WatchMsg")        ; ScreenWatch.ahk: inventory open? which slot is equipped?
OnMessage(0x5563, "GateTyping")      ; ScreenWatch.ahk: you're typing a Gate place (1) / done (0)
return

ShowWindow:
Gui, Show
return

GuiClose:
Gui, Hide
TrayTip, Roblox Keybinds, Still running. Double-click the tray icon to open the window again.,, 1
return

; ================= Macros tab: list + editor =================
; Fill the list from MacName/MacKey/MacSteps and select one (0 = none)
MacFill(sel) {
    global
    Gui, ListView, MacList
    LV_Delete()
    Loop, %macCount%
        LV_Add("", MacName%A_Index%, MacKey%A_Index%, MacSteps%A_Index%)
    MacSelect(sel)
}

MacSelect(i) {
    global
    macSel := i
    Gui, ListView, MacList
    if (i) {
        LV_Modify(0, "-Select")
        LV_Modify(i, "Select Focus Vis")
    }
    GuiControl,, MEName, % i ? MacName%i% : ""
    GuiControl,, MEKey, % i ? MacKey%i% : ""
    GuiControl,, MESteps, % i ? MacSteps%i% : ""
    for _, c in ["MEName", "MEKey", "MESteps"]
        GuiControl, % i ? "Enable" : "Disable", %c%
}

MacPick:
if (A_GuiEvent = "Normal" || A_GuiEvent = "I") {
    r := LV_GetNext()
    if (r && r != macSel)
        MacSelect(r)
}
return

MacEdit:                                   ; typing in the editor updates that macro right away (Save && apply binds it)
if (!macSel)
    return
GuiControlGet, v,, %A_GuiControl%
f := {MEName: "MacName", MEKey: "MacKey", MESteps: "MacSteps"}[A_GuiControl]
%f%%macSel% := v
Gui, ListView, MacList
LV_Modify(macSel, "", MacName%macSel%, MacKey%macSel%, MacSteps%macSel%)
return

MacNew:
macCount++
MacName%macCount% := "Macro " macCount, MacKey%macCount% := "", MacSteps%macCount% := ""
MacFill(macCount)
GuiControl, Focus, MEName
return

MacDel:
if (!macSel)
    return
nm := MacName%macSel%
MsgBox, 0x24, Delete macro, Delete "%nm%"?
IfMsgBox, No
    return
i := macSel
while (i < macCount) {                     ; move the ones after it up
    j := i + 1
    MacName%i% := MacName%j%, MacKey%i% := MacKey%j%, MacSteps%i% := MacSteps%j%
    i++
}
MacName%macCount% := "", MacKey%macCount% := "", MacSteps%macCount% := ""
macCount--
MacFill(Min(macSel, macCount))
return

; ================= Update from GitHub =================
; Downloads the newest version from GitHub and copies the scripts over these ones. Your .ini files (profiles,
; calibration, settings) and logs are never touched. No Git or GitHub account needed (the repo is public).
UpdateNow:
updRepo := "d6ze/rogue-lineage-macro"
if InStr(FileExist(A_ScriptDir "\.git"), "D") {
    MsgBox, 0x34, Update, This folder is a Git clone (the copy you make changes in).`nUpdating would overwrite your files with the version on GitHub`, including changes you haven't pushed.`n`nUse git pull instead. Update anyway?
    IfMsgBox, No
        return
}
GuiControl,, Status, Checking GitHub...
updSha := LatestSha(updRepo)
if (updSha = "") {
    GuiControl,, Status,
    MsgBox, 0x30, Update, Couldn't reach GitHub. Check your internet and try again.
    return
}
IniRead, haveSha, %iniFile%, General, updateSha, %A_Space%
if (updSha = haveSha) {
    GuiControl,, Status, Already up to date.
    return
}
GuiControl,, Status,
MsgBox, 0x24, Update, There's a new version on GitHub. Download it and restart?`n`nYour profiles`, settings and calibration are kept.
IfMsgBox, No
    return
GuiControl,, Status, Downloading...
updZip := A_Temp "\rlm_update.zip", updDir := A_Temp "\rlm_update"
FileDelete, %updZip%
FileRemoveDir, %updDir%, 1
UrlDownloadToFile, https://github.com/%updRepo%/archive/%updSha%.zip, %updZip%
if (ErrorLevel || !FileExist(updZip)) {
    GuiControl,, Status,
    MsgBox, 0x10, Update, The download failed. Nothing was changed.
    return
}
GuiControl,, Status, Unpacking...
RunWait, powershell -NoProfile -ExecutionPolicy Bypass -Command "Expand-Archive -LiteralPath '%updZip%' -DestinationPath '%updDir%' -Force",, Hide
updSrc := ""
Loop, Files, %updDir%\*, D
    updSrc := A_LoopFileFullPath
if (updSrc = "" || !FileExist(updSrc "\Keybinds.ahk")) {
    GuiControl,, Status,
    MsgBox, 0x10, Update, The download didn't look right (no Keybinds.ahk in it). Nothing was changed.
    return
}
updN := 0, updBad := ""
Loop, Files, %updSrc%\*, FR
{
    rel := SubStr(A_LoopFileFullPath, StrLen(updSrc) + 2)
    if (A_LoopFileExt = "ini" || RegExMatch(rel, "i)_log\.txt$") || rel = ".gitignore")
        continue                                   ; never touch settings or logs
    dest := A_ScriptDir "\" rel
    SplitPath, dest,, destDir
    FileCreateDir, %destDir%
    FileCopy, %A_LoopFileFullPath%, %dest%, 1
    if (ErrorLevel)
        updBad .= "`n" rel
    else
        updN++
}
FileDelete, %updZip%
FileRemoveDir, %updDir%, 1
if (updBad != "") {
    GuiControl,, Status,
    MsgBox, 0x30, Update, Updated %updN% files`, but these couldn't be replaced:%updBad%`n`nClose anything that has them open and press Update again.
    return
}
IniWrite, %updSha%, %iniFile%, General, updateSha
Gui, Submit, NoHide
SaveAll()                                          ; keep anything you changed in this window
MsgBox, 0x40, Update, Updated (%updN% files). Restarting with the new version...
Reload                                             ; closes the helpers too; the new Keybinds starts the new ones
return

; The newest commit on GitHub ("" if GitHub can't be reached)
LatestSha(repo) {
    try {
        h := ComObjCreate("WinHttp.WinHttpRequest.5.1")
        h.Open("GET", "https://api.github.com/repos/" repo "/commits/main", false)
        h.SetRequestHeader("User-Agent", "rogue-lineage-macro")
        h.SetRequestHeader("Accept", "application/vnd.github.sha")
        h.Send()
        if (h.Status != 200)
            return ""
        sha := Trim(h.ResponseText, " `r`n")
        return RegExMatch(sha, "^[0-9a-f]{40}$") ? sha : ""
    } catch
        return ""
}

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
    Loop, %macCount% {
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
Loop, %macCount% {
    name := MacName%A_Index% != "" ? MacName%A_Index% : "Macro " A_Index
    stepsText := MacSteps%A_Index%
    Loop, Parse, stepsText, `,
    {
        st := Trim(A_LoopField)
        if (st = "" || RegExMatch(st, "i)^(wait|click|spam)\s*\d+$") || st = "clicker on" || StrLen(st) = 1
            || RegExMatch(st, "i)^hold\s+\S+\s+\d+$|^\S+\s+(down|up)$") || (SlotFor(st) = "" && GetKeyName(st) != ""))
            continue
        if (SlotFor(st) = "")
            problems .= name ": """ st """ isn't on your Hotbar tab`n"
    }
}

SaveAll()
StartStopHelpers()
SlotUsed("")                      ; start fresh: Clicker not paused by an equipped move
SetRunKeys(ManaRun || ManaRunSide || SprintCarry)
SetDashKey(DashKey)
MoveKeys(true)
SetSlotGuards()
WatchReload()                     ; ScreenWatch reads the saved settings again
watchSel := -1                    ; and its next "equipped slot" counts even if it's the same as before
if (!ScreenDetect) {
    SetInv(2)                     ; tell the Clicker screen detection is off (backtick pauses it again)
    ScreenStatus("Off")
}
FormatTime, now,, h:mm:ss tt
GuiControl,, Status, Profile "%curProf%" saved %now%
if (problems != "")
    MsgBox, 48, Roblox Keybinds, Saved, but check these:`n`n%problems%
return

; ================= What the keys do =================
BindPressed:
slot := SlotFor(bindOf[A_ThisHotkey])
if (slot != "") {
    Log("bind " A_ThisHotkey " -> sends " slot)
    if IsNoClick(slot)
        GuardStop()               ; stop the Clicker BEFORE the game equips it
    Send {%slot%}
    SlotUsed(slot)
}
return

MacroPressed:
idx := macroOf[A_ThisHotkey]
steps := MacSteps%idx%
Log("MACRO " A_ThisHotkey " start: " steps)
SendMode Event                    ; how the original kick macro sent keys (the game catches these reliably)
SetKeyDelay, 10, -1
Loop, Parse, steps, `,
{
    st := Trim(A_LoopField)
    if (st = "")
        continue
    Log("  step: " st)
    if RegExMatch(st, "i)^wait\s*(\d+)$", w)
        Sleep, %w1%
    else if RegExMatch(st, "i)^click\s*(\d+)$", c) {
        WatchClick()
        SendMode Input
        DllCall("Winmm.dll\timeBeginPeriod", "UInt", 1)   ; precise 1ms sleeps, only during the clicks
        clT0 := A_TickCount, clMax := 0
        Loop, %c1% {
            clT1 := A_TickCount
            Click
            Sleep, 1                  ; AutoHotkey's own Sleep keeps the mouse/keyboard responsive
            clMax := Max(clMax, A_TickCount - clT1)
        }
        Log("  " c1 " clicks took " (A_TickCount - clT0) " ms (longest gap " clMax " ms)")
        DllCall("Winmm.dll\timeEndPeriod", "UInt", 1)
        SendMode Event
    }
    else if RegExMatch(st, "i)^spam\s*(\d+)$", sp) {
        WatchClick()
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
        if IsNoClick(slot)
            GuardStop()
        SendRaw, %slot%
        SlotUsed(slot)
    }
    else if RegExMatch(st, "i)^hold\s+(\S+)\s+(\d+)$", h) {   ; hold f 300 = hold F for 300 ms (block)
        h1 := Format("{:L}", h1)          ; a capital F would be sent as Shift+F (Shift = shift lock in Roblox)
        Send {Blind}{%h1% down}
        Sleep, %h2%
        Send {Blind}{%h1% up}
    }
    else if RegExMatch(st, "i)^(\S+)\s+(down|up)$", h) {        ; f down / f up = press or let go (stays held between)
        h1 := Format("{:L}", h1)
        Send {Blind}{%h1% %h2%}
    }
    else if (StrLen(st) = 1) {
        if st is alpha
            st := Format("{:L}", st)      ; F -> f: a capital letter is sent as Shift+letter, and Shift = shift lock in Roblox
        SendRaw, %st%             ; a single key typed directly (a quick tap)
    }
    else if (GetKeyName(st) != "")
        Send {Blind}{%st%}        ; a key by name: space, shift, tab... (a quick tap)
}
Log("MACRO " A_ThisHotkey " done")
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
;
; HOW THE KEYS ARE CAUGHT (new, Dec 18): plain hotkeys that SetRunKeys() switches on / off, no "#If <expression>".
; With an #If expression, Windows waits on this script for every W/A/S/D press to check the condition - if the script
; is busy that moment, all input hitches (up to a 1 s freeze). The conditions now live inside the handlers instead.
; OLD VERSION (to go back: delete the RunKeys* section below and remove the /* and */ lines around this block):
/*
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
*/

; Presses: caught everywhere (pass straight through, ~), acted on only in Roblox. They must exist everywhere: W's
; release hotkey below blocks, and AutoHotkey would also swallow the W PRESS wherever no press hotkey exists
; (that broke typing W outside Roblox).
RunKeysDown:
if WinActive("ahk_exe RobloxPlayerBeta.exe")
    RunKeyDown(SubStr(A_ThisHotkey, 4))  ; "~$*w" -> "w"
return

; Releases: caught everywhere (you may let go after tabbing out), only acted on if the run system is tracking the key
RunKeysUp:
rkK := SubStr(A_ThisHotkey, 4, 1)       ; "~$*a up" -> "a"
if (held[rkK] || runActive)
    RunKeyUp(rkK)
return

; No ~ on W's release: the script decides whether the game gets it (it doesn't while a run is going).
; Not tracking W right now = hand the release straight back to the game.
RunKeysWUp:
if (!runActive && A_TickCount < crWUntil) {
    ; a Cast Run just started the sprint: your own 2nd W tap would let go of W and end it - hold the release back
    Log("w up held back (Cast Run just started the sprint)")
    SetTimer, CastRunWRelease, % -(crWUntil - A_TickCount + 10)
    return
}
if (held["w"] || runActive)
    RunWUp()
else
    Send {Blind}{w up}
return

; End of the hold-back: if you really let go of W, release it now
CastRunWRelease:
if (!runActive && !GetKeyState("w", "P") && held["w"]) {
    Log("w really let go after the Cast Run")
    RunWUp()
}
return

SetRunKeys(on) {
    static made := false
    if (!on && !made)
        return
    st := on ? "On" : "Off"
    for _, k in ["w", "a", "s", "d"]
        Hotkey, ~$*%k%, RunKeysDown, %st%
    for _, k in ["a", "s", "d"]
        Hotkey, ~$*%k% up, RunKeysUp, %st%
    Hotkey, $*w up, RunKeysWUp, %st%
    made := true
}

RunKeyDown(k) {
    global
    if (held[k])                        ; holding a key repeats it: only the first press counts
        return
    held[k] := true
    Log(k " down" (runActive ? " (run on, arrow " runArrow ")" : ""))
    if (k = "w") {
        wDownTick := A_TickCount
        MoveKeys()                      ; Cast Run: holding W counts now
        wTaps := wTaps + 1
        SetTimer, RunResetW, -350       ; W W within 350 ms = sprint
        if (wTaps >= 2 && !sprinting) {
            sprinting := true
            sprintTick := A_TickCount
            DebugBeep("low")            ; W W seen
            MoveKeys()                  ; Block Run / Cast Run can work now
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
    Log(k " up" (runActive ? " (run on)" : ""))
    if (runActive)
        RunUpdateDir()
    else
        ReleaseStrayArrows()
}

RunWUp() {
    global
    held["w"] := false
    wUpTick := A_TickCount               ; (Cast Run: a click right after this is in the gap of your W W)
    MoveKeys()
    carry := SprintCarry && sprinting && (held["a"] || held["s"] || held["d"])
    if (carry && !runActive && SpellInHand()) {
        ; a spell in hand: you're casting, not running. Keep sprinting would restart the sprint (W up, W down x2 +
        ; Up arrow) right in the middle of the cast and break it - so it doesn't kick in with a spell equipped.
        carry := false
        Log("w up: keep sprinting skipped (" Trim(Hot%eqSlot%) " in hand)")
    } else
        Log("w up: " (runActive ? "run on, kept W held" : carry ? "keep sprinting" : "passed to game"))
    if (runActive) {                    ; run going: the game doesn't get the release, the run keeps W held
        RunUpdateDir()
        return
    }
    if (carry) {
        RunStart(true)                  ; keep sprinting in the direction you're holding
        RunUpdateDir()
        return
    }
    Send {Blind}{w up}                  ; normal W release
    sprinting := false
    MoveKeys()
    ReleaseStrayArrows()
}

; Start a run. fromSprint: you were sprinting and let go of W (the game sees that release, so restart the sprint
; instantly with two W re-presses). Otherwise (mana run): tap W, hold W. Both then tap Up, like the original macros.
RunStart(fromSprint) {
    global runActive, runArrow
    Critical                            ; finish these presses before anything else (a key release, the 50 ms check) runs
    runActive := true, runArrow := ""
    DashKeys(true)
    MoveKeys()
    Log("RUN START (" (fromSprint ? "from sprint" : "mana run") ")")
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
    Critical                            ; never let a run end halfway through switching arrows (that left Down stuck)
    if (!held["w"] && !held["a"] && !held["s"] && !held["d"]) {
        RunEnd()
        return
    }
    want := held["w"] ? "Up" : (held["s"] ? "Down" : "")
    if (want = runArrow)
        return
    Log("  arrow " (runArrow = "" ? "none" : runArrow) " -> " (want = "" ? "none" : want))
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
    Critical
    Log("RUN END (released " (runArrow = "" ? "" : runArrow " + ") "W)")
    SetTimer, RunWatch, Off
    DashKeys(false)
    for _, a in ["Up", "Down"]          ; let go of both arrows if either is down, whatever runArrow says
        if (a = runArrow || GetKeyState(a))
            Send {%a% up}
    Send {w up}
    runActive := false, runArrow := "", sprinting := false
    MoveKeys()
    DebugBeep("end")                    ; run over, W released
}

RunResetW:
wTaps := 0
return

; No run going, but the game still has an arrow down that you aren't pressing yourself? Let go of it.
ReleaseStrayArrows() {
    Critical
    for _, a in ["Up", "Down"]
        if (GetKeyState(a) && !GetKeyState(a, "P")) {
            Send {%a% up}
            Log("released a stuck " a " arrow")
        }
}

; ----- Dash during a run -----
; During a run the game sees W held, so a dash would go forward. When you press your dash key during a run and you're NOT
; really holding W, the script lets go of W (and the arrow) first, sends the dash, then restarts the run (the game saw W
; released, so it needs the same instant W re-press as "keep sprinting"). If you ARE holding W, it just dashes (forward).
; OLD VERSION: the dash hotkeys lived under an #If expression (to go back, restore these 2 lines and the old SetDashKey):
;   #If (runActive && WinActive("ahk_exe RobloxPlayerBeta.exe"))
;   #If
; NEW: the dash hotkeys exist only in Roblox and are switched on when a run starts and off when it ends (DashKeys).
SetDashKey(key) {
    global dashOn, runActive
    Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
    if (dashOn != "") {
        Hotkey, $*%dashOn%, Off, UseErrorLevel
        Hotkey, ~$*%dashOn% up, Off, UseErrorLevel
    }
    dashOn := ""
    if (key != "") {
        Hotkey, $*%key%, RunDash, Off UseErrorLevel           ; created switched off: a run switches it on
        if !ErrorLevel {
            Hotkey, ~$*%key% up, RunDashUp, Off UseErrorLevel
            dashOn := key
        }
    }
    Hotkey, IfWinActive
    DashKeys(runActive)
}

DashKeys(on) {
    global dashOn
    if (dashOn = "")
        return
    st := on ? "On" : "Off"
    Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
    Hotkey, $*%dashOn%, %st%, UseErrorLevel
    Hotkey, ~$*%dashOn% up, %st%, UseErrorLevel
    Hotkey, IfWinActive
}

RunDash:
Critical
if (dashing)                            ; holding the dash key repeats it: only the first press counts
    return
dashing := true
Log("dash during run" (GetKeyState("w", "P") ? " (W held: plain dash)" : ""))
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
Critical
if (!runActive) {
    SetTimer, RunWatch, Off
    return
}
if (!WinActive("ahk_exe RobloxPlayerBeta.exe")) {
    Log("run ended: left Roblox")
    for k_ in held
        held[k_] := false
    RunEnd()
    return
}
for k_, v_ in held
    if (v_ && !GetKeyState(k_, "P")) {
        Log("missed release of " k_ " (caught by the 50 ms check)")
        held[k_] := false
    }
RunUpdateDir()
return

; ----- Chat pause -----
#IfWinActive, ahk_exe RobloxPlayerBeta.exe
~/::
~[::
Log("chat open: hotkeys paused")
Suspend on
return
~]::
~Enter::
~Esc::
Suspend off
Log("chat closed: hotkeys back on")
return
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
    d.noclick := AllSpells()          ; every profile starts with: no auto clicking with any spell out
    d.snaps := "Gate, Snarvindur, Gelidus"   ; the spells most people snap (the "All snappable" button adds the rest)
    return d
}

; Put a profile's saved settings (or its built-in defaults) into the window
LoadProfile(prof) {
    global
    local d, v, c
    d := Defaults(prof)
    Loop, 12 {
        v := IniGet("P " prof " Hotbar", "slot" A_Index, Val(d.hot[A_Index]))
        GuiControl,, Hot%A_Index%, %v%
        c := CdFor(v)
        GuiControl,, CdN%A_Index%, % CdText(c[1])
        GuiControl,, CdS%A_Index%, % CdText(c[2])
    }
    v := IniGet("P " prof " Hotbar", "noClicker", Val(d.noclick))
    GuiControl,, NoClick, %v%
    v := IniGet("P " prof " Hotbar", "snaps", Val(d.snaps))
    GuiControl,, SnapList, %v%
    Loop, %bindRows% {
        v := IniGet("P " prof " Bind" A_Index, "key", Val(d.bkey[A_Index]))
        GuiControl,, BindKey%A_Index%, %v%
        v := IniGet("P " prof " Bind" A_Index, "move", Val(d.bmove[A_Index], "(none)"))
        BindSel%A_Index% := v
    }
    ; macros: as many as saved ("count"); older saves had fixed rows, so then keep up to the last filled one
    IniRead, n, %iniFile%, P %prof% Macros, count, %A_Space%
    if (n = "") {
        n := 0
        Loop, 50 {
            i := A_Index
            nm := IniGet("P " prof " Macro" i, "name", Val(d.mname[i]))
            ks := IniGet("P " prof " Macro" i, "key", Val(d.mkey[i]))
            st := IniGet("P " prof " Macro" i, "steps", Val(d.msteps[i]))
            if (nm != "" || ks != "" || st != "")
                n := i
        }
    }
    macCount := 0
    Loop, %n% {
        i := A_Index
        nm := IniGet("P " prof " Macro" i, "name", Val(d.mname[i]))
        ks := IniGet("P " prof " Macro" i, "key", Val(d.mkey[i]))
        st := IniGet("P " prof " Macro" i, "steps", Val(d.msteps[i]))
        if (nm = "" && ks = "" && st = "")
            continue                                 ; drop empty old rows
        macCount++
        MacName%macCount% := nm, MacKey%macCount% := ks, MacSteps%macCount% := st
    }
    MacFill(macCount ? 1 : 0)
    ; Clicker combo (per profile; older saves had one shared combo in [General])
    IniRead, gAuto, %iniFile%, General, comboAuto, 1
    IniRead, gSteps, %iniFile%, General, comboSteps, Grapple > (Snarvindur) > Owl Slash > Shadowrush
    v := IniGet("P " prof " Combo", "on", gAuto)
    GuiControl,, ComboAuto, %v%
    ComboAuto := v
    v := IniGet("P " prof " Combo", "steps", gSteps)
    GuiControl,, ComboSteps, %v%
    ComboSteps := v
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
    IniWrite, %BlockRun%, %iniFile%, General, blockRun
    IniWrite, %CastRun%, %iniFile%, General, castRun
    IniWrite, %CastRunLock%, %iniFile%, General, castRunLock
    IniWrite, %CastRunAfter%, %iniFile%, General, castRunAfter
    IniWrite, %DebugBeeps%, %iniFile%, General, debugBeeps
    IniWrite, %DashKey%, %iniFile%, General, dashKey
    IniWrite, %PbKey%, %iniFile%, General, pbKey
    IniWrite, %PbCd%, %iniFile%, General, pbCd
    IniWrite, %PbTrack%, %iniFile%, General, pbTrack
    IniWrite, %VertoTrack%, %iniFile%, General, vertoTrack
    IniWrite, %ScreenDetect%, %iniFile%, General, screenDetect
    IniWrite, %CdShow%, %iniFile%, General, cdShow
    Loop, 12 {                                    ; cooldowns are saved by move name (shared by all profiles)
        if (Trim(Hot%A_Index%) = "")
            continue
        cdTable[Trim(Hot%A_Index%)] := [CdMs(CdN%A_Index%), CdMs(CdS%A_Index%)]
        IniWrite, % CdText(cdTable[Trim(Hot%A_Index%)][1]) "," CdText(cdTable[Trim(Hot%A_Index%)][2]), %iniFile%, Cooldowns, % Trim(Hot%A_Index%)
    }
    IniWrite, %profList%, %iniFile%, General, profiles
    IniWrite, %curProf%, %iniFile%, General, current
    Loop, 12
        IniWrite, % Hot%A_Index%, %iniFile%, %p% Hotbar, slot%A_Index%
    IniWrite, %NoClick%, %iniFile%, %p% Hotbar, noClicker
    IniWrite, %SnapList%, %iniFile%, %p% Hotbar, snaps
    Loop, %bindRows% {
        IniWrite, % BindKey%A_Index%, %iniFile%, %p% Bind%A_Index%, key
        IniWrite, % BindMove%A_Index%, %iniFile%, %p% Bind%A_Index%, move
    }
    IniRead, oldN, %iniFile%, %p% Macros, count, 50
    IniWrite, %macCount%, %iniFile%, %p% Macros, count
    IniWrite, %ComboAuto%, %iniFile%, %p% Combo, on
    IniWrite, %ComboSteps%, %iniFile%, %p% Combo, steps
    Loop, %macCount% {
        IniWrite, % MacName%A_Index%, %iniFile%, %p% Macro%A_Index%, name
        IniWrite, % MacKey%A_Index%, %iniFile%, %p% Macro%A_Index%, key
        IniWrite, % MacSteps%A_Index%, %iniFile%, %p% Macro%A_Index%, steps
    }
    i := macCount
    while (i < oldN || i < 4) {                    ; deleted macros: remove their old sections
        i++
        IniDelete, %iniFile%, %p% Macro%i%
    }
}

DeleteProfileData(prof) {
    global iniFile, bindRows
    IniDelete, %iniFile%, P %prof% Hotbar
    Loop, %bindRows%
        IniDelete, %iniFile%, P %prof% Bind%A_Index%
    IniRead, n, %iniFile%, P %prof% Macros, count, 50
    Loop, % Max(n, 4)
        IniDelete, %iniFile%, P %prof% Macro%A_Index%
    IniDelete, %iniFile%, P %prof% Macros
    IniDelete, %iniFile%, P %prof% Combo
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
    watchPID   := Helper(ScreenDetect || CdShow, watchPath, watchPID)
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
    Log("clicker on")
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5555, 1,,, Clicker.ahk ahk_class AutoHotkey
}

OnQuit() {
    global clickerPID, manaPID, watchPID
    if (watchPID)
        Process, Close, %watchPID%
    SetInv(2, true)
    if (clickerPID)
        Process, Close, %clickerPID%
    if (manaPID)
        Process, Close, %manaPID%
}

; A hotbar key whose move is on the "no clicker" list (Snarvindur ...): Keybinds holds the key back, stops the Clicker,
; and only then lets the game have the key, so no auto click can land after the move is equipped (backfire).
; Apply turns these on for exactly those keys (and turns off the plain ~ key for them).
SlotGuard:
gk := SubStr(A_ThisHotkey, 2)           ; "$-" -> "-"
GuardStop()
SendInput {Blind}{%gk%}
SlotUsed(gk)
return

; Ask the Clicker to pause and WAIT until it has (it answers once it's stopped; gives up after 30 ms)
GuardStop() {
    static f := 0
    if (!f)
        DllCall("QueryPerformanceFrequency", "Int64*", f)
    DllCall("QueryPerformanceCounter", "Int64*", t0)
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    SendMessage, 0x5556, 1,,, Clicker.ahk ahk_class AutoHotkey,,,, 30
    r := ErrorLevel
    DllCall("QueryPerformanceCounter", "Int64*", t1)
    Log("Clicker stopped before the no-clicker move: waited " Round((t1 - t0) * 1000 / f, 1) " ms" (r = "FAIL" ? " (Clicker didn't answer)" : ""))
    BlockClicks()
}

; For BlockMs after a no-clicker move is equipped, your left clicks don't reach the game (a reflex click from spamming
; the move before would otherwise cast / backfire it). A plain hotkey switched on and off - no "#If <expression>",
; which makes Windows wait on the script for every click and can freeze input.
BlockClicks() {
    global BlockMs, blockUntil
    if (BlockMs <= 0)
        return
    blockUntil := A_TickCount + BlockMs
    MoveKeys()
    SetTimer, ClickBlockEnd, % -BlockMs
}

ClickBlockEnd:
MoveKeys()
return

; ===== Block Run / Cast Run (Settings tab) =====
; Sprinting (W W, W held) or in a mana run, the game would drop the run when you block or cast. Instead:
;   Block Run: your block key (the perfect block key) = W up, W down, W up, block key down, W down - super fast
;   Cast Run:  left click with a spell in hand        = W up, W down, W up, click, W down
; Plain hotkeys that MoveKeys() switches on only while they can apply (no "#If <expression>": those freeze input).
Moving() {
    global sprinting, held, runActive
    return (sprinting && held["w"]) || runActive
}

SpellInHand() {
    global
    local list
    static spells := ""
    if !IsObject(spells) {
        spells := {}, list := AllSpells()
        Loop, Parse, list, `,
            spells[Trim(A_LoopField)] := true
    }
    return eqSlot && spells.HasKey(Trim(Hot%eqSlot%))
}

; Switch the Block Run key and the left-click hotkey on / off to match what's going on right now
MoveKeys(force := false) {
    global BlockRun, CastRun, PbKey, brKey, blockUntil, crLockUntil, runActive, sprinting, sprintTick, CastRunAfter
    static lastB := -1, lastL := -1
    b := BlockRun && PbKey != "" && Moving()
    ; the click hotkey is only on when Cast Run would act: a fresh sprint's click reaches the game untouched
    l := (A_TickCount < blockUntil) || (A_TickCount < crLockUntil) || (CastRun && SpellInHand())
    if (force || brKey != PbKey) {                  ; block key changed in Settings: move the hotkey
        Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
        if (brKey != "") {
            Hotkey, $*%brKey%, Off, UseErrorLevel
            Hotkey, ~$*%brKey% up, Off, UseErrorLevel
        }
        brKey := ""
        if (PbKey != "") {
            Hotkey, $*%PbKey%, BlockRunKey, Off UseErrorLevel
            if !ErrorLevel {
                Hotkey, ~$*%PbKey% up, BlockRunKeyUp, Off UseErrorLevel
                brKey := PbKey
            }
        }
        Hotkey, IfWinActive
        lastB := -1
    }
    Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
    if (b != lastB && brKey != "") {
        Hotkey, $*%brKey%, % b ? "On" : "Off", UseErrorLevel
        Hotkey, ~$*%brKey% up, % b ? "On" : "Off", UseErrorLevel
        lastB := b
    }
    if (l != lastL) {
        Hotkey, *LButton, LeftClickKey, % l ? "On" : "Off"
        Hotkey, *LButton Up, LeftClickKeyUp, % l ? "On" : "Off"
        lastL := l
    }
    Hotkey, IfWinActive
}

BlockRunKey:
if (fHeld)                               ; holding the key repeats it: only the first press counts
    return
fHeld := true
if (!Moving()) {                         ; the run ended a moment ago: just block
    SendInput {Blind}{%brKey% down}
    return
}
Log("BLOCK RUN" (runActive ? " (run, arrow " (runArrow = "" ? "none" : runArrow) ")" : ""))
RunTrick("block")
return

; Block / cast without losing the sprint or run - in any direction.
; W up, W down, W up, (block key down / click), W down = the game sees W W again and keeps you sprinting.
; In a mana run (backwards / sideways) the direction arrow is let go first and put back after, like a run restart,
; or the run would come out of it going forward.
RunTrick(kind) {
    global runActive, runArrow, brKey, held, crHold
    Critical
    if (kind = "block") {
        if (runActive && runArrow != "")
            Send {%runArrow% up}
        Send {Blind}{w up}{w down}{w up}
        Send {Blind}{%brKey% down}
        Send {Blind}{w down}
    } else {
        ; the Assist Tool's timing: W up, W down, 1 ms, W up, 1 ms, click DOWN, 10 ms, W down
        ; (the click is let go when you let go of the mouse button)
        Send {Blind}{w up}{w down}
        Spin(1)
        Send {Blind}{w up}
        Spin(1)
        Send {Blind}{LButton down}
        crHold := true
        Spin(10)
        Send {Blind}{w down}
        if (!GetKeyState("LButton", "P")) {   ; you already let go of the mouse (during the wait)
            Spin(10)
            Send {Blind}{LButton up}
            crHold := false
        }
        if (runActive) {
            ; in a run, like the Assist Tool: the arrow is NOT let go first. After the cast: not holding W = a 10 ms Up tap;
            ; running backwards = Down let go, 15 ms, pressed again
            if (!held["w"]) {
                Send {Up down}
                Spin(10)
                Send {Up up}
                if (runArrow = "Up")
                    runArrow := ""
            }
            if (runArrow = "Down") {
                Send {Down up}
                Sleep 15
                Send {Down down}
            }
        }
        return
    }
    if (runActive) {
        Sleep 10
        Send {Up}                        ; same as starting a run
        runArrow := ""
        RunUpdateDir()                   ; back to the direction you're holding (Down for S, Up for W, none sideways)
    }
}

BlockRunKeyUp:                           ; (~: the game gets your real release of the key)
fHeld := false
return

; The left-click hotkey (only on while Cast Run can apply or the no-clicker click block is running)
LeftClickKey:
; This hotkey keeps your click from the game and the Clicker. Tell the Clicker you're holding the button anyway,
; so it can start clicking the moment you switch to a clicker move while still holding (Snarvindur -> Owl Slash).
; (Only your real button: GetKeyState P ignores the Clicker's own clicks.)
if (GetKeyState("LButton", "P")) {
    kbSent := true
    TellClickerHeld(1)
}
if (A_TickCount < blockUntil) {          ; first: a no-clicker move was just equipped (no Snarvindur M1, not even a Cast Run)
    Log("BLOCKED a left click (no-clicker move just equipped)")
    return
}
if (A_TickCount < snapUntil && eqSlot = snapSlot) {
    ; you right-clicked (snapped) this spell: this left click cancels the snap - a plain click, no Cast Run
    snapUntil := 0
    Log("left click after snapping " Trim(Hot%eqSlot%) ": plain click (cancel), no Cast Run")
    SendInput {Blind}{LButton down}
    passDown := true
    return
}
if (A_TickCount < crLockUntil && eqSlot = crLockSlot) {
    ; like the Assist Tool: a 2nd click on the same spell right after a Cast Run would cast again and end the run
    Log("dropped a click on " Trim(Hot%eqSlot%) " (" (A_TickCount - crLockStart) " ms after the Cast Run)")
    crDrop := true
    return
}
; Cast Run = exactly the Rogue Lineage Assist Tool's: a click with a spell in hand while you hold W (or a run is on)
; gets W up, W down, 1 ms, W up, 1 ms, click down, 10 ms, W down. No sprint detection, no waiting - it doesn't
; matter how long you've been sprinting. Not holding W = a plain click.
; (also a click in the gap of your W W: you let go of W less than 150 ms ago - you're mid double-tap)
crGap := !held["w"] && !runActive && (A_TickCount - wUpTick < 150)
if (CastRun && SpellInHand() && (runActive || held["w"] || crGap)) {
    Log("CAST RUN (" Trim(Hot%eqSlot%) ")" (runActive ? " (run, arrow " (runArrow = "" ? "none" : runArrow) ")" : crGap ? " (between your W taps)" : sprinting ? " (sprinting " (A_TickCount - sprintTick) " ms)" : " (holding W)"))
    if (crGap)
        SetTimer, CastRunWCheck, -300    ; the trick leaves W down in the game: if you don't press W again, let go of it
    WatchClick()                         ; cooldown numbers: this click casts the spell
    crLockStart := A_TickCount, crLockUntil := A_TickCount + CastRunLock * 1000, crLockSlot := eqSlot
    if (GetKeyState("g", "P")) {
        ; like the Assist Tool: still holding G (charging mana) blocks the cast - let go of G for you
        ; (your G is ignored until you really let go of it)
        Log("  you're holding G (mana charge): letting go of it")
        Send {Blind}{g up}
        GCut(true)
    }
    RunTrick("cast")
    MoveKeys()
    return
}
SendInput {Blind}{LButton down}           ; nothing applies: a normal click
passDown := true
if (GetKeyState("LButton", "P"))
    Log("left click: normal")
return

LeftClickKeyUp:
if (kbSent) {
    kbSent := false
    TellClickerHeld(0)
}
; ALWAYS let go of the button: the press may have gone straight to the game before this hotkey was on
; (you pressed with a dagger, then switched to a spell while holding). Swallowing that release left
; left click stuck down in Windows - you'd notice when you tabbed out. A release with nothing held does nothing.
if (passDown || crHold)
    Log("left click let go" (crHold ? " (after Cast Run)" : ""))
crDrop := false, crHold := false, passDown := false
SendInput {Blind}{LButton up}
return

; While Cast Run has let go of G for you: your held G's key repeats don't reach the game, until you let go
GCut(on) {
    static made := false
    if (!made) {
        Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
        Hotkey, $*g, GCutDown, Off
        Hotkey, ~$*g up, GCutUp, Off
        Hotkey, IfWinActive
        made := true
    }
    Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
    Hotkey, $*g, % on ? "On" : "Off"
    Hotkey, ~$*g up, % on ? "On" : "Off"
    Hotkey, IfWinActive
}

GCutDown:                                ; a key repeat of the G you're still holding: swallow it
return

GCutUp:
GCut(false)
return

CastRunWCheck:
if (!runActive && !held["w"] && !GetKeyState("w", "P")) {
    Send {Blind}{w up}
    Log("Cast Run: you didn't press W again - let go of it")
}
return

MoveKeysLater:
MoveKeys()
return

SnapRClick:
if (SpellInHand()) {
    snapUntil := A_TickCount + 3000, snapSlot := eqSlot
    Log("right click (snap) with " Trim(Hot%eqSlot%))
}
return

; Outside Roblox, Windows says left click is down but your finger isn't on it: let go of it
LeftStuckWatch:
if (!WinActive("ahk_exe RobloxPlayerBeta.exe") && DllCall("GetAsyncKeyState", "Int", 1, "Short") < 0 && !GetKeyState("LButton", "P")) {
    Send {Blind}{LButton up}
    Log("!! left click was stuck down outside Roblox (you weren't holding it): let go of it"
        . " [passDown " passDown ", crHold " crHold ", kbSent " kbSent "]")
}
return

TellClickerHeld(on) {
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5565, %on%,,, Clicker.ahk ahk_class AutoHotkey
}

; Wait an exact number of ms (Sleep only goes in ~15 ms steps)
Spin(ms) {
    static f := 0
    if (!f)
        DllCall("QueryPerformanceFrequency", "Int64*", f)
    DllCall("QueryPerformanceCounter", "Int64*", t0)
    Loop {
        DllCall("QueryPerformanceCounter", "Int64*", t)
        if ((t - t0) * 1000 / f >= ms)
            break
    }
}

; Is the move in this hotbar slot ("1".."=") on the "no clicker" list?
IsNoClick(slot) {
    global
    local name, item
    name := ""
    Loop, 12
        if (slotKeys[A_Index] = slot)
            name := Trim(Hot%A_Index%)
    if (name = "")
        return false
    Loop, Parse, NoClick, `,
    {
        item := Trim(A_LoopField)
        if (item != "" && item = name)
            return true
    }
    return false
}

; Apply: guarded keys for no-clicker moves, plain pass-through keys for the rest
SetSlotGuards() {
    global slotKeys
    static made := {}
    Loop, 12 {
        k := slotKeys[A_Index]
        nc := IsNoClick(k)
        Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
        Hotkey, ~%k%, % nc ? "Off" : "On"
        Hotkey, IfWinActive, ahk_group RobloxWin
        if (nc) {
            Hotkey, $%k%, SlotGuard, On
            made[k] := true
        } else if (made[k])
            Hotkey, $%k%, Off
        Hotkey, IfWinActive
    }
}

; A hotbar slot was just selected: pause the Clicker if that slot holds a "no clicker" move, otherwise let it resume.
; slot = "" means reset (not paused).
SlotUsed(slot, fromScreen := false) {
    global
    local name, want, item, old
    static lastWant := -1
    if (!fromScreen && slot != "")
        slotKeyTick := A_TickCount, watchSel := -1   ; a key / bind / macro switched slots just now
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
    old := eqSlot, eqSlot := 0
    Loop, 12
        if (slotKeys[A_Index] = slot)
            eqSlot := A_Index
    if (eqSlot != old) {
        MoveKeys()                       ; a spell in hand or not: Cast Run
        ComboClicker(eqSlot ? Trim(Hot%eqSlot%) : "")
    }
    if (eqSlot != old) {                 ; ScreenWatch (cooldown numbers) learns it right away too
        SetTitleMatchMode, 2
        DetectHiddenWindows, On
        PostMessage, 0x5562, %eqSlot%,,, ScreenWatch.ahk ahk_class AutoHotkey
    }
    if (want = lastWant && slot != "")
        return
    Log("slot " (slot = "" ? "reset" : slot) (want ? " (no-clicker move: Clicker paused)" : "") (fromScreen ? " [seen on screen]" : ""))
    if (want && fromScreen)
        BlockClicks()
    lastWant := want
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5556, %want%,,, Clicker.ahk ahk_class AutoHotkey
}

; ----- Combo clicker -----
; ComboSteps = moves in order, separated by ">"; a move in ( ) may be skipped. Default:
;   Grapple > (Snarvindur) > Owl Slash > Shadowrush
; Each move must come within 3 s of the one before. The Clicker turns on (if it's off) at the first move after
; the start that isn't optional (Owl Slash) - so grappling a wall alone does nothing - and goes back off 1.5 s
; after the last move, or right away if you switch to a move that isn't next in the combo.
ComboClicker(name) {
    global ComboAuto, ComboSteps, comboOn, comboEndSeen, comboPos, comboTick
    if (!ComboAuto || name = "")
        return
    steps := [], opt := []
    Loop, Parse, ComboSteps, >
    {
        st := Trim(A_LoopField)
        if (st = "")
            continue
        o := (SubStr(st, 1, 1) = "(" && SubStr(st, 0) = ")")
        steps.Push(o ? Trim(SubStr(st, 2, -1)) : st), opt.Push(o)
    }
    if (steps.Length() < 2)
        return
    onAt := 0                                    ; first required move after the start
    Loop, % steps.Length() - 1
        if (!opt[A_Index + 1]) {
            onAt := A_Index + 1
            break
        }
    if (comboPos && A_TickCount - comboTick > 3000) {   ; too slow: the combo is over
        if (comboOn)
            Gosub, ComboOff
        comboPos := 0
    }
    ; next step: skip optional ones
    found := 0, j := comboPos + 1
    while (j <= steps.Length()) {
        if (steps[j] = name) {
            found := j
            break
        }
        if (!opt[j])
            break
        j++
    }
    if (!found && name = steps[1])               ; started over
        found := 1
    if (!found) {
        if (comboPos)
            Log("combo: " name " isn't next - combo over")
        comboPos := 0
        if (comboOn)
            Gosub, ComboOff
        return
    }
    if (found = 1 && comboOn)
        Gosub, ComboOff
    comboPos := found, comboTick := A_TickCount
    Log("combo: step " found " (" name ")")
    if (onAt && found >= onAt && !comboOn && !comboEndSeen) {
        SetTitleMatchMode, 2
        DetectHiddenWindows, On
        SendMessage, 0x5566, 1,,, Clicker.ahk ahk_class AutoHotkey,,,, 50
        if (ErrorLevel = 1) {                    ; it was off and is on now
            comboOn := true
            Log("combo: Clicker on")
            SetTimer, ComboTimeout, -8000        ; safety: off after 8 s whatever happens
        } else
            Log("combo: Clicker was already on (left alone)")
    }
    if (found = steps.Length()) {                ; last move: give the Clicker 1.5 s to click it
        comboPos := 0
        if (comboOn) {
            comboEndSeen := true
            SetTimer, ComboOff, -1500
        }
    }
}

ComboOff:
SetTimer, ComboOff, Off
SetTimer, ComboTimeout, Off
comboEndSeen := false
if (comboOn) {
    comboOn := false
    Log("combo done: Clicker back off")
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5566, 0,,, Clicker.ahk ahk_class AutoHotkey
}
return

ComboTimeout:
if (comboOn) {
    Log("combo: 8 s safety limit")
    Gosub, ComboOff
}
comboPos := 0
return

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

; ================= Screen detection (Settings tab) =================
; The looking is done by ScreenWatch.ahk (its own script, started by Keybinds), 20 times a second while Roblox is active:
;   - the inventory's thin tan border, left and right, on two rows: all found = inventory open -> the Clicker pauses
;   - one spot on each hotbar slot: the equipped slot turns white -> Keybinds pauses the Clicker for "no clicker" moves
; It used to run inside Keybinds, but copying the screen can take 30-250 ms, which held up macros and the runs.
; What's left here: Calibrate (where to look, saved in Keybinds.ini [Screen]) and the messages to / from ScreenWatch.
; The inventory border colour, about RGB 230 171 113
Tan(c) {
    if c is not integer
        return false
    return Abs(((c >> 16) & 255) - 230) <= 35 && Abs(((c >> 8) & 255) - 171) <= 35 && Abs((c & 255) - 113) <= 35
}

Bright(c) {
    if c is not integer
        return 0
    return (((c >> 16) & 255) + ((c >> 8) & 255) + (c & 255)) / 3
}

; Tell the Clicker: 0 = inventory closed, 1 = open, 2 = screen detection off. Re-sent every 2 s in case the Clicker restarted.
SetInv(v, force := false) {
    static last := -1, sent := 0
    if (!force && v = last && A_TickCount - sent < 2000)
        return
    last := v, sent := A_TickCount
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5557, %v%,,, Clicker.ahk ahk_class AutoHotkey
}

; ----- Talking to ScreenWatch.ahk -----
; It tells us: wParam = equipped slot 0-12 (255 = can't tell), lParam = 0 inventory closed, 1 open, 2 off, 3 window size changed
WatchMsg(wParam, lParam) {
    global slotKeys, watchSel, slotKeyTick
    if (lParam = 3)
        ScreenStatus("Roblox window size doesn't match the calibration. Click Calibrate.")
    else if (lParam = 2)
        ScreenStatus("Off")
    else
        ScreenStatus(lParam = 1 ? "Inventory OPEN (Clicker paused)" : "Inventory closed.   Equipped slot: " (wParam >= 1 && wParam <= 12 ? slotKeys[wParam] : "none"))
    ; Right after you switch slots with a key, the game hasn't drawn it yet, so the screen still shows the old slot
    ; (or none): ignore the screen for 300 ms, or it would un-pause the Clicker for a moment with Snarvindur out.
    if (wParam != 255 && lParam <= 1 && wParam != watchSel && A_TickCount - slotKeyTick > 300) {
        watchSel := wParam
        SlotUsed(wParam >= 1 && wParam <= 12 ? slotKeys[wParam] : "none", true)
    }
}

; A macro clicked: tell ScreenWatch which slot was equipped (for the cooldown numbers)
; While you type a Gate place ("Forest 3"), letters / numbers must not set off binds or macros: pause like in chat
GateTyping(wParam) {
    if (wParam) {
        Suspend, On
        Log("typing a Gate place: hotkeys paused")
    } else {
        Suspend, Off
        Log("Gate place done: hotkeys back on")
    }
}

WatchClick() {
    global eqSlot
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5560, %eqSlot%,,, ScreenWatch.ahk ahk_class AutoHotkey
}

WatchReload() {
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5561,,,, ScreenWatch.ahk ahk_class AutoHotkey
}

ScreenStatus(t) {
    static last := ""
    if (t != last) {
        last := t
        GuiControl,, ScrStatus, %t%
    }
}

; Inside of a window (no title bar / borders): top-left corner on screen, and size
ClientArea(hwnd, ByRef ox, ByRef oy, ByRef w, ByRef h) {
    VarSetCapacity(rc, 16, 0), VarSetCapacity(pt, 8, 0)
    DllCall("GetClientRect", "Ptr", hwnd, "Ptr", &rc)
    DllCall("ClientToScreen", "Ptr", hwnd, "Ptr", &pt)
    w := NumGet(rc, 8, "Int"), h := NumGet(rc, 12, "Int")
    ox := NumGet(pt, 0, "Int"), oy := NumGet(pt, 4, "Int")
}

; Copy one row of the screen (w pixels starting at x, y) into memory; read the pixels with Px()
Grab(x, y, w) {
    global grabBits
    static dc := 0, bits := 0
    if (!dc) {
        VarSetCapacity(bi, 40, 0)
        NumPut(40, bi, 0, "UInt"), NumPut(4096, bi, 4, "Int"), NumPut(-1, bi, 8, "Int")
        NumPut(1, bi, 12, "UShort"), NumPut(32, bi, 14, "UShort")
        dc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
        hbm := DllCall("CreateDIBSection", "Ptr", dc, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
        DllCall("SelectObject", "Ptr", dc, "Ptr", hbm)
        grabBits := bits
    }
    sdc := DllCall("GetDC", "Ptr", 0, "Ptr")
    ok := DllCall("BitBlt", "Ptr", dc, "Int", 0, "Int", 0, "Int", (w > 4096 ? 4096 : w), "Int", 1
        , "Ptr", sdc, "Int", x, "Int", y, "UInt", 0x00CC0020)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", sdc)
    DllCall("GdiFlush")
    return ok
}

; Pixel i of the last Grab, as 0xRRGGBB
Px(i) {
    global grabBits
    if !grabBits
        return 0
    return NumGet(grabBits + 0, i * 4, "UInt") & 0xFFFFFF
}

; ----- Calibrate: one F8 press in Roblox with the inventory open and the mouse on the hotbar -----
Calibrate:
MsgBox, 64, Calibrate screen
    , % "1. Go into Roblox (at the window size you play in) and open your inventory.`n"
    . "2. Put the mouse on the hotbar, near the bottom of the slots (below the move names).`n"
    . "3. Press F8.`n`nClick OK first."
Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
Hotkey, F8, CalibrateNow, On
Hotkey, IfWinActive
return

CalibrateNow:
Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
Hotkey, F8, Off
Hotkey, IfWinActive
calMsg := CalibrateNow()
if (calMsg = "")
    MsgBox, 64, Calibrate screen, % "Done. Saved for a " scr.calW "x" scr.calH " Roblox window.`n`n"
        . "The Settings tab shows what it sees (close the inventory, press a slot to check)."
else
    MsgBox, 48, Calibrate screen, %calMsg%`n`nNothing was changed. Click Calibrate to try again.
return

; ----- Items kept in the inventory (Verto, Gate): where the card is, so taking it out counts -----
VertoSpot:
spotItem := "Verto"
Gosub, ItemSpot
return

GateSpot:
spotItem := "Gate"
Gosub, ItemSpot
return

ItemSpot:
MsgBox, 64, %spotItem%'s inventory spot
    , % "1. Go into Roblox and open your inventory.`n"
    . "2. Put the mouse on the middle of " spotItem "'s card.`n"
    . "3. Press F8.`n`nClick OK first. (If your inventory gets rearranged and " spotItem " moves, do this again.)"
Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
Hotkey, F8, ItemSpotNow, On
Hotkey, IfWinActive
return

ItemSpotNow:
Hotkey, IfWinActive, ahk_exe RobloxPlayerBeta.exe
Hotkey, F8, Off
Hotkey, IfWinActive
if (vsHwnd := WinActive("ahk_exe RobloxPlayerBeta.exe")) {
    ClientArea(vsHwnd, vsX, vsY, vsW, vsH)
    CoordMode, Mouse, Screen
    MouseGetPos, vsMX, vsMY
    IniWrite, % vsMX - vsX, %iniFile%, P %curProf% Hotbar, %spotItem%X     ; per profile: each character's inventory differs
    IniWrite, % vsMY - vsY, %iniFile%, P %curProf% Hotbar, %spotItem%Y
    WatchReload()
    MsgBox, 64, %spotItem%'s inventory spot, % "Saved for the " curProf " profile. Left-click " spotItem "'s card to take it out, close the inventory, and your next right-click "
        . (spotItem = "Verto" ? "starts its cooldown." : "counts as snapping it.")
} else
    MsgBox, 48, %spotItem%'s inventory spot, Roblox wasn't the active window. Nothing was changed.
return

CalibrateNow() {
    global scr, iniFile
    if !(hwnd := WinActive("ahk_exe RobloxPlayerBeta.exe"))
        return "Roblox wasn't the active window."
    ClientArea(hwnd, ox, oy, w, h)
    CoordMode, Mouse, Screen
    MouseGetPos, mx, my
    y := my - oy
    if (y < 0 || y >= h || w > 4096)
        return "The mouse wasn't inside the Roblox window."
    ; 1) Hotbar: the 12 slot boxes along the mouse's row (light boxes 30-120 pixels wide)
    Grab(ox, my, w)
    cards := [], start := -1
    Loop, % w + 1 {
        i := A_Index - 1
        on := (i < w) && Bright(Px(i)) > 185
        if (on && start < 0)
            start := i
        else if (!on && start >= 0) {
            if (i - start >= 30 && i - start <= 120)
                cards.Push((start + i - 1) / 2)
            start := -1
        }
    }
    if (cards.Length() != 12)
        return "Found " cards.Length() " hotbar slots on that row instead of 12.`nPut the mouse lower on the slots, below the move names."
    gap := (cards[12] - cards[1]) / 11
    ; 2) Inventory: rows above the hotbar with the border on both sides (the inventory is centred in the window)
    rows := []
    off := 60
    while (off <= 700 && y - off >= 0) {
        if (lr := FindBorders(ox, oy + y - off, w))
            rows.Push([y - off, lr[1], lr[2]])
        off += 30
    }
    if (rows.Length() < 3)
        return "Couldn't find the inventory border. Open your inventory, then press F8 again."
    a := rows[2], b := rows[rows.Length() - 1]       ; two rows, a little in from the inventory's top and bottom
    if (Abs(a[2] - b[2]) > 2 || Abs(a[3] - b[3]) > 2)
        return "The inventory border didn't line up. Try again with nothing else covering it."
    scr := {calW: w, calH: h, slotX: Round(cards[1] + gap * 0.3), slotY: y, slotGap: Round(gap, 2)
        , invL: a[2], invR: a[3], invY1: b[1], invY2: a[1]}
    for k, v in scr
        IniWrite, %v%, %iniFile%, Screen, %k%
    WatchReload()
    return ""
}

; Leftmost/rightmost pair of border-coloured pixels on this row that sit evenly around the middle, or "" if none
FindBorders(ox, sy, w) {
    Grab(ox, sy, w)
    xs := []
    Loop, %w%
        if Tan(Px(A_Index - 1))
            xs.Push(A_Index - 1)
    for i, L in xs {
        if (L > w / 2 - 100)
            break
        j := xs.Length()
        while (j > i && xs[j] >= w / 2 + 100) {
            if (Abs(L + xs[j] - w) <= 6)
                return [L, xs[j]]
            j--
        }
    }
    return ""
}

; ================= Cooldown numbers (Settings tab, cooldowns on the Hotbar tab) =================
; Typing a move name on the Hotbar tab fills its Cooldown / Snap boxes (saved numbers first, else the built-in ones)
HotEdit:
heI := SubStr(A_GuiControl, 4)                 ; "Hot7" -> 7
GuiControlGet, heName,, Hot%heI%
heC := CdFor(heName)
GuiControl,, CdN%heI%, % CdText(heC[1])
GuiControl,, CdS%heI%, % CdText(heC[2])
return

NoClickAll:
GuiControl,, NoClick, % AllSpells()
return

SnapAll:
GuiControl,, SnapList, % SnappableSpells()
return

; Forget every cooldown you saved: all boxes go back to the built-in numbers (Save to keep it)
CdReset:
MsgBox, 36, Reset cooldowns, Put every Cooldown / Snap box back to the built-in numbers?`n(Numbers you typed yourself are forgotten. Click Save after.)
IfMsgBox, No
    return
IniDelete, %iniFile%, Cooldowns
CdLoadTable()
Loop, 12 {
    GuiControlGet, heName,, Hot%A_Index%
    heC := CdFor(heName)
    GuiControl,, CdN%A_Index%, % CdText(heC[1])
    GuiControl,, CdS%A_Index%, % CdText(heC[2])
}
return

; ScreenWatch.ahk draws them (see there). Here: the cooldown times for the Hotbar tab boxes, saved in Keybinds.ini [Cooldowns].

CdLoadTable() {
    global cdTable, iniFile
    cdTable := {}
    for name, v in CdDefaults()
        cdTable[name] := CdParse(v)
    IniRead, sec, %iniFile%, Cooldowns
    Loop, Parse, sec, `n, `r
    {
        eq := InStr(A_LoopField, "=")
        if (eq)
            cdTable[Trim(SubStr(A_LoopField, 1, eq - 1))] := CdParse(SubStr(A_LoopField, eq + 1))
    }
}

CdParse(v) {                       ; "7.85,4.85" -> [7850, 4850]
    p := StrSplit(v, ",")
    return [CdMs(p[1]), CdMs(p[2])]
}

CdMs(t) {                          ; seconds text -> ms (0 = none)
    t := Trim(t)
    if t is number
        return Round(t * 1000)
    return 0
}

CdText(ms) {                       ; ms -> seconds text for the boxes ("" = none)
    return ms ? RTrim(RTrim(Format("{:.2f}", ms / 1000), "0"), ".") : ""
}

CdFor(name) {
    global cdTable
    name := Trim(name)
    return (name != "" && cdTable.HasKey(name)) ? cdTable[name] : [0, 0]
}

; ================= Log (press F9 right after something goes wrong) =================
; Keybinds remembers its last 500 actions (macro steps, runs starting / turning / ending, keys it holds or lets go for you).
; F9 saves them to Keybinds_log.txt next to this script, with what's held right now at the top, and beeps.
Log(msg) {
    global logBuf
    static last := 0
    if !IsObject(logBuf)
        logBuf := []
    now := A_TickCount
    logBuf.Push(A_Hour ":" A_Min ":" A_Sec "." A_MSec "  (+" (last ? now - last : 0) " ms)  " msg)
    last := now
    if (logBuf.Length() > 500)
        logBuf.RemoveAt(1)
}

#If                                  ; F9 works everywhere (even in chat)
~F9::
Suspend, Permit
SaveLog()
return

SaveLog() {
    global logBuf, runActive, runArrow, sprinting, held
    t := "Saved " A_YYYY "-" A_MM "-" A_DD " " A_Hour ":" A_Min ":" A_Sec "`n"
    t .= "Right now: run " (runActive ? "ON, arrow " (runArrow = "" ? "none" : runArrow) : "off") ", sprinting " (sprinting ? "yes" : "no")
        . ", script thinks held: " (held["w"] ? "W " : "") (held["a"] ? "A " : "") (held["s"] ? "S " : "") (held["d"] ? "D " : "") "`n"
    for _, k in ["w", "a", "s", "d", "Up", "Down"]
        t .= k ": you " (GetKeyState(k, "P") ? "HOLD" : "-") ", game gets " (GetKeyState(k) ? "DOWN" : "-") "    "
    t .= "`nLeft click: you " (GetKeyState("LButton", "P") ? "HOLD" : "-") ", Windows says " (DllCall("GetAsyncKeyState", "Int", 1, "Short") < 0 ? "DOWN" : "-")
    t .= "`n`nLast actions, oldest first:`n"
    if IsObject(logBuf)
        for _, line in logBuf
            t .= line "`n"
    f := FileOpen(A_ScriptDir "\Keybinds_log.txt", "w")
    f.Write(t), f.Close()
    SoundPlay, %A_Temp%\kb_high.wav
    TrayTip, Keybinds, Saved Keybinds_log.txt, 2
}

#Include %A_ScriptDir%\CooldownData.ahk     ; built-in cooldowns for every move, the spell list
