# Pet tools (Pet, Hatch, timers): design

Status: approved by the owner on 2026-12-10; built on claude/pet-tools-3a25cd (energy-globe reading pending). Builds on Wiz Pal 2.0 ([2.0 design](2026-12-09-pet-dance-pal-2-design.md)). Evidence for every "read from the game" claim: [in-game data sources](../../research/2026-12-10-in-game-data-sources.md). Earlier idea ranking and the wiz-hatch deep dive: [tool ideas and hatch](../../research/2026-12-09-tool-ideas-and-hatch.md).

## Intent

The owner wants three player tools inside Wiz Pal: a **hatch calculator**, **energy, egg and garden timers**, and a **talent/stat planner**. The point is that they are **as easy as possible**: the tool reads what it needs from the game instead of making the player type it. Players are the owner first, then anyone downloading the owner's GitHub releases.

## Goals

1. **Pet tab**: when the player opens their pet window in game, the panel reads it by itself (name, species, level, XP, five stats, Wow Factor, learned talents) and shows each talent's value worked out from the stats, with a hint when training a stat a few points more would raise a talent's shown %.
2. **Hatch tab**: when the in-game hatch window or Hatch Kiosk window is open, the panel reads both pets and shows the chance of each body coming back, what Wow Factor the baby gets with each body, how many hatches give 75 / 94 / 99 % (or similar) chances for the partner's body, Exclusive warnings, both pets' talent pools as the game shows them, and an "I hatched it" button that starts an egg timer. Picking pets from a list of every pet in the game is the fallback.
3. **Timers strip** along the bottom of every tab: energy (read from the HUD globe), eggs, garden plants and custom timers, with Windows notifications from the tray icon when one is due.
4. Everything species-related (Wow Factor, Exclusive, hatch time, talent formulas, talent names, plant stage times, icons) comes from **the player's own Wizard101 install at run time**. Nothing of KingsIsle's is copied into the repo or the exe.
5. Unit-tested maths, in the existing style.

## Non-goals

