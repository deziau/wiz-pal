#include-once
; Wiz Pal settings: defaults, number checks, INI load/save, migration from PetDancePal.ini / PetDanceScript.ini.
; INI keys under [Settings] match 1.5.x so migrating is a plain file copy.

Global Const $PD_WORLD_KEYS[5] = ["WizardCity", "Krokotopia", "Marleybone", "Mooshu", "Dragonspyre"]

Func _PD_DefaultSettings()
	Local $m[]
	Local $aWorlds = [True, False, False, False, False]
	Local $aSnacks = [True, False, False, False, False]
	$m.Worlds = $aWorlds
	$m.Snacks = $aSnacks
	$m.Games = 1
	$m.LagTimer = 4500
	$m.Tolerance = 15
	$m.Details = False
	$m.Advanced = False
	$m.PanelX = ""
	$m.PanelY = ""
	$m.LastRun = ""
	Return $m
EndFunc

; Whole number within [$iMin, $iMax] after trimming spaces, otherwise $iDefault.
Func _PD_FixNumber($vRaw, $iMin, $iMax, $iDefault)
	Local $s = StringStripWS(String($vRaw), 3)
	If Not StringIsDigit($s) Then Return $iDefault
	Local $i = Number($s)
	If $i < $iMin Or $i > $iMax Then Return $iDefault
	Return $i
EndFunc

Func _PD_LoadSettings($sIni)
	Local $m = _PD_DefaultSettings()
	Local $aW = $m.Worlds, $aS = $m.Snacks
	For $i = 0 To 4
		$aW[$i] = _PD_ReadBool($sIni, "Settings", $PD_WORLD_KEYS[$i], $aW[$i])
		$aS[$i] = _PD_ReadBool($sIni, "Settings", "Snack" & ($i + 1), $aS[$i])
	Next
	$m.Worlds = $aW
	$m.Snacks = $aS
	$m.Games = _PD_FixNumber(IniRead($sIni, "Settings", "Games", ""), 1, 9999, $m.Games)
	$m.LagTimer = _PD_FixNumber(IniRead($sIni, "Settings", "LagTimer", ""), 0, 60000, $m.LagTimer)
	$m.Tolerance = _PD_FixNumber(IniRead($sIni, "Settings", "Tolerance", ""), 0, 255, $m.Tolerance)
	$m.Details = _PD_ReadBool($sIni, "Panel", "Details", $m.Details)
	$m.Advanced = _PD_ReadBool($sIni, "Panel", "Advanced", $m.Advanced)
	$m.PanelX = _PD_ReadPos($sIni, "X")
	$m.PanelY = _PD_ReadPos($sIni, "Y")
	$m.LastRun = IniRead($sIni, "LastRun", "Summary", "")
	Return $m
EndFunc

Func _PD_SaveSettings($sIni, $mSettings)
	Local $aW = $mSettings.Worlds, $aS = $mSettings.Snacks
	For $i = 0 To 4
		IniWrite($sIni, "Settings", $PD_WORLD_KEYS[$i], $aW[$i] ? 1 : 0)
		IniWrite($sIni, "Settings", "Snack" & ($i + 1), $aS[$i] ? 1 : 0)
	Next
	IniWrite($sIni, "Settings", "Games", $mSettings.Games)
	IniWrite($sIni, "Settings", "LagTimer", $mSettings.LagTimer)
	IniWrite($sIni, "Settings", "Tolerance", $mSettings.Tolerance)
	IniWrite($sIni, "Panel", "Details", $mSettings.Details ? 1 : 0)
	IniWrite($sIni, "Panel", "Advanced", $mSettings.Advanced ? 1 : 0)
	IniWrite($sIni, "Panel", "X", $mSettings.PanelX)
	IniWrite($sIni, "Panel", "Y", $mSettings.PanelY)
	IniWrite($sIni, "LastRun", "Summary", $mSettings.LastRun)
EndFunc

; Copy an older settings file across once, the first time Wiz Pal runs.
Func _PD_MigrateIni($sOldIni, $sNewIni)
	If FileExists($sNewIni) Or Not FileExists($sOldIni) Then Return False
	Return FileCopy($sOldIni, $sNewIni) = 1
EndFunc

Func _PD_ReadBool($sIni, $sSection, $sKey, $bDefault)
	Local $v = StringStripWS(IniRead($sIni, $sSection, $sKey, ""), 3)
	If $v = "1" Then Return True
	If $v = "0" Then Return False
	Return $bDefault
EndFunc

; Saved panel position: whole number (may be negative on multi-monitor setups) or "" for automatic.
Func _PD_ReadPos($sIni, $sKey)
	Local $v = StringStripWS(IniRead($sIni, "Panel", $sKey, ""), 3)
	If StringRegExp($v, "^-?\d{1,5}$") Then Return Number($v)
	Return ""
EndFunc
