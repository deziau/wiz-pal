#include-once
; Wiz Pal game engine (Pet Dance): everything that touches the game window.
; Pixel offsets, colours, click points and timings are unchanged from 1.5.1, relative to the game window's
; outer top-left with the window at (0,0) and an 800x600 client area.
#include <AutoItConstants.au3>
#include "RunLogic.au3"
#include "Screens.au3"
#include "Panel.au3"

Global Const $PD_ARROW_GAP_WAIT = True ; confirmed in game 2026-12-09: identical arrows are ~450 ms apart with the indicator dark in between,
; while one arrow's flash briefly reads as the opposite direction (Up then Down) - so wait for dark, never a fixed time
Global Const $PD_LOCATION_X[5] = [174, 287, 402, 516, 631] ; world buttons, y 490
Global Const $PD_SNACK_X[5] = [175, 288, 406, 516, 634] ; snack slots, y 480
Global Const $PD_MOVE_TIMEOUT = 15000 ; no arrow seen for this long = the game isn't running the dance
Global Const $PD_ROUNDS = 5 ; rounds of 3, 4, 5, 6 and 7 arrows

Global $g_hGame = 0, $g_iTol = 15
Global $g_iShowGame = 1, $g_iShowTotal = 1, $g_sShowWorld = "", $g_mShowTally = _PD_NewTally()

; Plays the games. Returns a map: Tally, Ending ("finished" | "stopped" | "error"), Reason.
Func _PD_Run($mSettings)
	Local $mTally = _PD_NewTally()
	Local $sReason = _PD_RunGames($mSettings, $mTally)
	Local $mRes[]
	$mRes.Tally = $mTally
	$mRes.Reason = $sReason
	If $sReason = "" Then
		$mRes.Ending = "finished"
	ElseIf $sReason = "stopped" Then
		$mRes.Ending = "stopped"
	Else
		$mRes.Ending = "error"
	EndIf
	Return $mRes
EndFunc

