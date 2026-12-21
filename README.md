# Before the Fire

> **Angkor, 1177.** The dry season is longer than anyone remembers.  
> Water vanishes from the canals. A peace envoy smiles at court. A riverbank wall is cut thin behind a band of carved lotus—and a Cham fleet is coming up the Siem Reap River.

![Canal District and Rice Fields — Concept Art](art/concepts/place_canal_rice_fields.png)

**Before the Fire** is a three-quarter 3D narrative RPG built in **Godot 4.8**, set in the final weeks before the historical 1177 sack of the Khmer capital.

You follow **four ordinary young people**—an engineer, a dancer, a stone carver, and a fish seller's daughter. Each uncovers one piece of a betrayal from inside the capital. None of them can see the whole picture. **Only you do.**

The city always falls, as it did in history. Your choices decide **who survives the Night of Fire**, and **whether the truth survives with them**.

---

## Four Perspectives. One Betrayal.

| Rith (24) · Water Engineer | Bopha (17) · Temple Dancer | Kosal (19) · Stone Carver | Chenda (15) · River Scout |
| :---: | :---: | :---: | :---: |
| ![Rith](art/concepts/concept_rith.png) | ![Bopha](art/concepts/concept_bopha.png) | ![Kosal](art/concepts/concept_kosal.png) | ![Chenda](art/concepts/concept_chenda.png) |
| **Act 1 · Low Water** | **Act 2 · Dance for the Envoy** | **Act 3 · The Crack** | **Prologue & Act 5 · Ashes** |
| Balances canal gates, measures stolen water, and uncovers the falsified record. | Navigates court etiquette, reads faces, and overhears a secret pact at the banquet. | Carves an Angkor Wat gallery relief while discovering paid sabotage on the river embankment. | Knows the hidden routes under stilt houses and leads survivors through the ruins. |

---

## Why It Plays Differently

- **Water decides where you can go:** The water level you investigate physically reshapes the 3D map. Closing a gate drains its canal bed so Rith can climb down and walk across—at the cost of starving the fields or the moat. Half-open gates expose stepping-stone fords; a dry moat strands river canoes in the mud.
- **Tension without constant combat:** Rith, Bopha, and Kosal never fight. Their danger comes from suspicion, patrolling night lanterns, social standing, and a ticking dry-season calendar counting down to the new moon.
- **Choices echo across acts:** Sign Lord Virendra's false record or hide the ledger with a neighbour—what one character does determines who believes another, which escape routes open on the Night of Fire, and which of **four endings** you reach.
- **Grounded in 12th-century Angkor:** Inspired by the Bayon and Angkor Wat bas-reliefs, Khmer hydraulic engineering, and historical accounts—designed for English and **Khmer** localization from day one.

---

## Playable Right Now: Prologue through Act 5 (Grey-Box Complete)

All **six chapters** are implemented and merged on `feature/act0-act2`:

- **Prologue — Act 0 (*The Boy in the Reeds*, Chenda):** 3D river district, 22-beat silent-first tutorial with L1–L4 nudge ladder, carrying, replay skip card, hints toggle, and keyboard/gamepad prompt switching.
- **Act 1 (*Low Water*, Rith):** 10-day 3D canal district with morning water-gate puzzle (6→4 units/day drought), notched gauge posts, dry-canal wading/hidden culvert, night lantern stealth, investigation board (`Water Ledger`), side quests, and versioned JSON autosave.
- **Act 2 (*The Dance for the Envoy*, Bopha):** 8-day palace & temple grounds with court walk etiquette (running draws day guards), face reading (`F`/`X`), tone tags, banquet dance gaze mechanic, garden stealth, servants' doors, and pure Day 8 belief/ledger-search rules.
- **Act 3 (*The Crack*, Kosal):** 8-day work site & embankment with tap-and-listen stone reading (`thud` vs. `ring`), 6-slot visual relief wall (*Glory* vs. *People*), crew-assisted phase budget, night repair sequence, and wall-watch dismissal gate.
- **Act 4 (*The Night of Fire*, Rith / Bopha / Kosal):** Segment-based continuous night (`SegmentRunner`) across reused districts with timed water-gate puzzle, boat/breach choices, fire escape routes, evidence cards, and pure `act4_rules.gd` resolving every fate and `virendra_exposed`.
- **Act 5 (*Ashes*, Chenda):** 10-day survivors' camp (`survivors_camp.tscn`), one-decision-per-day camp panel (`Food`, `Water`, `Shelter`, `Trust` + surviving companion roles), under-house cutaway helper, zero-death capture rule, choice-based light combat, pure start/exposure/ending rules, and all **four endings** (*Ashes*, *Ember*, *Dawn*, *Two Rivers*) with epilogue & `"Years later"` card.
- **Validated & Tested:** `97` registered flags (`0` problems), `221` dialogue files (`0` problems), `33` automated Godot test scripts, and `4` playthrough bots.

---

## World Concept Gallery

| River District (Home Village) | Angkor Wat Worksite | Palace Banquet at Night | After the Fire (Act 5) |
| :---: | :---: | :---: | :---: |
| ![River District](art/concepts/place_river_district.png) | ![Angkor Wat Worksite](art/concepts/place_angkor_wat_worksite.png) | ![Palace Banquet](art/concepts/place_palace_banquet.png) | ![After the Fire](art/concepts/place_river_district_after_fire.png) |

*Images in `art/concepts/` and `art/ai/` are AI-generated visual references and play-test placeholders guiding final 3D production.*

