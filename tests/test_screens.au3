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
Local $iNow = PixelGetColor(1, 1)
_PD_AddScreen("seen-test", 1, 1, $iNow, 0)
_Assert(_PD_WaitScreen("seen-test", 500, 0) = "seen", "matching signature -> seen")
_Assert(_PD_ScreenSeen("seen-test"), "screen seen check")

_PD_AddScreen("never", 1, 1, BitXOR($iNow, 0x5A5A5A), 0)
$t = TimerInit()
_Assert(_PD_WaitScreen("never", 300, 0) = "timeout" And TimerDiff($t) >= 290, "non-matching signature -> timeout")
_Assert(Not _PD_ScreenSeen("never"), "screen not seen")
_Assert(_PD_HasScreen("never") And Not _PD_HasScreen("results"), "has-screen check")

$g_bStopRequested = True
_Assert(_PD_WaitScreen("never", 5000, 0) = "stopped", "stop ends signature wait")
$g_bStopRequested = False

_AssertDone()
