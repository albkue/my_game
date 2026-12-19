# Before the Fire (Godot game)

A story RPG in 3D set in the Khmer capital in 1177, the last weeks before the Cham attack. Solo developer (code and technical art) with a commissioned artist. Target length 20–25 hours for one full run (decided 2026-12-19; earlier 40, then 15–20).

**Camera (decided 2026-12-19): first person and third person, switchable**, replacing the current turnable three-quarter camera. Not built yet: the code below still describes the three-quarter camera in `player.gd`. Before changing the camera, read the vault notes `09-Game\Open World\Camera Plan.md` (section 6 lists the work: stealth cues at eye level, readable water levels, look-at interaction, comfort options, tests in both modes) and `09-Game\Open World\Decisions Needed.md`. The first place the new cameras are built is the open-world vertical slice in the canal district, after M8 and the Act 2 refactor (`09-Game\Open World\Scope and Risk.md`, section 7).

## Where the design lives

The design is the source of truth and lives in the Obsidian vault, not in this repository:

- Overview: `C:\Documents\Obsidian\Sothy Knowledge\09-Game\Angkor Story Game.md`
- Story, acts, dialogue scripts, history check: `C:\Documents\Obsidian\Sothy Knowledge\09-Game\Storyline\`
- Tech stack, architecture, deployment, costs: `C:\Documents\Obsidian\Sothy Knowledge\09-Game\Technical\`
- First build plan: `C:\Documents\Obsidian\Sothy Knowledge\09-Game\Grey-box Prototype Plan.md`
- Open-world plan (cameras, larger districts up to 150 × 150 m, gifts, side quests, daily-life detail): `C:\Documents\Obsidian\Sothy Knowledge\09-Game\Open World\`

Read the relevant act note and dialogue note before implementing story content. If the code and the notes disagree, ask which one is right; do not silently change the design.

## Current state

- **Locked Godot version: 4.8.stable.official.6b1d9928d**, installed at `C:\Godot\4.8\` (checksum verified against the official SHA512 list). Do not upgrade mid-milestone. Godot lives outside the user folder because the console launcher fails on paths with spaces ("HP Omen 16").
- **M1 done (2026-12-16):** the canal district is built from the text map `data/maps/canal_district.txt`; Rith is an orange box that walks (WASD, arrows, gamepad) and collides with walls, water and buildings. `tests/test_m1_movement.gd` passes.
- **M2 done (2026-12-16):** people and objects from `data/maps/canal_district_people.json` (purple = person, solid; yellow = object); E talks to the nearest one; dialogue files in `data/dialogue/` show lines and up to 3 choices that set flags. Dialogue runtime: **custom runner** (`scenes/systems/dialogue_runner.gd`), not an addon. `tests/test_m2_dialogue.tscn` passes (25 checks).
- **M3 done (2026-12-16):** day cycle in `GameState` (5 phases; `spend_phases`, `sleep`, `act_ended`); act lengths in `data/acts.json`. Dialogue nodes and choices can cost time (`"time": 1` or `"time": "sleep"`), applied after the conversation ends. Day display top left, lighting per phase (CanvasModulate), and an end-of-act screen. Rith's mat (next to his house) lets him sleep. `tests/test_m3_day_cycle.tscn` passes (20 checks).
- **M4 done (2026-12-16):** water puzzle in the `Water` autoload (state in `GameState.systems["water"]`, saved with the game). Gate wheel (morning only, uses the morning): three gates, closed/half/open = 0/2/4 units, 6 units a day in total. Measuring posts (free) at the town, Pheap's field and the moat. Water record shows the official record next to Rith's measurements. The East canal loses 1 unit a day (side gate), the River canal 1 a day from day 4 (night carts). Levels per place, a dry field changes colour. `Water.gap_days()` counts days with 2+ points measured and a shortfall (the C2 clue needs 3, in M5). `tests/test_m4_water.tscn` passes (29 checks).
- **M5 done (2026-12-16):** investigation board. Cards held are in `GameState` (`add_card`, `has_card`, `card_added`); card definitions and link rules in `data/clues/act1.json`, run by the `Board` autoload (`Board.link`). Clue sources: Pheap's complaint (C1), comparing the water log after 3 measured days (C2), night spots from day 4 (C3 reservoir road, C4 reeds, C5 night guard), estate wall from day 5 (C7). C6 (Dara's sale order) has no source yet (M6, day 7 event). Board object at Rith's house; a notice shows each new card. Linking makes insights and finally the Water ledger, which sets `ledger_strength` (weak without C6, strong with it; never downgraded). `tests/test_m5_board.tscn` passes (28 checks).
- **M6 done (2026-12-16):** story events. The `StoryDirector` autoload runs events from `data/events/act1.json` (id, day, phase, dialogue, optional `if`): each fires once when the clock reaches its slot or after, in order; an event whose `if` is false when due is skipped for good. Fired events are saved in `GameState.systems["story"]`. The district runs all due events after every action (events take no time), then ends the act if the days are over, so the day 10 ledger choice always comes before the end screen. Eight events: Pheap (day 2), Kosal (3), Virendra's visit (4), Bopha (6), Dara (7, gives the sale order C6, so a strong ledger is now possible), Virendra's promotion offer (8), Ta Som's old channels (9, needs `ta_som_bond >= 2`), and the ledger choice (10). `tests/test_m6_events.tscn` passes (23 checks).
- **M7 done (2026-12-16):** the game starts at a title screen (`scenes/ui/title.tscn`, the main scene): Continue (shows the saved day) or New game. Both turn on autosave: the district saves to slot 0 after every action, including Rith's position. Scenes loaded directly (tests, screenshot tools, F6 on the district) never autosave, because `SaveSystem.autosave_enabled` is false by default. Damaged saves and saves from a newer version are refused without touching the game. The act ends with Rith at the moat (`data/dialogue/act1_end.json`, one reflection per ledger outcome), then an end screen summarising the run (ledger, Dara, signature, suspicion, clues found, water) with Back to title. Dialogue lines can branch on conditions (`"branch"`). Panels use the project theme `ui_theme.tres` (opaque). `tests/test_m7_save_and_ending.tscn` passes (33 checks; it uses save slots 8 and 9).
- **Act 1 completed (2026-12-16):** suspicion consequences (day 9 room search at 3+; transfer at 5, a waiting event that ends the act early, Rith takes a complete ledger with him), where a kept ledger is hidden (Ta Som, Mae Srey or his room; the room loses it at suspicion 3+), and the side quests: Pheap's Field (field water 8+ after her complaint, trust +2 once), The Measuring Rod (Ta Som, the market Trader, back to Ta Som: bond +2, which opens the day 9 old channels), Over the Wall (Chenda at the market from day 5 shows the tree; the wall gives the green gardens clue only with her), Short Rations (Sambath's three choices). New flags: `ledger_hidden_with`, `pheap_field_done`, `rod_quest`, `wall_invited`. `tests/test_act1_extras.tscn` passes (25 checks).
- **Gameplay polish (2026-12-16):** feel (typewriter text, E finishes a line first; synthesized sounds in the `Sfx` autoload; walk bob, shadows, highlight on whoever E would use; smooth camera; light eases between phases; a "Day N" fade each morning), guidance (the `Journal` autoload reads `data/journal/act1.json`: goals with `show_if` / `done_if`, everyday tips; current goal on screen; J opens the journal; notices queue up), water visuals (`scenes/world/water.gdshader`: canals flow by gate setting, a closed canal is dark and still, gate boards show closed/half/open, levels in the gate panel), night stealth (`scenes/world/watchman.gd`, patrols in `data/maps/canal_district_watchmen.json`: lantern cones, walls block sight, caught after 0.6 s = suspicion +1 and the night is lost). `tests/test_polish.tscn` passes (24 checks).
- **AI art, first batch (2026-12-16):** six images in `art/ai/`, generated with Figma AI (file "Before the Fire: prototype art", model gpt-image-2.5-flare, 6 credits): `title_canal_district.png` (title screen), `end_moat.png` (behind the end screen), and portraits of Rith, Ta Som, Pheap and Lord Virendra (`portrait_*.png`, shown in the dialogue box). Portraits are registered in `data/portraits.json` (speaker name -> image; speakers without one show none). **They are placeholders:** the real art comes from the artist, so keep the art behind that registry and the two constants `Title.BACKDROP` / `DayHud.END_BACKDROP`. New images need `Godot --headless --path . --import` once. `tests/test_art.tscn` passes (7 checks).
- **M9 done (2026-12-17): 3D port.** The art style changed from hand-drawn 2D to stylized low-poly 3D. The district is now a `Node3D` built from the same text map: 1 tile = 1 m, map column x = world x, map row y = world z, ground at y = 0. Ground slabs, sunken water with invisible walls, solid blocks with heights per character (`HEIGHT`), Label3D names. Rith is a `CharacterBody3D` in floating mode on the ground plane, with a three-quarter `Camera3D` that follows him and stays inside the map; call `player.snap_camera()` after moving him by hand. The camera turns (`camera_yaw`; Q / R, right-button drag, right stick) and zooms (`camera_zoom` 0 far to 1 near, between `CAMERA_FAR` and `CAMERA_NEAR`; mouse wheel, right stick), not while Rith is frozen. Walking is relative to `camera_yaw`. Screenshots: `tools/screenshot_camera.tscn`. People and objects are `StaticBody3D` boxes with an `Area3D` talk zone (`TALK_RADIUS` 1.4); highlight is a glow. Watchmen are `Node3D` with a ground cone and a `SpotLight3D` lantern; sight is checked on the ground plane. Day and night come from a `DirectionalLight3D` (colour, height, direction and strength per phase: `PHASE_LIGHT`, `PHASE_SUN`) plus ambient light (`PHASE_AMBIENT`) in a `WorldEnvironment`. The water shader is a spatial shader; `flow` is in tiles per second. A closed gate drains its canal (`canal_dry`, `_update_canals`): the water surface becomes a mud bed `CANAL_BED_DEPTH` below the ground and the canal's invisible walls stop colliding; Rith's height follows `district.ground_height(position)`, passed to the player as `player.ground_height`. Low water: a half-open gate lets Rith wade the fords (`o` on the map, stepping stones) slowly; `district.ground_at(position)` returns (height, speed factor) and is passed to the player as `player.ground_at`. Boats (`action: boat`, `to`, `point`) jump between river landings with a fade, cost no time, and refuse when that point's water is dry. People are figures (`scenes/characters/figure.gd`) in colours from `data/characters.json`; Rith has a ground ring. Background sound: `scenes/world/ambience.gd`, synthesized beds per phase. Saves are version 2: Rith's position is stored in tiles; version 1 saves (pixels) are converted on load. Story logic, UI panels (CanvasLayers), dialogue and saves are unchanged. The 2D build is not kept (its backup copy was deleted on 2026-12-17).
- **M8 prepared (2026-12-17):** play-test build `..\BeforeTheFire_M8_playtest.zip` (folder `..\before_the_fire_playtest`: the Godot 4.8 runtime as `BeforeTheFire.exe`, the game in `game\` without tests, tools, concepts or .git, `Play.bat`, and a tester readme). No export templates are installed, so the build runs the project with the runtime instead of an exported .exe; rebuild the folder after game changes. A controls line is always on screen; the journal has a tip about canals, fords and boats; the prompt above Rith carries the target's label (no overlapping names). In a real game (autosave on), the end of the act writes a play-test log to `user://playtest/` (`act1_<date-time>.json`: flags, clues, water log, every person or object used, with day and phase) and shows its path; tests must remove only the log they wrote. Session script and results table: vault note `M8 Play-test Kit`.
- **Moat state (2026-12-19):** when Act 1 ends, `Water` sets the flag `moat_state` from the moat level (low <= 2, normal 3-6, high >= 7; `MOAT_LOW_AT`, `MOAT_HIGH_FROM`), so the play-test log records it; Act 4 will read it (vault note "Act 4 - The Night of Fire", section "The moat"). `moat_night` is registered for Act 4. Ta Som's day 1 lesson names the moat "the city's wall of water". `tests/test_m4_water.tscn` checks it (55 checks).
- **Suspicion cues (2026-12-19):** events may have `"next_dawn": true` (with `"wait": true`): they play on the first morning after their `if` became true (`StoryDirector._dawn_has_come`; the armed day is saved in `systems["story"]["armed"]`). The transfer (suspicion 5) and the room search (3) use it. People and objects in `data/maps/*_people.json` may have `"show_if"`: they are visible and solid only while the condition holds (Steward Heng from suspicion 2, a clerk from 3). `tests/test_act1_extras.tscn` checks it (40 checks).
- **Rules in data (2026-12-19):** a clue card may have `"award_if"` (data/clues): `Board.award_cards()` gives it as soon as the condition holds (C2: `water.gap_days >= 3`; `water.gap_days` is a readable pseudo-flag). A person or object in `data/maps/*_people.json` may have `"badge": {"kind": sleep|morning|phase|risk, "if": condition}`: the icon shown in the `[E]` prompt (`Interactable.prompt_badge`). Conditions may be joined with ` and `. `tools/check_dialogue.py` validates all of these.
- **Guidance switch (2026-12-19):** `Journal.guidance` (default `false`) turns the gold goal markers (`canal_district.gd:_update_goal_markers`) and the hint line under the goal (`day_hud.gd:refresh`) on or off. It stays off in play-test builds, because the markers and hints tell the player where to go and spell out the board links (vault: Project Review, question E1). `tests/test_polish.tscn` checks both states (44 checks).
- **Gate renamed (2026-12-19):** the canal district's third gate and canal are now "Moat" (`Water.GATES` = North, East, Moat; two lines in `data/dialogue/ta_som_day1.json`), so that "river gate" in the story means only the gate at the river landing embankment (vault: Place Index, question 3). The M4 entry above still says "River canal"; it describes the build of 2026-12-16.
- **M8 build rebuilt (2026-12-19):** `..\before_the_fire_playtest` and `..\BeforeTheFire_M8_playtest.zip` now include the board-click fix, the guidance switch (off) and the Moat gate rename; imports refreshed with `--import` first; a headless start of the build showed no errors. The older folder `..\BeforeTheFire_M8_playtest` is an unzipped copy of the previous build and is out of date.
- Next: run the M8 sessions with three people and fill in the results in the vault note.

