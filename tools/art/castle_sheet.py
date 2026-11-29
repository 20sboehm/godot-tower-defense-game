"""Draws the player's castle (64x64) in the same style as the towers.

Layout keeps the original silhouette and footprint: a keep in the middle, a battlemented
front wall with the gate, and two round corner towers with red cone roofs.
"""
import sys

from draw import Canvas, hexc, shadow
from pngio import write_png
from tower_sheet import (MATERIALS, STONE, GOLD, ROOF, DARK, SHADOW,
                         column_shade, darker, stone_wall, cone_roof)

SIZE = 64
WINDOW_LIGHT = {"o": "#4a2f14", 0: "#ffe9a0", 1: "#f4c35a", 2: "#d18e35"}


class CastleCanvas(Canvas):
    def __init__(self):
        super().__init__(SIZE, SIZE)
        self.mat = [[None] * SIZE for _ in range(SIZE)]

    def put(self, x, y, material, shade):
        if self.inside(x, y):
            self.set(x, y, hexc(MATERIALS[material][shade]))
            self.mat[y][x] = material

    def clear(self, x0, y0, x1, y1):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if self.inside(x, y):
                    self.set(x, y, (0, 0, 0, 0))
                    self.mat[y][x] = None

    def finish(self):
        edges = []
        for y in range(SIZE):
            for x in range(SIZE):
                m = self.mat[y][x]
                if m is None:
                    continue
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if not self.inside(nx, ny) or self.mat[ny][nx] is None:
                        edges.append((x, y, m))
                        break
        for x, y, m in edges:
            self.set(x, y, hexc(MATERIALS[m]["o"]))
        shadow(self, 32, 63.2, 30, 2.4, SHADOW)
        return self.px


