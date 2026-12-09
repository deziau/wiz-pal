# Pet Dance Pal 2.0 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn W101 PD Script 1.5.1 into Pet Dance Pal 2.0: a renamed, single-exe AutoIt tool with a new 440×600 panel beside the game, live arrow display, run states, pause-on-focus-loss, auto-stop, log, and original art.

**Architecture:** One AutoIt entry script (`PetDancePal.au3`, the git-renamed `PetDanceScript.au3`) includes four focused modules: settings (INI, pure), run logic (pure helpers), panel (GUI build and update), engine (everything that touches the game). Pure modules get AutoIt unit tests; the panel gets a smoke test driven through a `--demo` switch; the engine is verified in game with the owner. Art is SVG in `assets/`, rendered once by a Python script (Edge headless + Pillow) into committed PNGs with their background colour baked in, embedded with `FileInstall`.

**Tech Stack:** AutoIt 3.3.18 x64 (Maps, OnEvent GUI, GDI+ UDF, WinAPI UDF), Aut2Exe; Python 3 + Pillow 12 for art; Microsoft Edge (`C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`) headless for SVG rendering.

**Spec:** [docs/superpowers/specs/2026-12-09-pet-dance-pal-2-design.md](../specs/2026-12-09-pet-dance-pal-2-design.md) (mockup alongside). Read both.

## Global Constraints

- Name "Pet Dance Pal", version "2.0"; window title "Pet Dance Pal 2.0"; files `PetDancePal.au3`, `PetDancePal.exe`, `PetDancePal.ini`.
- Panel outer size exactly 440×600. Fonts: Segoe UI (UI), Consolas (log). No custom fonts.
- Colours: teal `#0F3B3A`, marigold `#F5B83D`, sea glass `#7FD1C3` (only on teal), off-white `#F7FAF8`, muted text `#4d6166`, border `#c9d6d2`, paused floor `#5a4a12`, log background `#132c2b`.
- Game window `[CLASS:Wizard Graphical Client]` at (0,0); all pixel/click offsets stay relative to the window's outer top-left, unchanged from 1.5.1. No DPI-awareness change.
- Single exe, no installer, no bundled audio (use `_WinAPI_MessageBeep`), no Wizard101/KingsIsle art.
- Every wait in a run checks stop every 50 ms; Q bound only while running; no key or click after stop.
- Defaults (Restore defaults and missing INI keys): Wizard City only, snack 1, Games 1, Load wait 4500, Tolerance 15.
- Run AutoIt tests from **PowerShell**, never Git Bash (Git Bash rewrites `/ErrorStdOut` into a path): `& "C:\Program Files (x86)\AutoIt3\AutoIt3_x64.exe" /ErrorStdOut <test.au3>`; exit code = number of failures.
- Never run a test that presses Start while `[CLASS:Wizard Graphical Client]` exists; smoke tests use `--demo` and a copy of the exe in a temp folder.
- Commit after every task; push only at Task 7.

## Review Focus

1. **Clicking the panel mid-run** (Stop, log scroll, Details): the game must stay the active window and no pause may trigger. Pinned by the smoke test checking `WS_EX_NOACTIVATE` during the demo run (Task 4) and the in-game checklist (Task 6).
2. **Hand-edited or corrupt INI** (`Games=abc`, `Tolerance=999`, missing keys, empty file): each bad value falls back to its default; nothing crashes. Pinned in `tests/test_settings.au3` (Task 1).
3. **Saved panel position off-screen** (monitor unplugged, resolution changed): the panel is clamped into the work area. Pinned by `_PD_ClampToArea` tests (Task 2).
4. **No world selected** when pressing Start: the run doesn't start; the log says "Pick at least one world to dance in." Pinned in the smoke test (Task 4).
5. **Display scaling or wrong resolution** making the game client not 800×600: game status shows "Set the game to 800×600" instead of a run that silently fails. Pinned by `_PD_ClassifyGame` tests (Task 2).

---

## File Structure

