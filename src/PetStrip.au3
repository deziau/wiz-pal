#include-once
; Wiz Pal timers strip: the next three timers as chips along the bottom of every tab, the "+" menu (energy, egg,
; plants, custom), the small picker popups, tray notifications and the ini [Timers] and [Energy] sections (written only
; here). Included by PetTools.au3 after its globals; uses its _PT_ helpers. Reads the screen only for the energy globe
; (_PS_ReadEnergy), while idle; never sends input to the game.
#include <GUIConstantsEx.au3>
#include <ButtonConstants.au3>
#include <ComboConstants.au3>
#include <StaticConstants.au3>
#include <WindowsConstants.au3>
#include <GuiComboBox.au3>
#include <GuiMenu.au3>
#include <WinAPIGdi.au3>
#include <WinAPISysWin.au3>
#include "TimerLogic.au3"
#include "GameData.au3"
#include "PetScreens.au3"

Global Const $PS2_ENERGY_TICK = 600 ; seconds per energy point (the game's m_energyTick default) until [Energy] Tick is learned; estimates say "about"
Global Const $PS2_ENERGY_EVERY = 300 ; seconds between globe reads while an energy timer runs
Global Const $PS2_SS_ENDELLIPSIS = 0x4000
Global Const $PS2_KINDS[4] = ["energy", "egg", "plant", "custom"]
Global Const $PS2_ICONS[4] = ["Art_Energy", "Art_Inspect_EggHatch", "Icon_Gardening", "Icon_Timer_Med"]
Global $g_aPS2T[0][4] ; sorted by due time; see TimerLogic.au3 for the columns
Global $g_iPS2Seen = 0, $g_iPS2Saved = 0 ; when the strip last looked (ini [TimersSeen] Last), and when that was last written
Global $g_aidPS2Bg[3], $g_aidPS2Pic[3], $g_aidPS2Txt[3], $g_sPS2Shown = "-"
Global $g_idPS2Plus, $g_idPS2Hint, $g_iPS2Busy = -1
Global $g_iPS2ETry = 0, $g_iPS2ESeen = 0 ; last periodic globe read tried, last globe read that worked (this session)
Global $g_iPS2EPrevN = -1, $g_iPS2EPrevT = 0 ; that reading's value, and since when the readings have shown it
Global $g_sPS2Ini = @ScriptDir & "\WizPal.ini" ; = $PD_INI, which WizPal.au3 declares after its includes (Au3Check would warn)

; Builds the strip, loads [Timers] and reports timers that came due while the app was closed. Returns the strip window.
Func _PS2_Init()
	Local $W = $g_iCW, $iSlot = Int(($W - 48) / 3) ; chips are resized to their text by _PS2_Draw
	Local $h = GUICreate("", $W, 28, 0, $g_iCH - 36, $WS_CHILD, -1, $g_hGUI)
	GUISetBkColor($PD_C_TEAL)
	GUISetFont(8.5, 400, 0, "Segoe UI")
	$g_idPS2Hint = _PD_Label("No timers yet. + adds one.", 10, 2, 300, 24, $PD_C_SEA, $PD_C_TEAL, 8.5, 400, $SS_CENTERIMAGE)
	For $i = 0 To 2
		Local $x = 8 + $i * $iSlot
		; pic and text first, the chip background below them in z-order and clipped by them
		$g_aidPS2Pic[$i] = _PT_Pic($x + 4, 6, 16, 16)
		$g_aidPS2Txt[$i] = _PD_Label("", $x + 22, 2, $iSlot - 26, 24, $PD_C_SEA, $PD_C_TEAL, 8.5, 400, BitOR($SS_CENTERIMAGE, $SS_NOTIFY, $PS2_SS_ENDELLIPSIS))
		$g_aidPS2Bg[$i] = _PD_Label("", $x, 2, $iSlot - 4, 24, -1, $PD_C_TEAL, 8.5, 400, BitOR($SS_NOTIFY, $WS_CLIPSIBLINGS))
		GUICtrlSetOnEvent($g_aidPS2Pic[$i], "_PS2_OnChip")
		GUICtrlSetOnEvent($g_aidPS2Txt[$i], "_PS2_OnChip")
		GUICtrlSetOnEvent($g_aidPS2Bg[$i], "_PS2_OnChip")
		GUICtrlSetState($g_aidPS2Pic[$i], $GUI_HIDE)
		GUICtrlSetState($g_aidPS2Txt[$i], $GUI_HIDE)
		GUICtrlSetState($g_aidPS2Bg[$i], $GUI_HIDE)
	Next
	$g_idPS2Plus = _PD_Label("+", $W - 32, 2, 24, 24, $PD_C_GOLD, $PD_C_TEAL, 13, 700, BitOR($SS_CENTER, $SS_CENTERIMAGE, $SS_NOTIFY))
	GUICtrlSetTip($g_idPS2Plus, "Add a timer")
	GUICtrlSetOnEvent($g_idPS2Plus, "_PS2_OnPlus")
	GUISetState(@SW_SHOWNOACTIVATE, $h)
	GUISwitch($g_hGUI)

	$g_aPS2T = _TMR_Sort(_TMR_Load($g_sPS2Ini))
	$g_iPS2Seen = Int(IniRead($g_sPS2Ini, "TimersSeen", "Last", "0"))
	_PS2_Announce(_TMR_Now(), " (finished while closed)")
	Return $h
EndFunc

; Called every second from _PT_Tick, also during a dance run: no focus changes. While idle and an energy timer runs,
; reads the globe every $PS2_ENERGY_EVERY seconds; a failed read changes nothing and logs nothing.
Func _PS2_Tick()
	Local $iNow = _TMR_Now()
	_PS2_Announce($iNow)
	If $g_bRunning Or $g_bStartRequested Or $iNow - $g_iPS2ETry < $PS2_ENERGY_EVERY Then Return
	For $r = 0 To UBound($g_aPS2T) - 1
		If $g_aPS2T[$r][0] <> "energy" Then ContinueLoop
		$g_iPS2ETry = $iNow
		Local $n = _PS_ReadEnergy()
		If $n < 0 Then Return
		_PS2_EnergyLearn($iNow, $n)
		Return _PS2_EnergyMove($iNow, $n)
	Next
EndFunc

; Announces each timer once, when it crosses its due time (across restarts too: [TimersSeen] Last). Writes Last after
; an announcement, else at most once a minute.
Func _PS2_Announce($iNow, $sSuffix = "")
	Local $aR = _TMR_ToAnnounce($g_aPS2T, $g_iPS2Seen, $iNow)
	For $r In $aR
		_PS2_Notify($g_aPS2T[$r][0], $g_aPS2T[$r][1], $g_aPS2T[$r][3], $sSuffix)
	Next
	$g_iPS2Seen = $iNow
	If UBound($aR) > 0 Or $iNow - $g_iPS2Saved >= 60 Then
		IniWrite($g_sPS2Ini, "TimersSeen", "Last", $iNow)
		$g_iPS2Saved = $iNow
	EndIf
	_PS2_Draw($iNow)
EndFunc

Func _PS2_Key($r)
	Return $g_aPS2T[$r][0] & "|" & $g_aPS2T[$r][1] & "|" & $g_aPS2T[$r][2]
EndFunc

; A tray balloon (no focus taken) and a log line.
Func _PS2_Notify($sKind, $sLabel, $iFlag, $sSuffix = "")
	Local $s
	Switch $sKind
		Case "energy"
			$s = $sLabel
		Case "egg"
			$s = "Your " & $sLabel & ($iFlag = 2 ? " should be" : " is") & " ready to collect"
		Case Else
			$s = $sLabel & " is ready"
	EndSwitch
	$s &= $sSuffix
	TrayTip("Wiz Pal", $s, 10)
	_PD_Log($s)
EndFunc

; Redraws only when something changed: the chips (each as wide as its text, shrunk only if the three don't fit),
; the hint, and "+" (disabled during a run).
Func _PS2_Draw($iNow)
	If $g_iPS2Busy <> Int($g_bRunning) Then
		$g_iPS2Busy = Int($g_bRunning)
		GUICtrlSetState($g_idPS2Plus, $g_bRunning ? $GUI_DISABLE : $GUI_ENABLE)
	EndIf
	Local $iShow = UBound($g_aPS2T) < 3 ? UBound($g_aPS2T) : 3, $asText[3], $abReady[3], $asIcon[3], $sAll = ""
	For $i = 0 To $iShow - 1
		Local $sWhen = _TMR_Wording($iNow, $g_aPS2T[$i][2])
		$abReady[$i] = ($sWhen = "ready")
		$asText[$i] = $g_aPS2T[$i][1] & " " & ($abReady[$i] ? "" : _PS2_FlagMark($g_aPS2T[$i][3])) & $sWhen
		$asIcon[$i] = _PT_Icon($PS2_ICONS[_PS2_KindIndex($g_aPS2T[$i][0])])
		If Not FileExists($asIcon[$i]) Then $asIcon[$i] = "" ; icons can arrive later, with the game data
		$sAll &= $abReady[$i] & "|" & $asIcon[$i] & "|" & $asText[$i] & @LF
	Next
	If $sAll = $g_sPS2Shown Then Return
	$g_sPS2Shown = $sAll
	_PT_Show($g_idPS2Hint, $iShow = 0)

	Local $aW[3], $iNeed = 0, $iRoom = $g_iCW - 44 - 4 * ($iShow - 1)
	For $i = 0 To $iShow - 1
		$aW[$i] = ($asIcon[$i] <> "" ? 22 : 6) + _PS2_TextWidth($g_aidPS2Txt[$i], $asText[$i]) + 8
		$iNeed += $aW[$i]
	Next
	Local $x = 8
	For $i = 0 To 2
		If $i >= $iShow Then
			GUICtrlSetState($g_aidPS2Pic[$i], $GUI_HIDE)
			GUICtrlSetState($g_aidPS2Txt[$i], $GUI_HIDE)
			GUICtrlSetState($g_aidPS2Bg[$i], $GUI_HIDE)
			ContinueLoop
		EndIf
		Local $w = $iNeed > $iRoom ? Int($aW[$i] * $iRoom / $iNeed) : $aW[$i], $iPad = $asIcon[$i] <> "" ? 22 : 6
		Local $iBk = $abReady[$i] ? $PD_C_GOLD : $PD_C_TEAL
		GUICtrlSetPos($g_aidPS2Bg[$i], $x, 2, $w, 24)
		GUICtrlSetPos($g_aidPS2Pic[$i], $x + 4, 6, 16, 16)
		GUICtrlSetPos($g_aidPS2Txt[$i], $x + $iPad, 2, $w - $iPad - 2, 24)
		_PT_SetPic($g_aidPS2Pic[$i], $asIcon[$i], $iBk)
		GUICtrlSetBkColor($g_aidPS2Bg[$i], $iBk)
		GUICtrlSetBkColor($g_aidPS2Txt[$i], $iBk)
		GUICtrlSetColor($g_aidPS2Txt[$i], $abReady[$i] ? $PD_C_TEAL : $PD_C_SEA)
		GUICtrlSetData($g_aidPS2Txt[$i], $asText[$i])
		Local $aTip[3] = ["", " (about)", " (up to)"]
		GUICtrlSetTip($g_aidPS2Txt[$i], $asText[$i] & $aTip[$g_aPS2T[$i][3]])
		GUICtrlSetState($g_aidPS2Bg[$i], $GUI_SHOW)
		GUICtrlSetState($g_aidPS2Txt[$i], $GUI_SHOW)
		GUICtrlSetState($g_aidPS2Pic[$i], $asIcon[$i] <> "" ? $GUI_SHOW : $GUI_HIDE)
		$x += $w + 4
	Next
EndFunc

; Pixel width of $s in the label's own font.
Func _PS2_TextWidth($id, $s)
	Local $hCtl = GUICtrlGetHandle($id), $hDC = _WinAPI_GetDC($hCtl)
	Local $hOld = _WinAPI_SelectObject($hDC, _SendMessage($hCtl, $WM_GETFONT))
	Local $tSize = _WinAPI_GetTextExtentPoint32($hDC, $s)
	_WinAPI_SelectObject($hDC, $hOld)
	_WinAPI_ReleaseDC($hCtl, $hDC)
	Return DllStructGetData($tSize, "X")
EndFunc

; Before the time: "~" about, the less-or-equal sign up to.
Func _PS2_FlagMark($iFlag)
	If $iFlag = 1 Then Return "~"
	If $iFlag = 2 Then Return ChrW(0x2264)
	Return ""
EndFunc

Func _PS2_KindIndex($sKind)
	For $k = 0 To 3
		If $PS2_KINDS[$k] = $sKind Then Return $k
	Next
	Return 3
EndFunc

; ---- adding and removing (each change is saved) ----

; $iFlag: 0 exact, 1 about, 2 up to.
Func _PS2_Add($sKind, $sLabel, $iDue, $iFlag)
	Local $n = UBound($g_aPS2T)
	ReDim $g_aPS2T[$n + 1][4]
	$g_aPS2T[$n][0] = $sKind
	$g_aPS2T[$n][1] = StringRegExpReplace($sLabel, "[\r\n|]", " ")
	$g_aPS2T[$n][2] = $iDue
	$g_aPS2T[$n][3] = $iFlag
	$g_aPS2T = _TMR_Sort($g_aPS2T)
	_TMR_Save($g_sPS2Ini, $g_aPS2T)
	Local $iNow = _TMR_Now(), $aIn[3] = ["in ", "in about ", "in up to "]
	_PD_Log("Timer set: " & $sLabel & ", ready " & ($iDue <= $iNow ? "now" : $aIn[$iFlag] & _PT_DurationText($iDue - $iNow)) & ".")
	If $iDue <= $g_iPS2Seen Then _PS2_Notify($sKind, $sLabel, $iFlag) ; already past the announcing window
	_PS2_Draw($iNow)
EndFunc

; Removes row $r, or with $sKind every timer of that kind.
Func _PS2_Remove($r, $sKind = "")
	Local $aOut[UBound($g_aPS2T)][4], $n = 0
	For $i = 0 To UBound($g_aPS2T) - 1
		If $i = $r Or ($sKind <> "" And $g_aPS2T[$i][0] = $sKind) Then ContinueLoop
		For $c = 0 To 3
			$aOut[$n][$c] = $g_aPS2T[$i][$c]
		Next
		$n += 1
	Next
	ReDim $aOut[$n][4]
	$g_aPS2T = $aOut
	_TMR_Save($g_sPS2Ini, $g_aPS2T)
	_PS2_Draw(_TMR_Now())
EndFunc

; Hatch page "I hatched it": the egg rule (_TMR_EggTime); parents with different times give an "up to" timer.
Func _PS2_OnHatched()
	If $g_bRunning Then Return
	Local $sLeft = StringStripWS(GUICtrlRead($g_aidPTCombo[0]), 3)
	Local $mL = _GD_Pet($sLeft), $mR = _GD_Pet(StringStripWS(GUICtrlRead($g_aidPTCombo[1]), 3))
	Local $a = (IsMap($mL) And IsMap($mR)) ? _TMR_EggTime($mL.Hatch, $mR.Hatch) : ""
	If Not IsArray($a) Then Return _PT_Status("Pick both pets first.")
	_PS2_Add("egg", $sLeft & " egg", _TMR_Now() + $a[0], $a[1] ? 2 : 0)
EndFunc

; ---- "+" and chip menus ----

Func _PS2_OnPlus()
	If $g_bRunning Then Return
	Local $aItems[4] = ["&Energy", "E&gg", "&Plants", "&Custom"]
	Switch _PS2_Menu($aItems, $g_idPS2Plus)
		Case 0
			_PS2_AskEnergy()
		Case 1
			_PS2_AddEgg()
		Case 2
			_PS2_AddPlant()
		Case 3
			_PS2_AddCustom()
	EndSwitch
EndFunc

Func _PS2_OnChip()
	If $g_bRunning Then Return
	For $i = 0 To 2
		If @GUI_CtrlId <> $g_aidPS2Pic[$i] And @GUI_CtrlId <> $g_aidPS2Txt[$i] And @GUI_CtrlId <> $g_aidPS2Bg[$i] Then ContinueLoop
		If $i >= UBound($g_aPS2T) Then Return
		Local $sKey = _PS2_Key($i), $bEnergy = ($g_aPS2T[$i][0] = "energy")
		Local $aItems[$bEnergy ? 2 : 1]
		$aItems[0] = "&Remove"
		If $bEnergy Then $aItems[1] = "Read &again"
		Local $iPick = _PS2_Menu($aItems, $g_aidPS2Bg[$i])
		If $iPick < 0 Or $i >= UBound($g_aPS2T) Or _PS2_Key($i) <> $sKey Then Return ; nothing picked, or the row moved meanwhile
		If $iPick = 0 Then _PS2_Remove($i)
		If $iPick = 1 Then _PS2_AskEnergy()
		Return
	Next
EndFunc

; Popup menu just above control $idAt. Returns the 0-based item picked, or -1.
Func _PS2_Menu($aItems, $idAt)
	Local $hMenu = _GUICtrlMenu_CreatePopup()
	For $i = 0 To UBound($aItems) - 1
		_GUICtrlMenu_AddMenuItem($hMenu, $aItems[$i], $i + 1)
	Next
	Local $tR = _WinAPI_GetWindowRect(GUICtrlGetHandle($idAt))
	Local $iCmd = _GUICtrlMenu_TrackPopupMenu($hMenu, $g_hGUI, DllStructGetData($tR, "Left"), DllStructGetData($tR, "Top"), 1, 3, 2)
	_GUICtrlMenu_DestroyMenu($hMenu)
	Return $iCmd - 1
EndFunc

; ---- the four kinds ----

; "+ -> Energy" and the chip's "Read again". Reads the globe while idle (_PS_ReadEnergy: nothing covering the globe); a failed
; read asks for the number. Max is asked once (or when the energy is above it) and kept in [Energy] Max.
Func _PS2_AskEnergy()
	Local $iNow = _TMR_Now(), $iCur = ($g_bRunning Or $g_bStartRequested) ? -1 : _PS_ReadEnergy(), $bRead = ($iCur >= 0)
	If $bRead Then
		_PS2_EnergyLearn($iNow, $iCur)
	Else
		Local $sCur = _PS2_AskText("Energy", "Energy now (the number on the globe):")
		If $sCur = "" Then Return
		If Not StringRegExp($sCur, "^\d{1,3}$") Then Return _PT_Status("Energy must be a number.")
		$iCur = Int($sCur)
	EndIf
	Local $iMax = Int(IniRead($g_sPS2Ini, "Energy", "Max", "0"))
	If $iMax < 1 Or $iCur > $iMax Then
		Local $sMax = _PS2_AskText("Energy", ($bRead ? "Energy now: " & $iCur & ". " : "") & "Your max energy:")
		If $sMax = "" Then Return
		If Not StringRegExp($sMax, "^\d{1,3}$") Or Int($sMax) < 1 Then Return _PT_Status("Max energy must be a number.")
		$iMax = Int($sMax)
		IniWrite($g_sPS2Ini, "Energy", "Max", $iMax)
	EndIf
	If $iCur > $iMax Then Return _PT_Status("Energy now can't be more than the max.")
	Local $iTick = _PS2_EnergyTick(), $iFlag = @extended, $iDue = _TMR_EnergyFull($iNow, $iCur, $iMax, $iTick)
	_PS2_Remove(-1, "energy") ; one energy timer at a time
	_PS2_Add("energy", "Energy full (" & $iMax & ")", $iDue, $iFlag)
	If Not $bRead Then Return
	Local $sWhen = _TMR_Wording($iNow, $iDue), $sAbout = $iFlag ? "about " : ""
	If $sWhen = "ready" Then
		$sWhen = "full now"
	Else
		$sWhen = (StringRight($sWhen, 4) = " min" ? "full in " : "full at ") & $sAbout & $sWhen
	EndIf
	_PT_Status("Energy " & $iCur & " now; " & $sWhen)
EndFunc

; Seconds per energy point: [Energy] Tick once learned (@extended 0: exact), else $PS2_ENERGY_TICK (@extended 1: about).
Func _PS2_EnergyTick()
	Local $i = Int(IniRead($g_sPS2Ini, "Energy", "Tick", "0"))
	If $i >= 1 Then Return SetExtended(0, $i)
	Return SetExtended(1, $PS2_ENERGY_TICK)
EndFunc

; A globe reading $n at $iNow feeds the learners (_TMR_EnergyLearn): the rise anchor is [Energy] LastN, LastT, the
; previous reading $g_iPS2EPrevN. Readings form a chain while each comes at most 660 s after the last (this session):
; across a gap or a restart the energy may have been spent unseen, so the chain restarts here and nothing is learned.
Func _PS2_EnergyLearn($iNow, $n)
	Local $iLastN = Int(IniRead($g_sPS2Ini, "Energy", "LastN", "-1")), $iLastT = Int(IniRead($g_sPS2Ini, "Energy", "LastT", "0"))
	If $g_iPS2ESeen = 0 Or $iNow - $g_iPS2ESeen > 660 Or $iLastT <= 0 Or $iLastT > $iNow Then
		$iLastN = -1
		$g_iPS2EPrevN = -1
	EndIf
	$g_iPS2ESeen = $iNow
	Local $iMax = Int(IniRead($g_sPS2Ini, "Energy", "Max", "0")), $iTick = _PS2_EnergyTick(), $bAbout = @extended
	Local $a = _TMR_EnergyLearn($iLastT, $iLastN, $g_iPS2EPrevT, $g_iPS2EPrevN, $iNow, $n, $iMax, $iTick)
	If $n <> $g_iPS2EPrevN Then $g_iPS2EPrevT = $iNow
	$g_iPS2EPrevN = $n
	If $a[0] >= 1 And $a[0] <> $iMax Then
		IniWrite($g_sPS2Ini, "Energy", "Max", $a[0])
		_PD_Log("Max energy learned from the globe: " & $a[0] & ".")
	EndIf
	If $a[1] >= 1 And ($bAbout Or $a[1] <> $iTick) Then
		IniWrite($g_sPS2Ini, "Energy", "Tick", $a[1])
		_PD_Log("Energy refill learned from the globe: " & $a[1] & " s a point.")
	EndIf
	If Not $a[2] Then Return
	IniWrite($g_sPS2Ini, "Energy", "LastN", $n)
	IniWrite($g_sPS2Ini, "Energy", "LastT", $iNow)
EndFunc

; A periodic reading moves the energy timer: due from the reading and the tick, label from [Energy] Max. Quiet (no
; log line); announced here only when the reading makes it due and it wasn't yet.
Func _PS2_EnergyMove($iNow, $n)
	Local $iMax = Int(IniRead($g_sPS2Ini, "Energy", "Max", "0"))
	If $iMax < 1 Then Return
	Local $iTick = _PS2_EnergyTick(), $iFlag = @extended, $iDue = _TMR_EnergyFull($iNow, $n, $iMax, $iTick)
	Local $sLabel = "Energy full (" & $iMax & ")"
	For $r = 0 To UBound($g_aPS2T) - 1
		If $g_aPS2T[$r][0] <> "energy" Then ContinueLoop
		Local $bWasDue = $g_aPS2T[$r][2] <= $g_iPS2Seen
		$g_aPS2T[$r][1] = $sLabel
		$g_aPS2T[$r][2] = $iDue
		$g_aPS2T[$r][3] = $iFlag
		$g_aPS2T = _TMR_Sort($g_aPS2T)
		_TMR_Save($g_sPS2Ini, $g_aPS2T)
		If $iDue <= $g_iPS2Seen And Not $bWasDue Then _PS2_Notify("energy", $sLabel, $iFlag)
		Return _PS2_Draw($iNow)
	Next
EndFunc

Func _PS2_AddEgg()
	Local $aNames = _GD_PetNames()
	If UBound($aNames) = 0 Then Return _PT_Status("The pet list isn't loaded yet.")
	Local $sPet = _PS2_AskPick("Egg timer", $aNames)
	If $sPet = "" Then Return
	Local $m = _GD_Pet($sPet), $iSec = IsMap($m) ? _TMR_ParseDuration($m.Hatch) : -1
	If $iSec < 0 Then Return _PT_Status("Couldn't read the hatch time for " & $sPet & ".")
	_PS2_Add("egg", $sPet & " egg", _TMR_Now() + $iSec, 0)
EndFunc

; Plant timers are estimates (the stage time from the game files), so they say "about".
Func _PS2_AddPlant()
	Local $aPlants = _GD_PlantNames()
	If UBound($aPlants) = 0 Then Return _PT_Status("The plant list isn't loaded yet.")
	Local $sPlant = _PS2_AskPick("Plant timer", $aPlants)
	If $sPlant = "" Then Return
	Local $aSt = _GD_PlantStages($sPlant), $aNames[UBound($aSt)]
	For $i = 0 To UBound($aSt) - 1
		$aNames[$i] = $aSt[$i][0]
	Next
	If UBound($aNames) = 0 Then Return
	Local $sStage = _PS2_AskPick("Stage it's at now", $aNames)
	For $i = 0 To UBound($aSt) - 1
		If $aSt[$i][0] <> $sStage Or $sStage = "" Then ContinueLoop
		If $aSt[$i][1] <= 0 Then Return _PT_Status($sPlant & " doesn't grow past " & $sStage & ".")
		Return _PS2_Add("plant", $sPlant, _TMR_Now() + $aSt[$i][1], 1)
	Next
EndFunc

Func _PS2_AddCustom()
	Local $sName = _PS2_AskText("Custom timer", "Name:")
	If $sName = "" Then Return
	Local $sMin = _PS2_AskText("Custom timer", "Minutes:")
	If $sMin = "" Then Return
	If Not StringRegExp($sMin, "^\d{1,6}$") Or Int($sMin) < 1 Then Return _PT_Status("Minutes must be a whole number.")
	_PS2_Add("custom", $sName, _TMR_Now() + Int($sMin) * 60, 0)
EndFunc

; ---- pickers ----

; A list to pick from. Returns the item picked, or "" for Cancel.
Func _PS2_AskPick($sTitle, $aChoices)
	Return _PS2_Ask($sTitle, "", $aChoices)
EndFunc

; A line of text. Returns it trimmed, or "" for Cancel.
Func _PS2_AskText($sTitle, $sPrompt)
	Return _PS2_Ask($sTitle, $sPrompt, 0)
EndFunc

; Small popup owned by the panel and centred on it. Modal: the panel is disabled meanwhile. Waits in GUIGetMsg,
; so Adlibs (the 2.0 status refresh, the strip) keep running.
Func _PS2_Ask($sTitle, $sPrompt, $vChoices)
	If $g_bRunning Then Return ""
	Local $w = 300, $h = 104, $a = WinGetPos($g_hGUI)
	Local $hDlg = GUICreate($sTitle, $w, $h, $a[0] + Int(($a[2] - $w) / 2), $a[1] + Int(($a[3] - $h) / 2), BitOR($WS_CAPTION, $WS_SYSMENU), -1, $g_hGUI)
	GUISetBkColor($PD_C_PANEL)
	GUISetFont(9, 400, 0, "Segoe UI")
	Local $bPick = IsArray($vChoices), $idIn
	_PD_Label($bPick ? "Pick one:" : $sPrompt, 12, 8, $w - 24, 18, $PD_C_TEAL, $PD_C_PANEL)
	If $bPick Then
		$idIn = GUICtrlCreateCombo("", 12, 30, $w - 24, 24, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
		GUICtrlSetData($idIn, _ArrayToString($vChoices, "|"), $vChoices[0])
		_GUICtrlComboBox_SetMinVisible(GUICtrlGetHandle($idIn), 15)
	Else
		$idIn = GUICtrlCreateInput("", 12, 30, $w - 24, 22)
		GUICtrlSetLimit($idIn, 40)
	EndIf
	Local $idOK = GUICtrlCreateButton("OK", $w - 184, 66, 82, 26, $BS_DEFPUSHBUTTON)
	Local $idCancel = GUICtrlCreateButton("Cancel", $w - 94, 66, 82, 26)
	Local $iMode = Opt("GUIOnEventMode", 0), $sOut = ""
	GUISetState(@SW_DISABLE, $g_hGUI)
	GUISetState(@SW_SHOW, $hDlg)
	GUICtrlSetState($idIn, $GUI_FOCUS)
	While 1
		Local $aMsg = GUIGetMsg(1)
		If $aMsg[1] <> $hDlg Then ContinueLoop
		If $aMsg[0] = $idOK Then
			$sOut = StringStripWS(GUICtrlRead($idIn), 3)
			ExitLoop
		EndIf
		If $aMsg[0] = $idCancel Or $aMsg[0] = $GUI_EVENT_CLOSE Then ExitLoop
	WEnd
	GUISetState(@SW_ENABLE, $g_hGUI)
	GUIDelete($hDlg)
	Opt("GUIOnEventMode", $iMode)
	GUISwitch($g_hGUI)
	WinActivate($g_hGUI)
	Return $sOut
EndFunc
