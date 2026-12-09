#include-once
; Screen signatures: pixels that only appear on a given game screen, measured from the game window's top-left.
; Names used by the engine: "location" (world picker), "results", "snacks" (snack picker), "world" (back in the world).
; Empty until the in-game capture session; a screen with no rows falls back to 1.5.1's fixed delay.
#include "RunLogic.au3"

Global $g_aScreens[0][5] ; [name, x, y, colour, tolerance]
Global $g_aGamePos[4] = [0, 0, 0, 0] ; game window position, set by the engine before reading the screen

; Captured in game on 2026-12-09 with _TestingScripts/CaptureScreens.au3 (game at 0,0, 800x600).
; Each point differs from the other three screens by more than 80 on some colour channel and is flat in its
; neighbourhood. Avoided: button highlights under the mouse, snack-slot contents (depend on inventory) and the 3D scene.
Func _PD_LoadScreenSignatures()
	Local $aEmpty[0][5]
	$g_aScreens = $aEmpty
	_PD_AddScreen("location", 627, 586, 0x41121E, 20) ; world picker: dark Play button area
	_PD_AddScreen("location", 520, 482, 0x657273, 20)
	_PD_AddScreen("location", 398, 488, 0x37D5CB, 20)
	_PD_AddScreen("results", 173, 476, 0x96847B, 20) ; results: flat grey-brown panel along the bottom row
	_PD_AddScreen("results", 402, 492, 0x9C9087, 20)
	_PD_AddScreen("results", 633, 490, 0x9A897F, 20)
	_PD_AddScreen("snacks", 618, 592, 0x666666, 20) ; snack picker: Feed button greyed out until a snack is picked
	_PD_AddScreen("world", 180, 590, 0xB07AF8, 20) ; back in the world: purple interface element bottom-left
	; captured 2026-12-10: the "Try harder! Your pet has not improved" results screen - grey star outlines
	_PD_AddScreen("fail", 284, 478, 0x9898A0, 20)
	_PD_AddScreen("fail", 408, 476, 0x948F95, 20)
	_PD_AddScreen("fail", 512, 478, 0x9B989D, 20)
EndFunc

Func _PD_AddScreen($sName, $iX, $iY, $iColour, $iTol)
	Local $n = UBound($g_aScreens)
	ReDim $g_aScreens[$n + 1][5]
	$g_aScreens[$n][0] = $sName
	$g_aScreens[$n][1] = $iX
	$g_aScreens[$n][2] = $iY
	$g_aScreens[$n][3] = $iColour
	$g_aScreens[$n][4] = $iTol
EndFunc

; $sName may list alternatives, "a|b": true when any of them has a signature.
Func _PD_HasScreen($sName)
	For $sOne In StringSplit($sName, "|", 2)
		For $i = 0 To UBound($g_aScreens) - 1
			If $g_aScreens[$i][0] = $sOne Then Return True
		Next
	Next
	Return False
EndFunc

; True when every signature pixel of the screen matches right now. False when it doesn't or has no rows.
; $sName may list alternatives, "a|b": true when any of them is showing.
Func _PD_ScreenSeen($sName)
	For $sOne In StringSplit($sName, "|", 2)
		If _PD_OneScreenSeen($sOne) Then Return True
	Next
	Return False
EndFunc

Func _PD_OneScreenSeen($sName)
	Local $bAny = False
	For $i = 0 To UBound($g_aScreens) - 1
		If $g_aScreens[$i][0] <> $sName Then ContinueLoop
		$bAny = True
		Local $x = $g_aGamePos[0] + $g_aScreens[$i][1], $y = $g_aGamePos[1] + $g_aScreens[$i][2]
		PixelSearch($x, $y, $x, $y, $g_aScreens[$i][3], $g_aScreens[$i][4])
		If @error Then Return False
	Next
	Return $bAny
EndFunc

; What each signature pixel of a screen shows right now, e.g. "618,592 wanted 666666 saw 6A5411; ...".
; Logged when a screen check times out so a pasted log shows why.
Func _PD_ScreenReport($sName)
	Local $s = "", $sNames = "|" & $sName & "|"
	For $i = 0 To UBound($g_aScreens) - 1
		If Not StringInStr($sNames, "|" & $g_aScreens[$i][0] & "|") Then ContinueLoop
		Local $iSeen = PixelGetColor($g_aGamePos[0] + $g_aScreens[$i][1], $g_aGamePos[1] + $g_aScreens[$i][2])
		$s &= ($s = "" ? "" : "; ") & $g_aScreens[$i][1] & "," & $g_aScreens[$i][2] & " wanted " & Hex($g_aScreens[$i][3], 6) & " saw " & Hex($iSeen, 6)
	Next
	Return $s
EndFunc

; "seen" | "timeout" | "stopped" | "fallback" (no signature: waited $iFallbackMs instead)
Func _PD_WaitScreen($sName, $iTimeoutMs, $iFallbackMs)
	If Not _PD_HasScreen($sName) Then
		If Not _PD_Wait($iFallbackMs) Then Return "stopped"
		Return "fallback"
	EndIf
	Local $t = TimerInit()
	While TimerDiff($t) < $iTimeoutMs
		If $g_bStopRequested Then Return "stopped"
		If _PD_ScreenSeen($sName) Then Return "seen"
		Sleep(50)
	WEnd
	Return "timeout"
EndFunc