| Path | Responsibility |
|---|---|
| `PetDancePal.au3` | Entry: directives, includes, `_Singleton`, `--demo` switch, OnEvent handlers, main loop. (git mv of `PetDanceScript.au3`) |
| `src/Settings.au3` | Defaults, number validation, INI load/save, migration from `PetDanceScript.ini`. Pure (file I/O only). |
| `src/RunLogic.au3` | Pure helpers: rotation, game-window classification, tally and auto-stop, log trimming, line formatting, clamping. |
| `src/Panel.au3` | Builds the panel and exposes update functions; owns the log; loads PNGs via GDI+. No game access. |
| `src/Engine.au3` | Everything touching the game: find/restore/activate/snap, arrow reading, playing, screen waits, pause, run loop, sounds. |
| `src/Screens.au3` | Table of screen signatures (empty until Task 6) and the fixed-delay fallbacks. |
| `src/Demo.au3` | Fake run for `--demo`: drives the panel through ready → running → paused → finished with no game. |
| `assets/icon.svg` | App icon source (exists). |
| `assets/worlds/{wc,kt,mb,ms,ds}.svg`, `assets/arrows/{up,dn,lt,rt}.svg` | Original line icons (taken from the mockup symbols). |
| `assets/png/…`, `assets/icon.ico` | Generated, committed. |
| `tools/render_art.py` | Renders SVG → PNG states + `.ico`. |
| `tests/Assert.au3` | Tiny assert helper. |
| `tests/test_settings.au3`, `tests/test_runlogic.au3` | Unit tests. |
| `tests/smoke_panel.au3` | Launches `PetDancePal.exe --demo` from a temp copy and checks the panel. |
| `tests/check_art.py` | Asserts generated art exists with the right sizes. |
| `_TestingScripts/CaptureScreens.au3` | Throwaway helper for the in-game capture session (Task 6). |

---

### Task 1: Test helper and settings module

**Files:**
- Create: `tests/Assert.au3`, `src/Settings.au3`, `tests/test_settings.au3`

**Interfaces:**
- Produces (`src/Settings.au3`):
  - `_PD_DefaultSettings() -> Map` with keys `Worlds` (array of 5 Bool, order WizardCity, Krokotopia, Marleybone, Mooshu, Dragonspyre), `Snacks` (array of 5 Bool), `Games` (Int), `LagTimer` (Int), `Tolerance` (Int), `Details` (Bool), `Advanced` (Bool), `PanelX`, `PanelY` (Int, or "" for automatic), `LastRun` (String).
  - `_PD_FixNumber($vRaw, $iMin, $iMax, $iDefault) -> Int`: whole number in range after `StringStripWS`, else default.
  - `_PD_LoadSettings($sIni) -> Map`: per-key fallback to defaults.
  - `_PD_SaveSettings($sIni, $mSettings)`
  - `_PD_MigrateIni($sOldIni, $sNewIni) -> Bool`: copies when old exists and new doesn't.
  - INI layout: `[Settings]` keys `WizardCity Krokotopia Marleybone Mooshu Dragonspyre Snack1..Snack5` (0/1), `Games`, `LagTimer`, `Tolerance` (same names as 1.5.1, so migration is a file copy); `[Panel]` `X`, `Y`, `Details`, `Advanced`; `[LastRun]` `Summary`.
  - Ranges: Games 1–9999, LagTimer 0–60000, Tolerance 0–255.
- Produces (`tests/Assert.au3`): `_Assert($bCond, $sName)` (prints `PASS name` / `FAIL name`, counts failures), `_AssertDone()` (prints `ALL PASS` or `N FAILED`, exits with failure count).

- [ ] **Step 1: Write `tests/test_settings.au3`** (`#include "Assert.au3"`, `#include "..\src\Settings.au3"`, temp INI paths under `@TempDir`):

