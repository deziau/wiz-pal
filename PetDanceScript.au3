#Region ;**** Directives created by AutoIt3Wrapper_GUI ****
#AutoIt3Wrapper_Icon=W101.ico
#AutoIt3Wrapper_Outfile_x64=PetDanceScript.exe
#AutoIt3Wrapper_UseX64=y
#EndRegion ;**** Directives created by AutoIt3Wrapper_GUI ****

#cs ----------------------------------------------------------------------------

 AutoIt Version: 3.3.14.5
 Author:         Austin Webber (prev. by Zachary King) https://github.com/austindwebber

 Script Function:
	Wizard101 Automatic Pet Dance Game.

	Settings need to be:
	 Resolution 800x600
	 UI Size HUGE
	 Texture Detail HIGH
	 Hardware Cursor ON
	 Brightness MAX
	 Particles MAX
	 Shadows ON
	 Classic Mode ON


#ce ----------------------------------------------------------------------------

#include <Array.au3>
#include <ButtonConstants.au3>
#include <ComboConstants.au3>
#include <EditConstants.au3>
#include <GUIConstantsEx.au3>
#include <StaticConstants.au3>
#include <WindowsConstants.au3>
#include <AutoItConstants.au3>
#include <MsgBoxConstants.au3>

Global Const $GameWindow = "[CLASS:Wizard Graphical Client]"
Global Const $MoveTimeout = 15000 ;ms with no arrow seen before giving up
Global Const $IniFile = StringTrimRight(@ScriptFullPath, 4) & ".ini" ;PetDanceScript.ini next to the script/exe
Global $StopRequested = False

Global $LocationsArray[5] = []
Global $SnacksArray[5] = []

Global $Snack1Coords[1] = [175]
Global $Snack2Coords[1] = [288]
Global $Snack3Coords[1] = [406]
Global $Snack4Coords[1] = [516]
Global $Snack5Coords[1] = [634]
Global $TempSnackCoords[0] = []

Global $WizardCityCoords[1] = [174]
Global $KrokotopiaCoords[1] = [287]
Global $MarleyBoneCoords[1] = [402]
Global $MooshuCoords[1] = [516]
Global $DragonspyreCoords[1] = [631]
Global $TempLocationCoords[0] = []
Global $numOfGames =0
Global $LagTimer=4500
#Region ### START Koda GUI section ### Form=c:\users\admin\desktop\autoit\form1.kxf
Global $PDGUI = GUICreate("W101 PD", 242, 230, -1, -1)
Global $Start = GUICtrlCreateButton("Start", 9, 200, 225, 25)
Global $Locations = GUICtrlCreateLabel("Locations to Farm:", 8, 8, 91, 17)
GUICtrlSetFont(-1, 8, 400, 4, "MS Sans Serif")
Global $WizardCity = GUICtrlCreateCheckbox("Wizard City", 16, 24, 73, 17)
GUICtrlSetState(-1, $GUI_CHECKED)
Global $Krokotopia = GUICtrlCreateCheckbox("Krokotopia", 16, 40, 73, 17)
Global $Marleybone = GUICtrlCreateCheckbox("Marleybone", 16, 56, 73, 17)
Global $Mooshu = GUICtrlCreateCheckbox("Mooshu", 16, 72, 57, 17)
Global $Dragonspyre = GUICtrlCreateCheckbox("Dragonspyre", 16, 88, 81, 17)
Global $Label1 = GUICtrlCreateLabel("Pet Snacks to Feed:", 136, 8, 101, 17)
GUICtrlSetFont(-1, 8, 400, 4, "MS Sans Serif")
Global $S1 = GUICtrlCreateCheckbox("Snack 1", 152, 24, 57, 17)
GUICtrlSetState(-1, $GUI_CHECKED)
Global $S2 = GUICtrlCreateCheckbox("Snack 2", 152, 40, 57, 17)
Global $S3 = GUICtrlCreateCheckbox("Snack 3", 152, 56, 57, 17)
Global $S4 = GUICtrlCreateCheckbox("Snack 4", 152, 72, 57, 17)
Global $S5 = GUICtrlCreateCheckbox("Snack 5", 152, 88, 57, 17)
Global $Games = GUICtrlCreateInput("", 8, 138, 89, 21, BitOR($ES_AUTOHSCROLL, $ES_NUMBER))
GUICtrlSetTip(-1, "Amount of Games")
Global $Lagometer = GUICtrlCreateInput("4500",8,177,89,21, BitOR($ES_AUTOHSCROLL, $ES_NUMBER))
GUICtrlSetBkColor(-1, 0xFFFFFF)
GUICtrlSetTip(-1, "Milliseconds to wait for loading after each game")
Global $Label2 = GUICtrlCreateLabel("Amount of Games:", 8, 120, 91, 17)
GUICtrlSetFont(-1, 8, 400, 4, "MS Sans Serif")
Global $Label3 = GUICtrlCreateLabel("Color Tolerance:", 141, 120, 82, 17)
GUICtrlSetFont(-1, 8, 400, 4, "MS Sans Serif")
Global $Label4 = GUICtrlCreateLabel("Lag-o-meter:", 8, 160, 91, 17)
GUICtrlSetFont(-1, 8, 400, 4, "MS Sans Serif")
Global $comboBox = GUICtrlCreateCombo("", 136, 138, 89, 21, BitOR($CBS_DROPDOWN,$CBS_AUTOHSCROLL))
GUICtrlSetData(-1, "10|15", "15")
GUISetState(@SW_SHOW)
#EndRegion ### END Koda GUI section ###

