#include-once
; Pet tools screens: signature pixels and OCR regions for the in-game pet windows, the client capture and the energy globe.
; Everything is in game-client coordinates (800x600). Only looks at the screen: never sends keys or clicks.
#include <GDIPlus.au3>
#include <ScreenCapture.au3>
#include <WinAPIConv.au3>
#include <WinAPISysWin.au3>
#include <APISysConstants.au3>
#include "RunLogic.au3"
#include "ReadLogic.au3"
#include "GameData.au3"

Global $g_aPSSig[0][5] ; [window, x, y, colour, tolerance]
Global $g_mPSHits[], $g_mPSLast[] ; per window: consecutive matches, and when it was last checked

; Measured on .superpowers/captures/petstats.png (pet window, Talents page) against game.png (HUD, no window):
; each point is flat (5x5 within 10) on the pet window and differs by more than 80 on some channel in game.png.
; Window chrome only, not the portrait, bars or text that change from pet to pet. Tolerance as in Screens.au3.
; "hatch" is the own-pets hatch window and the Hatch Kiosk (one layout): measured on hatch_own.png and kiosk.png, each
; point the same colour (within 6) on both, flat (5x5 within 5) and more than 80 away from game.png and petstats.png.
Func _PS_LoadSignatures()
	Local $aEmpty[0][5]
	$g_aPSSig = $aEmpty
	_PS_AddSig("pet", 404, 340, 0x730C29, 20) ; dark red frame left of the stat lines
	_PS_AddSig("pet", 660, 338, 0xB69462, 20) ; parchment between the Intellect bar and Agility: a window over the stats stops the read
	_PS_AddSig("pet", 450, 150, 0xC8AE91, 20) ; right-page parchment left of the level name
	_PS_AddSig("pet", 284, 40, 0xC2AA88, 20) ; left-page parchment under the PETS banner
	_PS_AddSig("pet", 163, 216, 0xB5493F, 20) ; red TALENTS tab between the label and the count (Derby page: unverified)
	_PS_AddSig("hatch", 400, 457, 0x5D92D3, 20) ; blue strip between the two pages
	_PS_AddSig("hatch", 34, 251, 0x5977A5, 20) ; blue margin left of the left page
	_PS_AddSig("hatch", 753, 462, 0x588BD3, 20) ; blue margin right of the right page
	_PS_AddSig("hatch", 310, 162, 0xB59663, 20) ; parchment between the left WILL and POWER labels: a talent tooltip there stops the read
	_PS_AddSig("hatch", 645, 197, 0x001442, 20) ; right DERBY bar between the label and the count
EndFunc

Func _PS_AddSig($sWin, $iX, $iY, $iColour, $iTol)
	Local $n = UBound($g_aPSSig)
	ReDim $g_aPSSig[$n + 1][5]
	$g_aPSSig[$n][0] = $sWin
	$g_aPSSig[$n][1] = $iX
	$g_aPSSig[$n][2] = $iY
	$g_aPSSig[$n][3] = $iColour
	$g_aPSSig[$n][4] = $iTol
EndFunc

; Screen position of the game's client area [x, y], or "" when there is no game window, it is minimised
; or its client area isn't 800x600.
Func _PS_GameClientOrigin()
	Local $h = WinGetHandle($PD_GAME_WINDOW)
	If @error Or BitAND(WinGetState($h), 16) Then Return ""
	Local $aSize = WinGetClientSize($h)
	If Not IsArray($aSize) Or $aSize[0] <> 800 Or $aSize[1] <> 600 Then Return ""
	Local $tPt = DllStructCreate($tagPOINT)
	_WinAPI_ClientToScreen($h, $tPt)
	If @error Then Return ""
	Local $a[2] = [DllStructGetData($tPt, 1), DllStructGetData($tPt, 2)]
	Return $a
EndFunc

Func _PS_Near($iA, $iB, $iTol)
	For $iShift In StringSplit("0,8,16", ",", 2)
		If Abs(BitAND(BitShift($iA, $iShift), 0xFF) - BitAND(BitShift($iB, $iShift), 0xFF)) > $iTol Then Return False
	Next
	Return True
EndFunc

