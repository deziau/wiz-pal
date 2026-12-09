# Pet Dance Pal 2.0: design

Status: approved. **Renamed 2026-12-10 to "Wiz Pal"** (owner's choice, as hatch/timer/talent tools join): files `WizPal.au3` / `WizPal.exe` / `WizPal.ini`, window "Wiz Pal 2.0"; settings migrate from `PetDancePal.ini`, then `PetDanceScript.ini`. The rest of this document keeps the old name. Mockup: [2026-12-09-pet-dance-pal-2-mockup.html](2026-12-09-pet-dance-pal-2-mockup.html) (open in a browser; three windows at real size: ready, mid-run, paused).

## Intent

The owner (deziau) is taking over a five-year-old AutoIt tool, "W101 PD Script" (MIT, Austin Webber; originally Zachary King), that plays the Wizard101 Pet Dance minigame. They want it to become **their own tool**: a new name, a modern panel and original art, while crediting the original author. They also want the reliability problems found in the 1.5 reviews (Claude, Codex, Antigravity) fixed in the same release.

Who it's for: the owner first, then anyone downloading it from the owner's GitHub releases.

## Goals

1. Rename to **Pet Dance Pal**, version **2.0**, with an original app icon.
2. Replace the 242×230 grey form and the popup progress bar with one modern panel (440×600) that sits beside the game and stays visible during a run.
3. Show what the tool is doing: the arrows it read and is playing, the run state, results so far, and a log.
4. Make runs safer: never type into the wrong window, never hang silently, stop after repeated failures.
5. Credit the original author in the README; keep the MIT notice.

## Non-goals (for 2.0)

- Time remaining, "finish this game then stop", keep-on-top toggle, an in-panel "test pixels" calibration tool (planned for 2.1).
- DPI awareness and switching to client-area coordinates. The current window-relative pixel offsets are calibrated and work at 100% scaling; changing either would mean re-measuring every offset. The game status line (below) warns when the window isn't the expected size instead.
- Log files on disk, multiple game windows, Steam-specific handling.
- Renaming the GitHub repository (the owner's choice, separate from this work).

## Anti-goals (failure even if it "works")

- Any run that is less reliable than 1.5.1 on a correctly set-up game.
- The panel taking focus from the game during a run, so that keys or clicks go to the wrong window.
- Requiring an installer, a runtime or extra files: it stays a single `.exe`.
- Any Wizard101 or KingsIsle artwork, logo or lettering in the app or repo.

## Constraints

- **AutoIt v3** (3.3.18, x64), compiled with Aut2Exe; single exe. Images ship inside the exe (`FileInstall` to a temp folder at start, cleaned up on exit).
- Game window: class `[CLASS:Wizard Graphical Client]`, moved to (0,0), 800×600 resolution. All pixel and click offsets are relative to the window's top-left (outer) corner, as today.
- Input is `Send`/`MouseClick` to the active window, so the game must be in front for every action.
- Fonts: Segoe UI for all UI text, Consolas for the log (both on every Windows PC). No custom fonts.
- Must fit beside an 800×600 game on a 1366×768 screen: panel is **440×600 outer size**.
- MIT licence: keep `Copyright (c) 2021 Austin Webber`; add the owner's line for new work.

## Approaches considered

1. **Restyle inside AutoIt (chosen).** Keep the proven game-playing logic and rebuild only the panel. Single small exe, same toolchain. Trade-off: polish such as rounded corners and live tiles needs images or GDI+ drawing rather than CSS.
2. **Rewrite in C# or Python.** Easiest path to a modern look, but the pixel-reading engine would have to be rewritten and re-tuned in game, and the download grows (runtime or ~30 MB bundle). Risks the part that works.
3. **AutoIt engine with a WebView2 (HTML) panel.** Best-looking, but needs the WebView2 runtime and a bridge between the two halves; the most moving parts for a small panel.

The owner handed over the "how"; option 1 is Claude's call. The owner picked the look from three directions: **B's** light teal/marigold style, live arrow panel and settings, **A's** round world medallions, and **C's** log console.

## The panel

One window, 440×600, light theme. Colours: deep teal `#0F3B3A`, marigold `#F5B83D`, sea glass `#7FD1C3` (only on teal, never as text on light), off-white `#F7FAF8`, muted text `#4d6166`, border `#c9d6d2`.

Top to bottom (see mockup):

1. **Title bar**: native, "Pet Dance Pal 2.0".
2. **Header**: app icon (30 px), "Pet Dance Pal" in Segoe UI bold ~19 px, small version text, and on the right the **game status**: coloured dot + text.
   - Green "Game ready, 800×600": window found, at (0,0) and the expected size.
   - Amber "Game not in front" (during a run) or "Game window moved" plus a **Snap game** button that moves the window back to (0,0).
   - Amber "Set the game to 800×600": found but the wrong size (Snap can't change resolution).
   - Red "Wizard101 not running".
   - Refreshed about once a second while idle, and continuously during a run.
3. **Dance floor** (dark teal panel):
   - Ready: one line of guidance ("Stand on the dance spiral in game, then press Start.") and 7 dashed empty arrow slots.
   - Running: "Game 3 of 10, Wizard City", a state chip (see Run states), a tally "2 done, 0 failed", the 3–7 arrows read this round as tiles (played = sea glass, being played = marigold, read but not yet played = dark, unused = dashed), and a thin overall progress bar.
   - Paused: the panel turns amber-brown; a marigold banner replaces the game line: "Paused in game 3 of 10. Click the game window to carry on from the next round."
4. **Where to dance**: five round medallions (44 px) with original icons: tower (Wizard City), pyramid (Krokotopia), clock (Marleybone), pagoda (MooShu), flame (Dragonspyre), names underneath. Selected = filled teal with marigold icon and a small check badge; the world being played gets a marigold dot. Hint text "takes turns between the ones you pick".
5. **Snack slots to feed**: segmented 1–5 toggle; selected = marigold; the slot fed next gets the marigold dot; "none picked = no feeding".
6. **Games** and **Load wait (ms)** number boxes (digits only).
7. **▸ Advanced (tolerance 15)** toggle and **Restore defaults**. Expanding shows a Tolerance box (0–255) as a third box in the same row; the window does not grow. Restore defaults: Wizard City only, snack 1, 1 game, 4500 ms, tolerance 15 (idle only).
8. **Start dancing** button (teal) which becomes **Stop / or press Q** (marigold) while running.
9. **Log**: header "Log" with **Details** (toggle) and **Copy** (copies the whole log to the clipboard). Read-only, dark, Consolas ~11 px, scrolls, keeps the last 500 lines.
   - Always: settings loaded, last run summary at start-up, one line per game ("21:05 Game 2, Krokotopia: done, fed snack 3"), pauses, stops, failures with reasons, run summary.
   - With Details on: the arrows read each round ("Round 4 read: ↑ ← ← ↓ →") and each step's timing.
   - Wording must only claim what was detected: "sequence played", "results screen seen", "snack clicked".

While running, worlds, snacks, number boxes and Advanced are disabled (drawn faded). Settings are saved to `PetDancePal.ini` next to the exe when Start is pressed and when the window closes, along with the panel position if the owner dragged it and the last run summary. On first start, if `PetDanceScript.ini` exists and `PetDancePal.ini` doesn't, its values are copied over.

**Position**: on Start (and at launch if the game is found), the panel moves to the right of the game window (x = game right edge + 8, y = game top), clamped to the screen's work area. If the owner drags it, that position is remembered and used instead. No "below the game" placement.

**Not taking focus**: during a run the window gets the no-activate style, so clicking Stop or scrolling the log never brings it to the front. Pressing Start activates the panel (unavoidable); the run then brings the game to the front and waits until it is active before sending anything.

**Sound**: a Windows system sound (no bundled audio) when a run finishes, and a different one when it stops because of an error or auto-stop. No sound for a pause or a Q stop.

## Run states

Shown as the chip on the dance floor and logged on change:

`Starting` (bringing game to front) → per game: `Opening the dance` → `Reading arrows, round n` → `Playing round n` → … → `Waiting for results` → `Feeding snack` → `Leaving` → `Loading` → next game. Plus `Paused`, and the end states `Finished`, `Stopped` (Q or the Stop button), `Stopped: <reason>`.

## Run behaviour and reliability

Everything from 1.5.1 stays: Q only bound during a run, every wait checks for stop every 50 ms, no input after stop, minimised game restored, game existence checked every game, digits-only inputs with reset of invalid values.

New in 2.0:

1. **The panel stays responsive.** The GUI runs in OnEvent mode. Start sets a flag, and the run loop runs from the main loop (not inside the button handler), so Stop clicks and redraws are handled during its 50 ms waits. The panel is updated from the run loop at each state change, arrow read and arrow played.
2. **Pause when the game isn't in front.** Before every key press and click, check that the game window is active. If not: state Paused, abandon the current round's sequence, log it. When the game is active again, wait for a recognisable point to carry on: the next round's arrows starting, or the results screen. If neither appears within the normal timeouts, the game counts as failed with reason "interrupted" (and the "never click blind" rule below decides whether the run continues). Stop and Q work while paused.
   *Answered in game 2026-12-10:* a missed round does NOT end the game: it keeps showing sequences (and may repeat a round), and ends with "Try harder! Your pet has not improved" after more mistakes. So after a pause the engine reads each sequence until the game goes quiet (count unknown) and plays on until a results screen shows; a game with a pause counts as failed ("interrupted").
3. **Count each arrow once.** After reading an arrow, wait until its detection pixel no longer matches before accepting the next one, with a time limit of about 1.5 s on that wait. This assumes there is a visible gap between two identical arrows in a row; that must be confirmed in game. If there is no gap, keep today's timing approach for that case and note it in the code.
4. **Wait for screens instead of guessing.** Before clicking Next, a snack slot, Feed and Exit, wait (with a time limit) for a pixel that only appears on that screen. These pixel signatures are not known yet; they will be captured with the owner in game using a small throwaway helper (sit on each screen, press a key, it records the colours under the button positions). Load wait stays as the extra delay after Exit while the world loads.
   *Fallback (Claude's call):* if a screen has no pixel that reliably tells it apart, that step keeps 1.5.1's fixed delay. 2.0 ships either way; each step's method is noted in the code.
   *Order (Claude's call):* the panel and everything that doesn't need the game is built first; the capture session happens partway through; the screen waits and arrow-gap check come after it.
5. **Never click blind after a failure (Claude's call).** When a game fails, the tool only carries on to the next game if it can recognise the screen it's on and knows that screen's safe way back to the spiral. If it can't, it stops the run straight away with the reason, rather than clicking at positions where Next, Feed and Play overlap. Until screen signatures exist, every failure stops the run (as 1.5.1 does).
6. **Auto-stop.** A game fails on: no arrows within 15 s, a screen wait timing out, or being interrupted and not recoverable. After **3 failed games in a row** the run stops with the reason in red in the log and the error sound. Games stopped with Q don't count as failures.
7. **Results counter.** Done and failed counts on the dance floor; kept visible after the run ends and saved as the last-run summary.

## Rename, credit and licence

- Source becomes `PetDancePal.au3` (git rename, history kept); exe `PetDancePal.exe`; the old exe is removed from the repo, since releases carry it.
- README retitled "Pet Dance Pal", with a description line "a Pet Dance helper for Wizard101" so it can be found, and a **Credits** section: "Pet Dance Pal started as [W101 PD Script](https://github.com/austinwebber/W101-PD-Script) by Austin Webber (originally by Zachary King). Thank you!" Old changelog entries stay under a "Before Pet Dance Pal" heading.
- LICENSE: keep "Copyright (c) 2021 Austin Webber", add "Copyright (c) 2026 deziau".
- Unofficial-tool line in the README: not affiliated with or endorsed by KingsIsle Entertainment.

## Art

- **App icon (owner's pick)**: a floppy sea-glass wizard hat with stars and a marigold band on a deep teal tile, generated with Higgsfield (Recraft V4.1, vector) and chosen by the owner over Antigravity's and Claude's concepts. Source: [`assets/icon.svg`](../../../assets/icon.svg) (keeps its C2PA provenance metadata). Rendered to a multi-size `.ico` (16, 24, 32, 48, 256) and used as the exe icon, the window icon and the 30 px header logo. Replaces `W101.ico`, which is deleted.
- **World icons, arrow tiles, check badges, markers**: original line icons as in the mockup.
- Source art is kept as SVG in `assets/`. A small committed Python script renders the PNG states the panel needs (each world icon off/on/locked, each arrow direction in each tile state) and the `.ico`. *Renderer (Claude's call):* Pillow can't read SVG, so the script renders each SVG with Microsoft Edge in headless mode (already on every Windows 10/11 PC, no new install) at 4× size, then uses Pillow to downscale, compose the state variants and write the multi-size `.ico`. The PNGs and `.ico` are committed, so building the exe only needs Aut2Exe; the art script is only rerun when art changes. The README's "Building from source" section covers both.

## What's left to the builder

- Exact pixel positions and spacing (the mockup is the reference; native controls may differ slightly, e.g. square instead of rounded corners on the snack segments and number boxes).
- Code structure inside the `.au3` (functions, includes), how images are swapped (picture controls with GDI+-loaded PNGs is the expected route).
- Log wording beyond the examples, keeping the "only claim what was detected" rule.
- The capture helper for screen signatures (throwaway, not shipped).

## Testing

- Au3Check clean; build with Aut2Exe x64.
- Automated smoke tests (as for 1.5.1) on a copy of the exe: panel opens at 440×600, every state can be shown (a hidden `--demo` command-line switch that plays a fake run with no game is acceptable for this), digits-only boxes, Restore defaults, Copy log, settings saved and migrated from `PetDanceScript.ini`.
- In-game checklist with the owner: a 3-game run across two worlds with two snack slots; alt-tab mid-round (pause, resume); Q mid-wait; close the game mid-run; wrong window size; identical arrows in a row (Dragonspyre); slow results screen.