; "" when every game ran, "stopped" when the user stopped, otherwise why the run ended.
Func _PD_RunGames($m, ByRef $mTally)
	Local $aW = _PD_PickedIndexes($m.Worlds), $aS = _PD_PickedIndexes($m.Snacks), $iW = 0, $iS = 0, $aNone[0]
	$g_iTol = $m.Tolerance
	_PD_LoadScreenSignatures()
	$g_iShowTotal = $m.Games
	$g_iShowGame = 1
	$g_sShowWorld = $PD_WORLD_NAMES[$aW[0]]
	$g_mShowTally = $mTally
	_PD_Show("Starting", $aNone, -1, 0)

	$g_hGame = WinGetHandle($PD_GAME_WINDOW)
	If @error Then Return "Wizard101 isn't running"
	If BitAND(WinGetState($g_hGame), $WIN_STATE_MINIMIZED) Then WinSetState($g_hGame, "", @SW_RESTORE)
	WinActivate($g_hGame)
	If Not WinWaitActive($g_hGame, "", 5) Then Return "couldn't bring Wizard101 to the front"
	WinMove($g_hGame, "", 0, 0)
	Local $aPos = WinGetPos($g_hGame)
	If @error Or Not IsArray($aPos) Then Return "Wizard101 was closed"
	$g_aGamePos = $aPos
	Local $sKind = _PD_ClassifyGame(True, $aPos, WinGetClientSize($g_hGame))
	_PD_PanelSetGameStatus($sKind)
	If $sKind = "size" Then Return "the game window isn't 800" & ChrW(0xD7) & "600"
	_PD_PanelDock($aPos)

	For $g = 1 To $m.Games
		If $g_bStopRequested Then Return "stopped"
		If Not WinExists($g_hGame) Then Return "Wizard101 was closed"
		Local $iWorld = $aW[$iW], $iSnack = UBound($aS) ? $aS[$iS] : -1
		$g_iShowGame = $g
		$g_sShowWorld = $PD_WORLD_NAMES[$iWorld]
		$g_mShowTally = $mTally
		_PD_PanelSetCurrent($iWorld, $iSnack)
		_PD_Log("Game " & $g & ", " & $g_sShowWorld & ": dancing" & ChrW(0x2026))

		Local $sSnackNote = ""
		Local $sOutcome = _PD_PlayGame($m, $iWorld, $iSnack, $sSnackNote)
		If $sOutcome = "closed" Then Return "Wizard101 was closed"
		Local $sReason = ""
		If StringLeft($sOutcome, 7) = "failed:" Then
			$sReason = StringTrimLeft($sOutcome, 7)
			$sOutcome = "failed"
		ElseIf StringLeft($sOutcome, 8) = "blocked:" Then
			$sReason = StringTrimLeft($sOutcome, 8)
			$sOutcome = "blocked"
		ElseIf $sOutcome = "interrupted" Then
			$sReason = "interrupted"
		ElseIf $sOutcome = "lost" Then
			$sReason = "the pet didn't improve"
		EndIf
		; seen in game: a game being closed shows black while it shuts down, so a failure may really be a close
		If ($sOutcome = "failed" Or $sOutcome = "blocked") And WinWaitClose($g_hGame, "", 2) Then Return "Wizard101 was closed"
		Switch $sOutcome
			Case "done"
				_PD_Log("Game " & $g & ", " & $g_sShowWorld & ": done" & $sSnackNote)
			Case "stopped"
				_PD_Log("Game " & $g & ", " & $g_sShowWorld & ": stopped")
			Case Else
				_PD_Log("Game " & $g & ", " & $g_sShowWorld & ": failed (" & $sReason & ")" & $sSnackNote)
		EndSwitch
		; No screen signatures are known before the in-game capture session, so after a real failure the
		; engine can't tell which screen it is on: it stops rather than click where Next, Feed and Play overlap.
		_PD_MouseAside()
		Switch _PD_AfterGame($mTally, $sOutcome, _PD_ScreenSeen("world"))
			Case "stop"
				Return "stopped"
			Case "autostop"
				Return "3 games failed in a row (" & $sReason & ")"
			Case "blind-stop"
				Return $sReason & "; stopped so it doesn't click on a screen it doesn't recognise"
			Case "blocked-stop"
				Return $sReason
		EndSwitch
		$g_mShowTally = $mTally
		$iW = _PD_NextIndex($iW, UBound($aW))
		If UBound($aS) Then $iS = _PD_NextIndex($iS, UBound($aS))
	Next
	Return ""
EndFunc

