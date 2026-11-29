"""Small pixel textures for in-world bars and the beam's contact effect.

Bars are 9-slice friendly (1px margins): a 1px dark frame around a 2-row fill whose top row is a
highlight. The cooldown fill is light grey so the game can tint it per tower state.

usage: python ui_sheets.py <assets/ui dir> <projectiles dir>
"""
import os
import sys

from draw import Canvas, hexc
from pngio import write_png

FRAME = hexc("#14131b")
CLEAR = (0, 0, 0, 0)


def bar(fill_rows, frame=FRAME, w=5, h=4):
    """A framed bar: fill_rows are the colors of the inner rows, top to bottom."""
    c = Canvas(w, h)
    c.rect(0, 0, w - 1, h - 1, frame)
    for i, col in enumerate(fill_rows):
        c.rect(1, 1 + i, w - 2, 1 + i, col)
    return c.px


def frameless(fill_rows, w=5, h=4):
    """A fill with a transparent 1px border, for TextureProgressBar fills drawn over a frame."""
    c = Canvas(w, h)
    for i, col in enumerate(fill_rows):
        c.rect(1, 1 + i, w - 2, 1 + i, col)
    return c.px


def spark():
    """3x3 plus used by the beam's contact particles (tinted by the particle color ramp)."""
    c = Canvas(3, 3)
    c.stamp([".w.", "www", ".w."], 0, 0, {"w": hexc("#ffffff")})
    return c.px


def flare():
    """7x7 four-point star drawn where the beam hits."""
    c = Canvas(7, 7)
    c.stamp(["...a...",
             "...b...",
             "..bcb..",
             "abcwcba",
             "..bcb..",
             "...b...",
             "...a..."], 0, 0, {"a": hexc("#3f8ae0", 160), "b": hexc("#7ec0f8"), "c": hexc("#d8f2ff"),
                                "w": hexc("#ffffff")})
    return c.px


def beam_texture():
    """9px tall cross-section of the beam (Line2D tiles it along its length)."""
    rows = ["#2a5fb0", "#3f8ae0", "#7ec0f8", "#d8f2ff", "#ffffff", "#d8f2ff", "#7ec0f8", "#3f8ae0", "#2a5fb0"]
    c = Canvas(9, 9)
    for y, col in enumerate(rows):
        alpha = 150 if y in (0, 8) else 255
        c.rect(0, y, 8, y, hexc(col, alpha))
    return c.px


if __name__ == "__main__":
    ui_dir = sys.argv[1] if len(sys.argv) > 1 else "wip"
    proj_dir = sys.argv[2] if len(sys.argv) > 2 else "wip"
    os.makedirs(ui_dir, exist_ok=True)
    write_png(os.path.join(ui_dir, "health_bar_back.png"), bar([hexc("#3a2430"), hexc("#2c1b25")]))
    write_png(os.path.join(ui_dir, "health_bar_fill.png"), bar([hexc("#f2715a"), hexc("#d13b3b")]))
    write_png(os.path.join(ui_dir, "castle_bar_fill.png"), bar([hexc("#a2dd78"), hexc("#3e9650")]))
    write_png(os.path.join(ui_dir, "cooldown_bar_back.png"), bar([hexc("#2c2b38"), hexc("#23222d")]))
    write_png(os.path.join(ui_dir, "cooldown_bar_fill.png"), frameless([hexc("#ffffff"), hexc("#c9c9d2")]))
    write_png(os.path.join(proj_dir, "beam_spark.png"), spark())
    write_png(os.path.join(proj_dir, "beam_flare.png"), flare())
    write_png(os.path.join(proj_dir, "beam.png"), beam_texture())
    print("wrote bar and beam textures")
