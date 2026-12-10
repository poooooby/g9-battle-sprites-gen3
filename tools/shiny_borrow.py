#!/usr/bin/env python3
"""
Shiny sheets for species whose art has none (WoobleDex's Generation X starters), borrowed
from a similarly coloured starter's own shiny.

The reference's normal and shiny front sheets hold the same frames, so pixel by pixel they
give each of its colours' shiny colour. Each colour of the new art is matched to the
nearest of those (CIELAB) and moved as that one moves in its shiny: lightness by the same
amount, chroma by the same ratio, hue by the same turn (in LCh). The new art keeps its own
shading, and every colour maps to one colour, so the shiny is the same animation recoloured,
as tools/build_numbers.py needs. Deterministic.

Used by tools/build_atlas.py (SHINY_FROM); run alone to preview:
  python tools/shiny_borrow.py <sheet.png> <REFERENCE> <out.png> [--sheets <DBK pack>/assets]
"""

from __future__ import annotations

import argparse
import math
from collections import Counter, defaultdict
from pathlib import Path

from PIL import Image

MIN_PIXELS = 40          # a reference colour seen less than this (stray pixels) is not matched
WHITE = (0.95047, 1.0, 1.08883)


def _lin(u: float) -> float:
    u /= 255
    return ((u + 0.055) / 1.055) ** 2.4 if u > 0.04045 else u / 12.92


def _unlin(u: float) -> int:
    u = max(0.0, min(1.0, u))
    u = 12.92 * u if u <= 0.0031308 else 1.055 * u ** (1 / 2.4) - 0.055
    return max(0, min(255, round(u * 255)))


def lab(c: tuple[int, int, int]) -> tuple[float, float, float]:
    r, g, b = (_lin(x) for x in c[:3])
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / WHITE[0]
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / WHITE[2]

    def f(t: float) -> float:
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    return 116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z))


def from_lab(L: float, a: float, b: float) -> tuple[int, int, int]:
    fy = (L + 16) / 116
    fx, fz = fy + a / 500, fy - b / 200

    def inv(t: float) -> float:
        return t ** 3 if t ** 3 > 0.008856 else (t - 16 / 116) / 7.787
    x, y, z = inv(fx) * WHITE[0], inv(fy), inv(fz) * WHITE[2]
    return (_unlin(3.2406 * x - 1.5372 * y - 0.4986 * z),
            _unlin(-0.9689 * x + 1.8758 * y + 0.0415 * z),
            _unlin(0.0557 * x - 0.2040 * y + 1.0570 * z))


def lch(c: tuple[int, int, int]) -> tuple[float, float, float]:
    L, a, b = lab(c)
    return L, math.hypot(a, b), math.degrees(math.atan2(b, a))


def from_lch(L: float, C: float, h: float) -> tuple[int, int, int]:
    return from_lab(L, C * math.cos(math.radians(h)), C * math.sin(math.radians(h)))


def reference_pairs(normal: Path, shiny: Path) -> dict[tuple[int, int, int], tuple[int, int, int]]:
    """Each colour of a reference's normal sheet -> the colour its shiny has there most often."""
    with Image.open(normal) as a, Image.open(shiny) as b:
        n, s = a.convert("RGBA"), b.convert("RGBA")
    if n.size != s.size:
        raise SystemExit(f"{normal.name}: the normal and shiny sheets differ in size")
    seen: dict[tuple, Counter] = defaultdict(Counter)
    for p, q in zip(n.getdata(), s.getdata()):
        if p[3] > 0:
            seen[p[:3]][q[:3]] += 1
    return {c: cnt.most_common(1)[0][0] for c, cnt in seen.items() if sum(cnt.values()) >= MIN_PIXELS}


def borrower(pairs: dict):
    """colour -> its shiny colour, moved as its nearest reference colour moves."""
    keys = sorted((c, lab(c)) for c in pairs)

    def shiny(c: tuple[int, int, int]) -> tuple[int, int, int]:
        target = lab(c)
        n = min(keys, key=lambda k: (math.dist(k[1], target), k[0]))[0]
        ln, cn, hn = lch(n)
        ls, cs, hs = lch(pairs[n])
        L, C, h = lch(c)
        if cn > 8:                     # a coloured reference: the same ratio and hue turn
            C2, h2 = C * cs / cn, h + (hs - hn)
        else:                          # a grey one has no hue to turn: take the shiny's
            C2, h2 = C + (cs - cn), hs
        return from_lch(max(0.0, min(100.0, L + ls - ln)), max(0.0, C2), h2)
    return shiny


def recolour(img: Image.Image, shiny, memo: dict | None = None) -> Image.Image:
    """`img` (RGBA) with every visible colour replaced by shiny(colour); alpha kept."""
    memo = {} if memo is None else memo
    out = img.convert("RGBA").copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] == 0:
                continue
            if p[:3] not in memo:
                memo[p[:3]] = shiny(p[:3])
            px[x, y] = memo[p[:3]] + (p[3],)
    return out


def borrowed_shiny(sheet: Path, reference: str, sheets: Path, memo: dict | None = None) -> Image.Image:
    """`sheet` in `reference`'s shiny colouring (the DBK pack's front / front_shiny sheets)."""
    pairs = reference_pairs(sheets / "front" / f"{reference}.png", sheets / "front_shiny" / f"{reference}.png")
    with Image.open(sheet) as im:
        return recolour(im, borrower(pairs), memo)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("sheet", type=Path)
    ap.add_argument("reference")
    ap.add_argument("out", type=Path)
    ap.add_argument("--sheets", type=Path, default=Path(__file__).resolve().parents[2] / "g9-battle-sprites" / "assets")
    args = ap.parse_args()
    borrowed_shiny(args.sheet, args.reference, args.sheets).save(args.out)


if __name__ == "__main__":
    main()
