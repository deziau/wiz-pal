#include-once
; Wiz Pal panel: builds the 440x600 window and exposes update functions. Never touches the game.
; Control creation order is a contract with tests/smoke_panel.au3: Edit1 Games, Edit2 Load wait, Edit3 Tolerance, Edit4 log.
#include <GUIConstantsEx.au3>
#include <StaticConstants.au3>
#include <EditConstants.au3>
#include <WindowsConstants.au3>
#include <GDIPlus.au3>
#include <WinAPI.au3>
#include <SendMessage.au3>
#include <WinAPISys.au3>
#include <WinAPIGdi.au3>
#include "RunLogic.au3"
#include "Settings.au3"
#include "ArtFiles.au3"

Global Const $PD_TITLE = "Wiz Pal 2.0"
Global Const $PD_WORLD_IDS[5] = ["wc", "kt", "mb", "ms", "ds"]
Global Const $PD_WORLD_NAMES[5] = ["Wizard City", "Krokotopia", "Marleybone", "MooShu", "Dragonspyre"]
Global Const $PD_C_TEAL = 0x0F3B3A, $PD_C_GOLD = 0xF5B83D, $PD_C_SEA = 0x7FD1C3, $PD_C_PANEL = 0xF7FAF8
Global Const $PD_C_MUTED = 0x4D6166, $PD_C_BORDER = 0xC9D6D2, $PD_C_PAUSED = 0x5A4A12, $PD_C_FLOORTEXT = 0xCFE9E3
Global Const $PD_C_LOGBG = 0x132C2B, $PD_C_LOGTEXT = 0xA9CFC7, $PD_C_BAR = 0x164D4B, $PD_C_BAR_PAUSED = 0x6E5C1C
Global Const $PD_STM_SETIMAGE = 0x0172, $PD_STM_GETIMAGE = 0x0173

Global $g_hGUI = 0, $g_sArtDir = @TempDir & "\WizPal"
Global $g_iCW = 424, $g_iCH = 561
Global $g_idLogo, $g_idTitle, $g_idVer, $g_idDot, $g_idStatus, $g_idSnap
Global $g_idFloorBg, $g_idFloorText, $g_idTally, $g_aidTiles[7], $g_idChip, $g_idBarBg, $g_idBar, $g_idBanner
Global $g_aidWorlds[5], $g_aidWorldNames[5], $g_idWorldHint, $g_idWorldLbl
Global $g_idSnackLbl, $g_idSnackHint, $g_idSnackBg, $g_aidSnacks[5], $g_idSnackDot
Global $g_idGamesLbl, $g_idGames, $g_idLagLbl, $g_idLag, $g_idTolLbl, $g_idTol
Global $g_idAdvanced, $g_idRestore, $g_idGo, $g_idLogLbl, $g_idDetails, $g_idCopy, $g_idLog
Global $g_abWorlds[5], $g_abSnacks[5]
Global $g_bRunning = False, $g_bDetails = False, $g_bAdvanced = False, $g_bPausedLook = False
Global $g_iCurWorld = -1, $g_iCurSnack = -1
Global $g_sLogText = "", $g_sGameStatus = "missing"
Global $g_asTileImg[7], $g_asWorldImg[5], $g_aLastArrows[0], $g_iLastPlaying = -1
Global $g_mImages[]
Global $g_bStartRequested = False, $g_bSnapRequested = False, $g_bQuitRequested = False
Global $g_bUserMoved = False ; the user dragged the panel: keep their position instead of docking beside the game

; Work area [left, top, right, bottom] of the monitor nearest $aRect ([x, y, w, h] like WinGetPos), so a
; panel on a second monitor stays there; a rect on no monitor (unplugged) gets the nearest one.
Func _PD_WorkArea($aRect)
	Local $tR = DllStructCreate($tagRECT)
	DllStructSetData($tR, 1, $aRect[0])
	DllStructSetData($tR, 2, $aRect[1])
	DllStructSetData($tR, 3, $aRect[0] + $aRect[2])
	DllStructSetData($tR, 4, $aRect[1] + $aRect[3])
	Local $aInfo = _WinAPI_GetMonitorInfo(_WinAPI_MonitorFromRect($tR))
	Local $t = IsArray($aInfo) ? $aInfo[1] : _WinAPI_GetWorkArea()
	Local $a[4] = [DllStructGetData($t, 1), DllStructGetData($t, 2), DllStructGetData($t, 3), DllStructGetData($t, 4)]
	Return $a
