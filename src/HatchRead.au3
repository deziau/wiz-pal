#include-once
; Wiz Pal: reads the in-game hatch window and the Hatch Kiosk by itself while idle and fills the Hatch tab's cards and
; talent pools. Included by PetTools.au3 after PetPage.au3, whose read lifecycle it shares (_PP_Poll, _PP_Opened,
; _PP_RunOcr). A read never switches tabs or takes focus, and only looks at the screen: never sends keys or clicks.
; The last read is kept in memory only.

Global Const $HR_ASK = "Open the hatch window or Hatch Kiosk in game and I'll read it."
Global Const $HR_SIDES[2] = ["Left", "Right"]
Global $g_iHRPid = 0, $g_hHRTimer = 0, $g_bHRWasOpen = False, $g_mHRRead = ""
Global $g_sHRNote = "" ; shown in the Hatch page's warning line (the log is hidden under the page)
Global $g_aidHRPool[2][10], $g_aidHREdge[2]

; The talent pools on the Hatch page (330..440): one column per side, ten 11-pixel rows at 8 pt (vertically centred,
; so only the descenders' last pixel is cut). They take the place of the page's status line, which hides while a
; pool shows (its text is in the log too). A read's own problems and the Read-again ask go in the warning line.
Func _HR_Build($W)
	Local $cw = Int(($W - 28 - 8) / 2)
	For $i = 0 To 1
		Local $x0 = 14 + $i * ($cw + 8)
		$g_aidHREdge[$i] = _PD_Label("", $x0, 330, 2, 110, -1, $i = 0 ? $PD_C_GOLD : $PD_C_SEA)
		For $j = 0 To 9
			$g_aidHRPool[$i][$j] = _PD_Label("", $x0 + 8, 330 + 11 * $j, $cw - 8, 11, $PD_C_MUTED, $PD_C_PANEL, 8, 400, BitOR($SS_CENTERIMAGE, $SS_LEFTNOWORDWRAP))
		Next
	Next
EndFunc

; Shows each side's pool while its card still shows the species that was read: learned names in normal text,
; rarity words muted, unread slots "?".
Func _HR_Pools()
	Local $bAny = False
	For $i = 0 To 1
		Local $aSlots = "", $mS = IsMap($g_mHRRead) ? $g_mHRRead[$HR_SIDES[$i]] : ""
		If IsMap($mS) And $mS.Species <> "" And StringStripWS(GUICtrlRead($g_aidPTCombo[$i]), 3) = $mS.Species Then $aSlots = $mS.Slots
		Local $bShow = IsArray($aSlots)
		$bAny = $bAny Or $bShow
		_PT_Show($g_aidHREdge[$i], $bShow)
		For $j = 0 To 9
			_PT_Show($g_aidHRPool[$i][$j], $bShow)
			If Not $bShow Then ContinueLoop
			_PT_Set($g_aidHRPool[$i][$j], $aSlots[$j] = "" ? "?" : $aSlots[$j])
			GUICtrlSetColor($g_aidHRPool[$i][$j], ($aSlots[$j] = "" Or _ArraySearch($RL_RARITY, $aSlots[$j]) >= 0) ? $PD_C_MUTED : 0x1D2B2E)
		Next
	Next
	_PT_Show($g_aidPTStatus[1], Not $bAny)
EndFunc

; From _PT_Tick, every second: polls a running read, or starts one when the window opens while idle.
Func _HR_Tick()
	If $g_iHRPid Then
		Local $iEnd = _PP_Poll($g_iHRPid, $g_hHRTimer, "Couldn't read the hatch window")
		If $iEnd = 1 Then _HR_Done()
		If $iEnd = -1 Then _HR_Note(TimerDiff($g_hHRTimer) > 30000 ? "Couldn't read the hatch window." : "")
		Return
	EndIf
	If Not ($g_bRunning Or $g_bStartRequested) And _PP_Opened("hatch", $g_bHRWasOpen) Then _HR_Start()
EndFunc

Func _HR_Start()
	If UBound($g_aGDTalents) = 0 Then
		_PD_Log("The hatch window is open, but I need your game files before I can read it.")
		Return _HR_Note("I need your game files before I can read the hatch window.")
	EndIf
	$g_iHRPid = _PP_RunOcr("hatch", "Couldn't read the hatch window")
	If $g_iHRPid Then $g_hHRTimer = TimerInit()
	_HR_Note($g_iHRPid ? "Reading the hatch window" & ChrW(0x2026) : "Couldn't read the hatch window.")
EndFunc

; Sets the Hatch page's note and redraws the page.
Func _HR_Note($s)
	$g_sHRNote = $s
	_PT_HatchUpdate()
EndFunc

; The helper has ended: fill both cards (a side whose species wasn't read is emptied and asks for a pick), the pools
; and the Pet tab line, log one line and put what wasn't read on the page. The on-screen Wow badge wins over game data
; when it is clear; a difference is in the line. Unread fields that are never shown (stats, Talents, Derby) are left
; out of it.
Func _HR_Done()
	Local $m = _RL_ReadHatch(_PP_OcrOut("hatch"), _GD_PetNames(), _GD_TalentNames())
	If Not IsMap($m) Then
		_PD_Log("Couldn't read the hatch window")
		Return _HR_Note("Couldn't read the hatch window.")
	EndIf
	$g_mHRRead = $m
	$g_sHRNote = ""
	Local $asSp[2], $sBad = "", $sWow = "", $sPage = ""
	For $i = 0 To 1
		Local $mS = $m[$HR_SIDES[$i]], $sSide = StringLower($HR_SIDES[$i]), $aBad = $mS.Bad, $iSlots = 0
		$asSp[$i] = $mS.Species = "" ? "?" : $mS.Species
		For $s In $aBad
			If $s = "Species" Or $s = "Name" Or StringLeft($s, 5) = "Slot " Then $sBad &= ($sBad = "" ? "" : ", ") & $sSide & " " & StringLower($s)
			If StringLeft($s, 5) = "Slot " Then $iSlots += 1
		Next
		If $mS.Species = "" Then
			$sPage &= ", " & $sSide & " species"
			_PT_HatchUnread($i)
			ContinueLoop
		EndIf
		If $iSlots Then $sPage &= ", " & $iSlots & " " & $sSide & ($iSlots = 1 ? " talent" : " talents")
		Local $mPet = _GD_Pet($mS.Species)
		If $mS.Wow >= 0 And IsMap($mPet) And $mS.Wow <> $mPet.Wow Then $sWow &= "; " & $sSide & " Wow badge " & $mS.Wow & " (game data " & $mPet.Wow & ")"
		_PT_HatchSet($i, $mS.Species, $mS.Name, $mS.Wow)
	Next
	; e.g. "Couldn't read right species, 2 left talents, please check": each card and pool shows where. A name that
	; wasn't read only leaves the card's caption as it was, so it is in the log line only.
	_HR_Note($sPage = "" ? "" : "Couldn't read " & StringTrimLeft($sPage, 2) & ", please check")
	_HR_Pools()
	_HR_LearnLine()
	; e.g. "Read kiosk: Tanuki × Frontier Dragon, cost 104997; left Wow badge 9 (game data 8); couldn't read left name, please check"
	_PD_Log("Read " & ($m.Kiosk ? "kiosk" : "hatch") & ": " & $asSp[0] & " " & ChrW(0xD7) & " " & $asSp[1] & ($m.Cost = "" ? "" : ", cost " & $m.Cost) & _
			$sWow & ($sBad = "" ? ". See the Hatch tab." : "; couldn't read " & $sBad & ", please check"))
EndFunc

Func _HR_OnReadAgain()
	If $g_iHRPid Then Return
	If $g_bHRWasOpen And Not $g_bRunning And Not $g_bStartRequested Then Return _HR_Start()
	_PD_Log($HR_ASK)
	_HR_Note($HR_ASK)
EndFunc

; The Pet tab's "To learn" line, from the last hatch read's side that is the Pet tab's pet: same name (both
; read, the hatch one 3 of 3) and species. Empty otherwise, or when that side has an unread slot.
Func _HR_LearnLine()
	Local $s = "", $mP = $g_mPPRead
	If IsMap($g_mHRRead) And IsMap($mP) And $mP.Name <> "" Then
		For $sKey In $HR_SIDES
			Local $mS = $g_mHRRead[$sKey]
			If $mS.Name <> $mP.Name Or $mS.Species <> $mP.Species Then ContinueLoop
			Local $sLeft = _RL_StillToLearn($mS)
			If $sLeft <> "" Then $s = "To learn: " & $sLeft
		Next
	EndIf
	; the reminder only when the whole line fits the label on one line
	Local $aPos = ControlGetPos($g_hPTPet, "", $g_idPPLearn), $sMore = $s & " (commoner ones come up more often)"
	If $s <> "" And IsArray($aPos) And _PS2_TextWidth($g_idPPLearn, $sMore) <= $aPos[2] Then $s = $sMore
	_PT_Set($g_idPPLearn, $s)
EndFunc