```autoit
Local $d = _PD_DefaultSettings()
_Assert($d.Games = 1 And $d.LagTimer = 4500 And $d.Tolerance = 15, "defaults numbers")
_Assert(($d.Worlds)[0] And Not ($d.Worlds)[1] And ($d.Snacks)[0] And Not ($d.Snacks)[4], "defaults wizard city + snack 1")
_Assert(_PD_FixNumber("4,500", 0, 60000, 4500) = 4500, "comma rejected")
_Assert(_PD_FixNumber(" 12 ", 0, 255, 15) = 12, "spaces trimmed")
_Assert(_PD_FixNumber("999", 0, 255, 15) = 15, "over max -> default")
_Assert(_PD_FixNumber("", 1, 9999, 1) = 1, "empty -> default")
; corrupt file: Games=abc, Tolerance=999, no Snack keys, junk line
FileWrite($sBad, "[Settings]" & @CRLF & "Games=abc" & @CRLF & "Tolerance=999" & @CRLF & "Krokotopia=1" & @CRLF & "garbage" & @CRLF)
Local $m = _PD_LoadSettings($sBad)
_Assert($m.Games = 1 And $m.Tolerance = 15 And ($m.Worlds)[1] And ($m.Snacks)[0], "corrupt ini falls back per key")
_Assert(IsMap(_PD_LoadSettings(@TempDir & "\pdp_missing.ini")), "missing ini -> defaults map")
; round trip
$m.Games = 7 : $m.PanelX = 900 : _PD_SaveSettings($sRound, $m)
Local $r = _PD_LoadSettings($sRound)
_Assert($r.Games = 7 And $r.PanelX = 900 And $r.PanelY = "", "save/load round trip")
; migration
_Assert(_PD_MigrateIni($sOld, $sNew) And FileExists($sNew), "migrates when new missing")
_Assert(Not _PD_MigrateIni($sOld, $sNew), "no migrate when new exists")
_AssertDone()
```

- [ ] **Step 2: Run it and see it fail**
  Run (PowerShell): `& "C:\Program Files (x86)\AutoIt3\AutoIt3_x64.exe" /ErrorStdOut tests\test_settings.au3; $LASTEXITCODE`
  Expected: error that `src\Settings.au3` can't be included / functions undefined.

- [ ] **Step 3: Implement `tests/Assert.au3` and `src/Settings.au3`** to the interfaces above (`#include-once` in both; AutoIt Maps via `Local $m[]`).

- [ ] **Step 4: Run tests**: same command. Expected: `ALL PASS`, exit code 0. Also `Au3Check.exe -q src\Settings.au3` → 0 errors.

- [ ] **Step 5: Commit**: `git add tests/Assert.au3 tests/test_settings.au3 src/Settings.au3` · `git commit -m "Add settings module and tests for Pet Dance Pal 2.0"`

---

### Task 2: Run-logic helpers

**Files:**
- Create: `src/RunLogic.au3`, `tests/test_runlogic.au3`

**Interfaces:**
- Produces:
  - `_PD_NextIndex($iCurrent, $iCount) -> Int` (wraps to 0).
  - `_PD_PickedIndexes($aBools) -> Array` of indexes that are True (empty array allowed, `UBound` 0).
  - `_PD_ClassifyGame($bExists, $aPos, $aClient) -> String`: `"missing"` if not exists; `"size"` if client ≠ 800×600; `"moved"` if pos ≠ (0,0); else `"ready"`. `$aPos` from `WinGetPos`, `$aClient` from `WinGetClientSize`.
  - `_PD_NewTally() -> Map` keys `Done`, `Failed`, `Stopped`, `FailStreak` (Int).
  - `_PD_TallyAdd(ByRef $mTally, $sOutcome) -> Bool`: outcome `"done"` resets streak, `"failed"` increments it, `"stopped"` leaves it; returns True when `FailStreak` reaches 3.
  - `_PD_TallySummary($mTally, $iRequested) -> String`, exactly `"<played> of <requested> games: <d> done, <f> failed"` plus `", stopped"` if `Stopped > 0`.
  - `_PD_TrimLines($sText, $iMax) -> String`: keeps the last `$iMax` lines (split on `@CRLF`).
  - `_PD_ClampToArea($iX, $iY, $iW, $iH, $aArea) -> Array[2]`: `$aArea` = [left, top, right, bottom] work area; window fully inside.
  - `_PD_PanelSpot($aGamePos, $iW, $iH, $aArea) -> Array[2]`: x = game left + game width + 8, y = game top, then clamped.
  - `_PD_ArrowGlyph($sDir) -> String` for log Details: "Up"→"↑", "Down"→"↓", "Left"→"←", "Right"→"→".

