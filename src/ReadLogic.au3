#include-once
#include <Array.au3>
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
; A digit before the "(" ("180 (231)") is not read as maxed: "" until the training layout is confirmed.
Func _RL_ParseStat($s)
	Local $m = StringRegExp($s, "\(\s*([OlI]*[0-9][0-9OlI]*)\s*\)", 1)
	If Not @error Then
		If StringRegExp(StringLeft($s, StringInStr($s, "(") - 1), "[0-9]") Then Return ""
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

; Levenshtein distance, two rows; $iCap when it is $iCap or more (stops once a whole row reaches it).
Func _RL_Lev($a, $b, $iCap = 1000000)
	Local $la = StringLen($a), $lb = StringLen($b)
	If Abs($la - $lb) >= $iCap Then Return $iCap
	Local $ca = StringSplit($a, "", 2), $cb = StringSplit($b, "", 2)
	Local $p[$lb + 1], $c[$lb + 1]
	For $j = 0 To $lb
		$p[$j] = $j
	Next
	For $i = 1 To $la
		Local $x = $ca[$i - 1], $iMin = $i
		$c[0] = $i
		For $j = 1 To $lb
			Local $v = $p[$j - 1] + (($x == $cb[$j - 1]) ? 0 : 1)
			If $p[$j] + 1 < $v Then $v = $p[$j] + 1
			If $c[$j - 1] + 1 < $v Then $v = $c[$j - 1] + 1
			$c[$j] = $v
			If $v < $iMin Then $iMin = $v
		Next
		If $iMin >= $iCap Then Return $iCap
		$p = $c
	Next
	Return $p[$lb] < $iCap ? $p[$lb] : $iCap
EndFunc

; [i][0] name, [i][1] its _RL_Normalise form. Already-prepared lists pass through, so a read prepares each list once.
Func _RL_Names($aNames)
	If Not IsArray($aNames) Or UBound($aNames, 0) = 2 Then Return $aNames
	Local $a[UBound($aNames)][2]
	For $i = 0 To UBound($aNames) - 1
		$a[$i][0] = $aNames[$i]
		$a[$i][1] = _RL_Normalise($aNames[$i])
	Next
	Return $a
EndFunc

; Best name, or "". Needs distance <= Int(len/4)+1 and the runner-up at least 2 further away. $aNames: a list or
; _RL_Names(list). Distances are capped at Int(len/4)+3, and a name whose length differs by more than Int(len/4)+2 is
; skipped (its distance is at least that difference): such a name can neither win nor be a runner-up close enough to
; matter, so the result is the same as with every exact distance.
Func _RL_Match($s, $aNames)
	Local $n = _RL_Normalise($s)
	If $n = "" Or Not IsArray($aNames) Then Return ""
	$aNames = _RL_Names($aNames)
	Local $iLen = StringLen($n), $iMax = Int($iLen / 4) + 1
	Local $iBest = 1000000, $iSecond = 1000000, $sBest = ""
	For $i = 0 To UBound($aNames) - 1
		If Abs(StringLen($aNames[$i][1]) - $iLen) > $iMax + 1 Then ContinueLoop
		Local $d = _RL_Lev($n, $aNames[$i][1], $iMax + 2)
		If $d < $iBest Then
			$iSecond = $iBest
			$iBest = $d
			$sBest = $aNames[$i][0]
		ElseIf $d < $iSecond Then
			$iSecond = $d
		EndIf
	Next
	If $iBest > $iMax Then Return ""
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

