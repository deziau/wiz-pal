#include-once
; Wiz Pal pet tools UI: header tabs (Dance, Pet, Hatch), the Pet and Hatch pages laid over the dance panel,
; and the game-data cache. Never sends input to the game.
; Pet tools own the WM_COMMAND handler; add cases to _PT_OnCommand.
; Pages are child windows created after every 2.0 control and left below them in z-order, so the Edit1..Edit4
; contract with tests/smoke_panel.au3 holds (ClassNN follows z-order). While a page shows, the 2.0 controls under it
; are hidden and afterwards exactly the ones that were visible come back. Hiding is the only cover that holds:
; window regions and WS_CLIPSIBLINGS don't stop an edit (CS_PARENTDC) drawing its caret or scrolled text.
#include <GUIConstantsEx.au3>
#include <ComboConstants.au3>
#include <EditConstants.au3>
#include <StaticConstants.au3>
#include <WindowsConstants.au3>
#include <GDIPlus.au3>
#include <GuiComboBox.au3>
#include <Misc.au3>
#include <WinAPIProc.au3>
#include <WinAPISysWin.au3>
#include "Panel.au3"
#include "HatchLogic.au3"
#include "TalentLogic.au3"
#include "TimerLogic.au3"
#include "ReadLogic.au3"
#include "GameData.au3"

Global $g_hPTPet = 0, $g_hPTHatch = 0, $g_hPTStrip = 0, $g_sPTTab = "dance"
Global $g_sPTData = @ScriptDir & "\WizPal-data"
Global Const $PT_TABS[3] = ["dance", "pet", "hatch"], $PT_TAB_TEXT[3] = ["Dance", "Pet", "Hatch"]
Global Const $PT_TAB_ICON[3] = ["Button_Pet_Dance", "Button_Decal_Pets", "Art_Inspect_EggHatch"]
Global Const $PT_PAGE_TOP = 46
Global $g_aPTCover[0][2], $g_bPTCovered = False ; 2.0 controls under the pages: [hwnd, was visible]
Global $g_aidPTTab[3], $g_aidPTTabPic[3], $g_iPTBuildPid = 0
Global $g_mPTPicSize[], $g_mPTPicKey[]
Global $g_aidPTStatus[2]
Global $g_aidPTCombo[2], $g_aidPTWow[2], $g_aidPTCaption[2], $g_aidPTSchoolPic[2], $g_aidPTSchoolTxt[2], $g_aidPTBadge[2], $g_aidPTExcl[2]
Global $g_abPTAutoWow[2] = [False, False], $g_asPTPetName[2] = ["", ""], $g_abPTUnread[2] = [False, False]
Global $g_bPTGameChecked = False ; the cache was checked against the running game's own install
Global $g_asPTWowFor[2] = ["", ""], $g_aiPTWowRead[2] = [-1, -1] ; an on-screen Wow, while its species is picked
Global $g_idPTBig, $g_idPTComes, $g_idPTBarL, $g_idPTBarR, $g_idPTBodies, $g_idPTTilesHead, $g_aidPTTileN[3], $g_aidPTTileC[3]
Global $g_idPTSentence, $g_idPTWarn, $g_idPTEggPic, $g_idPTEgg, $g_idPTHatched, $g_idPTReadAgain, $g_idPTChanged
Global Const $PT_TARGETS[3] = [0.75, 0.9, 0.99]
#forcedef $g_bDemo ; declared in WizPal.au3
#include "PetStrip.au3" ; timers strip, after the globals it uses
#include "PetPage.au3" ; Pet page and reading the pet window
#include "HatchRead.au3" ; reading the hatch window and Hatch Kiosk