EndFunc

; Docks the panel to the right of the game unless the user placed it themselves.
Func _PD_PanelDock($aGamePos)
	If $g_bUserMoved Or Not IsArray($aGamePos) Then Return
	Local $aXY = _PD_PanelSpot($aGamePos, 440, 600, _PD_WorkArea($aGamePos))
	WinMove($g_hGUI, "", $aXY[0], $aXY[1])
EndFunc

Func _PD_BuildPanel()
	_PD_InstallArt($g_sArtDir)
	_GDIPlus_Startup()
	$g_hGUI = GUICreate($PD_TITLE, 424, 561, -1, -1, BitOR($WS_CAPTION, $WS_SYSMENU, $WS_MINIMIZEBOX))
	GUISetBkColor($PD_C_PANEL)
	GUISetFont(9, 400, 0, "Segoe UI")
	GUISetIcon($g_sArtDir & "\icon.ico")
	GUISetOnEvent($GUI_EVENT_CLOSE, "_PD_OnClose")
	WinMove($g_hGUI, "", Default, Default, 440, 600) ; outer size is the contract, client size follows
	Local $a = WinGetClientSize($g_hGUI)
	$g_iCW = $a[0]
	$g_iCH = $a[1]
	Local $W = $g_iCW

	; header
	$g_idLogo = GUICtrlCreatePic("", 14, 8, 30, 30)
	$g_idTitle = _PD_Label("Wiz Pal", 52, 9, 80, 26, $PD_C_TEAL, $PD_C_PANEL, 13, 700)
	$g_idVer = _PD_Label("2.0", 124, 18, 30, 16, 0x6B7D81, $PD_C_PANEL, 8)
	$g_idDot = _PD_Label("", $W - 182, 17, 8, 8, -1, 0x3AA76D)
	$g_idStatus = _PD_Label("", $W - 170, 12, 156, 18, 0x2F4A4E, $PD_C_PANEL, 8.5)
	$g_idSnap = _PD_Label("Snap game", $W - 90, 30, 76, 16, $PD_C_TEAL, 0xFFFFFF, 8, 400, BitOR($SS_CENTER, $SS_NOTIFY))
	GUICtrlSetOnEvent($g_idSnap, "_PD_OnSnap")
	GUICtrlSetState($g_idSnap, $GUI_HIDE)

	; dance floor (48..168)
	$g_idFloorBg = _PD_Label("", 14, 48, $W - 28, 120, -1, $PD_C_TEAL)
	GUICtrlSetState($g_idFloorBg, $GUI_DISABLE)
	$g_idFloorText = _PD_Label("", 26, 56, $W - 52 - 120, 18, $PD_C_FLOORTEXT, $PD_C_TEAL, 8.5)
	$g_idTally = _PD_Label("", $W - 26 - 120, 56, 120, 18, $PD_C_FLOORTEXT, $PD_C_TEAL, 9, 400, $SS_RIGHT)
	For $i = 0 To 6
		$g_aidTiles[$i] = GUICtrlCreatePic("", 26 + $i * 48, 78, 42, 42)
	Next
	$g_idChip = _PD_Label("", 26, 126, $W - 52, 16, $PD_C_SEA, $PD_C_TEAL, 8.5)
	$g_idBarBg = _PD_Label("", 26, 150, $W - 52, 4, -1, $PD_C_BAR)
	GUICtrlSetState($g_idBarBg, $GUI_DISABLE)
	$g_idBar = _PD_Label("", 26, 150, 1, 4, -1, $PD_C_GOLD)
	$g_idBanner = _PD_Label("", 26, 124, $W - 52, 36, 0x3A2F08, $PD_C_GOLD, 8.5, 600)
	GUICtrlSetState($g_idBanner, $GUI_HIDE)

	; worlds (176..254)
	$g_idWorldLbl = _PD_Label("Where to dance", 14, 176, 150, 16, $PD_C_MUTED, $PD_C_PANEL, 9, 600)
	$g_idWorldHint = _PD_Label("", $W - 14 - 240, 177, 240, 16, $PD_C_MUTED, $PD_C_PANEL, 8, 400, $SS_RIGHT)
	Local $iSlot = Int(($W - 28) / 5)
	For $i = 0 To 4
		$g_aidWorlds[$i] = GUICtrlCreatePic("", 14 + $i * $iSlot + Int(($iSlot - 44) / 2), 194, 44, 44, $SS_NOTIFY)
		GUICtrlSetOnEvent($g_aidWorlds[$i], "_PD_OnWorld")
		$g_aidWorldNames[$i] = _PD_Label($PD_WORLD_NAMES[$i], 14 + $i * $iSlot, 240, $iSlot, 15, $PD_C_MUTED, $PD_C_PANEL, 8, 400, $SS_CENTER)
	Next

	; snacks (260..304)
	$g_idSnackLbl = _PD_Label("Snack slots to feed", 14, 260, 150, 16, $PD_C_MUTED, $PD_C_PANEL, 9, 600)
	$g_idSnackHint = _PD_Label("none picked = no feeding", $W - 14 - 200, 261, 200, 16, $PD_C_MUTED, $PD_C_PANEL, 8, 400, $SS_RIGHT)
	$g_idSnackBg = _PD_Label("", 14, 278, $W - 28, 26, -1, $PD_C_BORDER)
	GUICtrlSetState($g_idSnackBg, $GUI_DISABLE)
	Local $iSeg = Int(($W - 28 - 6) / 5)
	For $i = 0 To 4
		$g_aidSnacks[$i] = _PD_Label(String($i + 1), 15 + $i * ($iSeg + 1), 279, $iSeg, 24, $PD_C_MUTED, 0xFFFFFF, 9, 600, BitOR($SS_CENTER, $SS_CENTERIMAGE, $SS_NOTIFY))
		GUICtrlSetOnEvent($g_aidSnacks[$i], "_PD_OnSnack")
	Next
	$g_idSnackDot = _PD_Label("", 0, 0, 8, 8, -1, $PD_C_GOLD)
	GUICtrlSetState($g_idSnackDot, $GUI_HIDE)

	; numbers (312..350) - Edit creation order matters for the smoke test
	$g_idGamesLbl = _PD_Label("Games", 14, 312, 120, 15, $PD_C_MUTED, $PD_C_PANEL, 8)
	$g_idGames = GUICtrlCreateInput("", 14, 328, 100, 22, BitOR($ES_AUTOHSCROLL, $ES_NUMBER))
	$g_idLagLbl = _PD_Label("Load wait (ms)", 14, 312, 120, 15, $PD_C_MUTED, $PD_C_PANEL, 8)
	$g_idLag = GUICtrlCreateInput("", 14, 328, 100, 22, BitOR($ES_AUTOHSCROLL, $ES_NUMBER))
	$g_idTolLbl = _PD_Label("Tolerance (0-255)", 14, 312, 120, 15, $PD_C_MUTED, $PD_C_PANEL, 8)
	$g_idTol = GUICtrlCreateInput("", 14, 328, 100, 22, BitOR($ES_AUTOHSCROLL, $ES_NUMBER))
	_PD_LayoutNumbers()

	; advanced + restore (356)
	$g_idAdvanced = _PD_Label("", 14, 356, 190, 16, $PD_C_TEAL, $PD_C_PANEL, 8.5, 400, $SS_NOTIFY)
	GUICtrlSetFont($g_idAdvanced, 8.5, 400, 4)
	GUICtrlSetOnEvent($g_idAdvanced, "_PD_OnAdvanced")
	$g_idRestore = _PD_Label("Restore defaults", 212, 356, 110, 16, $PD_C_TEAL, $PD_C_PANEL, 8.5, 400, $SS_NOTIFY)
	GUICtrlSetFont($g_idRestore, 8.5, 400, 4)
	GUICtrlSetOnEvent($g_idRestore, "_PD_OnRestore")

	; start / stop (380..418)
	$g_idGo = _PD_Label("Start dancing", 14, 380, $W - 28, 38, 0xFFFFFF, $PD_C_TEAL, 11, 700, BitOR($SS_CENTER, $SS_CENTERIMAGE, $SS_NOTIFY))
	GUICtrlSetOnEvent($g_idGo, "_PD_OnGo")

	; log (426..)
	$g_idLogLbl = _PD_Label("Log", 14, 427, 60, 16, $PD_C_MUTED, $PD_C_PANEL, 9, 600)
	$g_idDetails = _PD_Label("Details", $W - 14 - 112, 426, 54, 17, $PD_C_TEAL, 0xFFFFFF, 8, 400, BitOR($SS_CENTER, $SS_NOTIFY))
	GUICtrlSetOnEvent($g_idDetails, "_PD_OnDetails")
	$g_idCopy = _PD_Label("Copy", $W - 14 - 52, 426, 52, 17, $PD_C_TEAL, 0xFFFFFF, 8, 400, BitOR($SS_CENTER, $SS_NOTIFY))
	GUICtrlSetOnEvent($g_idCopy, "_PD_LogCopy")
	$g_idLog = GUICtrlCreateEdit("", 14, 447, $W - 28, $g_iCH - 447 - 10, BitOR($ES_READONLY, $ES_MULTILINE, $WS_VSCROLL, $ES_AUTOVSCROLL), 0)
	GUICtrlSetFont($g_idLog, 8.5, 400, 0, "Consolas")
	GUICtrlSetColor($g_idLog, $PD_C_LOGTEXT)
	GUICtrlSetBkColor($g_idLog, $PD_C_LOGBG)

	_PD_SetPic($g_idLogo, "logo30.png")
	_PD_PanelFloorReady()
	_PD_PanelSetGameStatus("missing")
	_PD_PanelLock(False)
	Return $g_hGUI
