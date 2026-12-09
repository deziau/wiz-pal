#include-once
; Talent maths. Pure: no game or GUI access.
; A talent is a map {Name, Stat1, Stat2, Stat3, Mod, PerPoint, Kind, School}; PerPoint is a Number
; (percent per point) or "" when the talent has no formula. Stats are maps keyed by stat name.

Func _TAL_HasFormula($mTalent)
	Return IsNumber($mTalent.PerPoint)
EndFunc

Func _TAL_Stat($mStats, $sStat)
	If $sStat = "" Or Not MapExists($mStats, $sStat) Then Return 0
	Return $mStats[$sStat]
EndFunc

; Exact percent: (Stat1 + Stat2 + Mod * Stat3) * PerPoint. -1 when the talent has no formula.
Func _TAL_Value($mTalent, $mStats)
	If Not _TAL_HasFormula($mTalent) Then Return -1
	Return (_TAL_Stat($mStats, $mTalent.Stat1) + _TAL_Stat($mStats, $mTalent.Stat2) + $mTalent.Mod * _TAL_Stat($mStats, $mTalent.Stat3)) * $mTalent.PerPoint
EndFunc

; Whole percent as the game shows it, rounded half up.
Func _TAL_Shown($f)
	Return Int(Floor($f + 0.5 + 1e-9))
EndFunc

; Fewest points in one stat that bump the shown percent up by one, or "" if none within $iLimit / stat max.
; Returns {Stat, Points, Shown}. Ties keep the order Stat1, Stat2, Stat3.
Func _TAL_Hint($mTalent, $mStats, $mMax, $iLimit = 10)
	If Not _TAL_HasFormula($mTalent) Then Return ""
	Local $fVal = _TAL_Value($mTalent, $mStats)
	Local $fTarget = _TAL_Shown($fVal) + 0.5
	Local $aName[3] = [$mTalent.Stat1, $mTalent.Stat2, $mTalent.Stat3]
	Local $aW[3] = [1, 1, $mTalent.Mod]
	Local $iBest = 0, $sBest = "", $fBestW = 0
	For $i = 0 To 2
		If $aName[$i] = "" Then ContinueLoop
		Local $bSeen = False
		For $j = 0 To $i - 1
			If $aName[$j] = $aName[$i] Then $bSeen = True
		Next
		If $bSeen Then ContinueLoop
		Local $fW = 0
		For $j = $i To 2
			If $aName[$j] = $aName[$i] Then $fW += $aW[$j]
		Next
		If $fW <= 0 Then ContinueLoop
		Local $iPts = Int(Ceiling(($fTarget - $fVal - 1e-9) / ($fW * $mTalent.PerPoint)))
		If $iPts < 1 Then $iPts = 1
		If _TAL_Stat($mStats, $aName[$i]) + $iPts > _TAL_Stat($mMax, $aName[$i]) Then ContinueLoop
		If $sBest = "" Or $iPts < $iBest Then
			$iBest = $iPts
			$sBest = $aName[$i]
			$fBestW = $fW
		EndIf
	Next
	If $sBest = "" Or $iBest > $iLimit Then Return ""
	Local $mH[]
	$mH.Stat = $sBest
	$mH.Points = $iBest
	$mH.Shown = _TAL_Shown($fVal + $iBest * $fBestW * $mTalent.PerPoint)
	Return $mH
EndFunc

; "damage, all", "resist, Storm", "may cast".
Func _TAL_KindText($mTalent)
	If $mTalent.Kind = "maycast" Then Return "may cast"
	Local $sSchool = $mTalent.School
	If $sSchool = "All" Then $sSchool = "all"
	Return $mTalent.Kind & ", " & $sSchool
EndFunc
