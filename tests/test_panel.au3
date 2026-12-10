#include "Assert.au3"
#include "..\src\Panel.au3"
#include <WinAPIGdi.au3>

; The panel is clamped to the monitor it is on, not always the main one, so a second monitor keeps its spot.
Local $aMon = _WinAPI_EnumDisplayMonitors()
For $i = 1 To $aMon[0][0]
	Local $aInfo = _WinAPI_GetMonitorInfo($aMon[$i][0])
	Local $tW = $aInfo[1]
	Local $aWork[4] = [DllStructGetData($tW, 1), DllStructGetData($tW, 2), DllStructGetData($tW, 3), DllStructGetData($tW, 4)]
	Local $aRect[4] = [$aWork[0] + 50, $aWork[1] + 50, 440, 600] ; x, y, w, h like WinGetPos
	Local $aArea = _PD_WorkArea($aRect)
	_Assert($aArea[0] = $aWork[0] And $aArea[1] = $aWork[1] And $aArea[2] = $aWork[2] And $aArea[3] = $aWork[3], _
			"panel on monitor " & $i & " uses that monitor's work area")
Next

; Off every screen (monitor unplugged): the nearest monitor's area, so the clamp brings it back on screen.
Local $aFar[4] = [-30000, -30000, 440, 600]
Local $aA = _PD_WorkArea($aFar)
_Assert($aA[2] - $aA[0] >= 440 And $aA[3] - $aA[1] >= 400, "far off-screen still gets a real work area")
Local $aXY = _PD_ClampToArea(-30000, -30000, 440, 600, $aA)
_Assert($aXY[0] = $aA[0] And $aXY[1] = $aA[1], "and the panel is clamped onto it")

_AssertDone()