Func _PT_Init()
	FileInstall(".\tools\WizPalHelper.ps1", $g_sArtDir & "\WizPalHelper.ps1", 1)
	Local $W = $g_iCW, $H = $g_iCH
	$g_aPTCover = _PT_DanceControls()
	GUICtrlSetState($g_idTitle, $GUI_HIDE)
	GUICtrlSetState($g_idVer, $GUI_HIDE)
	GUICtrlSetPos($g_idLog, 14, 447, $W - 28, $H - 447 - 40)

	GUISwitch($g_hGUI)
	For $i = 0 To 2
		Local $x = 52 + $i * 62
		; pic first, then the label and the edge below it in z-order; both clip the pic so a recolour never paints over it
		$g_aidPTTabPic[$i] = _PT_Pic($x + 1, 11, 20, 24)
		$g_aidPTTab[$i] = _PD_Label($PT_TAB_TEXT[$i], $x + 1, 11, 58, 24, $PD_C_TEAL, $PD_C_PANEL, 8.5, 700, BitOR($SS_CENTER, $SS_CENTERIMAGE, $SS_NOTIFY, $WS_CLIPSIBLINGS))
		_PD_Label("", $x, 10, 60, 26, -1, $PD_C_TEAL, 9, 400, $WS_CLIPSIBLINGS)
		GUICtrlSetOnEvent($g_aidPTTabPic[$i], "_PT_OnTab")
		GUICtrlSetOnEvent($g_aidPTTab[$i], "_PT_OnTab")
	Next

	$g_hPTPet = _PT_Page()
	$g_aidPTStatus[0] = _PD_Label("", 14, 8, $W - 28, 18, $PD_C_MUTED, $PD_C_PANEL, 8.5)
	$g_hPTHatch = _PT_Page()
	_PT_BuildHatch($W)
	GUISwitch($g_hGUI)
	$g_hPTStrip = _PS2_Init()

	GUIRegisterMsg($WM_COMMAND, "_PT_OnCommand")
	_PT_StartData()
	_PP_Build($W)
	_PT_ShowTab("dance")
	AdlibRegister("_PT_Tick", 1000)
EndFunc

Func _PT_Page()
	Local $h = GUICreate("", $g_iCW, $g_iCH - 86, 0, $PT_PAGE_TOP, $WS_CHILD, -1, $g_hGUI)
	GUISetBkColor($PD_C_PANEL)
	GUISetFont(9, 400, 0, "Segoe UI")
	Return $h
EndFunc

; Every 2.0 control that starts at or below the page top (the header keeps logo, status and Snap). The snack dot
; waits at 0,0 but only shows during a run, and tabs are locked to Dance then.
; ponytail: snapshot at init; a control 2.0 adds later, or moves into the page area, is not covered.
Func _PT_DanceControls()
	Local $a = _WinAPI_EnumChildWindows($g_hGUI, False), $n = 0
	If Not IsArray($a) Then Return SetError(1, 0, $g_aPTCover)
	Local $aOut[$a[0][0]][2]
	For $i = 1 To $a[0][0]
		Local $aP = ControlGetPos($g_hGUI, "", $a[$i][0])
		If Not IsArray($aP) Or $aP[1] < $PT_PAGE_TOP Then ContinueLoop
		$aOut[$n][0] = $a[$i][0]
		$n += 1
	Next
	ReDim $aOut[$n][2]
	Return $aOut
EndFunc

Func _PT_Cover($bCover)
	If $bCover = $g_bPTCovered Then Return
	$g_bPTCovered = $bCover
	For $i = 0 To UBound($g_aPTCover) - 1
		Local $h = $g_aPTCover[$i][0]
		If $bCover Then
			$g_aPTCover[$i][1] = BitAND(_WinAPI_GetWindowLong($h, $GWL_STYLE), $WS_VISIBLE) <> 0
			If $g_aPTCover[$i][1] Then _WinAPI_ShowWindow($h, @SW_HIDE)
		ElseIf $g_aPTCover[$i][1] Then
			_WinAPI_ShowWindow($h, @SW_SHOWNA)
		EndIf
	Next
EndFunc