---

## Live 3D Visual Benchmark (M10 Beauty Corner)

| Concept Art Target | Live Godot 4.8 Build (`beauty_corner.tscn`) |
| :---: | :---: |
| ![Concept Art](art/concepts/place_canal_rice_fields.png) | ![Live Godot 4.8 Beauty Corner](art/screenshots/m10_beauty_corner.png) |

*Sculpted 3D terrain heightfield (`terrain_splat.gdshader`), reflective olive-teal water shader, ACES + SSAO + golden-hour fog, telephoto `33°` camera, straddling timber sluice gate house, contrasting Voronoi cracked-clay vs. flooded green rice paddies, staggered Khmer stilt houses, village pond, buffalo, ox cart, and drop-in `.glb` character/building support (`data/models.json`). Press `C` inside `beauty_corner.tscn` to toggle between Gameplay Camera and Concept-Art Showcase Camera.*

---

## Project Roadmap

| Milestone | Scope | Status |
|---|---|---|
| **M1–M7** | Movement, dialogue runner, 5-phase day cycle, water puzzle, investigation board, story events, save/load & Act 1 ending | Done |
| **M9** | Full 3D port with turnable/zoomable telephoto camera, dry canals, waded fords, river canoes & Khmer text shaping | Done |
| **Visual & UX Pass** | 21 PBR texture sets, Khmer architecture & props, pleated character figures, action-cost badges & drop-in `.glb` asset loader | Done |
| **M10** | **Beauty Corner** — 24 m × 24 m sculpted-terrain vertical slice (`scenes/world/beauty_corner.tscn`), terrain splatmap shader & `test_m10_beauty_corner.tscn` (21 checks) | Done |
| **Acts 0, 2, 3** | Prologue (Chenda), Palace & Court Etiquette (Bopha), Work Site & Stone Reading (Kosal) with pure rules & bots | Done |
| **Acts 4 & 5** | Night of Fire segment runner (`act4_rules.gd`, `bot_act4.tscn`) and Ashes survivors' camp, camp panel, 4 endings & epilogue (`act5_*_rules.gd`) | Done (grey-box) |
| **M8 / Fire Check** | Play-test tuning, draft dialogue review, side-quest polish, export templates & final pre-release QA | Next |

---

## Quick Start

### Requirements
- **Godot 4.8 stable** (standard build, not .NET) — locked engine version.
- **Git LFS** — run `git lfs install` once before cloning so textures and art pull cleanly.
- **Python 3** *(optional)* — for data validation and PBR texture generation in `tools/`.

### Run the Game
Open the project folder in Godot 4.8 and press **F5**, or launch from PowerShell:

```powershell
& "<path-to-godot>\Godot_v4.8-stable_win64.exe" --path .
```

### Controls

| Action | Input |
|---|---|
| Walk (camera-relative) | `WASD`, Arrow keys, or Left Stick |
| Run (Act 2+ court etiquette) | Hold `Shift` or `B` |
| Read face (Act 2) | `F` or `X` |
| Rotate camera | `Q` / `R`, Right-mouse drag, or Right Stick |
| Zoom camera | Mouse wheel or Right Stick |
| Interact / Talk / Advance | `E` or `A` |
| Dialogue choices | `1`, `2`, `3`, arrows + Enter, or mouse |
| Journal (goals & tips) | `J` or `Y` |
| Pause / Close panel | `Esc` |

---

## Automated Tests & Validators

Every system and story branch is backed by headless tests (`33` test scripts and `4` bots):

```powershell
$godot = "<path-to-godot>\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path . --quit-after 8000 -s res://tests/test_m1_movement.gd
Get-ChildItem tests\*.tscn | ForEach-Object {
    & $godot --headless --path . --quit-after 8000 "res://tests/$($_.Name)"
    "$($_.Name): exit code $LASTEXITCODE"
}
```

Validate story flags and dialogue placement:

```powershell
python tools\check_flags.py     # verifies every flag is declared and valid
python tools\check_dialogue.py  # checks dialogue links, flags, and walkable spawns
```

*(Note: `test_m7_save_and_ending` intentionally prints one `Parse JSON failed` error while verifying damaged-save recovery.)*

---

## Architecture & Drop-In 3D Pipeline

```text
autoload/   Single-source-of-truth systems: GameState, StoryDirector, Water, Board, Journal, SaveSystem, Sfx, Controls, Carry, Tutorial
data/       Pure JSON story data: acts, dialogue (221 files), events, clues, journal, segments, tutorial, flags (97), characters, items, models, text maps
scenes/     3D worlds (river, canal, palace, work_site, survivors_camp, beauty_corner), characters, pure rule modules (act2-act5), runners & 2D UI
art/        PBR texture sets (art/textures/), drop-in .glb models (art/models/), concepts & placeholder portraits (Git LFS)
tests/      33 automated Godot test scripts
tools/      Flag/dialogue validators, 4 playthrough bots, PBR texture generator, and screenshot capture scenes
```

**Core engineering rules:**
- **The story lives in data; the code only runs it.** Every line, branch, clue, and event is JSON under `data/`.
- **Strict flag registry:** Every story flag is declared in `data/flags.json` with allowed types and ranges.
- **Zero-code 3D model upgrades:** Drop any rigged `.glb` character or building into `art/models/` (mapped in `data/models.json`—see `art/models/README.md`) and run Godot `--import`; the game auto-scales, grounds, animates, and highlights it automatically.