;Checkboxes saved to the INI file, with their key names
Global $SettingChecks[10][2] = [[$WizardCity, "WizardCity"], [$Krokotopia, "Krokotopia"], [$Marleybone, "Marleybone"], _
		[$Mooshu, "Mooshu"], [$Dragonspyre, "Dragonspyre"], [$S1, "Snack1"], [$S2, "Snack2"], [$S3, "Snack3"], [$S4, "Snack4"], [$S5, "Snack5"]]
_LoadSettings()

While 1
	$nMsg = GUIGetMsg()
	Switch $nMsg
		Case $GUI_EVENT_CLOSE
			Exit
		Case $Start ;Gather data entered from GUI and launch program
			_FixInputs()
			_SaveSettings()
			Global $LocationsArray[5] = []
			Global $SnacksArray[5] = []
			Global $TempSnackCoords[0] = []
			Global $TempLocationCoords[0] = []

			If (GUICtrlRead($WizardCity) = 1) Then
				$LocationsArray[0] = 1
				_ArrayAdd($TempLocationCoords, $WizardCityCoords)
			Else
				$LocationsArray[0] = 0
			EndIf
			If (GUICtrlRead($Krokotopia) = 1) Then
				$LocationsArray[1] = 1
				_ArrayAdd($TempLocationCoords, $KrokotopiaCoords)
			Else
				$LocationsArray[1] = 0
			EndIf
			If (GUICtrlRead($Marleybone) = 1) Then
				$LocationsArray[2] = 1
				_ArrayAdd($TempLocationCoords, $MarleyBoneCoords)
			Else
				$LocationsArray[2] = 0
			EndIf
			If (GUICtrlRead($Mooshu) = 1) Then
				$LocationsArray[3] = 1
				_ArrayAdd($TempLocationCoords, $MooshuCoords)
			Else
				$LocationsArray[3] = 0
			EndIf
			If (GUICtrlRead($Dragonspyre) = 1) Then
				$LocationsArray[4] = 1
				_ArrayAdd($TempLocationCoords, $DragonspyreCoords)
			Else
				$LocationsArray[4] = 0
			EndIf
			If (GUICtrlRead($S1) = 1) Then
				$SnacksArray[0] = 1
				_ArrayAdd($TempSnackCoords, $Snack1Coords)
			Else
				$SnacksArray[0] = 0
			EndIf
			If (GUICtrlRead($S2) = 1) Then
				$SnacksArray[1] = 1
				_ArrayAdd($TempSnackCoords, $Snack2Coords)
			Else
				$SnacksArray[1] = 0
			EndIf
			If (GUICtrlRead($S3) = 1) Then
				$SnacksArray[2] = 1
				_ArrayAdd($TempSnackCoords, $Snack3Coords)
			Else
				$SnacksArray[2] = 0
			EndIf
			If (GUICtrlRead($S4) = 1) Then
				$SnacksArray[3] = 1
				_ArrayAdd($TempSnackCoords, $Snack4Coords)
			Else
				$SnacksArray[3] = 0
			EndIf
			If (GUICtrlRead($S5) = 1) Then
				$SnacksArray[4] = 1
				_ArrayAdd($TempSnackCoords, $Snack5Coords)
			Else
				$SnacksArray[4] = 0
			EndIf
			$LagTimer = Number(GUICtrlRead($Lagometer))
			;Handle if the user checks no boxes
			Local $Amount1 = UBound($TempSnackCoords)
			Local $Amount2 = UBound($TempLocationCoords)
			if ($Amount1 <= 0) Then
				$SnacksArray[0] = 0
				_ArrayAdd($TempSnackCoords, $Amount1)
			EndIf
			if ($Amount2 <= 0) Then
				$LocationsArray[0] = 1
				_ArrayAdd($TempLocationCoords, $WizardCityCoords)
			EndIf

			;Read Amount of Games
			Global $numOfGames = Number(GUICtrlRead($Games))

			;Read Tolerance
			Global $Tolerance = Number(GUICtrlRead($comboBox))

			GUISetState(@SW_HIDE)
			Dance()
			GUISetState(@SW_SHOW)
	EndSwitch