Func _PT_BuildHatch($W)
	Local $cw = Int(($W - 28 - 8) / 2)
	For $i = 0 To 1
		Local $x0 = 14 + $i * ($cw + 8), $iEdge = $i = 0 ? $PD_C_GOLD : $PD_C_SEA
		_PD_Label("", $x0, 8, $cw, 3, -1, $iEdge)
		_PD_Label("", $x0, 11, 1, 107, -1, $iEdge)
		_PD_Label("", $x0 + $cw - 1, 11, 1, 107, -1, $iEdge)
		_PD_Label("", $x0, 117, $cw, 1, -1, $iEdge)
		$g_aidPTCombo[$i] = GUICtrlCreateCombo("", $x0 + 8, 16, $cw - 16, 22)
		$g_aidPTCaption[$i] = _PD_Label($i = 0 ? "left " & ChrW(0xB7) & " yours" : "right " & ChrW(0xB7) & " partner", $x0 + 8, 44, $cw - 16, 16, $PD_C_MUTED, $PD_C_PANEL, 8.5)
		$g_aidPTSchoolPic[$i] = _PT_Pic($x0 + 8, 64, 22, 22)
		$g_aidPTSchoolTxt[$i] = _PD_Label("", $x0 + 8, 66, 60, 18, $PD_C_MUTED, $PD_C_PANEL, 8.5)
		$g_aidPTBadge[$i] = _PT_Pic($x0 + 72, 64, 44, 22)
		$g_aidPTExcl[$i] = _PD_Label("", $x0 + 120, 66, $cw - 128, 18, $PD_C_MUTED, $PD_C_PANEL, 8.5)
		_PD_Label("Wow Factor", $x0 + 8, 94, 70, 18, $PD_C_MUTED, $PD_C_PANEL, 8.5)
		$g_aidPTWow[$i] = GUICtrlCreateInput("", $x0 + 80, 92, 36, 21, BitOR($ES_AUTOHSCROLL, $ES_NUMBER))
		GUICtrlSetLimit($g_aidPTWow[$i], 2)
	Next

	$g_idPTBig = _PD_Label("", 14, 126, 112, 44, $PD_C_TEAL, $PD_C_PANEL, 26, 700)
	$g_idPTComes = _PD_Label("", 128, 140, $W - 142, 24, $PD_C_TEAL, $PD_C_PANEL, 11, 700)
	$g_idPTBarL = _PD_Label("", 14, 174, 1, 8, -1, $PD_C_GOLD)
	$g_idPTBarR = _PD_Label("", 15, 174, 1, 8, -1, $PD_C_SEA)
	$g_idPTBodies = _PD_Label("", 14, 186, $W - 28, 16, $PD_C_MUTED, $PD_C_PANEL, 8.5)
	$g_idPTTilesHead = _PD_Label("", 14, 212, $W - 28, 16, $PD_C_MUTED, $PD_C_PANEL, 8.5, 700)
	Local $tw = Int(($W - 28 - 12) / 3)
	For $i = 0 To 2
		$g_aidPTTileN[$i] = _PD_Label("", 14 + $i * ($tw + 6), 230, $tw, 28, $PD_C_TEAL, 0xFFFFFF, 15, 700, BitOR($SS_CENTER, $SS_CENTERIMAGE))
		$g_aidPTTileC[$i] = _PD_Label("", 14 + $i * ($tw + 6), 258, $tw, 22, $PD_C_MUTED, 0xFFFFFF, 8, 400, $SS_CENTER)
	Next
	$g_idPTSentence = _PD_Label("", 14, 286, $W - 28, 18, 0x1D2B2E, $PD_C_PANEL, 9)
	$g_idPTWarn = _PD_Label("", 14, 306, $W - 28, 20, 0x6A4A00, 0xFFF8E6, 8.5, 400, $SS_CENTERIMAGE)
	$g_aidPTStatus[1] = _PD_Label("", 14, 330, $W - 28, 18, $PD_C_MUTED, $PD_C_PANEL, 8.5) ; hidden while a talent pool shows
	_HR_Build($W)

	$g_idPTEggPic = _PT_Pic(14, 446, 24, 24)
	$g_idPTEgg = _PD_Label("", 44, 446, 170, 24, 0x1D2B2E, $PD_C_PANEL, 9, 700, $SS_CENTERIMAGE)
	$g_idPTHatched = _PD_Label("I hatched it", 220, 446, 96, 24, 0xFFFFFF, $PD_C_TEAL, 8.5, 700, BitOR($SS_CENTER, $SS_CENTERIMAGE, $SS_NOTIFY))
	GUICtrlSetOnEvent($g_idPTHatched, "_PS2_OnHatched")
	$g_idPTReadAgain = _PD_Label("Read again", $W - 14 - 80, 446, 80, 24, $PD_C_TEAL, $PD_C_PANEL, 8.5, 400, BitOR($SS_RIGHT, $SS_CENTERIMAGE, $SS_NOTIFY))
	GUICtrlSetFont($g_idPTReadAgain, 8.5, 400, 4)
	GUICtrlSetOnEvent($g_idPTReadAgain, "_HR_OnReadAgain")
	$g_idPTChanged = GUICtrlCreateDummy()
	GUICtrlSetOnEvent($g_idPTChanged, "_PT_HatchUpdate")
	_PT_HatchUpdate()
