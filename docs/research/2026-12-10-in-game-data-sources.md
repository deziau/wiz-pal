# What the three pet tools can read from the game, and how

Investigation on 2026-12-10 against the owner's live install (client `W.1.620.04`, revision `r815541.Wizard_1_620_0_Live`, `C:\ProgramData\KingsIsle Entertainment\Wizard101`). Everything here was read-only: files were opened for reading, the game window was screenshotted, and no keys or clicks were sent. Probe scripts are throwaway (session scratchpad), not part of the repo.

## Summary: the best source for each piece of information

| Information | Best source | Works today? | Main failure modes |
|---|---|---|---|
| Every pet species: name, **Wow Factor, Exclusive**, max stats, talent pool, XP per level, egg hatch time | **Game data files** (`Data\GameData\Root.wad` → `ObjectData/Pets/*.xml`, names in `Locale/en-US/WizardPets.lang`) | Yes, verified: all 1,489 pet templates have `m_wowFactor` and `m_exclusivePet` | Needs zlib (entries are compressed); format is KingsIsle's own and undocumented, but field names are hashed by name so moving fields doesn't break it; a renamed field would. Non-English installs use other `Locale/` folders. |
| The player's **own** pet's stats and talents | **Screen** (pet stats window), read by OCR at three zoom levels and voted | Yes: all five stats, XP and happiness right after voting; names need fuzzy matching against the game's own name lists | Window must be open, unobstructed and on the Talents tab; a digit with no majority vote must be flagged, not guessed. |
| Talent formulas (which stats, weights, % per point) | **Game data**: `GameEffectData/PetTalentEffects.xml` | Yes: Storm-Giver decodes to the wiki's `(2·Str + 2·Will + Power)/200` | Rounding isn't in the data (use wiki rule, check against tooltips). |
| **Energy** (current) | **Screen**: number on the green HUD globe, always visible | Partly: generic Windows OCR missed or misread it ("15" for 13) | Stylised yellow digits on a see-through globe. Recommend digit templates captured from the HUD instead of OCR. |
| Energy **regen rate** | Game data: `Pets/AdvancedPetsConfig.xml` → `m_energyTick = 600` (1 energy every 600 s = 10 min) | Yes | Members may regenerate faster (unverified; no member value found in this file). |
| Energy max | Screen only (no file found) | No | Player can type it once; it changes rarely. |
| Hatch timer | Game data: each species' `m_sHatchRate` (e.g. `5m`, `720m`, `1260m`) | Yes, durations verified | The start time still has to come from the player (one click "I just hatched X"); nothing on disk records it. |
| Garden plant stage times | Game data: every plant stage template has `m_nextStageRate` (e.g. Alligator Pear `16d0h0m`, its Adolescent stage `4d0h0m`) | Yes, durations verified | Start time must come from the player; gardening spells and needs change growth in game, so a timer is an estimate. |
| Zone changes, pet game start/end | `Bin\WizardClient.log` (live, 13 MB, ~110k lines this session) | Yes | Debug log, not a feature: KI can change or silence it any patch. No numbers (energy, stats, XP) appear in it. |
| Friends' pets | `CharacterRegistry\<id>.pet` | Yes, but **not useful** (see below) | Only friends-list characters, not the player's own. |

**Recommendation:** read species data (Wow Factor, Exclusive, stats caps, hatch and plant times) from the game files; read the player's own numbers (pet stats, energy) from the screen, with typing as the fallback. Don't read game memory.

## 1. Game data files (`Root.wad`): the big win

`Root.wad` (303 MB, 180,713 entries) uses the long-known KIWAD layout: `KIWAD`, version, file count, a flags byte (version ≥ 2), then per entry offset, size, compressed size, compressed flag, CRC, name. All 1,490 `ObjectData/Pets/` entries are zlib-compressed inside the archive; the decompressed files start `BINd`.

**The `BINd` format** (worked out here by testing, clean-room; no GPL code read):
- `BINd`, a u32 of flags (`0x07` or `0x0F`; bit `0x08` means the rest is zlib), then the root object.
- Object: u32 type hash, u32 size in bits (counting itself), then properties until the size runs out.
- Property: u32 size in bits (counting itself), u32 property hash, value. Every property starts on a byte boundary in the files checked, so a reader can search for a property's 4-byte hash and read the value after it (this found `m_wowFactor` in all 1,489 templates by plain byte search).
- Strings and list counts use a compact length prefix: if the low bit is 0 the length is the byte shifted right by 1.
- **Property hash = `string_id(type name)` + `djb2(property name)`** (mod 2³²). Verified: `std::string` + `m_behaviorName` = `0xBA9B842C`, the hash found in the files. Field names and type names come from strings in the client exe, so 60,099 names were tried and every pet field resolved.
- `string_id(s)`: for each byte at index i, `v = byte − 32`, `shift = 5i mod 32`, `state ^= v << shift`, and if shift > 24 also `state ^= v >> (32 − shift)`; result is the absolute value as a signed int. Stat names are stored as `string_id("Strength")` etc. (verified for all five).
- `djb2`: `h = 5381; h = h·33 + byte`, result `& 0x7FFFFFFF`.