- [ ] **Step 1: Write `tests/test_runlogic.au3`** with these assertions:

```autoit
_Assert(_PD_NextIndex(1, 2) = 0 And _PD_NextIndex(0, 2) = 1, "rotation wraps")
Local $b = [False, True, False, True, False], $none = [False, False, False, False, False]
Local $p = _PD_PickedIndexes($b)
_Assert(UBound($p) = 2 And $p[0] = 1 And $p[1] = 3, "picked indexes")
_Assert(UBound(_PD_PickedIndexes($none)) = 0, "none picked")
Local $pos = [0, 0, 816, 639], $cli = [800, 600], $cli2 = [640, 480], $moved = [40, 10, 816, 639]
_Assert(_PD_ClassifyGame(True, $pos, $cli) = "ready", "ready")
_Assert(_PD_ClassifyGame(True, $pos, $cli2) = "size", "scaled/wrong size")
_Assert(_PD_ClassifyGame(True, $moved, $cli) = "moved", "moved")
_Assert(_PD_ClassifyGame(False, 0, 0) = "missing", "missing")
Local $t = _PD_NewTally()
_PD_TallyAdd($t, "failed") : _PD_TallyAdd($t, "stopped")
_Assert(Not _PD_TallyAdd($t, "failed"), "stopped doesn't break or extend streak (2)")
_Assert(_PD_TallyAdd($t, "failed"), "third failure in a row -> auto-stop")
_PD_TallyAdd($t, "done")
_Assert($t.FailStreak = 0, "done resets streak")
_Assert(_PD_TallySummary($t, 10) = "5 of 10 games: 1 done, 3 failed, stopped", "summary text")
_Assert(_PD_TrimLines("a" & @CRLF & "b" & @CRLF & "c", 2) = "b" & @CRLF & "c", "trim keeps last lines")
Local $area = [0, 0, 1366, 728], $g = [0, 0, 816, 639]
Local $s = _PD_PanelSpot($g, 440, 600, $area)
_Assert($s[0] = 824 And $s[1] = 0, "panel beside game")
Local $c = _PD_ClampToArea(3000, -50, 440, 600, $area)
_Assert($c[0] = 926 And $c[1] = 0, "off-screen position clamped")
_Assert(_PD_ArrowGlyph("Left") = "←", "glyph")
_AssertDone()
```

  (Played count in the summary = Done + Failed + Stopped.)

- [ ] **Step 2: Run it and see it fail** (functions undefined).
- [ ] **Step 3: Implement `src/RunLogic.au3`** to the interfaces (`#include-once`, no game or GUI calls).
- [ ] **Step 4: Run** `tests\test_runlogic.au3` and `tests\test_settings.au3`. Expected: both `ALL PASS`.
- [ ] **Step 5: Commit**: `git commit -m "Add pure run-logic helpers with tests"`

---

### Task 3: Original art and render pipeline

**Files:**
- Create: `assets/worlds/{wc,kt,mb,ms,ds}.svg`, `assets/arrows/{up,dn,lt,rt}.svg` (24×24 viewBox line icons copied from the `<symbol>`s in the spec mockup, `stroke="currentColor"`, no fill), `tools/render_art.py`, `tests/check_art.py`
- Generate (commit): `assets/png/…`, `assets/icon.ico`, `assets/png/logo30.png`

