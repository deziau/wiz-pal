#include "Assert.au3"
#include "..\src\Settings.au3"

Local $sDir = @TempDir & "\pdp_test_settings"
DirRemove($sDir, 1)
DirCreate($sDir)
Local $sBad = $sDir & "\bad.ini", $sRound = $sDir & "\round.ini", $sOld = $sDir & "\PetDanceScript.ini", $sNew = $sDir & "\PetDancePal.ini"

; defaults
Local $d = _PD_DefaultSettings()
_Assert($d.Games = 1 And $d.LagTimer = 4500 And $d.Tolerance = 15, "defaults numbers")
_Assert(($d.Worlds)[0] And Not ($d.Worlds)[1] And ($d.Snacks)[0] And Not ($d.Snacks)[4], "defaults wizard city + snack 1")
_Assert($d.PanelX = "" And $d.PanelY = "" And $d.LastRun = "" And Not $d.Details And Not $d.Advanced, "defaults panel and flags")

; number validation
_Assert(_PD_FixNumber("4,500", 0, 60000, 4500) = 4500, "comma rejected")
_Assert(_PD_FixNumber(" 12 ", 0, 255, 15) = 12, "spaces trimmed")
_Assert(_PD_FixNumber("999", 0, 255, 15) = 15, "over max -> default")
_Assert(_PD_FixNumber("0", 1, 9999, 1) = 1, "under min -> default")
_Assert(_PD_FixNumber("", 1, 9999, 1) = 1, "empty -> default")
_Assert(_PD_FixNumber("-5", 0, 60000, 4500) = 4500, "negative -> default")
_Assert(_PD_FixNumber(3000, 0, 60000, 4500) = 3000, "number input accepted")

; corrupt file: Games=abc, Tolerance=999, no Snack keys, junk line
FileWrite($sBad, "[Settings]" & @CRLF & "Games=abc" & @CRLF & "Tolerance=999" & @CRLF & "Krokotopia=1" & @CRLF & "garbage" & @CRLF)
Local $m = _PD_LoadSettings($sBad)
_Assert($m.Games = 1 And $m.Tolerance = 15, "corrupt numbers fall back")
_Assert(($m.Worlds)[1] And ($m.Worlds)[0], "Krokotopia loaded, missing WizardCity key keeps default on")
_Assert(($m.Snacks)[0] And Not ($m.Snacks)[1], "missing snack keys keep defaults")
_Assert(IsMap(_PD_LoadSettings($sDir & "\missing.ini")), "missing ini -> defaults map")

; round trip
$m.Games = 7
$m.PanelX = 900
Local $aW = [False, True, False, True, False]
$m.Worlds = $aW
$m.LastRun = "10 of 10 games: 10 done, 0 failed"
_PD_SaveSettings($sRound, $m)
Local $r = _PD_LoadSettings($sRound)
_Assert($r.Games = 7 And $r.PanelX = 900 And $r.PanelY = "", "save/load numbers and position")
_Assert(Not ($r.Worlds)[0] And ($r.Worlds)[1] And ($r.Worlds)[3], "save/load worlds")
_Assert($r.LastRun = "10 of 10 games: 10 done, 0 failed", "save/load last run")

; migration from the 1.5.x file
FileWrite($sOld, "[Settings]" & @CRLF & "Games=5" & @CRLF)
_Assert(_PD_MigrateIni($sOld, $sNew) And FileExists($sNew), "migrates when new missing")
_Assert(_PD_LoadSettings($sNew).Games = 5, "migrated values readable")
_Assert(Not _PD_MigrateIni($sOld, $sNew), "no migrate when new exists")
_Assert(Not _PD_MigrateIni($sDir & "\nope.ini", $sDir & "\nope2.ini"), "no migrate when old missing")

DirRemove($sDir, 1)
_AssertDone()