EndFunc

; ---- game data ----

Func _PT_GameExe()
	Local $iPid = WinGetProcess($PD_GAME_WINDOW)
	If $iPid <= 0 Then Return ""
	Return _WinAPI_GetProcessFileName($iPid)
EndFunc

; Loads the cache, then checks it.
Func _PT_StartData()
	Local $bHave = _GD_Load($g_sPTData)
	If $bHave Then _PT_DataReady()
	_PT_CheckData($bHave, _PT_GameExe())
EndFunc

; Rebuilds the cache in the background when missing or stale (never in --demo once a cache exists). At start-up, and
; once more (from _PT_Tick, while idle) when the game first shows up, if the start-up check couldn't use its path.
Func _PT_CheckData($bHave, $sExe)
	$g_bPTGameChecked = $sExe <> "" Or ($bHave And $g_bDemo)
	If $bHave And $g_bDemo Then Return
	Local $sRoot = _GD_FindInstall($sExe)
	If $sRoot = "" Then
		If Not $bHave Then _PT_Status("Couldn't find Wizard101. Type the Wow Factors below.")
		Return
	EndIf
	If $bHave And Not _GD_IsStale($g_sPTData, $sRoot) Then Return
	$g_iPTBuildPid = _GD_StartBuild($g_sArtDir & "\WizPalHelper.ps1", $sRoot, $g_sPTData)
	If $g_iPTBuildPid Then
		_PT_Status("Reading your game files" & ChrW(0x2026))
	ElseIf Not $bHave Then
		_PT_Status("Couldn't start reading your game files. Type the Wow Factors below.")
	EndIf
EndFunc

; Adlib, every second. Updates the timers strip; loads the new cache once the helper has ended; waits while a dance run is on.
Func _PT_Tick()
	_PS2_Tick()
	_PP_Tick()
	_HR_Tick()
	If Not $g_bPTGameChecked And $g_iPTBuildPid = 0 And Not ($g_bRunning Or $g_bStartRequested) Then
		Local $sExe = _PT_GameExe()
		If $sExe <> "" Then _PT_CheckData(UBound($g_aGDPets) > 0, $sExe)
	EndIf
	If $g_iPTBuildPid = 0 Or $g_bRunning Or ProcessExists($g_iPTBuildPid) Then Return
	$g_iPTBuildPid = 0
	Local $sErr = StringStripWS(FileRead($g_sPTData & "\error.txt"), 3)
	If $sErr = "" And _GD_Load($g_sPTData) Then
		_PT_DataReady()
		_PT_Status("")
	Else
		_PT_Status("Couldn't read your game files (" & ($sErr <> "" ? $sErr : $g_sGDError) & "). Type the Wow Factors below.")
	EndIf
EndFunc

Func _PT_DataReady()
	Local $sNames = "|" & _ArrayToString(_GD_PetNames(), "|")
	For $i = 0 To 1
		Local $s = GUICtrlRead($g_aidPTCombo[$i])
		GUICtrlSetData($g_aidPTCombo[$i], $sNames)
		ControlSetText($g_hPTHatch, "", GUICtrlGetHandle($g_aidPTCombo[$i]), $s)
	Next
	Local $mEmpty[]
	$g_mPTPicKey = $mEmpty ; icons may exist now
	_PT_SetPic($g_idPTEggPic, _PT_Icon("Art_Inspect_EggHatch"))
	_PT_DrawTabs()
	_PT_HatchUpdate()
EndFunc

Func _PT_Status($s)
	For $id In $g_aidPTStatus
		GUICtrlSetData($id, $s)
	Next
	If $s <> "" Then _PD_Log($s)
