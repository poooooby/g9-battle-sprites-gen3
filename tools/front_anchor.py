#!/usr/bin/env python3
"""
Finds the enemy front sprites whose feet land below the platform centre and writes how far
to raise each one: tools/front_anchor.json, which tools/build_atlas.py adds into the front cells'
drop (`fy`), so it applies with and without gen3-hd-sprites.

Where a front pic's feet land on screen (game pixels from the top), singles:
    feet = 72 + FRONT_OFFSET[slot] - ELEVATION[slot] - gap
72 is the enemy pic box's bottom (the spot is (176, 40), the box is 64 tall centred on it);
FRONT_OFFSET / ELEVATION are the engine's per-species tables (pret gMonFrontPicCoords and
gEnemyMonElevation, src/core/game3/battle/pic_coords.lua), which were tuned for the game's own
art and apply to any art drawn for a Gen 1-3 slot; Gen 4-9 slots have none. `gap` is how many
empty rows our art leaves below the creature in its resting pose: the frames of the kept animation
most alike, the pose it keeps coming back to (tools/front_pose.py), at their median bottom.

Anything whose feet are lower than --line (default 66, the platform's centre) is raised to it;
higher ones (flyers, floaters) are left alone.

  python tools/front_anchor.py report
  python tools/front_anchor.py write
  python tools/front_anchor.py report --only HORSEA GEODUDE
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path


sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_atlas as ba  # noqa: E402
import front_pose as fp  # noqa: E402

ROOT = ba.ROOT
BOX_BOTTOM = 72


def read_pic_coords(path: Path) -> tuple[dict[int, int], dict[int, int]]:
    """(front offsets, elevations) per internal species id from the engine's pic_coords.lua."""
    lines = path.read_text(encoding="utf-8").split("\n")
    marks = {}
    for i, line in enumerate(lines):
        m = re.match(r"^  (front|back|elev) = \{", line)
        if m and m.group(1) not in marks:
            marks[m.group(1)] = i
    order = sorted(marks.items(), key=lambda kv: kv[1])
    spans = {name: (start, order[k + 1][1] if k + 1 < len(order) else len(lines))
             for k, (name, start) in enumerate(order)}

    def table(name):
        out = {}
        a, b = spans[name]
        for line in lines[a:b]:
            m = re.match(r"\s*\[(\d+)\]\s*=\s*(-?\d+)", line)
            if m:
                out[int(m.group(1))] = int(m.group(2))
        return out

    return table("front"), table("elev")


def index_slots(path: Path) -> dict[str, int]:
    """species id -> engine slot, from the generated atlas index."""
    out = {}
    for line in path.read_text(encoding="utf-8").split("\n"):
        m = re.match(r'\s+\["(\w+)"\] = \{ dex = \d+, slot = (\d+),', line)
        if m:
            out[m.group(1)] = int(m.group(2))
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=("report", "write"))
    ba.add_source_args(ap)
    ap.add_argument("--pic-coords", type=Path, default=ROOT.parent.parent / "gen1recomp" / "src" / "core" / "game3"
                    / "battle" / "pic_coords.lua")
    ap.add_argument("--index", type=Path, default=ROOT / "data" / "atlas_index.lua")
    ap.add_argument("--trims", type=Path, default=ROOT / "tools" / "loop_trims.json")
    ap.add_argument("--line", type=int, default=66, help="the feet line, px from the top (default 66)")
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--out", type=Path, default=ROOT / "tools" / "front_anchor.json")
    args = ap.parse_args()

    front, elev = read_pic_coords(args.pic_coords)
    slots = index_slots(args.index)
    trims = json.loads(args.trims.read_text(encoding="utf-8")) if args.trims.exists() else {}
    dbk, species = ba.battle_species(args)
    moves: dict[str, int] = {}
    rows = []
    for _dex, sid in species:
        stem, slot = dbk.get(sid), slots.get(sid)
        if stem is None or slot is None or (args.only and sid not in args.only):
            continue
        sheet = ba.sheet_path(args, dbk, sid, "front")
        if sheet is None:
            continue
        rest = fp.rest_gap(sheet, trims.get(sid, {}).get("front"))
        if rest is None:
            continue
        gap = rest[0]
        feet = BOX_BOTTOM + front.get(slot, 0) - elev.get(slot, 0) - gap + ba.FRONT_DROP.get(sid, 0)
        dy = args.line - feet if feet > args.line else 0
        rows.append((sid, slot, front.get(slot, 0), elev.get(slot, 0), gap, feet, dy))
        if dy:
            moves[sid] = dy

    low = [r for r in rows if r[6]]
    print(f"{len(rows)} front sprites; {len(low)} land below y={args.line} and are raised "
          f"(median raise {sorted(r[6] for r in low)[len(low) // 2] if low else 0} px)")
    print("\n  species                   slot  y_off  elev  gap  feet y  raise")
    shown = [r for r in rows if (args.only and r[0] in args.only)] or sorted(low, key=lambda r: r[6])[:14]
    for r in shown:
        print(f"  {r[0]:<24} {r[1]:>5} {r[2]:>6} {r[3]:>5} {r[4]:>4} {r[5]:>7} {r[6]:>6}")

    if args.command == "write":
        # species id -> px to move (negative = up); rebuild the atlas after writing
        args.out.write_text(json.dumps(moves, indent=1, sort_keys=True) + "\n", encoding="utf-8")
        print(f"\nwrote {args.out} ({len(moves)} species)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