- Talent inheritance odds when hatching (no verified formula exists; the game files don't have it).
- Odds of which talent a pet learns next while training (decided on KingsIsle's servers; not in the game files). Show the remaining slots by rarity with "commoner talents come up more often", never a %.
- Reading game memory, injecting anything, or sending keys/clicks for these tools. They only look at the screen and read files.
- Garden automation (tending, harvesting). Timers only.
- Non-English game installs beyond "use that language's `Locale` folder if present, else `en-US`" (see Builder's calls).
- Multiple game windows or characters.

## Anti-goals (failure even if it "works")

- **Showing a number that isn't verified or wasn't read correctly.** A read that doesn't agree with itself says "couldn't read X, check it" instead of guessing. No talent-inheritance or talent-learning %. Values derived from game data are labelled as such when there's doubt (plant timers are estimates; egg time see below).
- Anything that disturbs a dance run: taking focus from the game, slow screen reading in the middle of a run, or the dance tab's controls changing.
- Bundling KingsIsle artwork, data or the scraped pet list in the repo or exe.
- More than one exe or an installer. Still a single `WizPal.exe` (it may write a cache folder next to its settings and use PowerShell, which every Windows 10/11 PC has).
- Merge pain for the 2.0 branch: no edits to `src/Engine.au3`, `src/Screens.au3`, `src/Panel.au3`, `src/RunLogic.au3`, `src/Settings.au3` or the dance flow.

## Constraints

- AutoIt 3.3.18 x64, compiled with Aut2Exe, `GUIOnEventMode`. Panel stays **440×600 outer**, beside an 800×600 game at (0,0).
- The 2.0 panel (`src/Panel.au3`, still changing on `pet-dance-pal-2`) places and shows/hides its dance controls at fixed positions in about a dozen places. The new tabs must not move or re-show any of them.
- Windows PowerShell 5.1 is the only extra runtime: it has `System.IO.Compression.DeflateStream` (zlib), `Add-Type` (inline C#) and the WinRT bridge to `Windows.Media.Ocr`.
- Screen reads assume the game client is 800×600 and visible (same assumption as the dance engine). Window position comes from the existing game-window lookup.
- Panel style: teal `#0F3B3A`, marigold `#F5B83D`, sea glass `#7FD1C3` (only on teal), off-white `#F7FAF8`, muted `#4d6166`, border `#c9d6d2`; Segoe UI.
- MIT licence. wiz-hatch (MIT, "Copyright (c) 2026 wiz-hatch contributors") is credited where its test cases and formulas are ported.

## Approaches considered

1. **AutoIt panel + a PowerShell helper embedded in the exe (chosen).** AutoIt keeps all logic, maths and UI. A PowerShell script (`FileInstall`ed to the temp art folder) does the three jobs AutoIt can't do well: unpacking the game's archive (zlib + the `BINd` format, via inline C#), decoding `.dds` icons to PNG, and Windows OCR. It runs as a separate process, so the panel never freezes. Trade-off: PowerShell start-up costs about a second per call, so the game-data build is cached and OCR is batched.
2. **A small C# helper exe embedded in the main exe.** Faster start-up and easier WinRT OCR typing, but it needs a second build step and a second binary to sign/ship inside the first. Not worth it while PowerShell is fast enough.
3. **Read game memory (as wizwalker does).** Would give energy and pet data directly, but wizwalker's method patches code into the game, breaks on patches, and is GPL. Ruled out in the research.

The owner left the "how" to Claude; approach 1 is Claude's call.

## What the owner decided

- **Layout C**: three tabs, **Dance · Pet · Hatch**, and a **timers strip** along the bottom of every tab, with a "+" to add a timer. Approved from the browser mockup (`layout-c-v4`).
- **Automatic reading** of the pet window (and, by extension, the hatch/kiosk window) while idle, with a **"Read again"** button.
- **Game icons** in the app (stat icons, school badges, Wow Factor badges, energy globe, egg, hourglass, garden sprout, pet buttons for the tabs). Claude's call, agreed implicitly: load them from the player's install at run time rather than bundling them. The README says the tool is **not affiliated with or endorsed by KingsIsle Entertainment**.
- Hatch: baby's Wow Factor shown per body ("Rain Gnome body → Wow 9").
- Talents: show what can be shown truthfully (see Non-goals).

## The design

### Layout (fits the 2.0 panel without moving it)

```
┌ Wiz Pal 2.x ───────────────────────── – □ × ┐
│ [logo] [🐷 Dance][🐷 Pet][🥚 Hatch]   ● Game ready │  header (y 8..40): tabs replace the
│                                       [Snap game] │  "Wiz Pal" wordmark + version
│ ┌───────────────────────────────────────────────┐ │
│ │  Dance tab: the 2.0 controls, untouched       │ │  y 46 .. strip top
│ │  Pet / Hatch tab: a child window laid over    │ │
│ │  this whole area, hiding the dance controls   │ │
│ └───────────────────────────────────────────────┘ │
│ ⚡ Energy full 18:40  🥚 Egg 4 min  🌱 Pears Sat  (+)│  timers strip, bottom 28 px
└───────────────────────────────────────────────────┘
```

- The **tabs** take the header space where the 2.0 wordmark and version label are (those two labels are hidden; the title bar still says "Wiz Pal"). Logo stays at the left, game status and Snap button stay at the right.
- **Pet** and **Hatch** pages are **child windows** (`$WS_CHILD`) of `$g_hGUI`, placed over the dance area. Showing one hides nothing in the 2.0 panel and changes none of its control states; the dance controls just sit underneath. Switching to Dance hides the child windows.
- The **timers strip** is a child window across the bottom 28 px. To make room, the log control (`$g_idLog`, never repositioned by 2.0 code) is shortened once by 30 px at start-up.
- **Tabs are locked during a dance run** (the panel shows Dance; clicking the panel would take focus from the game and pause the run anyway). The strip keeps counting during a run but does no screen reading.
- Mockup reference: Pet and Hatch pages as in `layout-c-v4` (icons in tabs, Cassie's card on the starry portrait background with the Wow badge, five stat tiles with the game's stat icons and ★ for max, talent rows with school/type icons and values, hint line, Read again; Hatch with the two pet cards, the big % with a two-colour bar, hatch-count tiles, egg row with "I hatched it", Exclusive tip). The mockup isn't committed because it embeds the game's icons.

### Game data (built once, cached)

The helper's `build` command reads the install found via the game window's process path, falling back to `C:\ProgramData\KingsIsle Entertainment\Wizard101`, and writes a cache folder (next to `WizPal.ini`, e.g. `WizPal-data\`):

| Cache file | Contents | Source in the install |
|---|---|---|
| `pets.tsv` | display name, template file, Wow Factor, Exclusive, school, egg name, hatch time, species talent pool (names) | `Root.wad` `ObjectData/Pets/*.xml` + `Locale/<lang>/WizardPets.lang` |
| `talents.tsv` | display name, template name, effect name, stat 1, stat 2, stat 3, stat-3 modifier, bonus kind (damage / resist / accuracy / crit / heal / …), per-point amount, or "no formula" (may-cast and others) | `TalentData/*.xml`, `GameEffectData/PetTalentEffects.xml`, `Locale/<lang>/PetTalents.lang`, `PetDerbyTalents.lang` |
| `plants.tsv` | plant display name, stage name, time to next stage | `ObjectData/Housing/Gardening/Plants/*.xml` + locale |
| `levels.tsv` | pet level names and XP per level (from a pet template's level table) | same pet templates |
| `icons/*.png` | the icons listed in the mockup, decoded from `.dds` | `_Shared-WorldData.wad` `GUI/Art`, `GUI/Buttons`, `GUI/Icons`, `GUI/Schools`, `GUI/Backgrounds` |
| `stamp.txt` | size + modified time of each wad read, helper version | |

- Rebuilt when `stamp.txt` doesn't match the wads (i.e. after a game patch), in the background on start-up; the Pet and Hatch tabs say "Reading your game files…" until it's done (first build: a few seconds to a minute).
- Format knowledge (KIWAD container, `BINd` objects, property hash = `string_id(type) + djb2(name)`) is in the research doc; the helper looks properties up by hash, so it doesn't depend on field order.
- Data clean-up rules: drop Wow Factors outside 0–10; when one display name has several templates, prefer the one whose Wow Factor/Exclusive the game itself shows when read on screen, else the template whose file name contains the species name, else list them separately ("Piggle (2)").
- If anything fails (no install found, format changed), the tabs say so plainly and fall back to typing (Wow Factor boxes, stat boxes). Never a guessed value.

### Reading the screen

- **Detection** (idle only, about once a second, cheap): a few signature pixels per window, measured from captures, in a new `src/PetScreens.au3` (not `Screens.au3`): pet window (Talents page), hatch window (own pets), Hatch Kiosk window. A window counts as "open" after two consecutive matches; it's read once per opening (and again on "Read again").
- **Reading**: AutoIt captures the game client area to a PNG and starts the helper's `ocr` command with a list of named regions. The helper reads each region at 2×, 3× and 4× zoom (white background padding, as tested) and writes the text lines back. AutoIt keeps, per field, the **reading that most zoom levels agree on**; numbers with no majority are marked unread.
- **Names** (species, talents) are matched to the game's own name lists with a fuzzy match (edit distance, normalised for case, hyphens and OCR look-alikes such as Æ/G, LR/UR); a match must be clearly better than the next-best, else unread.
- **Wow badge**: the 10 badge images from the install are matched pixel-for-pixel at the badge position as a cross-check of the Wow Factor from game data. Disagreement → show the on-screen one and note the difference in the log.
- **Fields per window** (regions measured from captures):
  - Pet window: pet name, species, level name, XP `n/m`, each stat line (`MAX (231)` or `180/231`), happiness, Talents `x/y`, Derby `x/y`, talent rows (learned names, `???`).
  - Hatch / Kiosk window: for each side, pet name, species, Wow badge, five stats, Talents/Derby counts, the ten talent-slot rows (learned name or rarity word), kiosk cost if present.
- **Energy globe**: the HUD number (yellow digits on the green globe, around client 48,535) is read by **digit templates**, not OCR (OCR failed on it). Yellow-mask the region, split into digits by empty columns, compare each digit to stored masks. The 0–9 masks are collected from captures during the build (see Builder's calls) and stored as small 0/1 strings in code; an unknown glyph means "energy unread".
- Never reads during a dance run. Each read logs one line ("Read Colonel Cassie: Scaly Frillasaur, Epic, 5 stats, 5 talents" or "Couldn't read Intellect, please check").

### Pet tab

Shows the last read (remembered between runs, keyed by pet name), with "read 12:04 ✓".
- Card: pet name, species · level name, school badge, Wow badge, XP bar and "659 to Mega".
- Five stat tiles with the game's stat icons; ★ when at max; "180 / 231" when training.
- Talents (learned), each with its icon, short kind ("damage, all", "resist, Storm", "may cast"), the **shown value** (rounded half up, as the wiki says) and the exact value in small text. "may cast" and other talents without a stat formula show "no %".
- **Hint** (only when it applies): the smallest number of points in one stat (still below that stat's max) that raises a talent's shown value by 1 %. E.g. "Spell-Proof: 2 more Will would show 8 %". No hint when the needed stat is already at max or the gap exceeds 10 points.
- "???" rows for unlearned slots, with "learned at <next level>" when known.
- If a Hatch/Kiosk read of this same pet exists, a line "Still to learn: 2 Epic, 3 Ultra-Rare, 1 Uncommon; commoner ones come up more often." No %.
- One small line "This species starts with: Life-Giver, Life-Sniper, …" (from `pets.tsv`), labelled as the species' original talents, not this pet's.
- **Read again** button; hint text "Open your pet window in game and I'll read it."

### Hatch tab

- Two pet cards: left (yours, marigold) and right (partner, sea glass). Filled by the hatch/kiosk read; otherwise left defaults to the last Pet-tab read and both can be picked from a type-ahead list of every pet in `pets.tsv`. Each card: pet name if read, species, school badge, Wow badge, Exclusive flag.
- Big number + sentence: "**67%** Rain Gnome comes back", two-colour bar, and underneath "Rain Gnome body → Wow 9 · Frontier Dragon body → Wow 10".
- Maths (from wiz-hatch, credited): left body chance `(11 − WF_L) ÷ (22 − WF_L − WF_R)`; Exclusive on the right → left body 100 %; at-least-once in n hatches `1 − (1 − p)^n`; hatches for a target `ceil(log(1 − target) ÷ log(1 − p))`, computed from the unrounded p.
- "Hatching for <partner>'s body": three tiles for the hatches needed to reach 75 %, 90 % and 99 % (each tile shows the count and its real %), and the sentence "Half the time by hatch N, 9 in 10 by hatch M." Hidden when p is 0 or 100 %.
- Warnings only when they apply: Exclusive pet on the right ("an Exclusive pet only comes back from the LEFT"); Wow Factor unknown.
- Talent pools (if read): both pets' ten slots as compact rows (learned names; others as rarity), no inheritance odds.
- **Egg row**: "Egg takes N" and **I hatched it** → adds an egg timer. Which parent's hatch time applies isn't known: if both parents' `m_sHatchRate` are equal, use it; otherwise remind at the longer one and label it "up to N". Builder to confirm in game with the owner when possible and simplify.

### Timers strip

- Shows the next three timers by due time as chips (icon + label + time). Due within the hour → "4 min"; today → "18:40"; later → "Sat 09:00". A due timer turns marigold and stays until clicked. Clicking a chip offers "Remove" (and for energy "Read again").
- **"+"** opens a small menu: **Energy** (reads the globe now: "13 now; full at 18:40"), **Egg** (pick the pet, uses its hatch time), **Plants** (pick plant, then its current stage; uses that stage's time to next stage, labelled "about"), **Custom** (name + minutes).
- **Energy**: 1 point per `m_energyTick` seconds (600 = 10 min, from `Pets/AdvancedPetsConfig.xml`). Full time = now + (max − current) × tick. Max isn't on screen: the player types it once (remembered), and the tool also learns it (if two reads 20+ minutes apart show the same number, that number is the max). While idle and the globe is visible, it re-reads every few minutes and corrects the estimate; during a run it doesn't read. Notification "Energy full (85)".
- **Notifications**: AutoIt `TrayTip` (shown by Windows 10/11 as a toast), title "Wiz Pal", e.g. "Your Wraith egg is ready to collect." Works while the panel is minimised. Plus one log line.
- Timers are saved in `WizPal.ini` (own `[Timers]` section, written by the new code only). A timer that came due while the app was closed is shown as due at start-up ("Egg ready (finished while closed)").

### Code structure

New files only, plus the small shared edits listed below.

| File | What it holds | Tested by |
|---|---|---|
| `src/HatchLogic.au3` | body chances, Exclusive rule, at-least-once, hatches-for-target, rounding, the everyday sentences | `tests/test_hatchlogic.au3` (wiz-hatch cases: 7/7 → 50/50, 1 vs 10 → 91/9, Exclusive right → 100/0, p = 0.1 → 7/14/22 for 50/75/90 %; plus Rain Gnome 9 vs Frontier Dragon 10 → 67/33) |
| `src/TalentLogic.au3` | talent value from stats + formula row, shown rounding (half up), points-short hint within max | `tests/test_talentlogic.au3` (Pain-Bringer 2.9, Pain-Giver 5.8, Storm-Giver 5.8 for 231/237/224; hint cases incl. stat at max) |
| `src/TimerLogic.au3` | parse `16d0h0m` / `1260m` / `5s`, energy full time, max learning, chip ordering and time wording, due detection | `tests/test_timerlogic.au3` |
| `src/ReadLogic.au3` | zoom-level voting, stat/XP line parsing, fuzzy name matching, digit-mask matching for energy | `tests/test_readlogic.au3` (incl. the real OCR strings from the research: `SCALY FRILLASALR`, `PAIN-BRINCÆR`, `x (205)`, `01/112`) |
| `src/GameData.au3` | locate install, run/await the helper build, load the TSV cache, look-ups | `tests/test_gamedata.au3` with a small fixture cache in `tests/fixtures/` |
| `src/PetScreens.au3` | signature pixels and regions for pet / hatch / kiosk windows and the energy globe; capture to PNG | in-game capture session |
| `src/PetTools.au3` | the tabs, the Pet/Hatch child windows, the strip, the "+" menu, tray notifications, idle polling, ini `[Timers]` and remembered pets | `tests/smoke_panel.au3` extended (or a new smoke test) in `--demo` |
| `tools/WizPalHelper.ps1` | `build` (KIWAD + BINd + DDS → cache) and `ocr` commands; inline C# for parsing/decoding | a test script run by `run_tests.ps1` against a tiny hand-made `BINd`/KIWAD fixture; a real-install check that skips when the game isn't installed |

Shared-file edits (to note in the merge report):
- `WizPal.au3`: `#include "src\PetTools.au3"` and one `_PT_Init()` call after `_PD_BuildPanel()` (it registers its own Adlib for polling; the 2.0 main loop is untouched).
- `README.md`: Pet/Hatch/timers section, "not affiliated with or endorsed by KingsIsle Entertainment", a **Third-party** section crediting wiz-hatch (MIT notice), and a note that icons and pet data are read from the player's own install.
- `tests/run_tests.ps1`: run the helper's test script too (one block).
- Version/title (`2.1`) is left to whoever merges, since `$PD_TITLE` lives in `Panel.au3`.

## Builder's calls (decided by Claude, owner may override)

- Tabs in the header instead of a row under it (keeps every 2.0 control where it is). Strip takes 30 px from the log.
- Cache folder next to the ini, rebuilt on wad change; first build in the background.
- Energy digit masks: collected with a capture helper (extend `_TestingScripts/CaptureScreens.au3` style, in a new file) while the owner plays; until all ten are known, energy asks for the number. The mana globe uses the same yellow digits and can supply samples too, if sizes match.
- Kiosk/hatch window regions and signatures need one capture each with the owner (game windowed at 800×600). The owner's pasted kiosk screenshot shows the layout but isn't at client scale.
- Locale: use the `Locale` folder matching the game's language if it exists, else `en-US`.
- Talent kinds and wording ("damage, all", "resist, Storm") derived from the effect's bonus field and school.
- The helper never writes inside the game folder; it only opens files for reading.

## Build order, branch and captures (Claude's calls)

- **Staged on one branch** (`claude/pet-tools-3a25cd`, cut from `pet-dance-pal-2` at `b0cff2b`), each stage usable on its own: (1) hatch maths + Hatch tab with picked pets, using a hand-typed Wow Factor until (2) lands; (2) PowerShell helper + game-data cache + icons; (3) timers strip (egg, plant, custom; energy typed); (4) Pet tab reading; (5) hatch/kiosk reading; (6) energy globe reading. If time runs short, cut from the end.
- **No releases, pushes or merges** from this work. The merge into `pet-dance-pal-2`/`master` is done by the owner or the 2.0 session. The new code relies only on 2.0 names that exist on the latest `pet-dance-pal-2` (`$g_hGUI`, `$g_idTitle`, `$g_idVer`, `$g_idLog`, `$g_bRunning`, `$PD_INI`, `$PD_GAME_WINDOW`), and the final report lists them. The version/title bump to 2.1 stays with the merge.
- **Captures**: the owner's pet-window capture and HUD capture from the research session are kept outside the repo (they show other players' names) and used to measure regions. The hatch window, the Hatch Kiosk and energy digits 0–9 need short capture sessions with the owner, requested when stages 5 and 6 start; until then those reads stay off and the tabs work by picking and typing.
- **Energy rate**: 600 s per point from game data is the starting rate, labelled "about" until two globe reads at least 30 minutes apart confirm the rate the player actually gets (members may refill faster); the learned rate is then used and remembered.
- **Tray**: a normal minimise; notifications are tray pop-ups that appear whether the panel is minimised or not. No hide-to-tray (it would change 2.0 window behaviour).

## Open items to confirm during the build

- Which parent's hatch time an egg uses (see Hatch tab).
- Exact pet-window layout while a stat is training (`180/231`?) and when the Derby page is showing instead of Talents (should be detected and ignored).
- The `Pet_First_Generation` badge: if the pet window shows it for first-generation pets, the Pet tab can name that pet's hidden talents from the species list. Not promised until seen.
- Resist and other non-damage formulas: Spell-Proof (`PetTalentAllReduceDamage02`) decodes the same way: (Agility + Strength + ½·Power) × 0.016 % per point = 9.2 % for the owner's pet, the wiki's `(2·Str + 2·Agi + Power)/125`. Each effect also names a `m_statTableName` (e.g. `ReduceDamage_AllSchools`); the damage and resist values match the wiki without it, but check a few in-game tooltips before release in case some talents use it for caps.
