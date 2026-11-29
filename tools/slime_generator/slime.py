"""Procedural pixel-art slime with an idle (squash/stretch + blink) animation.

Outputs (no dependencies, standard library only):
  slime_32_sheet.png / slime_64_sheet.png   - sprite sheets, frames in a row, transparent
  slime_32_preview.png / slime_64_preview.png - upscaled animated PNG (APNG) previews
  slime_review.png                           - upscaled still of every frame, both sizes
"""
import math
import struct
import zlib

FRAMES = 8
FRAME_MS = 110

# Palette (RGBA)
CLEAR = (0, 0, 0, 0)
OUTLINE = (24, 58, 46, 255)
SHADE3 = (34, 110, 74, 255)   # darkest body
SHADE2 = (52, 156, 88, 255)
SHADE1 = (88, 200, 98, 255)   # base
SHADE0 = (150, 232, 122, 255)  # lit
SHINE = (236, 255, 214, 255)
EYE = (20, 34, 40, 255)
EYE_GLINT = (255, 255, 255, 255)
BLUSH = (238, 132, 140, 255)
SHADOW = (20, 40, 34, 90)


def profile(v, p):
    """Half-width (0..1) of the slime at normalized height v (0 = bottom, 1 = top)."""
    if v < 0 or v > 1:
        return -1
    w = (1 - v ** p) ** 0.5
    if v < 0.12:  # tuck the base in slightly so it sits like a blob, not a box
        w *= 0.9 + 0.1 * (v / 0.12) ** 0.5
    return w


def eye_stamp(S):
    """Pixel-centered ellipse with a glint in the upper left. '#' = pupil, 'g' = glint."""
    rx, ry = (1.5, 2.4) if S < 64 else (3.0, 4.4)
    w, h = round(2 * rx), math.ceil(2 * ry)
    rows = []
    for y in range(h):
        row = ""
        for x in range(w):
            dx = (x + 0.5 - w / 2) / rx
            dy = (y + 0.5 - h / 2) / ry
            row += "#" if dx * dx + dy * dy <= 1.05 else "."
        rows.append(row)
    g = 1 if S < 64 else 2
    for y in range(1, 1 + g):
        rows[y] = rows[y][:1 if S >= 64 else 0] + "g" * g + rows[y][(1 if S >= 64 else 0) + g:]
    return rows


def render_frame(S, i):
    t = i / FRAMES
    s = math.sin(2 * math.pi * t)
    squash = 0.08 * s
    W = 0.80 * S * (1 + squash)          # full width
    H = 0.56 * S * (1 - squash * 1.1)    # height
    cx = S / 2
    base = S - 0.14 * S                  # y of the bottom edge
    p = 2.3

    img = [[CLEAR] * S for _ in range(S)]

    # Ground shadow
    sw, sh = W * 0.52, max(1.0, S * 0.045)
    sy = base + 0.02 * S
    for y in range(S):
        for x in range(S):
            dx = (x + 0.5 - cx) / sw
            dy = (y + 0.5 - sy) / sh
            if dx * dx + dy * dy <= 1:
                img[y][x] = SHADOW

    def inside(x, y):
        v = (base - (y + 0.5)) / H
        u = (x + 0.5 - cx) / (W / 2)
        w = profile(v, p)
        return w >= 0 and abs(u) <= w

    def uv(x, y):
        return (x + 0.5 - cx) / (W / 2), (base - (y + 0.5)) / H

    detailed = S >= 64
    body = [[inside(x, y) for x in range(S)] for y in range(S)]

    for y in range(S):
        for x in range(S):
            if not body[y][x]:
                continue
            u, v = uv(x, y)
            # Light from the upper left: distance from a light point
            d = math.hypot((u + 0.38) * 0.9, (v - 0.72) * 1.1)
            if detailed:
                c = SHADE0 if d < 0.38 else SHADE1 if d < 0.78 else SHADE2 if d < 1.05 else SHADE3
            else:
                c = SHADE0 if d < 0.36 else SHADE1 if d < 0.85 else SHADE2
            # Darker rim along the bottom
            if v < (0.10 if detailed else 0.14):
                c = SHADE3 if detailed else SHADE2
            img[y][x] = c

    # Outline: body pixels touching the outside
    for y in range(S):
        for x in range(S):
            if not body[y][x]:
                continue
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if not (0 <= nx < S and 0 <= ny < S) or not body[ny][nx]:
                    img[y][x] = OUTLINE
                    break

    def blob(cu, cv, ru_px, rv_px, color):
        """Fill an ellipse given in body-normalized center, pixel radii."""
        px = cx + cu * W / 2
        py = base - cv * H
        for y in range(S):
            for x in range(S):
                dx = (x + 0.5 - px) / ru_px
                dy = (y + 0.5 - py) / rv_px
                if dx * dx + dy * dy <= 1 and body[y][x] and img[y][x] != OUTLINE:
                    img[y][x] = color

    # Specular shine (big soft spot + small dot)
    blob(-0.50, 0.70, S * 0.055, S * 0.075, SHINE)
    blob(-0.26, 0.86, S * 0.022, S * 0.022, SHINE)

    # Eyes: a fixed stamp, mirrored, so they keep their shape every frame
    blink = i == 5
    stamp = eye_stamp(S)
    sw, sh = len(stamp[0]), len(stamp)
    lx = round(cx - 0.30 * W / 2 - sw / 2)
    rx = S - lx - sw
    ty = round(base - 0.40 * H - sh / 2)
    for ox, flip in ((lx, False), (rx, True)):
        for yy, row in enumerate(stamp):
            for xx, ch in enumerate(row):
                if blink:
                    if yy == sh // 2:
                        img[ty + yy][ox + xx] = EYE
                    continue
                if ch == "#":
                    img[ty + yy][ox + xx] = EYE
                elif ch == "g":
                    img[ty + yy][ox + xx] = EYE_GLINT

    # Cheeks (64px only), mirrored under the eyes
    if detailed:
        cw, ch_ = 5, 2
        cy = ty + sh
        clx = lx - 3
        for ox in (clx, S - clx - cw):
            for yy in range(ch_):
                for xx in range(cw):
                    if (yy == 0 or 0 < xx < cw - 1) and body[cy + yy][ox + xx] \
                            and img[cy + yy][ox + xx] != OUTLINE:
                        img[cy + yy][ox + xx] = BLUSH

    # Small mouth
    my = int(base - 0.30 * H)
    mw = max(1, round(S * 0.03))
    for x in range(int(cx - mw), int(cx + mw)):
        img[my][x] = EYE
    if detailed:
        img[my - 1][int(cx - mw) - 1] = EYE
        img[my - 1][int(cx + mw)] = EYE

    return img