**Interfaces:**
- Produces (exact file names the panel loads; every PNG is opaque, background baked in):
  - Worlds 44×44 on `#F7FAF8`: `world_<id>_<state>.png`, id ∈ `wc kt mb ms ds`, state ∈ `off on now off_lock on_lock now_lock`.
    - off: white circle, 2 px `#c9d6d2` ring, icon `#8aa09b`.
    - on: `#0F3B3A` circle, icon `#F5B83D`, check badge (15 px `#7FD1C3` disc, teal ✓) bottom-right.
    - now: on + 11 px marigold dot top-right.
    - `_lock` variants: same drawn at 50% over `#F7FAF8`.
  - Arrow tiles 42×42 on the floor colour: `tile_<dir>_<state>.png`, dir ∈ `up dn lt rt`, state ∈ `read` (fill `#164d4b`, arrow `#7FD1C3`), `done` (fill `#7FD1C3`, arrow `#0F3B3A`), `now` (fill `#F5B83D`, arrow `#0F3B3A`), `paused` (fill `#6e5c1c`, arrow `#e9d9a0`); background `#0F3B3A` except `paused` on `#5a4a12`. Plus `tile_empty.png` (dashed `#2b6461` outline on teal) and `tile_empty_paused.png` (`#8a7426` on `#5a4a12`). 8 px corner radius.
  - `logo30.png` (30×30 from `icon.svg`, on `#F7FAF8`), `icon.ico` sizes 16, 24, 32, 48, 256.
- `tools/render_art.py`: for each output, write a temporary HTML page (inline SVG + CSS for the state) and run Edge: `msedge.exe --headless --disable-gpu --hide-scrollbars --force-device-scale-factor=4 --window-size=W,H --screenshot=<tmp.png> file:///<page>`; then Pillow `resize((W,H), LANCZOS)` and save. `.ico` from a 1024 px render of `icon.svg` via `Image.save(..., sizes=[...])`.

- [ ] **Step 1: Write `tests/check_art.py`**: plain asserts (no pytest): every expected file exists; worlds 44×44, tiles 42×42, logo 30×30; `icon.ico` opened with Pillow reports sizes ⊇ {16,24,32,48,256}; corner pixel of `world_wc_on.png` ≈ `#F7FAF8` (±6 per channel) and centre-ish pixel of `tile_up_now.png` ≈ `#F5B83D`. Prints `ALL PASS`, exit 1 on failure.
- [ ] **Step 2: Run** `python tests/check_art.py` → fails (files missing).
- [ ] **Step 3: Create the SVGs and `tools/render_art.py`**; run `python tools/render_art.py`.
- [ ] **Step 4: Run** `python tests/check_art.py` → `ALL PASS`. Open `assets/png/world_kt_now.png` and `tile_lt_paused.png` and look at them (Read tool) to confirm they match the mockup.
- [ ] **Step 5: Commit** SVGs, script, test and generated PNG/ICO: `git commit -m "Add original Pet Dance Pal art and render script"`

---

### Task 4: Panel, entry script and demo mode

**Files:**
- Rename: `git mv PetDanceScript.au3 PetDancePal.au3`
- Create: `src/Panel.au3`, `src/Demo.au3`, `tests/smoke_panel.au3`
- Modify: `PetDancePal.au3` (keep the 1.5.1 game code in it untouched for now, but drive it from the new panel; Task 5 moves it to `src/Engine.au3`)

