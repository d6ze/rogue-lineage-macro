; ===== Screen Watch (started and closed by Keybinds) =====
; Everything that looks at the screen, in its own script so it can never slow down your keys or macros in Keybinds:
;   - inventory open?  -> tells the Clicker to pause (message 0x5557)
;   - equipped slot    -> tells Keybinds (message 0x5558), for the "no clicker" moves (Snarvindur ...)
;   - cooldown numbers over the hotbar (starts a move's cooldown when you click with it equipped)
; Settings come from Keybinds.ini (Keybinds tells this script to re-read it when you click Save or Calibrate).
#NoEnv
#SingleInstance Force
#NoTrayIcon
#MaxHotkeysPerInterval 9999
SetBatchLines -1
ListLines Off
SetWorkingDir %A_ScriptDir%

iniFile := A_ScriptDir "\Keybinds.ini"
slotKeys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
names := [], cdTable := {}, cdEnd := {}, scr := {}
eqSlot := 0                ; equipped slot 1-12 (0 = none), from your key presses and the screen
seenSel := -1              ; equipped slot last seen on screen (-1 = not looked yet)
invState := -1             ; what Keybinds / the Clicker were last told
gateTyping := false        ; typing a Gate place right now
clickerOn := false         ; the Clicker is auto clicking right now
invHeld := ""              ; item taken from the inventory that's in your hand ("Verto", "Gate" or "")
LoadSettings()

OnMessage(0x5560, "MacroClick")      ; Keybinds: a macro clicked with this slot equipped (wParam = slot 1-12)
OnMessage(0x5561, "ReloadMsg")       ; Keybinds: settings changed, read them again
OnMessage(0x5564, "ClickerMsg")     ; Clicker: auto clicking started (1) / stopped (0)
OnMessage(0x5562, "SlotMsg")         ; Keybinds: this slot was just equipped (wParam = 1-12, 0 = none)

; Your own key presses / clicks (no #If on purpose: these never make Windows wait on this script)
Loop, 12
{
    fn := Func("KeySlot").Bind(A_Index)
    Hotkey, % "~" slotKeys[A_Index], % fn
}
MakeBoxes()
SetTimer, Check, 50
return

~LButton::
if (gateTyping)
    return
if (invState = 1)
    LeftInInventory()
Cast("normal")
return

; Left-click on an item's card with the inventory open (Verto, Gate: their spots are set on the Settings tab)
; = that item is in your hand. Equipping a hotbar slot = it isn't.
LeftInInventory() {
    global invSpots, invHeld
    if !(hwnd := WinActive("ahk_exe RobloxPlayerBeta.exe"))
        return
    ClientArea(hwnd, ox, oy, w, h)
    CoordMode, Mouse, Screen
    MouseGetPos, mx, my
    for item, pt in invSpots
        if (Abs(mx - ox - pt[1]) <= 28 && Abs(my - oy - pt[2]) <= 28) {
            invHeld := item
            Log("left-click on " item "'s card: " item " equipped")
            return
        }
}
~RButton::
if (!gateTyping)
    RightClick()
return

; R does the same as a right-click in Rogue Lineage (snaps ...). Holding it repeats: only the first press counts; not in chat.
~r::
if (rHeld || chatOpen || gateTyping)
    return
rHeld := true
Log("R pressed (counts as a right-click)")
RightClick()
return
~r up::
rHeld := false
return

; Chat open = typing, not playing (same keys as Keybinds' chat pause): the perfect block key doesn't count then
~/::
~[::
chatOpen := true
return
~]::
~Enter::
~Esc::
chatOpen := false
return

; ----- Perfect block: every press of the key (not holding it) starts its cooldown again -----
SetPbKey(key) {
    global pbOn
    static fnDown := "", fnUp := ""
    if (!fnDown)
        fnDown := Func("PbDown"), fnUp := Func("PbUp")
    if (pbOn != "") {
        Hotkey, ~*%pbOn%, Off
        Hotkey, ~*%pbOn% up, Off
    }
    pbOn := ""
    if (key = "")
        return
    Hotkey, ~*%key%, % fnDown, On
    Hotkey, ~*%key% up, % fnUp, On
    pbOn := key
}

PbDown() {
    global
    if (pbHeld)                       ; holding the key repeats it: only the first press counts
        return
    pbHeld := true
    if (!CdShow || chatOpen || gateTyping || !WinActive("ahk_exe RobloxPlayerBeta.exe"))
        return
    cdEnd["~PB"] := A_TickCount + pbMs
}

PbUp() {
    global pbHeld
    pbHeld := false
}

; Right-click: with the inventory open it only matters on Verto's card (if you set its spot); otherwise it's a snap
RightClick() {
    global
    local hwnd, ox, oy, w, h, mx, my
    Log("right-click (inventory " (invState = 1 ? "open" : "closed") ", slot " eqSlot ")")
    if (invState = 1 && invHeld != "") {
        ; you just took an item out of the inventory and used it without closing the inventory first
        if (invHeld = "Verto")
            VertoCast()
        else
            SnapItem(invHeld)
        return
    }
    if (invState = 1) {
        if (!CdShow || !ScreenDetect || !(hwnd := WinActive("ahk_exe RobloxPlayerBeta.exe"))) {
            Log("  ignored: " (!CdShow ? "cooldown numbers off" : !ScreenDetect ? "screen detection off" : "Roblox isn't the active window"))
            return
        }
        ClientArea(hwnd, ox, oy, w, h)
        CoordMode, Mouse, Screen
        MouseGetPos, mx, my
        return                          ; (Verto is used with a right-click after you close the inventory)
    }
    if (invHeld != "" && !eqSlot) {    ; an item from the inventory is in your hand (no hotbar slot equipped)
        if (invHeld = "Verto")
            VertoCast()
        else
            SnapItem(invHeld)
        return
    }
    if (invHeld != "")
        Log("  " invHeld " was taken out, but hotbar slot " eqSlot " is equipped: not " invHeld)
    Cast("snap")
}

; Verto: its own cooldown starts, and every weapon move is ready again
; (not spells, and not the moves in VertoKeeps(): Grapple, Dragon Sage, Oni - see CooldownData.ahk)
VertoCast() {
    global cdEnd, cdTable, spellSet, VertoTrack
    if (!VertoTrack) {
        Log("Verto: tracking is off")
        return
    }
    if (cdEnd.HasKey("Verto") && cdEnd["Verto"] > A_TickCount) {      ; still counting: the game won't use it either
        Log("Verto: still on cooldown (" Round((cdEnd["Verto"] - A_TickCount) / 1000, 1) " s left), ignored")
        return
    }
    static keep := ""
    if !IsObject(keep) {
        keep := {}
        v := VertoKeeps()
        Loop, Parse, v, `,
            keep[Trim(A_LoopField)] := true
    }
    gone := [], kept := ""
    for n in cdEnd
        if (n != "Verto" && !keep.HasKey(n) && SubStr(n, 1, 1) != "~" && !spellSet.HasKey(n))    ; (~PB = perfect block: not a move)
            gone.Push(n)
        else if (cdEnd[n] > A_TickCount)
            kept .= n " "
    for _, n in gone
        cdEnd.Delete(n)
    ms := (cdTable.HasKey("Verto") && cdTable["Verto"][2]) ? cdTable["Verto"][2] : 21500
    cdEnd["Verto"] := A_TickCount + ms
    r := ""
    for _, n in gone
        r .= n " "
    Log("VERTO: reset " (r = "" ? "nothing" : r) "| still counting: " (kept = "" ? "nothing" : kept))
}

KeySlot(i) {
    global eqSlot, invHeld, gateTyping
    if (!gateTyping && WinActive("ahk_exe RobloxPlayerBeta.exe"))
        eqSlot := i, invHeld := ""                              ; (pressing it again may unequip it: the screen check sorts that out)
}

ClickerMsg(wParam) {
    global clickerOn
    clickerOn := (wParam = 1)
    if (clickerOn)
        Cast("normal", true)
}

SlotMsg(wParam) {
    global eqSlot, names, invHeld
    if (wParam >= 0 && wParam <= 12) {
        eqSlot := wParam
        if (wParam)
            invHeld := ""
        Log("Keybinds: equipped slot " wParam (wParam ? " (" names[wParam] ")" : ""))
    }
}

ReloadMsg() {
    SetTimer, DoReload, -1                       ; read the ini outside the message handler
}

DoReload:
LoadSettings()
return

MacroClick(wParam) {
    global eqSlot
    if (wParam >= 1 && wParam <= 12)
        eqSlot := wParam
    Cast("normal", true)
}

LoadSettings() {
    global
    local prof, k, v, sec, eq, p
    IniRead, ScreenDetect, %iniFile%, General, screenDetect, 1
    IniRead, CdShow, %iniFile%, General, cdShow, 1
    IniRead, prof, %iniFile%, General, current, Main
    IniRead, v, %iniFile%, P %prof% Hotbar, snaps, Gate`, Snarvindur`, Gelidus
    snapSet := {}                                ; the spells you snap (right-click)
    Loop, Parse, v, `,
        if (Trim(A_LoopField) != "")
            snapSet[Trim(A_LoopField)] := true
    IniRead, PbTrack, %iniFile%, General, pbTrack, 1
    IniRead, VertoTrack, %iniFile%, General, vertoTrack, 1
    IniRead, p, %iniFile%, General, pbKey, f
    IniRead, pbMs, %iniFile%, General, pbCd, 3
    pbMs := CdMs(pbMs)
    SetPbKey(PbTrack ? p : "")
    if (!PbTrack)
        cdEnd.Delete("~PB")
    if (!VertoTrack)
        cdEnd.Delete("Verto")
    invSpots := {}                               ; items kept in the inventory: card spot (Roblox window pixels)
    for _, item in ["Verto", "Gate"] {
        IniRead, k, %iniFile%, P %prof% Hotbar, % item "X", -1             ; this profile's spot only (each character's inventory differs)
        IniRead, v, %iniFile%, P %prof% Hotbar, % item "Y", -1
        if (k >= 0 && v >= 0)
            invSpots[item] := [k + 0, v + 0]
    }
    spellSet := {}, v := AllSpells()
    Loop, Parse, v, `,
        spellSet[Trim(A_LoopField)] := true
    names := []
    Loop, 12 {
        IniRead, v, %iniFile%, P %prof% Hotbar, slot%A_Index%, %A_Space%
        names[A_Index] := Trim(v)
    }
    for k, v in {calW: 1920, calH: 1009, slotX: 585, slotY: 989, slotGap: 72, invL: 479, invR: 1440, invY1: 677, invY2: 827}
    {
        IniRead, p, %iniFile%, Screen, %k%, %v%
        scr[k] := p + 0
    }
    cdTable := {}
    for k, v in CdDefaults()
        cdTable[k] := CdParse(v)
    IniRead, sec, %iniFile%, Cooldowns
    Loop, Parse, sec, `n, `r
    {
        eq := InStr(A_LoopField, "=")
        if (eq)
            cdTable[Trim(SubStr(A_LoopField, 1, eq - 1))] := CdParse(SubStr(A_LoopField, eq + 1))
    }
    seenSel := -1
    if (!ScreenDetect)
        Tell(2, -1)
}


CdParse(v) {
    p := StrSplit(v, ",")
    return [CdMs(p[1]), CdMs(p[2])]
}

CdMs(t) {
    t := Trim(t)
    if t is number
        return Round(t * 1000)
    return 0
}

; ----- Looking at the screen, 20 times a second -----
Check:
Check()
return

Check() {
    global
    local hwnd, ox, oy, w, h, top, bot, gw, open, sel, i
    if (!ScreenDetect || !(hwnd := WinActive("ahk_exe RobloxPlayerBeta.exe"))) {
        Draw(0, 0, false)
        return
    }
    ClientArea(hwnd, ox, oy, w, h)
    if (Abs(w - scr.calW) > 8 || Abs(h - scr.calH) > 8) {
        Tell(3, -1)                              ; window size doesn't match the calibration
        Draw(0, 0, false)
        return
    }
    ; ONE copy of the screen per check: from the inventory's upper row down to the hotbar row
    top := Min(scr.invY1, scr.invY2), bot := scr.slotY
    gw := Round(Max(scr.invR + 6, scr.slotX + 11 * scr.slotGap + 2))
    if !Grab(ox, oy + top, gw, bot - top + 1)
        return
    open := BorderRow(scr.invY1 - top) && BorderRow(scr.invY2 - top)
    sel := -1
    if (!open) {
        sel := 0
        Loop, 12
            if (Bright(Px(Round(scr.slotX + (A_Index - 1) * scr.slotGap), bot - top)) > 228) {
                sel := A_Index
                break
            }
        if (sel != seenSel) {
            eqSlot := sel
            if (sel)
                invHeld := ""
            Log("screen: equipped slot " sel (sel ? " (" names[sel] ")" : ""))
        }
        seenSel := sel
    }
    Tell(open ? 1 : 0, sel)
    if (clickerOn && !open)
        Cast("normal", true)            ; auto clicking with this move out = it's being used
    Draw(ox, oy, true)
}

; Tell the Clicker (inventory) and Keybinds (inventory + equipped slot) when something changes, and every 2 s anyway
; state: 0 = inventory closed, 1 = open, 2 = detection off, 3 = window size doesn't match the calibration
; sel: equipped slot 0-12, -1 = unknown
Tell(state, sel) {
    global invState
    static lastS := -9, lastSel := -9, sent := 0
    if (state != invState)
        Log("inventory " (state = 1 ? "OPEN" : state = 0 ? "closed" : state = 2 ? "(detection off)" : "(window size doesn't match calibration)"))
    invState := state
    if (state = lastS && sel = lastSel && A_TickCount - sent < 2000)
        return
    lastS := state, lastSel := sel, sent := A_TickCount
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5557, % (state >= 2 ? 2 : state),,, Clicker.ahk ahk_class AutoHotkey
    PostMessage, 0x5558, % (sel < 0 ? 255 : sel), %state%,, Keybinds.ahk ahk_class AutoHotkey
}

; Is the inventory's border on this row of the copy, near both saved spots?
BorderRow(r) {
    global scr
    return BorderNear(scr.invL - 4, r) && BorderNear(scr.invR - 4, r)
}

; Pixels x..x+8 on row r: a 1-pixel tan line with dark pixels right beside it (the inventory border)
BorderNear(x, r) {
    Loop, 9 {
        j := x + A_Index - 1
        if (Tan(Px(j, r)) && Bright(Px(j - 1, r)) < 110 && Bright(Px(j + 1, r)) < 110)
            return true
    }
    return false
}

Tan(c) {
    return Abs(((c >> 16) & 255) - 230) <= 35 && Abs(((c >> 8) & 255) - 171) <= 35 && Abs((c & 255) - 113) <= 35
}

Bright(c) {
    return (((c >> 16) & 255) + ((c >> 8) & 255) + (c & 255)) / 3
}

ClientArea(hwnd, ByRef ox, ByRef oy, ByRef w, ByRef h) {
    VarSetCapacity(rc, 16, 0), VarSetCapacity(pt, 8, 0)
    DllCall("GetClientRect", "Ptr", hwnd, "Ptr", &rc)
    DllCall("ClientToScreen", "Ptr", hwnd, "Ptr", &pt)
    w := NumGet(rc, 8, "Int"), h := NumGet(rc, 12, "Int")
    ox := NumGet(pt, 0, "Int"), oy := NumGet(pt, 4, "Int")
}

; Copy a w x h block of the screen (top-left at x, y) into memory; read it with Px(x, row)
Grab(x, y, w, h) {
    global grabBits, grabW, grabH
    static dc := 0, hbm := 0, old := 0
    if (w < 1 || h < 1 || w > 4096 || h > 2048)
        return false
    if (!dc || w != grabW || h != grabH) {
        if (dc) {
            DllCall("SelectObject", "Ptr", dc, "Ptr", old)
            DllCall("DeleteObject", "Ptr", hbm)
            DllCall("DeleteDC", "Ptr", dc)
        }
        VarSetCapacity(bi, 40, 0)
        NumPut(40, bi, 0, "UInt"), NumPut(w, bi, 4, "Int"), NumPut(-h, bi, 8, "Int")
        NumPut(1, bi, 12, "UShort"), NumPut(32, bi, 14, "UShort")
        dc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
        bits := 0
        hbm := DllCall("CreateDIBSection", "Ptr", dc, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
        old := DllCall("SelectObject", "Ptr", dc, "Ptr", hbm, "Ptr")
        grabBits := bits, grabW := w, grabH := h
    }
    sdc := DllCall("GetDC", "Ptr", 0, "Ptr")
    ok := DllCall("BitBlt", "Ptr", dc, "Int", 0, "Int", 0, "Int", w, "Int", h, "Ptr", sdc, "Int", x, "Int", y, "UInt", 0x00CC0020)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", sdc)
    DllCall("GdiFlush")
    return ok && grabBits
}

Px(x, r) {
    global grabBits, grabW, grabH
    if (!grabBits || x < 0 || r < 0 || x >= grabW || r >= grabH)
        return 0
    return NumGet(grabBits + 0, (r * grabW + x) * 4, "UInt") & 0xFFFFFF
}

; ----- Cooldown numbers -----
; left-click with a move equipped = used -> its cooldown starts (clicks while it's counting are ignored)
; right-click with a spell from your snap list equipped = snap -> the snap cooldown starts on EVERY spell in the
;   snap list (snaps share one cooldown)
; left-click with Snarvindur (a normal cast) puts every spell in the snap list on a 4.5 s cooldown
Cast(kind, fromMacro := false) {
    global
    local name, c, ms
    if (!CdShow || !ScreenDetect || !eqSlot || invState = 1)
        return
    if (!fromMacro && !WinActive("ahk_exe RobloxPlayerBeta.exe"))
        return
    name := names[eqSlot]
    if (name = "")
        return
    if (kind = "snap" && name = "Verto") {
        VertoCast()                     ; (does nothing if Verto tracking is off)
        return
    }
    if (kind = "snap") {
        if (!snapSet.HasKey(name) || IsCounting(name))
            return
        c := cdTable.HasKey(name) ? cdTable[name] : [0, 0]
        if (c[2] && name = "Gate")
            GateWait(c[2])
        else if (c[2]) {
            AllSnaps(c[2])
            Log("snap " name ": all snaps on cooldown")
        }
        return
    }
    if (name = "Snarvindur")
        AllSnaps(Round(SnarvSnapCd() * 1000))
    c := cdTable.HasKey(name) ? cdTable[name] : [0, 0]
    if (c[1] && !IsCounting(name)) {
        cdEnd[name] := A_TickCount + c[1]
        Log(name " cooldown started (" (fromMacro ? "macro click" : "click") ", slot " eqSlot ")")
    }
}

; Right-click with a spell taken from the inventory (Gate ...): a snap, if it's in your snap list
SnapItem(name) {
    global snapSet, cdTable, CdShow, ScreenDetect
    if (!CdShow || !ScreenDetect)
        return
    if (!snapSet.HasKey(name)) {
        Log("right-click with " name " from the inventory: not in your snap list, ignored")
        return
    }
    if IsCounting(name) {
        Log("snap " name ": still on cooldown, ignored")
        return
    }
    c := cdTable.HasKey(name) ? cdTable[name] : [0, 0]
    if (!c[2]) {
        Log("snap " name ": no snap cooldown set for it")
        return
    }
    if (name = "Gate")
        GateWait(c[2])
    else {
        AllSnaps(c[2])
        Log("snap " name " (from the inventory): all snaps on cooldown")
    }
}

; Gate: after the right-click you type a place ("Forest 3") and press Enter. Only a real gate puts the snaps on
; cooldown: "cancel", Esc, Enter with nothing typed, or 30 s without Enter = no cooldown.
; While you type, Keybinds' hotkeys and this script's key tracking are paused (like in chat).
GateWait(ms) {
    global gateTyping
    if (gateTyping)
        return
    gateTyping := true
    TellKeybindsTyping(1)
    Log("Gate: waiting for you to type a place and press Enter")
    Input, txt, V L60 T30, {Enter}{Esc}
    el := ErrorLevel
    gateTyping := false
    TellKeybindsTyping(0)
    txt := Trim(LTrim(Trim(txt), "/["))         ; you may open the chat box with / or [ first
    if (el = "EndKey:Enter" && txt != "" && txt != "cancel") {
        AllSnaps(ms)
        Log("Gate to """ txt """: all snaps on cooldown")
    } else
        Log("Gate not used (" (el = "Timeout" ? "no Enter within 30 s" : el = "EndKey:Escape" ? "Esc" : txt = "cancel" ? "cancel" : "nothing typed") "): no cooldown")
}

; Keybinds pauses / resumes its hotkeys while you type the Gate place
TellKeybindsTyping(on) {
    SetTitleMatchMode, 2
    DetectHiddenWindows, On
    PostMessage, 0x5563, %on%,,, Keybinds.ahk ahk_class AutoHotkey
}

IsCounting(name) {
    global cdEnd
    return cdEnd.HasKey(name) && cdEnd[name] > A_TickCount
}

; Every spell in your snap list goes on cooldown for ms (a longer one that's already running stays)
AllSnaps(ms) {
    global snapSet, cdEnd
    for n in snapSet
        if (!(cdEnd.HasKey(n) && cdEnd[n] > A_TickCount + ms))
            cdEnd[n] := A_TickCount + ms
}

; 12 small click-through boxes for the numbers
MakeBoxes() {
    Loop, 14 {
        Gui, Cd%A_Index%:New, +AlwaysOnTop -Caption +ToolWindow +E0x08000020 +LastFound
        Gui, Cd%A_Index%:Color, 000000
        Gui, Cd%A_Index%:Margin, 0, 0
        Gui, Cd%A_Index%:Font, s13 Bold cWhite, Segoe UI
        Gui, Cd%A_Index%:Add, Text, % (A_Index >= 13 ? "w96" : "w44") " h26 Center 0x200"
        WinSet, Transparent, 200
    }
}

OnHotbar(name) {
    global names
    Loop, 12
        if (names[A_Index] = name)
            return true
    return false
}

Draw(ox, oy, show) {
    global
    local now, i, name, left, t, x, y
    static shown := {}, txt := {}, pos := {}, any := false
    if (!show && !any)
        return
    any := false, now := A_TickCount
    Loop, 14 {
        i := A_Index
        ; box 13 = Verto kept in the inventory: shown just right of the hotbar; box 14 = perfect block, just left of it
        name := (i <= 12) ? names[i] : (i = 13) ? (OnHotbar("Verto") ? "" : "Verto") : "~PB"
        left := (show && CdShow && name != "" && cdEnd.HasKey(name)) ? cdEnd[name] - now : 0
        if (left > 0) {
            any := true
            t := (left >= 10000) ? Round(left / 1000) : Format("{:.1f}", left / 1000)
            if (i = 13)
                t := "Verto " t
            else if (i = 14)
                t := "PB " t
            if (t != txt[i]) {
                txt[i] := t
                GuiControl, Cd%i%:, Static1, %t%
            }
            if (i = 14)
                x := Round(ox + scr.slotX - 1.3 * scr.slotGap - 96)    ; left of slot 1
            else
                x := Round(ox + scr.slotX + (i - 1.3) * scr.slotGap - (i = 13 ? 0 : 22))
            y := oy + scr.slotY - 35
            if (!shown[i] || pos[i] != x "," y) {
                Gui, Cd%i%:Show, x%x% y%y% NA
                shown[i] := true, pos[i] := x "," y
            }
        } else if (shown[i]) {
            Gui, Cd%i%:Hide
            shown[i] := false
        }
    }
}

; ----- Log: F9 (same key as Keybinds' log) saves ScreenWatch_log.txt next to this script -----
Log(msg) {
    global swLog
    static last := 0
    if !IsObject(swLog)
        swLog := []
    now := A_TickCount
    swLog.Push(A_Hour ":" A_Min ":" A_Sec "." A_MSec "  (+" (last ? now - last : 0) " ms)  " msg)
    last := now
    if (swLog.Length() > 300)
        swLog.RemoveAt(1)
}

~F9::
t := "ScreenWatch, saved " A_Hour ":" A_Min ":" A_Sec "`nCounting now: "
for n, e in cdEnd
    if (e > A_TickCount)
        t .= n " " Round((e - A_TickCount) / 1000, 1) "s  "
t .= "`n`nLast actions, oldest first:`n"
if IsObject(swLog)
    for _, line in swLog
        t .= line "`n"
f := FileOpen(A_ScriptDir "\ScreenWatch_log.txt", "w")
f.Write(t), f.Close()
return

#Include %A_ScriptDir%\CooldownData.ahk     ; built-in cooldowns for every move