EndFunc

Func _PT_Icon($sName)
	Return $g_sPTData & "\icons\" & $sName & ".png"
EndFunc

; ---- pictures ----

Func _PT_Pic($x, $y, $w, $h)
	Local $id = GUICtrlCreatePic("", $x, $y, $w, $h)
	Local $a[2] = [$w, $h]
	$g_mPTPicSize[$id] = $a
	Return $id
EndFunc

; Shows a PNG fitted and centred in the control on a $iBk background, then disposes the GDI+ image.
; A missing or unreadable file leaves the control empty.
Func _PT_SetPic($id, $sPath, $iBk = $PD_C_PANEL)
	Local $bFile = FileExists($sPath)
	Local $sKey = $sPath & "|" & $iBk & "|" & $bFile
	If MapExists($g_mPTPicKey, $id) And $g_mPTPicKey[$id] = $sKey Then Return
	$g_mPTPicKey[$id] = $sKey
	Local $hBmp = 0, $a = $g_mPTPicSize[$id]
	Local $w = $a[0], $h = $a[1], $hImg = $bFile ? _GDIPlus_ImageLoadFromFile($sPath) : 0
	If $hImg Then ; 0 when missing or not a readable image: the control stays empty
		Local $iw = _GDIPlus_ImageGetWidth($hImg), $ih = _GDIPlus_ImageGetHeight($hImg)
		Local $f = ($w / $iw < $h / $ih) ? $w / $iw : $h / $ih
		Local $dw = Round($iw * $f), $dh = Round($ih * $f)
		Local $hCanvas = _GDIPlus_BitmapCreateFromScan0($w, $h)
		Local $hG = _GDIPlus_ImageGetGraphicsContext($hCanvas)
		_GDIPlus_GraphicsSetInterpolationMode($hG, $GDIP_INTERPOLATIONMODE_HIGHQUALITYBICUBIC)
		_GDIPlus_GraphicsClear($hG, BitOR(0xFF000000, $iBk))
		_GDIPlus_GraphicsDrawImageRect($hG, $hImg, Int(($w - $dw) / 2), Int(($h - $dh) / 2), $dw, $dh)
		_GDIPlus_GraphicsDispose($hG)
		_GDIPlus_ImageDispose($hImg)
		$hBmp = _GDIPlus_BitmapCreateHBITMAPFromBitmap($hCanvas)
		_GDIPlus_BitmapDispose($hCanvas)
	EndIf
	Local $hCtl = GUICtrlGetHandle($id)
	Local $hOld = _SendMessage($hCtl, $PD_STM_SETIMAGE, 0, $hBmp)
	If $hOld Then _WinAPI_DeleteObject($hOld)
	If $hBmp And _SendMessage($hCtl, $PD_STM_GETIMAGE, 0, 0) <> $hBmp Then _WinAPI_DeleteObject($hBmp)
EndFunc

; ---- tabs ----

Func _PT_ShowTab($sTab)
	; here rather than in _PT_OnTab: a click just before the main loop starts a run must not leave a page up
	If ($g_bRunning Or $g_bStartRequested) And $sTab <> "dance" Then Return
	$g_sPTTab = $sTab
	If $sTab = "dance" Then
		_WinAPI_SetFocus($g_hGUI) ; out of the page, so keystrokes can't reach the hidden combos
		GUISetState(@SW_HIDE, $g_hPTPet)
		GUISetState(@SW_HIDE, $g_hPTHatch)
		_PT_Cover(False)
	Else
		GUISetState($sTab = "pet" ? @SW_SHOWNOACTIVATE : @SW_HIDE, $g_hPTPet)
		GUISetState($sTab = "hatch" ? @SW_SHOWNOACTIVATE : @SW_HIDE, $g_hPTHatch)
		; move keyboard focus onto the page before hiding the 2.0 edits, or typing would land in them
		_WinAPI_SetFocus($sTab = "hatch" ? GUICtrlGetHandle($g_aidPTCombo[0]) : $g_hPTPet)
		_PT_Cover(True)
	EndIf
	_PT_DrawTabs()
EndFunc

