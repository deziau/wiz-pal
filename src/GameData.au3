#include-once
#include <Array.au3>
; Game data: finds the player's install, checks whether the cache built by tools\WizPalHelper.ps1 is stale,
; starts a build, and loads the cache TSVs. No game or GUI access beyond reading files.

Global $g_sGDError = ""
Global $g_aGDPets[0], $g_aGDTalents[0], $g_aGDPlants[0], $g_aGDLevels[0][3]
Global $g_mGDPetRow[], $g_mGDTalentRow[], $g_mGDDigits[] ; digits: "0".."9" -> HUD font glyph rows (digits.tsv)

Func _GD_IsRoot($sRoot)
	Return $sRoot <> "" And FileExists($sRoot & "\Data\GameData\Root.wad")
EndFunc

; Install root: parent of the Bin folder holding $sExePath, else a known default. "" if none has Root.wad.
Func _GD_FindInstall($sExePath)
	Local $sDir = StringRegExpReplace($sExePath, "\\[^\\]*$", "")
	If StringRegExp($sDir, "(?i)\\Bin$") Then
		Local $sRoot = StringRegExpReplace($sDir, "\\[^\\]*$", "")
		If _GD_IsRoot($sRoot) Then Return $sRoot
	EndIf
	Local $aTry[2] = ["C:\ProgramData\KingsIsle Entertainment\Wizard101", "C:\Program Files (x86)\Steam\steamapps\common\Wizard101"]
	For $s In $aTry
		If _GD_IsRoot($s) Then Return $s
	Next
	Return ""
EndFunc

Func _GD_StampLine($sFile)
	Local $sName = StringRegExpReplace($sFile, "^.*\\", "")
	If Not FileExists($sFile) Then Return $sName & "|missing|"
	Return $sName & "|" & FileGetSize($sFile) & "|" & FileGetTime($sFile, 0, 1)
EndFunc

; The two wad lines of the helper's stamp.txt, joined by CRLF.
Func _GD_StampFor($sRoot)
	Local $sGD = $sRoot & "\Data\GameData\"
	Return _GD_StampLine($sGD & "Root.wad") & @CRLF & _GD_StampLine($sGD & "_Shared-WorldData.wad")
EndFunc

Func _GD_IsStale($sCacheDir, $sRoot)
	Local $sHave = FileRead($sCacheDir & "\stamp.txt")
	If @error Or $sHave = "" Then Return True
	Local $sWant = _GD_StampFor($sRoot) & @CRLF & "helper|2"
	Return StringStripWS(StringReplace($sHave, @CR, ""), 3) <> StringStripWS(StringReplace($sWant, @CR, ""), 3)
EndFunc

; Starts the helper hidden and returns at once with its pid (0 on failure). The stamp is ours, taken just before the
; launch and written by the helper as given: .NET and FileGetTime disagree by an hour on a wad from the other side of
; a daylight-saving change, so a helper-made stamp would never match _GD_IsStale's.
Func _GD_StartBuild($sHelper, $sRoot, $sCacheDir)
	Return Run('powershell -NoProfile -ExecutionPolicy Bypass -File "' & $sHelper & '" build -Game "' & $sRoot & '" -Out "' & $sCacheDir & _
			'" -Stamp "' & _GD_StampFor($sRoot) & '"', "", @SW_HIDE)
EndFunc