## Architecture rules

- **The story lives in data, the code only runs it.** Dialogue, events, clues and flags are data files; scenes never decide story outcomes.
- **Every flag is declared in `data/flags.json`** (type, allowed values or range, default, act that sets it). `GameState.set_flag` asserts on unknown flags and bad values.
- **`GameState` is the single source of truth**; it emits `flag_changed` and `time_changed` so UI and world react without polling. Connect to its signals with named methods, not lambdas, so the connection is dropped when a scene is freed.
- **Time passes only between conversations**, never mid-dialogue. Tests that move the clock by hand must call `StoryDirector.skip_all()` first, otherwise every missed event fires at once.
- **System state** (for example the water puzzle) lives in `GameState.systems[...]`, so saving covers it; the system's autoload holds only logic and constants.
- **Interactables** in `data/maps/*_people.json` have either a `dialogue` or an `action` (`gates`, `measure` with `point`, `water_log`, `board`)
- **Typewriter text is skipped when running headless** (tests), so automated presses advance one line each.. Every object needs a free tile to stand on next to it.
- **Saves store `GameState` only**, as versioned JSON in `user://`, written to a temp file first. Tests must use their own slots (not 0) and delete them afterwards. When the save format changes, bump `SAVE_VERSION` and add a migration step in `SaveSystem.load_game`.
- **3D districts from modular pieces.** In the grey box, blocks come from the text map; with real art, districts are assembled from modular kits (GridMap and placed scenes). District states (peace, fire, ruin) are lighting, damage pieces and effects on one scene.
- **Characters share one humanoid rig** (Skeleton3D, animations retargeted on import), once real models arrive.
- **World units are tiles (1 tile = 1 m).** Positions in tests and data use tiles, not pixels.
- All player-visible text goes through translation keys (English first, Khmer later). `tests/test_khmer.tscn` checks Khmer shaping and fonts; `tools/screenshot_khmer.tscn` renders a sample for a Khmer reader.

