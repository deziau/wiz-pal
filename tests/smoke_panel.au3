; Smoke test for the built WizPal.exe, driven through --demo. Never presses Start while the game is open
; (the demo never touches the game, but a real run would), and works on a temp copy so real settings are untouched.
; Control order contract with src/Panel.au3: Edit1 = Games, Edit2 = Load wait, Edit3 = Tolerance, Edit4 = log.
#include "Assert.au3"
#include <WinAPI.au3>
#include <WindowsConstants.au3>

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
FileWrite($sDir & "\PetDancePal.ini", "[Settings]" & @CRLF & "Games=7" & @CRLF & "WizardCity=0" & @CRLF)
FileWrite($sDir & "\PetDanceScript.ini", "[Settings]" & @CRLF & "Games=3" & @CRLF) ; older file: PetDancePal.ini wins

Local $iPid = Run('"' & $sDir & '\WizPal.exe" --demo', $sDir)
Local $h = WinWait("Wiz Pal 2.0", "", 10)
_Assert($h <> 0, "panel opened")
If $h = 0 Then _AssertDone()
Sleep(500)
Local $aPos = WinGetPos($h)
_Assert($aPos[2] = 440 And $aPos[3] = 600, "outer size 440x600 (got " & $aPos[2] & "x" & $aPos[3] & ")")
_Assert(ControlGetText($h, "", "Edit1") = "7", "migrated Games = 7")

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
Sleep(1500)
_Assert(StringInStr(ControlGetText($h, "", "Edit4"), "Game 1"), "log shows game 1")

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
While TimerDiff($t) < 30000 And Not StringInStr(ControlGetText($h, "", "Edit4"), "Finished")
	Sleep(200)
WEnd
_Assert(StringInStr(ControlGetText($h, "", "Edit4"), "Finished"), "demo finishes")
Sleep(300)
_Assert(Not BitAND(_WinAPI_GetWindowLong($h, $GWL_EXSTYLE), $WS_EX_NOACTIVATE), "no-activate cleared after run")

; copy log
ClipPut("")
ControlClick($h, "", "[CLASS:Static; TEXT:Copy]")
Sleep(300)
_Assert(StringInStr(ClipGet(), "Finished"), "copy log")

; close
WinClose($h)
_Assert(ProcessWaitClose($iPid, 5) = 1, "exits on close")
_Assert(Not FileExists(@TempDir & "\WizPal"), "temp art removed")
_Assert(IniRead($sDir & "\WizPal.ini", "LastRun", "Summary", "") <> "", "last run saved")
DirRemove($sDir, 1)
_AssertDone()

Func _Near($iA, $iB)
	For $s = 0 To 16 Step 8
		If Abs(BitAND(BitShift($iA, $s), 0xFF) - BitAND(BitShift($iB, $s), 0xFF)) > 12 Then Return False
	Next
	Return True
EndFunc
