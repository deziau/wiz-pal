#include-once
; Wiz Pal run-logic helpers. No game or GUI access: only arrays, maps, strings and a stoppable Sleep.

Global Const $PD_GAME_WINDOW = "[CLASS:Wizard Graphical Client]"
Global $g_bStopRequested = False ; set by Q, the Stop button, or tests

; Sleep that ends early when a stop is requested. Returns False if the run should stop.
Func _PD_Wait($iMs)
	Local $t = TimerInit()
	While TimerDiff($t) < $iMs
		If $g_bStopRequested Then Return False
		Sleep(50)
	WEnd
	Return Not $g_bStopRequested
EndFunc

Func _PD_NextIndex($iCurrent, $iCount)
	If $iCurrent + 1 >= $iCount Then Return 0
	Return $iCurrent + 1
EndFunc

; Indexes of the True entries, e.g. [F,T,F,T,F] -> [1,3]. Returns an empty array when none.
Func _PD_PickedIndexes($aBools)
	Local $aOut[0]
	For $i = 0 To UBound($aBools) - 1
		If $aBools[$i] Then
			ReDim $aOut[UBound($aOut) + 1]
			$aOut[UBound($aOut) - 1] = $i
		EndIf
	Next
	Return $aOut
EndFunc

; "missing" | "size" (client area not 800x600) | "moved" (not at 0,0) | "ready"
Func _PD_ClassifyGame($bExists, $aPos, $aClient)
	If Not $bExists Or Not IsArray($aPos) Then Return "missing"
	If Not IsArray($aClient) Then Return "missing"
	If $aClient[0] <> 800 Or $aClient[1] <> 600 Then Return "size"
	If $aPos[0] <> 0 Or $aPos[1] <> 0 Then Return "moved"
	Return "ready"
EndFunc

Func _PD_NewTally()
	Local $m[]
	$m.Done = 0
	$m.Failed = 0
	$m.Stopped = 0
	$m.FailStreak = 0
	Return $m
EndFunc

; Records a game outcome ("done" | "failed" | "stopped"). Returns True when 3 games have failed in a row.
Func _PD_TallyAdd(ByRef $mTally, $sOutcome)
	Switch $sOutcome
		Case "done"
			$mTally.Done += 1
			$mTally.FailStreak = 0
		Case "failed"
			$mTally.Failed += 1
			$mTally.FailStreak += 1
		Case "stopped"
			$mTally.Stopped += 1
	EndSwitch
	Return $mTally.FailStreak >= 3
EndFunc

; Records a game's outcome and decides what the run does next.
; $sOutcome: "done" | "interrupted" (paused mid-game but the game flow finished) | "failed" | "stopped"
;   | "blocked" (the game is in a known state but something keeps it from starting, e.g. a window in the way).
; $bKnownScreen: the engine recognises the screen it's on and knows the safe way back to the spiral.
; Returns "continue" | "autostop" (3 failures in a row) | "blind-stop" (failed on an unknown screen)
;   | "blocked-stop" (the next game would fail the same way) | "stop".
Func _PD_AfterGame(ByRef $mTally, $sOutcome, $bKnownScreen)
	Switch $sOutcome
		Case "stopped"
			_PD_TallyAdd($mTally, "stopped")
			Return "stop"
		Case "done"
			_PD_TallyAdd($mTally, "done")
			Return "continue"
	EndSwitch
	Local $bThird = _PD_TallyAdd($mTally, "failed")
	If $sOutcome = "blocked" Then Return "blocked-stop"
	If $bThird Then Return "autostop"
	If $sOutcome = "failed" And Not $bKnownScreen Then Return "blind-stop"
	Return "continue"
EndFunc

; Is the arrow sequence being read finished? $iExpected > 0: normal play, round r shows r+2 arrows.
; $iExpected = 0: after a mistake the game may repeat a round (seen in game), so the count is unknown:
; finished once at least one arrow was read and none came for 1.5 s (in game: < 0.6 s between arrows,
; ~5 s between sequences), or at 7 arrows, the longest sequence.
Func _PD_SequenceDone($iCount, $iExpected, $iQuietMs)
	If $iExpected > 0 Then Return $iCount >= $iExpected
	If $iCount >= 7 Then Return True
	Return $iCount > 0 And $iQuietMs >= 1500
EndFunc

Func _PD_TallySummary($mTally, $iRequested)
	Local $iPlayed = $mTally.Done + $mTally.Failed + $mTally.Stopped
	Local $s = $iPlayed & " of " & $iRequested & " games: " & $mTally.Done & " done, " & $mTally.Failed & " failed"
	If $mTally.Stopped > 0 Then $s &= ", stopped"
	Return $s
EndFunc

; Keeps the last $iMax lines of a CRLF-separated text.
Func _PD_TrimLines($sText, $iMax)
	Local $a = StringSplit($sText, @CRLF, 1 + 2)
	If UBound($a) <= $iMax Then Return $sText
	Local $s = ""
	For $i = UBound($a) - $iMax To UBound($a) - 1
		$s &= ($s = "" ? "" : @CRLF) & $a[$i]
	Next
	Return $s
EndFunc

; Moves a window of size $iW x $iH so it lies fully inside $aArea = [left, top, right, bottom].
Func _PD_ClampToArea($iX, $iY, $iW, $iH, $aArea)
	Local $a[2] = [$iX, $iY]
	If $a[0] + $iW > $aArea[2] Then $a[0] = $aArea[2] - $iW
	If $a[1] + $iH > $aArea[3] Then $a[1] = $aArea[3] - $iH
	If $a[0] < $aArea[0] Then $a[0] = $aArea[0]
	If $a[1] < $aArea[1] Then $a[1] = $aArea[1]
	Return $a
EndFunc

; Focus with a grace period. Seen in game: explorer.exe can take focus for a moment and give it back on its own.
; "front" (active) | "grace" (lost less than $PD_FOCUS_GRACE ms ago: keep reading, send nothing) | "lost" (pause).
Global Const $PD_FOCUS_GRACE = 400
Func _PD_FocusState($bActive, $fLostMs)
	If $bActive Then Return "front"
	Return $fLostMs > $PD_FOCUS_GRACE ? "lost" : "grace"
EndFunc

; The cursor is parked off the arrows only during a run with the game in front - never after Stop.
Func _PD_ShouldParkCursor($bStopRequested, $bGameActive)
	Return $bGameActive And Not $bStopRequested
EndFunc

; AutoIt pauses a script when its tray icon is clicked, and its default tray Exit skips saving. Timer
; notifications send players to the tray icon, so turn both off.
Func _PD_KeepRunningOnTrayClick()
	Opt("TrayAutoPause", 0)
	Opt("TrayMenuMode", 1)
EndFunc

; Right of the game window (8 px gap, same top), clamped into the work area.
Func _PD_PanelSpot($aGamePos, $iW, $iH, $aArea)
	Return _PD_ClampToArea($aGamePos[0] + $aGamePos[2] + 8, $aGamePos[1], $iW, $iH, $aArea)
EndFunc

Func _PD_ArrowGlyph($sDir)
	Switch $sDir
		Case "Left"
			Return ChrW(0x2190)
		Case "Up"
			Return ChrW(0x2191)
		Case "Right"
			Return ChrW(0x2192)
		Case "Down"
			Return ChrW(0x2193)
	EndSwitch
	Return "?"
EndFunc