WEnd

Func Dance()
	If Not WinExists($GameWindow) Then
		MsgBox($MB_ICONWARNING, "W101 PD", "Wizard101 is not running. Open the game, stand on the Pet Dance spiral, then press Start.")
		Return
	EndIf
	$StopRequested = False
	HotKeySet("q", "_Stop") ;Only bound while running, so 'q' works normally afterwards
	Local $Result = String(_RunGames()) ;String() so a plain Return (0) can't match "timeout" in the Switch below
	HotKeySet("q")
	ProgressOff()
	;Messages are shown only after the progress window is gone, so it can't cover them
	Switch $Result
		Case "timeout"
			MsgBox($MB_ICONWARNING, "W101 PD", "No dance moves seen for " & $MoveTimeout / 1000 & " seconds, so the run was stopped." & @CRLF & @CRLF & _
					"Check your game settings match the README, or try a higher Color Tolerance.")
		Case "nofocus"
			MsgBox($MB_ICONWARNING, "W101 PD", "Couldn't bring Wizard101 to the front. Click on the game window once, then press Start again.")
		Case "closed"
			MsgBox($MB_ICONWARNING, "W101 PD", "Wizard101 was closed, so the run was stopped.")
	EndSwitch
EndFunc

;Plays the games. Returns "" when finished or stopped with 'q', otherwise a reason for Dance() to report.
Func _RunGames()
Local $hGame = WinGetHandle($GameWindow)
If @error Then Return "closed"
If BitAND(WinGetState($hGame), $WIN_STATE_MINIMIZED) Then WinSetState($hGame, "", @SW_RESTORE)
WinActivate($hGame)
If Not WinWaitActive($hGame, "", 5) Then Return "nofocus"
Local $Loop = 1
WinMove($hGame,"", 0, 0)
Local $ClientPos = WinGetPos($hGame)
If @error Or Not IsArray($ClientPos) Then Return "closed"
;Progress window goes beside the game (or below it on narrow screens) so it never sits over a button the script clicks
Local $PX = $ClientPos[2] + 10, $PY = 0
If $PX + 320 > @DesktopWidth Then
	$PX = 0
	$PY = $ClientPos[3] + 10
