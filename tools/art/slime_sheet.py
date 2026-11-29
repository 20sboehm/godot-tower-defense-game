"""Draws slime sprite sheets in the game's layouts (32x32 frames).

Regular slimes: 128x64, 4x2 frames.
    Row 0: frames 0-1 are the walk loop the game plays (rest, squash);
           frames 2-3 (stretch, settle) allow a smoother 4-frame hop later.
    Row 1: frames 4-7 are the death animation (squash, splat, scatter, fade).
Boss: 256x64, 8x2 frames. Walk in frames 0-3, death in frames 8-14.

Each slime type is a spec in SLIMES: palette, body size, where its base sits (matching the
hitbox in its scene), and an optional feature (helmet, cross, crystals, horns).

usage: python slime_sheet.py <type|all> [out_dir] [--no-face]
"""
import math
import os
import sys

from draw import Canvas, hexc, shadow
from pngio import write_png, blank, paste

FRAME = 32
CX = 16
SHADOW = (18, 36, 30, 85)

SLIMES = {
    "green": {"pal": {"outline": "#10301f", "shade3": "#1d6437", "shade2": "#2b8d42",
                      "shade1": "#45b34a", "shade0": "#7fd765", "shine": "#e4ffcc"},
              "w": 20, "h": 14, "base": 24},
    "blue": {"pal": {"outline": "#101a3a", "shade3": "#1c3577", "shade2": "#2852a8",
                     "shade1": "#3a74d0", "shade0": "#6fa6ee", "shine": "#e2f0ff"},
             "w": 20, "h": 14, "base": 24},
    "black": {"pal": {"outline": "#0b0a12", "shade3": "#17151f", "shade2": "#25222f",
                      "shade1": "#35313f", "shade0": "#585266", "shine": "#b9a9d6"},
              "w": 15, "h": 11, "base": 22, "eye": "#f2f0ff", "eye_glint": "#ff6a6a", "brows": True},
    "tank": {"pal": {"outline": "#2a2a0e", "shade3": "#5a5a1d", "shade2": "#7f7d27",
                     "shade1": "#a7a236", "shade0": "#cdc75a", "shine": "#fbf6c6"},
             "w": 26, "h": 19, "base": 26, "feature": "helmet"},
    "healer": {"pal": {"outline": "#0e3a32", "shade3": "#1f7564", "shade2": "#2fa385",
                       "shade1": "#4fd0a6", "shade0": "#93efc9", "shine": "#effff7"},
               "w": 22, "h": 16, "base": 25, "feature": "cross"},
    "ice": {"pal": {"outline": "#173a52", "shade3": "#3d7c9c", "shade2": "#5fa7c6",
                    "shade1": "#8ed0e6", "shade0": "#c4eef7", "shine": "#ffffff"},
            "w": 22, "h": 16, "base": 25, "feature": "crystals"},
    "boss_1": {"pal": {"outline": "#0b2416", "shade3": "#164a2b", "shade2": "#226b37",
                       "shade1": "#318a43", "shade0": "#55b05a", "shine": "#d8f7c4"},
               "w": 31, "h": 23, "base": 30, "feature": "horns", "brows": True, "boss": True,
               "eye_size": 3},
}

EYE = hexc("#13232b")
WHITE = hexc("#ffffff")
STEEL = {"o": hexc("#23242c"), 2: hexc("#55596a"), 1: hexc("#7f8496"), 0: hexc("#b4b9c8"),
         "rivet": hexc("#dfe3ec")}
CROSS = (hexc("#ffffff"), hexc("#ffd3df"))
CRYSTAL = {"o": hexc("#1b4b6a"), 0: hexc("#f2fdff"), 1: hexc("#b9ecfa"), 2: hexc("#78c6e2")}
HORN = {"o": hexc("#2a1d15"), 0: hexc("#efe2c4"), 1: hexc("#cbb894"), 2: hexc("#9c8866")}


def body_profile(v):
    """Half-width (0..1) at normalized height v (0 = bottom, 1 = top), or -1 outside."""
    if v < 0 or v > 1:
        return -1
    w = (1 - v ** 2.3) ** 0.5
    if v < 0.14:
        w *= 0.9 + 0.1 * (v / 0.14) ** 0.5
    return w


