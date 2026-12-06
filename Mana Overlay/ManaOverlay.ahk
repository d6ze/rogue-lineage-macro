; ===== Mana Overlay =====
; Draws "mana overlay 2.png" (same folder) on top of Roblox's mana bar.
; - Clicks go straight through it to the game.
; - It follows the Roblox window and hides when Roblox isn't the active window.
;
; Ctrl+Alt+M = adjust mode:
;   drag the overlay with the mouse to move it
;   Up/Down arrows = shorter/taller, Left/Right arrows = narrower/wider (hold Shift for bigger steps)
;   R = reset to the image's original size
;   Ctrl+Alt+M again = save and lock it in place
;
; Ctrl+Alt+O (or double-click the tray icon) = settings window with the opacity slider
#NoEnv
#SingleInstance Force
SetBatchLines -1
DetectHiddenWindows, On

imgFile := A_ScriptDir "\mana overlay 2.png"
iniFile := A_ScriptDir "\ManaOverlay.ini"
robloxWin := "ahk_exe RobloxPlayerBeta.exe"

; Position is measured from the top-left of the Roblox game area (below the title bar).
; Defaults were measured from your screenshot; adjust mode fine-tunes them.
IniRead, offX, %iniFile%, Overlay, x, 15
IniRead, offY, %iniFile%, Overlay, y, 503
IniRead, ovW,  %iniFile%, Overlay, w, 42
IniRead, ovH,  %iniFile%, Overlay, h, 344
IniRead, opacity, %iniFile%, Overlay, opacity, 100   ; 10-100 percent

; ----- Load the PNG with GDI+ (keeps its see-through parts see-through) -----
DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
VarSetCapacity(si, A_PtrSize = 8 ? 24 : 16, 0), NumPut(1, si, 0, "UInt")
DllCall("gdiplus\GdiplusStartup", "UPtr*", gdipToken, "Ptr", &si, "Ptr", 0)
DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", imgFile, "Ptr*", pBitmap)
if (!pBitmap) {
    MsgBox, 16, Mana Overlay, Couldn't load:`n%imgFile%`n`nPut this script in the same folder as the image.
    ExitApp
}
DllCall("gdiplus\GdipGetImageWidth", "Ptr", pBitmap, "UInt*", imgW)
DllCall("gdiplus\GdipGetImageHeight", "Ptr", pBitmap, "UInt*", imgH)
OnExit("Cleanup")

; ----- Overlay window: layered (per-pixel transparency), click-through, always on top -----
Gui, +E0x80000 +E0x20 -Caption +AlwaysOnTop +ToolWindow +HwndOvHwnd
Gui, Show, x0 y0 w1 h1 NA Hide
editMode := false
shown := false
lastX := "", lastY := ""
lastTop := 0
settingsOpen := false
Redraw()
; Tray menu: double-click the icon (or pick "Settings") to open the opacity slider
Menu, Tray, Add
Menu, Tray, Add, Settings (opacity), ShowSettings
Menu, Tray, Default, Settings (opacity)
OnMessage(0x7E, "DisplayChanged")  ; screen resolution/monitor changed: redraw
OnMessage(0x201, "StartDrag")   ; left-click on the overlay in adjust mode = drag it
SetTimer, Follow, 150   ; check Roblox's window 6-7 times a second (light on the CPU)
return

; Keep the overlay glued to the mana bar, and only show it while Roblox is active
Follow:
if !WinExist(robloxWin) || (!WinActive(robloxWin) && !editMode && !settingsOpen) {   ; stays visible while the settings window is open, so you can preview
    if (shown)
        DllCall("ShowWindow", "Ptr", OvHwnd, "Int", 0)   ; hide
    shown := false
    return
}
if (editMode)
    return                      ; you're dragging it: don't fight the mouse
