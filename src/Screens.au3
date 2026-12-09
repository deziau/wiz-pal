#include-once
; Screen signatures: pixels that only appear on a given game screen, measured from the game window's top-left.
; Names used by the engine: "location" (world picker), "results", "snacks" (snack picker), "world" (back in the world).
; Empty until the in-game capture session; a screen with no rows falls back to 1.5.1's fixed delay.
#include "RunLogic.au3"

Global $g_aScreens[0][5] ; [name, x, y, colour, tolerance]
Global $g_aGamePos[4] = [0, 0, 0, 0] ; game window position, set by the engine before reading the screen

Func _PD_AddScreen($sName, $iX, $iY, $iColour, $iTol)
	Local $n = UBound($g_aScreens)
	ReDim $g_aScreens[$n + 1][5]
	$g_aScreens[$n][0] = $sName
	$g_aScreens[$n][1] = $iX
	$g_aScreens[$n][2] = $iY
	$g_aScreens[$n][3] = $iColour
	$g_aScreens[$n][4] = $iTol
EndFunc

Func _PD_HasScreen($sName)
	For $i = 0 To UBound($g_aScreens) - 1
		If $g_aScreens[$i][0] = $sName Then Return True
	Next
	Return False
EndFunc

; True when every signature pixel of the screen matches right now. False when it doesn't or has no rows.
Func _PD_ScreenSeen($sName)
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
