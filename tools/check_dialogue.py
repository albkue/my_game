"""Validate dialogue files, clue files and people placement against the flag registry and the maps.

Usage:
    python tools/check_dialogue.py

Checks: every node link exists, every node is reachable, at most 3 choices, every condition and
action uses a registered flag with an allowed value, and every person stands on a walkable tile.
Exit code 0 = all good, 1 = problems found.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
FLAGS = json.loads((DATA / "flags.json").read_text(encoding="utf-8"))["flags"]
WALKABLE = set(".=fP")
MAX_CHOICES = 3
ACTIONS = ("gates", "measure", "water_log", "board", "boat")
PHASES = ("Morning", "Midday", "Afternoon", "Evening", "Night")  # must match GameState.PHASE_NAMES
CARDS = {}
for _clue_file in sorted((DATA / "clues").glob("*.json")):
    CARDS.update(json.loads(_clue_file.read_text(encoding="utf-8"))["cards"])
WATER_POINTS = ("town", "field", "moat")  # must match Water.POINTS


def check_expr(expr: str, is_action: bool, where: str, problems: list[str]) -> None:
    if not is_action and (" and " in expr or " or " in expr):  # conditions can be joined with " and " / " or "
        for part in expr.replace(" or ", " and ").split(" and "):
            check_expr(part, False, where, problems)
        return
    parts = expr.split()
    if len(parts) != 3:
        problems.append(f"{where}: '{expr}' must be 'flag op value'")
        return
    flag, op, raw = parts
    ops = {"=", "+=", "-="} if is_action else {"==", "!=", ">=", "<=", ">", "<"}
    if op not in ops:
        problems.append(f"{where}: bad operator '{op}' in '{expr}'")
    pseudo = flag in ("day", "phase") or flag.startswith(("card.", "water."))
    if pseudo and is_action:
        problems.append(f"{where}: '{flag}' can be read in conditions but not set ('{expr}')")
        return
    if flag == "day" or flag.startswith("water."):
        if not re.fullmatch(r"-?\d+", raw):
            problems.append(f"{where}: {flag} must be compared with a number ('{expr}')")
        if flag.startswith("water.") and flag[6:] not in (*WATER_POINTS, "gap_days"):
            problems.append(f"{where}: unknown water point '{flag[6:]}' ({WATER_POINTS})")
        return
    if flag == "phase" or flag.startswith("card."):
        allowed = PHASES if flag == "phase" else ("true", "false")
        if op not in ("==", "!="):
            problems.append(f"{where}: only == and != work on '{flag}' ('{expr}')")
        if raw not in allowed:
            problems.append(f"{where}: '{raw}' not allowed for '{flag}' ({allowed})")
        if flag.startswith("card.") and flag[5:] not in CARDS:
            problems.append(f"{where}: unknown card '{flag[5:]}'")
        return
    if flag not in FLAGS:
        problems.append(f"{where}: unknown flag '{flag}' in '{expr}'")
        return
    spec, kind = FLAGS[flag], FLAGS[flag]["type"]
    if kind == "int":
        if not re.fullmatch(r"-?\d+", raw):
            problems.append(f"{where}: '{flag}' is an int, got '{raw}'")
        return
    if op not in ("==", "!=", "="):
        problems.append(f"{where}: '{op}' only works on int flags ('{expr}')")
    allowed = ["true", "false"] if kind == "bool" else spec["values"]
    if raw not in allowed:
        problems.append(f"{where}: '{raw}' not allowed for '{flag}' ({allowed})")


def check_time(value, where: str, problems: list[str]) -> None:
    if value is not None and value != "sleep" and not (isinstance(value, int) and value >= 1):
        problems.append(f"{where}: 'time' must be a whole number of phases (1+) or \"sleep\", got {value!r}")


def check_dialogue(path: Path, problems: list[str]) -> None:
    data = json.loads(path.read_text(encoding="utf-8"))
    nodes = data.get("nodes", {})
    name = path.name
    starts = [e["node"] for e in data.get("entries", [])] or ["start"]
    for entry in data.get("entries", []):
        if "if" in entry:
            check_expr(entry["if"], False, f"{name} entry", problems)
    links = {}
    for node_id, node in nodes.items():
        where = f"{name}:{node_id}"
        if not node.get("text"):
            problems.append(f"{where}: missing text")
        for action in node.get("set", []):
            check_expr(action, True, where, problems)
        check_time(node.get("time"), where, problems)
        if "card" in node and node["card"] not in CARDS:
            problems.append(f"{where}: unknown card '{node['card']}'")
        choices = node.get("choices", [])
        if choices and "next" in node:
            problems.append(f"{where}: has both 'next' and 'choices'")
        if len(choices) > MAX_CHOICES:
            problems.append(f"{where}: {len(choices)} choices (max {MAX_CHOICES})")
        targets = [node["next"]] if "next" in node else []
        if node.get("branch") and choices:
            problems.append(f"{where}: 'branch' is ignored on a line with choices")
        for i, branch in enumerate(node.get("branch", []), 1):
            check_expr(branch.get("if", ""), False, f"{where} branch {i}", problems)
            targets.append(branch.get("next"))
        for i, choice in enumerate(choices, 1):
            if not choice.get("text"):
                problems.append(f"{where} choice {i}: missing text")
            if "if" in choice:
                check_expr(choice["if"], False, f"{where} choice {i}", problems)
            for action in choice.get("set", []):
                check_expr(action, True, f"{where} choice {i}", problems)
            check_time(choice.get("time"), f"{where} choice {i}", problems)
            if "card" in choice and choice["card"] not in CARDS:
                problems.append(f"{where} choice {i}: unknown card '{choice['card']}'")
            if "next" in choice:
                targets.append(choice["next"])
        links[node_id] = targets
    for node_id, targets in links.items():
        for target in targets:
            if target not in nodes:
                problems.append(f"{name}:{node_id}: links to missing node '{target}'")
    seen, todo = set(), [s for s in starts if s in nodes]
    for s in starts:
        if s not in nodes:
            problems.append(f"{name}: entry node '{s}' does not exist")
    while todo:
        node_id = todo.pop()
        if node_id not in seen:
            seen.add(node_id)
            todo += [t for t in links.get(node_id, []) if t in nodes]
    for node_id in nodes:
        if node_id not in seen:
            problems.append(f"{name}:{node_id}: unreachable")


def check_clues(path: Path, problems: list[str]) -> None:
    data = json.loads(path.read_text(encoding="utf-8"))
    for card_id, card in data["cards"].items():
        if card.get("kind") not in ("clue", "insight", "truth") or not card.get("title") or not card.get("text"):
            problems.append(f"{path.name}:{card_id}: needs kind (clue/insight/truth), title and text")
        if "award_if" in card:
            check_expr(card["award_if"], False, f"{path.name}:{card_id} award_if", problems)
    made = set()
    for i, rule in enumerate(data["links"], 1):
        where = f"{path.name} link {i}"
        if len(rule["cards"]) != 2 or rule["cards"][0] == rule["cards"][1]:
            problems.append(f"{where}: must link two different cards")
        for card_id in [*rule["cards"], rule["makes"]]:
            if card_id not in CARDS:
                problems.append(f"{where}: unknown card '{card_id}'")
        made.add(rule["makes"])
        if "if" in rule:
            check_expr(rule["if"], False, where, problems)
        for action in rule.get("set", []):
            check_expr(action, True, where, problems)
    for card_id, card in data["cards"].items():
        if card.get("kind") in ("insight", "truth") and card_id not in made:
            problems.append(f"{path.name}:{card_id}: no link makes this {card['kind']}")


def check_events(path: Path, problems: list[str]) -> None:
    acts = json.loads((DATA / "acts.json").read_text(encoding="utf-8"))["acts"]
    act = re.search(r"act(\d+)", path.stem).group(1)
    seen = set()
    for event in json.loads(path.read_text(encoding="utf-8"))["events"]:
        where = f"{path.name}: {event.get('id')}"
        if event.get("id") in seen:
            problems.append(f"{where}: duplicate id")
        seen.add(event.get("id"))
        if not 1 <= event.get("day", 0) <= acts[act]["days"]:
            problems.append(f"{where}: day must be 1..{acts[act]['days']}")
        if event.get("phase") not in PHASES:
            problems.append(f"{where}: phase must be one of {PHASES}")
        if not (DATA / "dialogue" / f"{event.get('dialogue')}.json").exists():
            problems.append(f"{where}: dialogue '{event.get('dialogue')}' does not exist")
        if "if" in event:
            check_expr(event["if"], False, where, problems)
        if event.get("wait") and "if" not in event:
            problems.append(f"{where}: 'wait' needs an 'if' to wait for")
        for key in ("wait", "ends_act"):
            if key in event and not isinstance(event[key], bool):
                problems.append(f"{where}: '{key}' must be true or false")


def check_journal(path: Path, problems: list[str]) -> None:
    seen = set()
    for goal in json.loads(path.read_text(encoding="utf-8"))["goals"]:
        where = f"{path.name}: {goal.get('id')}"
        if goal.get("id") in seen:
            problems.append(f"{where}: duplicate id")
        seen.add(goal.get("id"))
        if not goal.get("text") or not goal.get("hint"):
            problems.append(f"{where}: needs text and hint")
        for key in ("show_if", "done_if"):
            if key in goal:
                check_expr(goal[key], False, f"{where} {key}", problems)


def read_map(path: Path) -> list[str]:
    rows = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("# ") or not line or (len(line) > 1 and line[1] == "="):
            continue
        rows.append(line)
    return rows


def check_people(path: Path, problems: list[str]) -> None:
    rows = read_map(path.with_name(path.name.replace("_people.json", ".txt")))
    used = set()
    for person in json.loads(path.read_text(encoding="utf-8"))["people"]:
        where = f"{path.name}: {person['name']}"
        x, y = person["tile"]
        if not (0 <= y < len(rows) and 0 <= x < len(rows[y])):
            problems.append(f"{where}: tile {x},{y} is outside the map")
        elif rows[y][x] not in WALKABLE:
            problems.append(f"{where}: tile {x},{y} is '{rows[y][x]}', not walkable")
        if (x, y) in used:
            problems.append(f"{where}: tile {x},{y} already taken")
        used.add((x, y))
        if ("dialogue" in person) == ("action" in person):
            problems.append(f"{where}: needs exactly one of 'dialogue' or 'action'")
        elif "dialogue" in person and not (DATA / "dialogue" / f"{person['dialogue']}.json").exists():
            problems.append(f"{where}: dialogue '{person['dialogue']}' does not exist")
        elif person.get("action") not in (None, *ACTIONS):
            problems.append(f"{where}: unknown action '{person['action']}' (known: {', '.join(ACTIONS)})")
        elif person.get("action") == "measure" and person.get("point") not in WATER_POINTS:
            problems.append(f"{where}: measure needs a 'point' in {WATER_POINTS}")
        elif person.get("action") == "boat":
            tx, ty = person.get("to", (-1, -1))
            if person.get("point") not in WATER_POINTS:
                problems.append(f"{where}: boat needs a 'point' in {WATER_POINTS} (the water it needs)")
            if not (0 <= ty < len(rows) and 0 <= tx < len(rows[ty])) or rows[ty][tx] not in WALKABLE:
                problems.append(f"{where}: boat destination 'to' {tx},{ty} is not walkable ground")
        if person["kind"] not in ("person", "object"):
            problems.append(f"{where}: kind must be 'person' or 'object'")
        if "show_if" in person:
            check_expr(person["show_if"], False, f"{where} show_if", problems)
        if "badge" in person:
            badge = person["badge"]
            if badge.get("kind") not in ("sleep", "morning", "phase", "risk"):
                problems.append(f"{where}: badge kind must be sleep, morning, phase or risk, got {badge.get('kind')!r}")
            if "if" in badge:
                check_expr(badge["if"], False, f"{where} badge if", problems)


def main() -> int:
    problems: list[str] = []
    dialogues = sorted((DATA / "dialogue").glob("*.json"))
    for path in dialogues:
        check_dialogue(path, problems)
    for path in sorted((DATA / "maps").glob("*_people.json")):
        check_people(path, problems)
    for path in sorted((DATA / "clues").glob("*.json")):
        check_clues(path, problems)
    for path in sorted((DATA / "events").glob("*.json")):
        check_events(path, problems)
    for path in sorted((DATA / "journal").glob("*.json")):
        check_journal(path, problems)
    for speaker, image in json.loads((DATA / "portraits.json").read_text(encoding="utf-8"))["portraits"].items():
        if not image.startswith("res://") or not (ROOT / image[6:]).exists():
            problems.append(f"portraits.json: {speaker}: image '{image}' does not exist")
    for path in sorted((DATA / "maps").glob("*_watchmen.json")):
        rows = read_map(path.with_name(path.name.replace("_watchmen.json", ".txt")))
        for i, watchman in enumerate(json.loads(path.read_text(encoding="utf-8"))["watchmen"], 1):
            if len(watchman["path"]) < 2:
                problems.append(f"{path.name} watchman {i}: needs at least two patrol points")
            for x, y in watchman["path"]:
                if not (0 <= y < len(rows) and 0 <= x < len(rows[y])) or rows[y][x] not in WALKABLE:
                    problems.append(f"{path.name} watchman {i}: patrol point {x},{y} is not walkable ground")
    for p in problems:
        print("PROBLEM:", p)
    print(f"{len(dialogues)} dialogues, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