Func _PT_DrawTabs()
	For $i = 0 To 2
		Local $bOn = ($PT_TABS[$i] = $g_sPTTab), $iBk = $bOn ? $PD_C_TEAL : $PD_C_PANEL
		Local $sIcon = _PT_Icon($PT_TAB_ICON[$i]), $bIcon = FileExists($sIcon), $x = 52 + $i * 62
		GUICtrlSetPos($g_aidPTTab[$i], $x + ($bIcon ? 21 : 1), 11, $bIcon ? 38 : 58, 24)
		GUICtrlSetBkColor($g_aidPTTab[$i], $iBk)
		GUICtrlSetColor($g_aidPTTab[$i], $bOn ? 0xFFFFFF : $PD_C_TEAL)
		GUICtrlSetState($g_aidPTTabPic[$i], $bIcon ? $GUI_SHOW : $GUI_HIDE)
		_PT_SetPic($g_aidPTTabPic[$i], $sIcon, $iBk)
	Next
EndFunc

Func _PT_OnTab()
	For $i = 0 To 2
		If @GUI_CtrlId = $g_aidPTTab[$i] Or @GUI_CtrlId = $g_aidPTTabPic[$i] Then _PT_ShowTab($PT_TABS[$i])
	Next
EndFunc

; ---- Hatch page ----

; Fills one card, e.g. from a screen read. $iSide 0 = left (yours), 1 = right (partner). A Wow given here (the
; on-screen badge) wins over the game data's for as long as this species stays picked.
Func _PT_HatchSet($iSide, $sSpecies, $sPetName = "", $iWow = -1)
	$g_asPTPetName[$iSide] = $sPetName
	$g_asPTWowFor[$iSide] = ""
	$g_abPTUnread[$iSide] = False
	ControlSetText($g_hPTHatch, "", GUICtrlGetHandle($g_aidPTCombo[$iSide]), $sSpecies)
	If IsNumber($iWow) And $iWow >= 0 And $iWow <= 10 Then
		GUICtrlSetData($g_aidPTWow[$iSide], $iWow)
		$g_abPTAutoWow[$iSide] = False
		$g_asPTWowFor[$iSide] = $sSpecies
		$g_aiPTWowRead[$iSide] = $iWow
	EndIf
	_PT_HatchUpdate()
EndFunc

; A side whose species a read couldn't read: emptied, so no earlier pick or typed Wow pairs with the fresh side and no
; % shows; its caption asks for a pick until one is made.
Func _PT_HatchUnread($iSide)
	$g_asPTPetName[$iSide] = ""
	$g_asPTWowFor[$iSide] = ""
	$g_abPTUnread[$iSide] = True
	$g_abPTAutoWow[$iSide] = False
	ControlSetText($g_hPTHatch, "", GUICtrlGetHandle($g_aidPTCombo[$iSide]), "")
	_PT_Set($g_aidPTWow[$iSide], "")
	_PT_HatchUpdate()
EndFunc

