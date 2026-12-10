#include "Assert.au3"
#include <GDIPlus.au3>
#include "..\src\PetScreens.au3"

; _PS_Shows plumbing, read-only: a one-pixel box is shown by the root window under it, and not by a window that isn't there
Local $tC = DllStructCreate($tagPOINT)
DllStructSetData($tC, 1, Int(@DesktopWidth / 2))
DllStructSetData($tC, 2, Int(@DesktopHeight / 2))
Local $hUnder = _WinAPI_GetAncestor(_WinAPI_WindowFromPoint($tC), $GA_ROOT)
_Assert(_PS_Shows($hUnder, Int(@DesktopWidth / 2), Int(@DesktopHeight / 2), Int(@DesktopWidth / 2), Int(@DesktopHeight / 2)), "Shows: the window under a point shows it")
_Assert(Not _PS_Shows(HWnd(0x7FFFFFF0), 0, 0, @DesktopWidth - 1, @DesktopHeight - 1), "Shows: a window that isn't there shows nothing")

; The signature rows against the saved captures (gitignored, so skipped on other PCs): a window counts as open only
; on its own captures. hatch.png is the kiosk with a talent tooltip over the left stats: it must not count.
Local $sDir = @ScriptDir & "\..\.superpowers\captures\"
If Not FileExists($sDir & "kiosk.png") Or Not FileExists($sDir & "hatch_own.png") Or Not FileExists($sDir & "petstats.png") Or Not FileExists($sDir & "game.png") Then
	ConsoleWrite("SKIP signatures: captures not found" & @CRLF)
	_Assert(True, "skipped")
	_AssertDone()
EndIf
_GDIPlus_Startup()
_PS_LoadSignatures()
Local $aCases[6][3] = [["kiosk.png", "hatch", True], ["hatch_own.png", "hatch", True], ["hatch.png", "hatch", False], _
		["petstats.png", "hatch", False], ["game.png", "hatch", False], ["petstats.png", "pet", True]]
For $i = 0 To UBound($aCases) - 1
	Local $hImg = _GDIPlus_BitmapCreateFromFile($sDir & $aCases[$i][0]), $bAll = True, $n = 0
	For $j = 0 To UBound($g_aPSSig) - 1
		If $g_aPSSig[$j][0] <> $aCases[$i][1] Then ContinueLoop
		$n += 1
		Local $iRGB = BitAND(_GDIPlus_BitmapGetPixel($hImg, $g_aPSSig[$j][1], $g_aPSSig[$j][2]), 0xFFFFFF)
		If Not _PS_Near($iRGB, $g_aPSSig[$j][3], $g_aPSSig[$j][4]) Then $bAll = False
	Next
	_GDIPlus_BitmapDispose($hImg)
	_Assert($n >= 4 And $bAll = $aCases[$i][2], $aCases[$i][1] & " on " & $aCases[$i][0] & ": " & ($bAll ? "matches" : "no match"))
Next

; The energy globe: game.png shows 13 (the usual yellow mask reads it), hud3.png 99 on a full, yellow globe (only the
; strict mask reads it). Yellow rows of the number's box, read with the font digits of a real build (skipped without
; the install: no font data in the repo; hud3.png is optional).
Local $hHud = _GDIPlus_BitmapCreateFromFile($sDir & "game.png")
Local $aY = _PS_YellowRows($hHud, 46, 546, 43, 16)
_Assert(UBound($aY) = 16 And StringLen($aY[0]) = 43 And StringInStr(_ArrayToString($aY, ""), "1"), "yellow rows: 16 rows of 43, some yellow")
Local $sReal = "C:\ProgramData\KingsIsle Entertainment\Wizard101", $sOut = @TempDir & "\pdp_test_petscreens"
If _GD_IsRoot($sReal) Then
	DirRemove($sOut, 1)
	ProcessWaitClose(_GD_StartBuild(@ScriptDir & "\..\tools\WizPalHelper.ps1", $sReal, $sOut), 300)
	_Assert(_GD_Load($sOut) And _PS_EnergyDigits($hHud, 46, 546, _GD_Digits()) = "13", "energy on game.png reads 13 with the install's font digits")
	If FileExists($sDir & "hud3.png") Then
		Local $hFull = _GDIPlus_BitmapCreateFromFile($sDir & "hud3.png")
		_Assert(_RL_Digits(_PS_YellowRows($hFull, 46, 546, 43, 16), _GD_Digits()) = "", "hud3.png: the usual mask merges digits and the full globe: no read")
		_Assert(_PS_EnergyDigits($hFull, 46, 546, _GD_Digits()) = "99", "energy on hud3.png (full globe) reads 99 with the strict mask")
		_GDIPlus_BitmapDispose($hFull)
	Else
		ConsoleWrite("SKIP full globe: hud3.png not found" & @CRLF)
	EndIf
	DirRemove($sOut, 1)
Else
	ConsoleWrite("SKIP energy digits: Wizard101 not found" & @CRLF)
EndIf
_GDIPlus_BitmapDispose($hHud)
_GDIPlus_Shutdown()
_AssertDone()