; Reads one TSV into a 2D array of rows (header checked, bad-width rows dropped). Sets $g_sGDError and returns 0 on failure.
Func _GD_ReadTsv($sFile, $sHeader)
	Local $a = FileReadToArray($sFile)
	If @error Or UBound($a) < 1 Then
		$g_sGDError = "Couldn't read " & $sFile & "."
		Return 0
	EndIf
	If StringReplace($a[0], ChrW(0xFEFF), "") <> StringReplace($sHeader, ",", @TAB) Then
		$g_sGDError = StringRegExpReplace($sFile, "^.*\\", "") & " isn't in the expected format."
		Return 0
	EndIf
	Local $iCols = StringSplit($sHeader, ",", 2)
	$iCols = UBound($iCols)
	Local $aOut[UBound($a)][$iCols], $n = 0
	For $i = 1 To UBound($a) - 1
		Local $r = StringSplit($a[$i], @TAB, 2)
		If UBound($r) <> $iCols Then ContinueLoop
		For $c = 0 To $iCols - 1
			$aOut[$n][$c] = $r[$c]
		Next
		$n += 1
	Next
	ReDim $aOut[$n][$iCols]
	Return $aOut
EndFunc

Func _GD_Split($s)
	If $s = "" Then
		Local $aE[0]
		Return $aE
	EndIf
	Return StringSplit($s, ",", 2)
EndFunc

; Loads the cache. All or nothing: globals are only replaced when every file read fine. digits.tsv is optional: missing
; or unreadable, it gives no digits and no error (the energy is then typed).
Func _GD_Load($sCacheDir)
	Local $aP = _GD_ReadTsv($sCacheDir & "\pets.tsv", "name,template,wow,exclusive,school,egg,hatch,talents,derby")
	If Not IsArray($aP) Then Return False
	Local $aT = _GD_ReadTsv($sCacheDir & "\talents.tsv", "name,template,effect,stat1,stat2,stat3,mod,kind,school,perpoint,unit")
	If Not IsArray($aT) Then Return False
	Local $aPl = _GD_ReadTsv($sCacheDir & "\plants.tsv", "plant,stage,seconds")
	If Not IsArray($aPl) Then Return False
	Local $aL = _GD_ReadTsv($sCacheDir & "\levels.tsv", "index,name,xp")
	If Not IsArray($aL) Then Return False
	Local $mDig[], $aD = FileExists($sCacheDir & "\digits.tsv") ? _GD_ReadTsv($sCacheDir & "\digits.tsv", "digit,rows") : 0
	For $i = 0 To UBound($aD) - 1
		If StringRegExp($aD[$i][0], "^[0-9]$") And StringRegExp($aD[$i][1], "^[01]+(\|[01]+)*$") Then $mDig[$aD[$i][0]] = $aD[$i][1]
	Next

	Local $aPets[UBound($aP)], $mPetRow[], $n = 0
	For $i = 0 To UBound($aP) - 1
		If $aP[$i][0] = "" Or MapExists($mPetRow, $aP[$i][0]) Then ContinueLoop
		If Not StringRegExp($aP[$i][2], "^(10|[0-9])$") Then ContinueLoop
		Local $m[]
		$m.Name = $aP[$i][0]
		$m.Template = $aP[$i][1]
		$m.Wow = Number($aP[$i][2])
		$m.Exclusive = ($aP[$i][3] = "1")
		$m.School = $aP[$i][4]
		$m.Egg = $aP[$i][5]
		$m.Hatch = $aP[$i][6]
		$m.Talents = _GD_Split($aP[$i][7])
		$m.Derby = _GD_Split($aP[$i][8])
		$aPets[$n] = $m
		$mPetRow[$m.Name] = $n
		$n += 1
	Next
	ReDim $aPets[$n]

	Local $aTal[UBound($aT)], $mTalRow[]
	$n = 0
	For $i = 0 To UBound($aT) - 1
		If $aT[$i][0] = "" Or MapExists($mTalRow, $aT[$i][0]) Then ContinueLoop
		Local $t[]
		$t.Name = $aT[$i][0]
		$t.Template = $aT[$i][1]
		$t.Effect = $aT[$i][2]
		$t.Stat1 = $aT[$i][3]
		$t.Stat2 = $aT[$i][4]
		$t.Stat3 = $aT[$i][5]
		$t.Mod = ($aT[$i][6] = "" ? 0 : Number($aT[$i][6]))
		$t.Kind = $aT[$i][7]
		$t.School = $aT[$i][8]
		$t.PerPoint = ($aT[$i][9] = "" ? "" : Number($aT[$i][9]))
		$t.Unit = $aT[$i][10]
		$aTal[$n] = $t
		$mTalRow[$t.Name] = $n
		$n += 1
	Next
	ReDim $aTal[$n]

	$g_aGDPets = $aPets
	$g_mGDPetRow = $mPetRow
	$g_aGDTalents = $aTal
	$g_mGDTalentRow = $mTalRow
	$g_aGDPlants = $aPl
	$g_aGDLevels = $aL
	$g_mGDDigits = $mDig
	$g_sGDError = ""
	Return True