GetClientOrigin(WinExist(robloxWin), cx, cy)
x := cx + offX, y := cy + offY
if (!shown || x != lastX || y != lastY) {
    WinMove, ahk_id %OvHwnd%,, %x%, %y%
    lastX := x, lastY := y
}
if (!shown) {
    Redraw()                                            ; redraw the image every time it appears (same as restarting the script)
    DllCall("ShowWindow", "Ptr", OvHwnd, "Int", 4)       ; show without stealing focus
    shown := true
}
if (A_TickCount - lastTop > 5000) {                    ; re-apply always-on-top every 5 seconds (Windows sometimes drops it)
    DllCall("SetWindowPos", "Ptr", OvHwnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
    lastTop := A_TickCount
}
return

; ----- Settings window (opacity slider) -----
^!o::
ShowSettings:
Gui, Set:Destroy
Gui, Set:New, +AlwaysOnTop, Mana Overlay
Gui, Set:Font, s10, Segoe UI
Gui, Set:Margin, 14, 12
Gui, Set:Add, Text, , Opacity
Gui, Set:Add, Text, x+8 w50 vOpText, %opacity%`%
Gui, Set:Add, Slider, xm w220 Range10-100 TickInterval10 AltSubmit vopacity gOpacityChanged, %opacity%
Gui, Set:Font, s9
Gui, Set:Add, Text, xm w220 c666666, Ctrl+Alt+M in Roblox = move / resize
Gui, Set:Show, AutoSize
settingsOpen := true
return

SetGuiClose:
Gui, Set:Destroy
settingsOpen := false
return

OpacityChanged:
Gui, Set:Submit, NoHide
GuiControl, Set:, OpText, %opacity%`%
Redraw()
IniWrite, %opacity%, %iniFile%, Overlay, opacity
return

; ----- Adjust mode -----
^!m::
editMode := !editMode
if (editMode) {
    WinSet, ExStyle, -0x20, ahk_id %OvHwnd%   ; not click-through, so you can drag it
    DllCall("ShowWindow", "Ptr", OvHwnd, "Int", 4)
    shown := true
    ToolTip, Adjust mode: drag to move`, arrows to resize (Shift = faster)`, R = original size`nCtrl+Alt+M = save
} else {
    WinSet, ExStyle, +0x20, ahk_id %OvHwnd%   ; click-through again
    ToolTip
    WinGetPos, wx, wy,,, ahk_id %OvHwnd%
    if WinExist(robloxWin) {
        GetClientOrigin(WinExist(robloxWin), cx, cy)
        offX := wx - cx, offY := wy - cy
    }
    IniWrite, %offX%, %iniFile%, Overlay, x
    IniWrite, %offY%, %iniFile%, Overlay, y
    IniWrite, %ovW%, %iniFile%, Overlay, w
    IniWrite, %ovH%, %iniFile%, Overlay, h
    lastX := ""
}
return

#If editMode
Up::Resize(0, -1)
Down::Resize(0, 1)
Left::Resize(-1, 0)
Right::Resize(1, 0)
+Up::Resize(0, -10)
+Down::Resize(0, 10)
+Left::Resize(-10, 0)
+Right::Resize(10, 0)
r::
ovW := imgW, ovH := imgH
Redraw()
return
#If

Resize(dw, dh) {
    global ovW, ovH
    ovW := Max(4, ovW + dw), ovH := Max(4, ovH + dh)
    Redraw()
}

StartDrag(wParam, lParam, msg, hwnd) {
    global OvHwnd, editMode
    if (editMode && hwnd = OvHwnd)
        PostMessage, 0xA1, 2,,, ahk_id %OvHwnd%
}

; Draw the PNG at ovW x ovH into the layered window (nearest-neighbour so pixel art stays sharp)
Redraw() {
    global OvHwnd, pBitmap, ovW, ovH, opacity
    blend := 0x01000000 | (Round(opacity * 255 / 100) << 16)   ; per-pixel alpha + overall opacity
    w := ovW, h := ovH
    hdc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    VarSetCapacity(bi, 40, 0)
    NumPut(40, bi, 0, "UInt"), NumPut(w, bi, 4, "Int"), NumPut(-h, bi, 8, "Int")
    NumPut(1, bi, 12, "UShort"), NumPut(32, bi, 14, "UShort")
    hbm := DllCall("CreateDIBSection", "Ptr", hdc, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
    obm := DllCall("SelectObject", "Ptr", hdc, "Ptr", hbm, "Ptr")
    DllCall("gdiplus\GdipCreateFromHDC", "Ptr", hdc, "Ptr*", G)
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", G, "Int", 5)   ; nearest neighbour
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", G, "Int", 4)     ; half-pixel offset
    DllCall("gdiplus\GdipDrawImageRectI", "Ptr", G, "Ptr", pBitmap, "Int", 0, "Int", 0, "Int", w, "Int", h)
    VarSetCapacity(sz, 8), NumPut(w, sz, 0, "Int"), NumPut(h, sz, 4, "Int")
    VarSetCapacity(src, 8, 0)
    DllCall("UpdateLayeredWindow", "Ptr", OvHwnd, "Ptr", 0, "Ptr", 0, "Ptr", &sz, "Ptr", hdc
        , "Ptr", &src, "UInt", 0, "UInt*", blend, "UInt", 2)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", G)
    DllCall("SelectObject", "Ptr", hdc, "Ptr", obm)
    DllCall("DeleteObject", "Ptr", hbm)
    DllCall("DeleteDC", "Ptr", hdc)
}

GetClientOrigin(hwnd, ByRef x, ByRef y) {
    VarSetCapacity(pt, 8, 0)
    DllCall("ClientToScreen", "Ptr", hwnd, "Ptr", &pt)
    x := NumGet(pt, 0, "Int"), y := NumGet(pt, 4, "Int")
}

Cleanup() {
    global pBitmap, gdipToken
    DllCall("gdiplus\GdipDisposeImage", "Ptr", pBitmap)
    DllCall("gdiplus\GdiplusShutdown", "UPtr", gdipToken)
}

DisplayChanged() {
    Redraw()
}
