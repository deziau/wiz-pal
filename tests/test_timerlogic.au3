#include "Assert.au3"
#include <Array.au3>
#include "..\src\TimerLogic.au3"

_Assert(_TMR_ParseDuration("16d0h0m") = 1382400, "16d0h0m")
_Assert(_TMR_ParseDuration("4d0h0m") = 345600, "4d0h0m")
_Assert(_TMR_ParseDuration("1260m") = 75600, "1260m")
_Assert(_TMR_ParseDuration("5s") = 5, "5s")
_Assert(_TMR_ParseDuration("0s") = 0, "0s")
_Assert(_TMR_ParseDuration("") = -1, "empty duration")
_Assert(_TMR_ParseDuration("abc") = -1, "junk duration")

Local $iNow = _TMR_FromDate("2026/12/10 12:00:00") ; a Thursday
_Assert(_TMR_EnergyFull($iNow, 13, 85, 600) = $iNow + 43200, "energy 13 of 85")
_Assert(_TMR_EnergyFull($iNow, 85, 85, 600) = $iNow, "energy already full")

_Assert(_TMR_LearnMax(0, 85, 1200, 85) = 85, "learn max stable")
_Assert(_TMR_LearnMax(0, 85, 1199, 85) = -1, "learn max too soon")
_Assert(_TMR_LearnMax(0, 80, 1500, 82) = -1, "learn max still rising")

_Assert(_TMR_CheckTick(1800, 3, 600) = 600, "tick consistent")
_Assert(_TMR_CheckTick(1800, 6, 600) = 300, "tick learned from gain")
_Assert(_TMR_CheckTick(1800, 1, 600) = -1, "tick unclear")

; EnergyLearn: [max learned, tick learned, rise anchor moves] for a reading against the rise anchor (LastT, LastN) and
; the previous reading (PrevN, held since PrevT)
_Assert(_T_Learn(0, -1, 0, -1, 300, 12) = "-1,-1,True", "energy learn: no anchor -> becomes the anchor")
_Assert(_T_Learn(0, 18, 0, 18, 1200, 18) = "18,-1,False", "energy learn: held 1200 s -> max, anchor kept")
_Assert(_T_Learn(0, 18, 0, 18, 900, 18) = "-1,-1,False", "energy learn: held 900 s -> nothing yet")
_Assert(_T_Learn(0, 15, 300, 18, 1500, 18) = "18,-1,False", "energy learn: the max counts from when the value was first seen")
_Assert(_T_Learn(0, 10, 3300, 15, 3600, 16) = "-1,600,True", "energy learn: 6 points in 3600 s -> tick 600, anchor moves")
_Assert(_T_Learn(0, 10, 5100, 15, 5400, 16) = "-1,900,True", "energy learn: 6 points in 5400 s -> tick 900")
_Assert(_T_Learn(0, 10, 3000, 12, 3300, 13) = "-1,-1,False", "energy learn: a rise under 3600 s keeps the anchor, no tick")
_Assert(_T_Learn(0, 12, 3300, 17, 3600, 18) = "-1,-1,True", "energy learn: a rise that reached the max gives no tick")
_Assert(_T_Learn(0, 15, 300, 15, 600, 9) = "-1,-1,True", "energy learn: spent below the anchor -> anchor moves")
_Assert(_T_Learn(0, 15, 600, 16, 900, 15) = "-1,-1,True", "energy learn: below the previous reading -> anchor moves")
; chains of readings, carried as the strip does: 15 -> 16 -> 15 (a point spent) must not look like 15 held for 1200 s
_Assert(_T_Chain("0:15,600:16,900:15,1200:15,1500:15") = "", "energy chain 15 -> 16 -> 15: no max learned")
_Assert(_T_Chain("0:16,600:17,1200:18,1800:18,2400:18") = "18", "energy chain reaching 18 and holding 1200 s: max 18")

_Assert(_TMR_Wording($iNow, $iNow + 230) = "4 min", "wording minutes round up")
_Assert(_TMR_Wording($iNow, $iNow + 6 * 3600 + 40 * 60) = "18:40", "wording same day")
_Assert(_TMR_Wording($iNow, _TMR_FromDate("2026/12/12 09:00:00")) = "Sat 09:00", "wording other day")
_Assert(_TMR_Wording($iNow, $iNow - 5) = "ready", "wording ready")
_Assert(_TMR_Wording($iNow, $iNow + 3599) = "12:59", "wording never says 60 min")
_Assert(_TMR_Wording($iNow, $iNow + 3480) = "58 min", "wording 58 min")

Local $a[3][4] = [["egg", "Late", $iNow + 900, 1], ["energy", "Energy", $iNow + 100, 0], ["plant", "Rose", $iNow + 500, 0]]
Local $s = _TMR_Sort($a)
_Assert($s[0][1] = "Energy" And $s[1][1] = "Rose" And $s[2][1] = "Late", "sort earliest first")

