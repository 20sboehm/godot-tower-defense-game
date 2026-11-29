"""Draws the ground tileset in the game's atlas layout (32x32 tiles, 11 columns x 4 rows).

Columns 0-2, 3-5 and 6-8 are three path sets (forest, snow, stone-on-snow). In each 3x3 block
the corners and edges are path pieces and the center is plain ground:
    (0,0) right+down   (1,0) left+right   (2,0) left+down
    (0,1) up+down      (1,1) ground       (2,1) up+down
    (0,2) up+right     (1,2) left+right   (2,2) up+left
Columns 9 and 10 hold two-tile pine trees (forest, snow): rows 0-1 are tree A, rows 2-3 tree B.
Row 3, columns 0-1 / 3-4 / 6-7 are ground variants of each set's center tile.

Every texture is periodic in 32 pixels, so any two tiles line up at their seams.
"""
import math
import random
import sys

from draw import Canvas, hexc
from pngio import write_png, blank, paste

T = 32
BAND_LO, BAND_HI = 4, 27  # Path band inside a tile (inclusive)

SETS = [
    {   # Forest: grass with grey cobbles
        "ground": {"base": "#557b4e", "dark": "#486c44", "deep": "#3c5c3b", "light": "#679152",
                   "bright": "#82ab62", "rim": "#466a43"},
        "flowers": ["#ecd66c", "#eef2f2", "#d9808e"],
        "stone": {"mortar": "#2e2d3a", "tones": ["#5b5a6c", "#666578", "#727184"],
                  "hl": "#8f8ea2", "sh": "#4a495b"},
    },
    {   # Snow: snow with blue-grey cobbles
        "ground": {"base": "#a8c3ca", "dark": "#98b4bd", "deep": "#87a3ae", "light": "#bed6dc",
                   "bright": "#e4f1f4", "rim": "#93afb8"},
        "flowers": [],
        "stone": {"mortar": "#28304a", "tones": ["#54627a", "#5f6e86", "#6b7b92"],
                  "hl": "#8b9db3", "sh": "#44516a"},
    },
    {   # Snow with dark grey cobbles (spare set)
        "ground": {"base": "#a8c3ca", "dark": "#98b4bd", "deep": "#87a3ae", "light": "#bed6dc",
                   "bright": "#e4f1f4", "rim": "#93afb8"},
        "flowers": [],
        "stone": {"mortar": "#2a2933", "tones": ["#5a5864", "#65636f", "#71707a"],
                  "hl": "#8f8d98", "sh": "#484653"},
    },
]

PINE = {"o": "#0e2925", 3: "#164139", 2: "#1d5849", 1: "#28725e", 0: "#3a8f70", "hl": "#5aae86",
        "trunk_o": "#24150e", "trunk": ["#3b2519", "#573826", "#734e33"]}
SNOW = {"cap": "#eaf4f6", "cap_sh": "#bfd3da"}
TREE_SHADOW = (14, 34, 30, 95)


# ------------------------------------------------------------------ ground

def ground_tile(gset, seed, extra=0):
    """Periodic ground texture. All tiles share seed 1 for the base so seams match;
    `extra` adds a few details that stay inside the tile (for variants)."""
    g = {k: hexc(v) for k, v in gset["ground"].items()}
    c = Canvas(T, T)
    c.rect(0, 0, T - 1, T - 1, g["base"])
    rng = random.Random(1)

    def wset(x, y, col):
        c.set(x % T, y % T, col)

    for _ in range(46):  # dark speckles
        wset(rng.randrange(T), rng.randrange(T), g["dark"])
    for _ in range(14):  # light speckles
        wset(rng.randrange(T), rng.randrange(T), g["light"])
    for _ in range(7):   # small tufts: a lit blade over a shadow
        x, y = rng.randrange(T), rng.randrange(T)
        wset(x, y, g["light"])
        wset(x + 1, y - 1, g["bright"])
        wset(x + 2, y, g["light"])
        wset(x, y + 1, g["deep"])
        wset(x + 1, y + 1, g["dark"])
        wset(x + 2, y + 1, g["deep"])

    if extra:
        rng = random.Random(seed)
        for _ in range(extra):
            x, y = rng.randrange(3, T - 4), rng.randrange(3, T - 4)
            if gset["flowers"] and rng.random() < 0.55:
                col = hexc(rng.choice(gset["flowers"]))
                c.set(x, y, col)
                c.set(x + 1, y + 1, col)
                c.set(x - 1, y + 1, col)
                c.set(x, y + 2, col)
                c.set(x, y + 1, hexc("#f6e9a0"))
                c.set(x, y + 3, g["deep"])
            else:  # a bigger clump
                for dx, dy, k in ((0, 0, "light"), (1, -1, "bright"), (2, -2, "bright"), (3, -1, "light"),
                                  (4, 0, "light"), (1, 1, "deep"), (2, 1, "deep"), (3, 1, "deep"), (2, 0, "light")):
                    c.set(x + dx, y + dy, g[k])
    return c


# ------------------------------------------------------------------ cobbles

