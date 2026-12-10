#include "Assert.au3"
#include "..\src\TalentLogic.au3"
#include "..\src\GameData.au3"

Local $sFix = @ScriptDir & "\fixtures\gamedata"
Local $sTmp = @TempDir & "\pdp_test_gamedata"
DirRemove($sTmp, 1)
DirCreate($sTmp)

; missing dir fails closed
_Assert(Not _GD_Load($sTmp & "\nope") And $g_sGDError <> "", "missing dir -> False with message")

_Assert(_GD_Load($sFix), "fixture loads: " & $g_sGDError)
Local $p = _GD_Pet("Rain Gnome")
_Assert(IsMap($p) And $p.Wow = 9 And $p.School = "Storm" And $p.Egg = "Stormsquall Egg" And $p.Hatch = "5m" And $p.Template = "Gnome_Storm", "Rain Gnome fields")
_Assert(Not $p.Exclusive And UBound($p.Talents) = 4 And ($p.Talents)[2] = "Pain-Giver" And UBound($p.Derby) = 2, "Rain Gnome lists")
_Assert(_GD_Pet("Frontier Dragon").Wow = 10, "Frontier Dragon 10")
_Assert(_GD_Pet("Balance Hamster").Exclusive, "exclusive flag")
_Assert(IsMap(_GD_Pet("Piggle (2)")) And _GD_Pet("Piggle (2)").Wow = 4 And _GD_Pet("Piggle").Wow = 1, "Piggle and Piggle (2) are separate rows")
_Assert(_GD_SiblingDiffers("Piggle") And _GD_SiblingDiffers("Piggle (2)"), "Piggle and Piggle (2) differ in Wow: each has a sibling note")
_Assert(Not _GD_SiblingDiffers("Rain Gnome") And Not _GD_SiblingDiffers("Nope") And Not _GD_SiblingDiffers(""), "no sibling, unknown or empty -> no note")
_Assert(_GD_Pet("Nope") = "", "unknown pet -> empty string")
_Assert(_GD_Pet("Broken Pet") = "" And _GD_Pet("Short Row") = "", "wow 11 and short rows skipped")
Local $aN = _GD_PetNames()
_Assert(UBound($aN) = 5 And $aN[0] = "Balance Hamster" And $aN[4] = "Rain Gnome", "pet names sorted, 5 rows")

Local $t = _GD_Talent("Pain-Giver")
_Assert($t.PerPoint = 0.01 And $t.Stat3 = "Power" And $t.Stat1 = "Strength" And $t.Mod = 0.5 And $t.Unit = "pct" And $t.Kind = "damage" And $t.School = "All", "Pain-Giver fields")
_Assert(_GD_Talent("Blocker").Unit = "flat", "flat unit")
_Assert(_GD_Talent("Amplifier").PerPoint = "" And Not IsNumber(_GD_Talent("Amplifier").PerPoint) And _GD_Talent("Amplifier").Kind = "maycast", "maycast has empty PerPoint")
_Assert(_GD_Talent("Nope") = "", "unknown talent")
Local $mS[]
$mS.Strength = 300
$mS.Will = 200
$mS.Power = 160
_Assert(Abs(_TAL_Value(_GD_Talent("Pain-Giver"), $mS) - 5.8) < 0.001, "Pain-Giver ties into _TAL_Value")

Local $aP = _GD_PlantNames()
_Assert(UBound($aP) = 1 And $aP[0] = "Alligator Pear Tree", "plant names")
Local $aS = _GD_PlantStages("Alligator Pear Tree")
_Assert(UBound($aS) = 3 And $aS[1][0] = "Seedling" And $aS[1][1] = 172800, "plant stages")
_Assert(UBound($g_aGDLevels) = 3 And $g_aGDLevels[2][1] = "Adult", "levels")
_Assert(_ArrayToString(_GD_LevelNames(), ",") = "Baby,Teen,Adult", "level names in order")
Local $aTN = _GD_TalentNames()
_Assert(UBound($aTN) = 5 And _ArraySearch($aTN, "Spell-Proof") >= 0, "talent names")

; wrong header: fails, and keeps previously loaded data
Local $sBad = $sTmp & "\bad"
DirCopy($sFix, $sBad, 1)
Local $sPets = FileRead($sBad & "\pets.tsv")
FileDelete($sBad & "\pets.tsv")
FileWrite($sBad & "\pets.tsv", StringReplace($sPets, "wow", "weight"))
_Assert(Not _GD_Load($sBad) And $g_sGDError <> "", "wrong header -> False")
_Assert(IsMap(_GD_Pet("Rain Gnome")), "failed load keeps old data")
FileDelete($sBad & "\levels.tsv")
FileWrite($sBad & "\pets.tsv", $sPets)
_Assert(Not _GD_Load($sBad), "missing file -> False")

