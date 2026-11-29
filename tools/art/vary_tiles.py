"""Scatters ground and tree variants across the level scenes so the map doesn't look tiled.

Every plain-ground cell and every tree is re-picked from a hash of its position, so running this
again gives the same result. Run from the project folder:  python tools/art/vary_tiles.py
"""
import re

LEVELS = ["levels/level_1.tscn", "levels/level_2.tscn"]

# base tile -> variants (each listed tile is equally likely within the variant share)
GROUND = {
    (1, 1): [(0, 3), (1, 3)],   # forest grass
    (4, 1): [(3, 3), (4, 3)],   # snow
    (7, 1): [(6, 3), (7, 3)],   # snow (spare set)
}
GROUND_VARIANT_SHARE = 30  # percent of ground cells that get a variant
# tree column -> (tree A top row, tree B top row); each tree is two tiles tall
TREES = {9: (0, 2), 10: (0, 2)}


def cell_hash(x, y, salt):
    h = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
    h = (h ^ (h >> 13)) * 0x5bd1e995
    return (h ^ (h >> 15)) & 0x7FFFFFFF


def decode(cell):
    x = cell & 0xFFFF
    x = x - 0x10000 if x >= 0x8000 else x
    y = cell >> 16
    return x, y


def vary(path):
    text = open(path, encoding="utf-8").read()
    m = re.search(r"layer_0/tile_data = PackedInt32Array\(([^)]*)\)", text)
    data = [int(v) for v in m.group(1).split(",")]
    cells = {}
    for i in range(0, len(data), 3):
        x, y = decode(data[i])
        atlas = ((data[i + 1] >> 16) & 0xFFFF, data[i + 2] & 0xFFFF)
        cells[(x, y)] = [i, atlas]

    all_ground = {base: [base] + vs for base, vs in GROUND.items()}
    changed = 0
    for (x, y), (i, atlas) in cells.items():
        for base, options in all_ground.items():
            if atlas in options:
                roll = cell_hash(x, y, 1) % 100
                new = options[1 + roll % len(GROUND[base])] if roll < GROUND_VARIANT_SHARE else base
                if new != atlas:
                    changed += 1
                data[i + 1] = (data[i + 1] & 0xFFFF) | (new[0] << 16)
                data[i + 2] = (data[i + 2] & ~0xFFFF) | new[1]
        col, row = atlas
        if col in TREES and row in TREES[col]:  # tree top: pick A or B for the pair
            below = cells.get((x, y + 1))
            if below is None or below[1] != (col, row + 1):
                continue
            top_row = TREES[col][cell_hash(x, y, 2) % 2]
            for cell_i, r in ((i, top_row), (below[0], top_row + 1)):
                data[cell_i + 2] = (data[cell_i + 2] & ~0xFFFF) | r
            changed += 1

    new_text = text[:m.start(1)] + ", ".join(str(v) for v in data) + text[m.end(1):]
    open(path, "w", encoding="utf-8", newline="\n").write(new_text)
    print(f"{path}: {changed} cells updated")


if __name__ == "__main__":
    for level in LEVELS:
        vary(level)
