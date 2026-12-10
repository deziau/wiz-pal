#include-once
; Pet tools screens: signature pixels and OCR regions for the in-game pet windows, and the client capture.
; Everything is in game-client coordinates (800x600). Only looks at the screen: never sends keys or clicks.
#include <ScreenCapture.au3>
#include <WinAPIConv.au3>
#include "RunLogic.au3"
#include "ReadLogic.au3"

Global $g_aPSSig[0][5] ; [window, x, y, colour, tolerance]
Global $g_mPSHits[], $g_mPSLast[] ; per window: consecutive matches, and when it was last checked

; Measured on .superpowers/captures/petstats.png (pet window, Talents page) against game.png (HUD, no window):
; each point is flat (5x5 within 10) on the pet window and differs by more than 80 on some channel in game.png.
; Window chrome only, not the portrait, bars or text that change from pet to pet. Tolerance as in Screens.au3.
; Hatch and Kiosk windows have no rows yet (no captures), so they never count as open.
Func _PS_LoadSignatures()
	Local $aEmpty[0][5]
	$g_aPSSig = $aEmpty
	_PS_AddSig("pet", 404, 340, 0x730C29, 20) ; dark red frame left of the stat lines
	_PS_AddSig("pet", 660, 338, 0xB69462, 20) ; parchment between the Intellect bar and Agility: a window over the stats stops the read
	_PS_AddSig("pet", 450, 150, 0xC8AE91, 20) ; right-page parchment left of the level name
	_PS_AddSig("pet", 284, 40, 0xC2AA88, 20) ; left-page parchment under the PETS banner
	_PS_AddSig("pet", 163, 216, 0xB5493F, 20) ; red TALENTS tab between the label and the count (Derby page: unverified)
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

; The six talent rows of the pet window by background, e.g. "TTTT?T" (see _RL_RowKind); "" without a game.
Func _PS_TalentRows()
	Local $a = _PS_GameClientOrigin(), $s = ""
	If Not IsArray($a) Then Return ""
	For $i = 0 To 5
		$s &= _RL_RowKind(PixelGetColor($a[0] + 110, $a[1] + 246 + 35 * $i))
	Next
	Return $s
EndFunc

; OCR regions for the helper's ocr command, "name:x,y,w,h;...". Region names are what _RL_ReadPet reads.
; Measured on petstats.png. Name, rank and talent rows as in the brief; species, XP and the stat values are wider
; than the brief's boxes, which gave no 2-of-3 agreement on that capture (species "SCALY" twice, XP and three stats).
Func _PS_Regions($sWin)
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
