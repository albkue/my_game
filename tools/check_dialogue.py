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
WALKABLE = set(".=fPrcs,;hqgve")  # ground, planks, field, start, reeds (wading), a crawl gap, steps; palace: temple ground, servants' ground, halls, garden, pond pavilion
MAX_CHOICES = 3
SCENES = ("dance", "to_garden", "belief", "audience", "end_search", "to_far_shrine", "repair", "camp", "capture", "end_resolve")  # and "go:<zone>"  # scenes a district's run_scene knows
ACTIONS = ("gates", "measure", "water_log", "board", "boat", "tap", "look", "carve", "wheel", "channel", "stone_take", "stone_place", "camp")
PHASES = ("Morning", "Midday", "Afternoon", "Evening", "Night")  # must match GameState.PHASE_NAMES
ITEMS = json.loads((DATA / "items.json").read_text(encoding="utf-8"))["items"]
TUTORIAL = json.loads((DATA / "tutorial" / "act0.json").read_text(encoding="utf-8"))["beats"]
BEATS = [b["id"] for b in TUTORIAL]
CARDS = {}
for _clue_file in sorted((DATA / "clues").glob("*.json")):
    CARDS.update(json.loads(_clue_file.read_text(encoding="utf-8"))["cards"])
WATER_POINTS = ("town", "field", "moat")  # must match Water.POINTS
SYSTEMS = ("water",)  # systems an act can list in acts.json
# Act 4: the decisions of the night (choice.<key> = value, not flags) and the start positions; must match
# Act4Rules.CHOICES and Act4Rules.start() in scenes/systems/act4_rules.gd.
CHOICE_KEYS = ("s4_shrine", "s3_hold", "s2_pick", "dusk_khim", "dusk_warn", "s2_order", "s2_route", "s2_timer_ok", "s3_kosal", "s3_destination", "s3_cross",
               "s4_sankara", "s4_quarters", "s4_home", "s4_cross", "s4_shrine_ok")
