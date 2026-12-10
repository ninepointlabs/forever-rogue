#!/usr/bin/env python3
"""Regenerate the addon's static Lua data from the research JSON.

    python3 tools/build_data.py            # write Data/*.lua
    python3 tools/build_data.py --check    # exit 1 if Data/*.lua is stale

Inputs:
    research/data.json   structured Forever Rogue facts (every record carries
                         source_url + checked; those are kept in the Lua so the
                         addon can cite them in-game)
    content/learn.json   rotation priorities (hand-written, sourced; see
                         content/README.md). Only `rotation` ships, as Data/Play.lua;
                         the teaching text is for the website since v0.2.0.

Nothing in Data/*.lua is typed by hand: change the JSON and re-run this.
Data/Changes.lua is NOT written here; the change poller owns it.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RESEARCH = ROOT / "research" / "data.json"
LEARN = ROOT / "content" / "learn.json"
TALENTS = ROOT / "research" / "talents_rogue.json"
ITEM_SOURCES = ROOT / "research" / "item_sources.json"
OUT = ROOT / "Data"

SPECS = ("Assassination", "Combat", "Subtlety")
TREE_TO_SPEC: dict[str, str] = {}
sys.path.insert(0, str(ROOT / "tools"))

# --- stat priority -> stat keys ------------------------------------------------
# Each token of a research priority string ("Hit to 17% cap > Crit > ...") maps
# to one engine stat key. An unknown token is an error so a research update that
# introduces a new stat cannot be silently ignored.
STAT_TOKENS = [
    (r"^weapon (dps|damage)", "WEAPON_DPS"),
    (r"^haste\b", None),
    (r"^spell hit\b", "SPELL_HIT"),
    (r"^spell crit", "SPELL_CRIT"),
    (r"^hit\b", "HIT"),
    (r"^expertise\b", "EXPERTISE"),
    (r"^crit", "CRIT"),
    (r"^(spell power|spell damage|holy (spell )?damage)$", "DAMAGE"),
    (r"^(healing|healing power|bonus healing)$", "HEALING"),
    (r"^intellect$", "INT"),
    (r"^spirit$", "SPI"),
    (r"^stamina$", "STA"),
    (r"^strength$", "STR"),
    (r"^attack power$", "AP"),
    (r"^agility$", "AGI"),
    (r"^mp5$", "MP5"),
    (r"^defense$", "DEFENSE"),
    (r"^armor$", "ARMOR"),
    (r"^block value$", "BLOCK_VALUE"),
    (r"^block\b", "BLOCK"),
    (r"^dodge$", "DODGE"),
    (r"^parry$", "PARRY"),
]


def parse_priority(text: str) -> list[str]:
    keys = []
    for raw in text.split(">"):
        token = re.sub(r"\(.*?\)", "", raw).strip().lower()
        for pattern, key in STAT_TOKENS:
            if re.search(pattern, token):
                if key is None:
                    break
                if key not in keys:  # "Spell power > Holy damage" both weigh DAMAGE
                    keys.append(key)
                break
        else:
            raise SystemExit(f"build_data: unknown stat token {raw.strip()!r} in priority {text!r}")
    return keys


# --- spell name aliases used in rotation strings ------------------------------
ALIASES: dict[str, list[str]] = {}


def alias_list(name: str) -> list[str]:
    if name in ALIASES:
        return ALIASES[name]
    return [name.replace(" (talent)", "")]


def key_spells(rotation_text: str, spell_names: list[str]) -> list[str]:
    found = []
    for name in spell_names:
        for alias in alias_list(name):
            if re.search(r"(?<![\w])" + re.escape(alias) + r"(?![\w])", rotation_text):
                found.append(name)
                break
    return found


# --- talent builds --------------------------------------------------------------
# Wowhead Forever talent-calc URLs look like
#   .../talent-calc/rogue/v<letters><assassination>-<combat>-<subtlety>_t0/<order>
# "v" plus a version tag (one digit, or a run of lower-case letters), then one digit
# per talent (points spent) in grid order (row by row, empty cells skipped), trees
# separated by "-", trailing zeros/trees omitted. The rule was derived from the
# research builds: every level-60 build decodes to exactly 51 points with all max
# ranks and row requirements satisfied. Anything that fails validation is shipped
# as invalid (the addon then shows the link only).
BUILD_RE = re.compile(r"/talent-calc/rogue/v(?:[a-z]+|\d)([0-9-]*)")


def decode_build(url: str, trees: list[dict]) -> dict:
    m = BUILD_RE.search(url or "")
    if not m:
        return {"valid": False, "reason": "not a Wowhead talent-calc build link"}
    parts = m.group(1).split("-")
    if len(parts) > len(trees):
        return {"valid": False, "reason": "more trees than the class has"}
    parts += [""] * (len(trees) - len(parts))
    out_trees, total = [], 0
    for tree, digits in zip(trees, parts):
        talents = tree["talents"]
        if len(digits) > len(talents):
            return {"valid": False, "reason": f"{tree['name']}: more talents than the tree has"}
        pts = [int(c) for c in digits] + [0] * (len(talents) - len(digits))
        for t, p in zip(talents, pts):
            if p > t["max_rank"]:
                return {"valid": False, "reason": f"{t['name']}: {p} points but max rank is {t['max_rank']} (tree changed?)"}
            above = sum(pp for tt, pp in zip(talents, pts) if tt["row"] < t["row"])
            if p and above < t["required_points"]:
                return {"valid": False, "reason": f"{t['name']} needs {t['required_points']} points above it"}
        spent = sum(pts)
        total += spent
        out_trees.append({"points": pts, "spent": spent})
    if total > 51:
        return {"valid": False, "reason": f"{total} points (max 51 at level 60)"}
    return {"valid": True, "total": total, "level": total + 9, "trees": out_trees}


# --- Lua serialisation ----------------------------------------------------------
LUA_IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
LUA_KEYWORDS = set("and break do else elseif end false for function if in local nil not or repeat return then true until while".split())


# The WoW default font (Friz Quadrata) lacks many Unicode glyphs; map typographic
# punctuation to ASCII so text never renders as boxes.
PUNCT = {"\u2014": "-", "\u2013": "-", "\u2018": "'", "\u2019": "'", "\u201c": '"', "\u201d": '"',
         "\u2026": "...", "\u2192": "->", "\u2022": "-", "\u00a0": " ", "\u2212": "-", "\u00d7": "x"}


def lua_str(s: str) -> str:
    for k, v in PUNCT.items():
        s = s.replace(k, v)
    s = s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "")
    return f'"{s}"'


def lua(value, indent: int = 0) -> str:
    pad = "  " * indent
    inner = "  " * (indent + 1)
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return repr(value)
    if isinstance(value, str):
        return lua_str(value)
    if isinstance(value, list):
        if not value:
            return "{}"
        if all(isinstance(v, (int, float, str, bool)) for v in value) and len(value) <= 12:
            return "{ " + ", ".join(lua(v) for v in value) + " }"
        return "{\n" + "".join(f"{inner}{lua(v, indent + 1)},\n" for v in value) + pad + "}"
    if isinstance(value, dict):
        items = [(k, v) for k, v in value.items() if v is not None]
        if not items:
            return "{}"
        out = []
        for k, v in items:
            if isinstance(k, str) and LUA_IDENT.match(k) and k not in LUA_KEYWORDS:
                key = k
            elif isinstance(k, int):
                key = f"[{k}]"
            else:
                key = f"[{lua_str(str(k))}]"
            out.append(f"{inner}{key} = {lua(v, indent + 1)},\n")
        return "{\n" + "".join(out) + pad + "}"
    raise TypeError(f"cannot serialise {type(value)}")


HEADER = """-- GENERATED by tools/build_data.py from {inputs}. Do not edit by hand.
-- Every record keeps source_url/checked from the research so the addon can cite it.
local _, ns = ...
ns.Data = ns.Data or {{}}
"""


def write(name: str, tables: dict, inputs: str, files: dict[str, str]) -> None:
    body = HEADER.format(inputs=inputs)
    for key, value in tables.items():
        body += f"\nns.Data.{key} = {lua(value)}\n"
    files[name] = body


# --- transforms -------------------------------------------------------------------
def to_int(v):
    try:
        return int(v)
    except (TypeError, ValueError):
        return v


def merged(data: dict, key: str) -> list:
    return list(data.get(key) or [])


def decode_any(url: str, trees: list[dict], trees_by_version: dict) -> dict:
    """Icy Veins calculator links (#tc-...~version) via tools/ivcalc.py; Wowhead digit strings here."""
    if "icy-veins.com" in (url or ""):
        try:
            import ivcalc  # tools/ivcalc.py
        except ImportError:
            return {"valid": False, "reason": "Icy Veins decoder (tools/ivcalc.py) missing"}
        return ivcalc.decode(url, trees_by_version, trees)
    return decode_build(url, trees)


def build(data: dict, learn: dict | None, talents: dict | None = None, sources: dict | None = None,
          trees_by_version: dict | None = None) -> dict[str, str]:
    files: dict[str, str] = {}
    src = "research/data.json"

    meta = dict(data["meta"])
    meta["toc_interface"] = to_int(meta["toc_interface"])
    meta["max_level"] = to_int(meta.get("max_level", 60))
    write("Meta.lua", {"Meta": meta, "Sources": data["sources"]}, src, files)

    # Spells: rank levels, ids, plus per-spec key-spell flags derived from the
    # research rotation strings.
    spells = []
    for s in data["spells_by_level"]:
        rec = dict(s)
        # Missing levels stay empty (research gap, flagged in-game); published
        # out-of-order ranks (a recorded conflict) are sorted.
        rec["rank_learn_levels"] = sorted(s.get("rank_learn_levels") or [])
        if not rec["rank_learn_levels"]:
            rec["levels_unknown"] = True
        rec["talent"] = "(talent)" in s["name"]
        if rec.get("spell_id") is not None:
            rec["wowhead_base_spell_id"] = rec["spell_id"]
        rec["display"] = s["name"].replace(" (talent)", "")
        spells.append(rec)
    names = [s["name"] for s in data["spells_by_level"]]
    rot = data.get("rotations", {})
    key = {spec: key_spells(str(rot.get(spec.lower(), "")), names) for spec in SPECS}
    trainer_levels = sorted({lvl for s in spells for lvl in s["rank_learn_levels"]})
    write("Spells.lua", {
        "Spells": spells,
        "TrainerLevels": trainer_levels,
        "KeySpells": key,
        "TalentSpells": merged(data, "talent_and_other_spell_ids"),
    }, src, files)

    write("Quests.lua", {
        # Class quests (reminders); racials feed the rotation's availability check.
        "Quests": merged(data, "quests"),
        "Racials": merged(data, "racials"),
    }, src, files)

    priorities = {}
    conversions = None
    for p in data.get("stat_priority", []):
        if p["spec"] == "Conversions":
            txt = p["priority"]
            m_mana = re.search(r"1 Int = ([\d.]+) mana", txt)
            m_crit = re.search(r"([\d.]+) Int = 1% spell crit", txt)
            m_spi = re.search(r"Spirit/(\d+)", str(rot.get("mana", "")))
            if m_mana and m_crit and m_spi:
                conversions = dict(p, int_mana=float(m_mana.group(1)), int_per_crit=float(m_crit.group(1)),
                                   spirit_divisor=int(m_spi.group(1)))
            continue
        priorities[p["spec"]] = {"keys": parse_priority(p["priority"]), "text": p["priority"],
                                 "source_url": p["source_url"], "checked": p["checked"]}

    # Gear: only the stat weights behind the tooltip upgrade tips and bag glow.
    # Gear lists by bracket moved to the website (research/TRIM-PLAN.md).
    write("Gear.lua", {
        "StatPriority": priorities,
        "StatConversions": conversions,
    }, src, files)

    # Rogue additions: poisons, pockets, boxes, Lockpicking, bags, gold, weapon
    # skills, supplies (feed the Rogue bar, Pockets & Locks, Poisons, Gold, Bags).
    def coords(rows):
        out = []
        for r in rows:
            r = dict(r)
            c = r.get("coords")
            if isinstance(c, str):
                m = re.match(r"^\s*([\d.]+)\s*,\s*([\d.]+)\s*$", c)
                r["coords"] = [float(m.group(1)), float(m.group(2))] if m else None
                if not m:
                    r["coords_text"] = c
            out.append(r)
        return out
    write("Rogue.lua", {
        "Poisons": merged(data, "poisons"),
        "PoisonRules": data.get("poison_rules"),
        "PickpocketTargets": coords(merged(data, "pickpocket_targets")),
        "Junkboxes": merged(data, "junkboxes"),
        "Lockboxes": merged(data, "lockboxes"),
        "LockpickRules": data.get("lockpick_rules"),
        "LockpickRoute": coords(merged(data, "lockpick_route")),
        "RogueSupplies": merged(data, "rogue_supplies"),
    }, src, files)

    write("Notes.lua", {
        # Parts write gaps as {gap} or {topic, detail}; the addon reads `gap`.
        "Gaps": [dict(g, gap=g.get("gap") or ": ".join(x for x in (g.get("topic"), g.get("detail")) if x)) for g in merged(data, "gaps")],
        "Conflicts": merged(data, "conflicts"),
    }, src, files)

    # Learn the Rogue moved to the website; only the rotation priorities (HUD hint) ship.
    if learn is not None:
        write("Play.lua", {"Play": {"rotation": learn.get("rotation")}}, "content/learn.json (rotation only)", files)
    else:
        files["Play.lua"] = HEADER.format(inputs="(content/learn.json missing)") + "\nns.Data.Play = nil\n"
    return files


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true", help="fail if generated files are out of date")
    ap.add_argument("--data", type=Path, default=RESEARCH)
    ap.add_argument("--learn", type=Path, default=LEARN)
    ap.add_argument("--talents", type=Path, default=TALENTS)
    ap.add_argument("--out", type=Path, default=OUT)
    args = ap.parse_args()

    data = json.loads(args.data.read_text(encoding="utf-8"))
    learn = json.loads(args.learn.read_text(encoding="utf-8")) if args.learn.exists() else None
    talents = json.loads(args.talents.read_text(encoding="utf-8")) if args.talents.exists() else None
    sources = json.loads(ITEM_SOURCES.read_text(encoding="utf-8")) if ITEM_SOURCES.exists() else None
    # Older calculator versions used by published build links (talents_rogue_<version>.json).
    trees_by_version = {}
    for extra in sorted(args.talents.parent.glob("talents_rogue*.json")):
        t = json.loads(extra.read_text(encoding="utf-8"))
        trees_by_version[t["version"]] = t["trees"]
    files = build(data, learn, talents, sources, trees_by_version)

    args.out.mkdir(parents=True, exist_ok=True)
    stale = []
    for name, body in files.items():
        path = args.out / name
        if path.exists() and path.read_text(encoding="utf-8") == body:
            continue
        stale.append(name)
        if not args.check:
            path.write_text(body, encoding="utf-8")
    if args.check:
        if stale:
            print("stale:", ", ".join(stale))
            return 1
        print("Data/*.lua up to date")
        return 0
    print(f"wrote {len(stale)} file(s): {', '.join(stale) or 'none changed'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
