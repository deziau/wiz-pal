#include-once
; Pet Dance Pal game engine. Placeholder until Task 5 ports the 1.5.1 game logic onto the new panel.
#include "RunLogic.au3"

Func _PD_Run($mSettings)
	#forceref $mSettings
	Local $mRes[]
	$mRes.Tally = _PD_NewTally()
	$mRes.Ending = "error"
	$mRes.Reason = "the game engine isn't built into this preview yet"
	Return $mRes
EndFunc
