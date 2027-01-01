#!/usr/bin/env python3
"""
Build g9-battle-sprites-gen3's atlases: gen 4-9 species only (National Dex
#387-1025), packed from the DBK sprite sheets and the party icon atlas.

Inputs (defaults are the layouts of the two local checkouts):
  --sheets DIR   the DBK pack's per-species sheets: DIR/{front,front_shiny,
                 back,back_shiny}/<STEM>.png, one horizontal strip of frames
                 per sheet, frame height == sheet height
  --payload DIR  national_dex_gen3's data/species (id + dex per species)
  --dbk FILE     data/dbk_data.lua  (species id -> sheet stem)
  --icons-dir DIR  the pack's Icons folder: one PNG per icon, two frames side by side

Outputs (under the mod root, --out):
  assets/atlas/battle_<variant>_<n>.png      pages of at most 4096x4096 holding blocks of
                                             uniform cells; variant: front, front_shiny,
                                             back, back_shiny
  assets/atlas/party_icons_<page>.png        32x32 cells, two frames per icon
  data/atlas_index.lua                       species id -> atlas cells

Battle frames are brought down to the game's pixel grid (see art_pixel):
nearest-neighbour, one art pixel -> one game pixel. Icons are copied as-is.
Output is deterministic (sorted input, fixed shelf
packing, no PNG metadata), so a rebuild produces identical bytes.

Usage:
  python tools/build_atlas.py --sheets ../../g9-battle-sprites/assets \
      --payload ../national_dex_gen3/data/species --dbk ../../g9-battle-sprites/data/dbk_data.lua \
      --icons ../../g9-battle-sprites/data/icon_data.lua \
      --icon-atlas ../../g9-battle-sprites/assets/icons/party_icons.png
"""

from __future__ import annotations

import argparse
import glob
import json
import os
import re
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import front_pose as fp  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
FIRST_DEX, LAST_DEX = 387, 1025
SLOT_OFFSET = 64        # slot = dex + 64, as national_dex_gen3 registers the base species
PAGE_SIZE = 4096          # max atlas edge; a page fills shelf by shelf, then a new page
VARIANTS = ["front", "front_shiny", "back", "back_shiny"]
BLOCK_MAX = 2048          # tallest block, so blocks pack tightly into pages
BACK_VARIANTS = ("back", "back_shiny")

# Sheets of the DBK pack that the pack's own species map (dbk_data.lua) names wrongly or not
# at all, by their id in national_dex_gen3: Flabebe, Floette and Florges keep their colours in
# _1.._4 (yellow, orange, blue, white; the base is red), Eternal Floette is _6 (_5 is the
# Mega), the east-sea Shellos and Gastrodon are _1, Galarian Darmanitan (Standard) is _2 (the
# pack's _1 is Zen Mode, which dbk_data.lua maps all three Darmanitan forms to), and Alcremie's
# nine creams are blocks of seven sheets, one per sweet (ALCREMIE, then _1.._62): each cream
# uses the first sheet of its block, the Strawberry Sweet. Checked by eye against the sheets.
STEM_OVERRIDES = {
    "FLOETTE_ETERNAL": "FLOETTE_6",
    "DARMANITAN_GALAR_STANDARD": "DARMANITAN_2",
    "SHELLOS_EAST": "SHELLOS_1", "GASTRODON_EAST": "GASTRODON_1",
    **{f"ALCREMIE_{cream}": f"ALCREMIE_{7 * k}"
       for k, cream in enumerate(("RUBY_CREAM", "MATCHA_CREAM", "MINT_CREAM", "LEMON_CREAM",
                                  "SALTED_CREAM", "RUBY_SWIRL", "CARAMEL_SWIRL", "RAINBOW_SWIRL"), 1)},
    **{f"{base}_{color}": f"{base}_{n}"
       for base in ("FLABEBE", "FLOETTE", "FLORGES")
       for n, color in enumerate(("YELLOW", "ORANGE", "BLUE", "WHITE"), 1)},
    # the forms a Pokemon changes into (national_dex_gen3 slots 1218+): the pack's _3 is
    # Galarian Zen Mode, and its map has no Sunshine Cherrim (_1)
    "DARMANITAN_GALAR_ZEN": "DARMANITAN_3",
    "CHERRIM_SUNSHINE": "CHERRIM_1",
    # the forms that follow the world (slots 1270+): Burmy's cloaks, the seasons, Furfrou's trims
    "BURMY_SANDY": "BURMY_1", "BURMY_TRASH": "BURMY_2",
    "GRENINJA_ASH": "GRENINJA_2",            # (the pack's _3 is its Mega)
    **{f"{base}_{season}": f"{base}_{n}"
       for base in ("DEERLING", "SAWSBUCK")
       for n, season in enumerate(("SUMMER", "AUTUMN", "WINTER"), 1)},
    **{f"FURFROU_{trim}": f"FURFROU_{n}"
       for n, trim in enumerate(("HEART", "STAR", "DIAMOND", "DEBUTANTE", "MATRON", "DANDY", "LA_REINE",
                                 "KABUKI", "PHARAOH"), 1)},
    # the battle gimmicks' forms (slots 1310+): the pack's map gives Mega Floette _2 (the orange
    # flower) and has no Terastal Ogerpon (_4.._7: teal, then the masks in _1.._3's order)
    "FLOETTE_MEGA": "FLOETTE_5",
    "OGERPON_TERA": "OGERPON_4", "OGERPON_WELLSPRING_MASK_TERA": "OGERPON_5",
    "OGERPON_HEARTHFLAME_MASK_TERA": "OGERPON_6", "OGERPON_CORNERSTONE_MASK_TERA": "OGERPON_7",
    # the looks a Pokemon is born with (slots 1415+, WoobleDex 1.27.0): Vivillon's sheets run
    # alphabetically from Archipelago (the plain sheet) to Sun, then Tundra, Fancy, Poke Ball, so
    # WoobleDex's base Vivillon (Meadow) is _8; Active Xerneas _1, Spiky-eared Pichu _2; and
    # Alcremie's sheets are 7 x cream + sweet (Vanilla first; Strawberry, Berry, Love, Star,
    # Clover, Flower, Ribbon)
    "VIVILLON": "VIVILLON_8", "VIVILLON_ARCHIPELAGO": "VIVILLON",
    **{f"VIVILLON_{pattern}": f"VIVILLON_{n}"
       for n, pattern in enumerate(("CONTINENTAL", "ELEGANT", "GARDEN", "HIGH_PLAINS", "ICY_SNOW", "JUNGLE",
                                    "MARINE", None, "MODERN", "MONSOON", "OCEAN", "POLAR", "RIVER",
                                    "SANDSTORM", "SAVANNA", "SUN", "TUNDRA", "FANCY", "POKE_BALL"), 1)
       if pattern},
    "XERNEAS_ACTIVE": "XERNEAS_1",
    "PICHU_SPIKY_EARED": "PICHU_2",
    **{"ALCREMIE" + (f"_{cream}" if cream else "") + f"_{sweet}_SWEET": f"ALCREMIE_{7 * k + j}"
       for k, cream in enumerate((None, "RUBY_CREAM", "MATCHA_CREAM", "MINT_CREAM", "LEMON_CREAM",
                                  "SALTED_CREAM", "RUBY_SWIRL", "CARAMEL_SWIRL", "RAINBOW_SWIRL"))
       for j, sweet in enumerate(("STRAWBERRY", "BERRY", "LOVE", "STAR", "CLOVER", "FLOWER", "RIBBON"))
       if j > 0},
}

# Party icons live in their own folder (the Gen 9 Pack's Icons/), numbered like the sheets for
# most species but not all, and one file is spelt in lower case. A form's icon is its sheet's
# stem unless listed here: Basculin's icons run red, blue, white (_1 = blue, _2 = white-striped;
# the sheets run base = white-striped, _2 = red, _3 = blue).
ICON_STEMS = {
    "BASCULIN_WHITE_STRIPED": "BASCULIN_2",
    "BASCULEGION_FEMALE": "BASCULEGION_female",
    "NIDORAN_F": "NIDORANfE",
    "NIDORAN_M": "NIDORANmA",
}

# Pokemon whose female looks different but is the same species here (national_dex_gen3 keeps
# their stats): female id -> species id. Their sheets are packed under the female id and the
# runtime picks them by the Pokemon's gender.
FEMALE_SHEETS = {"MEOWSTIC_FEMALE": "MEOWSTIC", "OINKOLOGNE_FEMALE": "OINKOLOGNE"}

