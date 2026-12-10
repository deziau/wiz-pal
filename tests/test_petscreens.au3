#include "Assert.au3"
#include <GDIPlus.au3>
#include "..\src\PetScreens.au3"

; The signature rows against the saved captures (gitignored, so skipped on other PCs): a window counts as open only
; on its own captures. hatch.png is the kiosk with a talent tooltip over the left stats: it must not count.
Local $sDir = @ScriptDir & "\..\.superpowers\captures\"
If Not FileExists($sDir & "kiosk.png") Or Not FileExists($sDir & "hatch_own.png") Or Not FileExists($sDir & "petstats.png") Then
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
_GDIPlus_Shutdown()
_AssertDone()
