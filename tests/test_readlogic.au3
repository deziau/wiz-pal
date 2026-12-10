#include "Assert.au3"
#include <Array.au3>
#include "..\src\ReadLogic.au3"

; Vote
Local $a1[3] = ["231", "x 31", "231"]
_Assert(_RL_Vote($a1) = "231", "vote 231")
Local $a2[3] = ["20", "", "205"]
_Assert(_RL_Vote($a2) = "", "vote no agreement")
Local $a3[3] = ["101/1128", "01/112", "101/1128"]
_Assert(_RL_Vote($a3) = "101/1128", "vote fraction")
Local $a4[4] = ["A", "A", "B", "B"]
_Assert(_RL_Vote($a4) = "", "vote two pairs")
Local $a5[3] = ["231", "231", "205"]
_Assert(_RL_Vote($a5) = "231", "vote majority")

; ParseStat
Local $r = _RL_ParseStat("MAX (231)")
_Assert(IsArray($r) And $r[0] = 231 And $r[1] = 231, "stat MAX (231)")
$r = _RL_ParseStat("x (205)")
_Assert(IsArray($r) And $r[0] = 205 And $r[1] = 205, "stat x (205)")
$r = _RL_ParseStat("180/231")
_Assert(IsArray($r) And $r[0] = 180 And $r[1] = 231, "stat 180/231")
$r = _RL_ParseStat("MAX (2O5)")
_Assert(IsArray($r) And $r[0] = 205 And $r[1] = 205, "stat O as 0")
_Assert(_RL_ParseStat("MAX") = "", "stat MAX alone")
_Assert(_RL_ParseStat("(II)") = "", "stat no real digit")
_Assert(_RL_ParseStat("(OO)") = "", "stat OO")
_Assert(_RL_ParseStat("lI/OO") = "", "stat lI/OO")
_Assert(_RL_ParseStat("250/231") = "", "stat cur above max")
_Assert(_RL_ParseStat("0/0") = "", "stat max zero")
_Assert(_RL_ParseStat("180 (231)") = "", "stat with a number before (n) is not read as maxed")

; ParseFraction
$r = _RL_ParseFraction("1466/2125")
_Assert(IsArray($r) And $r[0] = 1466 And $r[1] = 2125, "fraction 1466/2125")
$r = _RL_ParseFraction("01/112")
_Assert(IsArray($r) And $r[0] = 1 And $r[1] = 112, "fraction 01/112")
_Assert(_RL_ParseFraction("nothing") = "", "fraction none")
_Assert(_RL_ParseFraction("lI/OO") = "", "fraction no real digit")
_Assert(_RL_ParseFraction("5/0") = "", "fraction b zero")
_Assert(_RL_ParseFraction("7/6") = "", "fraction a above b")

; Normalise
_Assert(_RL_Normalise("Pain-Brinc" & ChrW(0xC6) & "r 5") = "PAINBRINCERS", "normalise")

