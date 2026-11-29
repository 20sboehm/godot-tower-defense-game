"""Makes the menus' backdrop: the level thumbnail, softly blurred, darkened and tinted toward the
UI's slate color so panels and text stand out against it.

usage: python menu_backdrop.py <thumbnail.png> <out.png> [blur_radius] [brightness]
"""
import sys

from pngio import read_png, write_png

TINT = (0x2b, 0x2a, 0x3a)


def box_blur(img, r):
    """Separable box blur (run twice for a soft, roughly gaussian result)."""
    def blur_rows(src):
        out = []
        w = len(src[0])  # rows are columns after a transpose, so measure each time
        for row in src:
            new = []
            acc = [0, 0, 0]
            for x in range(-r, r + 1):
                p = row[min(max(x, 0), w - 1)]
                for i in range(3):
                    acc[i] += p[i]
            for x in range(w):
                new.append((acc[0] // (2 * r + 1), acc[1] // (2 * r + 1), acc[2] // (2 * r + 1), 255))
                p_out = row[min(max(x - r, 0), w - 1)]
                p_in = row[min(max(x + r + 1, 0), w - 1)]
                for i in range(3):
                    acc[i] += p_in[i] - p_out[i]
            out.append(new)
        return out
    def transpose(m):
        return [list(col) for col in zip(*m)]
    for _ in range(2):
        img = blur_rows(img)
        img = transpose(blur_rows(transpose(img)))
    return img


if __name__ == "__main__":
    src, out = sys.argv[1], sys.argv[2]
    radius = int(sys.argv[3]) if len(sys.argv) > 3 else 2
    brightness = float(sys.argv[4]) if len(sys.argv) > 4 else 0.5
    img = box_blur(read_png(src), radius)
    result = []
    for row in img:
        new = []
        for r, g, b, _ in row:
            grey = (r + g + b) / 3
            # Pull a little toward grey (less saturated), darken, then blend toward the slate tint.
            r, g, b = (c * 0.7 + grey * 0.3 for c in (r, g, b))
            r, g, b = (c * brightness for c in (r, g, b))
            r, g, b = (c * 0.8 + t * 0.2 for c, t in zip((r, g, b), TINT))
            new.append((int(r), int(g), int(b), 255))
        result.append(new)
    write_png(out, result)
    print("wrote", out)