POSITIONS = {
    "rith": ("reservoir_far", "gate_house", "canal"),
    "bopha": ("home", "palace_sankara", "palace_virendra", "shrine", "quarters"),
    "kosal": ("embankment_workers", "embankment_guards", "feast", "camp"),
}
NIGHT_LIGHTS = ("Evening", "Night", "Morning")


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
    if flag.startswith("choice."):  # Act 4: a decision of the night, kept in systems.act4.choices
        if flag[7:] not in CHOICE_KEYS:
            problems.append(f"{where}: unknown choice '{flag[7:]}' ({', '.join(CHOICE_KEYS)})")
        if op not in (("=",) if is_action else ("==", "!=")):
            problems.append(f"{where}: '{expr}' must be 'choice.<key> = value' (or == / != in a condition)")
        return
    if flag.startswith("has."):  # an item carried (data/items.json): true or false
        if flag[4:] not in ITEMS:
            problems.append(f"{where}: unknown item '{flag[4:]}'")
        if raw not in ("true", "false") or op not in (("=",) if is_action else ("==", "!=")):
            problems.append(f"{where}: '{expr}' must be 'has.<item> = true/false' (or == / != in a condition)")
        return
    if flag == "beat":  # Act 0: the director's current beat
        if is_action:
            problems.append(f"{where}: the beat cannot be set by story data ('{expr}')")
        if raw not in BEATS:
            problems.append(f"{where}: unknown beat '{raw}'")
        return
    pseudo = flag in ("day", "phase", "clues", "act") or flag.startswith(("card.", "water."))
    if pseudo and is_action:
        problems.append(f"{where}: '{flag}' can be read in conditions but not set ('{expr}')")
        return
    if flag == "water.measured_field":  # true/false, worked out by GameState.check from the water log
        if op not in ("==", "!=") or raw not in ("true", "false"):
            problems.append(f"{where}: {flag} is compared with true or false ('{expr}')")
        return
    if flag in ("day", "clues", "act") or flag.startswith("water."):
        if not re.fullmatch(r"-?\d+", raw):
            problems.append(f"{where}: {flag} must be compared with a number ('{expr}')")
        if flag.startswith("water.") and flag[6:].removeprefix("released_") not in (*WATER_POINTS, "gap_days"):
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
        read = node.get("read")
        if read is not None:
            if not isinstance(read, dict) or not read.get("inner"):
                problems.append(f"{where}: 'read' needs an 'inner' line")
            else:
                for action in read.get("set", []):
                    check_expr(action, True, f"{where} read", problems)
                if "card" in read and read["card"] not in CARDS:
                    problems.append(f"{where} read: unknown card '{read['card']}'")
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
            if "needs" in choice and choice["needs"] != "read":
                problems.append(f"{where} choice {i}: 'needs' can only be 'read'")
            if choice.get("needs") == "read" and read is None:
                problems.append(f"{where} choice {i}: needs a face reading, but the line has no 'read' block")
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
        if card.get("kind") not in ("clue", "insight", "truth", "memory") or not card.get("title") or not card.get("text"):
            problems.append(f"{path.name}:{card_id}: needs kind (clue/insight/truth), title and text")
        if "award_if" in card:
            check_expr(card["award_if"], False, f"{path.name}:{card_id} award_if", problems)
        where = f"{path.name}:{card_id}"
        heroes = ("Chenda", "Rith", "Bopha", "Kosal")  # as in scenes/systems/lens_rules.gd
        if "hero_id" in card and card["hero_id"] not in heroes:
            problems.append(f"{where}: unknown hero_id '{card['hero_id']}'")
        for hero, rule in card.get("shared", {}).items():
            if hero not in heroes:
                problems.append(f"{where}: unknown hero '{hero}' in shared")
            check_expr(rule, False, f"{where} shared", problems)
        if bool(card.get("contradicts_ids")) != bool(card.get("margin")):
            problems.append(f"{where}: contradicts_ids and margin go together")
        for other in card.get("contradicts_ids", []):
            if other not in CARDS and other not in data.get("claims", {}):
                problems.append(f"{where}: contradicts unknown card or claim '{other}'")
    for claim_id, claim in data.get("claims", {}).items():
        if not claim.get("by") or not claim.get("text") or not claim.get("heard_if"):
            problems.append(f"{path.name}:{claim_id}: a claim needs by, text and heard_if")
        else:
            check_expr(claim["heard_if"], False, f"{path.name}:{claim_id} heard_if", problems)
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
        steps = event.get("steps")
        if steps is None:
            steps = [{"dialogue": event.get("dialogue")}]
        elif "dialogue" in event:
            problems.append(f"{where}: has both 'dialogue' and 'steps'")
        for i, step in enumerate(steps, 1):
            if "dialogue" in step and not (DATA / "dialogue" / f"{step['dialogue']}.json").exists():
                problems.append(f"{where} step {i}: dialogue '{step['dialogue']}' does not exist")
            if not ({"dialogue", "scene"} & set(step)):
                problems.append(f"{where} step {i}: needs a dialogue or a scene")
            if step.get("scene", "").startswith("go:"):
                zone_ids = {z for f in (DATA / "maps").glob("*_people.json") for z in json.loads(f.read_text(encoding="utf-8")).get("zones", {})}
                if step["scene"][3:] not in zone_ids:
                    problems.append(f"{where} step {i}: unknown zone in '{step['scene']}'")
            elif "scene" in step and step["scene"] not in SCENES:
                problems.append(f"{where} step {i}: unknown scene '{step['scene']}' (known: {', '.join(SCENES)})")
            if "time" in step and not isinstance(step["time"], bool):
                problems.append(f"{where} step {i}: 'time' must be true or false")
            if "if" in step:
                check_expr(step["if"], False, f"{where} step {i}", problems)
            for action in step.get("set", []):
                check_expr(action, True, f"{where} step {i}", problems)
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
    used = {}  # tile -> does every person standing there have a show_if
    file_data = json.loads(path.read_text(encoding="utf-8"))
    check_zones(path, file_data, rows, problems)
    for trigger in file_data.get("triggers", []):
        where = f"{path.name}: trigger {trigger.get('id')}"
        if trigger.get("zone") not in file_data.get("zones", {}):
            problems.append(f"{where}: unknown zone '{trigger.get('zone')}'")
        if "dialogue" in trigger and not (DATA / "dialogue" / f"{trigger['dialogue']}.json").exists():
            problems.append(f"{where}: dialogue '{trigger['dialogue']}' does not exist")
        if "dialogue" not in trigger and "set" not in trigger:
            problems.append(f"{where}: needs a dialogue or actions")
        if "if" in trigger:
            check_expr(trigger["if"], False, where, problems)
        for action in trigger.get("set", []):
            check_expr(action, True, where, problems)
    for door in file_data.get("sealed", []):
        x, y = door["tile"]
        if rows[y][x] != "X":
            problems.append(f"{path.name}: sealed door {door['id']} is not on an X tile")
        check_expr(door["open_if"], False, f"{path.name}: sealed door {door['id']}", problems)
    for person in file_data["people"]:
        where = f"{path.name}: {person['name']}"
        x, y = person["tile"]
        if not (0 <= y < len(rows) and 0 <= x < len(rows[y])):
            problems.append(f"{where}: tile {x},{y} is outside the map")
        elif rows[y][x] not in WALKABLE:
            problems.append(f"{where}: tile {x},{y} is '{rows[y][x]}', not walkable")
        if (x, y) in used and not (used[(x, y)] and "show_if" in person):  # shared only by things that are never there together
            problems.append(f"{where}: tile {x},{y} already taken")
        used[(x, y)] = used.get((x, y), True) and "show_if" in person
        if ("dialogue" in person) == ("action" in person):
            problems.append(f"{where}: needs exactly one of 'dialogue' or 'action'")
        elif "dialogue" in person and not (DATA / "dialogue" / f"{person['dialogue']}.json").exists():
            problems.append(f"{where}: dialogue '{person['dialogue']}' does not exist")
        elif person.get("action") not in (None, *ACTIONS):
            problems.append(f"{where}: unknown action '{person['action']}' (known: {', '.join(ACTIONS)})")
        elif person.get("action") in ("tap", "look") and not (DATA / "dialogue" / f"a3_{person['action']}_{person.get('point')}.json").exists():
            problems.append(f"{where}: {person['action']} needs a point whose dialogue a3_{person['action']}_<point> exists")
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


