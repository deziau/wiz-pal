#include "Assert.au3"
#include "..\src\RunLogic.au3"

; rotation
_Assert(_PD_NextIndex(1, 2) = 0 And _PD_NextIndex(0, 2) = 1, "rotation wraps")
_Assert(_PD_NextIndex(0, 1) = 0, "rotation with one item")

; picked indexes
Local $b = [False, True, False, True, False], $none = [False, False, False, False, False]
Local $p = _PD_PickedIndexes($b)
_Assert(UBound($p) = 2 And $p[0] = 1 And $p[1] = 3, "picked indexes")
_Assert(UBound(_PD_PickedIndexes($none)) = 0, "none picked")

; game window classification
Local $pos = [0, 0, 816, 639], $cli = [800, 600], $cli2 = [640, 480], $moved = [40, 10, 816, 639]
_Assert(_PD_ClassifyGame(True, $pos, $cli) = "ready", "ready")
_Assert(_PD_ClassifyGame(True, $pos, $cli2) = "size", "scaled/wrong size")
_Assert(_PD_ClassifyGame(True, $moved, $cli) = "moved", "moved")
_Assert(_PD_ClassifyGame(True, $moved, $cli2) = "size", "wrong size wins over moved")
_Assert(_PD_ClassifyGame(False, 0, 0) = "missing", "missing")
_Assert(_PD_ClassifyGame(True, 0, 0) = "missing", "exists but no position (closed meanwhile)")

; tally and auto-stop
Local $t = _PD_NewTally()
_PD_TallyAdd($t, "failed")
_PD_TallyAdd($t, "stopped")
_Assert(Not _PD_TallyAdd($t, "failed"), "stopped doesn't break or extend streak (2)")
_Assert(_PD_TallyAdd($t, "failed"), "third failure in a row -> auto-stop")
_PD_TallyAdd($t, "done")
_Assert($t.FailStreak = 0, "done resets streak")
_Assert(_PD_TallySummary($t, 10) = "5 of 10 games: 1 done, 3 failed, stopped", "summary text")
Local $t2 = _PD_NewTally()
_PD_TallyAdd($t2, "done")
_Assert(_PD_TallySummary($t2, 1) = "1 of 1 games: 1 done, 0 failed", "summary without stop")

; log trimming
_Assert(_PD_TrimLines("a" & @CRLF & "b" & @CRLF & "c", 2) = "b" & @CRLF & "c", "trim keeps last lines")
_Assert(_PD_TrimLines("a" & @CRLF & "b", 5) = "a" & @CRLF & "b", "short text unchanged")

; panel placement and clamping
Local $area = [0, 0, 1366, 728], $g = [0, 0, 816, 639]
Local $s = _PD_PanelSpot($g, 440, 600, $area)
_Assert($s[0] = 824 And $s[1] = 0, "panel beside game")
Local $narrow = [0, 0, 1024, 728]
Local $s2 = _PD_PanelSpot($g, 440, 600, $narrow)
_Assert($s2[0] = 584 And $s2[1] = 0, "narrow screen: clamped inside")
Local $c = _PD_ClampToArea(3000, -50, 440, 600, $area)
_Assert($c[0] = 926 And $c[1] = 0, "off-screen position clamped")
Local $c2 = _PD_ClampToArea(100, 200, 440, 600, $area)
_Assert($c2[0] = 100 And $c2[1] = 128, "bottom overflow clamped")

; arrow glyphs for the log
_Assert(_PD_ArrowGlyph("Left") = ChrW(0x2190) And _PD_ArrowGlyph("Up") = ChrW(0x2191), "glyph left/up")
_Assert(_PD_ArrowGlyph("Right") = ChrW(0x2192) And _PD_ArrowGlyph("Down") = ChrW(0x2193), "glyph right/down")

; what happens after each game
Local $ta = _PD_NewTally()
_Assert(_PD_AfterGame($ta, "done", False) = "continue" And $ta.Done = 1, "done -> continue")
_Assert(_PD_AfterGame($ta, "interrupted", False) = "continue" And $ta.Failed = 1, "interrupted but flow finished -> continue, counts failed")
_Assert(_PD_AfterGame($ta, "failed", False) = "blind-stop", "failed on unknown screen -> stop, never click blind")
_Assert(_PD_AfterGame($ta, "failed", True) = "autostop", "third failure in a row -> auto-stop")
Local $tb = _PD_NewTally()
_Assert(_PD_AfterGame($tb, "failed", True) = "continue", "failed but screen recognised -> continue")
_Assert(_PD_AfterGame($tb, "stopped", True) = "stop" And $tb.Stopped = 1, "stopped -> stop")
Local $td = _PD_NewTally()
_Assert(_PD_AfterGame($td, "lost", True) = "continue" And $td.Failed = 1, "lost on Try harder (flow finished) -> counts failed, continue")
Local $tc = _PD_NewTally()
_Assert(_PD_AfterGame($tc, "blocked", True) = "blocked-stop" And $tc.Failed = 1, "blocked (e.g. a window in the way) -> stop now even on a known screen")

; when is a sequence of arrows finished? known count in normal play; after a mistake, when the game goes quiet
_Assert(_PD_SequenceDone(3, 3, 0) And Not _PD_SequenceDone(2, 3, 5000), "known count: done at the count, not before")
_Assert(Not _PD_SequenceDone(0, 0, 9000), "unknown count: no arrows yet is never done")
_Assert(Not _PD_SequenceDone(4, 0, 1400) And _PD_SequenceDone(4, 0, 1500), "unknown count: done after 1.5 s quiet")
_Assert(_PD_SequenceDone(7, 0, 0), "unknown count: 7 arrows is the longest sequence")

; stoppable wait
$g_bStopRequested = False
Local $hT = TimerInit()
_Assert(_PD_Wait(120) And TimerDiff($hT) >= 110, "wait runs full time")
$g_bStopRequested = True
$hT = TimerInit()
_Assert(Not _PD_Wait(5000) And TimerDiff($hT) < 200, "wait ends early on stop")
$g_bStopRequested = False

; Focus grace: explorer.exe can take focus for a moment; under 0.4 s is a flicker (keep reading), not a pause.
_Assert(_PD_FocusState(True, 0) = "front", "active -> front")
_Assert(_PD_FocusState(True, 9999) = "front", "active again wins over an old loss")
_Assert(_PD_FocusState(False, 0) = "grace", "just lost -> grace")
_Assert(_PD_FocusState(False, 399) = "grace", "under 0.4 s -> grace")
_Assert(_PD_FocusState(False, 401) = "lost", "over 0.4 s -> lost")

; Cursor parking: never after Stop (the player has taken over), and only while the game is in front.
_Assert(_PD_ShouldParkCursor(False, True), "running, game in front -> park")
_Assert(Not _PD_ShouldParkCursor(True, True), "stop requested -> leave the cursor alone")
_Assert(Not _PD_ShouldParkCursor(False, False), "game not in front -> leave the cursor alone")

; A tray-icon click must not pause the script mid-run, and there is no tray Exit that skips saving.
_PD_KeepRunningOnTrayClick()
_Assert(Opt("TrayAutoPause") = 0, "tray click doesn't pause")
_Assert(Opt("TrayMenuMode") = 1, "no default tray menu (Pause/Exit)")

_AssertDone()