## Commands

```powershell
# Check the flag registry, and that the story notes only use registered flags
& "C:\Users\HP Omen 16\AppData\Local\Programs\Python\Python312\python.exe" tools\check_flags.py --notes "C:\Documents\Obsidian\Sothy Knowledge\09-Game\Storyline"
```

Run this after any change to `data/flags.json` or to the story notes. It must report 0 problems.

```powershell
# Run the game
& "C:\Godot\4.8\Godot_v4.8-stable_win64.exe" --path "C:\Users\HP Omen 16\.vscode\before_the_fire"

# Run headless tests (exit code 0 = pass). Tests that use autoloads (GameState) must run as a
# scene, not with -s: autoload names do not compile in -s scripts.
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 -s res://tests/test_m1_movement.gd
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 res://tests/test_m2_dialogue.tscn
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 res://tests/test_m3_day_cycle.tscn
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 res://tests/test_m4_water.tscn
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 res://tests/test_m5_board.tscn
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 res://tests/test_m6_events.tscn
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 res://tests/test_m7_save_and_ending.tscn
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 res://tests/test_act1_extras.tscn
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 res://tests/test_polish.tscn
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 res://tests/test_art.tscn
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --headless --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --quit-after 5000 res://tests/test_khmer.tscn
# --quit-after is a safety net: a test script that fails to parse never calls quit() and would
# otherwise run forever. Check for "SCRIPT ERROR" and count the PASS lines.
# (The M7 test prints one "ERROR: Parse JSON failed" on purpose: it feeds the game a damaged save.)
# A test passes only with exit code 0 AND no "SCRIPT ERROR" in the output: a script error aborts
# the test function, so later checks never run. Run each test once and keep its exit code.

# Validate dialogue files and people placement (links, reachability, flags, walkable tiles)
& "C:\Users\HP Omen 16\AppData\Local\Programs\Python\Python312\python.exe" tools\check_dialogue.py

# Screenshots of the gate panel and water log (needs a window)
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --path "C:\Users\HP Omen 16\.vscode\before_the_fire" res://tools/screenshot_water.tscn -- <gates.png> <log.png>

# Screenshot of the investigation board (needs a window)
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --path "C:\Users\HP Omen 16\.vscode\before_the_fire" res://tools/screenshot_board.tscn -- <board.png>

# Screenshots of the title, a portrait conversation and the end screen (needs a window)
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --path "C:\Users\HP Omen 16\.vscode\before_the_fire" res://tools/screenshot_art.tscn -- <title.png> <talk.png> <end.png>

# Screenshots of canals by day, a watchman at night and the journal (needs a window)
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --path "C:\Users\HP Omen 16\.vscode\before_the_fire" res://tools/screenshot_polish.tscn -- <day.png> <night.png> <journal.png>

# Screenshots of the title screen and an Act 1 end screen (needs a window)
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --path "C:\Users\HP Omen 16\.vscode\before_the_fire" res://tools/screenshot_ending.tscn -- <title.png> <end.png>

# Screenshot of a conversation (needs a window)
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --path "C:\Users\HP Omen 16\.vscode\before_the_fire" res://tools/screenshot_dialogue.tscn -- <output.png> [phase 0-4] [dialogue id]

# Record frames to PNG to see the result without a person watching
& "C:\Godot\4.8\Godot_v4.8-stable_win64_console.exe" --path "C:\Users\HP Omen 16\.vscode\before_the_fire" --write-movie <folder>\frame.png --fixed-fps 30 --quit-after 15
```