Func _PT_HatchUpdate()
	Local $aWow[2], $abExcl[2] = [False, False], $asName[2], $aPet[2], $bSibling = False
	For $i = 0 To 1
		Local $s = StringStripWS(GUICtrlRead($g_aidPTCombo[$i]), 3)
		$asName[$i] = $s <> "" ? $s : ($i = 0 ? "Left pet" : "Right pet")
		If $s <> "" Then $g_abPTUnread[$i] = False
		Local $m = _GD_Pet($s)
		$aPet[$i] = $m
		$bSibling = $bSibling Or _GD_SiblingDiffers($s)
		If IsMap($m) Then
			$aWow[$i] = ($g_asPTWowFor[$i] <> "" And $g_asPTWowFor[$i] = $s) ? $g_aiPTWowRead[$i] : $m.Wow
			$abExcl[$i] = $m.Exclusive
			_PT_Set($g_aidPTWow[$i], $aWow[$i])
			GUICtrlSetState($g_aidPTWow[$i], $GUI_DISABLE)
			$g_abPTAutoWow[$i] = True
		Else ; unknown species: only the Wow Factor the player typed counts
			If $g_abPTAutoWow[$i] Then _PT_Set($g_aidPTWow[$i], "")
			$g_abPTAutoWow[$i] = False
			GUICtrlSetState($g_aidPTWow[$i], $GUI_ENABLE)
			Local $sW = GUICtrlRead($g_aidPTWow[$i])
			$aWow[$i] = StringRegExp($sW, "^(10|[0-9])$") ? Number($sW) : -1
		EndIf
		_PT_Card($i, $m, $aWow[$i])
	Next

	Local $p = ($aWow[0] >= 0 And $aWow[1] >= 0) ? _HL_LeftChance($aWow[0], $aWow[1], $abExcl[1]) : -1
	Local $q = 1 - $p, $bOdds = $p >= 0, $bTiles = $bOdds And $q > 0 And $q < 1
	If $bOdds Then
		Local $iBar = Round(($g_iCW - 28) * $p)
		_PT_Set($g_idPTBig, _HL_Pct($p) & "%")
		_PT_Set($g_idPTComes, $asName[0] & " comes back")
		GUICtrlSetPos($g_idPTBarL, 14, 174, $iBar, 8)
		GUICtrlSetPos($g_idPTBarR, 14 + $iBar, 174, $g_iCW - 28 - $iBar, 8)
		_PT_Set($g_idPTBodies, $asName[0] & " body " & ChrW(0x2192) & " Wow " & $aWow[0] & "   " & ChrW(0xB7) & "   " & $asName[1] & " body " & ChrW(0x2192) & " Wow " & $aWow[1])
	EndIf
	If $bTiles Then
		_PT_Set($g_idPTTilesHead, "Hatching for " & $asName[1] & "'s body")
		For $i = 0 To 2
			Local $n = _HL_HatchesFor($q, $PT_TARGETS[$i])
			_PT_Set($g_aidPTTileN[$i], $n)
			_PT_Set($g_aidPTTileC[$i], ($n = 1 ? "hatch" : "hatches") & " " & ChrW(0xB7) & " " & _HL_Pct(_HL_AtLeastOnce($q, $n)) & "%")
		Next
		_PT_Set($g_idPTSentence, _HL_Sentence($q))
	EndIf
	; the last hatch read's note first (it stays until the next read or a new pick); a sibling can mean a wrong %
	Local $sWarn = ""
	Select
		Case $g_sHRNote <> ""
			$sWarn = $g_sHRNote
		Case Not $bOdds
			$sWarn = "Wow Factor unknown: type it in."
		Case $bSibling
			$sWarn = "Another pet shares a picked pet's name; check its Wow Factor."
		Case $abExcl[1]
			$sWarn = "An Exclusive pet only comes back from the LEFT."
	EndSelect
	_PT_Set($g_idPTWarn, "  " & $sWarn)
	_PT_Show($g_idPTWarn, $sWarn <> "")
	Local $aOdds[5] = [$g_idPTBig, $g_idPTComes, $g_idPTBarL, $g_idPTBarR, $g_idPTBodies]
	For $id In $aOdds
		_PT_Show($id, $bOdds)
	Next
	Local $aTiles[8] = [$g_idPTTilesHead, $g_idPTSentence, $g_aidPTTileN[0], $g_aidPTTileN[1], $g_aidPTTileN[2], $g_aidPTTileC[0], $g_aidPTTileC[1], $g_aidPTTileC[2]]
	For $id In $aTiles
		_PT_Show($id, $bTiles)
	Next
	_PT_Set($g_idPTEgg, _PT_EggText($aPet[0], $aPet[1]))
	_HR_Pools()
EndFunc

; The egg rule is _TMR_EggTime: equal parents' times are certain, else the longer one, "up to".
Func _PT_EggText($mL, $mR)
	Local $a = (IsMap($mL) And IsMap($mR)) ? _TMR_EggTime($mL.Hatch, $mR.Hatch) : ""
	If Not IsArray($a) Then Return ""
	Return "Egg takes " & ($a[1] ? "up to " : "") & _PT_DurationText($a[0])
EndFunc

