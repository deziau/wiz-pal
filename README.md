W101 PD Script

![W101 PD Script](https://i.imgur.com/sEnwMp0.png)

Video Demo:
[![Demo](https://img.youtube.com/vi/dE4vvuA5ByY/maxresdefault.jpg)](https://youtu.be/dE4vvuA5ByY)

## Download

Get the latest `PetDanceScript.exe` from the [Releases page](https://github.com/deziau/W101-PD-Script-Dezi/releases/latest).

## Instructions (non-Steam version)

 1. Open the game and login.
 2. Set your in-game settings to match as described below:

    Resolution: 800x600  
    UI Size: HUGE  
    Texture Detail: HIGH  
    Hardware Cursor: ON  
    Brightness: MAX  
    Particles: MAX  
    Shadows: ON  
    Classic Mode: ON

 3. Go to the Pet Dance game, wait on the spiral located on the ground in front of the game, and make sure menu is closed.
 4. Run `PetDanceScript.exe`.
 5. Pick the locations and snacks, enter the amount of games, and set the Lag-o-meter (milliseconds to wait for loading after each game; raise it on a slow PC or connection).
 6. Press **Start**. Press **q** at any time to stop the run and return to the panel.
 7. If it fails a few times in a row, raise Color Tolerance through the panel (15 is the default; you can type a custom value).

Your choices are saved to `PetDanceScript.ini` next to the exe, so they are already filled in next time.

## Troubleshooting

- **"Wizard101 is not running"**: open and log in to the game before pressing Start.
- **"No dance moves seen for 15 seconds"**: the script couldn't see the arrows. Check the game settings above match exactly, that no menu is open, then try a higher Color Tolerance.

## Changelog

**1.5.1**
- Pressing `q` now stops instantly, even during waits, and no more keys or clicks are sent after it.
- Works if Wizard101 is minimised: it's restored and brought to the front before the run starts.
- The progress window sits beside the game (or below it on small screens) so it never covers a button the tool clicks.
- Messages now always appear on top, and the run stops cleanly if the game is closed mid-run.
- Games and Lag-o-meter only accept digits, so `4,500` can't be misread as 4 ms. Bad tolerance values reset to 15.

**1.5**
- Settings are remembered between launches.
- `q` stops the run and returns to the panel instead of closing the app, and only works while a run is going.
- Fixed a stray extra keypress at the end of rounds 3–6.
- The run stops with a message instead of hanging when no arrows are detected.
- A message is shown instead of a crash when the game isn't running.

**1.4** and earlier: see the [original project](https://github.com/austinwebber/W101-PD-Script/releases).

## Building from source

Install [AutoIt v3](https://www.autoitscript.com/site/autoit/downloads/), then:

```
Aut2exe_x64.exe /in PetDanceScript.au3 /out PetDanceScript.exe /icon W101.ico /x64
```