**What a pet template holds** (`PetItemBehavior` behaviour inside `AP_BabyOrca-001.xml`, decoded):
`m_wowFactor = 4`, `m_exclusivePet`, `m_eggName`, `m_sHatchRate = "5m"`, max stats as a list of {`m_name` "Will"/"Agility"/"Intellect"/"Power"/"Strength", `m_value`} (240/230/220/220/240), starting stats (all 1), `m_talents` and `m_derbyTalents` (talent pool names such as `Talent-Damage-Death03`), and a per-level table with `m_requiredXP` 125 / 250 / 525 / 1050 …. Display name is `m_displayName = "WizardPets_00000187"`, looked up in `Locale/en-US/WizardPets.lang` (UTF-16 text: key line, blank line, value line).

**Validated against wiz-hatch's 1,410-pet list:** the templates give 1,415 distinct pet names. Of the 1,292 names found in both, Wow Factor matches for 1,289 (Fearless Lion Cubs 9 vs game 7, Necroninja 8 vs 9, Swinobi 8 vs 6 differ: the list was scraped from a website and may be out of date) and Exclusive matches for 1,291. 144 templates are Exclusive. Some names have more than one template with different Wow Factors (e.g. "Piggle" 1 and an `AP_BabyOrca-001` template also named Piggle with 4), and one template has a nonsense Wow Factor of 1892, so the table needs a rule for duplicates (prefer the template whose file name matches the species, flag the rest) and must drop values outside 0–10.

