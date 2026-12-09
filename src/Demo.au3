#include-once
; Fake run for `PetDancePal.exe --demo`: drives the panel through reading, playing, a pause and the end of a run.
; Never sends input and never touches any other window. Used by tests/smoke_panel.au3 and for screenshots.
#include "RunLogic.au3"
#include "Panel.au3"

Global Const $PD_DEMO_STEP = 150

; Returns a run result map: Tally (map), Ending ("finished" | "stopped" | "error"), Reason (string).
Func _PD_Demo($mSettings)
	Local $mTally = _PD_NewTally()
	Local $aW = _PD_PickedIndexes($mSettings.Worlds), $aS = _PD_PickedIndexes($mSettings.Snacks)
	Local $aDirs = ["Up", "Left", "Left", "Down", "Right", "Up", "Down"]
	Local $iGames = 2, $iRounds = 2, $iW = 0, $iS = 0
	Local $sStatusBefore = $g_sGameStatus
	For $g = 1 To $iGames
		Local $iWorld = $aW[$iW], $iSnack = UBound($aS) ? $aS[$iS] : -1
		Local $sWorld = $PD_WORLD_NAMES[$iWorld]
		_PD_PanelSetCurrent($iWorld, $iSnack)
		_PD_Log("Game " & $g & ", " & $sWorld & ": dancing" & ChrW(0x2026))
		For $r = 1 To $iRounds
			Local $n = $r + 2, $aRead[0]
			Local $fProg = (($g - 1) * $iRounds + ($r - 1)) / ($iGames * $iRounds)
			For $k = 0 To $n - 1
				ReDim $aRead[$k + 1]
				$aRead[$k] = $aDirs[Mod($k + $r + $g, 7)]
				_PD_PanelFloorRun($g, $iGames, $sWorld, "Reading arrows, round " & $r, $mTally, $aRead, -1, $fProg)
				If Not _PD_Wait($PD_DEMO_STEP) Then Return _PD_DemoStopped($mTally)
			Next
			Local $sGlyphs = ""
			For $k = 0 To $n - 1
				$sGlyphs &= " " & _PD_ArrowGlyph($aRead[$k])
			Next
			_PD_Log("Round " & $r & " read:" & $sGlyphs, True)
			If $g = 2 And $r = 1 Then ; show what a pause looks like
				_PD_PanelFloorPaused($g, $iGames)
				_PD_PanelSetGameStatus("notfront")
				_PD_Log("Paused: game not in front (round " & $r & ")")
				If Not _PD_Wait(1500) Then Return _PD_DemoStopped($mTally)
				_PD_PanelSetGameStatus($sStatusBefore)
				_PD_Log("Game back in front, carrying on.")
			EndIf
			For $p = 0 To $n
				_PD_PanelFloorRun($g, $iGames, $sWorld, "Playing round " & $r, $mTally, $aRead, $p, $fProg)
				If Not _PD_Wait($PD_DEMO_STEP) Then Return _PD_DemoStopped($mTally)
			Next
		Next
		_PD_TallyAdd($mTally, "done")
		_PD_Log("Game " & $g & ", " & $sWorld & ": done" & ($iSnack >= 0 ? ", fed snack " & ($iSnack + 1) : ""))
		$iW = _PD_NextIndex($iW, UBound($aW))
		If UBound($aS) Then $iS = _PD_NextIndex($iS, UBound($aS))
		_PD_PanelFloorRun($g, $iGames, $sWorld, "Loading", $mTally, $aRead, $n, $g / $iGames)
	Next
	Local $mRes[]
	$mRes.Tally = $mTally
	$mRes.Ending = "finished"
	$mRes.Reason = ""
	Return $mRes
EndFunc

Func _PD_DemoStopped($mTally)
	_PD_TallyAdd($mTally, "stopped")
	Local $mRes[]
	$mRes.Tally = $mTally
	$mRes.Ending = "stopped"
	$mRes.Reason = ""
	Return $mRes
EndFunc