; True once every signature pixel of $sWin ("pet", "hatch", "kiosk") matched on two checks in a row.
; Checks more than 2.5 s apart don't count as "in a row". A window with no signature rows is never open.
; @extended = 1 when every pixel matched on this check, even while the chain is still short.
Func _PS_IsOpen($sWin)
	Local $bSeen = False, $a = _PS_GameClientOrigin()
	If IsArray($a) Then
		For $i = 0 To UBound($g_aPSSig) - 1
			If $g_aPSSig[$i][0] <> $sWin Then ContinueLoop
			$bSeen = _PS_Near(PixelGetColor($a[0] + $g_aPSSig[$i][1], $a[1] + $g_aPSSig[$i][2]), $g_aPSSig[$i][3], $g_aPSSig[$i][4])
			If Not $bSeen Then ExitLoop
		Next
	EndIf
	Local $iHits = (MapExists($g_mPSHits, $sWin) And TimerDiff($g_mPSLast[$sWin]) < 2500) ? $g_mPSHits[$sWin] : 0
	$g_mPSHits[$sWin] = $bSeen ? $iHits + 1 : 0
	$g_mPSLast[$sWin] = TimerInit()
	Return SetExtended($bSeen ? 1 : 0, $g_mPSHits[$sWin] >= 2)
EndFunc

; Saves the game's 800x600 client area to $sPng. False when the game isn't there or the capture failed.
Func _PS_Capture($sPng)
	Local $a = _PS_GameClientOrigin()
	If Not IsArray($a) Then Return False
	FileDelete($sPng)
	Return _ScreenCapture_Capture($sPng, $a[0], $a[1], $a[0] + 799, $a[1] + 599, False) And FileExists($sPng)
EndFunc

; Energy on the HUD globe, 0..999, or -1. Reads only when the game (800x600, not minimised) itself shows the number's
; box, in front or not (_PS_Shows: a window over the globe gives garbage), and _GD_Digits() has all ten font digits.
; One screen capture of the box per read, two reads ~250 ms apart that must agree. Never sends input.
Func _PS_ReadEnergy()
	Local $mD = _GD_Digits(), $sFirst = ""
	For $i = 0 To 9
		If Not MapExists($mD, String($i)) Then Return -1
	Next
	For $iTry = 0 To 1
		If $iTry Then Sleep(250)
		Local $a = _PS_GameClientOrigin(), $hGame = WinGetHandle($PD_GAME_WINDOW)
		If Not IsArray($a) Or Not $hGame Then Return -1
		; the box: client x 46..88, y 546..561; the digits sit at about x 55..73, y 546..560 with two of them, three stay
		; inside. It starts below row 545, where a full globe's glossy highlight is as bright as the digits.
		If Not _PS_Shows($hGame, $a[0] + 46, $a[1] + 546, $a[0] + 88, $a[1] + 561) Then Return -1
		Local $hBmp = _ScreenCapture_Capture("", $a[0] + 46, $a[1] + 546, $a[0] + 88, $a[1] + 561, False)
		If Not $hBmp Then Return -1
		Local $hImg = _GDIPlus_BitmapCreateFromHBITMAP($hBmp)
		_WinAPI_DeleteObject($hBmp)
		Local $s = _PS_EnergyDigits($hImg, 0, 0, $mD)
		_GDIPlus_BitmapDispose($hImg)
		If $s = "" Or ($iTry And $s <> $sFirst) Then Return -1
		$sFirst = $s
	Next
	Return Int($sFirst)
EndFunc

; True when window $hGame itself is what the screen shows at the four corners and the centre of the box (screen
; coordinates, inclusive): each point's window, taken up to its root, is $hGame. False when anything covers them.
; ponytail: five points, so a small window over just the inside of the box isn't seen; sample more if that happens.
Func _PS_Shows($hGame, $iL, $iT, $iR, $iB)
	Local $aX[5] = [$iL, $iR, $iL, $iR, Int(($iL + $iR) / 2)], $aY[5] = [$iT, $iT, $iB, $iB, Int(($iT + $iB) / 2)]
	Local $tPt = DllStructCreate($tagPOINT)
	For $i = 0 To 4
		DllStructSetData($tPt, 1, $aX[$i])
		DllStructSetData($tPt, 2, $aY[$i])
		If _WinAPI_GetAncestor(_WinAPI_WindowFromPoint($tPt), $GA_ROOT) <> $hGame Then Return False
	Next
	Return True
EndFunc

; The energy number in the 43x16 box at $iX, $iY of a GDI+ bitmap, read with digit masks $mD, or "". First with the
; usual yellow mask; if that fails, with the strict one: a full globe's fill is yellow too (C7C709..E0E0xx) and merges
; with the digits (FFFF00/EDED00, black outline), which only the strict mask keeps apart.
Func _PS_EnergyDigits($hImg, $iX, $iY, $mD)
	Local $s = _RL_Digits(_PS_YellowRows($hImg, $iX, $iY, 43, 16), $mD)
	If $s = "" Then $s = _RL_Digits(_PS_YellowRows($hImg, $iX, $iY, 43, 16, 229, 229, 110), $mD)
	Return $s
