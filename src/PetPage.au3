#include-once
; Wiz Pal Pet page: reads the in-game pet window by itself while idle and shows the pet's stats and talent values.
; Included by PetTools.au3 after its globals. Reading = capture the game client, then the helper's ocr command in the
; background (Run, polled from _PP_Tick, never waited on). Only looks at the screen: never sends keys or clicks.
; Reads are remembered in WizPal.ini [Pets], key = pet name ("(name unread)" when the name couldn't be read).
#include "PetScreens.au3"

Global Const $PP_ASK = "Open your pet window in game and I'll read it."
Global Const $PP_WIKI_KINDS = "|damage|resist|pierce|accuracy|" ; checked against the wiki; other % kinds get a "≈"
Global $g_mPPRead = "", $g_iPPPid = 0, $g_hPPTimer = 0, $g_bPPWasOpen = False, $g_sPPRows = "", $g_sPPHatchAuto = ""
Global $g_iPPDataN = 0
Global $g_idPPName, $g_idPPSub, $g_idPPPortrait, $g_idPPSchool, $g_idPPWow, $g_idPPXPFill, $g_idPPXPRest, $g_idPPXPText
Global $g_aidPPTile[5][5] ; icon, value, name, box, edge
Global $g_aidPPRow[6][7] ; icon, name, kind, big, small, box, edge
Global $g_idPPHintBar, $g_idPPHint, $g_idPPSpecies, $g_idPPLearn, $g_idPPReadAt, $g_idPPAsk, $g_idPPReadAgain

; Builds the page on $g_hPTPet (call after the Hatch page and the game-data load) and shows the last remembered read.
Func _PP_Build($W)
	GUISwitch($g_hPTPet)
	Local $iCard = $PD_C_TEAL, $iRow = 0xFFFFFF, $iEdge = 0xDBE4E1
	; card (8..110): controls first, the box behind them last (see _PP_Box)
	$g_idPPPortrait = _PT_Pic(24, 26, 64, 64)
	$g_idPPName = _PD_Label("", 98, 14, 200, 28, $PD_C_PANEL, $iCard, 15, 700)
	$g_idPPSub = _PD_Label("", 98, 44, 200, 20, $PD_C_SEA, $iCard, 9)
	$g_idPPSchool = _PT_Pic(304, 42, 22, 22)
	$g_idPPWow = _PT_Pic(330, 42, 48, 22)
	$g_idPPXPFill = _PD_Label("", 98, 72, 1, 6, -1, $PD_C_GOLD)
	$g_idPPXPRest = _PD_Label("", 99, 72, 299, 6, -1, 0x0B2C2B)
	$g_idPPXPText = _PD_Label("", 98, 82, 300, 16, $PD_C_SEA, $iCard, 8)
	_PP_Box(14, 8, $W - 28, 102, $iCard, $iCard)
	; stat tiles (118..176)
	For $i = 0 To 4
		Local $x = 14 + $i * 80
		$g_aidPPTile[$i][0] = _PT_Pic($x + 25, 121, 24, 24)
		$g_aidPPTile[$i][1] = _PD_Label("", $x + 2, 145, 70, 17, $PD_C_TEAL, $iRow, 10, 700, $SS_CENTER)
		$g_aidPPTile[$i][2] = _PD_Label(StringUpper($RL_STATS[$i]), $x + 2, 162, 70, 12, $PD_C_MUTED, $iRow, 6.5, 400, $SS_CENTER)
		Local $aB = _PP_Box($x, 118, 74, 58, $iRow, $PD_C_BORDER)
		$g_aidPPTile[$i][3] = $aB[0]
		$g_aidPPTile[$i][4] = $aB[1]
	Next
	; talent rows (184..372)
	For $i = 0 To 5
		Local $y = 184 + $i * 32
		$g_aidPPRow[$i][0] = _PT_Pic(19, $y + 3, 22, 22)
		$g_aidPPRow[$i][1] = _PD_Label("", 46, $y + 6, 132, 18, 0x1D2B2E, $iRow, 9, 700)
		$g_aidPPRow[$i][2] = _PD_Label("", 180, $y + 7, 110, 16, $PD_C_MUTED, $iRow, 8)
		$g_aidPPRow[$i][3] = _PD_Label("", 292, $y + 3, 66, 22, $PD_C_TEAL, $iRow, 12, 700, BitOR($SS_RIGHT, $SS_CENTERIMAGE))
		$g_aidPPRow[$i][4] = _PD_Label("", 362, $y + 8, 44, 14, $PD_C_MUTED, $iRow, 7.5)
		Local $aR = _PP_Box(14, $y, $W - 28, 28, $iRow, $iEdge)
		$g_aidPPRow[$i][5] = $aR[0]
		$g_aidPPRow[$i][6] = $aR[1]
	Next
	$g_idPPHintBar = _PD_Label("", 14, 378, 3, 20, -1, $PD_C_GOLD)
	$g_idPPHint = _PD_Label("", 17, 378, $W - 31, 20, 0x6A4A00, 0xFFF8E6, 8.5, 400, $SS_CENTERIMAGE)
	$g_idPPSpecies = _PD_Label("", 14, 401, $W - 28, 18, $PD_C_MUTED, $PD_C_PANEL, 8, 400, $SS_LEFTNOWORDWRAP)
	$g_idPPLearn = _PD_Label("", 14, 420, $W - 28, 18, $PD_C_TEAL, $PD_C_PANEL, 8, 400, $SS_LEFTNOWORDWRAP)
	; footer (440..474): when it was read, the ask, Read again; PetTools' status line underneath
	$g_idPPReadAt = _PD_Label("", 14, 440, 100, 16, $PD_C_TEAL, $PD_C_PANEL, 8.5, 700)
	$g_idPPAsk = _PD_Label($PP_ASK, 116, 441, 226, 16, $PD_C_MUTED, $PD_C_PANEL, 8)
	$g_idPPReadAgain = _PD_Label("Read again", $W - 14 - 70, 440, 70, 16, $PD_C_TEAL, $PD_C_PANEL, 8.5, 400, BitOR($SS_RIGHT, $SS_NOTIFY))
	GUICtrlSetFont($g_idPPReadAgain, 8.5, 400, 4)
	GUICtrlSetOnEvent($g_idPPReadAgain, "_PP_OnReadAgain")
	GUICtrlSetPos($g_aidPTStatus[0], 14, 458, $W - 28, 16)
	GUISwitch($g_hGUI)

	$g_mPPRead = _PP_LastRead()
	$g_iPPDataN = UBound($g_aGDTalents)
	_PS_LoadSignatures()
	_PP_Fill()
	_PP_HatchDefault()
EndFunc

; A filled box behind the controls made just before it: it is lower in z-order and clips around them, so it only
; paints the gaps. Returns [inside, edge].
Func _PP_Box($x, $y, $w, $h, $iBk, $iEdge)
	Local $a[2]
	$a[0] = _PD_Label("", $x + 1, $y + 1, $w - 2, $h - 2, -1, $iBk, 9, 400, $WS_CLIPSIBLINGS)
	$a[1] = _PD_Label("", $x, $y, $w, $h, -1, $iEdge, 9, 400, $WS_CLIPSIBLINGS)
	Return $a
EndFunc

; The newest remembered read, or "".
Func _PP_LastRead()
	Local $a = IniReadSection($g_sPS2Ini, "Pets"), $mBest = ""
	If @error Then Return ""
	For $i = 1 To $a[0][0]
		Local $m = _RL_PetFromLine($a[$i][1])
		If IsMap($m) And (Not IsMap($mBest) Or $m.When > $mBest.When) Then $mBest = $m
	Next
	Return $mBest
EndFunc

; ---- reading ----

; From _PT_Tick, every second. Polls a running read; otherwise, while idle, starts one when the pet window opens.
Func _PP_Tick()
	If UBound($g_aGDTalents) <> $g_iPPDataN Then ; game data (re)loaded: formulas, badges and icons may be new
		$g_iPPDataN = UBound($g_aGDTalents)
		_PP_Fill()
	EndIf
	If $g_iPPPid Then
		Local $iEnd = _PP_Poll($g_iPPPid, $g_hPPTimer, "Couldn't read your pet window")
		If $iEnd Then _PT_Set($g_idPPAsk, $PP_ASK)
		If $iEnd = 1 Then _PP_Done()
		Return
	EndIf
	If Not ($g_bRunning Or $g_bStartRequested) And _PP_Opened("pet", $g_bPPWasOpen) Then _PP_Start()
EndFunc

; A running helper: 1 when it has ended (read its output), -1 when it was stopped (a dance run comes first, or it ran
; 30 s: $sFail is logged), 0 while it runs. $iPid is 0 afterwards.
Func _PP_Poll(ByRef $iPid, $hTimer, $sFail)
	If $g_bRunning Or $g_bStartRequested Then
		ProcessClose($iPid)
	ElseIf Not ProcessExists($iPid) Then
		$iPid = 0
		Return 1
	ElseIf TimerDiff($hTimer) > 30000 Then
		ProcessClose($iPid)
		_PD_Log($sFail)
	Else
		Return 0
	EndIf
	$iPid = 0
	Return -1
EndFunc

; True once per opening of $sWin (check only while idle). "Was open" ends only when the pixels don't match: the hit
; chain restarts after a read (no checks while the helper runs), and that short chain alone must not count as the
; window closing and reopening.
Func _PP_Opened($sWin, ByRef $bWasOpen)
	Local $bOpen = _PS_IsOpen($sWin)
	Local $bSeen = @extended, $bNew = $bOpen And Not $bWasOpen
	If $bOpen Then
		$bWasOpen = True
	ElseIf Not $bSeen Then
		$bWasOpen = False
	EndIf
	Return $bNew
EndFunc

; Captures the game client and starts the helper's ocr command on $sWin's regions without waiting for it.
; The pid, or 0 after logging $sFail. The output goes to _PP_OcrOut($sWin).
Func _PP_RunOcr($sWin, $sFail)
	Local $sCap = $g_sArtDir & "\cap_" & $sWin & ".png", $sOut = _PP_OcrOut($sWin), $iPid = 0
	If _PS_Capture($sCap) Then
		FileDelete($sOut)
		If Not FileExists($sOut) Then $iPid = Run('powershell -NoProfile -ExecutionPolicy Bypass -File "' & $g_sArtDir & '\WizPalHelper.ps1" ocr -Png "' & _
				$sCap & '" -Regions "' & _PS_Regions($sWin) & '" -Icons "' & $g_sPTData & '\icons" -Out "' & $sOut & '"', "", @SW_HIDE)
	EndIf
	If $iPid = 0 Then _PD_Log($sFail)
	Return $iPid
EndFunc

Func _PP_OcrOut($sWin)
	Return $g_sArtDir & "\ocr_" & $sWin & ".txt"
EndFunc

; Samples the talent rows, then starts the read.
Func _PP_Start()
	If UBound($g_aGDTalents) = 0 Then Return _PD_Log("Your pet window is open, but I need your game files before I can read it.")
	$g_sPPRows = _PS_TalentRows()
	$g_iPPPid = _PP_RunOcr("pet", "Couldn't read your pet window")
	If $g_iPPPid = 0 Then Return
	$g_hPPTimer = TimerInit()
	_PT_Set($g_idPPAsk, "Reading your pet window" & ChrW(0x2026))
EndFunc

; The helper has ended: parse, show, log, remember.
Func _PP_Done()
	Local $m = _RL_ReadPet(_PP_OcrOut("pet"), _GD_PetNames(), _GD_TalentNames(), _GD_LevelNames(), $g_sPPRows)
	If Not IsMap($m) Then Return _PD_Log("Couldn't read your pet window")
	$m.When = @YEAR & @MON & @MDAY & @HOUR & @MIN & @SEC
	$g_mPPRead = $m
	_PP_Fill()
	_PP_HatchDefault()
	Local $aBad = $m.Bad, $aTal = $m.Talents, $iLearned = 0
	For $s In $aTal
		If $s <> "" And $s <> "???" Then $iLearned += 1
	Next
	If UBound($aBad) Then
		_PD_Log("Couldn't read " & _ArrayToString($aBad, ", ") & ", please check")
	Else
		_PD_Log("Read " & $m.Name & ": " & $m.Species & ", " & $m.Level & ", 5 stats, " & $iLearned & ($iLearned = 1 ? " talent" : " talents"))
	EndIf
	IniWrite($g_sPS2Ini, "Pets", _RL_PetKey($m), _RL_PetToLine($m))
EndFunc

Func _PP_OnReadAgain()
	If $g_iPPPid Then Return
	If $g_bPPWasOpen And Not $g_bRunning And Not $g_bStartRequested Then Return _PP_Start()
	_PD_Log($PP_ASK)
EndFunc

; The Hatch tab's left card follows the last read until the player picks another pet there.
Func _PP_HatchDefault()
	If Not IsMap($g_mPPRead) Or $g_mPPRead.Species = "" Then Return
	Local $sNow = StringStripWS(GUICtrlRead($g_aidPTCombo[0]), 3)
	If $sNow <> "" And $sNow <> $g_sPPHatchAuto Then Return
	$g_sPPHatchAuto = $g_mPPRead.Species
	_PT_HatchSet(0, $g_mPPRead.Species, $g_mPPRead.Name)
EndFunc

; ---- showing ----

Func _PP_Fill()
	Local $m = $g_mPPRead, $bHave = IsMap($m), $iCard = $PD_C_TEAL
	_PT_SetPic($g_idPPPortrait, _PT_Icon("Background_Pet_Portrait"), $iCard)
	If Not $bHave Then
		_PT_Set($g_idPPName, "No pet read yet")
		_PT_Set($g_idPPSub, "")
		_PT_Set($g_idPPXPText, "")
		_PT_Set($g_idPPReadAt, "")
		_PT_Set($g_idPPSpecies, "")
	EndIf
	Local $aCard[4] = [$g_idPPSchool, $g_idPPWow, $g_idPPXPFill, $g_idPPXPRest]
	For $id In $aCard
		_PT_Show($id, $bHave)
	Next
	For $i = 0 To 4
		For $j = 0 To 4
			_PT_Show($g_aidPPTile[$i][$j], $bHave)
		Next
	Next
	Local $aTal = $bHave ? $m.Talents : ""
	For $i = 0 To 5
		_PP_Row($i, ($bHave And $i < UBound($aTal)) ? $aTal[$i] : Default)
	Next
	_PP_Hint($bHave ? $m : "")
	_HR_LearnLine()
	If Not $bHave Then Return

	Local $mPet = _GD_Pet($m.Species), $mS = $m.Stats, $mMax = $m.Max, $aBad = $m.Bad
	_PT_Set($g_idPPName, $m.Name <> "" ? $m.Name : "Your pet")
	_PT_Set($g_idPPSub, ($m.Species <> "" ? $m.Species : "species?") & " " & ChrW(0xB7) & " " & ($m.Level <> "" ? $m.Level : "level?"))
	Local $sSchool = _PT_Icon("Art_School_" & (IsMap($mPet) ? $mPet.School : ""))
	_PT_SetPic($g_idPPSchool, (IsMap($mPet) And FileExists($sSchool)) ? $sSchool : "", $iCard)
	_PT_SetPic($g_idPPWow, (IsMap($mPet) And $mPet.Wow >= 1) ? _PT_Icon("Button_Pet_WOW_Frame_" & StringFormat("%02d", $mPet.Wow)) : "", $iCard)
	Local $aXP = $m.XP, $fXP = IsArray($aXP) ? $aXP[0] / $aXP[1] : 0, $iBar = Int(300 * $fXP)
	GUICtrlSetPos($g_idPPXPFill, 98, 72, $iBar > 0 ? $iBar : 1, 6)
	GUICtrlSetPos($g_idPPXPRest, 98 + $iBar, 72, 300 - $iBar, 6)
	_PT_Show($g_idPPXPFill, $iBar > 0)
	Local $sXP = "XP: couldn't read, please check"
	If IsArray($aXP) Then
		$sXP = "XP " & $aXP[0] & " / " & $aXP[1]
		Local $sNext = _PP_NextLevel($m.Level)
		If $sNext <> "" Then $sXP &= "   " & ChrW(0xB7) & "   " & ($aXP[1] - $aXP[0]) & " to " & $sNext
	EndIf
	_PT_Set($g_idPPXPText, $sXP)

	For $i = 0 To 4
		Local $s = $RL_STATS[$i], $bRead = MapExists($mS, $s)
		_PT_SetPic($g_aidPPTile[$i][0], _PT_Icon("Art_Pet_" & $s), 0xFFFFFF)
		_PT_Set($g_aidPPTile[$i][1], Not $bRead ? "check" : ($mS[$s] = $mMax[$s] ? $mS[$s] & ChrW(0x2605) : $mS[$s] & " / " & $mMax[$s]))
		GUICtrlSetColor($g_aidPPTile[$i][1], $bRead ? $PD_C_TEAL : 0x6A4A00)
	Next

	Local $aStart = IsMap($mPet) ? $mPet.Talents : ""
	Local $sStart = (IsArray($aStart) And UBound($aStart)) ? "This species starts with: " & _ArrayToString($aStart, ", ") : ""
	Local $sFit = _PP_Fit($g_idPPSpecies, $sStart, $g_iCW - 32)
	_PT_Set($g_idPPSpecies, $sFit)
	GUICtrlSetTip($g_idPPSpecies, $sFit == $sStart ? "" : $sStart)
	Local $sDay = StringLeft($m.When, 8) = @YEAR & @MON & @MDAY ? "" : StringMid($m.When, 7, 2) & "/" & StringMid($m.When, 5, 2) & " "
	; the owner's pet name never reads (the card says "Your pet"), so an unread name alone isn't a "check"
	Local $bCheck = False
	For $s In $aBad
		If $s <> "Name" Then $bCheck = True
	Next
	_PT_Set($g_idPPReadAt, "read " & $sDay & StringMid($m.When, 9, 2) & ":" & StringMid($m.When, 11, 2) & ($bCheck ? ", check" : " " & ChrW(0x2713)))
	GUICtrlSetColor($g_idPPReadAt, $bCheck ? 0x6A4A00 : $PD_C_TEAL)
EndFunc

; "a, b, c, d" cut at whole items to fit $iW pixels on one line in the label's font, ending ", …" when cut.
Func _PP_Fit($id, $s, $iW)
	If _PS2_TextWidth($id, $s) <= $iW Then Return $s
	While StringInStr($s, ", ") And _PS2_TextWidth($id, $s & ", " & ChrW(0x2026)) > $iW
		$s = StringRegExpReplace($s, ", [^,]*$", "")
	WEnd
	Return $s & ", " & ChrW(0x2026)
EndFunc

; Level after $sLevel in the game's order, "" at the last level or when unknown.
Func _PP_NextLevel($sLevel)
	Local $a = _GD_LevelNames()
	For $i = 0 To UBound($a) - 2
		If $a[$i] = $sLevel Then Return $a[$i + 1]
	Next
	Return ""
EndFunc

; One talent row. $sTalent: a name, "???" (not learned yet), "" (couldn't read) or Default (no row: hidden).
Func _PP_Row($i, $sTalent)
	Local $bShow = Not IsKeyword($sTalent)
	For $j = 0 To 6
		_PT_Show($g_aidPPRow[$i][$j], $bShow)
	Next
	If Not $bShow Then Return
	Local $bGrey = ($sTalent = "???" Or $sTalent = ""), $iBk = $bGrey ? 0xEEF3F1 : 0xFFFFFF
	For $j = 1 To 5
		GUICtrlSetBkColor($g_aidPPRow[$i][$j], $iBk)
	Next
	GUICtrlSetColor($g_aidPPRow[$i][1], $bGrey ? 0x6B7C80 : 0x1D2B2E)
	Local $sName = $sTalent = "" ? "couldn't read" : $sTalent, $sKind = $sTalent = "" ? "please check" : "", $sBig = "", $sSmall = ""
	Local $bBig = False, $sIcon = "", $t = $bGrey ? "" : _GD_Talent($sTalent)
	If IsMap($t) Then
		If $t.Kind <> "" Then $sKind = _TAL_KindText($t)
		$sIcon = _PT_Icon("Art_School_" & $t.School)
		If Not FileExists($sIcon) And $t.Stat1 <> "" Then $sIcon = _PT_Icon("Art_Pet_" & $t.Stat1)
		$sBig = "no %"
		If IsNumber($t.PerPoint) And ($t.Unit = "pct" Or $t.Unit = "flat") Then
			Local $sMissing = _PP_MissingStat($t, $g_mPPRead.Stats)
			If $sMissing <> "" Then
				$sBig = "check " & $sMissing
			Else
				Local $f = _TAL_Value($t, $g_mPPRead.Stats), $bWiki = $t.Unit = "pct" And StringInStr($PP_WIKI_KINDS, "|" & $t.Kind & "|")
				$sBig = $t.Unit = "pct" ? _TAL_Shown($f) & "%" : "+" & _TAL_Shown($f)
				$sSmall = ($bWiki ? "" : ChrW(0x2248) & " ") & Round($f, 2)
				$bBig = True
			EndIf
		EndIf
	EndIf
	_PT_SetPic($g_aidPPRow[$i][0], $sIcon, $iBk)
	_PT_Set($g_aidPPRow[$i][1], $sName)
	_PT_Set($g_aidPPRow[$i][2], $sKind)
	_PT_Set($g_aidPPRow[$i][3], $sBig)
	GUICtrlSetFont($g_aidPPRow[$i][3], $bBig ? 12 : 8, $bBig ? 700 : 400)
	GUICtrlSetColor($g_aidPPRow[$i][3], $bBig ? $PD_C_TEAL : ($sBig = "no %" ? $PD_C_MUTED : 0x6A4A00))
	_PT_Set($g_aidPPRow[$i][4], $sSmall)
EndFunc

; The first stat of the talent's formula that wasn't read, or "".
Func _PP_MissingStat($t, $mStats)
	For $s In StringSplit($t.Stat1 & "|" & $t.Stat2 & "|" & $t.Stat3, "|", 2)
		If $s <> "" And Not MapExists($mStats, $s) Then Return $s
	Next
	Return ""
EndFunc

; The first learned % talent (all its stats read) that a few more points in one stat would show 1% higher.
Func _PP_Hint($m)
	Local $sHint = ""
	If IsMap($m) Then
		Local $aTal = $m.Talents
		For $s In $aTal
			Local $t = _GD_Talent($s)
			If Not IsMap($t) Or $t.Unit <> "pct" Or Not IsNumber($t.PerPoint) Or _PP_MissingStat($t, $m.Stats) <> "" Then ContinueLoop
			Local $h = _TAL_Hint($t, $m.Stats, $m.Max)
			If Not IsMap($h) Then ContinueLoop
			$sHint = "  " & ChrW(0x25B2) & " " & $s & ": " & $h.Points & " more " & $h.Stat & " would show " & $h.Shown & "%."
			ExitLoop
		Next
	EndIf
	_PT_Set($g_idPPHint, $sHint)
	_PT_Show($g_idPPHint, $sHint <> "")
	_PT_Show($g_idPPHintBar, $sHint <> "")
EndFunc