; a sibling with the same Wow, Exclusive and hatch time needs no note
Local $sSib = $sTmp & "\sib"
DirCopy($sFix, $sSib, 1)
FileWriteLine($sSib & "\pets.tsv", "Rain Gnome (2)" & @TAB & "Y" & @TAB & "9" & @TAB & "0" & @TAB & "Ice" & @TAB & "Egg" & @TAB & "5m" & @TAB & @TAB)
_Assert(_GD_Load($sSib) And IsMap(_GD_Pet("Rain Gnome (2)")) And Not _GD_SiblingDiffers("Rain Gnome") And Not _GD_SiblingDiffers("Rain Gnome (2)"), "same-valued sibling -> no note")

; digits.tsv is optional: absent -> loads, no digits; present -> one entry per digit (synthetic rows, not the game font)
_Assert(_GD_Load($sFix) And UBound(MapKeys(_GD_Digits())) = 0, "no digits.tsv -> loads with no digits")
Local $sDig = $sTmp & "\dig"
DirCopy($sFix, $sDig, 1)
Local $sRows = "digit" & @TAB & "rows" & @CRLF
For $i = 0 To 9
	$sRows &= $i & @TAB & "1" & StringLeft("000000000", $i) & "|1" & @CRLF
Next
FileWrite($sDig & "\digits.tsv", $sRows)
_Assert(_GD_Load($sDig) And UBound(MapKeys(_GD_Digits())) = 10 And (_GD_Digits())["7"] = "10000000|1", "digits.tsv -> 10 digits")

; install finder
Local $sRoot = $sTmp & "\game"
DirCreate($sRoot & "\Bin")
DirCreate($sRoot & "\Data\GameData")
FileWrite($sRoot & "\Bin\x.exe", "x")
FileWrite($sRoot & "\Data\GameData\Root.wad", "12345")
_Assert(_GD_FindInstall($sRoot & "\Bin\x.exe") = $sRoot, "finds root from exe path")

; staleness
Local $sCache = $sTmp & "\cache"
DirCreate($sCache)
_Assert(_GD_IsStale($sCache, $sRoot), "no stamp -> stale")
Local $sStamp = _GD_StampFor($sRoot)
_Assert(StringInStr($sStamp, "Root.wad|5|") = 1 And StringInStr($sStamp, "_Shared-WorldData.wad|missing|"), "stamp format: " & $sStamp)
FileWrite($sCache & "\stamp.txt", $sStamp & @CRLF & "helper|1" & @CRLF)
_Assert(_GD_IsStale($sCache, $sRoot), "an older helper's stamp (helper|1, no digits.tsv) -> stale")
FileDelete($sCache & "\stamp.txt")
FileWrite($sCache & "\stamp.txt", $sStamp & @CRLF & "helper|2" & @CRLF)
_Assert(Not _GD_IsStale($sCache, $sRoot), "matching stamp -> fresh")
FileDelete($sCache & "\stamp.txt")
FileWrite($sCache & "\stamp.txt", StringReplace($sStamp & @CRLF & "helper|2", @CRLF, @LF))
_Assert(Not _GD_IsStale($sCache, $sRoot), "LF line endings tolerated")
FileDelete($sRoot & "\Data\GameData\Root.wad")
FileWrite($sRoot & "\Data\GameData\Root.wad", "123456789")
_Assert(_GD_IsStale($sCache, $sRoot), "changed wad -> stale")

; end to end on the real install (skipped on PCs without it): _GD_StartBuild hands the helper our stamp, so the cache
; it writes is fresh by _GD_IsStale whatever the wads' daylight-saving period
Local $sReal = "C:\ProgramData\KingsIsle Entertainment\Wizard101"
If _GD_IsRoot($sReal) Then
	Local $sOut = $sTmp & "\real"
	Local $iPid = _GD_StartBuild(@ScriptDir & "\..\tools\WizPalHelper.ps1", $sReal, $sOut)
	ProcessWaitClose($iPid, 300)
	_Assert($iPid And Not _GD_IsStale($sOut, $sReal), "a build started by _GD_StartBuild is not stale: " & StringReplace(FileRead($sOut & "\stamp.txt"), @CRLF, " / "))
Else
	ConsoleWrite("SKIP real-install stamp: Wizard101 not found" & @CRLF)
EndIf

DirRemove($sTmp, 1)
_AssertDone()
