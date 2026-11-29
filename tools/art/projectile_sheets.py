"""Projectile and effect sprites, in the game's existing layouts.

  arrow.png               15x15, pointing up (the game rotates it to face its target)
  fireball_16bit.png      64x16, 4 flicker frames of 16x16, flying up with the trail below
  fireball_explosion.png  512x64, 8 frames of 64x64: flash, burst, fireball, smoke rings
  ice_shard.png           80x32, 5x2 frames of 16x16: frame 0 is the shard (pointing up),
                          frames 5-9 are it shattering
  heal_effect.png         5x5 plus used by the heal particles

usage: python projectile_sheets.py [out_dir]
"""
import math
import os
import random
import sys

from draw import Canvas, hexc
from pngio import write_png, blank, paste

FIRE = [hexc("#fffbe0"), hexc("#fde27a"), hexc("#f8a23a"), hexc("#e8622a"), hexc("#b8361a"), hexc("#6a1c0c")]
SMOKE = [hexc("#e7e9ef"), hexc("#c3c6d2"), hexc("#999db0"), hexc("#6e7287")]
ICE = {"o": hexc("#1b4b6a"), 0: hexc("#f2fdff"), 1: hexc("#b9ecfa"), 2: hexc("#78c6e2"), 3: hexc("#4a97bd")}


def arrow():
    c = Canvas(15, 15)
    shaft = [hexc("#4a2f24"), hexc("#8e6446"), hexc("#b2875f")]
    for y in range(4, 12):
        c.set(7, y, shaft[1])
        c.set(8, y, shaft[0])
    # Steel head
    c.stamp(["...o...",
             "..o0o..",
             ".o011o.",
             ".o112o."], 4, 0, {"o": hexc("#23242c"), "0": hexc("#e6e9f2"), "1": hexc("#a8adbd"),
                                 "2": hexc("#6d7184")})
    # Fletching
    c.stamp(["w.....W",
             "ww...WW",
             "w.....W"], 4, 11, {"w": hexc("#f2f2f2"), "W": hexc("#c9c9d2")})
    c.set(7, 12, shaft[2])
    c.set(7, 13, shaft[1])
    return c.px


def fireball_frames():
    frames = []
    for f in range(4):
        rng = random.Random(f * 7 + 1)
        c = Canvas(16, 16)
        # Trail: flickering tongues below the ball
        for i in range(7):
            x = 8 + rng.choice((-3, -2, -1, 0, 1, 2)) + 0.5
            length = rng.randint(3, 7)
            for k in range(length):
                y = 8 + k
                col = FIRE[1] if k < 2 else FIRE[2] if k < length * 0.6 else FIRE[3]
                c.set(int(x + (k * rng.choice((-0.3, 0, 0.3)))), y, col)
        # Ball
        cx, cy = 7.5 + (0.5 if f % 2 else 0), 6
        for y in range(16):
            for x in range(16):
                d = math.hypot((x + 0.5 - cx) / 4.2, (y + 0.5 - cy) / 4.6)
                if d <= 1:
                    light = math.hypot((x + 0.5 - cx + 1.2) / 4.2, (y + 0.5 - cy + 1.5) / 4.6)
                    c.set(x, y, FIRE[0] if light < 0.35 else FIRE[1] if light < 0.65 else
                          FIRE[2] if light < 0.95 else FIRE[3])
        c.outline(FIRE[4])
        frames.append(c.px)
    return frames