; A glyph (0/1 rows joined with "|") trimmed to its ink, scaled to 16 rows by nearest neighbour with its width in
; proportion (Int(w*16/h + 0.5), 1..16) and centred in 16 columns: a 256-char 0/1 string, row by row. "" for no ink.
; Font digits and screen glyphs both go through this, so a digit matches whatever size the game draws it.
Func _RL_NormGlyph($sGlyph)
	Local $aR = StringSplit($sGlyph, "|", 2), $y0 = -1, $y1 = -1, $x0 = 1000000, $x1 = -1
	For $y = 0 To UBound($aR) - 1
		Local $iL = StringInStr($aR[$y], "1")
		If $iL = 0 Then ContinueLoop
		If $y0 < 0 Then $y0 = $y
		$y1 = $y
		If $iL - 1 < $x0 Then $x0 = $iL - 1
		Local $iR = StringInStr($aR[$y], "1", 0, -1) - 1
		If $iR > $x1 Then $x1 = $iR
	Next
	If $y0 < 0 Then Return ""
	Local $h = $y1 - $y0 + 1, $w = $x1 - $x0 + 1, $nw = Int($w * 16 / $h + 0.5)
	If $nw < 1 Then $nw = 1
	If $nw > 16 Then $nw = 16
	Local $iOff = Int((16 - $nw) / 2), $s = ""
	For $y = 0 To 15
		Local $sRow = $aR[$y0 + Int(($y + 0.5) * $h / 16)]
		For $x = 0 To 15
			$s &= ($x < $iOff Or $x >= $iOff + $nw) ? "0" : StringMid($sRow, $x0 + Int(($x - $iOff + 0.5) * $w / $nw) + 1, 1)
		Next
	Next
	Return $s
EndFunc

