# Before the Fire

![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white)
![Chapters](https://img.shields.io/badge/chapters-prologue%20%2B%205%20acts-b5651d)
![Flags](https://img.shields.io/badge/story%20flags-97-8a6d3b)
![Dialogue](https://img.shields.io/badge/dialogue%20files-221-8a6d3b)
![Tests](https://img.shields.io/badge/automated%20checks-1900%2B-2e7d32)
![Bots](https://img.shields.io/badge/playthrough%20bots-4-2e7d32)

> **Angkor, 1177.** The dry season is longer than anyone remembers.  
> Water vanishes from the canals. A peace envoy smiles at court. A riverbank wall is cut thin behind a band of carved lotus, and a Cham fleet is coming up the Siem Reap River.

![Canal District and Rice Fields — Concept Art](art/concepts/place_canal_rice_fields.png)

**Before the Fire** is a three-quarter 3D narrative RPG built in **Godot 4.8**, set in the final weeks before the historical 1177 sack of the Khmer capital.

You follow **four ordinary young people**: an engineer, a dancer, a stone carver, and a fish seller's daughter. Each uncovers one piece of a betrayal from inside the capital. None of them can see the whole picture. **Only you do.**

The city always falls, as it did in history. Your choices decide **who survives the Night of Fire**, and **whether the truth survives with them**.

---

## Four Perspectives. One Betrayal.

| Rith (24) · Water Engineer | Bopha (17) · Temple Dancer | Kosal (19) · Stone Carver | Chenda (15) · River Scout |
| :---: | :---: | :---: | :---: |
| ![Rith](art/concepts/concept_rith.png) | ![Bopha](art/concepts/concept_bopha.png) | ![Kosal](art/concepts/concept_kosal.png) | ![Chenda](art/concepts/concept_chenda.png) |
| **Act 1 · Low Water** | **Act 2 · Dance for the Envoy** | **Act 3 · The Crack** | **Prologue & Act 5 · Ashes** |
| Balances canal gates, measures stolen water, and uncovers the falsified record. | Navigates court etiquette, reads faces, and overhears a secret pact at the banquet. | Carves an Angkor Wat gallery relief while discovering paid sabotage on the river embankment. | Knows the hidden routes under stilt houses and leads survivors through the ruins. |

**Act 4, *The Night of Fire*, belongs to all of them:** one night, three playable characters, and a fourth for the last minute.

---

## Why It Plays Differently

- **Water decides where you can go.** The water level you investigate physically reshapes the 3D map. Closing a gate drains its canal bed so Rith can climb down and walk across, at the cost of starving the fields or the moat. Half-open gates expose stepping-stone fords; a dry moat strands river canoes in the mud.
- **Tension without constant combat.** Rith, Bopha, and Kosal never fight. Their danger comes from suspicion, patrolling night lanterns, social standing, and a ticking dry-season calendar counting down to the new moon.
- **Choices echo across acts.** Sign Lord Virendra's false record or hide the ledger with a neighbour; what one character does decides who believes another, which escape routes open on the Night of Fire, and which of **four endings** you reach.
- **Every death has a reason.** Nobody dies by chance. Each fate on the night follows from a choice you can name, and the game shows you why in Act 5.
- **Grounded in 12th-century Angkor.** Inspired by the Bayon and Angkor Wat bas-reliefs, Khmer hydraulic engineering, and historical accounts, with English and **Khmer** localization planned from day one.

---

## The Cast Grew From One Act to Five

At M8 you met Rith's circle: Ta Som, Pheap, the gate crew and Lord Virendra's clerk. Each new act brought its own people, and the people you meet in one act come back, changed by what you did, on the Night of Fire.

| Act | New faces | Why they matter |
| :--- | :--- | :--- |
| **Prologue** | **Chenda**, **Mae Srey** (their mother, the fish seller), **Yay Mom**, **Indra** (a young Cham scout), **Captain Khim** | A girl helps a wounded boy in the reeds. That one kindness comes back at the head of the Cham fleet. |
| **Act 1** | **Ta Som** (the retired engineer), **Sambath** (the gate crew), **Pheap** (the first farmer to run dry), **Dara** (Virendra's frightened clerk), **Steward Heng**, **Lord Virendra** | The people who can close a gate in the dark, or who can be turned into witnesses. |
| **Act 2** | **Minister Sankara**, **Lady Kanha**, **Leakena** (the rival dancer), **Sreypov**, **Neary** (who knows the servants' paths), **Steward Ouk**, **Jayasena** (the Cham envoy), the embassy cook | A court where every kindness is a possible ally and every glance is watched. Neary's paths and Kanha's word decide who reaches the minister. |
| **Act 3** | **Master Thon** (bribed, and desperate), **Mok** (the workers' voice), **Vichet** (Thon's sick son), **Overseer Prak**, the healer, Virendra's men | A teacher who weakened the wall for his son's medicine. How Kosal treats him decides whether Thon dies for him or is arrested. |
| **Act 4** | The same people, at their worst hour | Khim holds the gate or dies at it; Sankara lives or burns with the ledger; Ta Som closes the channels behind the refugees; Virendra watches from his untouched door. |
| **Act 5** | The survivors who reached the camp | Companions with roles in the camp panel, chosen by who you saved. |

The lead characters have **concept art** and four have **placeholder portraits** (Rith, Ta Som, Pheap, Lord Virendra); final art comes from the artist. Every supporting character is already scripted and data-driven, with its own flags (`mae_srey_alive`, `thon_alive`, `ta_som_alive`, `sankara_alive`, `khim_alive`, `dara_alive` and more) that Act 5 reads.

---

## What's New Since the M8 Play-Test Build

The **M8 play-test zip** (`BeforeTheFire_M8_playtest.zip`) was a one-act slice: Act 1, one map, the canal district. This branch is the whole story.

| | **M8 play-test build** | **Now** |
| :--- | :---: | :---: |
| Playable chapters | Act 1 | **Prologue + Acts 1 to 5** (grey-box complete) |
| Maps | 1 (canal district) | **5** (river district, canal district, palace & temple, work site & embankment, survivors' camp) |
| Playable characters | Rith | **Rith, Bopha, Kosal, Chenda** |
| Dialogue files | 26 | **221** |
| Story flags | 71 | **97** |
| Test scripts | 12 | **33** |
| Playthrough bots | 1 | **4** |
| Endings | Act 1's end screen | **4** (*Ashes*, *Ember*, *Dawn*, *Two Rivers*) |

```mermaid
flowchart LR
    M8["M8 play-test<br/>Act 1 only"] --> R["Act runner refactor<br/>any act, one engine"]
    R --> A0["Act 0 · Prologue<br/>Chenda"]
    A0 --> A2["Act 2 · The Dance<br/>Bopha"]
    A2 --> A3["Act 3 · The Crack<br/>Kosal"]
    A3 --> A4["Act 4 · Night of Fire<br/>all four"]
    A4 --> A5["Act 5 · Ashes<br/>Chenda"]
    A5 --> E(("4 endings"))
```

### What each step added

- **The act runner refactor.** The Act 1 scene used to hold the whole engine. Now one **act runner** plays any act from data (`data/acts.json`, events, clues, journal), and a shared **district base** gives every map zones, sealed doors with timber gates, zone triggers, teleports and people that appear by story state. This is why four new acts were possible without four new engines.
- **Act 0, the prologue.** A silent-first tutorial in the river district: 22 beats, a nudge ladder, carrying, and a skip card for replays.
- **Act 2, Bopha.** Court etiquette (running draws guards), **face reading**, tone tags, the banquet dance, garden stealth, servants' doors, and a Day 8 decision decided by a pure rule file.
- **Act 3, Kosal.** **Tap-and-listen stone reading** (a dull *thud* or a hollow *ring*), a six-slot relief wall that shows *Glory* against *People*, a phase budget that only the crew's help can balance, and the night's repair.
- **Act 4, the Night of Fire.** Described below.
- **Act 5, Ashes.** A survivors' camp with a one-decision-per-day panel (food, water, shelter, trust), the under-house cutaway, a capture rule with no deaths, choice-based light combat, and the four endings with an epilogue.

---

## Spotlight: The Night of Fire

One night, no days. The game switches between characters in **five segments**, and everything the player did in Acts 1 to 3 decides where each of them stands.

```mermaid
flowchart TD
    S1["1 · Dusk, the quiet<br/>Rith, Bopha, Kosal<br/>last chance to use what you kept"] --> S2
    S2["2 · The signal · Rith<br/>the water gate: 60 seconds<br/>crew, old channels, or alone"] --> S3
    S3["3 · The boats · Kosal<br/>the fleet and the boy at the bow<br/>hold the breach or lead the workers away"] --> S4
    S4["4 · The fire · Bopha<br/>five possible places<br/>shrine stealth, Sankara, the smoke"] --> S5
    S5["5 · Dawn<br/>Ta Som's gate, the temple steps<br/>Virendra at his untouched door<br/>Chenda's last minute"]
```

What makes it work:

- **Rules first, scenes second.** Every fate is one pure function (`scenes/systems/act4_rules.gd`) from the flags of Acts 1 to 3 plus the night's choices. It was written and tested against the story tables **before any scene existed**. The scenes only show what the rules decide.
- **A segment runner instead of a day cycle.** The night is a list of 22 data-driven parts (`data/segments/act4.json`): who, where for each start position, title card, goal, optional countdown, steps. Maps are reused (lighting, props, blocked tiles), never rebuilt.
- **Nobody dies early.** Flags are settled one segment at a time, so Bopha is never dead in the data before the scene that shows her death.
- **Six evidence cards** (Virendra's order, his men at the gate, Heng gave the order, a boy guided the boats, the breach was prepared, Virendra's house untouched) carry the truth into Act 5.

### Small choices, large echoes

| What you did earlier | What happens on the night |
| :--- | :--- |
| Kept the ledger and carried it to Captain Khim at dusk, with orders from Sankara or Kosal's report behind it | His men hold the water gate; the card *Virendra's men at the water gate* |
| Gave it to Lord Virendra | Rith is transferred far away and arrives too late; the gate opens |
| Signed Virendra's false record | Heng orders Rith to open the gate himself |
| Learned the old channels (Ta Som's map or Sambath's crew) | Rith can close the gate quietly, and **Ta Som stays behind** at dawn to close them |
| Told Indra the gate would open | **Indra guides the lead boat** straight to the weak stone |
| Repaired the wall with the workers | Kosal's embankment holds, and Thon, if you won him over, lives |
| Left the wall weak and the workers few | Holding the breach alone costs Kosal his life |
| Carried the name home to Mae Srey | The family house is packed and ready |

### The night's outcome flags

Act 5 reads these nine flags (`data/flags.json`, computed by `Act4Rules.resolve`).

| Flag | Default | Meaning |
| :--- | :--- | :--- |
| `truth_count` | 0 (0-3) | Truth pieces the night starts with: the ledger (passed on, name delivered), the name (delivered or carried home), the wall (not left weak). Three accuse Virendra, two make him suspected. |
| `palace_warned` | false | Bopha kept the name and warned Kanha's or Neary's household at dusk. |
| `rith_alive` | true | False if Rith tries to close the water gate alone and fails. |
| `rith_complicit` | false | True if Rith obeys the signed order and opens the water gate. |
| `rith_warned_family` | false | True if Rith leaves alone, runs with the crew, or crosses the river with Kosal. Mae Srey survives with it. |
| `kosal_alive` | true | False if Kosal holds a weak wall alone, without the workers' trust. |
| `workers_saved` | false | True if the wall held, the crew got out, or Kosal led them away or held with allies. |
| `bopha_alive` | true | False if she is at Virendra's house with no ally, or at the shrine at `watched` 5+ with no ally and a failed shrine choice. |
| `kanha_alive` | true | Copies Kanha's alliance from Act 2. |

---

## Scenes and Places

Five hand-built maps, each reused instead of rebuilt: a **night or fire version** of a map is lighting, blocked tiles and props, never a second map.

| Place | Act | Size | What is in it |
| :--- | :--- | :---: | :--- |
| **River District** | Prologue, Act 4 | 64 × 32 | Stilt houses, the landing, reeds you wade and crawl under, the dog, Khim's guard post. In Act 4 it is the burning family home, the smoke, and Chenda's last minute on the bank. |
| **Canal District** | Act 1, Act 4 | 48 × 24 | Three water gates, notched gauge posts, fords, the dry-bed culvert, Virendra's office. By night: the main gate house and its **wheel**, the old channel, Virendra's gate. |
| **Palace & Temple Grounds** | Act 2, Act 4 | 72 × 50 | Court ground and temple ground (they ask different manners), the banquet floor, the garden pond, Sankara's hall, the servants' corridors behind sealed doors. By night: the informant's corridor, the far shrine, the dancers' quarters. |
| **Work Site & Embankment** | Act 3, Act 4 | 80 × 56 | The gallery and its six-slot relief, the workshop yard, the camp, the stone landing, and the river embankment with its gate. By night: the Cham boats on the river and the pile and gap where Kosal holds the breach. |
| **Survivors' Camp** | Act 5 | 40 × 30 | The old reservoir camp, a sealed channel gate, and the camp panel that shows food, water, shelter and trust. |

New scenes and screens that came with them:

- **Title cards** with the character, the place and the hour (*Kosal · The embankment · Midnight*).
- **The night gate**, a door scene that opens whichever part of the night you are in, so *Continue* always lands in the right place.
- **A countdown** for the water gate and a **hold-to-turn bar** for the wheel.
- **The stone sequence** at the breach, the **shrine stealth**, and **Chenda's minute**.
- **The end of the night**: the fire reflected in the moat, deep water, a shallow band, or cracked mud, by how much water was left.
- **Act 5's camp panel** and the under-house cutaway.
- **Concept art** for the old channels, the reeds at dusk, the river embankment, the palace banquet and the river district after the fire (`art/concepts/`).

---

## The Maps, In the Game

Live screenshots from the Godot build, with the HUD hidden (`tools/screenshot_maps.tscn` regenerates them). Each map is built from a plain-text file, one character per metre (`data/maps/<map>.txt`), so a layout can be changed in a text editor.

| River District · Prologue | Canal District · Act 1 |
| :---: | :---: |
| ![River District](art/screenshots/map_river_district.png) | ![Canal District](art/screenshots/map_canal_district.png) |
| Chenda's home: stilt houses, planks, reeds and the river. | The water-gate puzzle: gates, fords, fields and the night guard. |

| Palace & Temple Grounds · Act 2 | Work Site & Embankment · Act 3 |
| :---: | :---: |
| ![Palace and Temple Grounds](art/screenshots/map_palace_district.png) | ![Work Site](art/screenshots/map_work_site.png) |
| The banquet pavilion at dusk, under the lanterns of the court. | The unfinished gallery with its six empty relief panels. |

| Survivors' Camp · Act 5 | |
| :---: | :---: |
| ![Survivors' Camp](art/screenshots/map_survivors_camp.png) | |
| Lean-tos, the cooking fire and the old reservoir. | |

### The same maps on the Night of Fire

| The Cham boats at the embankment · Act 4, segment 3 | The water-gate house · Act 4, segment 2 |
| :---: | :---: |
| ![Boats at the embankment](art/screenshots/night_boats_at_the_embankment.png) | ![Water-gate house at night](art/screenshots/night_water_gate_house.png) |
| Six dark hulls, each with a lantern, move up the river toward the wall. | The wheel that Rith must turn, under a sixty-second countdown. |

---

## How We Built It

This game was designed as much as it was coded. The work followed one loop for every act:

1. **Design check, no code.** Read the vault notes, then write one mechanics note: what exists and is reused, every table of the story turned into a checkable rule, contradictions found between the notes, scenes that have no script, and **open decisions with a recommendation each**.
2. **Decide.** The author answers (for Act 4: sixteen decisions, from "a weak wall never puts Kosal at the embankment" to "how Virendra's exposure can ever be *none*").
3. **Build in slices.** Pure rule file and its tests first, then the runner and data, then one segment at a time with real-input tests, then dialogue, then the per-act rule check.
4. **Prove it.** Real key presses in headless tests; thousands of random nights without scenes; a bot that plays the real scenes. A test counts only with exit code 0, no `SCRIPT ERROR`, no `FAIL`, and its last `PASS` being its last check.

**Principles that held:**

- **The story lives in data; code only runs it.** Scenes never decide outcomes.
- **Design notes win.** When the notes and the code disagree, or a design is missing, stop and ask.
- **Original design, marked drafts.** Anything not in the story notes is written as a marked `DRAFT` and listed for the author to accept, rewrite or cut. The dialogue for segments 2 to 5 of Act 4 is left as skeleton files with the structure fixed by code and tests, so the author can write the words freely without breaking anything.
- **One engine, five acts.** New acts reuse the act runner, district base, watchman, board, journal and the pure-rule-file pattern.

Notes and decisions live in the Obsidian vault next to the code (`09-Game/`), and `CLAUDE.md` records the state of every slice.

---

## Playable Right Now: Prologue through Act 5 (Grey-Box Complete)

All **six chapters** are implemented and merged on `feature/act0-act2`:

- **Prologue — Act 0 (*The Boy in the Reeds*, Chenda):** 3D river district, 22-beat silent-first tutorial with L1–L4 nudge ladder, carrying, replay skip card, hints toggle, and keyboard/gamepad prompt switching.
- **Act 1 (*Low Water*, Rith):** 10-day 3D canal district with the morning water-gate puzzle (6→4 units/day drought), notched gauge posts, dry-canal wading and hidden culvert, night lantern stealth, investigation board (`Water Ledger`), side quests, and versioned JSON autosave.
- **Act 2 (*The Dance for the Envoy*, Bopha):** 8-day palace & temple grounds with court walk etiquette (running draws day guards), face reading (`F`/`X`), tone tags, banquet dance gaze mechanic, garden stealth, servants' doors, and pure Day 8 belief/ledger-search rules.
- **Act 3 (*The Crack*, Kosal):** 8-day work site & embankment with tap-and-listen stone reading, 6-slot visual relief wall (*Glory* vs. *People*), crew-assisted phase budget, night repair sequence, and wall-watch dismissal gate.
- **Act 4 (*The Night of Fire*, Rith / Bopha / Kosal / Chenda):** one night in 22 data-driven parts: the 60-second water-gate puzzle (hold `E` to turn the wheel, the old channel, the crew, the lone attempt that costs Rith his life), the boats and the breach (carry stones to the gap, or lead the workers away), the stealth at the far shrine, the crossings in the smoke, six evidence cards, and the pure `act4_rules.gd` that resolves every fate, the refugees, the moat and `virendra_exposed`. Dusk dialogue is written; segments 2 to 5 are skeleton files waiting for the author's text. Fire and smoke on the roads, the court road and the three ending images are not built yet.
- **Act 5 (*Ashes*, Chenda):** 10-day survivors' camp (`survivors_camp.tscn`), one-decision-per-day camp panel (`Food`, `Water`, `Shelter`, `Trust` + surviving companion roles), under-house cutaway helper, zero-death capture rule, choice-based light combat, pure start/exposure/ending rules, and all **four endings** (*Ashes*, *Ember*, *Dawn*, *Two Rivers*) with epilogue & `"Years later"` card.
- **Validated & Tested:** `97` registered flags (`0` problems), `221` dialogue files (`0` problems), `33` automated Godot test scripts (over `1,900` checks in the suites through Act 4 alone), and `4` playthrough bots. Act 4 has 8 suites of its own: its rules (203 checks), one for each of its five segments, the runner (358), and **2,500 random nights played without scenes**.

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

## Release build status

**No release build yet.** There is no `export_presets.cfg`, and the Godot 4.8 export templates are not installed. When the preset is made it needs:

- include filter `*.json, *.txt` (story, flags and maps are read from these files);
- exclude filter `art/ai/reference/*, tests/*, tools/*`;
- "Include Text Server Data" for Khmer line breaking.

No export has been run or tested.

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
| Turn the water-gate wheel (Act 4) | Hold `E` or `A` for three seconds |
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

*(Notes: `test_m7_save_and_ending` intentionally prints one `Parse JSON failed` error while verifying damaged-save recovery. The loop above uses `--quit-after 8000`; the long suites need more: `test_act0` and `test_act2_story` 40000, `test_act3_story` 60000, `test_act4_seg1` 60000, `test_act4_seg2` to `seg5` 80000 (about five minutes each). A test passes only with exit code 0, no `SCRIPT ERROR`, no `FAIL`, and its last `PASS` line being its last check. The bots run as scenes: `res://tools/bot_playthrough.tscn`, `bot_act2`, `bot_act3` and `bot_act4` (`-- <runs>`).)*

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
