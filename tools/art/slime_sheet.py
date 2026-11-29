"""Draws a slime sprite sheet in the game's layout: 128x64, 4x2 frames of 32x32.

Row 0: frames 0-1 are the walk loop the game plays now (rest, squash);
       frames 2-3 (stretch, settle) allow a smoother 4-frame hop later.
Row 1: frames 4-7 are the death animation (squash, splat, scatter, fade).
"""
import math
import sys

from draw import Canvas, hexc, shadow
from pngio import write_png, hstack, blank, paste

FRAME = 32
CX = 16          # Horizontal center of the frame
BASE = 24        # Bottom of the slime body (matches the old sprite and the hitbox)
BODY_W = 20
BODY_H = 14

PALETTES = {
    "green": {
        "outline": "#10301f", "shade3": "#1d6437", "shade2": "#2b8d42",
        "shade1": "#45b34a", "shade0": "#7fd765", "shine": "#e4ffcc",
    },
}
EYE = hexc("#13232b")
WHITE = hexc("#ffffff")
SHADOW = (18, 36, 30, 85)


def body_profile(v):
    """Half-width (0..1) at normalized height v (0 = bottom, 1 = top), or -1 outside."""
    if v < 0 or v > 1:
        return -1
    w = (1 - v ** 2.3) ** 0.5
    if v < 0.14:
        w *= 0.9 + 0.1 * (v / 0.14) ** 0.5
    return w


def draw_body(c, pal, squash, lift=0, eyes="open", flash=False):
    W = BODY_W * (1 + squash)
    H = BODY_H * (1 - squash * 1.15)
    base = BASE - lift

    shadow(c, CX, BASE + 0.6, W * 0.5, 1.6, SHADOW)

    def uv(x, y):
        return (x + 0.5 - CX) / (W / 2), (base - (y + 0.5)) / H

    def in_body(x, y):
        u, v = uv(x, y)
        w = body_profile(v)
        return w >= 0 and abs(u) <= w

    body = {(x, y) for y in range(FRAME) for x in range(FRAME) if in_body(x, y)}
    for x, y in body:
        u, v = uv(x, y)
        d = math.hypot((u + 0.4) * 0.9, (v - 0.72) * 1.1)
        shade = "shade0" if d < 0.3 else "shade1" if d < 0.72 else "shade2" if d < 1.02 else "shade3"
        if v < 0.12:
            shade = "shade3"
        if flash:
            shade = "shade0" if shade in ("shade1", "shade0") else "shade1"
        c.set(x, y, hexc(pal[shade]))

    # Colored outline
    for x, y in body:
        if any((nx, ny) not in body for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
            c.set(x, y, hexc(pal["outline"]))

    def interior(x, y):
        return (x, y) in body and c.get(x, y) != hexc(pal["outline"])

    # Shine: a small blob and a dot, upper left
    sx, sy = round(CX - W * 0.24), round(base - H * 0.72)
    for px, py in ((sx, sy), (sx + 1, sy), (sx, sy + 1), (sx + 2, sy - 1)):
        if interior(px, py):
            c.set(px, py, hexc(pal["shine"]))

    # Face, mirrored around the center so it stays symmetric every frame
    ey = round(base - H * 0.42)
    lx = round(CX - W * 0.17) - 1
    rx = FRAME - lx - 2
    if eyes == "open":
        for ex in (lx, rx):
            c.rect(ex, ey - 1, ex + 1, ey + 1, EYE)
            c.set(ex, ey - 1, WHITE)
        c.set(CX - 1, ey + 2, EYE)
        c.set(CX, ey + 2, EYE)
    elif eyes == "x":  # Squished: >  <
        for ex, d in ((lx, 1), (rx, -1)):
            c.set(ex + (0 if d > 0 else 1), ey - 1, EYE)
            c.set(ex + (1 if d > 0 else 0), ey, EYE)
            c.set(ex + (0 if d > 0 else 1), ey + 1, EYE)
    return body


def drop(c, pal, x, y, size):
    """A small droplet of slime."""
    if size >= 2:
        c.rect(x, y, x + 1, y + 1, hexc(pal["shade1"]))
        c.set(x, y, hexc(pal["shade0"]))
        c.set(x + 1, y + 1, hexc(pal["shade3"]))
    else:
        c.set(x, y, hexc(pal["shade2"]))


def puddle(c, pal, rx, ry, alpha=255):
    def a(col):
        r, g, b, _ = hexc(col)
        return (r, g, b, alpha)
    c.ellipse(CX, BASE - 0.5, rx, ry, a(pal["outline"]))
    c.ellipse(CX, BASE - 0.8, rx - 1, max(ry - 1, 0.8), a(pal["shade2"]))
    c.ellipse(CX - 2, BASE - 1.2, max(rx - 5, 1), 0.8, a(pal["shade1"]))


def walk_frames(pal):
    frames = []
    for squash, lift in ((0.0, 0), (0.12, 0), (-0.08, 1), (0.04, 0)):
        c = Canvas(FRAME, FRAME)
        draw_body(c, pal, squash, lift)
        frames.append(c.px)
    return frames


def death_frames(pal):
    frames = []

    c = Canvas(FRAME, FRAME)  # Squash flat with a hit flash
    draw_body(c, pal, 0.34, eyes="x", flash=True)
    frames.append(c.px)

    c = Canvas(FRAME, FRAME)  # Splat: puddle with droplets flying up
    shadow(c, CX, BASE + 0.6, 12, 1.6, SHADOW)
    puddle(c, pal, 11, 3)
    for x, y, s in ((7, 14, 2), (22, 13, 2), (12, 10, 2), (19, 9, 1), (4, 18, 1), (26, 17, 1)):
        drop(c, pal, x, y, s)
    frames.append(c.px)

    c = Canvas(FRAME, FRAME)  # Droplets falling outward, puddle shrinking
    puddle(c, pal, 9, 2.4)
    for x, y, s in ((4, 17, 2), (25, 16, 2), (10, 13, 1), (21, 12, 1), (2, 22, 1), (29, 21, 1)):
        drop(c, pal, x, y, s)
    frames.append(c.px)

    c = Canvas(FRAME, FRAME)  # Fading remains
    puddle(c, pal, 7, 1.8, alpha=150)
    for x, y in ((3, 23), (28, 22), (8, 21), (23, 20)):
        r, g, b, _ = hexc(pal["shade2"])
        c.set(x, y, (r, g, b, 150))
    frames.append(c.px)
    return frames


def build_sheet(color):
    pal = PALETTES[color]
    frames = walk_frames(pal) + death_frames(pal)
    sheet = blank(FRAME * 4, FRAME * 2)
    for i, f in enumerate(frames):
        paste(sheet, f, (i % 4) * FRAME, (i // 4) * FRAME)
    return sheet


if __name__ == "__main__":
    color = sys.argv[1] if len(sys.argv) > 1 else "green"
    out = sys.argv[2] if len(sys.argv) > 2 else f"wip/slime_{color}.png"
    write_png(out, build_sheet(color))
    print("wrote", out)