**Interfaces:**
- Consumes: Task 1 settings, Task 2 helpers, Task 3 file names.
- Produces (`src/Panel.au3`):
  - `_PD_BuildPanel() -> HWND`: creates the 440×600 window per the spec's panel section (mockup is the layout reference), `FileInstall`s the PNGs to `@TempDir & "\PetDancePal"` (deleted on exit), sets the window icon from `icon.ico`.
  - `_PD_PanelApply($mSettings)` / `_PD_PanelRead() -> Map` (UI ↔ settings; `_PD_PanelRead` runs `_PD_FixNumber` and writes corrected values back into the boxes).
  - `_PD_PanelSetGameStatus($sKind)`: `$sKind` from `_PD_ClassifyGame` plus `"notfront"`; texts exactly "Game ready, 800×600", "Game window moved" (+ Snap button visible), "Set the game to 800×600", "Wizard101 not running", "Game not in front"; dot green `#3aa76d` / amber `#F5B83D` / red `#d0533f`.
  - `_PD_PanelFloorReady()`; `_PD_PanelFloorRun($iGame, $iTotal, $sWorldName, $sChip, $mTally, $aArrows, $iPlaying, $fProgress)` where `$aArrows` is an array of "Up/Down/Left/Right", `$iPlaying` = index being played (−1 = still reading, `UBound` = all played); `_PD_PanelFloorPaused($iGame, $iTotal)` (banner text exactly "Paused in game N of M. Click the game window to carry on from the next round.").
  - `_PD_PanelSetCurrent($iWorld, $iSnack)` (−1 = none), `_PD_PanelLock($bRunning)` (also swaps Start ↔ Stop and sets/clears `WS_EX_NOACTIVATE`).
  - `_PD_Log($sText, $bDetail = False)`: prepends `HH:MM ` for run lines, skips detail lines unless Details is on, trims with `_PD_TrimLines(..., 500)`, scrolls to the end. `_PD_LogCopy()` uses `ClipPut`.
  - Event hooks set flags read by the main loop: `$g_bStartRequested`, `$g_bStopRequested` (shared with Q), `$g_bSnapRequested`.
- Produces (`PetDancePal.au3`): `Opt("GUIOnEventMode", 1)`, `_Singleton("PetDancePal")`, settings migrate+load, panel placed with `_PD_PanelSpot` (or saved X/Y via `_PD_ClampToArea`), dragging remembered via `WM_EXITSIZEMOVE`, settings saved on Start and on close, status refreshed by `AdlibRegister` every 1000 ms when idle. Start with no world picked → `_PD_Log("Pick at least one world to dance in.")` and no run. Snap (`$g_bSnapRequested`, idle only) → `WinMove` the game to (0,0) and refresh the status. `--demo` (`$CmdLine`) runs `_PD_Demo()` from `src/Demo.au3` instead of the engine: ready → 2 fake games with arrows reading/playing (300 ms steps) → paused 2 s → finished, logging as a real run, never touching any other window.

- [ ] **Step 1: Write `tests/smoke_panel.au3`**: copy `PetDancePal.exe` to `@TempDir\pdp_smoke\` with a hand-written `PetDanceScript.ini` (Games=7, Krokotopia=1) next to it; then:
  - run `--demo`; `WinWait("Pet Dance Pal 2.0", "", 10)`; assert outer size 440×600;
  - assert Games box reads "7" (migration worked) and `PetDancePal.ini` exists after Start;
  - `ControlSend` "4,5x00" to Load wait → reads "4500" (after `ControlSetText ""`);
  - clear all worlds, click Start → log contains "Pick at least one world to dance in.";
  - click Restore defaults → Games "1", Load wait "4500";
  - pick a world, click Start (demo run) → within 2 s the window's ex-style has `WS_EX_NOACTIVATE`; log gains "Game 1"; after the demo ends the ex-style is cleared and log contains "Finished";
  - click Copy → `ClipGet()` contains "Finished";
  - close the window → process exits within 5 s; temp art folder removed.
  Use `_Assert`/`_AssertDone`; skip (exit 0 with "SKIP") if the game window exists.
- [ ] **Step 2: Build and run it to see it fail**: `Aut2exe_x64.exe /in PetDancePal.au3 /out PetDancePal.exe /icon assets\icon.ico /x64` fails or the smoke test fails (no panel yet).
- [ ] **Step 3: Implement `src/Panel.au3`, `src/Demo.au3` and the entry changes.** Controls: picture controls for medallions, tiles and logo (PNG → `_GDIPlus_BitmapCreateHBITMAPFromBitmap` → `STM_SETIMAGE`); labels with background colour for snack segments, Start/Stop, links and the status dot; inputs with `$ES_NUMBER`; read-only multiline edit with vertical scroll for the log (Consolas 9, `#a9cfc7` on `#132c2b`).
- [ ] **Step 4: Verify**: Au3Check 0 errors on all `.au3`; build; run the smoke test (PowerShell) → `ALL PASS`; run both unit tests → `ALL PASS`; screenshot the demo mid-run and paused (built-in browser cannot; use `_ScreenCapture_CaptureWnd` in a scratch script to save PNGs to the scratchpad) and compare with the mockup.
- [ ] **Step 5: Commit**: `git commit -m "New Pet Dance Pal panel with demo mode and smoke test"`

