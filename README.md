# Wiz Pal

Helpers for Wizard101 (formerly Pet Dance Pal). It plays the **Pet Dance**: it reads the dance arrows on screen and plays them back for you, feeds your pet a snack after each game, and takes turns between the worlds you pick. It also has a **Pet** tab, a **Hatch** tab and **timers**.

## Download

Get the latest `WizPal.exe` from the [Releases page](https://github.com/deziau/wiz-pal/releases/latest). It's a single file: no installer.

## Set up the game

Wiz Pal reads exact screen colours, so the game must use these settings:

    Resolution: 800x600
    UI Size: HUGE
    Texture Detail: HIGH
    Hardware Cursor: ON
    Brightness: MAX
    Particles: MAX
    Shadows: ON
    Classic Mode: ON

Windows display scaling should be 100%.

## Use it

1. Log in, go to the Pet Dance game and stand on the spiral in front of it, with no menu open.
2. Run `WizPal.exe`. The panel opens beside the game; the top right shows whether the game is ready.
3. Pick the worlds to dance in (it takes turns between them), the snack slots to feed (none = no feeding), the number of games and the load wait.
4. Press **Start dancing**. The panel shows the arrows it read, the one being played, and how many games are done or failed.
5. Press **Q** or **Stop** at any time to stop.

While running:
- If you click away from the game, the run **pauses** and carries on when you click back on the game window.
- After **3 failed games in a row** it stops by itself, with the reason in the log.
- Clicking the panel never takes focus from the game.

**Advanced** shows Color Tolerance (default 15; raise it if arrows aren't being read). **Restore defaults** resets everything. In the log, **Details** adds the arrows read each round and **Copy** copies the log, handy when asking for help. Your choices are saved to `WizPal.ini` next to the exe; settings from Pet Dance Pal and version 1.5 are picked up automatically.

## Pet, Hatch and timers

The panel has three tabs: **Dance**, **Pet** and **Hatch**. A timers strip runs along the bottom of every tab.

**First start.** Wiz Pal reads your own Wizard101 install (pets, talents, plants, icons) into a `WizPal-data` folder next to the exe. This takes a few seconds and happens again after a game patch. It never changes the game's files. Icons and pet data are read from your own Wizard101 install and are not included.

**Pet tab.** Open the pet window in game and Wiz Pal reads it on its own. The game must be at 800×600, with the Talents page showing and nothing covering it.
- It shows the pet's stats and each talent's value worked out from those stats, plus a hint when a few more points would raise a talent's shown %.
- If something can't be read it says "check …" instead of guessing.
- Values for talent kinds that aren't checked against the wiki carry a "≈".

**Hatch tab.** Pick both pets from the list of every pet in your game. It also reads the in-game hatch window or Hatch Kiosk when it's open (game at 800×600, nothing covering it). It shows:
- the chance of each body coming back,
- the baby's Wow Factor for each body,
- how many hatches give 75, 90 and 99 %,
- an Exclusive warning.

Press **I hatched it** to add an egg timer. When the two parents' hatch times differ, the timer is labelled "up to". It doesn't predict which talents the baby inherits or which talent a pet learns next: those odds aren't in the game files.

**Timers.** Press **+** to add an Energy, Egg, Plants or Custom timer. When one is due you get a Windows notification from the tray icon. Timers are saved in `WizPal.ini`. Energy is read from the globe when nothing covers it (game at 800×600), else Wiz Pal asks for it; while an energy timer runs it rereads the globe every 5 minutes and learns your max energy and how fast it refills.

These tools only look at the screen and read files. They never send keys or clicks.

## Troubleshooting

| Panel says | What to do |
|---|---|
| Wizard101 not running | Open and log in to the game. |
| Game window moved | Press **Snap game** to put it back in the top-left corner. |
| Set the game to 800×600 | Change the game resolution to 800x600. If it already is, set Windows display scaling to 100%. |
| Game not in front | Click the game window; a paused run carries on. |
| Log: "no arrows seen" | Check the game settings above and that no menu is open, then raise Color Tolerance under Advanced. |
| Down arrows sometimes missed | The Down arrow's colour sits right at the default tolerance edge: raise Color Tolerance to 20. |

## Use at your own risk

Wiz Pal is an unofficial fan tool and is not affiliated with or endorsed by KingsIsle Entertainment. KingsIsle's terms of use don't allow automatic programs that access the game, so using it could put your account at risk.

## Changelog

**Unreleased**
- New Pet tab: reads the pet window and works out each talent's value from your stats.
- New Hatch tab: body chances, Wow Factor per body, hatches needed for 75/90/99 %, Exclusive warning.
- The Hatch tab reads the in-game hatch window or Hatch Kiosk: both pets, their Wow badges and talent pools.
- New timers strip: Energy, Egg, Plants and Custom, with Windows notifications.
- The Energy timer reads the energy globe (with the game's own font digits) when nothing covers it, and asks otherwise.
- Game data is read from your own install on first start into `WizPal-data`.

**2.0** - Wiz Pal (formerly Pet Dance Pal)
- New panel beside the game: live arrows, run status, results counter, log with Details and Copy.
- Pauses when you click away from the game and carries on when you come back.
- Stops after 3 failed games in a row, and never clicks on a screen it doesn't recognise.
- Original art and app icon; settings carried over from 1.5.

### Earlier versions

**1.5.1**
- Pressing `q` stops instantly, even during waits, and no more keys or clicks are sent after it.
- Works if Wizard101 is minimised: it's restored and brought to the front before the run starts.
- The progress window sits beside the game so it never covers a button the tool clicks.
- Messages always appear on top; the run stops cleanly if the game is closed mid-run.
- Games and Lag-o-meter only accept digits, so `4,500` can't be misread as 4 ms. Bad tolerance values reset to 15.

**1.5**
- Settings are remembered between launches.
- `q` stops the run and returns to the panel instead of closing the app.
- Fixed a stray extra keypress at the end of rounds 3–6.
- The run stops with a message instead of hanging when no arrows are detected.

## Credits

Wiz Pal is built on the pet dance script [W101 PD Script](https://github.com/austinwebber/W101-PD-Script) by Austin Webber and Zachary King, which it used as its starting point. Thank you! Their MIT copyright notice is kept in [LICENSE](LICENSE).

## Third-party

Hatch odds and hatch counts are ported from wiz-hatch (MIT), Copyright (c) 2026 wiz-hatch contributors.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

## Building from source

Install [AutoIt v3](https://www.autoitscript.com/site/autoit/downloads/), then from the repository folder:

```
"C:\Program Files (x86)\AutoIt3\Aut2Exe\Aut2exe_x64.exe" /in WizPal.au3 /out WizPal.exe /icon assets\icon.ico /x64
```

The art in `assets/png` and `assets/icon.ico` is generated from the SVGs in `assets/` and committed. Only when you change the art, regenerate it with `python tools/render_art.py` (needs Python with Pillow and Microsoft Edge).

Tests: `powershell -File tests\run_tests.ps1` runs the unit tests; `tests\smoke_panel.au3` checks a built exe using its `--demo` mode.