class Slime:
    def __init__(self, spec, faces=True):
        self.spec = spec
        self.faces = faces
        self.pal = {k: hexc(v) for k, v in spec["pal"].items()}

    def body(self, c, squash, lift=0, eyes="open", flash=False):
        s = self.spec
        W = s["w"] * (1 + squash)
        H = s["h"] * (1 - squash * 1.15)
        base = s["base"] - lift
        pal = self.pal
        shadow(c, CX, s["base"] + 0.6, W * 0.5, 1.6, SHADOW)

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
            c.set(x, y, pal[shade])
        for x, y in body:
            if any((nx, ny) not in body for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
                c.set(x, y, pal["outline"])

        def interior(x, y):
            return (x, y) in body and c.get(x, y) != pal["outline"]

        geo = {"W": W, "H": H, "base": base, "body": body, "interior": interior}
        self.feature(c, geo, squash)

        # Shine
        sx, sy = round(CX - W * 0.24), round(base - H * 0.72)
        for px, py in ((sx, sy), (sx + 1, sy), (sx, sy + 1), (sx + 2, sy - 1)):
            if interior(px, py) and c.get(px, py) in (pal["shade0"], pal["shade1"], pal["shade2"]):
                c.set(px, py, pal["shine"])
        self.face(c, geo, eyes)
        return geo

    def face(self, c, geo, eyes):
        if not self.faces:
            return
        s = self.spec
        W, H, base = geo["W"], geo["H"], geo["base"]
        size = s.get("eye_size", 2)
        eye_col = hexc(s.get("eye", "#13232b"))
        glint = hexc(s.get("eye_glint", "#ffffff"))
        dark_body = "eye" in s
        ey = round(base - H * 0.42)
        lx = round(CX - W * 0.17) - size // 2 - (1 if size == 2 else 1)
        rx = FRAME - lx - size
        if eyes == "open":
            for ex in (lx, rx):
                c.rect(ex, ey - 1, ex + size - 1, ey + size - 1 if size > 2 else ey + 1, eye_col)
                if dark_body:
                    c.set(ex + (size - 1 if ex == lx else 0), ey, glint)  # pupils look inward
                else:
                    c.set(ex, ey - 1, glint)
            if s.get("brows"):
                brow = self.pal["outline"] if not dark_body else hexc("#0b0a12")
                for i in range(size + 1):  # slanted down toward the middle: angry
                    c.set(lx - 1 + i, ey - 3 + (i * 2) // (size + 1), brow)
                    c.set(rx + size - i, ey - 3 + (i * 2) // (size + 1), brow)
            mouth_y = ey + size + (1 if size > 2 else 0)
            if s.get("boss"):  # toothy grin
                for x in range(CX - 4, CX + 4):
                    c.set(x, mouth_y, EYE)
                    c.set(x, mouth_y + 1, EYE)
                for x in (CX - 3, CX - 1, CX + 1, CX + 3):
                    c.set(x, mouth_y, WHITE)
            else:
                mouth = eye_col if dark_body else EYE
                c.set(CX - 1, mouth_y, mouth)
                c.set(CX, mouth_y, mouth)
        elif eyes == "x":
            for ex, d in ((lx, 1), (rx + size - 2, -1)):
                c.set(ex + (0 if d > 0 else 1), ey - 1, eye_col)
                c.set(ex + (1 if d > 0 else 0), ey, eye_col)
                c.set(ex + (0 if d > 0 else 1), ey + 1, eye_col)

    def feature(self, c, geo, squash):
        kind = self.spec.get("feature")
        W, H, base, interior = geo["W"], geo["H"], geo["base"], geo["interior"]
        top = base - H
        if kind == "helmet":
            # Steel cap over the top of the body with a rim and rivets.
            rim_y = round(top + H * 0.34)
            cap = [(x, y) for (x, y) in geo["body"] if y <= rim_y]
            for x, y in cap:
                t = (x + 0.5 - (CX - W / 2)) / W
                shade = 0 if t < 0.3 else 1 if t < 0.65 else 2
                c.set(x, y, STEEL[shade])
            for x, y in cap:
                if y == rim_y or any((nx, ny) not in geo["body"] for nx, ny in
                                     ((x - 1, y), (x + 1, y), (x, y - 1))):
                    c.set(x, y, STEEL["o"])
            for x in range(round(CX - W / 2) + 2, round(CX + W / 2) - 1):
                if (x, rim_y - 1) in geo["body"]:
                    c.set(x, rim_y - 1, STEEL[2])
            for rx in (round(CX - W * 0.3), CX, round(CX + W * 0.3) - 1):
                if (rx, rim_y - 1) in geo["body"]:
                    c.set(rx, rim_y - 1, STEEL["rivet"])
            for y in range(round(top) + 1, rim_y - 1):  # ridge down the middle
                if (CX - 1, y) in geo["body"]:
                    c.set(CX - 1, y, STEEL[0])
                    c.set(CX, y, STEEL[1])
        elif kind == "cross":
            # A 6x6 plus on the forehead, with a darker rim so it reads on the light body.
            cy = round(base - H * 0.8)
            plus = {(x, y) for x in range(CX - 1, CX + 1) for y in range(cy - 2, cy + 4)} | \
                   {(x, y) for x in range(CX - 3, CX + 3) for y in range(cy, cy + 2)}
            for x, y in plus:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if (nx, ny) not in plus and interior(nx, ny):
                        c.set(nx, ny, self.pal["shade3"])
            for x, y in plus:
                if interior(x, y):
                    c.set(x, y, CROSS[0] if x < CX else CROSS[1])
        elif kind == "crystals":
            # Three ice crystals growing out of the top.
            for dx, height, half in ((-5, 4, 1), (0, 6, 1), (5, 3, 1)):
                x0 = CX + dx
                ytop = round(top) - height + 2
                for y in range(ytop, round(top) + 3):
                    rel = y - ytop
                    width = 0 if rel == 0 else half
                    for x in range(x0 - 1 - width + 1, x0 + width + 1):
                        col = CRYSTAL[0] if x < x0 else CRYSTAL[1]
                        if rel > height - 1:
                            col = CRYSTAL[2]
                        c.set(x, y, col)
                for y in range(ytop, round(top) + 3):
                    for x in range(x0 - 2, x0 + 2):
                        if c.get(x, y) in (CRYSTAL[0], CRYSTAL[1], CRYSTAL[2]):
                            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1)):
                                if c.get(nx, ny)[3] == 0:
                                    c.set(nx, ny, CRYSTAL["o"])
        elif kind == "horns":
            for side in (-1, 1):
                hx = CX + side * round(W * 0.3) - (1 if side > 0 else 0)
                hy = round(base - H * 0.86)
                pts = [(0, 0), (side, -1), (side, -2), (2 * side, -3), (2 * side, -4)]
                for i, (dx, dy) in enumerate(pts):
                    x, y = hx + dx, hy + dy
                    c.set(x, y, HORN[0] if i > 2 else HORN[1])
                    c.set(x - side, y, HORN[2] if i < 3 else HORN[1])
                for dx, dy in pts:
                    x, y = hx + dx, hy + dy
                    for nx, ny in ((x + side, y), (x, y - 1), (x - 2 * side, y)):
                        if c.get(nx, ny)[3] == 0:
                            c.set(nx, ny, HORN["o"])

    # ---------- frames ----------

    def walk(self):
        frames = []
        for squash, lift in ((0.0, 0), (0.12, 0), (-0.08, 1), (0.04, 0)):
            c = Canvas(FRAME, FRAME)
            self.body(c, squash, lift)
            frames.append(c.px)
        return frames

    def drop(self, c, x, y, size, alpha=255):
        pal = self.pal
        def a(col):
            return col[:3] + (alpha,)
        if size >= 2:
            c.rect(x, y, x + 1, y + 1, a(pal["shade1"]))
            c.set(x, y, a(pal["shade0"]))
            c.set(x + 1, y + 1, a(pal["shade3"]))
        else:
            c.set(x, y, a(pal["shade2"]))

    def puddle(self, c, rx, ry, alpha=255):
        pal = self.pal
        base = self.spec["base"]
        def a(col):
            return col[:3] + (alpha,)
        c.ellipse(CX, base - 0.5, rx, ry, a(pal["outline"]))
        c.ellipse(CX, base - 0.8, rx - 1, max(ry - 1, 0.8), a(pal["shade2"]))
        c.ellipse(CX - 2, base - 1.2, max(rx - 5, 1), 0.8, a(pal["shade1"]))

    def death(self, steps=4):
        """steps=4 for regular slimes, 7 for the boss."""
        s = self.spec
        k = s["w"] / 20  # scale splat sizes with the slime
        base = s["base"]
        frames = []

        c = Canvas(FRAME, FRAME)
        self.body(c, 0.34, eyes="x", flash=True)
        frames.append(c.px)
        if steps == 7:
            c = Canvas(FRAME, FRAME)
            self.body(c, 0.18, lift=1, eyes="x", flash=True)
            frames.append(c.px)

        drops_up = [(-9, -10, 2), (6, -11, 2), (-4, -14, 2), (3, -15, 1), (-12, -6, 1), (10, -7, 1)]
        drops_out = [(-12, -7, 2), (9, -8, 2), (-6, -11, 1), (5, -12, 1), (-14, -2, 1), (13, -3, 1)]
        for stage, (drops, rx, ry, alpha) in enumerate(((drops_up, 11, 3, 255), (drops_out, 9, 2.4, 255))):
            c = Canvas(FRAME, FRAME)
            if stage == 0:
                shadow(c, CX, base + 0.6, 12 * k, 1.6, SHADOW)
            self.puddle(c, min(15, rx * k), ry * min(k, 1.3), alpha)
            for dx, dy, size in drops:
                self.drop(c, round(CX + dx * k), round(base + dy * k), size + (1 if k > 1.3 and size > 1 else 0))
            frames.append(c.px)
            if steps == 7 and stage == 0:  # an extra in-between frame for the boss
                c = Canvas(FRAME, FRAME)
                self.puddle(c, min(15, 10 * k), 2.8 * min(k, 1.3))
                for dx, dy, size in drops:
                    self.drop(c, round(CX + dx * k * 1.15), round(base + dy * k * 0.85), size)
                frames.append(c.px)

        for alpha in ((150,) if steps == 4 else (170, 90)):
            c = Canvas(FRAME, FRAME)
            self.puddle(c, min(13, 7 * k), 1.8, alpha=alpha)
            for dx, dy in ((-13, -1), (12, -2), (-8, -3), (7, -4)):
                self.drop(c, round(CX + dx * k), round(base + dy), 1, alpha)
            frames.append(c.px)
        return frames


def build_sheet(name, faces=True):
    spec = SLIMES[name]
    slime = Slime(spec, faces)
    if spec.get("boss"):
        sheet = blank(FRAME * 8, FRAME * 2)
        for i, f in enumerate(slime.walk()):
            paste(sheet, f, i * FRAME, 0)
        for i, f in enumerate(slime.death(steps=7)):
            paste(sheet, f, i * FRAME, FRAME)
        return sheet
    sheet = blank(FRAME * 4, FRAME * 2)
    for i, f in enumerate(slime.walk() + slime.death()):
        paste(sheet, f, (i % 4) * FRAME, (i // 4) * FRAME)
    return sheet


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    faces = "--no-face" not in sys.argv
    which = args[0] if args else "green"
    out_dir = args[1] if len(args) > 1 else "wip"
    os.makedirs(out_dir, exist_ok=True)
    for name in (SLIMES if which == "all" else [which]):
        # The healer's scene uses slime_healer_2.png; name it the same so sheets drop straight in.
        filename = "slime_healer_2.png" if name == "healer" else f"slime_{name}.png"
        path = os.path.join(out_dir, filename)
        write_png(path, build_sheet(name, faces))
        print("wrote", path)