def cobble_field(sset):
    """A 32-periodic field of lit cobblestones (Voronoi cells with mortar between them)."""
    rng = random.Random(7)
    seeds = []
    for _ in range(2000):  # Spaced-out random points so stones are similar sizes
        if len(seeds) == 12:
            break
        p = (rng.uniform(0, T), rng.uniform(0, T))
        if all(min(abs(p[0] - q[0]), T - abs(p[0] - q[0])) ** 2 +
               min(abs(p[1] - q[1]), T - abs(p[1] - q[1])) ** 2 > 42 for q in seeds):
            seeds.append(p)
    tones = [hexc(t) for t in sset["tones"]]
    stone_tone = [rng.randrange(len(tones)) for _ in seeds]

    def nearest(x, y):
        best = []
        for i, (sx, sy) in enumerate(seeds):
            dx = min(abs(x - sx), T - abs(x - sx))
            dy = min(abs(y - sy), T - abs(y - sy))
            best.append((dx * dx * 1.0 + dy * dy * 1.25, i))  # slightly wider stones
        best.sort()
        return best[0][1], math.sqrt(best[1][0]) - math.sqrt(best[0][0])

    cell = [[nearest(x + 0.5, y + 0.5) for x in range(T)] for y in range(T)]
    field = [[None] * T for _ in range(T)]
    for y in range(T):
        for x in range(T):
            idx, gap = cell[y][x]
            if gap < 1.1:
                field[y][x] = hexc(sset["mortar"])
                continue
            col = tones[stone_tone[idx]]
            up, left = cell[(y - 1) % T][x], cell[y][(x - 1) % T]
            down, right = cell[(y + 1) % T][x], cell[y][(x + 1) % T]
            if up[0] != idx or up[1] < 1.1 or left[0] != idx or left[1] < 1.1:
                col = hexc(sset["hl"])       # lit top/left edge of each stone
            elif down[0] != idx or down[1] < 1.1 or right[0] != idx or right[1] < 1.1:
                col = hexc(sset["sh"])       # shaded bottom/right edge
            field[y][x] = col
    return field


def path_mask(conn):
    """Which pixels of a tile are path, for a piece connecting the sides in `conn` (L/R/U/D)."""
    def inside(x, y):
        in_center = BAND_LO <= x <= BAND_HI and BAND_LO <= y <= BAND_HI
        arms = (("L" in conn and x <= BAND_HI and BAND_LO <= y <= BAND_HI) or
                ("R" in conn and x >= BAND_LO and BAND_LO <= y <= BAND_HI) or
                ("U" in conn and y <= BAND_HI and BAND_LO <= x <= BAND_HI) or
                ("D" in conn and y >= BAND_LO and BAND_LO <= x <= BAND_HI))
        if not (in_center or arms):
            return False
        # Round the outer corners of turns
        r = 9
        for cx_side, cy_side in (("L", "U"), ("R", "U"), ("L", "D"), ("R", "D")):
            if cx_side in conn or cy_side in conn:
                continue
            ccx = BAND_LO + r if cx_side == "L" else BAND_HI - r
            ccy = BAND_LO + r if cy_side == "U" else BAND_HI - r
            in_corner_box = (x < ccx if cx_side == "L" else x > ccx) and (y < ccy if cy_side == "U" else y > ccy)
            if in_corner_box and (x - ccx) ** 2 + (y - ccy) ** 2 > (r + 0.5) ** 2:
                return False
        return True

    mask = [[inside(x, y) for x in range(T)] for y in range(T)]
    # Ragged edge: nibble a few edge pixels. The pattern depends only on the position along
    # the edge, so straight pieces still line up with each other.
    rng = random.Random(3)
    nibble = [rng.random() < 0.3 for _ in range(T)]
    for y in range(T):
        for x in range(T):
            if not mask[y][x]:
                continue
            if (y == BAND_LO or y == BAND_HI) and not (x < BAND_LO and "L" not in conn) and nibble[x]:
                if not ((y == BAND_LO and "U" in conn and BAND_LO <= x <= BAND_HI) or
                        (y == BAND_HI and "D" in conn and BAND_LO <= x <= BAND_HI)):
                    mask[y][x] = False
            if (x == BAND_LO or x == BAND_HI) and nibble[(y + 11) % T]:
                if not ((x == BAND_LO and "L" in conn and BAND_LO <= y <= BAND_HI) or
                        (x == BAND_HI and "R" in conn and BAND_LO <= y <= BAND_HI)):
                    mask[y][x] = False
    return mask


