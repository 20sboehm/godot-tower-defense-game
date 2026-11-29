"""Small pixel-art drawing helpers shared by the sprite generators."""
import math

from pngio import CLEAR, blank


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = blank(w, h)

    def inside(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h

    def set(self, x, y, c):
        if self.inside(x, y):
            self.px[y][x] = c

    def get(self, x, y):
        return self.px[y][x] if self.inside(x, y) else CLEAR

    def rect(self, x0, y0, x1, y1, c):
        """Inclusive rectangle."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, c)

    def ellipse(self, cx, cy, rx, ry, c, only_on=None):
        for y in range(self.h):
            for x in range(self.w):
                dx = (x + 0.5 - cx) / rx
                dy = (y + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1 and (only_on is None or only_on(x, y)):
                    self.set(x, y, c)

    def outline(self, color, mask=None):
        """Colors every filled pixel that touches transparency (4-neighbour)."""
        mask = mask or (lambda x, y: self.get(x, y)[3] > 0)
        edge = []
        for y in range(self.h):
            for x in range(self.w):
                if not mask(x, y):
                    continue
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if not mask(nx, ny):
                        edge.append((x, y))
                        break
        for x, y in edge:
            self.set(x, y, color)

    def stamp(self, rows, x0, y0, colors):
        """Draws a text stamp: each character maps to a color in `colors` ('.' = skip)."""
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch in colors:
                    self.set(x0 + x, y0 + y, colors[ch])


def shadow(canvas, cx, cy, rx, ry, color):
    """Soft ground shadow drawn only where the canvas is still empty."""
    canvas.ellipse(cx, cy, rx, ry, color, only_on=lambda x, y: canvas.get(x, y)[3] == 0)


def lerp(a, b, t):
    return a + (b - a) * t


def angle_points(n, radius, cx, cy, start=0.0):
    return [(cx + radius * math.cos(start + 2 * math.pi * i / n),
             cy + radius * math.sin(start + 2 * math.pi * i / n)) for i in range(n)]
