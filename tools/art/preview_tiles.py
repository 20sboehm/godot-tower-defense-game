"""Assembles a small sample map from a tileset to check seams and variety.

usage: python preview_tiles.py <tileset.png> <out.png> [scale] [set_x: 0 forest, 3 snow]
"""
import random
import sys

from pngio import read_png, write_png, blank, paste, crop, scale

sheet = read_png(sys.argv[1])
out_path = sys.argv[2]
k = int(sys.argv[3]) if len(sys.argv) > 3 else 3
set_x = int(sys.argv[4]) if len(sys.argv) > 4 else 0
tree_col = 9 if set_x == 0 else 10
has_variants = len(sheet) > 96

W, H = 14, 9
rng = random.Random(5)
grid = [[(set_x + rng.choice((0, 1)), 3) if has_variants and rng.random() < 0.3 else (set_x + 1, 1)
         for _ in range(W)] for _ in range(H)]

# A winding path: enters left on row 4, turns up at column 5, right along row 1,
# down column 11, then off the right edge on row 5.
piece = {"LR": (1, 2), "UD": (0, 1), "RD": (0, 0), "LD": (2, 0), "UR": (0, 2), "UL": (2, 2)}
def put(x, y, conn):
    tx, ty = piece[conn]
    grid[y][x] = (set_x + tx, ty)
for x in range(0, 5):
    put(x, 4, "LR")
put(5, 4, "UL")
for y in (2, 3):
    put(5, y, "UD")
put(5, 1, "RD")
for x in range(6, 11):
    put(x, 1, "LR")
put(11, 1, "LD")
for y in (2, 3, 4):
    put(11, y, "UD")
put(11, 5, "UR")
for x in (12, 13):
    put(x, 5, "LR")

img = blank(W * 32, H * 32)
for y in range(H):
    for x in range(W):
        tx, ty = grid[y][x]
        paste(img, crop(sheet, tx * 32, ty * 32, 32, 32), x * 32, y * 32)
for x in range(W):  # a row of trees along the bottom
    variant = 2 if has_variants and x % 3 == 1 else 0
    paste(img, crop(sheet, tree_col * 32, variant * 32, 32, 64), x * 32, (H - 2) * 32)
write_png(out_path, scale(img, k))
