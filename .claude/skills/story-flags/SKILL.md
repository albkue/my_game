---
name: story-flags
description: Add, change, rename or remove a story flag in Before the Fire, or implement story content that reads or sets flags. Keeps data/flags.json, the design notes in the Obsidian vault and the GDScript code in sync, then runs the flag check. Use whenever a task mentions a flag, a choice's consequence, a truth piece, an ending condition, or a new branch in the story.
---

# Story flags

Flags are the memory of the story: every choice that matters later is a flag. A flag that is set but never read, read but never set, or spelled differently in two places is a silent bug. This skill keeps three places in sync.

## The three places

1. **Registry:** `data/flags.json` in this repository. Every flag: `type` (`bool`, `int` with `min`/`max`, or `enum` with `values`), `default`, `set_in` (which act sets it). Removed flags go to the `retired` list, not deleted outright, so old notes stay valid.
2. **Design notes:** `C:\Documents\Obsidian\Sothy Knowledge\09-Game\Storyline\`. Each act note has a "Flags set" table saying where a flag is set and which act uses it. Flags are written in backticks, e.g. `watched >= 3`.
3. **Code and data:** `GameState.set_flag`, `GameState.get_flag`, `GameState.add_to`, and conditions in story data files.

## Steps

1. **Read the design first.** Open the act note (and its dialogue note) where the flag is set and every act that uses it. Confirm the flag's meaning and values with the notes. If the request contradicts the notes, ask before changing either.
2. **Registry:** add or edit the entry in `data/flags.json`.
   - New flag: choose the narrowest type. Prefer an `enum` over several booleans when the states are exclusive.
   - Renamed flag: add the new name, move the old name to `retired`, and update every note and code reference.
   - Removed flag: move it to `retired`; remove it from notes' "Flags set" tables and from code.
3. **Notes:** update the "Flags set" table of the act that sets it, and the text where it is used. Keep notes in normal prose.
4. **Code/data:** use the exact flag name; never hard-code a value that is not in the registry.
5. **Check:** run

   ```powershell
   & "C:\Users\HP Omen 16\AppData\Local\Programs\Python\Python312\python.exe" tools\check_flags.py --notes "C:\Documents\Obsidian\Sothy Knowledge\09-Game\Storyline"
   ```

   It must report **0 problems**. Read the "Registered but never mentioned in notes" line too: a flag that the notes never mention is probably unused.
6. **Report** which flags changed, in which files, and the check result.

## Rules

- Every flag has exactly one kind of event that sets it (named in `set_in` and in the act note).
- Counters (`watched`, `trust_crew`, `chenda_anger` and similar) change only through `GameState.add_to`, which clamps to the registry range.
- Endings, the truth count and the exposure score are derived values: compute them from other flags in one place (the StoryDirector, when it exists) and store the result in its flag once.
- When a design note is changed by this skill, also update `09-Game\Storyline\Consistency Check.md` if the change resolves or creates an item listed there.
