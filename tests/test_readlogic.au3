#include "Assert.au3"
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
_AssertDone()