# Flying or floating by the pack's dbk_float.lua (made from types and abilities), but drawn
# standing: never lifted on Red to Crystal. Picked by eye, one by one (2026-11-23).
FLOAT_STANDS = {
    "CHARIZARD", "PIDGEY", "PIDGEOT", "SPEAROW", "ARTICUNO", "DRAGONITE", "GENGAR", "SCYTHER",
    "HOOTHOOT", "NOCTOWL", "LEDYBA", "TOGETIC", "NATU", "XATU", "MURKROW", "TAILLOW", "SWELLOW",
    "SABLEYE", "VIBRAVA", "BANETTE", "DUSCLOPS", "TROPIUS", "SALAMENCE", "METAGROSS", "DEOXYS",
    "STARLY", "STARAVIA", "STARAPTOR", "HONCHKROW", "CHINGLING", "SPIRITOMB", "CARNIVINE",
    "MANTYKE", "DUSKNOIR", "GIRATINA", "GIRATINA_ORIGIN", "SHAYMIN", "SHAYMIN_SKY", "CHATOT",
    "PIDOVE", "TRANQUILL", "UNFEZANT", "DUCKLETT", "SWANNA", "KLINK", "KLANG", "KLINKLANG",
    "EELEKTRIK", "EELEKTROSS", "LITWICK", "GOLETT", "GOLURK", "RUFFLET", "VULLABY", "MANDIBUZZ",
    "TORNADUS_THERIAN", "FLETCHLING", "GOURGEIST", "GOURGEIST_SMALL", "GOURGEIST_LARGE",
    "GOURGEIST_SUPER", "DARTRIX", "PIKIPEK", "TRUMBEAK", "TOUCANNON", "ORICORIO", "ORICORIO_POM_POM",
    "ORICORIO_PAU", "ORICORIO_SENSU", "ROOKIDEE", "CORVIKNIGHT", "CRAMORANT", "CURSOLA",
    "ZAPDOS_GALAR", "ENAMORUS_THERIAN", "SQUAWKABILLY", "SLITHER_WING", "IRON_BUNDLE",
    "IRON_VALIANT", "IRON_LEAVES", "GOUGING_FIRE", "RAGING_BOLT", "IRON_CROWN",
}

# Floaters lifted by their own share of their height instead of the runtime's 35%
# (src/atlas.lua FLOAT_LIFT): written to the index as `fl = <share>`. Picked by eye (2026-11-23).
FLOAT_LIFTS = {
    # too high at 35%
    "GYARADOS": 0.10, "PORYGON": 0.10, "PORYGON2": 0.12, "METANG": 0.09, "GOLBAT": 0.23,
    "HAUNTER": 0.07, "KOFFING": 0.24, "ARTICUNO_GALAR": 0.22, "ZAPDOS": 0.22, "MOLTRES": 0.22,
    "MOLTRES_GALAR": 0.18, "CROBAT": 0.21, "SKIPLOOM": 0.24, "YANMA": 0.24, "PELIPPER": 0.18,
    "SOLROCK": 0.20, "BALTOY": 0.26, "BRONZONG": 0.18, "MAGNEZONE": 0.24,
    # too low at 35%
    "COMBEE": 0.57, "WOOBAT": 0.50, "TYNAMO": 0.78, "WATTREL": 0.49,
}
ICON_CELL = 32           # the engine's own menu icon size
ICON_FRAMES = 2


def read_species_ids(payload: Path) -> list[tuple[int, str]]:
    """(dex, id) for every payload record in FIRST_DEX..LAST_DEX, sorted."""
    recs = []
    for path in sorted(glob.glob(str(payload / "[0-9]*.lua"))):
        text = Path(path).read_text(encoding="utf-8")
        for block in re.split(r"\n  \{", text):
            i = re.search(r'\bid = "([^"]+)"', block)
            d = re.search(r"\bdex = (\d+)", block)
            if i and d and FIRST_DEX <= int(d.group(1)) <= LAST_DEX:
                recs.append((int(d.group(1)), i.group(1)))
    recs.sort()
    if len(recs) != LAST_DEX - FIRST_DEX + 1:
        raise SystemExit(f"payload has {len(recs)} species in #{FIRST_DEX}-{LAST_DEX}, expected "
                         f"{LAST_DEX - FIRST_DEX + 1}")
    return recs


# WoobleDex's species past #1025 (the Generation X starters, #1026+) are not in the DBK pack:
# their art is in a folder of its own (--gen10, 1SpriteReferences/gen10), in the pack's format
# (horizontal strips of square frames drawn at 2x). For a species id ID, by its lower-case name:
#   battle-sprites/sheets/<name>-battle-front.png, -back.png (and -front-shiny.png,
#   -back-shiny.png when there are shinies; without one the game shows the normal art)
#   party-icons/<name>-*.png: two frames side by side
# A species with none of these is left out. Their sheet "stem" in the dbk map is NEW_ART + name.
NEW_ART = "gen10:"
# A NEW_ART species with no shiny sheet of its own borrows a similarly coloured starter's shiny
# colouring (tools/shiny_borrow.py), picked from previews by the mod's author (2026-12-09). A whole
# line borrows its first stage's, so it evolves into the same shiny family (Combusken's own shift
# barely touched Brumpeak's yellows).
SHINY_FROM = {sid: ref for line, ref in ((("BROWT", "BRUMPEAK", "BUSHAWK"), "TORCHIC"),
                                         (("POMBON", "BONSHIN", "BARONGUARD"), "CHARMANDER"),
                                         (("GECQUA", "TAILASH", "SHENGONG"), "QUAXLY"))
              for sid in line}


def read_new_species(payload: Path) -> list[tuple[int, str, int]]:
    """(dex, id, slot) for every payload record past LAST_DEX (WoobleDex's own species, at slots
    of their own past the forms), sorted by dex."""
    recs = []
    for path in sorted(glob.glob(str(payload / "[0-9]*.lua"))):
        text = Path(path).read_text(encoding="utf-8")
        for block in re.split(r"\n  \{", text):
            i = re.search(r'\bid = "([^"]+)"', block)
            d = re.search(r"\bdex = (\d+)", block)
            s = re.search(r"\bslot = (\d+)", block)
            if i and d and s and int(d.group(1)) > LAST_DEX:
                recs.append((int(d.group(1)), i.group(1), int(s.group(1))))
    return sorted(recs)


def new_art_sheet(folder: Path, name: str, variant: str) -> Path:
    side = "back" if variant in BACK_VARIANTS else "front"
    shiny = "-shiny" if variant.endswith("_shiny") else ""
    return folder / "battle-sprites" / "sheets" / f"{name}-battle-{side}{shiny}.png"


def new_art_icon(folder: Path, name: str) -> Path | None:
    found = sorted((folder / "party-icons").glob(f"{name}-*.png"))
    return found[0] if found else None


def new_species_with_art(args) -> list[tuple[int, str, int]]:
    """The species past #1025 that have a battle sheet or an icon in --gen10."""
    out = []
    for dex, sid, slot in read_new_species(args.payload):
        name = sid.lower()
        if any(new_art_sheet(args.gen10, name, v).exists() for v in VARIANTS) or new_art_icon(args.gen10, name):
            out.append((dex, sid, slot))
    return out


def sheet_path(args, dbk: dict[str, str], sid: str, variant: str) -> Path | None:
    """A species' battle sheet for one variant, or None when there is none: the DBK pack's
    <sheets>/<variant>/<stem>.png, or for a NEW_ART species its sheet in --gen10."""
    stem = dbk.get(sid)
    if stem is None:
        return None
    if stem.startswith(NEW_ART):
        path = new_art_sheet(args.gen10, stem[len(NEW_ART):], variant)
    else:
        path = args.sheets / variant / f"{stem}.png"
    return path if path.exists() else None


def sheet_image(args, dbk: dict[str, str], sid: str, variant: str) -> Path | Image.Image | None:
    """sheet_path, and for a shiny variant of a SHINY_FROM species with no shiny sheet, its
    normal sheet in the borrowed shiny colouring (an image)."""
    path = sheet_path(args, dbk, sid, variant)
    if path is not None or not variant.endswith("_shiny") or sid not in SHINY_FROM:
        return path
    normal = sheet_path(args, dbk, sid, variant[:-len("_shiny")])
    if normal is None:
        return None
    import shiny_borrow  # noqa: E402 (tools/, on sys.path above)
    return shiny_borrow.borrowed_shiny(normal, SHINY_FROM[sid], args.sheets)


def read_heights(payload: Path, gen3_data: Path, slots: dict[str, int]) -> dict[str, int]:
    """Each species' height in decimetres, for gen3-hd-sprites' realism scaling: #387+ from
    national_dex_gen3's payload (dexEntry.height, from PokeAPI), Gen 1-3 from the cart's own
    Pokedex entries (pokedex/entries.lua, keyed by engine slot)."""
    out: dict[str, int] = {}
    for path in sorted(glob.glob(str(payload / "[0-9]*.lua"))):
        text = Path(path).read_text(encoding="utf-8")
        for block in re.split(r"\n  \{", text):
            i = re.search(r'\bid = "([^"]+)"', block)
            h = re.search(r"dexEntry = \{[^}]*\bheight = (\d+)", block)
            if i and h:
                out[i.group(1)] = int(h.group(1))
    # a form's own height (national_dex_gen3's forms.lua carries it): School Wishiwashi is
    # 8.2 m, not its base's 0.2 m
    forms = payload / "forms.lua"
    if forms.exists():
        for i, h in re.findall(r'\bid = "([^"]+)".*?\bheight = (\d+)', forms.read_text(encoding="utf-8")):
            if int(h) > 0:
                out[i] = int(h)
    entries = gen3_data / "pokedex" / "entries.lua"
    if entries.exists():
        pattern = r'^\s*\[(\d+)\] = \{ category = "[^"]*", height = (\d+)'
        by_slot = {int(a): int(b) for a, b in re.findall(pattern, entries.read_text(encoding="utf-8"), re.M)}
        for sid, slot in slots.items():
            if slot <= 411 and by_slot.get(slot):
                out.setdefault(sid, by_slot[slot])
    return out


