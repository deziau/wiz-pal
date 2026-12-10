; Smoke test for the built WizPal.exe, driven through --demo. Never presses Start while the game is open
; (the demo never touches the game, but a real run would), and works on a temp copy so real settings are untouched.
; Control order contract with src/Panel.au3: Edit1 = Games, Edit2 = Load wait, Edit3 = Tolerance, Edit4 = log.
#include "Assert.au3"
#include <WinAPI.au3>
#include <WindowsConstants.au3>
#include <WinAPISysWin.au3>
#include "..\src\TimerLogic.au3"

; Wiz Pal allows one copy at a time: if one is already open, the test's copy would exit and the test
; would end up checking the wrong window.
If ProcessExists("WizPal.exe") Then
	ConsoleWrite("FAIL Wiz Pal is already running - close it and run the smoke test again" & @CRLF)
	Exit 1
EndIf
Local $sRoot = StringLeft(@ScriptDir, StringInStr(@ScriptDir, "\", 0, -1) - 1)
Local $sDir = @TempDir & "\pdp_smoke"
DirRemove($sDir, 1)
DirCreate($sDir)
FileCopy($sRoot & "\WizPal.exe", $sDir & "\WizPal.exe")
_Assert(FileExists($sDir & "\WizPal.exe"), "exe copied")
; Pet Dance Pal settings (Games=7, no world picked) must be carried over in preference to the older 1.5 file
; WizPal.ini is made by migrating this file, so the timers seeded here arrive in WizPal.ini: Tea past due, Wraith egg
; "up to" (flag 2) in 10 min
Local $iNow = _TMR_Now()
FileWrite($sDir & "\PetDancePal.ini", "[Settings]" & @CRLF & "Games=7" & @CRLF & "WizardCity=0" & @CRLF & _
		"[Timers]" & @CRLF & "1=custom|Tea|" & ($iNow - 60) & "|0" & @CRLF & "2=egg|Wraith egg|" & ($iNow + 600) & "|2" & @CRLF & _
		"[Pets]" & @CRLF & "Test Pet=20261210120400|Test Pet|Rain Gnome|Teen|100/250|231/231||180/231|237/237|224/224|3|Pain-Giver|Blocker|???|Intellect" & @CRLF)
FileWrite($sDir & "\PetDanceScript.ini", "[Settings]" & @CRLF & "Games=3" & @CRLF) ; older file: PetDancePal.ini wins
; pet tools game-data cache: the hand-written fixture. In --demo an existing cache is loaded as-is, never rebuilt.
DirCopy($sRoot & "\tests\fixtures\gamedata", $sDir & "\WizPal-data", 1)

Local $iPid = Run('"' & $sDir & '\WizPal.exe" --demo', $sDir)
Local $h = WinWait("Wiz Pal 2.0", "", 10)
_Assert($h <> 0, "panel opened")
If $h = 0 Then _AssertDone()
Sleep(500)
Local $aPos = WinGetPos($h)
_Assert($aPos[2] = 440 And $aPos[3] = 600, "outer size 440x600 (got " & $aPos[2] & "x" & $aPos[3] & ")")
_Assert(ControlGetText($h, "", "Edit1") = "7", "migrated Games = 7")

; timers strip: the seeded timers load; a timer that came due while closed is reported once and drawn marigold
_Assert(StringInStr(WinGetText($h), "Tea ready"), "strip: Tea ready")
_Assert(StringInStr(WinGetText($h), "Wraith egg " & ChrW(0x2264) & "10 min"), "strip: up-to timer reads Wraith egg <=10 min")
_Assert(StringInStr(ControlGetText($h, "", "Edit4"), "Tea is ready (finished while closed)"), "log: Tea finished while closed")
Opt("PixelCoordMode", 2)
WinSetOnTop($h, "", 1)
Local $aClient = WinGetClientSize($h), $iChip = _PixelWait(10, $aClient[1] - 22, $h, 0xF5B83D)
_Assert(_Near($iChip, 0xF5B83D), "strip: ready chip is marigold (got " & Hex($iChip, 6) & ")")
WinSetOnTop($h, "", 0)

; digits only in Load wait
ControlSetText($h, "", "Edit2", "")
ControlSend($h, "", "Edit2", "3,2x00")
Sleep(400)
_Assert(ControlGetText($h, "", "Edit2") = "3200", "load wait digits only")

; Start with no world picked
ControlClick($h, "", "[CLASS:Static; TEXT:Start dancing]")
Sleep(600)
_Assert(StringInStr(ControlGetText($h, "", "Edit4"), "Pick at least one world to dance in."), "no world -> message")
_Assert(FileExists($sDir & "\WizPal.ini"), "settings saved on Start")

; Restore defaults
ControlClick($h, "", "[CLASS:Static; TEXT:Restore defaults]")
Sleep(400)
_Assert(ControlGetText($h, "", "Edit1") = "1" And ControlGetText($h, "", "Edit2") = "4500", "restore defaults")

; demo run: panel must not take focus while running
ControlClick($h, "", "[CLASS:Static; TEXT:Start dancing]")
Local $bNoAct = False, $t = TimerInit()
While TimerDiff($t) < 3000
	If BitAND(_WinAPI_GetWindowLong($h, $GWL_EXSTYLE), $WS_EX_NOACTIVATE) Then
		$bNoAct = True
		ExitLoop
	EndIf
	Sleep(50)
WEnd
_Assert($bNoAct, "no-activate while running")
; the strip notices the run on its next 1 s tick
$t = TimerInit()
While TimerDiff($t) < 1500 And ControlCommand($h, "", "[CLASS:Static; TEXT:+]", "IsEnabled") = 1
	Sleep(50)
WEnd
_Assert(ControlCommand($h, "", "[CLASS:Static; TEXT:+]", "IsEnabled") = 0, "strip: + disabled while running")
Sleep(1500)
_Assert(StringInStr(ControlGetText($h, "", "Edit4"), "Game 1"), "log shows game 1")

; tabs are locked during a run: clicking Pet leaves the Dance tab (and its Stop button) showing
Opt("PixelCoordMode", 2)
WinSetOnTop($h, "", 1)
ControlClick($h, "", "[CLASS:Static; TEXT:Pet]")
Sleep(300)
Local $iGo = _PixelWait(30, 399, $h, 0xF5B83D)
_Assert(_Near($iGo, 0xF5B83D), "Pet click ignored while running, Stop still visible (got " & Hex($iGo, 6) & ")")

; paused look: every read arrow tile must be repainted in paused colours (regression: floor background painted over tile 0)
WinSetOnTop($h, "", 1)
$t = TimerInit()
While TimerDiff($t) < 10000 And Not StringInStr(ControlGetText($h, "", "Edit4"), "Paused:")
	Sleep(50)
WEnd
Sleep(400)
Opt("PixelCoordMode", 2)
WinActivate($h)
Local $aTile = WinGetPos($h), $iTile0 = PixelGetColor(32, 99, $h), $iTile1 = PixelGetColor(80, 99, $h)
_Assert(_Near($iTile0, 0x6E5C1C) And _Near($iTile1, 0x6E5C1C), "paused tiles 0 and 1 drawn (got " & Hex($iTile0, 6) & ", " & Hex($iTile1, 6) & ")")
WinSetOnTop($h, "", 0)
$t = TimerInit()
While TimerDiff($t) < 30000 And Not StringInStr(ControlGetText($h, "", "Edit4"), "Finished", 1)
	Sleep(200)
WEnd
_Assert(StringInStr(ControlGetText($h, "", "Edit4"), "Finished", 1), "demo finishes")
Sleep(300)
_Assert(Not BitAND(_WinAPI_GetWindowLong($h, $GWL_EXSTYLE), $WS_EX_NOACTIVATE), "no-activate cleared after run")
Sleep(1000)
_Assert(ControlCommand($h, "", "[CLASS:Static; TEXT:+]", "IsEnabled") = 1, "strip: + enabled after run")

; copy log
ClipPut("")
ControlClick($h, "", "[CLASS:Static; TEXT:Copy]")
Sleep(300)
_Assert(StringInStr(ClipGet(), "Finished", 1), "copy log")

; pet tools: Hatch tab with two picked pets from the fixture cache
ControlClick($h, "", "[CLASS:Static; TEXT:Hatch]")
Sleep(400)
; SelectString picks the list item and sends the combo's change notification (plain ControlSetText sends none)
ControlCommand($h, "", "[CLASS:ComboBox; INSTANCE:1]", "SelectString", "Rain Gnome")
ControlCommand($h, "", "[CLASS:ComboBox; INSTANCE:2]", "SelectString", "Frontier Dragon")
Sleep(400)
_Assert(ControlCommand($h, "", "[CLASS:Static; TEXT:67%]", "IsVisible") = 1, "Hatch: Rain Gnome (Wow 9) x Frontier Dragon (Wow 10) = 67%")
_Assert(StringInStr(WinGetText($h), "Rain Gnome body"), "Hatch: body line shown")
_Assert(StringInStr(WinGetText($h), "Egg takes up to 1 d"), "Hatch: 5m and 1440m parents -> Egg takes up to 1 d")
ControlCommand($h, "", "[CLASS:ComboBox; INSTANCE:2]", "SelectString", "Piggle")
Sleep(400)
_Assert(StringInStr(WinGetText($h), "Egg takes 5 min") And Not StringInStr(WinGetText($h), "up to"), "Hatch: equal 5m parents -> Egg takes 5 min")
ControlCommand($h, "", "[CLASS:ComboBox; INSTANCE:2]", "SelectString", "Frontier Dragon")
Sleep(400)
_Assert(ControlGetText($h, "", "Edit1") = "1", "Edit1 is still Games with the Hatch tab built")
_Assert(StringInStr(ControlGetText($h, "", "Edit4"), "Finished", 1), "Edit4 is still the log with the Hatch tab built")
; I hatched it with two 5 min parents: a "Rain Gnome egg" timer for 5 min
ControlCommand($h, "", "[CLASS:ComboBox; INSTANCE:2]", "SelectString", "Piggle")
Sleep(300)
ControlClick($h, "", "[CLASS:Static; TEXT:I hatched it]")
Sleep(400)
_Assert(StringInStr(WinGetText($h), "Rain Gnome egg 5 min"), "I hatched it: Rain Gnome egg chip, 5 min")
ControlCommand($h, "", "[CLASS:ComboBox; INSTANCE:2]", "SelectString", "Frontier Dragon")
Sleep(300)
ControlClick($h, "", "[CLASS:Static; TEXT:Read again; INSTANCE:2]") ; INSTANCE:1 is the Pet page's
Sleep(300)
_Assert(StringInStr(ControlGetText($h, "", "Edit4"), "Open the hatch window or Hatch Kiosk in game and I'll read it."), "Read again asks for the hatch window")
; WinGetText sees visible text only, and the log is hidden under the page: the ask must be on the page itself
_Assert(StringInStr(WinGetText($h), "Open the hatch window or Hatch Kiosk in game and I'll read it.") And Not ControlCommand($h, "", "Edit4", "IsVisible"), "Read again: the ask shows on the Hatch page")
WinSetOnTop($h, "", 1)
WinActivate($h)
Sleep(300)
Local $iUnder = _PixelWait(30, 500, $h, 0xF7FAF8)
_Assert(_Near($iUnder, 0xF7FAF8) And Not _Near($iUnder, 0x132C2B), "log does not paint over the Hatch page (got " & Hex($iUnder, 6) & ")")
ControlClick($h, "", "[CLASS:Static; TEXT:Dance]")
Sleep(400)
$iGo = _PixelWait(30, 399, $h, 0x0F3B3A)
_Assert(_Near($iGo, 0x0F3B3A) And Not ControlCommand($h, "", "[CLASS:Static; TEXT:Read again]", "IsVisible"), "Dance tab: Start dancing visible again (got " & Hex($iGo, 6) & ")")
Local $sFocus = ControlGetFocus($h)
_Assert(Not StringRegExp($sFocus, "^(Edit[5-8]|ComboBox\d)$"), "Dance tab: focus left the Hatch page (got '" & $sFocus & "')")
WinSetOnTop($h, "", 0)

; Pet tab: the [Pets] read seeded above shows at start-up (no game, so nothing new is read)
ControlClick($h, "", "[CLASS:Static; TEXT:Pet]")
Sleep(400)
Local $sPet = WinGetText($h)
_Assert(StringInStr($sPet, "Test Pet") And StringInStr($sPet, "Rain Gnome " & ChrW(0xB7) & " Teen") And StringInStr($sPet, "read ") And StringInStr($sPet, "12:04"), "Pet: last read shown with its time")
_Assert(StringInStr($sPet, "231" & ChrW(0x2605)) And StringInStr($sPet, "180 / 231"), "Pet: stat tiles show max with a star and training as cur / max")
_Assert(StringInStr($sPet, "Pain-Giver") And StringInStr($sPet, "6%") And StringInStr($sPet, "5.8") And StringInStr($sPet, "???"), "Pet: Pain-Giver 6% (5.8) and a ??? row")
_Assert(StringInStr($sPet, "This species starts with:"), "Pet: species line")
_Assert(StringInStr($sPet, "check Intellect") And StringInStr($sPet, ", check"), "Pet: Intellect unread -> Blocker says check Intellect, read time says check")
ControlClick($h, "", "[CLASS:Static; TEXT:Read again; INSTANCE:1]")
Sleep(300)
_Assert(StringInStr(ControlGetText($h, "", "Edit4"), "Open your pet window in game and I'll read it."), "Pet: Read again asks for the pet window")
_Assert(StringInStr(WinGetText($h), "Open your pet window in game and I'll read it.") And Not ControlCommand($h, "", "Edit4", "IsVisible"), "Pet: the ask shows on the Pet page")
ControlClick($h, "", "[CLASS:Static; TEXT:Dance]")
Sleep(400)

; "+" menu, Custom: asks a name, then minutes
WinActivate($h)
ControlClick($h, "", "[CLASS:Static; TEXT:+]")
_Assert(_MenuKey("c"), "+ opens its menu")
Local $hAsk = WinWait("Custom timer", "Name", 5)
_Assert($hAsk <> 0, "Custom asks for a name")
ControlSetText($hAsk, "", "Edit1", "Bread")
ControlClick($hAsk, "", "Button1")
$hAsk = WinWait("Custom timer", "Minutes", 5)
_Assert($hAsk <> 0, "Custom asks for minutes")
ControlSetText($hAsk, "", "Edit1", "90")
ControlClick($hAsk, "", "Button1")
$t = TimerInit()
While TimerDiff($t) < 3000 And Not StringInStr(ControlGetText($h, "", "Edit4"), "Timer set: Bread")
	Sleep(100)
WEnd
_Assert(StringInStr(ControlGetText($h, "", "Edit4"), "Timer set: Bread"), "Custom: Bread timer set")
; a chip's menu: Remove takes the Rain Gnome egg off and Bread moves up into the three chips (Tea stays, still due)
; the chip text ends in a countdown, so find it by its start (control descriptions have no REGEXPTEXT)
ControlClick($h, "", _StaticStartingWith($h, "Rain Gnome egg "))
_Assert(_MenuKey("r"), "chip opens its menu")
Sleep(400)
; visible statics only: WinGetText also holds the log, which still says "Timer set: Rain Gnome egg"
_Assert(_StaticStartingWith($h, "Rain Gnome egg ") = 0, "Remove: Rain Gnome egg chip gone")
_Assert(_StaticStartingWith($h, "Bread ") <> 0 And _StaticStartingWith($h, "Tea ready") <> 0, "Remove: Bread moves up into the chips, Tea still ready")
Local $sLog1 = ControlGetText($h, "", "Edit4")

; close
WinClose($h)
_Assert(ProcessWaitClose($iPid, 5) = 1, "exits on close")
_Assert(Not FileExists(@TempDir & "\WizPal"), "temp art removed")
_Assert(IniRead($sDir & "\WizPal.ini", "LastRun", "Summary", "") <> "", "last run saved")
Local $aRows = IniReadSection($sDir & "\WizPal.ini", "Timers")
_Assert(IsArray($aRows) And $aRows[0][0] = 3, "[Timers] holds 3 rows after close (Tea, Wraith egg, Bread)")

; restart: Tea was announced already, so it is not "finished while closed" again, but its chip stays until removed
$iPid = Run('"' & $sDir & '\WizPal.exe" --demo', $sDir)
$h = WinWait("Wiz Pal 2.0", "", 10)
_Assert($h <> 0, "restart: panel opened")
Sleep(1500)
StringReplace($sLog1 & @LF & ControlGetText($h, "", "Edit4"), "finished while closed", "")
_Assert(@extended = 1, "restart: 'finished while closed' logged once across both launches (got " & @extended & ")")
_Assert(StringInStr(WinGetText($h), "Tea ready"), "restart: Tea chip still ready")
WinClose($h)
_Assert(ProcessWaitClose($iPid, 5) = 1, "restart: exits on close")
DirRemove($sDir, 1)
_AssertDone()

Func _Near($iA, $iB)
	For $s = 0 To 16 Step 8
		If Abs(BitAND(BitShift($iA, $s), 0xFF) - BitAND(BitShift($iB, $s), 0xFF)) > 12 Then Return False
	Next
	Return True
EndFunc

; Waits up to 2 s for the pixel to match: something else on the desktop (Alt-Tab, a toast) can pass over the panel.
; A real overpaint by a 2.0 control persists, so it still fails.
Func _PixelWait($x, $y, $hWnd, $iWant)
	Local $c, $t = TimerInit()
	Do
		$c = PixelGetColor($x, $y, $hWnd)
		If _Near($c, $iWant) Then ExitLoop
		Sleep(100)
	Until TimerDiff($t) > 2000
	Return $c
EndFunc

; Picks a popup menu item by its underlined letter. The key goes to Wiz Pal's own visible menu window, never the game
; (a hidden #32768 window from an earlier menu can linger, so wait for a visible one of the panel's process).
Func _MenuKey($sKey)
	Local $t = TimerInit()
	Do
		Local $a = WinList("[CLASS:#32768]")
		For $i = 1 To $a[0][0]
			If WinGetProcess($a[$i][1]) = $iPid And BitAND(WinGetState($a[$i][1]), 2) Then
				Sleep(100)
				ControlSend($a[$i][1], "", "", $sKey)
				Return True
			EndIf
		Next
		Sleep(50)
	Until TimerDiff($t) > 3000
	Return False
EndFunc

; Handle of the first visible static under $hWnd whose text starts with $sStart, or 0.
Func _StaticStartingWith($hWnd, $sStart)
	Local $a = _WinAPI_EnumChildWindows($hWnd, True)
	If Not IsArray($a) Then Return 0
	For $i = 1 To $a[0][0]
		If $a[$i][1] = "Static" And StringLeft(ControlGetText($hWnd, "", $a[$i][0]), StringLen($sStart)) == $sStart Then Return $a[$i][0]
	Next
	Return 0
EndFunc