EndFunc

Func _PD_Label($sText, $x, $y, $w, $h, $iColor, $iBk, $fSize = 9, $iWeight = 400, $iStyle = -1)
	Local $id = GUICtrlCreateLabel($sText, $x, $y, $w, $h, $iStyle)
	If $iColor <> -1 Then GUICtrlSetColor($id, $iColor)
	GUICtrlSetBkColor($id, $iBk)
	GUICtrlSetFont($id, $fSize, $iWeight)
	Return $id
EndFunc

; Shows assets/png/<name> in a picture control. A fresh HBITMAP per call; the control may copy 32-bit bitmaps,
; so the old image it returns is deleted, and ours too if the control kept its own copy.
Func _PD_SetPic($id, $sName)
	If Not MapExists($g_mImages, $sName) Then $g_mImages[$sName] = _GDIPlus_ImageLoadFromFile($g_sArtDir & "\" & $sName)
	Local $hBmp = _GDIPlus_BitmapCreateHBITMAPFromBitmap($g_mImages[$sName])
	Local $hCtl = GUICtrlGetHandle($id)
	Local $hOld = _SendMessage($hCtl, $PD_STM_SETIMAGE, 0, $hBmp)
	If $hOld Then _WinAPI_DeleteObject($hOld)
	If _SendMessage($hCtl, $PD_STM_GETIMAGE, 0, 0) <> $hBmp Then _WinAPI_DeleteObject($hBmp)
EndFunc

Func _PD_PanelShutdown()
	For $k In MapKeys($g_mImages)
		_GDIPlus_ImageDispose($g_mImages[$k])
	Next
	Local $mEmpty[]
	$g_mImages = $mEmpty
	_GDIPlus_Shutdown()
	GUIDelete($g_hGUI)
	DirRemove($g_sArtDir, 1)
EndFunc

; ---- settings <-> UI ----

Func _PD_PanelApply($m)
	$g_abWorlds = $m.Worlds
	$g_abSnacks = $m.Snacks
	GUICtrlSetData($g_idGames, $m.Games)
	GUICtrlSetData($g_idLag, $m.LagTimer)
	GUICtrlSetData($g_idTol, $m.Tolerance)
	$g_bDetails = $m.Details
	$g_bAdvanced = $m.Advanced
	_PD_LayoutNumbers()
	_PD_RedrawToggles()
EndFunc

; Reads the UI into a settings map; invalid numbers are replaced by their defaults and written back into the boxes.
Func _PD_PanelRead()
	Local $m = _PD_DefaultSettings()
	$m.Worlds = $g_abWorlds
	$m.Snacks = $g_abSnacks
	$m.Games = _PD_FixNumber(GUICtrlRead($g_idGames), 1, 9999, 1)
	$m.LagTimer = _PD_FixNumber(GUICtrlRead($g_idLag), 0, 60000, 4500)
	$m.Tolerance = _PD_FixNumber(GUICtrlRead($g_idTol), 0, 255, 15)
	$m.Details = $g_bDetails
	$m.Advanced = $g_bAdvanced
	GUICtrlSetData($g_idGames, $m.Games)
	GUICtrlSetData($g_idLag, $m.LagTimer)
	GUICtrlSetData($g_idTol, $m.Tolerance)
	_PD_LayoutNumbers()
	Return $m
EndFunc

Func _PD_LayoutNumbers()
	Local $W = $g_iCW
	If $g_bAdvanced Then
		Local $w3 = Int(($W - 28 - 16) / 3)
		GUICtrlSetPos($g_idGamesLbl, 14, 312, $w3, 15)
		GUICtrlSetPos($g_idGames, 14, 328, $w3, 22)
		GUICtrlSetPos($g_idLagLbl, 22 + $w3, 312, $w3, 15)
		GUICtrlSetPos($g_idLag, 22 + $w3, 328, $w3, 22)
		GUICtrlSetPos($g_idTolLbl, 30 + 2 * $w3, 312, $w3, 15)
		GUICtrlSetPos($g_idTol, 30 + 2 * $w3, 328, $w3, 22)
		GUICtrlSetState($g_idTolLbl, $GUI_SHOW)
		GUICtrlSetState($g_idTol, $GUI_SHOW)
		GUICtrlSetData($g_idAdvanced, ChrW(0x25BE) & " Advanced")
	Else
		Local $w2 = Int(($W - 28 - 8) / 2)
		GUICtrlSetPos($g_idGamesLbl, 14, 312, $w2, 15)
		GUICtrlSetPos($g_idGames, 14, 328, $w2, 22)
		GUICtrlSetPos($g_idLagLbl, 22 + $w2, 312, $w2, 15)
		GUICtrlSetPos($g_idLag, 22 + $w2, 328, $w2, 22)
		GUICtrlSetState($g_idTolLbl, $GUI_HIDE)
		GUICtrlSetState($g_idTol, $GUI_HIDE)
		GUICtrlSetData($g_idAdvanced, ChrW(0x25B8) & " Advanced (tolerance " & GUICtrlRead($g_idTol) & ")")
	EndIf
	GUICtrlSetBkColor($g_idDetails, $g_bDetails ? $PD_C_GOLD : 0xFFFFFF)
EndFunc

Func _PD_RedrawToggles()
	For $i = 0 To 4
		Local $sState = $g_abWorlds[$i] ? (($i = $g_iCurWorld) ? "now" : "on") : "off"
		If $g_bRunning Then $sState &= "_lock"
		Local $sImg = "world_" & $PD_WORLD_IDS[$i] & "_" & $sState & ".png"
		If $g_asWorldImg[$i] <> $sImg Then
			_PD_SetPic($g_aidWorlds[$i], $sImg)
			$g_asWorldImg[$i] = $sImg
		EndIf
		GUICtrlSetColor($g_aidWorldNames[$i], $g_abWorlds[$i] ? $PD_C_TEAL : 0x6B7D81)
		Local $iBk, $iFg
		If $g_abSnacks[$i] Then
			$iBk = $g_bRunning ? 0xF6D99A : $PD_C_GOLD
			$iFg = $PD_C_TEAL
		Else
			$iBk = $g_bRunning ? 0xFBFCFB : 0xFFFFFF
			$iFg = $g_bRunning ? 0xA6B0B2 : $PD_C_MUTED
		EndIf
		GUICtrlSetBkColor($g_aidSnacks[$i], $iBk)
		GUICtrlSetColor($g_aidSnacks[$i], $iFg)
	Next
	If $g_iCurSnack >= 0 Then
		Local $aP = ControlGetPos($g_hGUI, "", $g_aidSnacks[$g_iCurSnack])
		GUICtrlSetPos($g_idSnackDot, $aP[0] + $aP[2] - 11, $aP[1] + 3, 8, 8)
		GUICtrlSetState($g_idSnackDot, $GUI_SHOW)
	Else
		GUICtrlSetState($g_idSnackDot, $GUI_HIDE)
	EndIf
EndFunc

Func _PD_PanelSetCurrent($iWorld, $iSnack)
	$g_iCurWorld = $iWorld
	$g_iCurSnack = $iSnack
	_PD_RedrawToggles()
EndFunc

; Locks the inputs and swaps Start/Stop. While running the window never activates when clicked, so the game keeps focus.
Func _PD_PanelLock($bRunning)
	$g_bRunning = $bRunning
	Local $iState = $bRunning ? $GUI_DISABLE : $GUI_ENABLE
	GUICtrlSetState($g_idGames, $iState)
	GUICtrlSetState($g_idLag, $iState)
	GUICtrlSetState($g_idTol, $iState)
	GUICtrlSetColor($g_idAdvanced, $bRunning ? 0xA6B0B2 : $PD_C_TEAL)
	GUICtrlSetColor($g_idRestore, $bRunning ? 0xA6B0B2 : $PD_C_TEAL)
	GUICtrlSetData($g_idWorldHint, $bRunning ? "locked while running" : "takes turns between the ones you pick")
	GUICtrlSetData($g_idSnackHint, $bRunning ? "dot = fed after this game" : "none picked = no feeding")
	If $bRunning Then
		GUICtrlSetData($g_idGo, "Stop   (or press Q)")
		GUICtrlSetBkColor($g_idGo, $PD_C_GOLD)
		GUICtrlSetColor($g_idGo, $PD_C_TEAL)
		GUICtrlSetState($g_idSnap, $GUI_HIDE)
	Else
		GUICtrlSetData($g_idGo, "Start dancing")
		GUICtrlSetBkColor($g_idGo, $PD_C_TEAL)
		GUICtrlSetColor($g_idGo, 0xFFFFFF)
	EndIf
	Local $iEx = _WinAPI_GetWindowLong($g_hGUI, $GWL_EXSTYLE)
	_WinAPI_SetWindowLong($g_hGUI, $GWL_EXSTYLE, $bRunning ? BitOR($iEx, $WS_EX_NOACTIVATE) : BitAND($iEx, BitNOT($WS_EX_NOACTIVATE)))
	_PD_RedrawToggles()
EndFunc

; ---- header: game status ----

; $sKind: ready | moved | size | missing (from _PD_ClassifyGame) or notfront
Func _PD_PanelSetGameStatus($sKind)
	$g_sGameStatus = $sKind
	Local $sText, $iDot
	Switch $sKind
		Case "ready"
			$sText = "Game ready, 800" & ChrW(0xD7) & "600"
			$iDot = 0x3AA76D
		Case "moved"
			$sText = "Game window moved"
			$iDot = $PD_C_GOLD
		Case "size"
			$sText = "Set the game to 800" & ChrW(0xD7) & "600"
			$iDot = $PD_C_GOLD
		Case "notfront"
			$sText = "Game not in front"
			$iDot = $PD_C_GOLD
		Case Else
			$sText = "Wizard101 not running"
			$iDot = 0xD0533F
	EndSwitch
	If GUICtrlRead($g_idStatus) <> $sText Then GUICtrlSetData($g_idStatus, $sText)
	GUICtrlSetBkColor($g_idDot, $iDot)
	GUICtrlSetState($g_idSnap, ($sKind = "moved" And Not $g_bRunning) ? $GUI_SHOW : $GUI_HIDE)
EndFunc

; ---- dance floor ----

; The floor background label sits behind the tiles and texts; when its colour changes it repaints over them.
; Paint it now, then the callers repaint the tiles on top with _PD_RepaintTiles.
Func _PD_FloorColour($iBk)
	GUICtrlSetBkColor($g_idFloorBg, $iBk)
	_WinAPI_UpdateWindow(GUICtrlGetHandle($g_idFloorBg))
	GUICtrlSetBkColor($g_idFloorText, $iBk)
	GUICtrlSetBkColor($g_idTally, $iBk)
	GUICtrlSetBkColor($g_idChip, $iBk)
	GUICtrlSetBkColor($g_idBarBg, $iBk = $PD_C_TEAL ? $PD_C_BAR : $PD_C_BAR_PAUSED)
EndFunc

Func _PD_RepaintTiles()
	For $i = 0 To 6
		_WinAPI_RedrawWindow(GUICtrlGetHandle($g_aidTiles[$i]), 0, 0, BitOR($RDW_INVALIDATE, $RDW_UPDATENOW))
	Next
EndFunc

Func _PD_SetTile($i, $sImg)
	If $g_asTileImg[$i] = $sImg Then Return
	_PD_SetPic($g_aidTiles[$i], $sImg)
	$g_asTileImg[$i] = $sImg
EndFunc

Func _PD_TileName($sDir)
	Switch $sDir
		Case "Up"
			Return "up"
		Case "Down"
			Return "dn"
		Case "Left"
			Return "lt"
	EndSwitch
	Return "rt"
EndFunc

Func _PD_PanelFloorReady()
	$g_bPausedLook = False
	_PD_FloorColour($PD_C_TEAL)
	GUICtrlSetState($g_idBanner, $GUI_HIDE)
	GUICtrlSetData($g_idFloorText, "Stand on the dance spiral in game, then press Start.")
	GUICtrlSetPos($g_idFloorText, 26, 56, $g_iCW - 40, 18)
	GUICtrlSetData($g_idTally, "")
	GUICtrlSetState($g_idTally, $GUI_HIDE) ; it overlaps the end of the full-width ready message
	GUICtrlSetData($g_idChip, "")
	For $i = 0 To 6
		_PD_SetTile($i, "tile_empty.png")
	Next
	_PD_RepaintTiles()
	GUICtrlSetState($g_idBar, $GUI_HIDE)
	GUICtrlSetState($g_idBarBg, $GUI_HIDE)
EndFunc

; $aArrows: "Up/Down/Left/Right" read so far. $iPlaying: -1 = still reading, k = playing arrow k, UBound = all played.
Func _PD_PanelFloorRun($iGame, $iTotal, $sWorldName, $sChip, $mTally, $aArrows, $iPlaying, $fProgress)
	Local $bRecoloured = $g_bPausedLook
	If $g_bPausedLook Then
		$g_bPausedLook = False
		_PD_FloorColour($PD_C_TEAL)
		GUICtrlSetState($g_idBanner, $GUI_HIDE)
	EndIf
	GUICtrlSetPos($g_idFloorText, 26, 56, $g_iCW - 52 - 120, 18)
	GUICtrlSetState($g_idTally, $GUI_SHOW)
	_PD_SetIfChanged($g_idFloorText, "Game " & $iGame & " of " & $iTotal & ", " & $sWorldName)
	_PD_SetIfChanged($g_idTally, $mTally.Done & " done, " & $mTally.Failed & " failed")
	_PD_SetIfChanged($g_idChip, $sChip)
	$g_aLastArrows = $aArrows
	$g_iLastPlaying = $iPlaying
	Local $n = UBound($aArrows)
	For $i = 0 To 6
		If $i >= $n Then
			_PD_SetTile($i, "tile_empty.png")
		Else
			Local $sState = "read"
			If $iPlaying >= 0 Then
				If $i < $iPlaying Then
					$sState = "done"
				ElseIf $i = $iPlaying Then
					$sState = "now"
				EndIf
			EndIf
			_PD_SetTile($i, "tile_" & _PD_TileName($aArrows[$i]) & "_" & $sState & ".png")
		EndIf
	Next
	If $bRecoloured Then _PD_RepaintTiles()
	If $fProgress < 0 Then $fProgress = 0
	If $fProgress > 1 Then $fProgress = 1
	GUICtrlSetPos($g_idBar, 26, 150, _PD_Max(1, Int(($g_iCW - 52) * $fProgress)), 4)
	GUICtrlSetState($g_idBarBg, $GUI_SHOW)
	GUICtrlSetState($g_idBar, $GUI_SHOW)
EndFunc

Func _PD_PanelFloorPaused($iGame, $iTotal)
	$g_bPausedLook = True
	_PD_FloorColour($PD_C_PAUSED)
	GUICtrlSetData($g_idChip, "")
	GUICtrlSetState($g_idBar, $GUI_HIDE)
	For $i = 0 To 6
		If $i < UBound($g_aLastArrows) Then
			_PD_SetTile($i, "tile_" & _PD_TileName($g_aLastArrows[$i]) & "_paused.png")
		Else
			_PD_SetTile($i, "tile_empty_paused.png")
		EndIf
	Next
	_PD_RepaintTiles()
	GUICtrlSetData($g_idBanner, "Paused in game " & $iGame & " of " & $iTotal & ". Click the game window to carry on (the missed round counts as a mistake).")
	GUICtrlSetState($g_idBanner, $GUI_SHOW)
EndFunc

Func _PD_SetIfChanged($id, $sText)
	If GUICtrlRead($id) <> $sText Then GUICtrlSetData($id, $sText)
EndFunc

Func _PD_Max($a, $b)
	Return $a > $b ? $a : $b
EndFunc

; ---- log ----

; Run lines get a HH:MM prefix. Detail lines only show when Details is on. Keeps the last 500 lines.
Func _PD_Log($sText, $bDetail = False)
	If $bDetail And Not $g_bDetails Then Return
	Local $s = $g_bRunning ? @HOUR & ":" & @MIN & " " & $sText : $sText
	$g_sLogText = _PD_TrimLines($g_sLogText = "" ? $s : $g_sLogText & @CRLF & $s, 500)
	GUICtrlSetData($g_idLog, $g_sLogText)
	Local $hLog = GUICtrlGetHandle($g_idLog)
	Local $iLen = StringLen($g_sLogText)
	_SendMessage($hLog, $EM_SETSEL, $iLen, $iLen)
	_SendMessage($hLog, $EM_SCROLLCARET, 0, 0)
EndFunc

Func _PD_LogCopy()
	ClipPut($g_sLogText)
EndFunc

; ---- events (set flags for the main loop; edits only while idle) ----

Func _PD_OnWorld()
	If $g_bRunning Then Return
	For $i = 0 To 4
		If @GUI_CtrlId = $g_aidWorlds[$i] Then $g_abWorlds[$i] = Not $g_abWorlds[$i]
	Next
	_PD_RedrawToggles()
EndFunc

Func _PD_OnSnack()
	If $g_bRunning Then Return
	For $i = 0 To 4
		If @GUI_CtrlId = $g_aidSnacks[$i] Then $g_abSnacks[$i] = Not $g_abSnacks[$i]
	Next
	_PD_RedrawToggles()
EndFunc

Func _PD_OnAdvanced()
	If $g_bRunning Then Return
	$g_bAdvanced = Not $g_bAdvanced
	_PD_LayoutNumbers()
EndFunc

Func _PD_OnRestore()
	If $g_bRunning Then Return
	Local $m = _PD_DefaultSettings()
	$m.Details = $g_bDetails
	_PD_PanelApply($m)
EndFunc

Func _PD_OnDetails()
	$g_bDetails = Not $g_bDetails
	_PD_LayoutNumbers()
EndFunc

Func _PD_OnGo()
	If $g_bRunning Then
		$g_bStopRequested = True
	Else
		$g_bStartRequested = True
	EndIf
EndFunc

Func _PD_OnSnap()
	If Not $g_bRunning Then $g_bSnapRequested = True
EndFunc

Func _PD_OnStopKey()
	$g_bStopRequested = True
EndFunc

Func _PD_OnClose()
	$g_bStopRequested = True
	$g_bQuitRequested = True
EndFunc
