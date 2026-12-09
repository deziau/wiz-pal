# Tool ideas and the hatch calculator: merged research

Merged from three independent research passes on 2026-12-09: a Claude agent that cloned and read wiz-hatch's code, Codex (with live web search) and Antigravity (web search, no page fetch). Per the owner, KingsIsle's rules were not used to filter or rank; every tool ships with a use-at-your-own-risk notice.

## Ranked: what to build (merged top 10)

Ranked by value to players ÷ (build effort + patch maintenance), with a bonus for fitting Pet Dance Pal's existing engine and panel.

| # | Tool | What it does | How it works | Effort | Ranked by |
|---|---|---|---|---|---|
| 1 | **Hatch calculator** | Odds of which body comes back, hatches needed for 50/90%, Exclusive warnings | Pure maths (below), no game access | S | Codex #1, Antigravity #1, Claude agent |
| 2 | **Timers: energy, hatch, garden** | Tray reminders when energy refills, a hatch is ready, plants change stage | Pure calculation + Windows notifications; optional read of the energy orb | S | Codex #2, Antigravity #2, earlier research #1 |
| 3 | **Pet training budget** | Next to Games: energy for this run, games to the next pet level, wins toward the 25-win skip, snacks used | Calculation from the tool's own counts + level tables | S | Codex #4, Claude agent |
| 4 | **More pet training** | Skip-and-feed loop for mastered games; other Pavilion games later | Same pixel + input engine as the dance | S–M | Codex #5, Antigravity #1 |
| 5 | **Talent/stat planner** | Talent values from stats, with "1–3 points short of the next %" warnings | Pure maths; formulas partly verified (see caveats) | S–M | Codex #7, Antigravity #1 |
| 6 | **Dialogue skipper + anti-AFK** | Skips repeated dungeon dialogue, keeps you from idle kicks | Pixel check for the dialogue box + key presses | S | Antigravity #3 |
| 7 | **Potion refiller** | Plays Potion Motion to refill potions between runs | Pixel/template board reading + clicks (match-3 solver) | M | Codex #6, Antigravity |
| 8 | **Garden helper** | Tend needs, harvest and replant on a timer | Fixed key/click sequences + screen checks | S–M | Antigravity #4, Codex (M) |
| 9 | **Combat damage calculator** | "Is this enough to kill?" with blades, traps, auras, crit, pierce, resist | Pure calculation | S–M | Antigravity #7, Codex #10 |
| 10 | **Boss cheat overlay** | Shows a boss's cheats and stats on screen | OCR of the boss name + a bundled cheat database | M | Antigravity #8, earlier research #3 |