# Gen 1-3 (#1-386) are not in national_dex_gen3's payload: they are the game's own species.
# Their names and the National Dex number of each internal species id come from the engine's
# extracted pokemon data (names.lua, national.lua), and their atlas slot is the internal id.
# Unown (#201) is drawn by the engine at one slot per letter (Pokemon.monPicSpecies): A at its
# own slot 201, B .. Z at SPECIES_UNOWN_B 413 .. 437, ! at 438 and ? at 439. national_dex_gen3
# keeps those cart slots (it only answers Unown's name for them). The pack has a sheet per
# letter, UNOWN (A) then UNOWN_1 .. UNOWN_27, in the order A .. Z, ?, ! (checked by eye: its
# _26 is the question mark, _27 the exclamation mark), so the last two swap.
GEN3_LAST_DEX = 386
GEN3_SKIP: set[int] = set()
UNOWN_DEX = 201
UNOWN_LETTERS = (
    [(f"UNOWN_{chr(ord('B') + n)}", f"UNOWN_{n + 1}", 413 + n) for n in range(25)]
    + [("UNOWN_EMARK", "UNOWN_27", 438), ("UNOWN_QMARK", "UNOWN_26", 439)]
)
STEM_OVERRIDES.update({sid: stem for sid, stem, _slot in UNOWN_LETTERS})
UNOWN_LETTER_IDS = {sid for sid, _stem, _slot in UNOWN_LETTERS}

# Castform in the sun, the rain and the snow: looks of one species that no engine gives a slot (they
# are asked for by a form number, 1 .. 3 in that order in every game). Their slots here are the
# atlas's own, past any engine's (src/hooks.lua LOOKS); the sheets are the dbk map's (_1 .. _3).
CASTFORM_DEX, CASTFORM_SLOT = 351, 385
CASTFORM_LOOKS = [("CASTFORM_SUNNY", 9001), ("CASTFORM_RAINY", 9002), ("CASTFORM_SNOWY", 9003)]
CASTFORM_LOOK_IDS = {sid for sid, _slot in CASTFORM_LOOKS}


def gen3_id(name: str) -> str:
    """The pack's id for an engine species name (NIDORAN♀ -> NIDORAN_F, MR. MIME -> MR_MIME)."""
    n = name.upper().replace("♀", "_F").replace("♂", "_M")
    n = re.sub(r"[.']", "", n)
    return re.sub(r"[\s\-]+", "_", n)


def read_gen3_species(data: Path) -> list[tuple[int, str, int]]:
    """(dex, id, internal slot) for National Dex #1-386, sorted by dex."""
    names = dict(re.findall(r'\[(\d+)\] = "([^"]*)"', (data / "names.lua").read_text(encoding="utf-8")))
    national = dict(re.findall(r"toNational\[(\d+)\] = (\d+)", (data / "national.lua").read_text(encoding="utf-8")))
    rows = []
    for slot, dex in national.items():
        slot, dex = int(slot), int(dex)
        if 1 <= dex <= GEN3_LAST_DEX and dex not in GEN3_SKIP and names.get(str(slot)):
            rows.append((dex, gen3_id(names[str(slot)]), slot))
    rows.sort()
    if len({d for d, _i, _s in rows}) != GEN3_LAST_DEX - len(GEN3_SKIP):
        raise SystemExit(f"{data} lists {len(rows)} species in #1-{GEN3_LAST_DEX}, expected "
                         f"{GEN3_LAST_DEX - len(GEN3_SKIP)}")
    # Unown's other letters, at the cart's letter slots (A is UNOWN itself, at 201)
    rows += [(UNOWN_DEX, sid, slot) for sid, _stem, slot in UNOWN_LETTERS]
    rows += [(CASTFORM_DEX, sid, slot) for sid, slot in CASTFORM_LOOKS]
    return rows


def read_forms(payload: Path) -> list[tuple[int, str, int, str]]:
    """(base dex, id, slot, base id) for each alternate form in national_dex_gen3's
    data/species/forms.lua (WORMADAM_SANDY, DARUMAKA_GALAR, ...), in slot order.
    A form is a species of its own in the engine but reports its base's dex."""
    path = payload / "forms.lua"
    if not path.exists():
        return []
    rows = []
    for block in re.split(r"\n  \{", path.read_text(encoding="utf-8")):
        i = re.search(r'id = "([^"]+)"', block)
        sl = re.search(r"slot = (\d+)", block)
        d = re.search(r"baseDex = (\d+)", block)
        b = re.search(r'baseSpecies = "([^"]+)"', block)
        if i and sl and d and b:
            rows.append((int(d.group(1)), i.group(1), int(sl.group(1)), b.group(1)))
    return sorted(rows, key=lambda r: r[2])


def read_map(path: Path, name: str) -> dict[str, str]:
    """The `["KEY"] = "VALUE"` pairs of one table in a generated Lua data file."""
    text = path.read_text(encoding="utf-8")
    section = re.search(rf"{name}\s*=\s*\{{(.*?)\n  \}}", text, re.S)
    body = section.group(1) if section else text
    return dict(re.findall(r'\["([^"]+)"\]\s*=\s*"([^"]+)"', body))


class Shelf:
    """Row-major shelf packer over pages of PAGE_SIZE. Items are placed in the
    order given (callers sort), so the layout is reproducible."""

    def __init__(self):
        self.pages: list[dict] = []   # {"img": Image, "x": int, "y": int, "shelfH": int}

    def place(self, w: int, h: int) -> tuple[int, int, int]:
        if w > PAGE_SIZE or h > PAGE_SIZE:
            raise SystemExit(f"a {w}x{h} sheet is larger than one {PAGE_SIZE}px page")
        if not self.pages:
            self._new_page()
        page = self.pages[-1]
        if page["x"] + w > PAGE_SIZE:            # start a new shelf
            page["y"] += page["shelfH"]
            page["x"], page["shelfH"] = 0, 0
        if page["y"] + h > PAGE_SIZE:            # start a new page
            self._new_page()
            page = self.pages[-1]
        x, y = page["x"], page["y"]
        page["x"] += w
        page["shelfH"] = max(page["shelfH"], h)
        return len(self.pages) - 1, x, y

    def _new_page(self):
        self.pages.append({"img": Image.new("RGBA", (PAGE_SIZE, PAGE_SIZE), (0, 0, 0, 0)),
                           "x": 0, "y": 0, "shelfH": 0})


def save(pages: list[dict], prefix: str, out_dir: Path, used_w: dict[int, int],
         used_h: dict[int, int]) -> list[str]:
    names = []
    for i, page in enumerate(pages):
        w = used_w.get(i, 0)
        h = used_h.get(i, 0)
        if w == 0 or h == 0:
            continue
        name = f"{prefix}_{i}.png"
        page["img"].crop((0, 0, w, h)).save(out_dir / name, optimize=True, compress_level=9)
        names.append(name)
    return names


def art_pixel(img: Image.Image) -> int:
    """Pixels per art pixel in a sheet: the most common run of identical
    horizontal pixels (>= 2), or 1 when the art has no runs. The DBK art is
    drawn at about 2x the game's pixel grid, so this is 2 for most sheets."""
    from collections import Counter
    w, h = img.size
    px = img.load()
    runs: Counter[int] = Counter()
    for y in range(0, h, 2):
        run = 1
        for x in range(1, w):
            if px[x, y] == px[x - 1, y]:
                run += 1
            else:
                if run >= 2:
                    runs[run] += 1
                run = 1
    if not runs:
        return 1
    return max(1, min(4, runs.most_common(1)[0][0]))


def creature_box(boxes: list[tuple[int, int, int, int]]) -> tuple[int, int, int, int] | None:
    """Where the creature sits in its frame, from its per-frame bounding boxes: the
    left / top edge are taken a little inside the extremes and the right / bottom
    from the middle, so a few exaggerated frames (a head flung upward, a wing
    flare) do not pull the anchor away from the pose it holds most of the time.
    A union over every frame did exactly that: Blacephalon's head swings 85 px, so
    anchoring its union box left the body below the box bottom in most frames."""
    if not boxes:
        return None

    def pct(values: list[int], p: float) -> int:
        ordered = sorted(values)
        return ordered[min(len(ordered) - 1, int(p * len(ordered)))]

    x0 = pct([b[0] for b in boxes], 0.25)
    y0 = pct([b[1] for b in boxes], 0.25)
    x1 = pct([b[2] for b in boxes], 0.75)
    y1 = pct([b[3] for b in boxes], 0.5)
    return (x0, y0, max(x1, x0 + 1), max(y1, y0 + 1))


