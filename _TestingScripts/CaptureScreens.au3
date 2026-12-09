; Throwaway helper for the Pet Dance Pal in-game capture session. Not shipped.
; Reads screen colours only; it never sends keys or clicks to the game.
;   F6  capture the screen you're on (you'll be asked to name it), appended to screens.csv
;   F7  start/stop logging the arrow indicator pixels every 20 ms to arrows.csv (for the identical-arrows gap check)
;   F8  quit
#include <MsgBoxConstants.au3>

Global Const $GAME = "[CLASS:Wizard Graphical Client]"
Global $g_bLog = False, $g_hLog = -1, $g_tLog = 0
; 1.5.1 click points (world row y490, snack row y480, Play/Next/Feed, Exit) plus a few spread-out points
Global Const $POINTS[17][2] = [[174, 490], [287, 490], [402, 490], [516, 490], [631, 490], _
		[175, 480], [288, 480], [406, 480], [516, 480], [634, 480], _
		[620, 588], [627, 588], [184, 588], [30, 40], [400, 40], [780, 40], [400, 300]]

If Not WinExists($GAME) Then Exit MsgBox($MB_ICONWARNING, "Capture", "Open Wizard101 first.")
WinMove($GAME, "", 0, 0)
HotKeySet("{F6}", "_Capture")
HotKeySet("{F7}", "_ToggleLog")
HotKeySet("{F8}", "_Quit")
TrayTip("Pet Dance Pal capture", "F6 capture screen, F7 arrow log on/off, F8 quit", 10)

While 1
	If $g_bLog Then
		Local $p = WinGetPos($GAME)
		If IsArray($p) Then
			FileWriteLine($g_hLog, Round(TimerDiff($g_tLog)) & "," & _
					Hex(PixelGetColor($p[0] + 404, $p[1] + 547), 6) & "," & Hex(PixelGetColor($p[0] + 404, $p[1] + 580), 6) & "," & _
					Hex(PixelGetColor($p[0] + 393, $p[1] + 562), 6) & "," & Hex(PixelGetColor($p[0] + 425, $p[1] + 560), 6))
		EndIf
		Sleep(20)
	Else
		Sleep(100)
	EndIf
WEnd

Func _Capture()
	Local $p = WinGetPos($GAME)
	If Not IsArray($p) Then Return
	Local $sRows = "" ; read first, then ask the name (the prompt would cover the game)
	For $i = 0 To UBound($POINTS) - 1
		For $dy = -4 To 4 Step 2
			For $dx = -4 To 4 Step 2
				Local $x = $POINTS[$i][0] + $dx, $y = $POINTS[$i][1] + $dy
				$sRows &= "|" & $x & "," & $y & "," & Hex(PixelGetColor($p[0] + $x, $p[1] + $y), 6)
			Next
		Next
	Next
	Local $sName = InputBox("Capture", "Which screen is this? (e.g. location, results, snacks, world)", "", "", 320, 140)
	If @error Or $sName = "" Then Return
	Local $h = FileOpen(@ScriptDir & "\screens.csv", 1)
	For $r In StringSplit(StringTrimLeft($sRows, 1), "|", 2)
		FileWriteLine($h, $sName & "," & $r)
	Next
	FileClose($h)
	TrayTip("Captured", $sName, 3)
	WinActivate($GAME)
EndFunc

Func _ToggleLog()
	$g_bLog = Not $g_bLog
	If $g_bLog Then
		$g_hLog = FileOpen(@ScriptDir & "\arrows.csv", 2)
		FileWriteLine($g_hLog, "ms,ud_404_547,ud_404_580,lr_393_562,lr_425_560")
		$g_tLog = TimerInit()
		TrayTip("Arrow log", "on", 2)
	Else
		FileClose($g_hLog)
		TrayTip("Arrow log", "off", 2)
	EndIf
EndFunc

Func _Quit()
	If $g_bLog Then FileClose($g_hLog)
	Exit
EndFunc