def path_tile(gset, field, conn):
    c = ground_tile(gset, 0)
    mask = path_mask(conn)
    g = gset["ground"]

    def m(x, y):
        if 0 <= x < T and 0 <= y < T:
            return mask[y][x]
        # Outside the tile: path continues only through connected sides, inside the band.
        if x < 0:
            return "L" in conn and BAND_LO <= y <= BAND_HI
        if x >= T:
            return "R" in conn and BAND_LO <= y <= BAND_HI
        if y < 0:
            return "U" in conn and BAND_LO <= x <= BAND_HI
        return "D" in conn and BAND_LO <= x <= BAND_HI

    for y in range(T):
        for x in range(T):
            if mask[y][x]:
                edge = not all(m(nx, ny) for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)))
                c.set(x, y, hexc(gset["stone"]["mortar"]) if edge else field[y][x])
            elif any(m(nx, ny) for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
                c.set(x, y, hexc(g["rim"]))  # worn ground right next to the path
    return c


# ------------------------------------------------------------------ trees

def pine(gset, snowy, variant):
    """A two-tile (32x64) pine standing on ground. Variant 1 is tall, variant 2 shorter and rounder."""
    c = Canvas(T, T * 2)
    paste(c.px, ground_tile(gset, 0).px, 0, 0)
    paste(c.px, ground_tile(gset, 0).px, 0, T)
    cx = 15.5 + (0.5 if variant == 2 else 0)
    if variant == 1:  # (top, bottom, half width) per tier, top tier last
        tiers = [(31, 51, 14.5), (21, 41, 12.0), (11, 31, 9.0), (2, 21, 5.5)]
    else:
        tiers = [(34, 52, 14.5), (25, 44, 12.5), (16, 35, 9.5), (8, 26, 6.0)]

    tree = Canvas(T, T * 2)
    tree.ellipse(cx + 1.5, 58.5, 11, 2.6, TREE_SHADOW)
    for y in range(48, 59):  # trunk
        for x in range(14, 18):
            tree.set(x, y, hexc(PINE["trunk"][0 if x >= 16 else 1 if x == 15 else 2]))
    tree.set(13, 58, hexc(PINE["trunk"][1]))
    tree.set(18, 58, hexc(PINE["trunk"][0]))

    foliage = {}
    for i, (t_top, t_bot, hw) in enumerate(tiers):
        is_top_tier = i == len(tiers) - 1
        for y in range(t_top, t_bot + 1):
            for x in range(T):
                dx = x + 0.5 - cx
                u = abs(dx) / hw
                if u > 1:
                    continue
                # Sides bulge slightly; the bottom edge droops toward the tips.
                side_y = t_top + (t_bot - 3 - t_top) * (u ** 0.8)
                bottom_y = t_bot - 2.5 + 2.5 * (u ** 2)
                if y < side_y or y > bottom_y:
                    continue
                if y >= bottom_y - 0.5 and (x % 2 == 0):
                    continue  # needle teeth along the bottom edge
                t = (dx / hw + 1) / 2  # 0 left .. 1 right
                shade = 0 if t < 0.3 else 1 if t < 0.55 else 2 if t < 0.78 else 3
                if y >= bottom_y - 2:
                    shade = min(3, shade + 1)          # underside of the tier
                if not is_top_tier and y < tiers[i + 1][1] + 1:
                    shade = min(3, shade + 1)          # shadow from the tier above
                tree.set(x, y, hexc(PINE[shade]))
                foliage[(x, y)] = i
    # Needle highlights on the lit side
    for (x, y) in foliage:
        if (x * 7 + y * 5 + variant) % 9 == 0 and tree.get(x, y) in (hexc(PINE[0]), hexc(PINE[1])):
            tree.set(x, y, hexc(PINE["hl"]))
    if snowy:
        # Snow settles wherever foliage is exposed from above: tier tops and ledges below each tier.
        for x in range(T):
            above = None
            depth = 0
            for y in range(tree.h):
                here = foliage.get((x, y))
                if here is not None and (above is None or here < above):
                    depth = 2 if above is None else 3
                if here is not None and depth > 0:
                    dx = x + 0.5 - cx
                    tree.set(x, y, hexc(SNOW["cap"] if dx < 2 and depth > 1 else SNOW["cap_sh"]))
                    depth -= 1
                above = here
    tree.outline(hexc(PINE["o"]), mask=lambda x, y: (x, y) in foliage)
    paste(c.px, tree.px, 0, 0)
    return c


# ------------------------------------------------------------------ sheet

PIECES = {(0, 0): "RD", (1, 0): "LR", (2, 0): "LD",
          (0, 1): "UD", (2, 1): "UD",
          (0, 2): "UR", (1, 2): "LR", (2, 2): "UL"}


def build_sheet():
    sheet = blank(T * 11, T * 4)
    for s, gset in enumerate(SETS):
        field = cobble_field(gset["stone"])
        ox = s * 3
        for (tx, ty), conn in PIECES.items():
            paste(sheet, path_tile(gset, field, conn).px, (ox + tx) * T, ty * T)
        paste(sheet, ground_tile(gset, 0).px, (ox + 1) * T, T)
        paste(sheet, ground_tile(gset, 11 + s, extra=3).px, ox * T, 3 * T)
        paste(sheet, ground_tile(gset, 23 + s, extra=2).px, (ox + 1) * T, 3 * T)
    for col, gset, snowy in ((9, SETS[0], False), (10, SETS[1], True)):
        paste(sheet, pine(gset, snowy, 1).px, col * T, 0)
        paste(sheet, pine(gset, snowy, 2).px, col * T, 2 * T)
    return sheet


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "wip/tileset.png"
    write_png(out, build_sheet())
    print("wrote", out)