def flat_wall(c, x0, x1, y0, y1, course=4):
    """A straight wall facing the viewer: evenly lit, slightly darker toward the right."""
    for y in range(y0, y1 + 1):
        row = y - y0
        offset = 0 if (row // course) % 2 == 0 else 3
        for x in range(x0, x1 + 1):
            shade = 1 if (x - x0) < (x1 - x0) * 0.72 else 2
            if row % course == course - 1 or (x - x0 + offset) % 6 == 5:
                shade = darker(shade)
            c.put(x, y, "stone", shade)


def merlons(c, x0, x1, y, pattern_unit=(3, 2), shade_fn=None):
    """Battlements on top of a wall whose top row is y."""
    on, off = pattern_unit
    for x in range(x0, x1 + 1):
        if (x - x0) % (on + off) < on:
            for yy in (y - 2, y - 1):
                c.put(x, yy, "stone", shade_fn(x) if shade_fn else 1)


def lit_window(c, x, y, w=2, h=4):
    """Arched window with warm light inside."""
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            if yy == y and w > 2 and xx in (x, x + w - 1):
                continue
            light = 0 if yy == y + 1 and xx == x else 1 if yy < y + h - 1 else 2
            c.set(xx, yy, hexc(WINDOW_LIGHT[light]))
    for xx in range(x - 1, x + w + 1):
        c.put(xx, y + h, "stone", 0)  # sill


def gate(c, x0, x1, top):
    """Big arched wooden gate in a stone frame, bottom at the image edge."""
    cx = (x0 + x1) / 2
    hw = (x1 - x0 + 1) / 2
    for y in range(top - 1, SIZE):
        for x in range(x0 - 1, x1 + 2):
            dx = abs(x + 0.5 - cx - 0.5)
            arch_y = top - 1 + max(0, (dx / (hw + 1)) ** 4 * 3) - 3 * (1 - (dx / (hw + 1)) ** 2)
            if y >= arch_y + 3:
                c.put(x, y, "stone", 0 if x < cx else 2)  # arch stones
    for y in range(top, SIZE):
        for x in range(x0, x1 + 1):
            dx = abs(x + 0.5 - cx - 0.5)
            arch_y = top + 3 - 3 * (1 - (dx / hw) ** 2)
            if y < arch_y:
                continue
            plank = (x - x0) % 3 == 2
            shade = 3 if plank else (1 if x < cx else 2)
            c.put(x, y, "wood", shade)
    for y in (top + 5, top + 11):  # iron bands with gold studs
        for x in range(x0, x1 + 1):
            c.set(x, y, DARK)
        c.set(x0 + 1, y, hexc(GOLD[1]))
        c.set(x1 - 1, y, hexc(GOLD[1]))
    c.set(int(cx) + 1, top + 8, hexc(GOLD[0]))  # ring handle


def round_tower(c, x0, x1, top, roof_apex, roof_half_width):
    stone_wall(c, x0, x1, top, SIZE - 1)
    for y in (SIZE - 2, SIZE - 1):  # foundation flare
        for x in range(x0 - 1, x1 + 2):
            c.put(x, y, "stone", darker(column_shade(x, x0 - 1, x1 + 1)))
    for x in range(x0 + 1, x1):
        c.put(x, top, "stone", 3)  # shadow under the eave
    cone_roof(c, roof_apex, top - 1, roof_half_width, cx=(x0 + x1 + 1) / 2)


def build():
    c = CastleCanvas()

    # Keep, behind the front wall
    kx0, kx1 = 22, 41
    stone_wall(c, kx0, kx1, 18, 40)
    for x in range(kx0 + 1, kx1):
        c.put(x, 18, "stone", 3)
    cone_roof(c, 4, 17, 13, cx=32)
    for x in range(SIZE):  # gold trim along the keep's eave
        if c.mat[17][x] == "roof":
            c.put(x, 17, "gold", 1 if x < 32 else 2)
    for y in range(0, 5):  # flag
        c.put(31, y, "gold", 1)
    for y, (fx0, fx1) in enumerate(((32, 38), (32, 37), (32, 35))):
        for x in range(fx0, fx1 + 1):
            c.put(x, y, "roof", 1 if y == 0 else 2)
    lit_window(c, 26, 22)
    lit_window(c, 36, 22)
    # Banner on the keep
    for y in range(20, 31):
        for x in range(30, 34):
            c.put(x, y, "roof", 1 if x < 32 else 2)
    for x in range(30, 34):
        c.put(x, 20, "gold", 1)
    c.put(30, 30, "stone", column_shade(30, kx0, kx1))
    c.put(33, 30, "stone", column_shade(33, kx0, kx1))
    c.set(31, 24, hexc(GOLD[0]))
    c.set(32, 24, hexc(GOLD[1]))
    c.set(31, 25, hexc(GOLD[1]))
    c.set(32, 25, hexc(GOLD[2]))

    # Front wall with battlements and the gate
    wx0, wx1, wtop = 12, 51, 40
    for x in range(wx0, wx1 + 1):  # wall walk shadow cast onto the keep
        c.put(x, wtop - 3, "stone", 3) if kx0 <= x <= kx1 else None
    flat_wall(c, wx0, wx1, wtop, SIZE - 1)
    merlons(c, wx0, wx1, wtop)
    for x in range(wx0, wx1 + 1):
        c.put(x, wtop, "stone", 0 if x < 40 else 1)  # lit top edge of the wall
    gate(c, 27, 36, 48)

    # Corner towers in front, overlapping the wall ends
    round_tower(c, 3, 16, 30, 15, 9)
    round_tower(c, 47, 60, 30, 15, 9)
    for tx in (9, 53):
        lit_window(c, tx, 36)
    for x0 in (3, 47):  # gold band
        for x in range(x0, x0 + 14):
            c.put(x, 46, "gold", 1 if column_shade(x, x0, x0 + 13) < 2 else 2)
    return c.finish()


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "wip/castle.png"
    write_png(out, build())
    print("wrote", out)
