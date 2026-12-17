# Before the Fire

A top-down story RPG set in the Khmer capital in 1177, in the last weeks before the Cham attack. Four young people each find one piece of a betrayal; only the player sees the whole picture. The world is stylized low-poly 3D, seen from a three-quarter camera that the player can turn and zoom. Built with Godot 4.

This repository holds the **grey-box prototype of Act 1** (Rith, a water engineer in the canal district). Everything is drawn with simple coloured blocks, so the game loop can be tested before any real art is made.

## Status

| Milestone | Content | State |
|---|---|---|
| M1 | Canal district built from a text map; movement and collision | Done |
| M2 | Talking to people; dialogue with choices that set story flags | Done |
| M3 | Day cycle: five phases a day, ten days in the act | Done |
| M4 | Water puzzle: gates, measuring posts, the water record | Done |
| M5 | Investigation board: clue cards and links | Done |
| M6 | Story events by day and flags | Done |
| M7 | Title screen, autosave, act ending | Done |
| M9 | Port of the world from 2D to 3D | Done |
| M8 | Play-test with three people | Next |

Act 1 is playable from start to finish, including side quests, night stealth and all ledger outcomes. The water puzzle also changes the map: a closed gate drains its canal so it can be walked, a half-open gate leaves low water that can be waded at the fords, and boats between the river landings need water to run. People are simple figures in their character colours, and the background sound follows the time of day.

Concept art for characters and places (AI-generated references for the artist) is in `art/concepts/`.

## Requirements

- **Godot 4.8 stable** (standard build, not .NET). The project is locked to this version.
- **Git LFS**, for images and other large files: run `git lfs install` once before cloning.
- **Python 3** (optional), for the data checks in `tools/`.

## Running the game

Open the folder in Godot and press F5, or from a terminal:

```powershell
& "<path to Godot>\Godot_v4.8-stable_win64.exe" --path .
```

The game starts at the title screen (New game / Continue). Progress is saved automatically after every action.

## Controls

| Action | Keys |
|---|---|
| Walk (relative to the camera) | WASD, arrow keys or left stick |
| Turn the camera | Q / R, drag with the right mouse button, or right stick left/right |
| Zoom | Mouse wheel or right stick up/down |
| Talk, use, next line | E |
| Pick a dialogue choice | 1, 2, 3 |
| Journal (goals and hints) | J |
| Close a panel | Esc |

## Tests

Each test is a Godot scene that prints one `PASS` or `FAIL` line per check and exits with code 0 only if everything passed. Run all of them from the project folder:

```powershell
$godot = "<path to Godot>\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path . --quit-after 5000 -s res://tests/test_m1_movement.gd
Get-ChildItem tests\*.tscn | ForEach-Object {
	& $godot --headless --path . --quit-after 5000 "res://tests/$($_.Name)"
	"$($_.Name): exit code $LASTEXITCODE"
}
```

A test only passes with exit code 0 **and** no `SCRIPT ERROR` in its output. The M7 test prints one `Parse JSON failed` error on purpose (it feeds the game a damaged save).

Data checks:

```powershell
python tools\check_flags.py     # every story flag is declared and valid
python tools\check_dialogue.py  # dialogue links, flags and placement of people on the map
```

## How the project is organised

```
autoload/   global systems: GameState (flags, time, saves), StoryDirector, Water, Board, Journal, SaveSystem
data/       the story as data: dialogue, events, clues, flags, journal goals, maps
scenes/     world (district, people, watchmen, water shader), characters, systems, ui
tests/      automated checks, one per milestone
tools/      data checks and screenshot scripts
art/        placeholder art (Git LFS)
```

Design rules that the code follows:

- **The story lives in data; the code only runs it.** Dialogue, events and clues are JSON files in `data/`. Scenes never decide story outcomes.
- **Every story flag is declared** in `data/flags.json`. Setting an unknown flag or a bad value is an error.
- **`GameState` is the single source of truth**, and it is all that gets saved (versioned JSON).
- **Maps are text files** in `data/maps/`, one character per tile; one tile is one metre in the 3D world. Change the layout there, not in code.
- **Time passes only between conversations**, never in the middle of one.

## Art

The images in `art/ai/` (title screen, end screen, four dialogue portraits) are AI-generated placeholders to make play-tests feel closer to the game. They will be replaced by commissioned art.