EndFunc

Func _GD_Pet($sName)
	If Not MapExists($g_mGDPetRow, $sName) Then Return ""
	Return $g_aGDPets[$g_mGDPetRow[$sName]]
EndFunc

; True when another pet shares $sName's name ("Piggle", "Piggle (2)" .. "Piggle (20)") and differs from it in Wow,
; Exclusive or hatch time, so a pick by name may be the wrong one.
Func _GD_SiblingDiffers($sName)
	Local $m = _GD_Pet($sName)
	If Not IsMap($m) Then Return False
	Local $sBase = StringRegExpReplace($sName, " \(\d+\)$", "")
	For $i = 1 To 20
		Local $o = _GD_Pet($i = 1 ? $sBase : $sBase & " (" & $i & ")")
		If IsMap($o) And ($o.Wow <> $m.Wow Or $o.Exclusive <> $m.Exclusive Or $o.Hatch <> $m.Hatch) Then Return True
	Next
	Return False
EndFunc

; Map "0".."9" -> glyph rows ("|"-joined 0/1) from digits.tsv; empty without it.
Func _GD_Digits()
	Return $g_mGDDigits
EndFunc

Func _GD_Talent($sName)
	If Not MapExists($g_mGDTalentRow, $sName) Then Return ""
	Return $g_aGDTalents[$g_mGDTalentRow[$sName]]
EndFunc

Func _GD_PetNames()
	Local $a[UBound($g_aGDPets)]
	For $i = 0 To UBound($a) - 1
		$a[$i] = ($g_aGDPets[$i]).Name
	Next
	_ArraySort($a)
	Return $a
EndFunc

Func _GD_PlantNames()
	Local $m[], $a[UBound($g_aGDPlants)], $n = 0
	For $i = 0 To UBound($g_aGDPlants) - 1
		If Not MapExists($m, $g_aGDPlants[$i][0]) Then
			$m[$g_aGDPlants[$i][0]] = 1
			$a[$n] = $g_aGDPlants[$i][0]
			$n += 1
		EndIf
	Next
	ReDim $a[$n]
	_ArraySort($a)
	Return $a
EndFunc

; [[stage, seconds], ...] in file (growth) order.
Func _GD_PlantStages($sPlant)
	Local $a[UBound($g_aGDPlants)][2], $n = 0
	For $i = 0 To UBound($g_aGDPlants) - 1
		If $g_aGDPlants[$i][0] <> $sPlant Then ContinueLoop
		$a[$n][0] = $g_aGDPlants[$i][1]
		$a[$n][1] = Number($g_aGDPlants[$i][2])
		$n += 1
	Next
	ReDim $a[$n][2]
	Return $a
EndFunc

; Level names in game order (Baby .. Ultra).
Func _GD_LevelNames()
	Local $a[UBound($g_aGDLevels)]
	For $i = 0 To UBound($a) - 1
		$a[$i] = $g_aGDLevels[$i][1]
	Next
	Return $a
EndFunc

Func _GD_TalentNames()
	Local $a[UBound($g_aGDTalents)]
	For $i = 0 To UBound($a) - 1
		$a[$i] = ($g_aGDTalents[$i]).Name
	Next
	Return $a
EndFunc
