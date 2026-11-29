"""Minimal PNG read/write and image helpers (standard library only).

Images are lists of rows of (r, g, b, a) tuples.
"""
import struct
import zlib

CLEAR = (0, 0, 0, 0)


def blank(w, h, color=CLEAR):
    return [[color] * w for _ in range(h)]


# ---------- reading ----------

def _paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def read_png(path):
    data = open(path, "rb").read()
    assert data[:8] == b"\x89PNG\r\n\x1a\n", path
    pos, idat, palette, trns = 8, b"", None, None
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        tag = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if tag == b"IHDR":
            w, h, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", body)
            assert depth == 8 and interlace == 0, f"{path}: unsupported PNG (depth {depth})"
        elif tag == b"PLTE":
            palette = [tuple(body[i:i + 3]) for i in range(0, len(body), 3)]
        elif tag == b"tRNS":
            trns = body
        elif tag == b"IDAT":
            idat += body
    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[ctype]
    raw = zlib.decompress(idat)
    stride = w * channels
    rows, prev, i = [], bytearray(stride), 0
    for _ in range(h):
        f = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        for x in range(stride):
            a = line[x - channels] if x >= channels else 0
            b = prev[x]
            c = prev[x - channels] if x >= channels else 0
            if f == 1:
                line[x] = (line[x] + a) & 255
            elif f == 2:
                line[x] = (line[x] + b) & 255
            elif f == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif f == 4:
                line[x] = (line[x] + _paeth(a, b, c)) & 255
        rows.append(line)
        prev = line
    img = []
    for line in rows:
        row = []
        for x in range(w):
            px = line[x * channels:(x + 1) * channels]
            if ctype == 6:
                row.append(tuple(px))
            elif ctype == 2:
                row.append((px[0], px[1], px[2], 255))
            elif ctype == 4:
                row.append((px[0], px[0], px[0], px[1]))
            elif ctype == 0:
                row.append((px[0], px[0], px[0], 255))
            else:  # palette
                idx = px[0]
                alpha = trns[idx] if trns and idx < len(trns) else 255
                row.append(palette[idx] + (alpha,))
        img.append(row)
    return img


# ---------- writing ----------

def _chunk(tag, data):
    c = tag + data
    return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)


def _idat(img):
    out = bytearray()
    for row in img:
        out.append(0)
        for px in row:
            out.extend(px)
    return zlib.compress(bytes(out), 9)


def _ihdr(w, h):
    return _chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))


def write_png(path, img):
    h, w = len(img), len(img[0])
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + _ihdr(w, h) + _chunk(b"IDAT", _idat(img)) + _chunk(b"IEND", b""))


def write_apng(path, frames, delays_ms):
    """Animated PNG. delays_ms is one delay per frame (or a single int)."""
    if isinstance(delays_ms, int):
        delays_ms = [delays_ms] * len(frames)
    h, w = len(frames[0]), len(frames[0][0])
    out = b"\x89PNG\r\n\x1a\n" + _ihdr(w, h) + _chunk(b"acTL", struct.pack(">II", len(frames), 0))
    seq = 0
    for n, img in enumerate(frames):
        out += _chunk(b"fcTL", struct.pack(">IIIIIHHBB", seq, w, h, 0, 0, delays_ms[n], 1000, 0, 0))
        seq += 1
        if n == 0:
            out += _chunk(b"IDAT", _idat(img))
        else:
            out += _chunk(b"fdAT", struct.pack(">I", seq) + _idat(img))
            seq += 1
    out += _chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(out)


# ---------- helpers ----------

def crop(img, x, y, w, h):
    return [row[x:x + w] for row in img[y:y + h]]


def scale(img, k):
    return [[px for px in row for _ in range(k)] for row in img for _ in range(k)]


def blend(dst, src):
    a = src[3] / 255
    if a >= 1:
        return src
    if a <= 0:
        return dst
    return (round(src[0] * a + dst[0] * (1 - a)), round(src[1] * a + dst[1] * (1 - a)),
            round(src[2] * a + dst[2] * (1 - a)), max(dst[3], src[3]))


def paste(dst, src, x0, y0):
    for y, row in enumerate(src):
        for x, px in enumerate(row):
            yy, xx = y0 + y, x0 + x
            if 0 <= yy < len(dst) and 0 <= xx < len(dst[0]):
                dst[yy][xx] = blend(dst[yy][xx], px)


def frames_of(sheet, fw, fh):
    out = []
    for fy in range(0, len(sheet), fh):
        for fx in range(0, len(sheet[0]), fw):
            out.append(crop(sheet, fx, fy, fw, fh))
    return out


def hstack(frames, gap=0):
    h = max(len(f) for f in frames)
    w = sum(len(f[0]) for f in frames) + gap * (len(frames) - 1)
    out = blank(w, h)
    x = 0
    for f in frames:
        paste(out, f, x, 0)
        x += len(f[0]) + gap
    return out