---

### Task 5: Engine on the new panel

**Files:**
- Create: `src/Engine.au3`, `src/Screens.au3`
- Modify: `PetDancePal.au3` (remove the old game code; call `_PD_Run($mSettings)`)

**Interfaces:**
- Consumes: everything above.
- Produces:
  - `src/Screens.au3`: `Global $g_aScreens[0][5]` rows `[name, x, y, colour, tolerance]` (empty for now); `_PD_WaitScreen($sName, $iTimeoutMs, $iFallbackMs) -> String`: `"seen"` when all rows for that name match; `"timeout"`; `"stopped"` as soon as `$g_bStopRequested` is set; or `"fallback"` after sleeping `$iFallbackMs` through `_PD_Wait` when the name has no rows. Names: `"location"`, `"results"`, `"snacks"`, `"exit"`.
  - `src/Engine.au3`: `_PD_Run($mSettings) -> Map` tally; `_PD_Wait($iMs) -> Bool` (from 1.5.1); `_PD_GameInput($sKind, $vArg) -> String` (`"ok"`, `"paused"`, `"stopped"`), the only function that calls `Send`/`MouseClick`; it checks stop and `WinActive($hGame)` first and enters pause when not active; `Global Const $PD_ARROW_GAP_WAIT = False` (Task 6 decides).
- Behaviour (spec "Run behaviour and reliability" items 1–7, exact):
  - pixel coordinates, colours and click positions copied unchanged from 1.5.1 (`PetDanceScript.au3` at tag `1.5.1`);
  - state chip texts exactly: "Starting", "Opening the dance", "Reading arrows, round N", "Playing round N", "Waiting for results", "Feeding snack", "Leaving", "Loading";
  - each read arrow goes to the panel immediately; each played arrow advances `$iPlaying`; Details log line "Round N read: ↑ ← ← ↓ →";
  - pause: abandon the round, `_PD_PanelFloorPaused`, log "Paused: game not in front (round N)", wait (stop-checked) until active, then accept whichever comes first: arrows (continue reading the next round) or `_PD_WaitScreen("results")`; neither within 15 s → game "failed", reason "interrupted";
  - after any failure: continue only if `_PD_WaitScreen` recognises a screen with a known way back; with the empty table this always stops the run with the reason (1.5.1 behaviour);
  - auto-stop on `_PD_TallyAdd` returning True: log in red-equivalent wording "Stopped: 3 games failed in a row (<last reason>)" and `_WinAPI_MessageBeep(0x30)`;
  - finish: `_WinAPI_MessageBeep(0)`; error stop: `_WinAPI_MessageBeep(0x30)`; Q/Stop: no sound;
  - log per game exactly "Game N, <World>: done, fed snack S" / "…: done" (no snack) / "…: failed (<reason>)"; run end "Finished: <_PD_TallySummary>" or "Stopped: …"; save summary to `[LastRun]`.

- [ ] **Step 1: Add engine checks to `tests/test_runlogic.au3`** for `_PD_WaitScreen` with an empty table: returns `"fallback"` and takes ≥ fallback ms; returns `"stopped"` within 200 ms when `$g_bStopRequested` is set before a 5000 ms fallback.
- [ ] **Step 2: Run** → fails (undefined).
- [ ] **Step 3: Implement `src/Screens.au3` and `src/Engine.au3`; wire `PetDancePal.au3`.**
- [ ] **Step 4: Verify**: Au3Check clean; unit tests and smoke test `ALL PASS`; build exe; with the game **closed**, real Start shows "Wizard101 not running" and logs it without crashing (smoke-test style check in a scratch script).
- [ ] **Step 5: Commit**: `git commit -m "Port game engine to the new panel with pause, auto-stop and screen-wait hooks"`