; One game. Returns "done" | "interrupted" | "lost" (game flow finished on "Try harder!") | "stopped" | "closed"
;   | "failed:<reason>" | "blocked:<reason>".
Func _PD_PlayGame($m, $iWorld, $iSnack, ByRef $sSnackNote)
	Local $aNone[0], $aArrows[0], $bInterrupted = False, $r
	Local $aLoc = [$PD_LOCATION_X[$iWorld], 490], $aPlay = [627, 588], $aNext = [620, 588], $aExit = [184, 588]

	_PD_Show("Opening the dance", $aNone, -1, 0)
	$r = _PD_OpenDanceMenu()
	If $r <> "ok" Then Return $r
	$r = _PD_GameInput("click", $aLoc)
	If $r <> "ok" Then Return $r
	$r = _PD_GameInput("click", $aPlay)
	If $r <> "ok" Then Return $r
	If Not _PD_Wait(1590) Then Return "stopped" ; page turn animation

	; Normal play: round r shows r+2 arrows. After a mistake (a pause mid-round) the game carries on but may
	; repeat a round (seen in game), so from then on each sequence is read until the game goes quiet, and the
	; game is played until its results screen shows (it ends with "Try harder!" after more mistakes).
	Local $iRound = 0, $iMaxRounds = $PD_ROUNDS
	While $iRound < $iMaxRounds
		$iRound += 1
		Local $iExpected = $bInterrupted ? 0 : $iRound + 2
		Local $sRead = _PD_ReadArrows($iRound, $iExpected, $aArrows)
		Switch $sRead
			Case "stopped", "closed"
				Return $sRead
			Case "timeout"
				Return $bInterrupted ? "failed:interrupted" : "failed:no arrows seen"
			Case "results"
				ExitLoop
			Case "paused"
				$bInterrupted = True
				$iMaxRounds = 12
				ContinueLoop
		EndSwitch
		Local $n = UBound($aArrows), $sGlyphs = ""
		For $k = 0 To $n - 1
			$sGlyphs &= " " & _PD_ArrowGlyph($aArrows[$k])
		Next
		_PD_Log("Round " & $iRound & " read:" & $sGlyphs, True)

		_PD_Show("Playing round " & $iRound, $aArrows, 0, $iRound)
		If Not _PD_Wait(500) Then Return "stopped"
		For $k = 0 To $n - 1
			_PD_Show("Playing round " & $iRound, $aArrows, $k, $iRound)
			$r = _PD_GameInput("key", _PD_ArrowKey($aArrows[$k]), $iRound)
			If $r = "paused" Then ExitLoop ; this round is missed; the game carries on
			If $r <> "ok" Then Return $r
			If Not _PD_Wait(250) Then Return "stopped"
		Next
		If $r = "paused" Then
			$bInterrupted = True
			$iMaxRounds = 12
			ContinueLoop
		EndIf
		_PD_Show("Playing round " & $iRound, $aArrows, $n, $iRound) ; whole round played
	WEnd

	_PD_Show("Waiting for results", $aArrows, UBound($aArrows), $PD_ROUNDS)
	Local $bLost = False
	Switch _PD_AwaitScreen("results|fail", 10000, 2500)
		Case "stopped"
			Return "stopped"
		Case "timeout"
			Return "failed:results screen didn't appear"
		Case "seen"
			$bLost = _PD_ScreenSeen("fail") ; "Try harder! Your pet has not improved"
			If Not _PD_Wait(400) Then Return "stopped" ; the results panel fades in
	EndSwitch
	$r = _PD_GameInput("click", $aNext)
	If $r <> "ok" Then Return $r
	If Not _PD_Wait(100) Then Return "stopped"
	If $iSnack >= 0 Then
		_PD_Show("Feeding snack", $aArrows, UBound($aArrows), $PD_ROUNDS)
		Switch _PD_AwaitScreen("snacks", 5000, 0)
			Case "stopped"
				Return "stopped"
			Case "timeout"
				Return "failed:snack screen didn't appear"
			Case "seen"
				If Not _PD_Wait(200) Then Return "stopped"
		EndSwitch
		$r = _PD_FeedSnack($iSnack, $sSnackNote)
		If $r <> "ok" Then Return $r
	EndIf
	_PD_Show("Leaving", $aArrows, UBound($aArrows), $PD_ROUNDS)
	$r = _PD_GameInput("click", $aExit)
	If $r <> "ok" Then Return $r
	_PD_Show("Loading", $aArrows, UBound($aArrows), $PD_ROUNDS)
	If Not _PD_Wait($m.LagTimer) Then Return "stopped"
	If _PD_HasScreen("world") Then
		Switch _PD_AwaitScreen("world", 20000, 0)
			Case "stopped"
				Return "stopped"
			Case "timeout"
				Return "failed:didn't get back to the dance spiral"
		EndSwitch
	EndIf
	If $bInterrupted Then Return "interrupted"
	If $bLost Then Return "lost"
	Return "done"
EndFunc