The talent chain works end to end: talent name (`Locale/en-US/PetTalents.lang`) → `TalentData/Talent-Damage-All01.xml` (`m_effectName = PetTalentAllDamage01`) → formula. Pain-Bringer = (Str + Will + ½·Power) × 0.005 % per point = 2.9 % for the owner's pet; Pain-Giver (`…AllDamage02`) = 5.8 %, matching the wiki's `(2·Str + 2·Will + Power)/200`. Derby talents use `PetDerbyTalents.lang` (same key numbers, different file, so the lookup must pick the file by the key's prefix).

Hatch time spread across all pets: `5m` (1,149), `1260m` (111), `5s` (55), `0s` (39), `1080m` (38), `720m` (26), `540m` (21), `900m` (15), others rare.

**Why this matters:** the hatch calculator can offer every pet by name with its true Wow Factor and Exclusive flag, read from the player's own install at run time. No scraped pet list is needed, so the unlicensed petbodyw101 data problem goes away. Nothing from KingsIsle is bundled in the exe; the tool reads the player's files on their PC, the way the game does.

**Talent formulas are in the game data too.** `GameEffectData/PetTalentEffects.xml` lists every talent effect with `m_primaryStat1`, `m_primaryStat2`, `m_secondaryStat`, `m_secondaryModifier` and the bonus per point. `PetTalentStormDamage02` (Storm-Giver): Strength + Will + 0.5 × Power, `m_damageBonusPercent = 0.0001` per point, i.e. `(2·Str + 2·Will + Power) / 200` %, exactly the wiki's Giver formula. Talent templates are in `TalentData/Talent-*.xml` (e.g. `Talent-Damage-All01`), names in `Locale/en-US/PetTalents.lang`. So the planner can take formulas for every talent from the player's own install instead of a hand-written, partly verified table. Rounding still has to come from the wiki (normal rounding, x.5 up) and be checked against the in-game tooltip.

Check with the owner's pet (Str 231, Will 237, Pow 224): Storm-Giver = (231 + 237 + 112) × 0.01 = 5.8 %, shown as 6 %.

**Getting at it from AutoIt:** AutoIt has no zlib. Windows PowerShell 5.1 (on every Windows 10/11 PC) has `System.IO.Compression.DeflateStream`, which inflates zlib data after skipping its 2-byte header. A small embedded PowerShell script can build a pet table (name, Wow Factor, Exclusive, max stats, hatch time) into a cache file, rebuilt only when `Root.wad`'s timestamp changes. Pure AutoIt then reads the cache.

**Failure modes:** a non-English install (pick the `Locale` folder from the game's language setting, fall back to `en-US`); a future change to the hashing or container format (has been stable for many years; the reader should report "couldn't read pet data" and fall back to typed Wow Factors, never guess); templates for pets that aren't hatchable (test pets, `0s` hatch rates) need filtering by name or flags.

## 2. Local files the client writes

- `Bin\WizardClient.log` is written live. Useful lines: zone transfers (`MSG_ZoneTransferRequest - Request to transfer to 'ThePhantomZoneWorld/PetGameDance'`), `PetGameClientLo InitializeGame` when a pet game starts, `PetGameRewards.gui` when the results screen loads, `TogglePetStats` when the pet stats window opens. No energy, stats, XP, hatch or garden numbers. Could later confirm "a pet game just started" for the energy timer, but it's a debug log and may change any patch.
- `Data\GameData\CharacterRegistry\` holds `<id>.pet/.stats/.equip/.char` files (same `BINd` format, zlib) plus one `<id>.xml`. Decoded, a `.pet` file is a pet's live state: `m_level`, `m_XP`, current and max stats, `m_talentRatings` (pool shown as rarity until learned, e.g. `TalentRankEpic`, `Talent-Damage-Death03`), `m_happiness`/`m_maximumHappiness`, `m_hatchedTimeSecs`. **But the three ids match the `m_friendList` entries in the XML, not the logged-in character (`…465`), so these are friends-list caches.** The player's own pet is not written to disk. Not used, and friends' data shouldn't be read by the tool.
- `Bin\preferences.xml`, `config.xml`: settings only.

## 3. The screen

Screenshot of the client area (game was at 8,31, 800×600) with `Graphics.CopyFromScreen`, then Windows OCR (`Windows.Media.Ocr` through PowerShell's WinRT bridge, no install needed):
- Health `3249` (large white digits): read correctly.
- Mana `471`: read as `4i1`, then correctly once the crop was masked to yellow pixels and padded.
- Energy `13` (small yellow digits on the green globe at about 48,535): blank, or `15`, depending on scale. **Generic OCR is not reliable for the energy globe.** Recommended instead: digit templates. The HUD font and position are fixed at 800×600, so capturing each digit 0–9 once and matching masks pixel-for-pixel (the same idea as `src/Screens.au3`, but in a new file) is exact and fast.
- **Pet stats window** (owner opened it, 2026-12-10; pet "Colonel Cassie", Scaly Frillasaur, Epic): shows pet name, species, level name, XP `1466/2125`, each stat as `MAX (231)` (or current/max while training), happiness `101/1128`, talents (`Pain-Bringer`, `Spell-Proof`, `Fairy Friend`, `Unicorn`, `???`, `Storm-Giver`), Talents `5/6`, Derby `4/5`, and a DNA badge `28 (68)` (matches the `m_activeRating`/`m_overallRating` fields seen in the pet state format: a rating, **not Wow Factor**). **Wow Factor is not shown** on this page.
  - OCR results (Windows OCR, crops at 2×/3×/4×): species `SCALY FRILLASALR`, talents `PAIN-BRINCÆR`, `SPELL-PROOF .1`, `STORM-GMR`, name `cm0kL CASSIE`. Close enough to fuzzy-match against the names from the game files, but not usable raw.
  - Numbers: each zoom level alone misses or garbles some (`x 31`, `20`, blank), but **taking the most common reading of the three zoom levels gave every stat right** (231 / 205 / 231 / 237 / 224), XP `1466/2125` and happiness `101/1128`.
  - The per-pet max stats are **not** the species' (template Will 225 / Agility 240 / Intellect 190 / Power 200; this pet 237 / 231 / 205 / 224), so they must be read from this window.
  - Failure modes: window not open, covered or scrolled (derby tab instead of talents); a stat line mid-training showing `180/231`; OCR misses on a digit (a vote with no majority must say "couldn't read, please check" rather than guess).
- Garden plant tooltips need the mouse to hover over a plant, which is input to the game: not used without the owner's OK, and not needed given the stage times in the data files.

## 4. Game memory

wizwalker (GPL-3.0, last pushed January 2025) reads memory with a process handle, but to find the player objects it **pattern-scans the client, allocates memory inside the game and patches its code with jump hooks** (`wizwalker/memory/hooks.py`: `allocate`, `write_bytes(self.jump_address, self.jump_bytecode)`, e.g. `PlayerHook` pattern `F2 0F 10 40 58 F2`). Deimos is built on it. Consequences:
- It is code injection, not a read: the most detectable and riskiest kind of access.
- The byte patterns break when a patch recompiles the client; the projects have needed pattern updates after patches.
- GPL-3.0, so none of it can go into the MIT exe; a clean-room reimplementation would be a large separate project.

Everything the three tools need is available from the data files and the screen, so **memory reading isn't recommended**.