Local $sDir = @TempDir & "\wp_test_timers"
DirRemove($sDir, 1)
DirCreate($sDir)
Local $sIni = $sDir & "\t.ini"
_TMR_Save($sIni, $a)
Local $r = _TMR_Load($sIni)
_Assert(UBound($r) = 3 And UBound($r, 2) = 4, "load shape")
_Assert($r[0][0] = "egg" And $r[0][1] = "Late" And $r[0][2] = $iNow + 900 And $r[0][3] = 1, "load row 1")
_Assert($r[1][0] = "energy" And $r[2][1] = "Rose" And $r[2][2] = $iNow + 500, "load rows 2-3")

Local $a2[1][4] = [["custom", "Two" & @CRLF & "lines|pipe", $iNow + 60, 0]]
_TMR_Save($sIni, $a2)
$r = _TMR_Load($sIni)
_Assert(UBound($r) = 1 And $r[0][1] = "Two  lines pipe" And $r[0][2] = $iNow + 60, "CRLF and pipe label round-trips as one row")
_TMR_Save($sIni, $a)

Local $m = _TMR_Load($sDir & "\missing.ini")
_Assert(UBound($m) = 0 And UBound($m, 2) = 4, "missing ini gives empty array")

IniWrite($sIni, "Timers", "5", "egg|Up|" & ($iNow + 60) & "|2")
$r = _TMR_Load($sIni)
_Assert(UBound($r) = 4 And $r[3][1] = "Up" And $r[3][3] = 2, "flag 2 (up to) loads")
_TMR_Save($sIni, $a)

IniWrite($sIni, "Timers", "4", "egg|x|abc|0")
$r = _TMR_Load($sIni)
_Assert(UBound($r) = 3, "bad row skipped")

DirRemove($sDir, 1)

; what to announce: rows that came due after the last time the app looked, up to now
Local $aA[4][4] = [["custom", "Old", $iNow - 600, 0], ["custom", "New", $iNow - 60, 0], ["egg", "Now", $iNow, 0], ["egg", "Later", $iNow + 60, 0]]
Local $x = _TMR_ToAnnounce($aA, $iNow - 300, $iNow)
_Assert(UBound($x) = 2 And $x[0] = 1 And $x[1] = 2, "announce: Last < due <= now only (got " & _ArrayToString($x, ",") & ")")
$x = _TMR_ToAnnounce($aA, $iNow - 300, $iNow - 300)
_Assert(UBound($x) = 0, "announce: due before Last or in the future -> none")
$x = _TMR_ToAnnounce($aA, 0, $iNow)
_Assert(UBound($x) = 3 And $x[0] = 0 And $x[2] = 2, "announce: Last missing -> every past-due row")
$x = _TMR_ToAnnounce($aA, $iNow, $iNow)
_Assert(UBound($x) = 0, "announce: each row only once (Last moved to now)")

; egg rule: equal parents are certain, different ones give the longer time "up to", unknown gives ""
Local $e = _TMR_EggTime("5m", "5m")
_Assert(IsArray($e) And $e[0] = 300 And $e[1] = False, "egg: equal 5m -> 300 s, exact")
$e = _TMR_EggTime("5m", "1440m")
_Assert(IsArray($e) And $e[0] = 86400 And $e[1] = True, "egg: 5m vs 1440m -> 86400 s, up to")
$e = _TMR_EggTime("1440m", "5s")
_Assert(IsArray($e) And $e[0] = 86400 And $e[1] = True, "egg: longer side on the left")
_Assert(_TMR_EggTime("", "5m") = "" And _TMR_EggTime("5m", "soon") = "", "egg: unknown or unparsable -> empty")

_AssertDone()

Func _T_Learn($iLastT, $iLastN, $iPrevT, $iPrevN, $iNow, $n)
	Local $a = _TMR_EnergyLearn($iLastT, $iLastN, $iPrevT, $iPrevN, $iNow, $n, 18, 600)
	Return $a[0] & "," & $a[1] & "," & $a[2]
EndFunc

; "t:n,..." readings through _TMR_EnergyLearn, carried as _PS2_EnergyLearn does (max 20, tick 600). The maxes learned.
Func _T_Chain($s)
	Local $iLastT = 0, $iLastN = -1, $iPrevT = 0, $iPrevN = -1, $sOut = ""
	For $p In StringSplit($s, ",", 2)
		Local $aP = StringSplit($p, ":", 2), $iT = Int($aP[0]), $n = Int($aP[1])
		Local $a = _TMR_EnergyLearn($iLastT, $iLastN, $iPrevT, $iPrevN, $iT, $n, 20, 600)
		If $a[0] >= 1 And Not StringInStr("," & $sOut & ",", "," & $a[0] & ",") Then $sOut &= ($sOut = "" ? "" : ",") & $a[0]
		If $a[2] Then
			$iLastT = $iT
			$iLastN = $n
		EndIf
		If $n <> $iPrevN Then $iPrevT = $iT
		$iPrevN = $n
	Next
	Return $sOut
EndFunc
