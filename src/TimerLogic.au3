#include-once
#include <Date.au3>
; Timer maths and ini saving. No game or GUI access.
; Times are local-clock seconds since 1970/01/01 00:00:00.
; ponytail: a timer set across a DST change is off by an hour. Switch to UTC if that matters.
; Timers array [n][4]: kind (energy|egg|plant|custom), label, due seconds, time flag (0 exact, 1 about, 2 up to).

Func _TMR_FromDate($sDate)
	Return _DateDiff("s", "1970/01/01 00:00:00", $sDate)
EndFunc

Func _TMR_Now()
	Return _TMR_FromDate(@YEAR & "/" & @MON & "/" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
EndFunc

; "16d0h0m", "1260m", "5s" and combinations -> seconds. -1 if not understood.
Func _TMR_ParseDuration($s)
	$s = StringStripWS(StringLower($s), 8)
	If Not StringRegExp($s, "^(\d+d)?(\d+h)?(\d+m)?(\d+s)?$") Or $s = "" Then Return -1
	Local $a = StringRegExp($s, "^(?:(\d+)d)?(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?$", 1)
	Local $iSec = 0, $aMul = [86400, 3600, 60, 1]
	For $i = 0 To 3
		If $i < UBound($a) Then $iSec += Int($a[$i]) * $aMul[$i]
	Next
	Return $iSec
EndFunc

; Egg rule: which parent's hatch time applies isn't known. Equal times are certain; otherwise the longer one, "up to".
; Returns [seconds, bUpTo], or "" when either side is unknown or unparsable.
Func _TMR_EggTime($sHatchL, $sHatchR)
	Local $iL = _TMR_ParseDuration($sHatchL), $iR = _TMR_ParseDuration($sHatchR)
	If $iL < 0 Or $iR < 0 Then Return ""
	Local $a[2] = [$iL > $iR ? $iL : $iR, $iL <> $iR]
	Return $a
EndFunc

; Indexes of the rows that came due after $iLastSeen (when the app last looked; 0 = never) and by $iNow.
Func _TMR_ToAnnounce($aT, $iLastSeen, $iNow)
	Local $aOut[UBound($aT)], $n = 0
	For $i = 0 To UBound($aT) - 1
		If $aT[$i][2] > $iLastSeen And $aT[$i][2] <= $iNow Then
			$aOut[$n] = $i
			$n += 1
		EndIf
	Next
	ReDim $aOut[$n]
	Return $aOut
EndFunc

; When energy reaches max.
Func _TMR_EnergyFull($iNow, $iCur, $iMax, $iTick)
	If $iCur >= $iMax Then Return $iNow
	Return $iNow + ($iMax - $iCur) * $iTick
EndFunc

; Max energy is only trusted when the reading has sat unchanged for 2 ticks (1200s). Else -1.
Func _TMR_LearnMax($t1, $n1, $t2, $n2)
	If $n1 = $n2 And $t2 - $t1 >= 1200 Then Return $n1
	Return -1
EndFunc

; Returns the tick if the gain fits it, a tick learned from the gain if gain >= 3, else -1.
Func _TMR_CheckTick($iElapsed, $iGain, $iTick)
	If Abs($iGain - $iElapsed / $iTick) <= 1 Then Return $iTick
	If $iGain >= 3 Then Return Round($iElapsed / $iGain)
	Return -1
EndFunc

; One energy reading $n at $iNow, in an unbroken chain of readings (the caller passes -1 for $iLastN and $iPrevN when
; there is none). $iLastN at $iLastT: the rise anchor. $iPrevN: the previous reading, the same value since $iPrevT.
; Returns [max learned or -1, tick learned or -1, True when the rise anchor moves to this reading].
; - Max: the value held 1200 s since it was first seen (_TMR_LearnMax from $iPrevT).
; - Tick: a rise measured over >= 3600 s (about 6 points, so the +-1 of _TMR_CheckTick can't pass a tick far from
;   $iTick) unless it reached the max, whose cap hides part of the gain. A shorter rise keeps the anchor.
; - Any drop (below the anchor or the previous reading: a point spent) restarts at this reading and learns nothing.
Func _TMR_EnergyLearn($iLastT, $iLastN, $iPrevT, $iPrevN, $iNow, $n, $iMax, $iTick)
	Local $a[3] = [-1, -1, True]
	If $iLastN < 0 Or $iPrevN < 0 Or $n < $iLastN Or $n < $iPrevN Then Return $a
	$a[2] = False
	If $n = $iPrevN Then $a[0] = _TMR_LearnMax($iPrevT, $iPrevN, $iNow, $n)
	If $a[0] >= 1 Then $iMax = $a[0]
	If $n > $iLastN And $iNow - $iLastT >= 3600 Then
		$a[2] = True
		If $iMax < 1 Or $n < $iMax Then $a[1] = _TMR_CheckTick($iNow - $iLastT, $n - $iLastN, $iTick)
	EndIf
	Return $a
EndFunc

; "ready", "N min" (rounded up, under an hour), "HH:MM" (same date) or "Ddd HH:MM".
Func _TMR_Wording($iNow, $iDue)
	Local $iLeft = $iDue - $iNow
	If $iLeft <= 0 Then Return "ready"
	If Ceiling($iLeft / 60) < 60 Then Return Ceiling($iLeft / 60) & " min"
	Local $sNow = _DateAdd("s", $iNow, "1970/01/01 00:00:00")
	Local $sDue = _DateAdd("s", $iDue, "1970/01/01 00:00:00")
	Local $sClock = StringMid($sDue, 12, 5)
	If StringLeft($sNow, 10) = StringLeft($sDue, 10) Then Return $sClock
	Local $aDays = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
	Return $aDays[_DateToDayOfWeek(StringMid($sDue, 1, 4), StringMid($sDue, 6, 2), StringMid($sDue, 9, 2)) - 1] & " " & $sClock
EndFunc

; Copy of the array sorted by due time, earliest first.
Func _TMR_Sort($aT)
	Local $n = UBound($aT)
	For $i = 1 To $n - 1
		For $j = $i To 1 Step -1
			If $aT[$j][2] >= $aT[$j - 1][2] Then ExitLoop
			For $c = 0 To 3
				Local $x = $aT[$j][$c]
				$aT[$j][$c] = $aT[$j - 1][$c]
				$aT[$j - 1][$c] = $x
			Next
		Next
	Next
	Return $aT
EndFunc

Func _TMR_Save($sIni, $aT)
	IniDelete($sIni, "Timers")
	For $i = 0 To UBound($aT) - 1
		IniWrite($sIni, "Timers", $i + 1, $aT[$i][0] & "|" & StringRegExpReplace($aT[$i][1], "[\r\n|]", " ") & "|" & $aT[$i][2] & "|" & $aT[$i][3])
	Next
EndFunc

; Always returns an [n][4] array; n = 0 if nothing usable. Bad rows are skipped.
Func _TMR_Load($sIni)
	Local $aOut[0][4]
	Local $aSec = IniReadSection($sIni, "Timers")
	If @error Then Return $aOut
	ReDim $aOut[$aSec[0][0]][4]
	Local $n = 0
	For $i = 1 To $aSec[0][0]
		Local $p = StringSplit($aSec[$i][1], "|", 2)
		If UBound($p) <> 4 Then ContinueLoop
		If Not StringRegExp($p[0], "^(energy|egg|plant|custom)$") Then ContinueLoop
		If Not StringRegExp($p[2], "^\d+$") Or Not StringRegExp($p[3], "^[012]$") Then ContinueLoop
		$aOut[$n][0] = $p[0]
		$aOut[$n][1] = $p[1]
		$aOut[$n][2] = Int($p[2])
		$aOut[$n][3] = Int($p[3])
		$n += 1
	Next
	ReDim $aOut[$n][4]
	Return $aOut
EndFunc
