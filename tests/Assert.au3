#include-once
; Tiny test helper: _Assert prints PASS/FAIL per check, _AssertDone exits with the failure count.

Global $g_iAssertFails = 0, $g_iAssertCount = 0

Func _Assert($bCond, $sName)
	$g_iAssertCount += 1
	If $bCond Then
		ConsoleWrite("PASS " & $sName & @CRLF)
	Else
		$g_iAssertFails += 1
		ConsoleWrite("FAIL " & $sName & @CRLF)
	EndIf
EndFunc

Func _AssertDone()
	If $g_iAssertFails = 0 Then
		ConsoleWrite("ALL PASS (" & $g_iAssertCount & ")" & @CRLF)
	Else
		ConsoleWrite($g_iAssertFails & " FAILED of " & $g_iAssertCount & @CRLF)
	EndIf
	Exit $g_iAssertFails
EndFunc
