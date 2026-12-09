#include "Assert.au3"
#include "..\src\TalentLogic.au3"

Func _T($sName, $s1, $s2, $s3, $fMod, $vPer, $sKind = "damage", $sSchool = "All")
	Local $m[]
	$m.Name = $sName
	$m.Stat1 = $s1
	$m.Stat2 = $s2
	$m.Stat3 = $s3
	$m.Mod = $fMod
	$m.PerPoint = $vPer
	$m.Kind = $sKind
	$m.School = $sSchool
	Return $m
EndFunc

Func _S($iStr, $iInt, $iAgi, $iWill, $iPow)
	Local $m[]
	$m.Strength = $iStr
	$m.Intellect = $iInt
	$m.Agility = $iAgi
	$m.Will = $iWill
	$m.Power = $iPow
	Return $m
EndFunc

Local $mS = _S(231, 205, 231, 237, 224)
Local $mPainBringer = _T("Pain-Bringer", "Strength", "Will", "Power", 0.5, 0.005)
Local $mPainGiver = _T("Pain-Giver", "Strength", "Will", "Power", 0.5, 0.01)
Local $mStormGiver = _T("Storm-Giver", "Strength", "Will", "Power", 0.5, 0.01, "damage", "Storm")
Local $mSpellProof = _T("Spell-Proof", "Agility", "Strength", "Power", 0.5, 0.016, "resist")
Local $mMay = _T("Cast", "", "", "", 0, "", "maycast")

_Assert(Abs(_TAL_Value($mPainBringer, $mS) - 2.9) < 0.001, "Pain-Bringer 2.9")
_Assert(Abs(_TAL_Value($mPainGiver, $mS) - 5.8) < 0.001, "Pain-Giver 5.8")
_Assert(Abs(_TAL_Value($mStormGiver, $mS) - 5.8) < 0.001, "Storm-Giver 5.8")
_Assert(Abs(_TAL_Value($mSpellProof, $mS) - 9.184) < 0.001, "Spell-Proof 9.184")
_Assert(_TAL_Value($mMay, $mS) = -1, "no formula is -1")

_Assert(_TAL_Shown(5.8) = 6, "shown 5.8")
_Assert(_TAL_Shown(5.5) = 6, "shown 5.5")
_Assert(_TAL_Shown(5.49) = 5, "shown 5.49")
_Assert(_TAL_Shown(550 * 0.01) = 6, "shown float edge")

Local $mS2 = _S(200, 0, 0, 241, 200)
Local $mMax = _S(200, 0, 0, 255, 250)
Local $mH = _TAL_Hint($mPainGiver, $mS2, $mMax)
_Assert(IsMap($mH), "hint is a map")
If IsMap($mH) Then
	_Assert($mH.Stat = "Will", "hint stat Will")
	_Assert($mH.Points = 9, "hint 9 points")
	_Assert($mH.Shown = 6, "hint shown 6")
EndIf

$mMax.Will = 241
_Assert(_TAL_Hint($mPainGiver, $mS2, $mMax) = "", "18 points over limit gives none")
Local $mH2 = _TAL_Hint($mPainGiver, $mS2, $mMax, 20)
_Assert(IsMap($mH2), "limit 20 gives a hint")
If IsMap($mH2) Then
	_Assert($mH2.Stat = "Power", "limit 20 stat Power")
	_Assert($mH2.Points = 18, "limit 20 points 18")
	_Assert($mH2.Shown = 6, "limit 20 shown 6")
EndIf
_Assert(_TAL_Hint($mMay, $mS2, $mMax) = "", "may-cast has no hint")

_Assert(_TAL_KindText($mPainGiver) = "damage, all", "kind text damage")
_Assert(_TAL_KindText(_T("X", "", "", "", 0, 0.01, "resist", "Storm")) = "resist, Storm", "kind text resist")
_Assert(_TAL_KindText($mMay) = "may cast", "kind text may cast")
_AssertDone()
