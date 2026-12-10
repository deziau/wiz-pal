#include "Assert.au3"
#include "..\src\Screens.au3"

; With no signature rows for a screen, _PD_WaitScreen falls back to a fixed (stoppable) delay - 1.5.1 behaviour.
$g_bStopRequested = False
Local $t = TimerInit()
_Assert(_PD_WaitScreen("results", 1000, 150) = "fallback" And TimerDiff($t) >= 140, "no signature -> fallback delay")

$g_bStopRequested = True
$t = TimerInit()
_Assert(_PD_WaitScreen("results", 1000, 5000) = "stopped" And TimerDiff($t) < 200, "stop ends fallback early")
$g_bStopRequested = False

; With rows, it waits for all of them to match the screen (offsets from $g_aGamePos).
Local $aBase = [0, 0, 816, 639]
$g_aGamePos = $aBase
; Paint our own topmost square over (1,1) so the pixel can't change under the test
; (a live desktop corner can redraw between reads).
Local $hProbe = GUICreate("", 24, 24, 0, 0, 0x80000000, BitOR(0x8, 0x80)) ; WS_POPUP, WS_EX_TOPMOST|TOOLWINDOW
GUISetBkColor(0x2E7D5B, $hProbe)
GUISetState(@SW_SHOWNOACTIVATE, $hProbe)
Sleep(150)
Local $iNow = PixelGetColor(1, 1)
_Assert($iNow = 0x2E7D5B, "probe square is under (1,1)")
_PD_AddScreen("seen-test", 1, 1, $iNow, 0)
_Assert(_PD_WaitScreen("seen-test", 500, 0) = "seen", "matching signature -> seen")
_Assert(_PD_ScreenSeen("seen-test"), "screen seen check")

_Assert(_PD_ScreenReport("seen-test") = "1,1 wanted " & Hex($iNow, 6) & " saw " & Hex($iNow, 6), "report shows wanted and seen colour")
_Assert(_PD_ScreenReport("nothing-here") = "", "report empty for a screen without signature")

_PD_AddScreen("never", 1, 1, BitXOR($iNow, 0x5A5A5A), 0)
$t = TimerInit()
_Assert(_PD_WaitScreen("never", 300, 0) = "timeout" And TimerDiff($t) >= 290, "non-matching signature -> timeout")
_Assert(Not _PD_ScreenSeen("never"), "screen not seen")
_Assert(_PD_HasScreen("never") And Not _PD_HasScreen("results"), "has-screen check")

; "a|b" means either screen (e.g. the reward screen or the "Try harder" screen)
_Assert(_PD_ScreenSeen("never|seen-test") And _PD_ScreenSeen("seen-test|never"), "either-screen: one matches -> seen")
_Assert(Not _PD_ScreenSeen("never|missing"), "either-screen: none matches -> not seen")
_Assert(_PD_HasScreen("missing|never") And Not _PD_HasScreen("missing|other"), "either-screen: has-screen")
_Assert(_PD_WaitScreen("never|seen-test", 300, 0) = "seen", "either-screen: wait")

$g_bStopRequested = True
_Assert(_PD_WaitScreen("never", 5000, 0) = "stopped", "stop ends signature wait")
$g_bStopRequested = False
GUIDelete($hProbe)

; captured in game on 2026-12-09: every screen the engine waits for has a signature, inside the 800x600 window
Local $aEmpty[0][5]
$g_aScreens = $aEmpty
_PD_LoadScreenSignatures()
_Assert(_PD_HasScreen("location") And _PD_HasScreen("results") And _PD_HasScreen("snacks") And _PD_HasScreen("world"), "all four screens loaded")
_Assert(_PD_HasScreen("fail"), "Try harder screen loaded")
Local $bInside = True
For $i = 0 To UBound($g_aScreens) - 1
	If $g_aScreens[$i][1] < 0 Or $g_aScreens[$i][1] > 816 Or $g_aScreens[$i][2] < 0 Or $g_aScreens[$i][2] > 639 Or $g_aScreens[$i][4] < 10 Then $bInside = False
Next
_Assert($bInside, "signature points inside the game window with tolerance >= 10")
_PD_LoadScreenSignatures()
Local $iCount = UBound($g_aScreens)
_PD_LoadScreenSignatures()
_Assert(UBound($g_aScreens) = $iCount, "loading twice doesn't duplicate rows")

_AssertDone()