EndIf
ProgressOn("", "Amount of Games", "", $PX, $PY, $DLG_NOTITLE) ;Create Progress Bar
Local $x = 0 ;Current index in $TempSnackCoords
Local $y = 0 ;Current index in $TempLocationCoords
While $Loop <= $numOfGames
	If $StopRequested Then Return ""
	If Not WinExists($hGame) Then Return "closed"
	ConsoleWrite("$numOfGames: "&$numOfGames&@CRLF)
	ConsoleWrite("$Loop: "&$Loop&@CRLF)
   ProgressSet(0, 0 & "%  (press 'q' to stop)", "Amount of Games: " & $Loop & "/" & $numOfGames) ;Progress Bar Update
   Send("x")
   If Not _Wait(300) Then Return
   if ($y == UBound($TempLocationCoords)) Then ;Reset Index
		$y = 0
   EndIf
   MouseClick("Left", $ClientPos[0] + $TempLocationCoords[$y], $ClientPos[1] + 490) ;Begin Game
   $y = $y + 1 ;Increment Index
   MouseClick("Left", $ClientPos[0] + 627, $ClientPos[1] + 588)
   ConsoleWrite("Game Starting... "&@CRLF)
   If Not _Wait(1590) Then Return ;Allow for page turn animation
   For $Round = 2 to 6
	  Local $MoveArray[7] ;Fresh each round; round 6 has 7 moves
	  Local $Moves = 0
	  Local $ReadTimer = TimerInit()
	  ;Get Moves
	  While $Moves <= $Round
		 If $StopRequested Then Return
		 If TimerDiff($ReadTimer) > $MoveTimeout Then
			ConsoleWrite(@CRLF & "No moves detected, stopping." & @CRLF)
			Return "timeout"
		 EndIf
		 PixelSearch($ClientPos[0] + 404, $ClientPos[1] + 547, $ClientPos[0] + 404, $ClientPos[1] + 547, 0xCAC375, $Tolerance)
		 If Not(@error) Then
			;Up or Down
			PixelSearch($ClientPos[0] + 404, $ClientPos[1] + 580, $ClientPos[0] + 404, $ClientPos[1] + 580, 0x877710, $Tolerance)
			If Not(@Error) Then
			   ConsoleWrite("UP, ")
			   $MoveArray[$Moves] = "Up"
			Else
			   ConsoleWrite("DOWN, ")
			   $MoveArray[$Moves] = "Down"
			EndIf
			$Moves = $Moves + 1
			$ReadTimer = TimerInit()
			Sleep(200)
			ContinueLoop ;Re-check the move count before reading another arrow
		 EndIf
		 PixelSearch($ClientPos[0] + 393, $ClientPos[1] + 562, $ClientPos[0] + 393, $ClientPos[1] + 562, 0xCBBE33, $Tolerance)
		 If Not(@error) Then
			;Left or Right
			PixelSearch($ClientPos[0] + 425, $ClientPos[1] + 560, $ClientPos[0] + 425, $ClientPos[1] + 560, 0xC2B71C, $Tolerance)
			If Not(@Error) Then
			   ConsoleWrite("LEFT, ")
			   $MoveArray[$Moves] = "Left"
			Else
			   ConsoleWrite("RIGHT, ")
			   $MoveArray[$Moves] = "Right"
			EndIf
			$Moves = $Moves + 1
			$ReadTimer = TimerInit()
			Sleep(200)
			ContinueLoop
		 EndIf
		 Sleep(10) ;Don't spin the CPU while waiting for the next arrow
	  WEnd
	  ;Execute Moves
	  If Not _Wait(500) Then Return
	  ConsoleWrite(@CRLF)
	  For $i = 0 to $Moves - 1
		 If $StopRequested Then Return
		 If $MoveArray[$i] == "Down" Then
			ConsoleWrite("Sending Down, ")
			Send("s")
			Sleep(250)
		 ElseIf $MoveArray[$i] == "Up" Then
			ConsoleWrite("Sending Up, ")
			Send("w")
			Sleep(250)
		 ElseIf $MoveArray[$i] == "Right" Then
			ConsoleWrite("Sending Right, ")
			Send("d")
			Sleep(250)
		 ElseIf $MoveArray[$i] == "Left" Then
			ConsoleWrite("Sending Left, ")
			Send("a")
			Sleep(250)
		 EndIf
	  Next
	  ProgressSet((($Round - 1) * 20), (($Round - 1) * 20) & "%  (press 'q' to stop)",  "Amount of Games: " & $Loop & "/" & $numOfGames)
   Next
   If Not _Wait(2500) Then Return ;Wait for loading
   MouseClick("Left", $ClientPos[0] + 620, $ClientPos[1] + 588) ;Next
   If Not _Wait(100) Then Return
   if ($x == UBound($TempSnackCoords)) Then ;Reset Index
		$x = 0
	EndIf
   ConsoleWrite($x)
	if ($TempSnackCoords[0] <= 0) Then
	Else
		MouseClick("Left", $ClientPos[0] + $TempSnackCoords[$x], $ClientPos[1] + 480) ;Snack Select
		$x = $x + 1
		MouseClick("Left", $ClientPos[0] + 620, $ClientPos[1] + 588);Feed Pet
	EndIf
   MouseClick("Left", $ClientPos[0] + 184, $ClientPos[1] + 588) ;Exit
   If Not _Wait($LagTimer) Then Return ;Wait for loading
   $Loop = $Loop + 1
