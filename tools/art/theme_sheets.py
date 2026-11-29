"""Pixel-art UI theme textures: panels, buttons and icons.

Everything is drawn in art pixels and saved at 3x, matching the map's 3x camera zoom, so the UI
and the world share one pixel size. Panels and buttons are 9-slice textures with 4-art-pixel
(12 screen pixel) margins; their centers are flat so stretching them never distorts anything.

usage: python theme_sheets.py <assets/ui dir>
"""
import os
import sys

from draw import Canvas, hexc
from pngio import write_png, scale

K = 3  # screen pixels per art pixel
OUT = hexc("#14131b")


def box(size, fill, rim_light, rim_dark, lip=None, lip_rows=0, cut_corners=True, outline=OUT):
    """A framed box: outline, lit top/left rim, shaded bottom/right rim, optional bottom lip."""
    c = Canvas(size, size)
    c.rect(0, 0, size - 1, size - 1, outline)
    c.rect(1, 1, size - 2, size - 2, fill)
    c.rect(1, 1, size - 2, 1, rim_light)          # top highlight
    c.rect(1, 1, 1, size - 2 - lip_rows, rim_light)  # left highlight
    c.rect(size - 2, 2, size - 2, size - 2, rim_dark)  # right shade
    c.rect(1, size - 2, size - 2, size - 2, rim_dark)  # bottom shade
    if lip_rows:
        c.rect(1, size - 1 - lip_rows, size - 2, size - 2, lip)
    if cut_corners:
        for x, y in ((0, 0), (size - 1, 0), (0, size - 1), (size - 1, size - 1)):
            c.set(x, y, (0, 0, 0, 0))
    return scale(c.px, K)


# ---------------------------------------------------------------- panels

def panel():
    return box(12, hexc("#2b2a3a"), hexc("#45435a"), hexc("#201f2b"))


def panel_dim():
    """See-through panel for overlays (pause)."""
    px = box(12, hexc("#2b2a3a"), hexc("#45435a"), hexc("#201f2b"))
    return [[(r, g, b, a if (r, g, b) == (0x2b, 0x2a, 0x3a) and a else a) if a == 0 else
             ((r, g, b, 235) if (r, g, b) == (0x2b, 0x2a, 0x3a) else (r, g, b, a))
             for (r, g, b, a) in row] for row in px]


# ---------------------------------------------------------------- buttons (wood)

BUTTONS = {
    #            fill        light       dark        lip
    "normal":   ("#8e6446", "#b2875f", "#6a4632", "#4a2f24"),
    "hover":    ("#a5774f", "#cfa274", "#7a5238", "#4a2f24"),
    "pressed":  ("#6a4632", "#5a3b2a", "#5a3b2a", None),
    "disabled": ("#44424f", "#55536a", "#36354a", "#2a2936"),
}


def button(state):
    fill, light, dark, lip = BUTTONS[state]
    if state == "pressed":  # pushed in: no lip, shaded top instead of lit
        c = Canvas(12, 12)
        c.rect(0, 0, 11, 11, OUT)
        c.rect(1, 1, 10, 10, hexc(fill))
        c.rect(1, 1, 10, 2, hexc("#4a2f24"))
        for x, y in ((0, 0), (11, 0), (0, 11), (11, 11)):
            c.set(x, y, (0, 0, 0, 0))
        return scale(c.px, K)
    return box(12, hexc(fill), hexc(light), hexc(dark), hexc(lip), lip_rows=2)


# ---------------------------------------------------------------- icons

def icon(rows, colors):
    c = Canvas(len(rows[0]), len(rows))
    c.stamp(rows, 0, 0, {k: hexc(v) for k, v in colors.items()})
    return scale(c.px, K)


COIN = icon(["..ooooo..",
             ".o11111o.",
             "o1022221o",
             "o1211121o",
             "o1211121o",
             "o1222221o",
             "o2222223o",
             ".o33333o.",
             "..ooooo.."],
            {"o": "#4a3214", "0": "#fff6c8", "1": "#f4d672", "2": "#d6a63b", "3": "#a5742a"})

RESEARCH = icon(["...oo...",
                 "..o01o..",
                 ".o0112o.",
                 "o011122o",
                 "o011223o",
                 ".o1223o.",
                 "..o23o..",
                 "...oo..."],
                {"o": "#102e5c", "0": "#d8f2ff", "1": "#7ec0f8", "2": "#3f8ae0", "3": "#2a5fb0"})

HEART = icon([".oo.oo.",
              "o01o12o",
              "o011122o"[:7],
              "o11122o",
              ".o122o.",
              "..o2o..",
              "...o..."],
             {"o": "#3a0f18", "0": "#ffd0c8", "1": "#e8604c", "2": "#b8323a"})

LOCK = icon(["..ooo..",
             ".o...o.",
             ".o...o.",
             "ooooooo",
             "o12221o",
             "o22o22o",
             "o22o22o",
             "o33333o",
             "ooooooo"],
            {"o": "#17161d", "1": "#b4b9c8", "2": "#7f8496", "3": "#55596a"})

SLIME = icon(["...oooo...",
              "..o0011o..",
              ".o011111o.",
              "o11o11o12o",
              "o11o11o12o",
              "o11111122o",
              "o22222222o",
              ".oooooooo."],
             {"o": "#10301f", "0": "#a2dd78", "1": "#45b34a", "2": "#2b8d42"})

SPEED = icon(["o...o....",
              "oo..oo...",
              "o1o.o1o..",
              "o11oo11o.",
              "o1o.o1o..",
              "oo..oo...",
              "o...o...."],
             {"o": "#14131b", "1": "#f4d672"})


PIP_FULL = icon([".oooo.",
                  "o0011o",
                  "o0112o",
                  "o1122o",
                  "o1223o",
                  ".oooo."],
                 {"o": "#4a3214", "0": "#fff6c8", "1": "#f4d672", "2": "#d6a63b", "3": "#a5742a"})

PIP_EMPTY = icon([".oooo.",
                  "o2222o",
                  "o2111o",
                  "o2111o",
                  "o2111o",
                  ".oooo."],
                 {"o": "#14131b", "1": "#3a3950", "2": "#201f2b"})


def keycap():
    """A small light keyboard key, 9-sliced behind hotkey letters (margins: 2 art px sides/top,
    3 art px bottom for the key's side face)."""
    return icon([".oooooo.",
                 "o000000o",
                 "o111111o",
                 "o111111o",
                 "o111111o",
                 "o111111o",
                 "o222222o",
                 "o222222o",
                 ".oooooo."],
                {"o": "#14131b", "0": "#fbf8ee", "1": "#e2dac6", "2": "#a89f8c"})


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "wip"
    os.makedirs(out, exist_ok=True)
    write_png(os.path.join(out, "keycap.png"), keycap())
    write_png(os.path.join(out, "pip_full.png"), PIP_FULL)
    write_png(os.path.join(out, "pip_empty.png"), PIP_EMPTY)
    write_png(os.path.join(out, "panel.png"), panel())
    write_png(os.path.join(out, "panel_dim.png"), panel_dim())
    for state in BUTTONS:
        write_png(os.path.join(out, f"button_{state}.png"), button(state))
    for name, img in (("icon_coin", COIN), ("icon_research", RESEARCH), ("icon_heart", HEART),
                      ("icon_lock", LOCK), ("icon_slime", SLIME), ("icon_speed", SPEED)):
        write_png(os.path.join(out, name + ".png"), img)
    print("wrote theme textures to", out)
