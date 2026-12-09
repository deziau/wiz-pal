# Wiz Pal

Helpers for Wizard101 (formerly Pet Dance Pal). Today it plays the **Pet Dance**: it reads the dance arrows on screen and plays them back for you, feeds your pet a snack after each game, and takes turns between the worlds you pick.

## Download

Get the latest `WizPal.exe` from the [Releases page](https://github.com/deziau/W101-PD-Script-Dezi/releases/latest). It's a single file: no installer.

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

**Advanced** shows Color Tolerance (default 15; raise it if arrows aren't being read). **Restore defaults** resets everything. In the log, **Details** adds the arrows read each round and **Copy** copies the log, handy when asking for help. Your choices are saved to `WizPal.ini` next to the exe; settings from Pet Dance Pal and W101 PD Script 1.5 are picked up automatically.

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

**2.0** - Wiz Pal (formerly Pet Dance Pal)
- New panel beside the game: live arrows, run status, results counter, log with Details and Copy.
- Pauses when you click away from the game and carries on when you come back.
- Stops after 3 failed games in a row, and never clicks on a screen it doesn't recognise.
- Original art and app icon; settings carried over from 1.5.

### Before Wiz Pal (W101 PD Script)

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

**1.4** and earlier: see the [original project](https://github.com/austinwebber/W101-PD-Script/releases).

## Credits

Wiz Pal started as [W101 PD Script](https://github.com/austinwebber/W101-PD-Script) by Austin Webber (originally by Zachary King). Thank you!

## Building from source

Install [AutoIt v3](https://www.autoitscript.com/site/autoit/downloads/), then from the repository folder:

```
"C:\Program Files (x86)\AutoIt3\Aut2Exe\Aut2exe_x64.exe" /in WizPal.au3 /out WizPal.exe /icon assets\icon.ico /x64
```

The art in `assets/png` and `assets/icon.ico` is generated from the SVGs in `assets/` and committed. Only when you change the art, regenerate it with `python tools/render_art.py` (needs Python with Pillow and Microsoft Edge).

Tests: `powershell -File tests\run_tests.ps1` runs the unit tests; `tests\smoke_panel.au3` checks a built exe using its `--demo` mode.
