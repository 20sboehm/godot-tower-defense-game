"""Draws the tower sprite sheets: one 32x32 frame per level, side by side.

Towers with upgrade paths have six frames: levels 1-2 (shared), then path A levels 3-4, then
path B levels 3-4 (the TowerLevel.sprite_frame values in data/towers/*.tres point at these).
Towers without paths keep their levels in order. Sheets are at least five frames wide.

Style: round towers lit from the upper left, colored outlines, brick courses.
"""
import sys

from draw import Canvas, hexc, shadow
from pngio import write_png, blank, paste

FRAME = 32

STONE = {"o": "#272634", 3: "#46445a", 2: "#62607a", 1: "#86849a", 0: "#aba9b9", "hl": "#cfcdd8"}
WOOD = {"o": "#2b1b16", 3: "#4a2f24", 2: "#6a4632", 1: "#8e6446", 0: "#b2875f"}
ROOF = {"o": "#36121b", 3: "#621d29", 2: "#8b2c37", 1: "#b2443e", 0: "#d46a50"}
GOLD = {"o": "#4a3214", 2: "#a5742a", 1: "#d6a63b", 0: "#f4d672"}
DARK = hexc("#15141d")
SHADOW = (18, 30, 26, 90)
IRON = {"o": "#17161d", 3: "#26252f", 2: "#383745", 1: "#4f4e5f", 0: "#6d6c80"}
OBSIDIAN = {"o": "#120f17", 3: "#1f1a27", 2: "#2c2537", 1: "#3c3349", 0: "#54496a"}
FIRE = {"o": "#6a1c0c", 3: "#b8361a", 2: "#e8622a", 1: "#f8a23a", 0: "#fde27a", "hot": "#fffbe0"}
COPPER = {"o": "#3a1a10", 3: "#6b3420", 2: "#9a5530", 1: "#c77c45", 0: "#e8a868"}
SPARK = {"o": "#6a5410", 2: "#e0b020", 1: "#f8e050", 0: "#fffbd0"}
BOLT = {"o": "#fff3a0", 1: "#fff3a0", 0: "#ffffff"}  # outline stays bright on thin bolts
CRYSTAL = {"o": "#102e5c", 3: "#2a5fb0", 2: "#3f8ae0", 1: "#7ec0f8", 0: "#d8f2ff"}
BRICK = {"o": "#2e140f", 3: "#5c2418", 2: "#86362a", 1: "#ad4a37", 0: "#c96a50"}
SLATE = {"o": "#141b2b", 3: "#22324e", 2: "#33507a", 1: "#4a71a3", 0: "#6f97c4"}
# Lone sparks keep a bright outline so they don't turn dark when the silhouette is outlined.
EMBER = {"o": "#f8a23a", 1: "#f8a23a", 0: "#fde27a"}
MATERIALS = {"stone": STONE, "wood": WOOD, "roof": ROOF, "gold": GOLD, "iron": IRON,
             "obsidian": OBSIDIAN, "fire": FIRE, "copper": COPPER, "spark": SPARK,
             "crystal": CRYSTAL, "brick": BRICK, "bolt": BOLT, "slate": SLATE, "ember": EMBER}


class TowerCanvas(Canvas):
    def __init__(self):
        super().__init__(FRAME, FRAME)
        self.mat = [[None] * FRAME for _ in range(FRAME)]

    def put(self, x, y, material, shade):
        if self.inside(x, y):
            colors = MATERIALS[material]
            while shade not in colors and isinstance(shade, int) and shade > 0:
                shade -= 1  # e.g. gold has no shade 3
            self.set(x, y, hexc(colors[shade]))
            self.mat[y][x] = material

    def finish(self):
        """Outline the silhouette in each material's own dark color, then add the ground shadow."""
        edges = []
        for y in range(FRAME):
            for x in range(FRAME):
                m = self.mat[y][x]
                if m is None:
                    continue
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if not self.inside(nx, ny) or self.mat[ny][nx] is None:
                        edges.append((x, y, m))
                        break
        for x, y, m in edges:
            self.set(x, y, hexc(MATERIALS[m]["o"]))
        shadow(self, 15.5, 31.2, 12.5, 2.2, SHADOW)
        return self.px


def column_shade(x, x0, x1):
    """Cylinder shading across a round wall: lit on the left, dark on the right."""
    t = (x - x0) / max(1, x1 - x0)
    return 0 if t < 0.2 else 1 if t < 0.52 else 2 if t < 0.8 else 3


