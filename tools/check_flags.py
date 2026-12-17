"""Check the story flag registry, and that design notes only use registered flags.

Usage:
    python tools/check_flags.py                      # registry only
    python tools/check_flags.py --notes <folder>     # also scan Markdown notes (use 09-Game/Storyline)

Exit code 0 = all good, 1 = problems found.
"""
import argparse
import json
import re
import sys
from pathlib import Path

REGISTRY = Path(__file__).resolve().parent.parent / "data" / "flags.json"
# A flag in notes is written in backticks, optionally followed by an operator: `watched >= 3`
NOTE_TOKEN = re.compile(r"`([a-z][a-z0-9_]*)(?:\s*(?:[=<>!]=?|[+\-])[^`]*)?`")


def check_registry(flags: dict) -> list[str]:
    problems = []
    for name, spec in flags.items():
        kind, default = spec.get("type"), spec.get("default")
        if kind == "bool" and not isinstance(default, bool):
            problems.append(f"{name}: bool flag needs a true/false default")
        elif kind == "int" and not spec["min"] <= default <= spec["max"]:
            problems.append(f"{name}: default {default} outside {spec['min']}..{spec['max']}")
        elif kind == "enum" and default not in spec["values"]:
            problems.append(f"{name}: default {default!r} not in {spec['values']}")
        elif kind not in ("bool", "int", "enum"):
            problems.append(f"{name}: unknown type {kind!r}")
    return problems


def check_notes(flags: dict, retired: set[str], folder: Path) -> tuple[list[str], set[str]]:
    allowed = {v for spec in flags.values() for v in spec.get("values", [])} | retired
    problems, used = [], set()
    for note in sorted(folder.rglob("*.md")):
        for line_no, line in enumerate(note.read_text(encoding="utf-8").splitlines(), 1):
            for token in NOTE_TOKEN.findall(line):
                if token in flags:
                    used.add(token)
                elif token not in allowed:
                    problems.append(f"{note.relative_to(folder)}:{line_no}: unknown flag `{token}`")
    return problems, used


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--notes", type=Path, help="folder of Markdown design notes to scan")
    args = parser.parse_args()

    registry = json.loads(REGISTRY.read_text(encoding="utf-8"))
    flags = registry["flags"]
    problems = check_registry(flags)
    if args.notes:
        note_problems, used = check_notes(flags, set(registry.get("retired", [])), args.notes)
        problems += note_problems
        unused = sorted(set(flags) - used)
        if unused:
            print("Registered but never mentioned in notes:", ", ".join(unused))

    for p in problems:
        print("PROBLEM:", p)
    print(f"{len(flags)} flags, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