# Front pics drawn lower than the frame's bottom edge puts them, in px, by species id: a tall front
# frame whose creature floats high (Noivern's) would otherwise stand above the top of the screen.
# Written to the front cells as `fy`. FRONT_DROP_MANUAL is set by hand; tools/front_drop.json
# (tools/front_feet.py --write) adds the grounded species whose art leaves them floating above the
# platform (Litten); a hand-set value wins.
FRONT_DROP_MANUAL = {"NOIVERN": 20}
_drop_file = ROOT / "tools" / "front_drop.json"
FRONT_DROP = {**(json.loads(_drop_file.read_text(encoding="utf-8")) if _drop_file.exists() else {}),
              **FRONT_DROP_MANUAL}
# The raise of the front sprites whose feet would rest below the platform centre
# (tools/front_anchor.py -> tools/front_anchor.json, worked out from FRONT_DROP's positions).
_raise_file = ROOT / "tools" / "front_anchor.json"
FRONT_RAISE = json.loads(_raise_file.read_text(encoding="utf-8")) if _raise_file.exists() else {}
# Hand nudges, in px (positive = down), on top of the drop and the raise: the species whose
# animation still dips into the player's health box or sits off (tools/front_feet.py --dips).
FRONT_NUDGE = {
    "GLIMMET": -6, "TADBULB": -8, "CHI_YU": -4, "KYOGRE": -4, "IGGLYBUFF": -4, "KINGDRA": 4,
    "TERAPAGOS": -1,  # lowered onto the line (front_drop.json), its stomp dipped into the HP box
}
# Heights judged by eye one by one on the battle screen (px, positive = down), on top of the drop
# and the raise: tools/front_hand.json. First the flyers and floaters: tools/front_anchor.py raises
# anything resting below the platform centre onto it, flyers too, so hovering species ended up
# standing on the pad.
_hand_file = ROOT / "tools" / "front_hand.json"
FRONT_HAND = json.loads(_hand_file.read_text(encoding="utf-8")) if _hand_file.exists() else {}
# The same for the backs (tools/back_hand.json, px, positive = down): added to the back cell's
# feet line `bfl`, so the Pokemon moves by it at any size.
_back_hand_file = ROOT / "tools" / "back_hand.json"
BACK_HAND = json.loads(_back_hand_file.read_text(encoding="utf-8")) if _back_hand_file.exists() else {}


def hand_px(table: dict, sid: str) -> int:
    """A hand-judged height: the species' own, else (a female sheet) its species'."""
    return int(table.get(sid, table.get(FEMALE_SHEETS.get(sid, ""), 0)))


def front_fy(sid: str) -> int:
    """The front cell's whole drop: FRONT_DROP + FRONT_RAISE + FRONT_NUDGE + FRONT_HAND (0 = none)."""
    return int(FRONT_DROP.get(sid, 0) + FRONT_RAISE.get(sid, 0) + FRONT_NUDGE.get(sid, 0)
               + hand_px(FRONT_HAND, sid))


def trim_window(trims: dict, sid: str, variant: str, frames: int) -> tuple[int, int] | None:
    """(start, count) of the frames to keep for `sid`, from tools/trim_loops.py, or None.
    A shiny sheet uses its normal sheet's window; one that no longer matches is ignored."""
    side = "back" if variant in BACK_VARIANTS else "front"
    win = trims.get(sid, {}).get(side)
    if not win:
        return None
    start, count = int(win[0]), int(win[1])
    return (start, count) if 0 <= start and count >= 1 and start + count <= frames else None


# The player's back pic stands on its feet like the enemy's front: its resting pose's bottom on
# the middle of the player's pad, y 119. The fronts stand on the enemy pad's middle (y 66), and
# the player's pad is the same oval 53 px lower (gen3-hd-sprites src/pads.lua), so a little of the
# feet is under the text box (its top is y 112), as on the cart. In box rows, on FireRed /
# LeafGreen / Emerald, whose pic centre is y 84 + the engine's per-species offset
# (battle/ui.lua battler_sprite_center), that is row 67 - offset; Ruby / Sapphire draw it 4 px
# higher and the runtime adds those 4 back (src/atlas.lua backShift). gen3-hd-sprites' Battle Fit
# zooms the scene out about the text box's top, so a tall back still fits.
BACK_FEET_ROW = 67
# the most a back is scaled to match its front's size (`bn`): a pose that differs a lot between
# the two sheets (lying down from the front, rearing up from behind) is not taken at face value
BACK_NORM_LIMITS = (0.67, 1.5)
ENGINE_PIC_COORDS = ROOT.parent.parent / "gen1recomp" / "src" / "core" / "game3" / "battle" / "pic_coords.lua"


def back_offsets(path: Path) -> dict[int, int]:
    """The engine's per-species vertical offset of the player's back pic (pic_coords.lua `back`)."""
    if not path.exists():
        return {}
    text = path.read_text(encoding="utf-8")
    m = re.search(r"^  back = \{(.*?)^  \},", text, re.S | re.M)
    out = {int(a): int(b) for a, b in re.findall(r"\[(\d+)\]\s*=\s*(-?\d+)", m.group(1))} if m else {}
    # Castform's is not read from there: the engine has a table of its own for its four looks, all 0
    # (battle/ui.lua CASTFORM_BACK_Y)
    out.pop(CASTFORM_SLOT, None)
    return out