def explosion_frames():
    frames = []
    cx = cy = 32

    def burst(c, r, rays, ray_len, seed):
        rng = random.Random(seed)
        for i in range(rays):
            a = 2 * math.pi * i / rays + rng.uniform(-0.2, 0.2)
            for k in range(int(r), int(r + ray_len)):
                x, y = cx + math.cos(a) * k, cy + math.sin(a) * k
                c.set(int(x), int(y), FIRE[1] if k < r + ray_len * 0.6 else FIRE[2])

    def ball(c, r, seed, smoky=0.0):
        rng = random.Random(seed)
        lumps = [(rng.uniform(0, 2 * math.pi), rng.uniform(0.75, 1.15)) for _ in range(9)]
        for y in range(64):
            for x in range(64):
                dx, dy = x + 0.5 - cx, y + 0.5 - cy
                ang = math.atan2(dy, dx)
                bump = max(m * max(0, math.cos(ang - a)) ** 6 for a, m in lumps)
                rr = r * (0.82 + 0.25 * bump)
                d = math.hypot(dx, dy) / rr
                if d > 1:
                    continue
                light = math.hypot(dx + r * 0.25, dy + r * 0.3) / rr
                col = FIRE[0] if light < 0.25 else FIRE[1] if light < 0.5 else FIRE[2] if light < 0.8 else FIRE[3]
                c.set(x, y, col)
        if smoky:
            for i in range(int(6 * smoky) + 2):
                a = 2 * math.pi * i / (int(6 * smoky) + 2) + 0.4
                puff(c, cx + math.cos(a) * r * 0.85, cy + math.sin(a) * r * 0.8, r * 0.32)
        c.outline(FIRE[5])

    def puff(c, px, py, pr, alpha=255):
        for y in range(64):
            for x in range(64):
                d = math.hypot((x + 0.5 - px) / pr, (y + 0.5 - py) / (pr * 0.8))
                if d <= 1:
                    light = math.hypot((x + 0.5 - px + pr * 0.35) / pr, (y + 0.5 - py + pr * 0.4) / pr)
                    col = SMOKE[0] if light < 0.4 else SMOKE[1] if light < 0.8 else SMOKE[2]
                    c.set(x, y, col[:3] + (alpha,))

    def smoke_ring(c, radius, count, pr, alpha, seed):
        rng = random.Random(seed)
        for i in range(count):
            a = 2 * math.pi * i / count + rng.uniform(-0.3, 0.3)
            puff(c, cx + math.cos(a) * radius, cy + math.sin(a) * radius * 0.85, pr * rng.uniform(0.8, 1.2), alpha)
        c.outline(SMOKE[3][:3] + (alpha,), mask=lambda x, y: c.get(x, y)[3] > 0)

    c = Canvas(64, 64)  # 0: flash
    ball(c, 4, 1)
    burst(c, 3, 8, 4, 1)
    frames.append(c.px)
    c = Canvas(64, 64)  # 1: burst
    ball(c, 12, 2)
    burst(c, 11, 10, 9, 2)
    frames.append(c.px)
    c = Canvas(64, 64)  # 2: full fireball
    ball(c, 23, 3)
    burst(c, 22, 8, 6, 3)
    frames.append(c.px)
    c = Canvas(64, 64)  # 3: fireball turning to smoke
    ball(c, 24, 4, smoky=1.0)
    frames.append(c.px)
    for i, (radius, count, pr, alpha) in enumerate(((19, 8, 8, 255), (23, 8, 7, 230), (26, 7, 5.5, 190),
                                                      (28, 6, 4, 130))):
        c = Canvas(64, 64)  # 4-7: smoke ring spreading and fading
        smoke_ring(c, radius, count, pr, alpha, 10 + i)
        frames.append(c.px)
    return frames


def ice_shard_sheet():
    sheet = blank(80, 32)
    c = Canvas(16, 16)  # Frame 0: shard pointing up
    for y in range(1, 15):
        t = (y - 1) / 13
        half = 0.5 + 2.3 * math.sin(math.pi * (0.15 + 0.85 * t)) ** 0.7
        for x in range(16):
            dx = x + 0.5 - 8
            if abs(dx) <= half:
                c.set(x, y, ICE[0] if dx < -half * 0.3 else ICE[1] if dx < 0.4 else ICE[2])
    c.outline(ICE["o"])
    paste(sheet, c.px, 0, 0)

    rng = random.Random(4)  # Frames 5-9: shatter into flying chips
    chips = [(rng.uniform(0, 2 * math.pi), rng.uniform(0.6, 1.0), rng.choice((1, 2))) for _ in range(9)]
    for f in range(5):
        c = Canvas(16, 16)
        spread = 1 + f * 1.6
        if f == 0:
            c.ellipse(8, 8, 3.5, 4, ICE[1])
            c.ellipse(7.5, 7, 1.6, 1.8, ICE[0])
            c.outline(ICE["o"])
        for a, speed, size in chips:
            x = 8 + math.cos(a) * spread * speed * 1.4
            y = 8 + math.sin(a) * spread * speed * 1.4 + f * 0.4
            col = (ICE[0] if size > 1 else ICE[2])
            alpha = 255 if f < 3 else 170 if f == 3 else 90
            c.set(int(x), int(y), col[:3] + (alpha,))
            if size > 1 and f < 4:
                c.set(int(x) + 1, int(y), ICE[1][:3] + (alpha,))
        paste(sheet, c.px, f * 16, 16)
    return sheet


def heal_effect():
    c = Canvas(5, 5)
    c.stamp([".oo..",
             "o12o.",
             "o22o.",
             ".oo.."], 0, 0, {})
    c.stamp(["..g..",
             ".gwg.",
             "gwwwg",
             ".gwg.",
             "..g.."], 0, 0, {"g": hexc("#4fd0a6"), "w": hexc("#effff7")})
    return c.px


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "wip"
    write_png(os.path.join(out, "arrow.png"), arrow())
    sheet = blank(64, 16)
    for i, f in enumerate(fireball_frames()):
        paste(sheet, f, i * 16, 0)
    write_png(os.path.join(out, "fireball_16bit.png"), sheet)
    sheet = blank(512, 64)
    for i, f in enumerate(explosion_frames()):
        paste(sheet, f, i * 64, 0)
    write_png(os.path.join(out, "fireball_explosion.png"), sheet)
    write_png(os.path.join(out, "ice_shard.png"), ice_shard_sheet())
    write_png(os.path.join(out, "heal_effect.png"), heal_effect())
    print("wrote projectiles to", out)
