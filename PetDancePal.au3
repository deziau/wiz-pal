#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_Icon=assets\icon.ico
#AutoIt3Wrapper_Outfile_x64=PetDancePal.exe
#AutoIt3Wrapper_UseX64=y
#AutoIt3Wrapper_Res_Description=Pet Dance Pal
#AutoIt3Wrapper_Res_Fileversion=2.0.0.0
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****

#cs ----------------------------------------------------------------------------
 Pet Dance Pal 2.0 - a Pet Dance helper for Wizard101.
 Started as W101 PD Script by Austin Webber (originally by Zachary King), MIT licence.
 Game settings needed: resolution 800x600, UI size huge, texture detail high, hardware cursor on,
 brightness max, particles max, shadows on, classic mode on.
 Command line: --demo plays a simulated run that never touches the game.
#ce ----------------------------------------------------------------------------

#include <Misc.au3>
#include <WinAPISys.au3>
#include <WindowsConstants.au3>
#include "src\Settings.au3"
#include "src\RunLogic.au3"
#include "src\Panel.au3"
#include "src\Demo.au3"
#include "src\Engine.au3"

Opt("GUIOnEventMode", 1)

If _Singleton("PetDancePal", 1) = 0 Then
	WinActivate($PD_TITLE)
	Exit
EndIf

Global Const $PD_INI = @ScriptDir & "\PetDancePal.ini"
Global Const $PD_OLD_INI = @ScriptDir & "\PetDanceScript.ini"
Global $g_bDemo = ($CmdLine[0] >= 1 And $CmdLine[1] = "--demo")
Global $g_bUserMoved = False

_PD_MigrateIni($PD_OLD_INI, $PD_INI)
Global $g_mSettings = _PD_LoadSettings($PD_INI)
_PD_BuildPanel()
_PD_PanelApply($g_mSettings)
_PD_PlacePanel()
GUIRegisterMsg(0x0232, "_PD_OnExitSizeMove") ; WM_EXITSIZEMOVE: the user dragged the panel
GUISetState(@SW_SHOW, $g_hGUI)
_PD_Log("Settings loaded. Q stops an active run.")
If $g_mSettings.LastRun <> "" Then _PD_Log("Last run (" & $g_mSettings.LastRun & ")")
If $g_bDemo Then _PD_Log("Demo mode: runs are simulated and never touch the game.")
_PD_RefreshStatus()
AdlibRegister("_PD_RefreshStatus", 1000)

While 1
	If $g_bQuitRequested Then _PD_Quit()
	If $g_bStartRequested Then
		$g_bStartRequested = False
		_PD_StartRun()
	EndIf
	If $g_bSnapRequested Then
		$g_bSnapRequested = False
		_PD_SnapGame()
	EndIf
	Sleep(50)
WEnd

Func _PD_StartRun()
	_PD_CollectSettings()
	_PD_SaveAll()
	Local $m = $g_mSettings
	If UBound(_PD_PickedIndexes($m.Worlds)) = 0 Then
		_PD_Log("Pick at least one world to dance in.")
		Return
	EndIf
	AdlibUnRegister("_PD_RefreshStatus")
	$g_bStopRequested = False
	_PD_PanelLock(True)
	HotKeySet("q", "_PD_OnStopKey")
	Local $mRes = $g_bDemo ? _PD_Demo($m) : _PD_Run($m)
	HotKeySet("q")
	Local $sSum = _PD_TallySummary($mRes.Tally, $g_bDemo ? 2 : $m.Games)
	Switch $mRes.Ending
		Case "finished"
			_PD_Log("Finished: " & $sSum)
			_WinAPI_MessageBeep(0)
		Case "stopped"
			_PD_Log("Stopped by you: " & $sSum)
		Case Else
			_PD_Log("Stopped: " & $mRes.Reason & ". " & $sSum)
			_WinAPI_MessageBeep(0x30)
	EndSwitch
	_PD_PanelLock(False)
	_PD_PanelSetCurrent(-1, -1)
	$g_mSettings.LastRun = @MDAY & "/" & @MON & " " & @HOUR & ":" & @MIN & " - " & $sSum
	_PD_SaveAll()
	$g_bStopRequested = False
	_PD_RefreshStatus()
	AdlibRegister("_PD_RefreshStatus", 1000)
EndFunc

; Copies the panel's values into $g_mSettings, keeping position and last-run info.
Func _PD_CollectSettings()
	Local $m = _PD_PanelRead()
	$g_mSettings.Worlds = $m.Worlds
	$g_mSettings.Snacks = $m.Snacks
	$g_mSettings.Games = $m.Games
	$g_mSettings.LagTimer = $m.LagTimer
	$g_mSettings.Tolerance = $m.Tolerance
	$g_mSettings.Details = $m.Details
	$g_mSettings.Advanced = $m.Advanced
EndFunc

Func _PD_SaveAll()
	If $g_bUserMoved Then
		Local $a = WinGetPos($g_hGUI)
		If IsArray($a) Then
			$g_mSettings.PanelX = $a[0]
			$g_mSettings.PanelY = $a[1]
		EndIf
	EndIf
	_PD_SaveSettings($PD_INI, $g_mSettings)
EndFunc

Func _PD_WorkArea()
	Local $t = _WinAPI_GetWorkArea()
	Local $a[4] = [DllStructGetData($t, "Left"), DllStructGetData($t, "Top"), DllStructGetData($t, "Right"), DllStructGetData($t, "Bottom")]
	Return $a
EndFunc

; Saved position if the user dragged the panel before, else beside the game, else centred.
Func _PD_PlacePanel()
	Local $aArea = _PD_WorkArea(), $aXY
	If $g_mSettings.PanelX <> "" And $g_mSettings.PanelY <> "" Then
		$aXY = _PD_ClampToArea($g_mSettings.PanelX, $g_mSettings.PanelY, 440, 600, $aArea)
		$g_bUserMoved = True
	ElseIf WinExists($PD_GAME_WINDOW) Then
		$aXY = _PD_PanelSpot(WinGetPos($PD_GAME_WINDOW), 440, 600, $aArea)
	Else
		Return
	EndIf
	WinMove($g_hGUI, "", $aXY[0], $aXY[1])
EndFunc

Func _PD_RefreshStatus()
	Local $bExists = WinExists($PD_GAME_WINDOW)
	Local $aPos = 0, $aClient = 0
	If $bExists Then
		Local $h = WinGetHandle($PD_GAME_WINDOW)
		$aPos = WinGetPos($h)
		$aClient = WinGetClientSize($h)
	EndIf
	_PD_PanelSetGameStatus(_PD_ClassifyGame($bExists, $aPos, $aClient))
EndFunc

Func _PD_SnapGame()
	If WinExists($PD_GAME_WINDOW) Then WinMove($PD_GAME_WINDOW, "", 0, 0)
	If Not $g_bUserMoved Then _PD_PlacePanel()
	_PD_RefreshStatus()
EndFunc

Func _PD_OnExitSizeMove($hWnd, $iMsg, $wParam, $lParam)
	#forceref $iMsg, $wParam, $lParam
	If $hWnd = $g_hGUI Then $g_bUserMoved = True
	Return $GUI_RUNDEFMSG
EndFunc

Func _PD_Quit()
	AdlibUnRegister("_PD_RefreshStatus")
	_PD_CollectSettings()
	_PD_SaveAll()
	_PD_PanelShutdown()
	Exit
EndFunc