---

### Task 6: In-game capture and checks (with the owner)

**Files:**
- Create: `_TestingScripts/CaptureScreens.au3`
- Modify: `src/Screens.au3` (fill `$g_aScreens`), `src/Engine.au3` (`$PD_ARROW_GAP_WAIT`, banner wording if needed), `docs/superpowers/specs/2026-12-09-pet-dance-pal-2-design.md` (record answers)

- [ ] **Step 1: Write the capture helper**: moves the game to (0,0); F6 records `PixelGetColor` at a 5×5 grid around each candidate point (the 1.5.1 click points: location row y=490, Play/Next/Feed (620–627, 588), snack row y=480, Exit (184,588)) plus 6 corner/centre points, appending `screen,x,y,colour` lines to `@ScriptDir\screens.csv` under the screen name typed in a prompt; F7 quits.
- [ ] **Step 2: Session with the owner**: owner stands on each screen (location picker, results, snack picker, back in world) and presses F6. Also ask: what happens after a wrong round (ends or continues), and dance a Dragonspyre game while the helper logs the arrow pixel every 20 ms to see if identical arrows have a gap.
- [ ] **Step 3: Pick signatures**: for each screen, 2–3 points whose colour differs from every other captured screen by > 40 per channel; write rows into `$g_aScreens`. Screens with none keep the fallback. Set `$PD_ARROW_GAP_WAIT` from the gap log. Update the spec's "Open" note with the answers and the banner text if the game ends after a miss.
- [ ] **Step 4: In-game checklist with the owner** (spec "Testing"): 3-game run across two worlds and two snacks; alt-tab mid-round (pause/resume); click Stop and scroll the log mid-run (game stays active); Q mid-wait; close the game mid-run; wrong resolution; Dragonspyre identical arrows; slow results screen. Record pass/fail per item in the commit message.
- [ ] **Step 5: Commit**: `git commit -m "Add screen signatures and in-game verified settings"`

---

### Task 7: Rename, README, licence, build and release

**Files:**
- Modify: `README.md`, `LICENSE`
- Delete: `W101.ico`, `PetDanceScript.exe`
- Create (build output, not committed): `PetDancePal.exe`

- [ ] **Step 1: README**: title "Pet Dance Pal", line "A Pet Dance helper for Wizard101", download link to the latest release, the panel screenshot (from Task 4), setup steps (same game settings as 1.5.1), using the panel (worlds, snacks, Advanced, Q/Stop, pause, log Copy), troubleshooting for each game-status text, changelog "2.0" then "Before Pet Dance Pal" with the existing entries, **Credits** exactly: "Pet Dance Pal started as [W101 PD Script](https://github.com/austinwebber/W101-PD-Script) by Austin Webber (originally by Zachary King). Thank you!", the line "Pet Dance Pal is an unofficial fan tool and is not affiliated with or endorsed by KingsIsle Entertainment.", and "Building from source" (Aut2Exe command with `assets\icon.ico`; `python tools/render_art.py` only when art changes).
- [ ] **Step 2: LICENSE**: keep "Copyright (c) 2021 Austin Webber", add the line "Copyright (c) 2026 deziau" below it.
- [ ] **Step 3: Remove** `W101.ico` and `PetDanceScript.exe` from git; update `.gitignore` with `PetDancePal.exe` and `*.ini`.
- [ ] **Step 4: Final verification**: Au3Check clean on every `.au3`; all three AutoIt tests and `check_art.py` → `ALL PASS`; build `PetDancePal.exe`; smoke test on the built exe → `ALL PASS`.
- [ ] **Step 5: Commit, then ask the owner before pushing and publishing**: `git commit -m "Pet Dance Pal 2.0"`; on the owner's go-ahead: push, `gh release create 2.0 PetDancePal.exe -R deziau/W101-PD-Script-Dezi --title "Pet Dance Pal 2.0" --notes-file <notes>`.