; Reads one sequence into $aArrows: $iExpected arrows, or (0) until the game goes quiet - see _PD_SequenceDone.
; Returns "ok" | "timeout" | "stopped" | "closed" | "paused" | "results".
Func _PD_ReadArrows($iRound, $iExpected, ByRef $aArrows)
	Local $aRead[0], $t = TimerInit(), $tLost = 0, $bLost = False
	$aArrows = $aRead
	_PD_Show("Reading arrows, round " & $iRound, $aRead, -1, $iRound)
	While Not _PD_SequenceDone(UBound($aRead), $iExpected, TimerDiff($t))
		If $g_bStopRequested Then Return "stopped"
		If Not WinExists($g_hGame) Then Return "closed"
		; Keep reading through a short focus flicker (the game is still on screen, and a flash lasts only
		; 0.1-0.2 s); after the grace the game may be covered, so its pixels can't be trusted: pause.
		If WinActive($g_hGame) Then
			$bLost = False
		ElseIf Not $bLost Then
			$bLost = True
			$tLost = TimerInit()
		EndIf
		If _PD_FocusState(Not $bLost, $bLost ? TimerDiff($tLost) : 0) = "lost" Then
			Local $p = _PD_PauseUntilBack($iRound)
			If $p <> "ok" Then Return $p
			Return "paused"
		EndIf
		If TimerDiff($t) > $PD_MOVE_TIMEOUT Then Return "timeout"
		If _PD_ScreenSeen("results|fail") Then Return "results" ; the game ended: its text must never be read as arrows
		Local $sDir = _PD_ArrowNow()
		If $sDir <> "" Then
			ReDim $aRead[UBound($aRead) + 1]
			$aRead[UBound($aRead) - 1] = $sDir
			$aArrows = $aRead
			_PD_Show("Reading arrows, round " & $iRound, $aRead, -1, $iRound)
			$t = TimerInit()
			If $PD_ARROW_GAP_WAIT Then
				Switch _PD_WaitArrowGone($sDir)
					Case "stopped"
						Return "stopped"
					Case "stuck" ; not a dance arrow (they flash for 0.1-0.2 s): e.g. the yellow text of a results screen
						ReDim $aRead[UBound($aRead) - 1]
						$aArrows = $aRead
						Return "results"
				EndSwitch
			ElseIf Not _PD_Wait(200) Then
				Return "stopped"
			EndIf
			ContinueLoop
		EndIf
		Sleep(10)
	WEnd
	Return "ok"
EndFunc

; Presses X and waits for the world picker. Seen in game: X pressed just after arriving back on the spiral
; can be ignored, so while the game still shows the world, press X again (up to 3 tries, 1 s apart).
; Returns "ok" | "stopped" | "closed" | "paused" | "failed:<reason>" | "blocked:<reason>" (still in the world
; after 3 tries: something is in the way, e.g. the new-talents window when a pet grows up - seen in game).
Func _PD_OpenDanceMenu()
	For $iTry = 1 To 3
		Local $r = _PD_GameInput("key", "x")
		If $r <> "ok" Then Return $r
		_PD_MouseAside()
		Switch _PD_WaitScreen("location", 4000, 300)
			Case "stopped"
				Return "stopped"
			Case "fallback"
				Return "ok"
			Case "seen"
				If Not _PD_Wait(200) Then Return "stopped" ; let the menu finish opening
				Return "ok"
		EndSwitch
		If Not _PD_ScreenSeen("world") Or $iTry = 3 Then ExitLoop ; unknown screen: don't press X into it
		_PD_Log("Dance menu didn't open, pressing X again.", True)
		If Not _PD_Wait(1000) Then Return "stopped"
	Next
	_PD_Log("Screen check 'location': " & _PD_ScreenReport("location"))
	If _PD_ScreenSeen("world") Then Return "blocked:the dance menu didn't open - a window may be in the way (did your pet just grow up?). Close it and press Start again"
	Return "failed:the dance menu didn't open"
EndFunc