def check_acts(problems: list[str]) -> None:
    """data/acts.json: systems, scene, risk meter, moon dial and the end summary of every act."""
    acts = json.loads((DATA / "acts.json").read_text(encoding="utf-8"))["acts"]
    for number, act in acts.items():
        where = f"acts.json act {number}"
        if not act.get("name") or int(act.get("days", 0)) < 1:
            problems.append(f"{where}: needs a name and days >= 1")
        for system in act.get("systems", []):
            if system not in SYSTEMS:
                problems.append(f"{where}: unknown system '{system}' (known: {', '.join(SYSTEMS)})")
        if "scene" in act and not (ROOT / act["scene"].removeprefix("res://")).exists():
            problems.append(f"{where}: scene '{act['scene']}' does not exist")
        for i, rule in enumerate(act.get("on_start", []), 1):
            if "if" in rule:
                check_expr(rule["if"], False, f"{where} on_start {i}", problems)
            for action in rule.get("set", []):
                check_expr(action, True, f"{where} on_start {i}", problems)
        if "next_act" in act and str(act["next_act"]) not in acts:
            problems.append(f"{where}: next_act {act['next_act']} is not an act")
        meter = act.get("risk_meter")
        if meter:
            if FLAGS.get(meter.get("flag"), {}).get("type") != "int" or not meter.get("label"):
                problems.append(f"{where}: risk_meter needs an int flag and a label")
        for i, line in enumerate(act.get("summary", []), 1):
            if "if" in line:
                check_expr(line["if"], False, f"{where} summary line {i}", problems)
            for key in re.findall(r"\{([^}]+)\}", line["text"]):
                if key in ("clues_found", "clues_total"):
                    continue
                flag = key.split(":", 1)[1] if key.startswith("max:") else key
                if key.startswith("water:"):
                    if key[6:] not in WATER_POINTS:
                        problems.append(f"{where} summary line {i}: unknown water point '{key[6:]}'")
                elif flag not in FLAGS:
                    problems.append(f"{where} summary line {i}: unknown flag '{{{key}}}'")
    for kind in ("events", "clues", "journal"):
        for path in sorted((DATA / kind).glob("*.json")):
            match = re.fullmatch(r"act(\d+)\.json", path.name)
            if not match or match.group(1) not in acts:
                problems.append(f"{kind}/{path.name}: must be named act<N>.json for an act in acts.json")


