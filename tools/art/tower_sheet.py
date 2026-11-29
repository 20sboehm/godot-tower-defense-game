"""Draws the archer tower sheet in the game's layout: 160x32, one 32x32 frame per level
(levels 1-4, frame 5 left empty like the original).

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
MATERIALS = {"stone": STONE, "wood": WOOD, "roof": ROOF, "gold": GOLD, "iron": IRON,
             "obsidian": OBSIDIAN, "fire": FIRE, "copper": COPPER, "spark": SPARK,
             "crystal": CRYSTAL, "brick": BRICK, "bolt": BOLT}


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


def cone_roof(c, apex_y, eave_y, half_width, cx=15.5):
    """Conical shingled roof."""
    for y in range(apex_y, eave_y + 1):
        t = (y - apex_y) / max(1, eave_y - apex_y)
        hw = 0.5 + t * (half_width - 0.5)
        x0, x1 = round(cx - hw), round(cx + hw) - 1
        for x in range(x0, x1 + 1):
            shade = column_shade(x, x0, x1)
            if (y - apex_y) % 3 == 2:
                shade = darker(shade)  # shingle row
            c.put(x, y, "roof", shade)
    # Eave: a dark lip along the bottom
    t_x0, t_x1 = round(cx - half_width), round(cx + half_width) - 1
    for x in range(t_x0, t_x1 + 1):
        c.put(x, eave_y, "roof", 3)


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


def level_3():
    """Taller tower with a red conical roof."""
    c = TowerCanvas()
    roofed_body(c)
    cone_roof(c, 1, 11, 12)
    slit(c, 11, 16)
    slit(c, 20, 16)
    return c.finish()


def level_4():
    """Fortified tower: gold-trimmed roof, banner and flag."""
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


def fireball_3():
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


def zap_3():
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


def beam_3():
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
    "archer": (level_1, level_2, level_3, level_4),
    "fireball": (fireball_1, fireball_2, fireball_3),
    "zap": (zap_1, zap_2, zap_3),
    "beam": (beam_1, beam_2, beam_3),
    "oven": (oven_1, oven_2, oven_3),
}


def build_sheet(name="archer"):
    sheet = blank(FRAME * 5, FRAME)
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