def build_battle(find, species: list[tuple[int, str]],
                 out_dir: Path, index: dict[str, dict], trims: dict | None = None,
                 back_lines: dict | None = None) -> None:
    """Battle frames are grouped by their game-pixel frame size. A group is cut
    into blocks of uniform fs x fs cells (a species' frames stay together in
    one block), and the blocks of every size are shelf-packed onto shared pages
    of at most PAGE_SIZE x PAGE_SIZE, per variant. A cell records its block's
    origin: frame n of a species is cell start + n, at
    (ox + (start + n) % cols * fs, oy + (start + n) // cols * fs) on page `sheet`.
    `find(sid, variant)`: the species' sheet for that variant, or None (sheet_path)."""
    # each species' resting body height on its front sheet: a back is normalised to it (`bn`)
    front_h: dict[str, int] = {}
    for variant in VARIANTS:
        groups: dict[int, list[tuple[int, str, Image.Image, int]]] = {}
        for _dex, sid in species:
            path = find(sid, variant)
            if path is None:
                continue
            if isinstance(path, Image.Image):
                img = path.convert("RGBA")
            else:
                with Image.open(path) as im:
                    img = im.convert("RGBA")
            if sid in FEW_COLOURS:
                img = few_colours(img, FEW_COLOURS[sid])
            # true size: every frame keeps its source pixels; the runtime
            # shrinks only what does not fit the box
            fs = img.height
            frames = max(1, round(img.width / fs))
            win = trim_window(trims or {}, sid, variant, frames)
            if win:
                # a long animation trimmed to a window that loops (tools/trim_loops.py)
                img = img.crop((win[0] * fs, 0, (win[0] + win[1]) * fs, fs))
                frames = win[1]
            groups.setdefault(fs, []).append((_dex, sid, img, frames))

        # cut each size group into blocks
        blocks = []   # (fs, cols, rows, members)
        for fs in sorted(groups):
            cols = max(1, PAGE_SIZE // fs)
            capacity = cols * max(1, BLOCK_MAX // fs)
            cur: list[tuple] = []
            used = 0
            for m in groups[fs]:
                if m[3] > capacity:
                    raise SystemExit(f"{m[1]} has {m[3]} frames, more than one {fs}px block holds")
                if used + m[3] > capacity:
                    blocks.append((fs, cols, cur))
                    cur, used = [], 0
                cur.append(m)
                used += m[3]
            if cur:
                blocks.append((fs, cols, cur))

        def dims(blk):
            fs, cols, members = blk
            total = sum(m[3] for m in members)
            c = min(cols, total)
            return fs, c, -(-total // c)

        # tallest first keeps the shelves tight; ties break on fs so it is stable
        blocks.sort(key=lambda blk: (-dims(blk)[0] * dims(blk)[2], dims(blk)[0], dims(blk)[1]))
        shelf = Shelf()
        used_w: dict[int, int] = {}
        used_h: dict[int, int] = {}
        for blk in blocks:
            fs, pcols, rows = dims(blk)
            w, h = pcols * fs, rows * fs
            page, ox, oy = shelf.place(w, h)
            used_w[page] = max(used_w.get(page, 0), ox + w)
            used_h[page] = max(used_h.get(page, 0), oy + h)
            canvas = shelf.pages[page]["img"]
            start = 0
            for _dex, sid, img, frames in blk[2]:
                boxes = []
                for n in range(frames):
                    frame = img.crop((n * fs, 0, min((n + 1) * fs, img.width), fs))
                    k = start + n
                    canvas.paste(frame, (ox + (k % pcols) * fs, oy + (k // pcols) * fs))
                    bb = frame.getbbox()
                    if bb:
                        boxes.append(bb)
                # the body is the FIRST frame's box: a head or wing flung out later in the
                # animation is not what the creature is anchored on (Blacephalon's head)
                first = img.crop((0, 0, fs, fs)).getbbox()
                box = first or creature_box(boxes)
                extent = (min(b[0] for b in boxes), min(b[1] for b in boxes),
                          max(b[2] for b in boxes), max(b[3] for b in boxes)) if boxes else None
                cell = {"sheet": page, "start": start, "fs": fs, "cols": pcols, "frames": frames,
                        "ox": ox, "oy": oy}
                if variant in BACK_VARIANTS and box:
                    # where the creature sits inside its frame (see creature_box), so the
                    # runtime can anchor on it rather than on the frame's empty margins
                    cell.update({"cx0": box[0], "cy0": box[1], "cx1": box[2], "cy1": box[3],
                                 "ux0": extent[0], "uy0": extent[1], "ux1": extent[2], "uy1": extent[3]})
                    # stood on its feet like the fronts: its resting pose's bottom row (the
                    # frames most alike, tools/front_pose.py) goes on the player's feet line
                    kept = [img.crop((n * fs, 0, (n + 1) * fs, fs)) for n in range(frames)]
                    rest = fp.rest_bottom(kept)
                    if rest is not None:
                        cell["bfr"] = int(rest)
                        line = int((back_lines or {}).get(sid, BACK_FEET_ROW))
                        cell["bfl"] = line + hand_px(BACK_HAND, sid)
                        if line != BACK_FEET_ROW:     # (a game without that offset adds it back)
                            cell["byo"] = BACK_FEET_ROW - line
                    # the back art's size against the same species' front art (resting body
                    # heights): gen3-hd-sprites draws the back at this scale so a Pokemon is the same
                    # size from both sides, before realism and perspective (BACK_NORM_LIMITS)
                    bh = fp.rest_height(kept)
                    if bh and front_h.get(sid):
                        lo, hi = BACK_NORM_LIMITS
                        cell["bn"] = round(min(hi, max(lo, front_h[sid] / bh)), 3)
                if variant not in BACK_VARIANTS and extent:
                    # the union of the art over the whole animation: its first row is what
                    # gen3-hd-sprites' Battle Fit fits under the top of the screen (not the frame's
                    # empty margin), and the whole box is what Gen 1 / 2 fit to their pic box
                    cell.update({"ux0": extent[0], "uy0": extent[1], "ux1": extent[2], "uy1": extent[3]})
                    # and the creature at rest (its first frame, as a back's body is): what
                    # WoobleView's Battle Fit measures it by against the other battler (a
                    # flier's fluttering spans a box far bigger than itself: Cutiefly)
                    if box:
                        cell.update({"cx0": box[0], "cy0": box[1], "cx1": box[2], "cy1": box[3]})
                if variant not in BACK_VARIANTS and front_fy(sid):
                    cell["fy"] = front_fy(sid)
                if variant not in BACK_VARIANTS:
                    # the resting pose's bottom row: gen3-hd-sprites' realism scaling sizes the
                    # front about its feet, so they stay on the pad
                    kept = [img.crop((n * fs, 0, (n + 1) * fs, fs)) for n in range(frames)]
                    rest = fp.rest_bottom(kept)
                    if rest is not None:
                        cell["ffr"] = int(rest)
                    if variant == "front":
                        fh = fp.rest_height(kept)
                        if fh:
                            front_h[sid] = fh
                index.setdefault(sid, {})[variant] = cell
                start += frames
        names = save(shelf.pages, f"battle_{variant}", out_dir, used_w, used_h)
        print(f"  {variant}: {len(groups)} size groups, {len(blocks)} blocks, {len(names)} pages")


def norm(name: str) -> str:
    """Icon file stems drop the underscores of species ids (MIME_JR -> MIMEJR);
    form suffixes keep theirs (ABSOL_1), so only a species id is normalised by
    its callers, never a stem."""
    return name.replace("_", "")


def icon_phase(px: object, size: int, axis: int) -> int:
    """Which of the two grid alignments (0 or 1) the 2x pixel art of one icon frame
    sits on, along `axis`: the offset at which the fewest neighbouring pixel pairs
    differ across what should be one art pixel. Most of the pack starts its art
    pixels at an even offset; some frames are drawn one pixel over."""
    best, best_bad = 0, None
    for phase in (0, 1):
        bad = 0
        for a in range(phase, size - 1, 2):
            for b in range(size):
                p, q = ((a, b), (a + 1, b)) if axis == 0 else ((b, a), (b, a + 1))
                if px[p] != px[q]:
                    bad += 1
        if best_bad is None or bad < best_bad:
            best, best_bad = phase, bad
    return best


def reduce_icon(frame: Image.Image) -> Image.Image:
    """One icon frame down to ICON_CELL x ICON_CELL, without blending. The art is
    2x pixel art, so each art pixel is read once from the grid it was drawn on:
    averaging 2x2 blocks across an off-grid frame smears every edge into new
    colours. A frame that is not twice the cell (a few 80px ones) is point-sampled."""
    if frame.size != (ICON_CELL * 2, ICON_CELL * 2):
        return frame.resize((ICON_CELL, ICON_CELL), Image.NEAREST)
    px = frame.load()
    ox, oy = icon_phase(px, frame.width, 0), icon_phase(px, frame.height, 1)
    out = Image.new("RGBA", (ICON_CELL, ICON_CELL))
    dst = out.load()
    for y in range(ICON_CELL):
        for x in range(ICON_CELL):
            dst[x, y] = px[2 * x + ox, 2 * y + oy]
    return out


def build_icons(icon_dir: Path, species: list[tuple[int, str]], out_dir: Path,
                index: dict[str, dict], dbk: dict[str, str] | None = None,
                form_ids: set[str] | None = None, extra: dict[str, Path] | None = None) -> None:
    """Packs the base icon of each species (two animation frames side by side in
    the source, each as wide as it is tall) as ICON_CELL x ICON_CELL frames. Forms
    and variants are not packed. Pages stay within PAGE_SIZE. `extra`: species id -> its
    icon file outside the folder (the NEW_ART species')."""
    stems = {path.stem: path for path in icon_dir.glob("*.png")}
    by_norm = {norm(k): v for k, v in stems.items() if not re.search(r"_(\d+|female)$", k)}
    shelf = Shelf()
    used_w: dict[int, int] = {}
    used_h: dict[int, int] = {}
    cell_w = ICON_CELL * ICON_FRAMES
    missing = []
    for _dex, sid in species:
        path = stems.get(sid) or by_norm.get(norm(sid))
        if sid in ICON_STEMS:
            path = stems.get(ICON_STEMS[sid])
        elif path is None and dbk and ((form_ids and sid in form_ids) or sid in UNOWN_LETTER_IDS | CASTFORM_LOOK_IDS):
            path = stems.get(dbk.get(sid, ""))      # a form's icon is named by its sprite stem
        if extra and sid in extra:
            path = extra[sid]
        if path is None:
            missing.append(sid)
            continue
        with Image.open(path) as im:
            img = im.convert("RGBA")
        fw = img.width // ICON_FRAMES
        strip = Image.new("RGBA", (cell_w, ICON_CELL), (0, 0, 0, 0))
        for f in range(ICON_FRAMES):
            frame = img.crop((f * fw, 0, (f + 1) * fw, img.height))
            strip.paste(reduce_icon(frame), (f * ICON_CELL, 0))
        page, x, y = shelf.place(cell_w, ICON_CELL)
        shelf.pages[page]["img"].paste(strip, (x, y))
        used_w[page] = max(used_w.get(page, 0), x + cell_w)
        used_h[page] = max(used_h.get(page, 0), y + ICON_CELL)
        index.setdefault(sid, {})["icon"] = {"page": page, "x": x, "y": y, "cell": ICON_CELL,
                                             "frames": ICON_FRAMES}
    names = save(shelf.pages, "party_icons", out_dir, used_w, used_h)
    print(f"  party icons: {len(species) - len(missing)}/{len(species)} species on "
          f"{len(names)} page(s)")
    if missing:
        print("  no icon for:", ", ".join(missing))


DEX_CELL = 64              # the cart's front pic: two 64x64 frames, one above the other
DEX_REF = ROOT.parent.parent / "pokeemerald-expansion" / "graphics" / "pokemon"
# Forms whose pic the expansion keeps under another name than <base>/<form>
# sheets with more colours than tools/build_numbers.py's 256 numbers hold: reduced to this many
# opaque colours (median cut, no dither; alpha kept). Stellar Terapagos' crystal has 839.
FEW_COLOURS = {"TERAPAGOS_STELLAR": 255}


def few_colours(img: Image.Image, n: int) -> Image.Image:
    """`img` (RGBA) with its colours reduced to `n`, the transparent pixels cleared."""
    alpha = img.getchannel("A")
    rgb = img.convert("RGB").quantize(n, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    out = rgb.convert("RGB").convert("RGBA")
    out.putalpha(alpha)
    clear = Image.new("RGBA", img.size, (0, 0, 0, 0))
    return Image.composite(out, clear, alpha.point(lambda a: 255 if a else 0))


DEX_FRONT_DIRS = {
    # WoobleDex's battle gimmick forms the folder name doesn't find (one Mega Meowstic pic for both)
    "MEOWSTIC_MALE_MEGA": "meowstic/mega", "MEOWSTIC_FEMALE_MEGA": "meowstic/mega",
    "MAGEARNA_ORIGINAL_MEGA": "magearna/original_color/mega",
    "TATSUGIRI_CURLY_MEGA": "tatsugiri/mega", "TATSUGIRI_DROOPY_MEGA": "tatsugiri/droopy/mega",
    "TATSUGIRI_STRETCHY_MEGA": "tatsugiri/stretchy/mega",
    "OGERPON_TERA": "ogerpon/teal_tera", "OGERPON_WELLSPRING_MASK_TERA": "ogerpon/wellspring_tera",
    "OGERPON_HEARTHFLAME_MASK_TERA": "ogerpon/hearthflame_tera",
    "OGERPON_CORNERSTONE_MASK_TERA": "ogerpon/cornerstone_tera",
    "TAUROS_PALDEA_COMBAT_BREED": "tauros/paldea_combat",
    "TAUROS_PALDEA_BLAZE_BREED": "tauros/paldea_blaze",
    "TAUROS_PALDEA_AQUA_BREED": "tauros/paldea_aqua",
    "NECROZMA_DUSK": "necrozma/dusk_mane",
    "NECROZMA_DAWN": "necrozma/dawn_wings",
    "ZACIAN_CROWNED": "zacian/crowned_sword",
    "ZAMAZENTA_CROWNED": "zamazenta/crowned_shield",
    "OGERPON_WELLSPRING_MASK": "ogerpon/wellspring",
    "OGERPON_HEARTHFLAME_MASK": "ogerpon/hearthflame",
    "OGERPON_CORNERSTONE_MASK": "ogerpon/cornerstone",
    "ZYGARDE_10": "zygarde/10_percent",
    "BASCULEGION_FEMALE": "basculegion/f",
    "EISCUE_NOICE": "eiscue/noice_face",
}
# Forms the expansion draws as another pic in a palette of their own: (the pic's folder, the
# palette). Flabebe's line recolours the species' own pic; Alcremie's creams are the Strawberry
# Sweet pic in each cream's palette, as the expansion's species table pairs them.
DEX_FRONT_RECOLOURS = {
    f"{sp}_{c}": (sp.lower(), f"{sp.lower()}/{c.lower()}/normal.pal")
    for sp in ("FLABEBE", "FLOETTE", "FLORGES") for c in ("YELLOW", "ORANGE", "BLUE", "WHITE")
}
DEX_FRONT_RECOLOURS.update({
    f"ALCREMIE_{c}": ("alcremie/strawberry", f"alcremie/strawberry/strawberry_{c.lower()}.pal")
    for c in ("RUBY_CREAM", "MATCHA_CREAM", "MINT_CREAM", "LEMON_CREAM", "SALTED_CREAM", "RUBY_SWIRL")
})


# Arceus's Plates, Silvally's Memories and Genesect's Drives: the species' pic in the type's or
# Drive's palette; Minior's Core in its red palette
DEX_FRONT_RECOLOURS.update({
    f"{sp}_{t}": (sp.lower(), f"{sp.lower()}/{t.lower()}/normal.pal")
    for sp in ("ARCEUS", "SILVALLY")
    for t in ("FIGHTING", "FLYING", "POISON", "GROUND", "ROCK", "BUG", "GHOST", "STEEL", "FIRE", "WATER",
              "GRASS", "ELECTRIC", "PSYCHIC", "ICE", "DRAGON", "DARK", "FAIRY")
})
DEX_FRONT_RECOLOURS.update({
    f"GENESECT_{d}": ("genesect", f"genesect/{d.lower()}_drive/normal.pal")
    for d in ("SHOCK", "BURN", "CHILL", "DOUSE")
})
DEX_FRONT_RECOLOURS["MINIOR_RED"] = ("minior/core", "minior/core/red/normal.pal")
# Deerling's seasons: the species' pic in the season's palette (Sawsbuck's have pics of their own)
DEX_FRONT_RECOLOURS.update({
    f"DEERLING_{s}": ("deerling", f"deerling/{s.lower()}/normal.pal") for s in ("SUMMER", "AUTUMN", "WINTER")
})
# The looks a Pokemon is born with (WoobleDex 1.27.0): the female Indeedee, Ash's caps, and
# Vivillon (the expansion's plain pic is Icy Snow, WoobleDex's base Vivillon is Meadow);
# Minior's Cores in their palettes; each Alcremie sweet's pic in the cream's palette (Vanilla =
# the sweet's `default` palette)
DEX_FRONT_DIRS.update({
    "INDEEDEE_FEMALE": "indeedee/f",
    "VIVILLON": "vivillon/meadow", "VIVILLON_ICY_SNOW": "vivillon",
    # (the expansion's plain Maushold is the Family of Three, WoobleDex's base the Family of Four)
    "MAUSHOLD": "maushold/four", "MAUSHOLD_FAMILY_OF_THREE": "maushold",
    "MAGEARNA_ORIGINAL": "magearna/original_color",
    **{f"PIKACHU_{r}_CAP": f"pikachu/{r.lower()}"
       for r in ("ORIGINAL", "HOENN", "SINNOH", "UNOVA", "KALOS", "ALOLA", "PARTNER", "WORLD")},
})
DEX_FRONT_RECOLOURS.update({
    f"MINIOR_{c}": ("minior/core", f"minior/core/{c.lower()}/normal.pal")
    for c in ("ORANGE", "YELLOW", "GREEN", "BLUE", "INDIGO", "VIOLET")
})
DEX_FRONT_RECOLOURS.update({
    f"SQUAWKABILLY_{c}_PLUMAGE": ("squawkabilly", f"squawkabilly/{c.lower()}/normal.pal")
    for c in ("BLUE", "YELLOW", "WHITE")
})
DEX_FRONT_RECOLOURS.update({
    "ALCREMIE" + (f"_{c}" if c else "") + f"_{w}_SWEET":
        (f"alcremie/{w.lower()}", f"alcremie/{w.lower()}/{w.lower()}_{(c or 'default').lower()}.pal")
    for c in (None, "RUBY_CREAM", "MATCHA_CREAM", "MINT_CREAM", "LEMON_CREAM", "SALTED_CREAM",
              "RUBY_SWIRL", "CARAMEL_SWIRL", "RAINBOW_SWIRL")
    for w in ("BERRY", "LOVE", "STAR", "CLOVER", "FLOWER", "RIBBON")
})


def read_jasc(path: Path) -> list[tuple[int, int, int]] | None:
    """The colours of a JASC-PAL file, or None when it is not one."""
    try:
        lines = path.read_text(encoding="utf-8").split()
    except OSError:
        return None
    if len(lines) < 3 or lines[0] != "JASC-PAL":
        return None
    n = int(lines[2])
    vals = [int(v) for v in lines[3:3 + n * 3]]
    return [tuple(vals[i:i + 3]) for i in range(0, len(vals), 3)]


def dex_front_path(ref: Path, sid: str) -> tuple[Path, Path | None] | None:
    """The cart's two-frame front pic of a species in the expansion, and the palette to draw it
    in when it is not the pic's own (None): <id>/anim_front_gba.png (the cart's own, Gen 1-3),
    else <id>/anim_front.png, else <id>/front.png (one frame: the newer species have no second),
    each also tried as <base>/<form>/... for a form, and DEX_FRONT_DIRS / DEX_FRONT_RECOLOURS
    first."""
    name = sid.lower()
    pal = None
    if sid in DEX_FRONT_RECOLOURS:
        folder, pal_rel = DEX_FRONT_RECOLOURS[sid]
        dirs = [folder]
        pal = ref / pal_rel
        if not pal.is_file():
            return None
    else:
        dirs = [DEX_FRONT_DIRS[sid]] if sid in DEX_FRONT_DIRS else []
        dirs.append(name)
        parts = name.split("_")
        for k in range(len(parts) - 1, 0, -1):          # WORMADAM_SANDY -> wormadam/sandy
            dirs.append("_".join(parts[:k]) + "/" + "_".join(parts[k:]))
    for d in dirs:
        for f in ("anim_front_gba.png", "anim_front.png", "front.png"):
            p = ref / d / f
            if p.is_file():
                return p, pal
    return None


def dex_front_image(path: Path, pal_path: Path | None = None) -> Image.Image:
    """The pic as RGBA: `pal_path` applied, else its own palette file (normal_gba.pal for an _gba
    pic, else normal.pal; the PNG's embedded palette when there is none), index 0 transparent."""
    with Image.open(path) as im:
        im.load()
        pal = read_jasc(pal_path or path.parent / ("normal_gba.pal" if path.stem.endswith("_gba") else "normal.pal"))
        if im.mode != "P":
            return im.convert("RGBA")
        src = im.copy()
    px = src.load()
    embedded = src.getpalette() or []
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    op = out.load()
    for y in range(src.height):
        for x in range(src.width):
            i = px[x, y]
            if i == 0:
                continue
            if pal and i < len(pal):
                r, g, b = pal[i]
            else:
                r, g, b = embedded[i * 3:i * 3 + 3]
            op[x, y] = (r, g, b, 255)
    return out


def build_dex_fronts(ref: Path, species: list[tuple[int, str]], out_dir: Path,
                     index: dict[str, dict]) -> None:
    """Packs each species' cart front pic (two 64x64 frames, side by side) for the Ruby/
    Sapphire/Emerald Pokedex, which shows the cart's still pic and, on an entry, its two frames.
    Only #387+ and the forms the atlas has battle art for: Gen 1-3 come from the game itself."""
    shelf = Shelf()
    used_w: dict[int, int] = {}
    used_h: dict[int, int] = {}
    missing, seen = [], set()
    for _dex, sid in species:
        if sid in seen or sid not in index:
            continue
        seen.add(sid)
        found = dex_front_path(ref, sid)
        if found is None:
            missing.append(sid)
            continue
        img = dex_front_image(*found)
        frames = max(1, min(2, img.height // DEX_CELL))
        strip = Image.new("RGBA", (DEX_CELL * 2, DEX_CELL), (0, 0, 0, 0))
        for f in range(2):
            src = min(f, frames - 1)
            strip.paste(img.crop((0, src * DEX_CELL, DEX_CELL, (src + 1) * DEX_CELL)), (f * DEX_CELL, 0))
        page, x, y = shelf.place(DEX_CELL * 2, DEX_CELL)
        shelf.pages[page]["img"].paste(strip, (x, y))
        used_w[page] = max(used_w.get(page, 0), x + DEX_CELL * 2)
        used_h[page] = max(used_h.get(page, 0), y + DEX_CELL)
        index[sid]["dexpic"] = {"page": page, "x": x, "y": y}
    names = save(shelf.pages, "dex_fronts", out_dir, used_w, used_h)
    print(f"  Pokedex front pics (cart, two frames): {len(seen) - len(missing)}/{len(seen)} species "
          f"on {len(names)} page(s)")
    if missing:
        print("  no cart front pic for:", ", ".join(missing[:30]) + (" ..." if len(missing) > 30 else ""))


def read_dbk_metrics(path: Path) -> dict[str, dict[str, int]]:
    """dbk_metrics.lua: stem -> its contact shadow (METRIC_KEYS), {} when absent."""
    if not path.is_file():
        return {}
    out = {}
    for m in re.finditer(r'\["([^"]+)"\]=\{([^}]*)\}', path.read_text(encoding="utf-8")):
        out[m.group(1)] = {k: int(v) for k, v in re.findall(r"(\w+)=(-?\d+)", m.group(2)) if k in METRIC_KEYS}
    return out


def read_dbk_float(path: Path) -> set[str]:
    """dbk_float.lua: the stems whose art floats, empty when absent."""
    if not path.is_file():
        return set()
    return set(re.findall(r'\["([^"]+)"\]=true', path.read_text(encoding="utf-8")))


METRIC_KEYS = ("sx", "sz")       # the contact shadow: its x offset and size


def write_index(index: dict[str, dict], path: Path, species: list[tuple[int, str]],
                slots: dict[str, int]) -> None:
    lines = [
        "-- Generated by tools/build_atlas.py. Do not edit by hand; rerun the tool instead.",
        "-- species id -> where each of its sprites sits in assets/atlas/.",
        "-- battle_<variant>_<n>.png: blocks of uniform fs x fs cells at (ox, oy), `cols` per",
        "-- row; frame n of a species is cell start + n. Back cells also carry cx0, cy0, cx1,",
        "-- cy1: the creature's typical box inside its frame (what it is anchored on); ux0, uy0,",
        "-- ux1, uy1: the union of its box over the whole animation (how much room it needs).",
        "-- Front cells carry ux0, uy0, ux1, uy1: the union of the art over the whole animation,",
        "-- and cx0, cy0, cx1, cy1: its first frame's box (the creature at rest, what WoobleView's",
        "-- Battle Fit measures it by; a flier's whole animation spans far more than itself).",
        "-- party_icons_<page>.png: `frames` 32x32 cells side by side from x, y.",
        "-- dex_fronts_<page>.png (dexpic): the cart's two 64x64 front frames side by side from x, y.",
        "-- fl: the art floats (true: lifted 35% of its height, or a number: its own share); pm: its contact shadow, from the pack's SpeciesMetrics (sx its x offset, sz its size).",
        "-- slot: the engine species slot the entry answers for. A form (WORMADAM_SANDY) has a",
        "-- slot of its own and its base species' dex; it reuses its base's cells where the",
        "-- pack has no sheet or icon of its own.",
        "-- female_of: instead of a slot, on the female sheets of Meowstic and Oinkologne: the slot",
        "-- of the species they belong to, shown when the Pokemon is female.",
        "return {",
        "  species = {",
    ]
    for dex, sid in species:
        entry = index.get(sid)
        if not entry:
            continue
        parts = []
        for key in ["front", "front_shiny", "back", "back_shiny"]:
            if key in entry:
                c = entry[key]
                text = (f'{key} = {{ sheet = {c["sheet"]}, start = {c["start"]}, '
                        f'fs = {c["fs"]}, cols = {c["cols"]}, frames = {c["frames"]}, '
                        f'ox = {c["ox"]}, oy = {c["oy"]}')
                if "cx0" in c:
                    text += f', cx0 = {c["cx0"]}, cy0 = {c["cy0"]}, cx1 = {c["cx1"]}, cy1 = {c["cy1"]}'
                    text += f', ux0 = {c["ux0"]}, uy0 = {c["uy0"]}, ux1 = {c["ux1"]}, uy1 = {c["uy1"]}'
                elif "ux0" in c:
                    text += f', ux0 = {c["ux0"]}, uy0 = {c["uy0"]}, ux1 = {c["ux1"]}, uy1 = {c["uy1"]}'
                if "fy" in c:
                    text += f', fy = {c["fy"]}'
                if "ffr" in c:
                    text += f', ffr = {c["ffr"]}'
                if "bfr" in c:
                    text += f', bfr = {c["bfr"]}, bfl = {c["bfl"]}'
                if "byo" in c:
                    text += f', byo = {c["byo"]}'
                if "bn" in c:
                    text += f', bn = {c["bn"]:g}'
                parts.append(text + " }")
        if "icon" in entry:
            c = entry["icon"]
            parts.append(f'icon = {{ page = {c["page"]}, x = {c["x"]}, y = {c["y"]}, '
                         f'cell = {c["cell"]}, frames = {c["frames"]} }}')
        if "dexpic" in entry:
            c = entry["dexpic"]
            parts.append(f'dexpic = {{ page = {c["page"]}, x = {c["x"]}, y = {c["y"]} }}')
        if sid in FEMALE_SHEETS:
            # not a species of its own: the runtime reaches it from the species' slot
            owner = f'female_of = {slots[FEMALE_SHEETS[sid]]}'
        else:
            owner = f'slot = {slots[sid]}'
        if entry.get("ht"):
            owner += f', ht = {entry["ht"]}'      # height, dm (realism scaling)
        if entry.get("fl") is True:
            owner += ", fl = true"                 # the art floats (Red to Crystal lift it)
        elif entry.get("fl"):
            owner += f', fl = {entry["fl"]:g}'     # ...lifted by this share of its height
        if entry.get("pm"):
            pm = entry["pm"]
            owner += ", pm = { " + ", ".join(f"{k} = {pm[k]}" for k in METRIC_KEYS if k in pm) + " }"
        lines.append(f'    ["{sid}"] = {{ dex = {dex}, {owner}, ' + ", ".join(parts) + " },")
    lines += ["  },", "}", ""]
    path.write_text("\n".join(lines), encoding="utf-8")


def add_source_args(ap: argparse.ArgumentParser) -> None:
    """The input locations shared by the build and the tools that read the same sheets."""
    ap.add_argument("--sheets", type=Path, default=ROOT.parent.parent / "g9-battle-sprites" / "assets")
    ap.add_argument("--payload", type=Path, default=ROOT.parent / "national_dex_gen3" / "data" / "species")
    ap.add_argument("--gen3-data", type=Path, default=ROOT.parent.parent / "gen1recomp" / "firered" / "data"
                    / "generated" / "gba" / "pokemon", help="the engine's extracted pokemon data "
                    "(names.lua, national.lua): where Gen 1-3's names and slots come from")
    ap.add_argument("--dbk", type=Path, default=ROOT.parent.parent / "g9-battle-sprites" / "data" / "dbk_data.lua")
    ap.add_argument("--dbk-metrics", type=Path,
                    default=ROOT.parent.parent / "g9-battle-sprites" / "data" / "dbk_metrics.lua",
                    help="the pack's SpeciesMetrics per sheet stem (the contact shadow)")
    ap.add_argument("--dbk-float", type=Path,
                    default=ROOT.parent.parent / "g9-battle-sprites" / "data" / "dbk_float.lua",
                    help="the sheet stems whose art floats or flies")
    ap.add_argument("--gen10", type=Path, default=ROOT.parent.parent / "1SpriteReferences" / "gen10",
                    help="the art of WoobleDex's species past #1025 (see NEW_ART)")


def battle_species(args) -> tuple[dict[str, str], list[tuple[int, str]]]:
    """(id -> sheet stem, [(dex, id)]) for every species the build draws in battle: Gen 1-3,
    #387-1025, the alternate forms, the female sheets and WoobleDex's own species with art.
    Shared with the tools that read the same sheets (sheet_path) so they see exactly the sheets
    the build packs."""
    species = read_species_ids(args.payload)
    forms = read_forms(args.payload)
    gen3 = read_gen3_species(args.gen3_data)
    new = new_species_with_art(args)
    dbk = read_map(args.dbk, "species")
    dbk.update(STEM_OVERRIDES)
    dbk.update({sid: NEW_ART + sid.lower() for _dex, sid, _slot in new})
    classic = [(dex, sid) for dex, sid, _slot in gen3]
    species = species + [(dex, fid) for dex, fid, _slot, _base in forms]
    dex_of = {sid: dex for dex, sid in species}
    females = [(dex_of[base], fid) for fid, base in FEMALE_SHEETS.items() if base in dex_of]
    return dbk, classic + species + females + [(dex, sid) for dex, sid, _slot in new]


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    add_source_args(ap)
    ap.add_argument("--icons-dir", type=Path, default=ROOT.parent.parent / "1SpriteReferences" / "Gen 9 Pack"
                    / "Graphics" / "Pokemon" / "Icons")
    ap.add_argument("--trims", type=Path, default=ROOT / "tools" / "loop_trims.json",
                    help="which frames of each long animation to keep (tools/trim_loops.py)")
    ap.add_argument("--dex-ref", type=Path, default=DEX_REF,
                    help="pokeemerald-expansion's graphics/pokemon (the cart front pics for the RSE Pokedex)")
    ap.add_argument("--out", type=Path, default=ROOT)
    args = ap.parse_args()
    trims = json.loads(args.trims.read_text(encoding="utf-8")) if args.trims.exists() else {}

    species = read_species_ids(args.payload)
    forms = read_forms(args.payload)
    gen3 = read_gen3_species(args.gen3_data)
    new = new_species_with_art(args)
    slots = {sid: dex + SLOT_OFFSET for dex, sid in species}
    slots.update({sid: slot for _dex, sid, slot in gen3})
    slots.update({fid: slot for _dex, fid, slot, _base in forms})
    slots.update({sid: slot for _dex, sid, slot in new})
    form_ids = {fid for _dex, fid, _slot, _base in forms}
    dbk = read_map(args.dbk, "species")
    dbk.update(STEM_OVERRIDES)
    dbk.update({sid: NEW_ART + sid.lower() for _dex, sid, _slot in new})
    new_ids = [(dex, sid) for dex, sid, _slot in new]
    new_icons = {sid: new_art_icon(args.gen10, sid.lower()) for _dex, sid in new_ids}
    new_icons = {sid: p for sid, p in new_icons.items() if p}
    base_species = list(species)
    species = species + [(dex, fid) for dex, fid, _slot, _base in forms]
    classic = [(dex, sid) for dex, sid, _slot in gen3]
    no_sheet = [sid for _dex, sid in classic if sid not in dbk]
    if no_sheet:
        print("  Gen 1-3 species with no sheet in the pack:", ", ".join(no_sheet))
    out_atlas = args.out / "assets" / "atlas"
    out_atlas.mkdir(parents=True, exist_ok=True)
    for old in out_atlas.glob("*.png"):          # a rebuild replaces the whole set
        old.unlink()
    (args.out / "data").mkdir(parents=True, exist_ok=True)

    index: dict[str, dict] = {}
    print(f"species #{FIRST_DEX}-{LAST_DEX}: {len(base_species)} + {len(forms)} forms; "
          f"Gen 1-3: {len(classic)}; past #{LAST_DEX} with art: "
          + (", ".join(sid for _dex, sid in new_ids) or "none"))
    dex_of = {sid: dex for dex, sid in species}
    females = [(dex_of[base], fid) for fid, base in FEMALE_SHEETS.items() if base in dex_of]
    # each back's feet row in its pic box: BACK_FEET_ROW less the engine's offset for its slot
    yo = back_offsets(ENGINE_PIC_COORDS)
    slot_of = dict(slots)
    for fid, base in FEMALE_SHEETS.items():
        if base in slots:
            slot_of[fid] = slots[base]
    back_lines = {sid: BACK_FEET_ROW - yo.get(slot, 0) for sid, slot in slot_of.items()}
    build_battle(lambda sid, variant: sheet_image(args, dbk, sid, variant),
                 classic + species + females + new_ids, out_atlas, index, trims, back_lines)
    # Gen 1-3 too: Gen 3 keeps its own icons for them (src/hooks.lua), Red / Blue / Yellow
    # have none past #151 and draw these on their party page (src/gen1.lua)
    build_icons(args.icons_dir, classic + species + new_ids, out_atlas, index, dbk, form_ids, new_icons)
    # Gen 1-3 (and Unown's letters) are not packed: the RSE Pokedex draws them from the
    # game's own front pic and entry-animation frame (src/hooks.lua). The species past #1025
    # have no cart pic: the Pokedex shows their battle art (atlas.livePic). (Halving their 2x
    # art for one was tried: it is not drawn on a clean 2x grid, and lost its faces.)
    build_dex_fronts(args.dex_ref, [(d, s) for d, s in species if s not in FEMALE_SHEETS],
                     out_atlas, index)
    # a form with no sheet or icon of its own in the pack reuses its base's
    reused = 0
    for _dex, fid, _slot, base in forms:
        for key in ("front", "front_shiny", "back", "back_shiny", "icon", "dexpic"):
            if key not in index.get(fid, {}) and key in index.get(base, {}):
                index.setdefault(fid, {})[key] = index[base][key]
                reused += 1
    if reused:
        print(f"  {reused} form sprite(s) reuse their base species' art")
    # each species' height (dm) for gen3-hd-sprites' realism scaling; a form or a female sheet
    # takes its base species'
    heights = read_heights(args.payload, args.gen3_data, slots)
    base_of = {fid: base for _dex, fid, _slot, base in forms}
    base_of.update(FEMALE_SHEETS)
    base_of.update({sid: "UNOWN" for sid in UNOWN_LETTER_IDS})
    base_of.update({sid: "CASTFORM" for sid in CASTFORM_LOOK_IDS})
    no_height = []
    for sid, entry in index.items():
        ht = heights.get(sid) or heights.get(base_of.get(sid, ""))
        if ht:
            entry["ht"] = ht
        else:
            no_height.append(sid)
    print(f"  heights: {len(index) - len(no_height)}/{len(index)} species"
          + (f" (none for {', '.join(sorted(no_height))})" if no_height else ""))
    # the pack's own data for each sheet, for Red to Crystal: whether its art floats, and its
    # contact shadow
    metrics = read_dbk_metrics(args.dbk_metrics)
    floats = read_dbk_float(args.dbk_float)
    with_pm = 0
    for sid, entry in index.items():
        stem = dbk.get(sid)
        if stem in floats and sid not in FLOAT_STANDS:
            entry["fl"] = FLOAT_LIFTS.get(sid, True)
        if stem in metrics and metrics[stem]:
            entry["pm"] = metrics[stem]
            with_pm += 1
    print(f"  pack data: {sum(1 for e in index.values() if e.get('fl'))} floating, "
          f"{with_pm}/{len(index)} with a shadow of their own")
    write_index(index, args.out / "data" / "atlas_index.lua", classic + species + females + new_ids, slots)
    print("wrote", args.out / "data" / "atlas_index.lua")


if __name__ == "__main__":
    main()