def check_segments(problems: list[str]) -> None:
    """data/segments/act4.json: the parts of the night (who, where for each start position, goal, steps)."""
    acts = json.loads((DATA / "acts.json").read_text(encoding="utf-8"))["acts"]
    for number, act in acts.items():
        if "segments" not in act:
            continue
        path = ROOT / act["segments"].removeprefix("res://")
        if not path.exists():
            problems.append(f"acts.json act {number}: segments file '{act['segments']}' does not exist")
            continue
        seen = set()
        for part in json.loads(path.read_text(encoding="utf-8"))["parts"]:
            where = f"{path.name}: {part.get('id')}"
            if part.get("id") in seen:
                problems.append(f"{where}: duplicate id")
            seen.add(part.get("id"))
            if part.get("who") not in ("rith", "bopha", "kosal", "chenda"):
                problems.append(f"{where}: unknown character '{part.get('who')}'")
            if "if" in part:
                check_expr(part["if"], False, where, problems)
            for key, spec in part.get("at", {}).items():
                here = f"{where} at {key}"
                if key != "*" and key not in POSITIONS.get(part.get("who"), ()):
                    problems.append(f"{here}: not a start position of {part.get('who')}")
                scene = spec.get("scene", "")
                zones_file = DATA / "maps" / (Path(scene).stem + "_people.json")
                if not (ROOT / scene.removeprefix("res://")).exists() or not zones_file.exists():
                    problems.append(f"{here}: scene '{scene}' does not exist")
                    continue
                zones = json.loads(zones_file.read_text(encoding="utf-8")).get("zones", {})
                if spec.get("zone") not in zones:
                    problems.append(f"{here}: unknown zone '{spec.get('zone')}'")
                if "reach" in spec.get("goal", {}) and spec["goal"]["reach"] not in zones:
                    problems.append(f"{here}: unknown goal zone '{spec['goal']['reach']}'")
                if spec.get("light") not in NIGHT_LIGHTS:
                    problems.append(f"{here}: light must be one of {NIGHT_LIGHTS}")
                if len(spec.get("title", [])) != 2:
                    problems.append(f"{here}: title is [name, place]")
                for action in spec.get("timer", {}).get("on_fail", []):
                    check_expr(action, True, f"{here} timer", problems)
                if spec.get("goal", {}).get("wait") is not None and not isinstance(spec["goal"]["wait"], (int, float)):
                    problems.append(f"{here}: goal wait must be a number of seconds")
                for i, step in enumerate([*spec.get("steps", []), *spec.get("after", [])], 1):
                    if "dialogue" in step and not (DATA / "dialogue" / f"{step['dialogue']}.json").exists():
                        problems.append(f"{here} step {i}: dialogue '{step['dialogue']}' does not exist")
                    if not ({"dialogue", "scene", "set"} & set(step)):
                        problems.append(f"{here} step {i}: needs a dialogue, a scene or actions")
                    if "if" in step:
                        check_expr(step["if"], False, f"{here} step {i}", problems)
                    for action in step.get("set", []):
                        check_expr(action, True, f"{here} step {i}", problems)


def check_zones(path: Path, data: dict, rows: list[str], problems: list[str]) -> None:
    """Named places and hazards of a district (the Act 0 people file)."""
    for zone_id, zone in data.get("zones", {}).items():
        x, y = zone["pos"]
        if not (0 <= y < len(rows) and 0 <= x < len(rows[int(y)])) or zone["radius"] <= 0:
            problems.append(f"{path.name}: zone {zone_id} is outside the map or has no radius")
    for hazard in data.get("hazards", []):
        if hazard["trigger"] not in data.get("zones", {}):
            problems.append(f"{path.name}: hazard {hazard['id']}: unknown zone '{hazard['trigger']}'")
        check_expr(hazard["when"], False, f"{path.name} hazard {hazard['id']}", problems)
        for outcome in ("hit", "miss"):
            for action in hazard[outcome].get("set", []):
                check_expr(action, True, f"{path.name} hazard {hazard['id']} {outcome}", problems)