; Digit string from the glyphs in $aRows matched to $mMasks (Map: digit -> glyph string, any size), or "".
; Glyphs with fewer than 15 ink pixels or under 11 rows of ink are dropped first (stray pixels of the globe's frame).
; Each remaining glyph and every mask go through _RL_NormGlyph; a glyph matches the nearest mask when that is at most
; 40 of 256 pixels away and every other mask at least 12 further. One glyph without a match fails the whole read, and
; so does a glyph with 11 or more ink rows touching the first or last column of $aRows, whatever its pixel count: a
; digit cut by the box edge, even to a sliver, must not read as another number (frame strays are shorter).
Func _RL_Digits($aRows, $mMasks)
	If Not IsArray($aRows) Or UBound($aRows) = 0 Then Return ""
	Local $mNorm[], $bLeft = False, $bRight = False
	For $k In MapKeys($mMasks)
		Local $sM = _RL_NormGlyph($mMasks[$k])
		If $sM <> "" Then $mNorm[$k] = StringSplit($sM, "", 2)
	Next
	For $sRow In $aRows
		If StringLeft($sRow, 1) = "1" Then $bLeft = True
		If StringRight($sRow, 1) = "1" Then $bRight = True
	Next
	Local $sOut = "", $aG = _RL_Glyphs($aRows)
	For $j = 0 To UBound($aG) - 1
		Local $g = $aG[$j], $aR = StringSplit($g, "|", 2), $y0 = -1, $y1 = -1
		For $y = 0 To UBound($aR) - 1
			If Not StringInStr($aR[$y], "1") Then ContinueLoop
			If $y0 < 0 Then $y0 = $y
			$y1 = $y
		Next
		If $y1 - $y0 + 1 < 11 Then ContinueLoop
		If ($j = 0 And $bLeft) Or ($j = UBound($aG) - 1 And $bRight) Then Return ""
		StringReplace($g, "1", "1")
		If @extended < 15 Then ContinueLoop
		Local $aN = StringSplit(_RL_NormGlyph($g), "", 2), $iBest = 1000000, $iSecond = 1000000, $sKey = ""
		For $k In MapKeys($mNorm)
			Local $aM = $mNorm[$k], $d = 0
			For $i = 0 To 255
				If $aN[$i] <> $aM[$i] Then $d += 1
			Next
			If $d < $iBest Then
				$iSecond = $iBest
				$iBest = $d
				$sKey = $k
			ElseIf $d < $iSecond Then
				$iSecond = $d
			EndIf
		Next
		If $sKey = "" Or $iBest > 40 Or $iSecond - $iBest < 12 Then Return ""
		$sOut &= $sKey
	Next
	Return $sOut
EndFunc

; ---- pet window ----

Global Const $RL_STATS[5] = ["Strength", "Intellect", "Agility", "Will", "Power"]

; A talent row's background: "T" learned (dark red or dark green), "?" unlearned (salmon "???" row), "-" no row.
Func _RL_RowKind($iRGB)
	Local $r = BitAND(BitShift($iRGB, 16), 0xFF), $g = BitAND(BitShift($iRGB, 8), 0xFF), $b = BitAND($iRGB, 0xFF)
	If $r + $g + $b < 200 Then Return "T"
	If $r >= 150 And $r <= 225 And $g >= 90 And $g <= 145 And $b >= 60 And $b <= 120 And $r - $g >= 50 Then Return "?"
	Return "-"
EndFunc

; The reading (as first written) that _RL_Vote picks, else "".
Func _RL_VoteText($aReads)
	Local $w = _RL_Vote($aReads)
	If $w = "" Then Return ""
	For $s In $aReads
		If StringUpper(StringStripWS($s, 8)) == $w Then Return StringStripWS($s, 7)
	Next
	Return ""
EndFunc

; The reading when every one of at least three agrees (case and extra spaces ignored), else "".
Func _RL_VoteAll($aReads)
	If UBound($aReads) < 3 Then Return ""
	Local $s0 = StringStripWS($aReads[0], 7)
	If $s0 = "" Then Return ""
	For $s In $aReads
		If StringStripWS($s, 7) <> $s0 Then Return "" ; <> ignores case
	Next
	Return $s0
EndFunc

; Each reading matched to a name in $aNames ("" when none); readings that normalise alike are matched once.
Func _RL_MatchAll($aReads, $aNames)
	Local $a = $aReads, $mDone[]
	For $i = 0 To UBound($a) - 1
		Local $k = "#" & _RL_Normalise($a[$i])
		If Not MapExists($mDone, $k) Then $mDone[$k] = _RL_Match($a[$i], $aNames)
		$a[$i] = $mDone[$k]
	Next
	Return $a
EndFunc

; Each reading matched to a name in $aNames ("" when none), then voted.
Func _RL_VoteName($aReads, $aNames)
	Return _RL_VoteText(_RL_MatchAll($aReads, $aNames))
EndFunc

; Each reading parsed by $sParse (_RL_ParseStat / _RL_ParseFraction) to "a/b", voted, and returned as [a, b] or "".
Func _RL_VoteNumbers($aReads, $sParse)
	Local $a = $aReads
	For $i = 0 To UBound($a) - 1
		Local $r = Call($sParse, $a[$i])
		$a[$i] = IsArray($r) ? $r[0] & "/" & $r[1] : ""
	Next
	Local $w = _RL_Vote($a)
	If $w = "" Then Return ""
	Local $p = StringSplit($w, "/", 2), $out[2] = [Number($p[0]), Number($p[1])]
	Return $out
EndFunc

; "SIR TEST PET" -> "Sir Test Pet".
Func _RL_TitleCase($s)
	Local $aW = StringSplit(StringLower($s), " ", 2)
	For $i = 0 To UBound($aW) - 1
		$aW[$i] = StringUpper(StringLeft($aW[$i], 1)) & StringTrimLeft($aW[$i], 1)
	Next
	Local $out = ""
	For $w In $aW
		$out &= ($out = "" ? "" : " ") & $w
	Next
	Return $out
EndFunc

; Map region name -> array of its readings, from the helper's "name<TAB>scale<TAB>text" lines. "" if unreadable.
Func _RL_OcrFile($sFile)
	Local $aL = FileReadToArray($sFile)
	If @error Then Return ""
	Local $m[]
	For $sLine In $aL
		Local $p = StringSplit($sLine, @TAB, 2)
		If UBound($p) < 3 Then ContinueLoop
		If Not MapExists($m, $p[0]) Then
			Local $aE[0]
			$m[$p[0]] = $aE
		EndIf
		Local $a = $m[$p[0]]
		ReDim $a[UBound($a) + 1]
		$a[UBound($a) - 1] = $p[2]
		$m[$p[0]] = $a
	Next
	Return $m
EndFunc

Func _RL_Push(ByRef $a, $v)
	ReDim $a[UBound($a) + 1]
	$a[UBound($a) - 1] = $v
EndFunc

; The pet window from the helper's ocr output (regions from _PS_Regions("pet")). Names are matched against the
; given lists; $sRows is _PS_TalentRows() ("T" learned, "?" unlearned, "-" none, "" unknown). A row OCR found empty
; is skipped unless it is "T"; a "-" row with text is still read, so a misjudged colour can't hide a talent. Returns {Name, Species, Level, XP [cur, max], Stats map, Max map, Talents [], Bad []}, or "" when
; the file can't be read. A field with no 2-of-3 agreement is "" (XP: "", a stat: absent, a talent: "") and named
; in Bad ("Name", "Species", "Level", "XP", a stat name, "Talent 3").
Func _RL_ReadPet($sFile, $aSpecies, $aTalents, $aLevels, $sRows = "")
	Local $mR = _RL_OcrFile($sFile)
	If Not IsMap($mR) Then Return ""
	$aSpecies = _RL_Names($aSpecies)
	$aTalents = _RL_Names($aTalents)
	$aLevels = _RL_Names($aLevels)
	Local $aNone[0], $aBad[0], $aTal[0], $mS[], $mMax[], $m[]
	For $k In StringSplit("name,species,rank,xp,talent1,talent2,talent3,talent4,talent5,talent6," & _ArrayToString($RL_STATS, ","), ",", 2)
		If Not MapExists($mR, $k) Then $mR[$k] = $aNone
	Next
	$m.Name = _RL_TitleCase(_RL_VoteAll($mR.name)) ; no name list to check against, so all three must agree
	$m.Species = _RL_VoteName($mR.species, $aSpecies)
	$m.Level = _RL_VoteName($mR.rank, $aLevels)
	$m.XP = _RL_VoteNumbers($mR.xp, "_RL_ParseFraction")
	If $m.Name = "" Then _RL_Push($aBad, "Name")
	If $m.Species = "" Then _RL_Push($aBad, "Species")
	If $m.Level = "" Then _RL_Push($aBad, "Level")
	If Not IsArray($m.XP) Then _RL_Push($aBad, "XP")
	For $s In $RL_STATS
		Local $v = _RL_VoteNumbers($mR[$s], "_RL_ParseStat")
		If IsArray($v) Then
			$mS[$s] = $v[0]
			$mMax[$s] = $v[1]
		Else
			_RL_Push($aBad, $s)
		EndIf
	Next
	For $i = 1 To 6
		Local $aRead = $mR["talent" & $i], $sKind = StringMid($sRows, $i, 1)
		If $sKind = "?" Then ; one pixel said "not learned": a talent OCR agrees on still wins
			Local $sQ = _RL_VoteName($aRead, $aTalents)
			_RL_Push($aTal, $sQ <> "" ? $sQ : "???")
			ContinueLoop
		EndIf
		If $sKind <> "T" And StringStripWS(_ArrayToString($aRead, ""), 8) = "" Then ContinueLoop
		Local $sName = _RL_VoteName($aRead, $aTalents)
		_RL_Push($aTal, $sName)
		If $sName = "" Then _RL_Push($aBad, "Talent " & $i)
	Next
	$m.Stats = $mS
	$m.Max = $mMax
	$m.Talents = $aTal
	$m.Bad = $aBad
	Return $m
EndFunc

; ---- hatch window and Hatch Kiosk ----

Global Const $RL_RARITY[5] = ["Common", "Uncommon", "Rare", "Ultra-Rare", "Epic"]
; Each rarity word's dark text in a slot row: columns spanned and pixel count (800x600; kiosk.png and hatch_own.png).
Global Const $RL_RARITY_INK[5][2] = [[54, 417], [72, 551], [34, 268], [86, 593], [29, 223]]

; The rarity word a slot row's ink ("dark width, dark count, yellow width, yellow count") shows, else "".
; Width within 2 pixels and count within 5% of the word's, and no yellow text.
Func _RL_InkWord($sInk)
	Local $a = StringSplit($sInk, " ", 2)
	If UBound($a) <> 4 Or Number($a[3]) <> 0 Then Return ""
	For $i = 0 To 4
		If Abs($a[0] - $RL_RARITY_INK[$i][0]) <= 2 And Abs($a[1] - $RL_RARITY_INK[$i][1]) <= $RL_RARITY_INK[$i][1] * 0.05 Then Return $RL_RARITY[$i]
	Next
	Return ""
EndFunc

; The Wow badge from the helper's "n best second" (mean colour differences to the icons): n when the best fits well
; (30 or less) and the runner-up is at least 1.25 times as far, else -1. On the captures: best 10-15, runner-up 1.45x+.
Func _RL_BadgeWow($s)
	Local $a = StringSplit($s, " ", 2)
	If UBound($a) <> 3 Or Not StringIsInt($a[0]) Then Return -1
	Local $n = Number($a[0]), $f = Number($a[1])
	If $n < 1 Or $n > 10 Or $f > 30 Or Number($a[2]) < 1.25 * $f Then Return -1
	Return $n
EndFunc

; The first or last whole-word number of $s (OCR's O, l, I, S read as 0, 1, 1, 5) when it is 1..$iMax, else "".
Func _RL_WordNum($s, $bFirst, $iMax)
	Local $a = StringRegExp($s, "(?<!\S)[0-9OlIS]*[0-9][0-9OlIS]*(?!\S)", 3)
	If @error Then Return ""
	Local $i = $bFirst ? 0 : UBound($a) - 1
	Local $v = _RL_FixNum(StringReplace($a[$i], "S", "5", 0, 1))
	Return ($v >= 1 And $v <= $iMax) ? String($v) : ""
EndFunc

; A learned name is drawn about 7-8.4 pixels per character: a match whose yellow text is far wider or narrower (a word
; OCR dropped, e.g. "DEFENDER'S" for Defender's Rampart) doesn't count.
Func _RL_FitsWidth($sName, $iWidth)
	Local $f = $iWidth / StringLen($sName)
	Return $f >= 5.5 And $f <= 10
EndFunc

; The hatch window or Hatch Kiosk from the helper's ocr output (regions from _PS_Regions("hatch")). Returns
; {Kiosk, Cost, Left, Right} or "" when the file can't be read. Cost: a number, or "" unread. Each side:
; {Name, Species, Wow, Stats, Talents, Derby, Slots, Bad}. Wow: the on-screen badge, -1 when not clear. Stats: map of
; the read stats. Talents, Derby: [x, y] or "". Slots: ten talent names or rarity words, "" unread. Bad: what wasn't
; read ("Name", "Species", a stat, "Talents", "Derby", "Slot 3").
Func _RL_ReadHatch($sFile, $aSpecies, $aTalents)
	Local $mR = _RL_OcrFile($sFile)
	If Not IsMap($mR) Then Return ""
	Local $aNames = $aTalents, $aNone[0], $m[]
	_ArrayAdd($aNames, $RL_RARITY)
	$aNames = _RL_Names($aNames)
	$aSpecies = _RL_Names($aSpecies)
	Local $iKiosk = 0, $aCost = MapExists($mR, "cost") ? $mR.cost : $aNone
	For $i = 0 To UBound($aCost) - 1
		If StringInStr(_RL_Normalise($aCost[$i]), "KIOSK") Then $iKiosk += 1
		$aCost[$i] = _RL_WordNum($aCost[$i], False, 99999999)
	Next
	$m.Kiosk = $iKiosk >= 2
	Local $sCost = _RL_Vote($aCost)
	$m.Cost = ($sCost = "") ? "" : Number($sCost)
	$m.Left = _RL_HatchSide($mR, "L", $aSpecies, $aNames)
	$m.Right = _RL_HatchSide($mR, "R", $aSpecies, $aNames)
	Return $m
EndFunc

; One side ("L" or "R") of _RL_ReadHatch.
Func _RL_HatchSide($mR, $c, $aSpecies, $aNames)
	Local $aNone[0], $aBad[0], $aSlots[10], $mSt[], $m[]
	For $k In StringSplit("name,species,talents,derby,wow,Strength,Intellect,Agility,Will,Power", ",", 2)
		If Not MapExists($mR, $k & $c) Then $mR[$k & $c] = $aNone
	Next
	$m.Name = _RL_TitleCase(_RL_VoteAll($mR["name" & $c]))
	$m.Species = _RL_VoteName($mR["species" & $c], $aSpecies)
	Local $aWow = $mR["wow" & $c]
	$m.Wow = UBound($aWow) ? _RL_BadgeWow($aWow[0]) : -1
	$m.Talents = _RL_VoteNumbers($mR["talents" & $c], "_RL_ParseFraction")
	$m.Derby = _RL_VoteNumbers($mR["derby" & $c], "_RL_ParseFraction")
	If $m.Name = "" Then _RL_Push($aBad, "Name")
	If $m.Species = "" Then _RL_Push($aBad, "Species")
	For $s In $RL_STATS
		Local $a = $mR[$s & $c]
		For $i = 0 To UBound($a) - 1
			$a[$i] = _RL_WordNum($a[$i], $c = "R", 999) ; right page: "248 STRENGTH", left: "STRENGTH 239"
		Next
		Local $v = _RL_Vote($a)
		If $v = "" Then
			_RL_Push($aBad, $s)
		Else
			$mSt[$s] = Number($v)
		EndIf
	Next
	If Not IsArray($m.Talents) Then _RL_Push($aBad, "Talents")
	If Not IsArray($m.Derby) Then _RL_Push($aBad, "Derby")
	For $i = 0 To 9
		Local $aRead = MapExists($mR, "slot" & $c & ($i + 1)) ? $mR["slot" & $c & ($i + 1)] : $aNone
		Local $aInk = MapExists($mR, "ink" & $c & ($i + 1)) ? $mR["ink" & $c & ($i + 1)] : $aNone
		Local $sInk = UBound($aInk) ? $aInk[0] : "", $aW = StringSplit($sInk, " ", 2)
		Local $iYellow = UBound($aW) = 4 ? Number($aW[2]) : 0
		$aRead = _RL_MatchAll($aRead, $aNames)
		For $j = 0 To UBound($aRead) - 1
			If $aRead[$j] <> "" And _ArraySearch($RL_RARITY, $aRead[$j]) < 0 And Not _RL_FitsWidth($aRead[$j], $iYellow) Then $aRead[$j] = ""
		Next
		Local $sVote = _RL_VoteText($aRead), $sWord = _RL_InkWord($sInk)
		; a rarity word needs the ink (OCR misreads them: -RAR for ULTRA-RARE, COMMON for UNCOMMON), and OCR
		; agreeing on anything else than the ink's word makes the row unread
		If $sWord = "" Then
			$aSlots[$i] = _ArraySearch($RL_RARITY, $sVote) < 0 ? $sVote : ""
		Else
			$aSlots[$i] = ($sVote = "" Or $sVote = $sWord) ? $sWord : ""
		EndIf
		If $aSlots[$i] = "" Then _RL_Push($aBad, "Slot " & ($i + 1))
	Next
	$m.Stats = $mSt
	$m.Slots = $aSlots
	$m.Bad = $aBad
	Return $m
EndFunc

; "2 Epic, 3 Ultra-Rare, 1 Uncommon": the rarity words among a hatch side's slots, rarest first. "" when a slot is
; unread (the counts could be wrong) or every slot is learned.
Func _RL_StillToLearn($mSide)
	Local $aSlots = $mSide.Slots, $s = ""
	For $x In $aSlots
		If $x = "" Then Return ""
	Next
	For $i = 4 To 0 Step -1
		Local $n = 0
		For $x In $aSlots
			If $x = $RL_RARITY[$i] Then $n += 1
		Next
		If $n Then $s &= ($s = "" ? "" : ", ") & $n & " " & $RL_RARITY[$i]
	Next
	Return $s
EndFunc

; ---- remembered reads: one ini value per pet ----

; The [Pets] key: the pet name, or one fixed key (not a possible pet name) for every read whose name wasn't read.
Func _RL_PetKey($m)
	Return $m.Name <> "" ? $m.Name : "(name unread)"
EndFunc
; When|Name|Species|Level|XP|Strength|Intellect|Agility|Will|Power|talent count|talents...|Bad...
; XP and stats as "cur/max" ("" when unread). In a value \ | CR LF are written \ \p \r \n.

Func _RL_Esc($s)
	Return StringReplace(StringReplace(StringReplace(StringReplace($s, "\", "\\"), "|", "\p"), @CR, "\r"), @LF, "\n")
EndFunc

Func _RL_Unesc($s)
	$s = StringReplace($s, "\\", Chr(1))
	Return StringReplace(StringReplace(StringReplace(StringReplace($s, "\p", "|"), "\r", @CR), "\n", @LF), Chr(1), "\")
EndFunc

Func _RL_PetToLine($m)
	Local $a[0], $mS = $m.Stats, $mMax = $m.Max, $aXP = $m.XP, $aTal = $m.Talents, $aBad = $m.Bad
	_RL_Push($a, $m.When)
	_RL_Push($a, $m.Name)
	_RL_Push($a, $m.Species)
	_RL_Push($a, $m.Level)
	_RL_Push($a, IsArray($aXP) ? $aXP[0] & "/" & $aXP[1] : "")
	For $s In $RL_STATS
		_RL_Push($a, MapExists($mS, $s) ? $mS[$s] & "/" & $mMax[$s] : "")
	Next
	_RL_Push($a, UBound($aTal))
	For $s In $aTal
		_RL_Push($a, $s)
	Next
	For $s In $aBad
		_RL_Push($a, $s)
	Next
	Local $sOut = ""
	For $i = 0 To UBound($a) - 1
		$sOut &= ($i ? "|" : "") & _RL_Esc($a[$i])
	Next
	Return $sOut
EndFunc

; The map _RL_PetToLine wrote (plus When), or "" for a malformed line.
Func _RL_PetFromLine($sLine)
	Local $a = StringSplit($sLine, "|", 2)
	If UBound($a) < 11 Or Not StringIsDigit($a[10]) Or UBound($a) < 11 + Number($a[10]) Then Return ""
	For $i = 0 To UBound($a) - 1
		$a[$i] = _RL_Unesc($a[$i])
	Next
	Local $m[], $mS[], $mMax[], $aTal[0], $aBad[0]
	$m.When = $a[0]
	$m.Name = $a[1]
	$m.Species = $a[2]
	$m.Level = $a[3]
	$m.XP = _RL_ParseFraction($a[4])
	For $i = 0 To 4
		Local $v = _RL_ParseFraction($a[5 + $i])
		If Not IsArray($v) Then ContinueLoop
		$mS[$RL_STATS[$i]] = $v[0]
		$mMax[$RL_STATS[$i]] = $v[1]
	Next
	For $i = 11 To UBound($a) - 1
		If $i < 11 + Number($a[10]) Then
			_RL_Push($aTal, $a[$i])
		Else
			_RL_Push($aBad, $a[$i])
		EndIf
	Next
	$m.Stats = $mS
	$m.Max = $mMax
	$m.Talents = $aTal
	$m.Bad = $aBad
	Return $m
EndFunc
