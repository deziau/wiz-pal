#include-once
; OCR reading logic: voting across zoom levels, number parsing, fuzzy names, digit masks.
; Pure logic: no game or GUI access.
; Digit mask maps (_RL_Digits): AutoIt Map, keys are the strings "0".."9", values are glyph strings.

; The reading that at least 2 non-empty readings agree on (spaces removed, upper case), else "".
Func _RL_Vote($aReads)
	If Not IsArray($aReads) Then Return ""
	Local $n = UBound($aReads)
	Local $a[$n]
	For $i = 0 To $n - 1
		$a[$i] = StringUpper(StringStripWS($aReads[$i], 8))
	Next
	Local $sWin = ""
	For $i = 0 To $n - 2
		If $a[$i] = "" Then ContinueLoop
		For $j = $i + 1 To $n - 1
			If $a[$j] == $a[$i] Then
				; two different values each seen twice: no verdict
				If $sWin <> "" And Not ($sWin == $a[$i]) Then Return ""
				$sWin = $a[$i]
				ExitLoop
			EndIf
		Next
	Next
	Return $sWin
EndFunc

; OCR's O -> 0 and l/I -> 1 inside a number.
Func _RL_FixNum($s)
	Return Number(StringReplace(StringReplace(StringReplace($s, "O", "0", 0, 1), "l", "1", 0, 1), "I", "1", 0, 1))
EndFunc

; [a, b] from "a/b", else "".
Func _RL_ParseFraction($s)
	Local $m = StringRegExp($s, "([OlI]*[0-9][0-9OlI]*)\s*/\s*([OlI]*[0-9][0-9OlI]*)", 1)
	If @error Then Return ""
	Local $r[2] = [_RL_FixNum($m[0]), _RL_FixNum($m[1])]
	If $r[1] <= 0 Or $r[0] > $r[1] Then Return ""
	Return $r
EndFunc

; [cur, max] from "MAX (231)" / "x (205)" (both = 231) or "180/231"; else "".
Func _RL_ParseStat($s)
	Local $m = StringRegExp($s, "\(\s*([OlI]*[0-9][0-9OlI]*)\s*\)", 1)
	If Not @error Then
		Local $v = _RL_FixNum($m[0])
		If $v <= 0 Then Return ""
		Local $r[2] = [$v, $v]
		Return $r
	EndIf
	Return _RL_ParseFraction($s)
EndFunc

; Upper case, AE ligature -> E, 0 -> O, 1 -> I, 5 -> S, letters only.
Func _RL_Normalise($s)
	$s = StringUpper($s)
	$s = StringReplace($s, ChrW(0xC6), "E")
	$s = StringReplace($s, "0", "O")
	$s = StringReplace($s, "1", "I")
	$s = StringReplace($s, "5", "S")
	Return StringRegExpReplace($s, "[^A-Z]", "")
EndFunc

; Plain Levenshtein distance, two rows.
Func _RL_Lev($a, $b)
	Local $la = StringLen($a), $lb = StringLen($b)
	Local $p[$lb + 1], $c[$lb + 1]
	For $j = 0 To $lb
		$p[$j] = $j
	Next
	For $i = 1 To $la
		$c[0] = $i
		For $j = 1 To $lb
			Local $cost = (StringMid($a, $i, 1) = StringMid($b, $j, 1)) ? 0 : 1
			$c[$j] = $p[$j] + 1
			If $c[$j - 1] + 1 < $c[$j] Then $c[$j] = $c[$j - 1] + 1
			If $p[$j - 1] + $cost < $c[$j] Then $c[$j] = $p[$j - 1] + $cost
		Next
		$p = $c
	Next
	Return $p[$lb]
EndFunc

; Best name, or "". Needs distance <= Int(len/4)+1 and the runner-up at least 2 further away.
Func _RL_Match($s, $aNames)
	Local $n = _RL_Normalise($s)
	If $n = "" Or Not IsArray($aNames) Then Return ""
	Local $iBest = 1000000, $iSecond = 1000000, $sBest = ""
	For $i = 0 To UBound($aNames) - 1
		Local $d = _RL_Lev($n, _RL_Normalise($aNames[$i]))
		If $d < $iBest Then
			$iSecond = $iBest
			$iBest = $d
			$sBest = $aNames[$i]
		ElseIf $d < $iSecond Then
			$iSecond = $d
		EndIf
	Next
	If $iBest > Int(StringLen($n) / 4) + 1 Then Return ""
	If $iSecond - $iBest < 2 Then Return ""
	Return $sBest
EndFunc

; Split equal-length 0/1 row strings at all-zero columns; each glyph is its rows joined with "|".
Func _RL_Glyphs($aRows)
	Local $out[0]
	If Not IsArray($aRows) Or UBound($aRows) = 0 Then Return $out
	Local $w = StringLen($aRows[0]), $h = UBound($aRows)
	Local $x0 = -1
	For $x = 1 To $w + 1
		Local $bInk = False
		If $x <= $w Then
			For $y = 0 To $h - 1
				If StringMid($aRows[$y], $x, 1) <> "0" Then
					$bInk = True
					ExitLoop
				EndIf
			Next
		EndIf
		If $bInk And $x0 = -1 Then $x0 = $x
		If Not $bInk And $x0 <> -1 Then
			Local $g = ""
			For $y = 0 To $h - 1
				$g &= (($y > 0) ? "|" : "") & StringMid($aRows[$y], $x0, $x - $x0)
			Next
			ReDim $out[UBound($out) + 1]
			$out[UBound($out) - 1] = $g
			$x0 = -1
		EndIf
	Next
	Return $out
EndFunc

; Digit string from glyphs matched to $mMasks (Map: digit -> glyph string), or "" if any glyph has no unique match.
; A match: same width and height, at most 10% of pixels different, strictly closer than every other mask.
Func _RL_Digits($aRows, $mMasks)
	Local $aG = _RL_Glyphs($aRows)
	If UBound($aG) = 0 Then Return ""
	Local $sOut = ""
	For $g In $aG
		Local $iPix = StringLen(StringReplace($g, "|", ""))
		Local $iBest = 1000000, $iSecond = 1000000, $sKey = ""
		For $k In MapKeys($mMasks)
			Local $m = $mMasks[$k]
			If StringLen($m) <> StringLen($g) Or StringInStr($m, "|") <> StringInStr($g, "|") Then ContinueLoop
			Local $d = 0
			For $i = 1 To StringLen($g)
				If StringMid($g, $i, 1) <> StringMid($m, $i, 1) Then $d += 1
			Next
			If $d < $iBest Then
				$iSecond = $iBest
				$iBest = $d
				$sKey = $k
			ElseIf $d < $iSecond Then
				$iSecond = $d
			EndIf
		Next
		If $sKey = "" Or $iBest * 10 > $iPix Or $iBest >= $iSecond Then Return ""
		$sOut &= $sKey
	Next
	Return $sOut
EndFunc