EFFECT_KEYS = {"caption", "think", "set", "card", "toast", "pulse", "glyph", "phase", "teleport", "fade", "dialogue", "end_act", "skip", "sound", "if"}
SUCCESS_TYPES = {"moved_distance", "reached_zone", "interacted", "dialogue_finished", "choice_made", "carried", "target_seen",
                 "board_linked", "slept", "wait", "condition", "journal_opened"}


def check_tutorial(problems: list[str]) -> None:
    """data/tutorial/act0.json: beats, success events, nudges and effects against the people file, dialogues and cards."""
    people = json.loads((DATA / "maps" / "river_district_people.json").read_text(encoding="utf-8"))
    zones = set(people["zones"])
    names = {p["name"] for p in people["people"]} | zones
    ids = set()
    def check_effects(effects, where):
        for effect in effects if isinstance(effects, list) else [effects]:
            for key in effect:
                if key not in EFFECT_KEYS:
                    problems.append(f"{where}: unknown effect '{key}'")
            if "if" in effect:
                check_expr(effect["if"], False, where, problems)
            for action in effect.get("set", []):
                check_expr(action, True, where, problems)
            if "card" in effect and effect["card"] not in CARDS:
                problems.append(f"{where}: unknown card '{effect['card']}'")
            if "dialogue" in effect and not (DATA / "dialogue" / f"{effect['dialogue']}.json").exists():
                problems.append(f"{where}: dialogue '{effect['dialogue']}' does not exist")
            if "teleport" in effect and effect["teleport"] not in zones:
                problems.append(f"{where}: unknown zone '{effect['teleport']}'")
            if "pulse" in effect and effect["pulse"] not in names:
                problems.append(f"{where}: nothing called '{effect['pulse']}' to pulse")
            if "glyph" in effect and effect["glyph"] not in ("move", "look", "journal", "interact"):
                problems.append(f"{where}: unknown glyph '{effect['glyph']}'")
            if "phase" in effect and effect["phase"] not in range(5):
                problems.append(f"{where}: phase must be 0-4")
    def check_event(spec, where):
        if spec["type"] not in SUCCESS_TYPES:
            problems.append(f"{where}: unknown event type '{spec['type']}'")
        if spec["type"] in ("reached_zone", "target_seen") and spec["id"] not in zones:
            problems.append(f"{where}: unknown zone '{spec['id']}'")
        if spec["type"] == "dialogue_finished" and not (DATA / "dialogue" / f"{spec['id']}.json").exists():
            problems.append(f"{where}: dialogue '{spec['id']}' does not exist")
        if spec["type"] == "condition":
            check_expr(spec["if"], False, where, problems)
    for beat in TUTORIAL:
        where = f"tutorial/act0.json:{beat['id']}"
        if beat["id"] in ids:
            problems.append(f"{where}: duplicate beat id")
        ids.add(beat["id"])
        if "success" in beat:
            check_event(beat["success"], where + " success")
        if "success" not in beat:
            problems.append(f"{where}: needs a success event")
        for option in beat.get("optional", []):
            check_event(option["on"], f"{where} optional {option['id']}")
            check_effects(option["do"], f"{where} optional {option['id']}")
        for key in ("enter", "exit"):
            check_effects(beat.get(key, []), f"{where} {key}")
        for key, step in beat.get("nudges", {}).items():
            if key not in ("l1", "l2", "l3", "l4"):
                problems.append(f"{where}: nudge '{key}' must be l1-l4")
            check_effects(step, f"{where} {key}")
        if "restart" in beat and beat["restart"] not in zones:
            problems.append(f"{where}: restart zone '{beat['restart']}' does not exist")
        for zone in beat.get("path", []):
            if zone not in zones:
                problems.append(f"{where}: path zone '{zone}' does not exist")
        for option in beat.get("next", []):
            if option["to"] not in BEATS:
                problems.append(f"{where}: next beat '{option['to']}' does not exist")
            if "if" in option:
                check_expr(option["if"], False, where + " next", problems)
        if len(beat.get("after", [0, 0, 0, 0])) != 4:
            problems.append(f"{where}: 'after' needs four times")
        if beat.get("stuck", "elapsed") not in ("elapsed", "idle", "off_path"):
            problems.append(f"{where}: stuck must be elapsed, idle or off_path")


def main() -> int:
    problems: list[str] = []
    check_acts(problems)
    check_segments(problems)
    check_tutorial(problems)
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
