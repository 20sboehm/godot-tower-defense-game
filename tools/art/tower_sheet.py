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
MATERIALS = {"stone": STONE, "wood": WOOD, "roof": ROOF, "gold": GOLD}


class TowerCanvas(Canvas):
    def __init__(self):
        super().__init__(FRAME, FRAME)
        self.mat = [[None] * FRAME for _ in range(FRAME)]

    def put(self, x, y, material, shade):
        if self.inside(x, y):
            self.set(x, y, hexc(MATERIALS[material][shade]))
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


def build_sheet():
    sheet = blank(FRAME * 5, FRAME)
    for i, draw in enumerate((level_1, level_2, level_3, level_4)):
        paste(sheet, draw(), i * FRAME, 0)
    return sheet


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "wip/tower_archer.png"
    write_png(out, build_sheet())
    print("wrote", out)