; Picks the snack, waits for Feed to light up (it is greyed out until a snack is picked: that grey is the
; "snacks" signature), clicks Feed and gives the pet time to eat. Sets $sSnackNote to what was confirmed.
; Returns "ok" | "stopped" | "closed" | "paused".
Func _PD_FeedSnack($iSnack, ByRef $sSnackNote)
	Local $aSnack = [$PD_SNACK_X[$iSnack], 480], $aFeed = [620, 588]
	Local $r = _PD_GameInput("click", $aSnack)
	If $r <> "ok" Then Return $r
	Local $t = TimerInit(), $bLit = False
	While TimerDiff($t) < 2000
		If $g_bStopRequested Then Return "stopped"
		If Not _PD_ScreenSeen("snacks") Then
			$bLit = True
			ExitLoop
		EndIf
		Sleep(50)
	WEnd
	If Not $bLit Then
		$sSnackNote = ", snack " & ($iSnack + 1) & " not fed (Feed didn't light up - is that slot empty?)"
		_PD_Log("Screen check 'Feed lit': " & _PD_ScreenReport("snacks"), True)
		Return "ok"
	EndIf
	If Not _PD_Wait(150) Then Return "stopped"
	$r = _PD_GameInput("click", $aFeed)
	If $r <> "ok" Then Return $r
	$sSnackNote = ", fed snack " & ($iSnack + 1)
	If Not _PD_Wait(1500) Then Return "stopped" ; let the pet eat before leaving
	Return "ok"
EndFunc

; The arrow being shown right now, read from 1.5.1's indicator pixels: "Up" | "Down" | "Left" | "Right" | "".
Func _PD_ArrowNow()
	Local $x = $g_aGamePos[0], $y = $g_aGamePos[1]
	If _PD_PixelIs($x + 404, $y + 547, 0xCAC375) Then Return _PD_PixelIs($x + 404, $y + 580, 0x877710) ? "Up" : "Down"
	If _PD_PixelIs($x + 393, $y + 562, 0xCBBE33) Then Return _PD_PixelIs($x + 425, $y + 560, 0xC2B71C) ? "Left" : "Right"
	Return ""
EndFunc