# ---------- PNG / APNG writing (stdlib only) ----------

def chunk(tag, data):
    c = tag + data
    return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)


def raw_rows(img):
    out = bytearray()
    for row in img:
        out.append(0)
        for px in row:
            out.extend(px)
    return zlib.compress(bytes(out), 9)


def ihdr(w, h):
    return chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))


def write_png(path, img):
    h, w = len(img), len(img[0])
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + ihdr(w, h) + chunk(b"IDAT", raw_rows(img)) + chunk(b"IEND", b""))


def write_apng(path, frames, delay_ms):
    h, w = len(frames[0]), len(frames[0][0])
    out = b"\x89PNG\r\n\x1a\n" + ihdr(w, h)
    out += chunk(b"acTL", struct.pack(">II", len(frames), 0))
    seq = 0
    for n, img in enumerate(frames):
        out += chunk(b"fcTL", struct.pack(">IIIIIHHBB", seq, w, h, 0, 0, delay_ms, 1000, 0, 0))
        seq += 1
        data = raw_rows(img)
        if n == 0:
            out += chunk(b"IDAT", data)
        else:
            out += chunk(b"fdAT", struct.pack(">I", seq) + data)
            seq += 1
    out += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(out)


def scale(img, k):
    return [[px for px in row for _ in range(k)] for row in img for _ in range(k)]


def on_bg(img, bg=(238, 242, 236, 255)):
    """Composite over a flat background (for previews)."""
    out = []
    for row in img:
        r2 = []
        for (r, g, b, a) in row:
            al = a / 255
            r2.append((round(r * al + bg[0] * (1 - al)), round(g * al + bg[1] * (1 - al)),
                       round(b * al + bg[2] * (1 - al)), 255))
        out.append(r2)
    return out


def hstack(imgs, gap=0, fill=CLEAR):
    h = max(len(im) for im in imgs)
    rows = []
    for y in range(h):
        row = []
        for n, im in enumerate(imgs):
            if n:
                row.extend([fill] * gap)
            row.extend(im[y] if y < len(im) else [fill] * len(im[0]))
        rows.append(row)
    return rows


if __name__ == "__main__":
    review_rows = []
    for S, k in ((32, 8), (64, 4)):
        frames = [render_frame(S, i) for i in range(FRAMES)]
        write_png(f"slime_{S}_sheet.png", hstack(frames))
        write_apng(f"slime_{S}_preview.png", [scale(on_bg(f), k) for f in frames], FRAME_MS)
        review_rows.append(hstack([scale(on_bg(f), k) for f in frames], gap=8,
                                  fill=(255, 255, 255, 255)))
    width = max(len(r[0]) for r in review_rows)
    review = []
    for n, r in enumerate(review_rows):
        if n:
            review.extend([[(255, 255, 255, 255)] * width for _ in range(8)])
        review.extend(row + [(255, 255, 255, 255)] * (width - len(row)) for row in r)
    write_png("slime_review.png", review)
    print("done")