; Match
Local $aN[8] = ["Pain-Bringer", "Pain-Giver", "Spell-Proof", "Storm-Giver", "Storm-Bringer", "Fairy Friend", "Unicorn", "Scaly Frillasaur"]
_Assert(_RL_Match("PAIN-BRINC" & ChrW(0xC6) & "R", $aN) = "Pain-Bringer", "match Pain-Bringer")
_Assert(_RL_Match("SPELL-PROOF .1", $aN) = "Spell-Proof", "match Spell-Proof")
_Assert(_RL_Match("STORM-GMR", $aN) = "Storm-Giver", "match Storm-Giver")
_Assert(_RL_Match("SCALY FRILLASALR", $aN) = "Scaly Frillasaur", "match Scaly Frillasaur")
_Assert(_RL_Match("XYZZY", $aN) = "", "match none")
_Assert(_RL_Lev("KITTEN", "SITTING") = 3 And _RL_Lev("KITTEN", "SITTING", 2) = 2 And _RL_Lev("ABC", "ABCDEFG", 3) = 3 And _RL_Lev("", "AB") = 2, "Lev and its cap")
; the length filter, the cap and matching each reading once change nothing: every reading in the ocr fixtures, against
; a list with near names, gives what plain matching (every name, exact distances) gives
Local $aMix[0]
_ArrayAdd($aMix, $aN)
_ArrayAdd($aMix, "Tanuki|Frontier Dragon|Frontier Drake|Trojan Horse|Trojan Pony|Scaly Dragon|Rain Gnome|Defender|Defender's Rampart|Life-Bringer|Life-Giver|Epic|Rare|Common|Uncommon|Ultra-Rare|Baby|Teen|Adult|Ancient|Mega|Ultra")
Local $aMixN = _RL_Names($aMix), $iSame = 0, $iAll = 0, $iHit = 0
For $sF In StringSplit("ocr_pet.txt,ocr_kiosk.txt,ocr_hatch.txt", ",", 2)
	Local $mF = _RL_OcrFile(@ScriptDir & "\fixtures\" & $sF)
	For $k In MapKeys($mF)
		Local $aF = $mF[$k], $aGot = _RL_MatchAll($aF, $aMixN)
		For $i = 0 To UBound($aF) - 1
			Local $sWant = _T_PlainMatch($aF[$i], $aMix)
			$iAll += 1
			If $sWant <> "" Then $iHit += 1
			If $aGot[$i] == $sWant And _RL_Match($aF[$i], $aMix) == $sWant Then
				$iSame += 1
			Else
				ConsoleWrite("differs: " & $aF[$i] & " -> " & $aGot[$i] & " / plain " & $sWant & @CRLF)
			EndIf
		Next
	Next
Next
_Assert($iAll > 300 And $iHit > 30 And $iSame = $iAll, "fast matching = plain matching on " & $iSame & " of " & $iAll & " readings (" & $iHit & " matched)")

; Glyphs and digits
; 3-wide "1", an all-zero gap column, a 3-wide "3"
Local $aImg[5] = ["010" & "0" & "111", "110" & "0" & "001", "010" & "0" & "011", "010" & "0" & "001", "111" & "0" & "111"]
Local $aG = _RL_Glyphs($aImg)
_Assert(UBound($aG) = 2, "two glyphs")
_Assert($aG[0] = "010|110|010|010|111" And $aG[1] = "111|001|011|001|111", "glyph strings")
; NormGlyph: trimmed to the ink, 16 rows, width in proportion, centred in 16 columns
Local $sN = _RL_NormGlyph("0000|0110|0110|0110|0110|0000")
_Assert(StringLen($sN) = 256 And StringLeft($sN, 16) = "0000111111110000" And StringLen(StringReplace($sN, "0", "")) = 128, "NormGlyph: a 2x4 block becomes an 8x16 bar, centred: " & StringLeft($sN, 16))
_Assert(_RL_NormGlyph("000|000") = "", "NormGlyph: no ink")
_Assert(StringLeft(_RL_NormGlyph("1|1|1"), 16) = "0000011111000000" And StringLeft(_RL_NormGlyph("1111|0000"), 16) = "1111111111111111", "NormGlyph: width 16/3 rounds to 5; a wide glyph clamps to 16")
$sN = _RL_NormGlyph("10|01")
_Assert(StringMid($sN, 1, 16) = "1111111100000000" And StringMid($sN, 241, 16) = "0000000011111111", "NormGlyph: nearest-neighbour sampling of a 2x2 diagonal")
; Synthetic 12-row digits (not the game font): "1", "3", "0"
Local $a1[12] = ["00011000", "00111000", "01111000", "00011000", "00011000", "00011000", "00011000", "00011000", "00011000", "00011000", "00011000", "01111110"]
Local $a3[12] = ["11111110", "11111111", "00000011", "00000011", "00111110", "00111110", "00000011", "00000011", "00000011", "11000011", "11111111", "01111110"]
Local $a0[12] = ["00111100", "01111110", "11000011", "11000011", "11000011", "11000011", "11000011", "11000011", "11000011", "11000011", "01111110", "00111100"]
Local $mM[]
$mM["1"] = _ArrayToString($a1, "|")
$mM["3"] = _ArrayToString($a3, "|")
$mM["0"] = _ArrayToString($a0, "|")
_Assert(_RL_Digits(_T_Side($a1, $a3), $mM) = "13", "digits 13")
Local $a3b = $a3
$a3b[5] = "00111100"
$a3b[11] = "11111110"
_Assert(_RL_Digits(_T_Side($a1, $a3b), $mM) = "13", "digits a few pixels off")
_Assert(_RL_Digits(_T_Side(_T_Twice($a1), _T_Twice($a3)), $mM) = "13", "digits drawn at 2x scale match the 1x masks")
Local $aBlock[12]
For $i = 0 To 11
	$aBlock[$i] = "11111111"
Next
_Assert(_RL_Digits(_T_Side($a1, $aBlock), $mM) = "", "digits unknown glyph: the whole read fails")
Local $mAmb = $mM
$mAmb["8"] = StringReplace($mM["3"], "00111110|00111110", "00111111|00111111")
_Assert(_RL_Digits(_T_Side($a1, $a3), $mAmb) = "", "digits ambiguous: two masks within 12 of each other give nothing")
; stray frame pixels (a few pixels, or ink under 11 rows high) are dropped before matching
Local $aStray = _T_Side($a1, $a3)
For $i = 0 To 11
	$aStray[$i] = ($i = 11 ? "1" : "0") & "0" & $aStray[$i] & "0" & ($i >= 2 And $i <= 10 ? "111" : "000")
Next
_Assert(_RL_Digits($aStray, $mM) = "13", "digits: a lone pixel and a 9-row blob are dropped")
_Assert(_RL_Digits($aImg, $mM) = "", "digits: nothing left after dropping small glyphs")
; a digit cut by the box edge fails the read (here "3" against the right edge, then "1" against the left one)
Local $aCut = _T_Side($a1, $a3), $aCut2 = _T_Side($a1, $a3)
For $i = 0 To 11
	$aCut[$i] = StringTrimRight($aCut[$i], 1)
	$aCut2[$i] = StringTrimLeft($aCut2[$i], 4)
Next
_Assert(_RL_Digits($aCut, $mM) = "" And _RL_Digits($aCut2, $mM) = "", "digits: a glyph touching the first or last column fails the read")
_Assert(_RL_Digits($aStray, $mM) = "13", "digits: a dropped stray pixel in the first column doesn't fail it")
Local $aSliver = _T_Side($a1, $a3)
For $i = 0 To 11
	$aSliver[$i] &= "01"
Next
_Assert(_RL_Digits($aSliver, $mM) = "", "digits: a 1-column, 12-row sliver at the right edge (a cut digit) fails the read")
; Talent row backgrounds sampled from the pet window capture
_Assert(_RL_RowKind(0x3D0000) = "T" And _RL_RowKind(0x004308) = "T", "row kind: dark red and dark green rows are learned")
_Assert(_RL_RowKind(0xB97354) = "?", "row kind: salmon ??? row")
_Assert(_RL_RowKind(0xB39169) = "-", "row kind: parchment, no row")

; ReadPet: a real ocr run on .superpowers\captures\petstats.png (pet name replaced by Test Pet)
Local $sOcr = @ScriptDir & "\fixtures\ocr_pet.txt"
Local $aSp[4] = ["Scaly Frillasaur", "Scaly Dragon", "Rain Gnome", "Frontier Dragon"]
Local $aTal[7] = ["Pain-Bringer", "Pain-Giver", "Spell-Proof", "Fairy Friend", "Unicorn", "Storm-Giver", "Storm-Bringer"]
Local $aLv[7] = ["Baby", "Teen", "Adult", "Ancient", "Epic", "Mega", "Ultra"]
Local $mP = _RL_ReadPet($sOcr, $aSp, $aTal, $aLv, "TTTT?T")
_Assert(IsMap($mP), "ReadPet gives a map")
If Not IsMap($mP) Then _AssertDone()
_Assert($mP.Name == "Test Pet" And $mP.Species = "Scaly Frillasaur" And $mP.Level = "Epic", "ReadPet name, species, level: " & $mP.Name & ", " & $mP.Species & ", " & $mP.Level)
Local $aXP = $mP.XP
_Assert(IsArray($aXP) And $aXP[0] = 1466 And $aXP[1] = 2125, "ReadPet XP 1466/2125")
Local $mSt = $mP.Stats, $mMx = $mP.Max, $sSt = ""
For $s In $RL_STATS
	$sSt &= (MapExists($mSt, $s) ? $mSt[$s] & "/" & $mMx[$s] : "-") & " "
Next
_Assert($sSt = "231/231 205/205 231/231 237/237 224/224 ", "ReadPet stats: " & $sSt)
_Assert(_ArrayToString($mP.Talents, ",") = "Pain-Bringer,Spell-Proof,Fairy Friend,Unicorn,???,Storm-Giver", "ReadPet talents: " & _ArrayToString($mP.Talents, ","))
_Assert(UBound($mP.Bad) = 0, "ReadPet Bad empty: " & _ArrayToString($mP.Bad, ","))
$mP = _RL_ReadPet($sOcr, $aSp, $aTal, $aLv, "TTTT??")
_Assert(_ArrayToString($mP.Talents, ",") = "Pain-Bringer,Spell-Proof,Fairy Friend,Unicorn,???,Storm-Giver", "ReadPet: a '?' row with a voted talent keeps it, an empty one is ???")
$mP = _RL_ReadPet($sOcr, $aSp, $aTal, $aLv, "TTTT--")
_Assert(_ArrayToString($mP.Talents, ",") = "Pain-Bringer,Spell-Proof,Fairy Friend,Unicorn,Storm-Giver" And UBound($mP.Bad) = 0, "ReadPet: an empty '-' row is skipped, a '-' row with text is still read")

; the three zoom levels disagree on Intellect: it goes into Bad and is left out
Local $sTxt = FileRead($sOcr), $aBadScale[3] = ["MAX(205)", "MAX(250)", "MAX(209)"]
For $i = 0 To 2
	$sTxt = StringRegExpReplace($sTxt, "(?m)^Intellect\t" & ($i + 2) & "\t.*$", "Intellect" & @TAB & ($i + 2) & @TAB & $aBadScale[$i])
Next
Local $sBad = @TempDir & "\pdp_ocr_bad.txt"
FileDelete($sBad)
FileWrite($sBad, $sTxt)
$mP = _RL_ReadPet($sBad, $aSp, $aTal, $aLv, "TTTT?T")
_Assert(_ArrayToString($mP.Bad, ",") = "Intellect", "corrupt Intellect -> Bad = Intellect: " & _ArrayToString($mP.Bad, ","))
_Assert(Not MapExists($mP.Stats, "Intellect") And Not MapExists($mP.Max, "Intellect") And ($mP.Stats).Strength = 231, "corrupt Intellect left out, others kept")
; remembered reads: one ini line, round trip with | CR LF and \ escaped
$mP = _RL_ReadPet($sOcr, $aSp, $aTal, $aLv, "TTTT?T")
$mP.When = "20261210120400"
$mP.Name = "A|B" & @CRLF & "C\p"
Local $sLine = _RL_PetToLine($mP)
_Assert(Not StringInStr($sLine, @CR) And Not StringInStr($sLine, @LF) And StringInStr($sLine, "A\pB\r\nC\\p"), "PetToLine escapes: " & $sLine)
Local $mQ = _RL_PetFromLine($sLine)
_Assert(IsMap($mQ) And $mQ.Name = $mP.Name And $mQ.When = "20261210120400" And $mQ.Species = "Scaly Frillasaur" And $mQ.Level = "Epic", "PetFromLine name, when, species, level")
_Assert(IsArray($mQ.XP) And ($mQ.XP)[0] = 1466 And ($mQ.XP)[1] = 2125 And ($mQ.Stats).Will = 237 And ($mQ.Max).Power = 224, "PetFromLine XP and stats")
_Assert(_ArrayToString($mQ.Talents, ",") = "Pain-Bringer,Spell-Proof,Fairy Friend,Unicorn,???,Storm-Giver" And UBound($mQ.Bad) = 0, "PetFromLine talents and Bad")
$mP = _RL_ReadPet($sBad, $aSp, $aTal, $aLv, "TTTT?T")
$mQ = _RL_PetFromLine(_RL_PetToLine($mP))
_Assert(_ArrayToString($mQ.Bad, ",") = "Intellect" And Not MapExists($mQ.Stats, "Intellect") And ($mQ.Stats).Strength = 231, "PetFromLine keeps Bad and the missing stat")
_Assert(_RL_PetFromLine("x|y") = "", "PetFromLine: short line -> empty string")
; the pet name needs all three readings to agree (case and extra spaces ignored)
Local $aNames[3][3] = [["COTOM TEST PET", "cmom TEST PET", "cm0kL TEST PET"], ["COTOM TEST PET", "Cotom  Test Pet", "cm0kL TEST PET"], ["SIR TEST PET", "Sir  Test Pet", "sir test pet"]]
Local $aWant[3] = ["", "", "Sir Test Pet"]
For $k = 0 To 2
	$sTxt = FileRead($sOcr)
	For $i = 0 To 2
		$sTxt = StringRegExpReplace($sTxt, "(?m)^name\t" & ($i + 2) & "\t.*$", "name" & @TAB & ($i + 2) & @TAB & $aNames[$k][$i])
	Next
	FileDelete($sBad)
	FileWrite($sBad, $sTxt)
	$mP = _RL_ReadPet($sBad, $aSp, $aTal, $aLv, "TTTT?T")
	_Assert($mP.Name == $aWant[$k] And _ArrayToString($mP.Bad, ",") = ($aWant[$k] = "" ? "Name" : ""), "name readings " & $k & " -> '" & $mP.Name & "', Bad " & _ArrayToString($mP.Bad, ","))
Next
_Assert($mP.Species = "Scaly Frillasaur" And ($mP.Stats).Power = 224 And UBound($mP.Talents) = 6, "unread name leaves the rest read")
_Assert(_RL_PetKey($mP) = "Sir Test Pet", "PetKey: the name")
$mP.Name = ""
_Assert(_RL_PetKey($mP) = "(name unread)", "PetKey: one fixed key for unnamed reads")
FileDelete($sBad)
_Assert(_RL_ReadPet(@ScriptDir & "\nope.txt", $aSp, $aTal, $aLv, "") = "", "ReadPet: missing file -> empty string")

; ---- hatch window and Hatch Kiosk ----
_Assert(_RL_BadgeWow("8 15.0 21.7") = 8 And _RL_BadgeWow("10 11.8 30.4") = 10, "badge: clear best -> its Wow")
_Assert(_RL_BadgeWow("10 64.3 67.8") = -1 And _RL_BadgeWow("8 15.0 17.0") = -1 And _RL_BadgeWow("") = -1 And _RL_BadgeWow("x") = -1, "badge: poor fit, close runner-up or nothing -> -1")
_Assert(_RL_InkWord("29 223 0 0") = "Epic" And _RL_InkWord("34 268 0 0") = "Rare" And _RL_InkWord("54 417 0 0") = "Common", "ink: Epic, Rare, Common")
_Assert(_RL_InkWord("72 552 0 0") = "Uncommon" And _RL_InkWord("86 596 0 0") = "Ultra-Rare" And _RL_InkWord("87 591 0 0") = "Ultra-Rare", "ink: Uncommon, Ultra-Rare")
_Assert(_RL_InkWord("235 4226 60 454") = "" And _RL_InkWord("29 300 0 0") = "" And _RL_InkWord("") = "", "ink: learned row, wrong count, nothing -> no rarity")

; ReadHatch: real ocr runs on .superpowers\captures\kiosk.png and hatch_own.png (pet names replaced by Test Pet / Partner Pet)
Local $aHSp[9] = ["Tanuki", "Frontier Dragon", "Trojan Horse", "Scaly Frillasaur", "Scaly Dragon", "Rain Gnome", "Frontier Drake", "Trojan Pony", "Tanuki Spirit"]
Local $aHTal[15] = ["Pain-Bringer", "Pain-Giver", "Defender", "Defender's Rampart", "Pierce Train", "Guardian Wall", "Spell-Proof", "Unicorn", _
		"Life Striker", "Entangle", "Life-Bringer", "Life-Giver", "Fairy Friend", "Storm-Giver", "Spell-Defying"]
Local $mH = _RL_ReadHatch(@ScriptDir & "\fixtures\ocr_kiosk.txt", $aHSp, $aHTal)
_Assert(IsMap($mH), "ReadHatch gives a map")
If Not IsMap($mH) Then _AssertDone()
_Assert(IsMap($mH.Left) And IsMap($mH.Right), "ReadHatch: Left and Right")
_Assert($mH.Kiosk = True And $mH.Cost = 104997, "kiosk: Kiosk flag and cost 104997 (" & $mH.Kiosk & ", " & $mH.Cost & ")")
Local $mL = $mH.Left, $mR = $mH.Right
_Assert($mL.Species = "Tanuki" And $mR.Species = "Frontier Dragon", "kiosk species: " & $mL.Species & " x " & $mR.Species)
_Assert($mL.Name == "Test Pet" And $mR.Name = "", "kiosk names: 3 of 3 read, 2 of 3 not (" & $mL.Name & "|" & $mR.Name & ")")
_Assert($mL.Wow = 8 And $mR.Wow = 10, "kiosk Wow badges 8 and 10 (" & $mL.Wow & ", " & $mR.Wow & ")")
_Assert(_T_HatchStats($mL) = "239 205 245 242 209" And _T_HatchStats($mR) = "248 248 260 260 244", "kiosk stats, number last (left) and first (right): " & _T_HatchStats($mL) & " / " & _T_HatchStats($mR))
_Assert(_ArrayToString($mL.Talents, "/") = "2/5" And _ArrayToString($mL.Derby, "/") = "2/5" And _ArrayToString($mR.Talents, "/") = "5/5" And _ArrayToString($mR.Derby, "/") = "5/5", "kiosk Talents and Derby x/5")
_Assert(_ArrayToString($mL.Slots, ",") = "Epic,Defender,Pain-Bringer,Epic,Rare,Uncommon,Epic,Common,Ultra-Rare,Uncommon", "kiosk left slots: " & _ArrayToString($mL.Slots, ","))
; right slot 10 reads DEFENDER'S twice (-> Defender) and DEFENDER'S RANDART once: its yellow text is far too wide for "Defender"
_Assert(_ArrayToString($mR.Slots, ",") = "Pierce Train,Guardian Wall,Epic,Spell-Proof,Epic,Epic,Epic,Unicorn,Epic,", "kiosk right slots: " & _ArrayToString($mR.Slots, ","))
_Assert(UBound($mL.Slots) = 10 And UBound($mR.Slots) = 10, "ten slots per side")
_Assert(_ArrayToString($mL.Bad, ",") = "" And _ArrayToString($mR.Bad, ",") = "Name,Slot 10", "kiosk Bad: " & _ArrayToString($mL.Bad, ",") & " / " & _ArrayToString($mR.Bad, ","))

$mH = _RL_ReadHatch(@ScriptDir & "\fixtures\ocr_hatch.txt", $aHSp, $aHTal)
$mL = $mH.Left
$mR = $mH.Right
_Assert($mH.Kiosk = False And $mH.Cost = 31875, "own hatch: no Kiosk, cost 31875 (" & $mH.Kiosk & ", " & $mH.Cost & ")")
_Assert($mL.Species = "Trojan Horse" And $mR.Species = "Scaly Frillasaur" And $mL.Name == "Partner Pet" And $mR.Name == "Test Pet", "own hatch species and names")
_Assert($mL.Wow = 9 And $mR.Wow = 8, "own hatch Wow badges 9 and 8 (" & $mL.Wow & ", " & $mR.Wow & ")")
_Assert(_T_HatchStats($mL) = "180 205 180 200 200" And _T_HatchStats($mR) = "231 205 231 237 224", "own hatch stats: " & _T_HatchStats($mL) & " / " & _T_HatchStats($mR))
_Assert(_ArrayToString($mL.Talents, "/") = "3/5" And _ArrayToString($mR.Talents, "/") = "4/5" And _ArrayToString($mR.Derby, "/") = "4/5", "own hatch Talents and Derby")
; left slot 7 is Life-Bringer, read LIFE-QINGER: 2 from Life-Bringer but only 3 from Life-Giver, so it stays unread
_Assert(_ArrayToString($mL.Slots, ",") = "Life Striker,Entangle,Rare,Uncommon,Uncommon,Uncommon,,Epic,Ultra-Rare,Ultra-Rare", "own hatch left slots: " & _ArrayToString($mL.Slots, ","))
_Assert(_ArrayToString($mL.Bad, ",") = "Slot 7" And _ArrayToString($mR.Bad, ",") = "", "own hatch Bad: " & _ArrayToString($mL.Bad, ",") & " / " & _ArrayToString($mR.Bad, ","))
_Assert(_ArrayToString($mR.Slots, ",") = "Pain-Bringer,Ultra-Rare,Spell-Proof,Rare,Fairy Friend,Epic,Ultra-Rare,Unicorn,Ultra-Rare,Uncommon", "own hatch right slots: " & _ArrayToString($mR.Slots, ","))
_Assert(_RL_StillToLearn($mR) = "1 Epic, 3 Ultra-Rare, 1 Rare, 1 Uncommon", "still to learn, rarest first: " & _RL_StillToLearn($mR))
Local $aSl = $mR.Slots
$aSl[9] = ""
$mR.Slots = $aSl
_Assert(_RL_StillToLearn($mR) = "", "still to learn: nothing when a slot is unread")

; the three zoom levels disagree on the left Strength: it goes into Bad and is left out
$sTxt = FileRead(@ScriptDir & "\fixtures\ocr_kiosk.txt")
Local $aBadStr[3] = ["239", "STRENGTH 250", "209"]
For $i = 0 To 2
	$sTxt = StringRegExpReplace($sTxt, "(?m)^StrengthL\t" & ($i + 2) & "\t.*$", "StrengthL" & @TAB & ($i + 2) & @TAB & $aBadStr[$i])
Next
FileDelete($sBad)
FileWrite($sBad, $sTxt)
$mH = _RL_ReadHatch($sBad, $aHSp, $aHTal)
$mL = $mH.Left
_Assert(_ArrayToString($mL.Bad, ",") = "Strength" And Not MapExists($mL.Stats, "Strength") And ($mL.Stats).Intellect = 205, "left Strength 239/250/209 -> Bad, others kept: " & _ArrayToString($mL.Bad, ","))
; slot 1 is an Epic row: OCR agreeing on a talent there is dropped (no yellow text), on another rarity word it makes
; the slot unread
Local $aSay[2][2] = [["DEFENDER", "Epic"], ["RARE", ""]]
For $i = 0 To 1
	$sTxt = StringRegExpReplace(FileRead(@ScriptDir & "\fixtures\ocr_kiosk.txt"), "(?m)^(slotL1\t\d\t).*$", "${1}" & $aSay[$i][0])
	FileDelete($sBad)
	FileWrite($sBad, $sTxt)
	$mH = _RL_ReadHatch($sBad, $aHSp, $aHTal)
	$mL = $mH.Left
	_Assert(($mL.Slots)[0] = $aSay[$i][1] And _ArrayToString($mL.Bad, ",") = ($aSay[$i][1] = "" ? "Slot 1" : ""), "OCR says " & $aSay[$i][0] & ", ink says Epic -> slot 1 '" & ($mL.Slots)[0] & "'")
Next
; OCR agreeing on a rarity word the ink doesn't confirm: unread (the ink is a near miss, or the row is learned)
Local $aNoInk[3][4] = [["-RAR", "-RAR", "ULTRA-RARE", "87 640 0 0"], ["COMMON", "COMMON", "UNCOMMON", "72 620 0 0"], ["EPIC", "EPIC", "", "235 4226 60 454"]]
For $i = 0 To 2
	$sTxt = FileRead(@ScriptDir & "\fixtures\ocr_kiosk.txt")
	For $j = 0 To 2
		$sTxt = StringRegExpReplace($sTxt, "(?m)^slotL1\t" & ($j + 2) & "\t.*$", "slotL1" & @TAB & ($j + 2) & @TAB & $aNoInk[$i][$j])
	Next
	$sTxt = StringRegExpReplace($sTxt, "(?m)^inkL1\tink\t.*$", "inkL1" & @TAB & "ink" & @TAB & $aNoInk[$i][3])
	FileDelete($sBad)
	FileWrite($sBad, $sTxt)
	$mH = _RL_ReadHatch($sBad, $aHSp, $aHTal)
	$mL = $mH.Left
	_Assert(($mL.Slots)[0] = "" And _ArrayToString($mL.Bad, ",") = "Slot 1", $aNoInk[$i][0] & "|" & $aNoInk[$i][1] & "|" & $aNoInk[$i][2] & " with ink " & $aNoInk[$i][3] & " -> unread ('" & ($mL.Slots)[0] & "')")
Next
FileDelete($sBad)
_Assert(_RL_ReadHatch(@ScriptDir & "\nope.txt", $aHSp, $aHTal) = "", "ReadHatch: missing file -> empty string")
_AssertDone()

; "239 205 245 242 209": a hatch side's stats, "-" for one not read.
Func _T_HatchStats($m)
	Local $s = "", $mS = $m.Stats
	For $k In $RL_STATS
		$s &= ($s = "" ? "" : " ") & (MapExists($mS, $k) ? $mS[$k] : "-")
	Next
	Return $s
EndFunc

; _RL_Match as first written: every name, exact distances.
Func _T_PlainMatch($s, $aNames)
	Local $n = _RL_Normalise($s)
	If $n = "" Then Return ""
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
	If $iBest > Int(StringLen($n) / 4) + 1 Or $iSecond - $iBest < 2 Then Return ""
	Return $sBest
EndFunc

; Two glyphs (equal row counts, top-aligned) side by side with a blank column between them and one on each side.
Func _T_Side($aL, $aR)
	Local $a[UBound($aL)]
	For $i = 0 To UBound($aL) - 1
		$a[$i] = "0" & $aL[$i] & "0" & $aR[$i] & "0"
	Next
	Return $a
EndFunc

; A glyph at twice the size: each pixel becomes 2x2.
Func _T_Twice($aG)
	Local $a[UBound($aG) * 2]
	For $i = 0 To UBound($aG) - 1
		Local $s = ""
		For $c In StringSplit($aG[$i], "", 2)
			$s &= $c & $c
		Next
		$a[2 * $i] = $s
		$a[2 * $i + 1] = $s
	Next
	Return $a
EndFunc