; Waits for the arrow's indicator pixel to go dark, so one arrow is never counted twice.
; Returns "gone" | "stopped" | "stuck" (still lit after 1.5 s: a real arrow flashes for 0.1-0.2 s, so this is
; something else on screen, e.g. a results screen's yellow text).
Func _PD_WaitArrowGone($sDir)
	Local $x = $g_aGamePos[0], $y = $g_aGamePos[1], $t = TimerInit()
	Local $bUpDown = ($sDir = "Up" Or $sDir = "Down")
	While TimerDiff($t) < 1500
		If $g_bStopRequested Then Return "stopped"
		If $bUpDown And Not _PD_PixelIs($x + 404, $y + 547, 0xCAC375) Then Return "gone"
		If Not $bUpDown And Not _PD_PixelIs($x + 393, $y + 562, 0xCBBE33) Then Return "gone"
		Sleep(10)
	WEnd
	Return "stuck"
EndFunc

; A button under the cursor lights up and changes the pixels a screen check reads (seen in game: the cursor
; rests on Feed after clicking Next), so park the cursor at the top centre of the game first. Only while the
; game is in front, so the player's mouse is never moved while they're elsewhere.
Func _PD_MouseAside()
	If _PD_ShouldParkCursor($g_bStopRequested, WinActive($g_hGame)) Then MouseMove($g_aGamePos[0] + 400, $g_aGamePos[1] + 40, 0)
EndFunc

; _PD_WaitScreen with the cursor parked, and the signature pixels logged when the screen doesn't appear.
Func _PD_AwaitScreen($sName, $iTimeoutMs, $iFallbackMs)
	_PD_MouseAside()
	Local $sResult = _PD_WaitScreen($sName, $iTimeoutMs, $iFallbackMs)
	If $sResult = "timeout" Then _PD_Log("Screen check '" & $sName & "': " & _PD_ScreenReport($sName))
	Return $sResult
EndFunc

Func _PD_PixelIs($x, $y, $iColour)
	PixelSearch($x, $y, $x, $y, $iColour, $g_iTol)
	Return Not @error
EndFunc

Func _PD_ArrowKey($sDir)
	Switch $sDir
		Case "Up"
			Return "w"
		Case "Down"
			Return "s"
		Case "Left"
			Return "a"
	EndSwitch
	Return "d"
EndFunc

; The only place that sends keys or clicks to the game. Checks stop, that the game exists and that it is in front.
; If it isn't in front: pauses until it is. Between rounds the step is then retried ("ok"); during a round
; ($iRound > 0) the round is abandoned ("paused"). Returns "ok" | "paused" | "stopped" | "closed".
Func _PD_GameInput($sKind, $vArg, $iRound = 0)
	While 1
		If $g_bStopRequested Then Return "stopped"
		If Not WinExists($g_hGame) Then Return "closed"
		If _PD_GameInFront() Then ExitLoop
		Local $p = _PD_PauseUntilBack($iRound)
		If $p <> "ok" Then Return $p
		If $iRound > 0 Then Return "paused"
	WEnd
	If $sKind = "key" Then
		Send($vArg)
	Else
		MouseClick($MOUSE_CLICK_LEFT, $g_aGamePos[0] + $vArg[0], $g_aGamePos[1] + $vArg[1])
	EndIf
	Return "ok"
EndFunc

; Shows the paused look and waits (stoppable) until the game is in front again. "ok" | "stopped" | "closed".
Func _PD_PauseUntilBack($iRound)
	_PD_PanelFloorPaused($g_iShowGame, $g_iShowTotal)
	_PD_PanelSetGameStatus("notfront")
	_PD_Log("Paused: game not in front" & ($iRound > 0 ? " (round " & $iRound & ")" : "") & "; in front: " & _PD_FrontProgram())
	Local $tPaused = TimerInit()
	While Not WinActive($g_hGame)
		If $g_bStopRequested Then Return "stopped"
		If Not WinExists($g_hGame) Then Return "closed"
		Sleep(100)
	WEnd
	_PD_PanelSetGameStatus("ready")
	_PD_Log("Game back in front after " & Round(TimerDiff($tPaused) / 1000, 1) & " s, carrying on.")
	Return "ok"
EndFunc

; True when the game is the active window. Seen in game: explorer.exe (taskbar/shell) can take focus for a
; moment and give it back without the player doing anything, so allow up to 0.4 s for that before pausing.
; Safe: nothing is sent while this waits, and every key and click checks again first.
Func _PD_GameInFront()
	Local $t = TimerInit()
	While _PD_FocusState(WinActive($g_hGame), TimerDiff($t)) <> "front"
		If _PD_FocusState(False, TimerDiff($t)) = "lost" Or $g_bStopRequested Or Not WinExists($g_hGame) Then Return False
		Sleep(10)
	WEnd
	Return True
EndFunc

; The program whose window is in front, e.g. "chrome.exe" - only the program name, never the window title,
; so a pasted log can't leak browser tabs or email subjects. Used to find what takes focus from the game.
Func _PD_FrontProgram()
	Local $iPid = WinGetProcess("[ACTIVE]")
	If $iPid = -1 Or $iPid = 0 Then Return "nothing"
	If $iPid = @AutoItPID Then Return "Wiz Pal"
	Local $aList = ProcessList()
	For $i = 1 To $aList[0][0]
		If $aList[$i][1] = $iPid Then Return $aList[$i][0]
	Next
	Return "process " & $iPid
EndFunc

Func _PD_Show($sChip, $aArrows, $iPlaying, $iRound)
	Local $fDone = (($g_iShowGame - 1) * $PD_ROUNDS + ($iRound > 0 ? $iRound - 1 : 0)) / ($g_iShowTotal * $PD_ROUNDS)
	_PD_PanelFloorRun($g_iShowGame, $g_iShowTotal, $g_sShowWorld, $sChip, $g_mShowTally, $aArrows, $iPlaying, $fDone)
EndFunc