WEnd
ProgressSet(100, "Done!", "Complete")
EndFunc

Func _Stop()
	$StopRequested = True ;Run stops at its next check and returns to the panel
EndFunc

;Sleep that ends early when 'q' is pressed. Returns False if the run should stop.
Func _Wait($ms)
	Local $t = TimerInit()
	While TimerDiff($t) < $ms
		If $StopRequested Then Return False
		Sleep(50)
	WEnd
	Return Not $StopRequested
EndFunc

;Reset any box holding something that isn't a plain whole number (e.g. pasted "4,500"), so bad values are never used or saved
Func _FixInputs()
	Local $v = StringStripWS(GUICtrlRead($Games), 3)
	GUICtrlSetData($Games, (StringIsDigit($v) And Number($v) >= 1) ? Number($v) : 1)
	$v = StringStripWS(GUICtrlRead($Lagometer), 3)
	GUICtrlSetData($Lagometer, StringIsDigit($v) ? Number($v) : 4500)
	$v = StringStripWS(GUICtrlRead($comboBox), 3)
	If Not StringIsDigit($v) Or Number($v) > 255 Then GUICtrlSetData($comboBox, "|10|15", "15")
EndFunc

Func _LoadSettings()
	If Not FileExists($IniFile) Then Return
	For $i = 0 To UBound($SettingChecks) - 1
		GUICtrlSetState($SettingChecks[$i][0], (IniRead($IniFile, "Settings", $SettingChecks[$i][1], 0) = 1) ? $GUI_CHECKED : $GUI_UNCHECKED)
	Next
	GUICtrlSetData($Games, IniRead($IniFile, "Settings", "Games", ""))
	GUICtrlSetData($Lagometer, IniRead($IniFile, "Settings", "LagTimer", "4500"))
	Local $Tol = IniRead($IniFile, "Settings", "Tolerance", "15")
	;Leading "|" replaces the list; add the saved value if the user typed a custom one
	GUICtrlSetData($comboBox, "|10|15" & (($Tol = "10" Or $Tol = "15") ? "" : "|" & $Tol), $Tol)
EndFunc

Func _SaveSettings()
	For $i = 0 To UBound($SettingChecks) - 1
		IniWrite($IniFile, "Settings", $SettingChecks[$i][1], (GUICtrlRead($SettingChecks[$i][0]) = $GUI_CHECKED) ? 1 : 0)
	Next
	IniWrite($IniFile, "Settings", "Games", GUICtrlRead($Games))
	IniWrite($IniFile, "Settings", "LagTimer", GUICtrlRead($Lagometer))
	IniWrite($IniFile, "Settings", "Tolerance", GUICtrlRead($comboBox))
EndFunc