def darker(shade):
    return min(3, shade + 1)


def stone_wall(c, x0, x1, y0, y1, course=4):
    """Round stone wall with staggered brick joints."""
    for y in range(y0, y1 + 1):
        row = y - y0
        joint_offset = 0 if (row // course) % 2 == 0 else 3
        for x in range(x0, x1 + 1):
            shade = column_shade(x, x0, x1)
            if row % course == course - 1:
                shade = darker(shade)  # mortar line
            elif (x - x0 + joint_offset) % 6 == 5 and x0 < x < x1:
                shade = darker(shade)  # vertical joint
            c.put(x, y, "stone", shade)
    # A highlight running down the lit side
    for y in range(y0, y1 + 1):
        if (y - y0) % course != course - 1:
            c.set(x0 + 1, y, hexc(STONE["hl"]))


def foundation(c, x0, x1, y0=29):
    """Base flares out one pixel on each side."""
    for y in range(y0, 32):
        for x in range(x0 - 1, x1 + 2):
            c.put(x, y, "stone", darker(column_shade(x, x0 - 1, x1 + 1)))


def parapet(c, x0, x1, y0, pattern):
    """Crenellated top: a band of wall with merlons above it. `pattern` uses M for merlon."""
    stone_wall(c, x0, x1, y0, y0 + 2, course=3)
    for i, ch in enumerate(pattern):
        if ch == "M":
            x = x0 + i
            for y in (y0 - 2, y0 - 1):
                c.put(x, y, "stone", column_shade(x, x0, x1))
    # Shadow cast by the parapet onto the wall below
    for x in range(x0 + 1, x1):
        c.put(x, y0 + 3, "stone", 3)


def slit(c, x, y, h=3):
    for yy in range(y, y + h):
        c.set(x, yy, DARK)
    c.put(x, y + h, "stone", 0)  # sill


def door(c, x0, y0):
    """4-wide arched wooden door, bottom at y = 31."""
    for y in range(y0, 32):
        for x in range(x0, x0 + 4):
            if y == y0 and x in (x0, x0 + 3):
                continue  # rounded top corners
            c.put(x, y, "wood", 2 if x < x0 + 2 else 3)
    for y in range(y0 + 1, 32):
        c.put(x0 + 1, y, "wood", 1)
    c.set(x0 + 2, y0 + 3, hexc(GOLD[1]))  # handle


def cone_roof(c, apex_y, eave_y, half_width, cx=15.5, mat="roof"):
    """Conical shingled roof."""
    for y in range(apex_y, eave_y + 1):
        t = (y - apex_y) / max(1, eave_y - apex_y)
        hw = 0.5 + t * (half_width - 0.5)
        x0, x1 = round(cx - hw), round(cx + hw) - 1
        for x in range(x0, x1 + 1):
            shade = column_shade(x, x0, x1)
            if (y - apex_y) % 3 == 2:
                shade = darker(shade)  # shingle row
            c.put(x, y, mat, shade)
    # Eave: a dark lip along the bottom
    t_x0, t_x1 = round(cx - half_width), round(cx + half_width) - 1
    for x in range(t_x0, t_x1 + 1):
        c.put(x, eave_y, mat, 3)


def level_1():
    """Wooden lookout on a short stone footing."""
    c = TowerCanvas()
    stone_wall(c, 9, 22, 22, 31, course=3)
    foundation(c, 9, 22)
    # Wooden lookout box
    for y in range(13, 22):
        for x in range(6, 26):
            shade = column_shade(x, 6, 25)
            if (x - 6) % 3 == 2:
                shade = darker(shade)  # plank seams
            c.put(x, y, "wood", shade)
    for x in range(6, 26):
        c.put(x, 13, "wood", 3)  # top beam
        c.put(x, 17, "wood", 3)  # middle beam
        c.put(x, 21, "wood", 3)  # bottom beam
    for x in range(8, 24):
        c.put(x, 22, "stone", 3)  # shadow under the box
    # Railing posts and rail
    for x in (6, 11, 15, 16, 20, 25):
        for y in range(9, 13):
            c.put(x, y, "wood", column_shade(x, 6, 25))
    for x in range(6, 26):
        c.put(x, 10, "wood", 2)
    slit(c, 10, 18, 2)
    slit(c, 21, 18, 2)
    door(c, 14, 27)
    return c.finish()


def tower_body(c, top):
    stone_wall(c, 7, 24, top, 31)
    foundation(c, 7, 24)
    door(c, 14, 26)


def level_2():
    """Stone tower with battlements."""
    c = TowerCanvas()
    tower_body(c, 11)
    parapet(c, 6, 25, 8, "MMM..MM..MM..MM..MMM")
    slit(c, 11, 16)
    slit(c, 20, 16)
    return c.finish()


def roofed_body(c):
    tower_body(c, 12)
    for x in range(8, 24):
        c.put(x, 12, "stone", 3)  # shadow under the eave


def volley_3():
    """Volley level 3: taller tower with a red conical roof."""
    c = TowerCanvas()
    roofed_body(c)
    cone_roof(c, 1, 11, 12)
    slit(c, 11, 16)
    slit(c, 20, 16)
    return c.finish()


def volley_4():
    """Volley level 4: gold-trimmed roof, banner and flag."""
    c = TowerCanvas()
    roofed_body(c)
    cone_roof(c, 3, 11, 12)
    for x in range(FRAME):  # gold trim along the eave
        if c.mat[11][x] == "roof":
            c.put(x, 11, "gold", 1 if x < 16 else 2)
    # Flag pole and pennant
    for y in range(0, 3):
        c.put(15, y, "gold", 1)
    for y, (x0, x1) in enumerate(((16, 20), (16, 19), (16, 17))):
        for x in range(x0, x1 + 1):
            c.put(x, y, "roof", 1 if y == 0 else 2)
    # Banner hanging under the roof
    for y in range(13, 21):
        for x in range(14, 18):
            c.put(x, y, "roof", 1 if x < 16 else 2)
    for x in range(14, 18):
        c.put(x, 13, "gold", 1)
    c.put(14, 20, "stone", column_shade(14, 7, 24))  # swallowtail cut shows the wall behind
    c.put(17, 20, "stone", column_shade(17, 7, 24))
    c.set(15, 16, hexc(GOLD[0]))
    c.set(16, 16, hexc(GOLD[1]))
    c.set(15, 17, hexc(GOLD[1]))
    c.set(16, 17, hexc(GOLD[2]))
    # Gold band around the wall
    for x in range(7, 25):
        c.put(x, 23, "gold", 1 if column_shade(x, 7, 24) < 2 else 2)
    slit(c, 10, 16)
    slit(c, 21, 16)
    return c.finish()


# ----------------------------------------------------------------------
# Archer paths. Sniper: a tall, slender tower with a slate-blue roof (sniper_3/4 below).
# Volley: the broader red-roofed tower (volley_3/4 above).
# ----------------------------------------------------------------------

def slender_body(c):
    """Narrow stone tower reaching up under the roof."""
    stone_wall(c, 10, 21, 8, 31)
    foundation(c, 10, 21)
    door(c, 14, 27)
    for x in range(11, 21):
        c.put(x, 8, "stone", 3)  # Shadow under the eave
    slit(c, 15, 11)  # One column of windows (side by side they read as a face)
    slit(c, 15, 19)


def sniper_3():
    """Sniper level 3: slender tower with a slate-blue cone roof."""
    c = TowerCanvas()
    slender_body(c)
    cone_roof(c, 0, 7, 9, mat="slate")
    return c.finish()


def sniper_4():
    """Sniper level 4: taller spire with gold trim, a finial, a blue pennant and a gold band."""
    c = TowerCanvas()
    slender_body(c)
    for x in range(10, 22):
        c.put(x, 23, "gold", 1 if column_shade(x, 10, 21) < 2 else 2)
    cone_roof(c, 2, 7, 9, mat="slate")
    for x in range(FRAME):  # Gold trim along the eave
        if c.mat[7][x] == "slate":
            c.put(x, 7, "gold", 1 if x < 16 else 2)
    c.put(15, 1, "gold", 0)  # Finial
    c.put(15, 0, "gold", 1)
    for y, (x0, x1) in enumerate(((16, 19), (16, 18), (16, 16))):  # Blue pennant
        for x in range(x0, x1 + 1):
            c.put(x, y, "slate", 1 if y == 0 else 2)
    return c.finish()


# ======================================================================
# Shared shapes for the other towers
# ======================================================================

def cylinder(c, x0, x1, y0, y1, mat, course=None):
    """A round column of any material, lit from the left. `course` adds brick lines."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            shade = column_shade(x, x0, x1)
            if course and (y - y0) % course == course - 1:
                shade = darker(shade)
            c.put(x, y, mat, shade)


def disc(c, cx, cy, rx, ry, mat):
    """A filled ellipse, shaded from the upper left."""
    top_shade = 3 if 3 in MATERIALS[mat] else 2
    for y in range(FRAME):
        for x in range(FRAME):
            dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
            if dx * dx + dy * dy > 1:
                continue
            light = (dx + 0.45) ** 2 + (dy + 0.45) ** 2
            shade = 0 if light < 0.35 else 1 if light < 0.8 else 2 if light < 1.4 else 3
            c.put(x, y, mat, min(shade, top_shade))


def fire_orb(c, cx, cy, r, tongues=2):
    """A ball of fire with flame tongues licking upward."""
    disc(c, cx, cy, r, r, "fire")
    for i in range(tongues):
        tx = round(cx - r * 0.5 + i * r / max(1, tongues - 1)) if tongues > 1 else round(cx)
        for k in range(1, 3 + (1 if i == tongues // 2 else 0)):
            c.put(tx, round(cy - r) - k + 1, "fire", 1 if k < 2 else 2)
    core = max(1.0, r * 0.45)
    for y in range(FRAME):
        for x in range(FRAME):
            if ((x + 0.5 - cx + 0.6) / core) ** 2 + ((y + 0.5 - cy + 0.6) / core) ** 2 <= 1:
                c.put(x, y, "fire", 0)
    c.set(round(cx - r * 0.35) - 1, round(cy - r * 0.35) - 1, hexc(FIRE["hot"]))


def spark_orb(c, cx, cy, r, bolts):
    """A crackling ball of lightning with short bolts. Each bolt is a start point then steps."""
    disc(c, cx, cy, r, r, "spark")
    c.put(round(cx) - 1, round(cy) - 1, "spark", 0)
    c.put(round(cx), round(cy) - 1, "spark", 0)
    for path in bolts:
        x, y = path[0]
        c.put(x, y, "bolt", 1)
        for dx, dy in path[1:]:
            x, y = x + dx, y + dy
            c.put(x, y, "bolt", 1)


def crystal(c, cx, top, bottom, half):
    """A faceted vertical crystal: pointed top, slightly narrower bottom."""
    mid = top + (bottom - top) * 0.35
    for y in range(top, bottom + 1):
        if y < mid:
            w = half * (y - top + 0.5) / (mid - top)
        else:
            w = half * (1 - 0.25 * (y - mid) / max(1, bottom - mid))
        for x in range(FRAME):
            dx = x + 0.5 - cx
            if abs(dx) > w + 0.25:
                continue
            shade = 0 if dx < -w * 0.35 else 1 if dx < 0.3 else 2 if dx < w * 0.6 else 3
            c.put(x, y, "crystal", shade)
    c.put(round(cx) - 1, top + 2, "crystal", 0)


def plinth(c, x0, x1, y0, y1=31, steps=2):
    """Stepped stone base that widens toward the ground."""
    h = y1 - y0 + 1
    for i in range(steps):
        sy0 = y0 + i * h // steps
        sy1 = y0 + (i + 1) * h // steps - 1
        grow = i * 2
        for y in range(sy0, sy1 + 1):
            for x in range(x0 - grow, x1 + grow + 1):
                shade = column_shade(x, x0 - grow, x1 + grow)
                if y == sy0:
                    shade = 0 if shade < 2 else 1  # lit top edge of each step
                c.put(x, y, "stone", shade)


# ======================================================================
# Fireball tower: a brazier on a pillar. The fire sits at (15.5, 6) on every level.
# ======================================================================

def brazier(c, x0, x1, y0, gold=False):
    """Iron (or gold) bowl: 4 rows tall, wider at the top."""
    mat = "gold" if gold else "iron"
    for i, y in enumerate(range(y0, y0 + 4)):
        for x in range(x0 + i, x1 - i + 1):
            shade = 0 if i == 0 else column_shade(x, x0 + i, x1 - i)
            c.put(x, y, mat, min(shade, 2) if gold else shade)


def fireball_1():
    c = TowerCanvas()
    cylinder(c, 12, 19, 14, 31, "stone", course=4)
    foundation(c, 12, 19)
    brazier(c, 9, 22, 10)
    fire_orb(c, 15.5, 6.5, 3.5)
    return c.finish()


def fireball_2():
    c = TowerCanvas()
    cylinder(c, 11, 20, 14, 31, "stone", course=4)
    foundation(c, 11, 20)
    for x in range(11, 21):
        c.put(x, 22, "gold", 1 if x < 17 else 2)
    brazier(c, 8, 23, 10, gold=True)
    fire_orb(c, 15.5, 6, 4.5, tongues=3)
    return c.finish()


def inferno_3():
    """Inferno level 3: obsidian pillar with glowing lava cracks."""
    c = TowerCanvas()
    cylinder(c, 10, 21, 14, 31, "obsidian", course=5)
    for y in (30, 31):
        for x in range(9, 23):
            c.put(x, y, "obsidian", darker(column_shade(x, 9, 22)))
    # Glowing lava cracks
    for x, y in ((13, 16), (14, 17), (14, 18), (13, 19), (14, 20), (18, 21), (17, 22), (18, 23),
                 (18, 24), (12, 25), (13, 26), (13, 27), (17, 28)):
        c.put(x, y, "fire", 1)
    for x, y in ((14, 18), (18, 23), (13, 26)):
        c.put(x, y, "fire", 0)
    brazier(c, 7, 24, 10, gold=True)
    fire_orb(c, 15.5, 5.5, 5, tongues=3)
    return c.finish()


def inferno_4():
    """Inferno level 4: wider pillar split by lava, flames spilling over the rim, embers."""
    c = TowerCanvas()
    cylinder(c, 9, 22, 14, 31, "obsidian", course=5)
    for y in (30, 31):
        for x in range(8, 24):
            c.put(x, y, "obsidian", darker(column_shade(x, 8, 23)))
    for x, y in ((12, 15), (13, 16), (13, 17), (12, 18), (13, 19), (13, 20), (14, 21),
                 (19, 16), (18, 17), (19, 18), (19, 19), (18, 20), (18, 22), (19, 23), (19, 24),
                 (11, 23), (12, 24), (12, 25), (11, 26), (16, 26), (16, 27), (17, 28), (15, 29)):
        c.put(x, y, "fire", 1)
    for x, y in ((13, 17), (19, 19), (12, 25), (16, 27)):
        c.put(x, y, "fire", 0)
    brazier(c, 6, 25, 10, gold=True)
    fire_orb(c, 15.5, 5, 5.5, tongues=4)
    for x, y in ((6, 9), (7, 8), (25, 9), (24, 8)):  # Flames licking over the rim
        c.put(x, y, "fire", 1)
    for x, y in ((4, 5), (27, 3), (9, 0), (23, 1)):
        c.put(x, y, "ember", 0)
    return c.finish()


def molten_rock(c, cx, cy, r):
    """A dark rock cracked open by fire, with flames streaming off the top."""
    disc(c, cx, cy, r, r * 0.95, "obsidian")
    k = r / 4.5
    for dx, dy in ((-2, -1), (-1, -1), (-1, 0), (0, 0), (1, 0), (1, 1), (2, 1), (0, -3), (0, -2),
                   (1, -2), (-2, 2), (-1, 2), (2, -1), (3, -1)):
        c.put(round(cx - 0.5 + dx * k), round(cy - 0.5 + dy * k), "fire", 1)
    c.put(round(cx - 0.5), round(cy - 0.5), "fire", 0)
    c.put(round(cx - 0.5 - k), round(cy - 0.5 - k), "fire", 0)
    for tx, h in ((round(cx - r * 0.4), 2), (round(cx + r * 0.3), 3)):
        for i in range(h):
            c.put(tx, round(cy - r) - i, "fire", 1 if i < h - 1 else 2)


def meteor_claws(c, x0, x1, y0, mat):
    """Two prongs rising from the bowl to cradle the rock."""
    for x in (x0, x0 + 1, x1 - 1, x1):
        for y in range(y0 - 3, y0):
            if (x in (x0, x1)) == (y < y0 - 1):
                continue
            c.put(x, y, mat, 1 if x < 16 else 2)


def meteor_3():
    """Meteor level 3: banded stone pillar, iron claws holding a molten rock."""
    c = TowerCanvas()
    cylinder(c, 11, 20, 14, 31, "stone", course=4)
    foundation(c, 11, 20)
    for y in (18, 25):
        for x in range(11, 21):
            c.put(x, y, "iron", column_shade(x, 11, 20))
    brazier(c, 8, 23, 10)
    meteor_claws(c, 8, 23, 10, "iron")
    molten_rock(c, 15.5, 6, 4.5)
    return c.finish()


def meteor_4():
    """Meteor level 4: gold claws, a bigger rock and two burning chunks orbiting it."""
    c = TowerCanvas()
    cylinder(c, 10, 21, 14, 31, "stone", course=4)
    foundation(c, 10, 21)
    for y in (18, 25):
        for x in range(10, 22):
            c.put(x, y, "gold", 1 if x < 17 else 2)
    brazier(c, 7, 24, 10, gold=True)
    meteor_claws(c, 7, 24, 10, "gold")
    molten_rock(c, 15.5, 5.5, 5.5)
    for cx, cy in ((4.5, 5), (27, 9)):
        disc(c, cx, cy, 1.6, 1.6, "obsidian")
        c.put(round(cx - 0.5), round(cy - 0.5), "fire", 1)
    return c.finish()


# ======================================================================
# Zap tower: a tesla coil. The orb sits at (15.5, 6) on every level.
# ======================================================================

def coil(c, x0, x1, y0, y1):
    """Copper column wrapped in coil bands."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            shade = column_shade(x, x0, x1)
            if (y - y0) % 2 == 1:
                shade = darker(shade)
            c.put(x, y, "copper", shade)


def ring(c, cx, y, half, mat):
    """A flat 2-row ring around a column."""
    x0, x1 = round(cx - half), round(cx + half) - 1
    for yy in (y, y + 1):
        for x in range(x0, x1 + 1):
            shade = column_shade(x, x0, x1)
            c.put(x, yy, mat, shade if yy == y else darker(shade))


def zap_1():
    c = TowerCanvas()
    cylinder(c, 9, 22, 24, 31, "stone", course=4)
    foundation(c, 9, 22)
    coil(c, 13, 18, 10, 23)
    ring(c, 15.5, 22, 5, "stone")
    spark_orb(c, 15.5, 6, 3.2, [((12, 4), (-1, -1), (-1, 0)), ((19, 7), (1, 1), (1, 0))])
    return c.finish()


def zap_2():
    c = TowerCanvas()
    cylinder(c, 8, 23, 23, 31, "stone", course=4)
    foundation(c, 8, 23)
    coil(c, 13, 18, 10, 22)
    ring(c, 15.5, 12, 5.5, "copper")
    ring(c, 15.5, 17, 5.5, "copper")
    spark_orb(c, 15.5, 6, 3.6, [((12, 4), (-1, -1), (-1, 0), (-1, -1)),
                                 ((19, 7), (1, 1), (1, 0), (1, 1)), ((15, 2), (0, -1), (1, -1))])
    return c.finish()


def storm_3():
    """Storm level 3: gold-ringed coil throwing bolts in every direction."""
    c = TowerCanvas()
    cylinder(c, 8, 23, 23, 31, "stone", course=4)
    foundation(c, 8, 23)
    for x in range(8, 24):
        c.put(x, 26, "gold", 1 if x < 18 else 2)
    coil(c, 13, 18, 10, 22)
    ring(c, 15.5, 11, 7, "gold")
    ring(c, 15.5, 15, 6, "copper")
    ring(c, 15.5, 19, 6, "copper")
    spark_orb(c, 15.5, 5.5, 4.2, [((11, 4), (-1, -1), (-1, 0), (-1, 1), (-1, 0)),
                                   ((20, 6), (1, -1), (1, 0), (1, 1), (1, 0)),
                                   ((15, 1), (0, -1)), ((7, 10), (-1, 1), (-1, 0)),
                                   ((24, 10), (1, 1), (1, 0))])
    return c.finish()


def antenna(c, x, top, bottom, orb_r):
    """A thin copper rod with a small spark orb on top."""
    for y in range(top + 2, bottom + 1):
        c.put(x, y, "copper", 1)
        c.put(x + 1, y, "copper", 3)
    disc(c, x + 1, top + 1, orb_r, orb_r, "spark")


def storm_4():
    """Storm level 4: the coil plus two antennas, with bolts leaping between all three orbs."""
    c = TowerCanvas()
    cylinder(c, 6, 25, 23, 31, "stone", course=4)
    foundation(c, 6, 25)
    for x in range(6, 26):
        c.put(x, 26, "gold", 1 if x < 18 else 2)
    antenna(c, 4, 7, 24, 1.8)
    antenna(c, 26, 7, 24, 1.8)
    coil(c, 13, 18, 10, 22)
    ring(c, 15.5, 11, 7, "gold")
    ring(c, 15.5, 15, 6, "copper")
    ring(c, 15.5, 19, 6, "copper")
    spark_orb(c, 15.5, 5, 4.2, [((11, 4), (-1, 1), (-1, 0), (-1, 1), (-1, 0), (-1, 1)),
                                 ((20, 4), (1, 1), (1, 0), (1, 1), (1, 0), (1, 1)),
                                 ((15, 0), (1, 0)), ((5, 4), (0, -1), (-1, -1)),
                                 ((27, 4), (0, -1), (1, -1))])
    return c.finish()


def overcharge_3():
    """Overcharge level 3: squat, heavy coil caged in iron under a big orb."""
    c = TowerCanvas()
    cylinder(c, 7, 24, 24, 31, "stone", course=4)
    foundation(c, 7, 24)
    coil(c, 11, 20, 11, 23)
    ring(c, 15.5, 13, 7.5, "iron")
    ring(c, 15.5, 19, 7.5, "iron")
    spark_orb(c, 15.5, 5.5, 4.8, [((10, 6), (-1, 0), (-1, 1)), ((21, 6), (1, 0), (1, 1)),
                                   ((15, 0), (0, -1))])
    return c.finish()


def overcharge_4():
    """Overcharge level 4: gold-capped capacitors on each side and an even bigger orb."""
    c = TowerCanvas()
    cylinder(c, 6, 25, 24, 31, "stone", course=4)
    foundation(c, 6, 25)
    for x in range(6, 26):
        c.put(x, 27, "gold", 1 if x < 18 else 2)
    for x0 in (4, 24):  # Capacitors
        cylinder(c, x0, x0 + 3, 15, 23, "copper", course=2)
        for x in range(x0, x0 + 4):
            c.put(x, 14, "gold", 1 if x < x0 + 2 else 2)
        c.put(x0 + 1, 13, "bolt", 1)
        c.put(x0 + 2, 12, "bolt", 1)
    coil(c, 11, 20, 11, 23)
    ring(c, 15.5, 13, 7.5, "gold")
    ring(c, 15.5, 19, 7.5, "iron")
    spark_orb(c, 15.5, 5.5, 5.5, [((9, 6), (-1, 0), (-1, 1), (-1, 0)),
                                   ((22, 6), (1, 0), (1, 1), (1, 0)), ((15, 0), (0, -1))])
    return c.finish()


# ======================================================================
# Beam tower: a crystal on a stepped plinth. The beam starts at y 17 / 13 / 11 by level;
# level 3 adds side crystals centered near (8, 14.5) and (24, 14.5).
# ======================================================================

def beam_1():
    c = TowerCanvas()
    plinth(c, 10, 21, 23, steps=2)
    crystal(c, 15.5, 11, 23, 3.5)
    return c.finish()


def beam_2():
    c = TowerCanvas()
    plinth(c, 10, 21, 20, steps=3)
    crystal(c, 15.5, 6, 20, 4)
    return c.finish()


def prism_3():
    """Prism level 3: a center crystal with a smaller one on each side pillar."""
    c = TowerCanvas()
    for px in (6, 22):  # side pillars
        cylinder(c, px, px + 3, 18, 31, "stone", course=3)
    plinth(c, 10, 21, 18, steps=3)
    for x in range(10, 22):
        c.put(x, 18, "gold", 1 if x < 17 else 2)
    crystal(c, 8, 10, 18, 2.5)
    crystal(c, 24, 10, 18, 2.5)
    crystal(c, 15.5, 3, 18, 4.5)
    return c.finish()


def prism_4():
    """Prism level 4: bigger side crystals, gold pillars and two floating shards."""
    c = TowerCanvas()
    for px in (5, 23):  # side pillars
        cylinder(c, px, px + 3, 18, 31, "stone", course=3)
        for x in range(px, px + 4):
            c.put(x, 18, "gold", 1 if x < px + 2 else 2)
    plinth(c, 10, 21, 18, steps=3)
    for x in range(10, 22):
        c.put(x, 18, "gold", 1 if x < 17 else 2)
    crystal(c, 7, 8, 18, 3)
    crystal(c, 25, 8, 18, 3)
    crystal(c, 15.5, 2, 18, 4.8)
    crystal(c, 3, 1, 6, 1.3)  # Floating shards
    crystal(c, 29, 1, 6, 1.3)
    return c.finish()


def focus_3():
    """Focus level 3: one big crystal with a gold lens ring around it."""
    c = TowerCanvas()
    plinth(c, 10, 21, 19, steps=3)
    crystal(c, 15.5, 2, 19, 5.5)
    ring(c, 15.5, 12, 7, "gold")
    return c.finish()


def focus_4():
    """Focus level 4: a taller crystal with a bright core and two gold lens rings."""
    c = TowerCanvas()
    plinth(c, 9, 22, 19, steps=3)
    for x in range(9, 23):
        c.put(x, 19, "gold", 1 if x < 17 else 2)
    crystal(c, 15.5, 0, 19, 6)
    for y in range(4, 17):  # Glowing core
        c.put(15, y, "crystal", 0)
    ring(c, 15.5, 8, 7.5, "gold")
    ring(c, 15.5, 14, 8, "gold")
    return c.finish()


# ======================================================================
# Oven: a brick kiln with a glowing grate (glow at y 20) and a chimney.
# ======================================================================

def kiln(c, x0, x1, top, bottom=31):
    """Brick dome: rounded top, brick courses, lit from the left."""
    cx = (x0 + x1 + 1) / 2
    hw = (x1 - x0 + 1) / 2
    dome = top + hw * 0.55
    for y in range(top, bottom + 1):
        if y < dome:
            v = (dome - y) / (dome - top)
            w = hw * (1 - v * v) ** 0.5
        else:
            w = hw
        row = y - top
        for x in range(round(cx - w), round(cx + w)):
            shade = column_shade(x, x0, x1)
            if row % 3 == 2 or (x + (row // 3) * 2) % 5 == 0:
                shade = darker(shade)
            c.put(x, y, "brick", shade)


def grate(c, x0, x1, y0, y1):
    """Glowing fire opening with iron bars."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            heat = 0 if y >= y1 - 1 else 1 if y >= y0 + 2 else 2
            c.put(x, y, "fire", heat)
    for x in range(x0 + 1, x1, 2):
        for y in range(y0, y1 + 1):
            c.put(x, y, "iron", 2)
    for x in range(x0 - 1, x1 + 2):
        c.put(x, y0 - 1, "iron", 1)
        c.put(x, y1 + 1, "iron", 2)
    for y in range(y0, y1 + 1):
        c.put(x0 - 1, y, "iron", 1)
        c.put(x1 + 1, y, "iron", 2)


def chimney(c, x0, x1, top, bottom, smoke=False):
    cylinder(c, x0, x1, top, bottom, "brick", course=3)
    for x in range(x0 - 1, x1 + 2):
        c.put(x, top, "iron", column_shade(x, x0 - 1, x1 + 1))
    if smoke:
        for x, y, r in ((x0 + 1.5, top - 3, 1.6), (x0 + 3, top - 6, 1.2)):
            c.ellipse(x, y, r, r * 0.9, hexc("#c9ccd6", 190))


def oven_1():
    c = TowerCanvas()
    chimney(c, 19, 21, 7, 16)
    kiln(c, 7, 24, 12)
    grate(c, 12, 19, 18, 23)
    return c.finish()


def oven_2():
    c = TowerCanvas()
    chimney(c, 19, 22, 4, 14, smoke=True)
    kiln(c, 6, 25, 10)
    grate(c, 11, 20, 17, 23)
    for x in range(6, 26):
        c.put(x, 27, "iron", column_shade(x, 6, 25))
    return c.finish()


def oven_3():
    c = TowerCanvas()
    chimney(c, 7, 10, 5, 14, smoke=True)
    chimney(c, 21, 24, 3, 14, smoke=True)
    kiln(c, 5, 26, 9)
    grate(c, 10, 21, 16, 23)
    for y in (13, 27):
        for x in range(5, 27):
            if c.mat[y][x] is not None:
                c.put(x, y, "gold", 1 if x < 18 else 2)
    return c.finish()


TOWERS = {
    "archer": (level_1, level_2, sniper_3, sniper_4, volley_3, volley_4),
    "fireball": (fireball_1, fireball_2, inferno_3, inferno_4, meteor_3, meteor_4),
    "zap": (zap_1, zap_2, storm_3, storm_4, overcharge_3, overcharge_4),
    "beam": (beam_1, beam_2, focus_3, focus_4, prism_3, prism_4),
    "oven": (oven_1, oven_2, oven_3),
}


def build_sheet(name="archer"):
    sheet = blank(FRAME * max(5, len(TOWERS[name])), FRAME)
    for i, draw in enumerate(TOWERS[name]):
        paste(sheet, draw(), i * FRAME, 0)
    return sheet


if __name__ == "__main__":
    import os
    which = sys.argv[1] if len(sys.argv) > 1 else "archer"
    out_dir = sys.argv[2] if len(sys.argv) > 2 else "wip"
    for name in (TOWERS if which == "all" else [which]):
        path = os.path.join(out_dir, f"tower_{name}.png")
        write_png(path, build_sheet(name))
        print("wrote", path)