EndFunc

; 0/1 rows of a box of a GDI+ bitmap: 1 where the pixel is the HUD numbers' yellow (R > $iR, G > $iG, B < $iB).
Func _PS_YellowRows($hImg, $iX, $iY, $iW, $iH, $iR = 170, $iG = 150, $iB = 110)
	Local $aRows[$iH]
	Local $tData = _GDIPlus_BitmapLockBits($hImg, $iX, $iY, $iW, $iH, $GDIP_ILMREAD, $GDIP_PXF32RGB)
	If @error Or Not IsDllStruct($tData) Then Return $aRows
	; A screen capture (HBITMAP) is bottom-up: Stride is negative, so each row is found from Scan0 + y * Stride.
	Local $iStride = DllStructGetData($tData, "Stride"), $pScan0 = DllStructGetData($tData, "Scan0")
	For $y = 0 To $iH - 1
		Local $tPix = DllStructCreate("dword[" & $iW & "]", $pScan0 + $y * $iStride)
		Local $s = ""
		For $x = 1 To $iW
			Local $c = DllStructGetData($tPix, 1, $x)
			$s &= (BitAND(BitShift($c, 16), 0xFF) > $iR And BitAND(BitShift($c, 8), 0xFF) > $iG And BitAND($c, 0xFF) < $iB) ? "1" : "0"
		Next
		$aRows[$y] = $s
	Next
	_GDIPlus_BitmapUnlockBits($hImg, $tData)
	Return $aRows
EndFunc

; The six talent rows of the pet window by background, e.g. "TTTT?T" (see _RL_RowKind); "" without a game.
Func _PS_TalentRows()
	Local $a = _PS_GameClientOrigin(), $s = ""
	If Not IsArray($a) Then Return ""
	For $i = 0 To 5
		$s &= _RL_RowKind(PixelGetColor($a[0] + 110, $a[1] + 246 + 35 * $i))
	Next
	Return $s
EndFunc

; Regions for the helper's ocr command, "name:x,y,w,h[:mode];...". Region names are what _RL_ReadPet and
; _RL_ReadHatch read. Pet: measured on petstats.png. Name, rank and talent rows as in the brief; species, XP and the stat
; values are wider than the brief's boxes, which gave no 2-of-3 agreement on that capture (species "SCALY" twice, XP and three stats).
; Hatch: measured on kiosk.png and hatch_own.png, per side (L, R): name, species, Talents and Derby counts, the five stat
; lines (dark: thresholded, which made every stat read), ten slot rows by OCR plus their ink (dark text width: the rarity
; words OCR can't read, "RARE" never; yellow text width: a learned name with a word dropped), the Wow badge star, and the
; cost line under the left page.
Func _PS_Regions($sWin)
	If $sWin = "hatch" Then
		Local $sH = "cost:78,553,222,42"
		For $iSide = 0 To 1
			Local $c = $iSide ? "R" : "L", $x = $iSide ? 342 : 0
			$sH &= ";name" & $c & ":" & (115 + $iSide * 350) & ",2,225,26;species" & $c & ":" & (120 + $iSide * 345) & ",46,235,28"
			$sH &= ";talents" & $c & ":" & (88 + $iSide * 342) & ",182,140,20;derby" & $c & ":" & (233 + $iSide * 342) & ",182,140,20"
			$sH &= ";wow" & $c & ":" & (115 + $iSide * 558) & ",120,21,20:badge"
			For $i = 0 To 4
				$sH &= ";" & $RL_STATS[$i] & $c & ":" & ($iSide ? 434 : 258) & "," & (79 + 20 * $i) & ",116,18:dark"
			Next
			For $i = 0 To 9
				$sH &= ";slot" & $c & ($i + 1) & ":" & (90 + $x) & "," & Int(208 + 35.5 * $i) & ",245,24"
				$sH &= ";ink" & $c & ($i + 1) & ":" & (95 + $x) & "," & Int(210 + 35.5 * $i) & ",235,20:ink"
			Next
		Next
		Return $sH
	EndIf
	If $sWin <> "pet" Then Return ""
	Local $s = "name:440,52,250,30;species:460,100,220,26;rank:530,135,80,22;xp:590,176,120,26"
	For $i = 0 To 4
		$s &= ";" & $RL_STATS[$i] & ":590," & (241 + 50 * $i) & ",110,28"
	Next
	For $i = 0 To 5
		$s &= ";talent" & ($i + 1) & ":80," & (235 + 35 * $i) & ",270,22"
	Next
	Return $s
EndFunc