; 300 -> "5 min", 75600 -> "21 h", 93600 -> "1 d 2 h".
Func _PT_DurationText($iSec)
	Local $aUnit[4] = [86400, 3600, 60, 1], $aName[4] = [" d", " h", " min", " s"], $s = ""
	For $i = 0 To 3
		Local $n = Int($iSec / $aUnit[$i])
		$iSec -= $n * $aUnit[$i]
		If $n > 0 Then $s &= " " & $n & $aName[$i]
	Next
	Return $s = "" ? "0 s" : StringTrimLeft($s, 1)
EndFunc

; Caption (a read's problem or a same-name sibling first, else the pet's name or the side), school badge (icon, else
; the school's name), Wow badge (none for Wow 0 or unknown) and the Exclusive flag.
Func _PT_Card($i, $m, $iWow)
	Local $sCap = $g_asPTPetName[$i] <> "" ? $g_asPTPetName[$i] : ($i = 0 ? "left " & ChrW(0xB7) & " yours" : "right " & ChrW(0xB7) & " partner")
	Local $bSibling = IsMap($m) And _GD_SiblingDiffers($m.Name), $bNote = $g_abPTUnread[$i] Or $bSibling
	If $g_abPTUnread[$i] Then $sCap = "couldn't read, please pick it"
	If $bSibling Then $sCap = "another pet shares this name" ; the full sentence doesn't fit the card: tooltip and warning line
	_PT_Set($g_aidPTCaption[$i], $sCap)
	GUICtrlSetColor($g_aidPTCaption[$i], $bNote ? 0x6A4A00 : $PD_C_MUTED)
	GUICtrlSetTip($g_aidPTCaption[$i], $bSibling ? "Another pet shares this name; check its Wow Factor." : "")
	Local $sSchool = IsMap($m) ? $m.School : "", $sIcon = _PT_Icon("Art_School_" & $sSchool)
	Local $bIcon = $sSchool <> "" And FileExists($sIcon)
	_PT_SetPic($g_aidPTSchoolPic[$i], $bIcon ? $sIcon : "")
	_PT_Set($g_aidPTSchoolTxt[$i], $bIcon ? "" : $sSchool)
	_PT_Show($g_aidPTSchoolPic[$i], $bIcon)
	_PT_Show($g_aidPTSchoolTxt[$i], Not $bIcon)
	_PT_SetPic($g_aidPTBadge[$i], $iWow >= 1 ? _PT_Icon("Button_Pet_WOW_Frame_" & StringFormat("%02d", $iWow)) : "")
	_PT_Set($g_aidPTExcl[$i], IsMap($m) ? ($m.Exclusive ? "Exclusive" : "not Exclusive") : "")
	GUICtrlSetColor($g_aidPTExcl[$i], (IsMap($m) And $m.Exclusive) ? $PD_C_TEAL : $PD_C_MUTED)
EndFunc

Func _PT_Set($id, $s)
	If GUICtrlRead($id) <> String($s) Then GUICtrlSetData($id, $s)
EndFunc

Func _PT_Show($id, $bShow)
	Local $bNow = BitAND(GUICtrlGetState($id), $GUI_SHOW) = $GUI_SHOW
	If $bNow <> $bShow Then GUICtrlSetState($id, $bShow ? $GUI_SHOW : $GUI_HIDE)
EndFunc

; Pet combos: autocomplete while typing (not on Backspace/Delete); any edit of a combo or Wow box refreshes the odds.
Func _PT_OnCommand($hWnd, $iMsg, $wParam, $lParam)
	#forceref $hWnd, $iMsg
	Local $iCode = BitShift($wParam, 16), $id = BitAND($wParam, 0xFFFF)
	For $i = 0 To 1
		If $id = $g_aidPTCombo[$i] And ($iCode = $CBN_EDITCHANGE Or $iCode = $CBN_SELCHANGE) Then
			If $iCode = $CBN_EDITCHANGE And Not _IsPressed("08") And Not _IsPressed("2E") Then _GUICtrlComboBox_AutoComplete($lParam)
			$g_sHRNote = "" ; a new pick: the last read's note is done with
			GUICtrlSendToDummy($g_idPTChanged)
		ElseIf $id = $g_aidPTWow[$i] And $iCode = $EN_CHANGE Then
			GUICtrlSendToDummy($g_idPTChanged)
		EndIf
	Next
	Return $GUI_RUNDEFMSG
EndFunc