Just outside the top 10: multi-box input sync (Antigravity #5), realm-hopping reagent gathering (Antigravity #6), crafting shopping list (Codex #8), run/drop ledger (Codex #9), fishing bot (Antigravity #9), farming/re-entry loop (Antigravity #10), Bazaar sniper/bulk seller (high maintenance), auto-quester/teleport/speedhack (needs game-memory access, breaks every patch).

### Where the sources disagree

- **Game log files:** Antigravity says the game writes no useful local logs. Earlier research found two working MIT projects (WizRust101-RPC, Corvin101) that read zone data from logs, and Codex lists Wizard101-RPC (MIT) reading health/zone. **Logs exist but are limited**; don't build anything that assumes combat or loot events in them.
- **Is Wow Factor shown in game?** Codex says the 2026 update ("Ahmarra" update notes) shows Wow Factor and Exclusive status; the Claude agent says it isn't shown. **Unverified.** If it is shown, players can type it in and no pet database is needed.
- **Talent formulas:** Antigravity gives a different Dealer formula from wiz-hatch's. Only Pain-Giver `(2×Str + 2×Will + Power) ÷ 200` and Mighty's +65 are confirmed by the wiki. Rounding: the wiki says normal rounding (x.5 up); wiz-hatch rounds half to even. Use normal rounding.
- **Energy regeneration:** Antigravity says 1 per 10 min (free) / 7.5 min (member); not confirmed.

### Building on other code

- **Can't fold in:** wizwalker, Deimos, wizSDK, wizsprinter and WizWikiAPI are GPL-3.0. Their code can't go into the MIT exe.
- **Usable (MIT):** wiz-hatch (formulas), wizwad (offline game-data extraction), Wizard101-RPC / Corvin101 (log reading), Ambrose (trivia).
- **Unlicensed (ideas only):** wizard101-companion, SpiralOverlay, the AutoIt Couch Potato farmer. No code reuse without the author's permission.

## The hatch calculator in detail

Source: wiz-hatch at commit 298b953, `src/wiz_hatch/cogs/w101_hatch.py`, MIT, "Copyright (c) 2026 wiz-hatch contributors".

**The maths** (matches two independent community calculators):
- Chance the left pet's body comes back: `(11 − WF_left) ÷ (22 − WF_left − WF_right)`, and the right pet's is the rest. Wow Factor is 0–10; lower means it comes back more often.
- If the right pet is **Exclusive**, the left body comes back 100% of the time.
- Chance of at least one success in n hatches: `1 − (1 − p)^n`. Hatches needed for a target chance: `ceil(log(1 − target) ÷ log(1 − p))`.
- wiz-hatch has **no talent-inheritance maths**: nobody has a verified formula, so the panel must not show talent-pool odds.
- wiz-hatch bugs not to copy: it uses the rounded percentage for the multi-hatch counts, and its two commands disagree about Exclusive pets.

**Pet data:** wiz-hatch's 1,410-pet list was scraped from petbodyw101.vercel.app, which states no author or licence. **Don't bundle it without permission.** Start with typed-in Wow Factors and remembered pets.

**How it fits Pet Dance Pal:** a `Dance | Hatch` toggle at the top of the same 440×600 window. Hatch is locked during a dance run, because typing would pull focus from the game.

```
 [hat] Pet Dance Pal                  ● Game ready, 800×600
 [  Dance  ][  Hatch  ]
 Your pet (left)              Partner pet (right)
 [Storm Lord          v]      [Hyena               v]
 Wow [ 7 ]  □ Exclusive       Wow [ 9 ]  □ Exclusive
┌──────────────────────────────────────────────────────┐ teal
│  67%  Storm Lord comes back                          │
│  ██████████████████████████████████░░░░░░░░░░░░░░░░  │ marigold | sea glass
│  Hyena's body: 1 hatch in 3 (33%)                    │
└──────────────────────────────────────────────────────┘
 Hatching for the partner's body
   3 hatches 70%   6 hatches 91%   10 hatches 98%
   Half the time by hatch 2, 9 in 10 by hatch 6.
 Tip: an Exclusive pet only comes back from the LEFT.
 [ Remember these pets ]                 Credits · Wow?
```

**Making the info easy to take in:**
1. One big number and one plain sentence ("67% Storm Lord comes back") before anything else.
2. A two-colour bar split between the two pets.
3. Multi-hatch odds as everyday phrases ("9 in 10 by hatch 6"), not formulas.
4. Warnings only when they apply (Exclusive on the right; Wow Factor missing).
5. Remembered pets, so a repeat pairing needs no typing.
6. Never show a number that isn't verified (no talent-pool odds).

**Implementing it:** a new `src/HatchLogic.au3` of pure, unit-tested functions, the same pattern as RunLogic:
- `_PD_HatchChances($iWfL, $iWfR, $bRightExcl)`
- `_PD_HatchAtLeastOnce($p, $n)`
- `_PD_HatchesFor($p, $target)`
- `_PD_RoundPct($f)`

Tests are ported from wiz-hatch's own: 7/7 gives 50/50, 1 vs 10 gives 91/9, Exclusive on the right gives 100/0, and p=0.1 targets 50/75/90% give 7/14/22 hatches. Credit goes in a header comment, a README "Third-party" section, and a Credits link that prints the MIT notice into the log.

**Other at-a-glance facts for the Dance view** (from the same research):
- energy for this run, e.g. "10 games × 6 = 60 energy" (cost per game by pet level 2–14; sources disagree on the middle levels)
- games to the next pet level (XP thresholds 0, 125, 375, 900, 1,950, 4,075, 6,325)
- wins toward the 25-win skip (per-game vs per-level unconfirmed)
- snacks used per slot this run
