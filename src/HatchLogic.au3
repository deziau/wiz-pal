#include-once
; Hatch odds and hatch counts are ported from wiz-hatch (MIT), Copyright (c) 2026 wiz-hatch contributors.
; Pure maths: no game or GUI access.

; Chance (0..1) that the left body comes back. -1 if a Wow Factor is not a whole number 0..10.
Func _HL_LeftChance($iWfL, $iWfR, $bRightExclusive)
	If Not IsNumber($iWfL) Or Not IsNumber($iWfR) Then Return -1
	If $iWfL <> Int($iWfL) Or $iWfR <> Int($iWfR) Then Return -1
	If $iWfL < 0 Or $iWfL > 10 Or $iWfR < 0 Or $iWfR > 10 Then Return -1
	If $bRightExclusive Then Return 1
	Return (11 - $iWfL) / (22 - $iWfL - $iWfR)
EndFunc

; Chance of at least one success in n tries at chance p.
Func _HL_AtLeastOnce($p, $n)
	Return 1 - (1 - $p) ^ $n
EndFunc

; Hatches needed to reach the target chance. -1 if p <= 0 (never), 1 if p >= 1.
Func _HL_HatchesFor($p, $fTarget)
	If $p <= 0 Then Return -1
	If $p >= 1 Then Return 1
	Return Int(Ceiling(Log(1 - $fTarget) / Log(1 - $p)))
EndFunc

; Whole percent, rounded half up.
Func _HL_Pct($f)
	Return Int(Floor($f * 100 + 0.5 + 1e-9))
EndFunc

Func _HL_Sentence($p)
	Return "Half the time by hatch " & _HL_HatchesFor($p, 0.5) & ", 9 in 10 by hatch " & _HL_HatchesFor($p, 0.9) & "."
EndFunc