Maps are text files in `data/maps/` (one character per tile, 1 m in the 3D world; the legend is at the top of each file). Change the layout there, not in code.

Dialogue files are JSON in `data/dialogue/`; the format is documented at the top of `scenes/systems/dialogue_runner.gd`. Conditions and actions are short strings (`"watched >= 3"`, `"trust_crew += 2"`) run by `GameState.check` and `GameState.apply`. Conditions can also read `day`, `phase` (`phase != Night`), `card.<id>` and `water.<point>` (a water level); entries are checked in order, so put the most specific first instead of combining conditions. A `"card"` key on a line or choice gives a clue card. Events in `data/events/` can have `"wait": true` (keep waiting until the `if` is true) and `"ends_act": true`. Write dialogue text from the act dialogue notes in the vault and name the source in a comment or commit. English text doubles as the translation key (gettext style). Run `tools/check_dialogue.py` after every dialogue change.

## Conventions

- GDScript with static types where practical; tabs for indentation (Godot default). When a value comes from an untyped Dictionary or Array, write the type out (`var x: bool = ...`): `:=` cannot infer it and the whole script fails to load.
- Folders: `autoload/`, `data/`, `scenes/` (world, characters, systems, ui), `art/`, `audio/`, `tests/`, `tools/`. Create folders only when the first file needs them.
- Large binaries (PNG, PSD, KRA, audio, fonts) go through Git LFS (see `.gitattributes`). Layered source art stays outside the repository.
- Do not commit or push unless asked.

## Skills for this project

- `story-flags` (in `.claude/skills/`): adding or changing story flags and keeping the registry, the notes and the code in sync.
- Use Context7 (`/websites/godotengine_en_stable`) for Godot API questions before writing engine code.
