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

; Glyphs and digits
; 3-wide "1", an all-zero gap column, a 3-wide "3"
Local $aImg[5] = ["010" & "0" & "111", "110" & "0" & "001", "010" & "0" & "011", "010" & "0" & "001", "111" & "0" & "111"]
Local $aG = _RL_Glyphs($aImg)
_Assert(UBound($aG) = 2, "two glyphs")
_Assert($aG[0] = "010|110|010|010|111" And $aG[1] = "111|001|011|001|111", "glyph strings")
Local $mM[]
$mM["1"] = "010|110|010|010|111"
$mM["3"] = "111|001|011|001|111"
_Assert(_RL_Digits($aImg, $mM) = "13", "digits 13")
Local $aImg2[5] = ["010" & "0" & "111", "110" & "0" & "001", "010" & "0" & "011", "010" & "0" & "001", "111" & "0" & "110"]
_Assert(_RL_Digits($aImg2, $mM) = "13", "digits one pixel off")
Local $aImg3[5] = ["101" & "0" & "111", "010" & "0" & "001", "101" & "0" & "011", "010" & "0" & "001", "101" & "0" & "111"]
_Assert(_RL_Digits($aImg3, $mM) = "", "digits unknown glyph")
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
_AssertDone()
