#!/usr/bin/env python3
"""Generate the in-game pixel art for Shop Survivors into Assets.xcassets/Sprites.

Style target is the title illustration: chunky chibi characters, dark outlines, two-tone
shading, warm beige floors with teal and orange accents. Shadows are NOT baked in; the scene
draws one shared shadow texture under every character.

Usage: python3 scripts/generate_assets.py [--sheet preview.png]
"""

import json
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw

# A sprite atlas: everything lands on one GPU texture, so SpriteKit can batch the draw calls.
ROOT = Path(__file__).resolve().parents[1] / "ShopSurvivors" / "Assets.xcassets"
ATLAS = ROOT / "Sprites.spriteatlas"
UPSCALE = 4
INK = (38, 28, 40, 255)
SKIN = (255, 209, 163, 255)
SKIN_D = (232, 170, 124, 255)

made = {}


def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


def rgb(h):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


class Art:
    def __init__(self, w, h):
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)
        self.oy = 0  # vertical offset applied to every rect

    def r(self, x, y, w, h, c):
        y += self.oy
        if w > 0 and h > 0:
            self.d.rectangle([x, y, x + w - 1, y + h - 1], fill=c)

    def rows(self, x, y, spans, c):
        """spans: list of (dx, width) for consecutive rows."""
        for i, (dx, w) in enumerate(spans):
            self.r(x + dx, y + i, w, 1, c)

    def outline(self, color=INK):
        src = self.img.copy()
        a = src.load()
        out = self.img.load()
        w, h = src.size
        for y in range(h):
            for x in range(w):
                if a[x, y][3]:
                    continue
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and a[nx, ny][3]:
                        out[x, y] = color
                        break
        return self


def save(name, img, folder=ATLAS, upscale=UPSCALE):
    d = folder / f"{name}.imageset"
    d.mkdir(parents=True, exist_ok=True)
    img.resize((img.width * upscale, img.height * upscale), Image.NEAREST).save(d / f"{name}.png", optimize=True)
    (d / "Contents.json").write_text(json.dumps({
        "images": [{"filename": f"{name}.png", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n")
    made[name] = img


# ── Characters (24×33, feet on row 31) ───────────────────────────────────────

def character(spec, frame):
    a = Art(24, 33)
    a.oy = 1  # headroom for the raised walk frames
    hair, shirt, pants, shoes = spec["hair"], spec["shirt"], spec["pants"], spec["shoes"]
    hair_d, shirt_d, pants_d = shade(hair, 0.72), shade(shirt, 0.76), shade(pants, 0.74)
    hair_l = shade(hair, 1.28)
    bob = 0 if frame == "idle" else -1

    # Legs
    if frame == "walk1":
        legs = [(8, 24, 4), (13, 23, 4)]
    elif frame == "walk2":
        legs = [(8, 23, 4), (13, 24, 4)]
    else:
        legs = [(8, 24, 4), (13, 24, 4)]
    for i, (x, y, h) in enumerate(legs):
        a.r(x, y, 3, h, pants if i == 0 else pants_d)
        a.r(x - (1 if i == 0 else 0), y + h, 4, 2, shoes)

    # Back hair (behind the body)
    y = 2 + bob
    if spec["style"] == "ponytail":
        a.rows(1, y + 7, [(1, 3), (0, 4), (0, 4), (0, 4), (1, 3), (1, 2)], hair_d)
    if spec["style"] == "bob":
        a.r(4, y + 5, 16, 9, hair_d)

    # Torso
    ty = 17 + bob
    a.r(7, ty, 10, 8, shirt)
    a.r(14, ty, 3, 8, shirt_d)
    a.r(7, ty + 7, 10, 1, shirt_d)
    swing = {"idle": (0, 0), "walk1": (-1, 1), "walk2": (1, -1)}[frame]
    # Arms
    a.r(5, ty + 1 + swing[0], 2, 4, shirt)
    a.r(5, ty + 5 + swing[0], 2, 2, SKIN)
    a.r(17, ty + 1 + swing[1], 2, 4, shirt_d)
    a.r(17, ty + 5 + swing[1], 2, 2, SKIN_D)

    detail = spec.get("detail")
    if detail == "tie":
        a.r(10, ty, 4, 2, (245, 245, 240, 255))
        a.r(11, ty + 1, 2, 5, spec["accent"])
    elif detail == "apron":
        a.r(8, ty + 2, 8, 6, spec["accent"])
        a.r(9, ty, 1, 2, spec["accent"])
        a.r(14, ty, 1, 2, spec["accent"])
    elif detail == "stripe":
        a.r(7, ty + 3, 10, 2, spec["accent"])
    elif detail == "badge":
        a.r(9, ty + 2, 2, 2, spec["accent"])
        a.r(11, ty, 2, 1, SKIN)
    elif detail == "collar":
        a.r(10, ty, 4, 1, SKIN)

    # Head
    a.rows(5, y + 3, [(1, 12)] + [(0, 14)] * 8 + [(1, 12), (2, 10)], SKIN)
    a.r(17, y + 5, 2, 6, SKIN_D)
    a.r(7, y + 13, 10, 1, SKIN_D)
    # Face
    a.r(9, y + 8, 2, 3, INK)
    a.r(14, y + 8, 2, 3, INK)
    a.r(9, y + 8, 1, 1, (255, 255, 255, 255))
    a.r(14, y + 8, 1, 1, (255, 255, 255, 255))
    mouth = spec.get("mouth", "smile")
    if mouth == "smile":
        a.r(11, y + 12, 3, 1, (176, 84, 72, 255))
    elif mouth == "shout":
        a.r(11, y + 11, 3, 2, (150, 48, 52, 255))
    elif mouth == "grin":
        a.r(10, y + 11, 5, 2, (255, 255, 255, 255))
        a.r(10, y + 13, 5, 1, (176, 84, 72, 255))
    a.r(7, y + 11, 1, 1, (255, 160, 140, 255))
    a.r(17, y + 11, 1, 1, (240, 140, 120, 255))
    if spec.get("angry"):
        a.r(8, y + 6, 2, 1, INK); a.r(10, y + 7, 1, 1, INK)
        a.r(15, y + 6, 2, 1, INK); a.r(14, y + 7, 1, 1, INK)

    # Hair
    style = spec["style"]
    if style == "spiky":
        a.rows(4, y, [(3, 2), (2, 11), (1, 14), (0, 16), (0, 16), (0, 16)], hair)
        for sx in (7, 11, 15):
            a.r(sx, y - 1, 2, 1, hair)
        a.r(4, y + 6, 2, 3, hair); a.r(18, y + 6, 2, 3, hair_d)
        a.r(8, y + 6, 2, 1, hair); a.r(12, y + 6, 3, 1, hair)
    elif style == "ponytail":
        a.rows(4, y, [(3, 10), (1, 14), (0, 16), (0, 16), (0, 16)], hair)
        a.r(4, y + 5, 2, 5, hair); a.r(18, y + 5, 2, 4, hair_d)
        a.r(6, y + 5, 6, 1, hair)
        a.r(2, y + 6, 2, 2, spec["accent"])
    elif style == "bob":
        a.rows(4, y, [(3, 10), (1, 14), (0, 16), (0, 16), (0, 16)], hair)
        a.r(3, y + 5, 3, 9, hair); a.r(18, y + 5, 3, 9, hair_d)
        a.r(6, y + 5, 9, 1, hair)
    elif style == "slick":
        a.rows(4, y + 1, [(3, 10), (1, 14), (0, 16), (0, 16)], hair)
        a.r(4, y + 5, 1, 3, hair); a.r(19, y + 5, 1, 3, hair_d)
        a.r(13, y + 5, 5, 1, hair)
    elif style == "cap":
        cap = spec["accent"]
        a.rows(4, y, [(3, 10), (1, 14), (0, 16), (0, 16)], cap)
        a.r(15, y + 1, 4, 3, shade(cap, 0.78))
        a.r(9, y + 4, 13, 1, shade(cap, 0.66))
        a.r(4, y + 4, 2, 4, hair); a.r(19, y + 5, 1, 3, hair_d)
    if style != "cap":
        a.r(8, y + 1, 5, 1, hair_l)
        a.r(7, y + 2, 2, 1, hair_l)

    # Held item, front hand
    item = spec.get("item")
    iy = ty + swing[1]
    if item == "clipboard":
        a.r(15, iy + 1, 6, 7, (140, 92, 56, 255))
        a.r(16, iy + 2, 4, 5, (250, 246, 232, 255))
        a.r(17, iy + 3, 2, 1, (120, 130, 150, 255)); a.r(17, iy + 5, 2, 1, (120, 130, 150, 255))
        a.r(17, iy, 2, 1, (190, 196, 206, 255))
    elif item == "contract":
        a.r(15, iy + 1, 6, 8, (250, 246, 232, 255))
        a.r(16, iy + 2, 4, 1, (120, 130, 150, 255)); a.r(16, iy + 4, 4, 1, (120, 130, 150, 255))
        a.r(16, iy + 6, 3, 1, (220, 60, 60, 255))
    elif item == "megaphone":
        a.r(16, iy + 3, 2, 3, (235, 235, 240, 255))
        a.r(18, iy + 2, 2, 5, (240, 90, 70, 255)); a.r(20, iy + 1, 2, 7, (255, 126, 96, 255))
    elif item == "boxes":
        a.r(14, iy + 3, 8, 5, (214, 158, 96, 255)); a.r(17, iy + 3, 2, 5, (246, 206, 140, 255))
        a.r(15, iy - 1, 6, 4, (188, 130, 74, 255)); a.r(17, iy - 1, 2, 4, (246, 206, 140, 255))
    elif item == "bag":
        a.r(16, iy + 5, 6, 6, (255, 150, 52, 255)); a.r(20, iy + 5, 2, 6, (222, 112, 30, 255))
        a.r(17, iy + 3, 1, 2, (250, 240, 226, 255)); a.r(20, iy + 3, 1, 2, (250, 240, 226, 255))
        a.r(18, iy + 7, 2, 2, (255, 228, 180, 255))
    return a.outline().img


CHARACTERS = {
    "player": dict(style="spiky", hair=rgb("6b4030"), shirt=rgb("1fb59a"), pants=rgb("2f5380"),
                   shoes=rgb("7a4a2c"), accent=rgb("ffffff"), detail="collar"),
    "companion": dict(style="ponytail", hair=rgb("d67a2a"), shirt=rgb("ff7f3a"), pants=rgb("35608f"),
                      shoes=rgb("c9622a"), accent=rgb("ffd45c"), detail="collar", item="bag"),
    "clerk_pitcher": dict(style="spiky", hair=rgb("2aa6c9"), shirt=rgb("3f7fe0"), pants=rgb("2c3550"),
                          shoes=rgb("4b3a3a"), accent=rgb("ffd84d"), detail="badge", item="clipboard",
                          mouth="grin", angry=True),
    "clerk_closer": dict(style="slick", hair=rgb("3a3346"), shirt=rgb("8a3350"), pants=rgb("3a2a3c"),
                         shoes=rgb("2c2430"), accent=rgb("ff4f5a"), detail="tie", item="contract",
                         mouth="grin", angry=True),
    "clerk_sprinter": dict(style="cap", hair=rgb("5b3b22"), shirt=rgb("46c65a"), pants=rgb("2e4a3c"),
                           shoes=rgb("f2f2f2"), accent=rgb("ffd23f"), detail="stripe", item="megaphone",
                           mouth="shout", angry=True),
    "clerk_upseller": dict(style="bob", hair=rgb("8d4fd0"), shirt=rgb("f2e6d0"), pants=rgb("4a3a68"),
                           shoes=rgb("3b2f4a"), accent=rgb("b565f0"), detail="apron", item="boxes",
                           mouth="shout", angry=True),
}


# ── Store fixtures (40×34 art, bottom-anchored) ─────────────────────────────

def shelf_base(wood, back):
    a = Art(40, 34)
    a.r(1, 3, 38, 29, wood)
    a.r(1, 3, 38, 2, shade(wood, 1.25))
    a.r(3, 6, 34, 10, back)
    a.r(3, 18, 34, 10, back)
    a.r(1, 16, 38, 2, shade(wood, 1.15))
    a.r(1, 28, 38, 4, shade(wood, 0.78))
    a.r(37, 5, 2, 23, shade(wood, 0.8))
    return a


def fixture_electronics():
    a = shelf_base(rgb("5f7f95"), rgb("22394d"))
    for i, c in enumerate(["47d7f0", "ff9a3d", "7be36b"]):
        x = 5 + i * 11
        a.r(x, 7, 9, 7, rgb("10202c")); a.r(x + 1, 8, 7, 5, rgb(c))
        a.r(x + 1, 8, 3, 1, (255, 255, 255, 255)); a.r(x + 3, 14, 3, 2, rgb("10202c"))
    for i, c in enumerate(["e9eef2", "ff6f61", "e9eef2", "ffd45c", "47d7f0"]):
        x = 4 + i * 7
        a.r(x, 21, 5, 7, rgb(c)); a.r(x + 1, 22, 3, 3, rgb("22394d"))
    return a.outline().img


def fixture_fashion():
    a = Art(40, 34)
    metal = rgb("6c6478")
    a.r(2, 3, 36, 2, metal); a.r(2, 3, 2, 27, metal); a.r(36, 3, 2, 27, metal)
    a.r(0 + 1, 29, 38, 3, rgb("a8683e")); a.r(1, 29, 38, 1, rgb("d08d58"))
    for i, c in enumerate(["1fb59a", "f7efe0", "ff7f3a", "e85d8a"]):
        x = 6 + i * 7
        col = rgb(c)
        a.r(x + 2, 5, 1, 2, INK)
        a.rows(x, 7, [(1, 4), (0, 6), (0, 6), (0, 6)], col)
        a.r(x + 1, 11, 4, 11, col); a.r(x + 4, 11, 1, 11, shade(col, 0.78)); a.r(x + 1, 21, 4, 1, shade(col, 0.7))
        a.r(x + 1, 26, 5, 3, shade(col, 0.92)); a.r(x + 1, 25, 5, 1, shade(col, 1.1))
    return a.outline().img


def fixture_grocery():
    a = shelf_base(rgb("b5793f"), rgb("5d3b22"))
    for i, c in enumerate(["f0483e", "ffb02e", "6cc644"]):
        x = 5 + i * 11
        a.r(x - 1, 12, 10, 4, rgb("d9a463"))
        for j in range(3):
            a.r(x + j * 3, 9, 2, 3, rgb(c)); a.r(x + j * 3, 9, 1, 1, shade(rgb(c), 1.3))
            a.r(x + 1 + j * 3, 7, 2, 2, shade(rgb(c), 0.88))
    for i, c in enumerate(["f7efe0", "47b5f0", "f0483e", "ffd45c", "6cc644", "f7efe0"]):
        x = 4 + i * 6
        a.r(x, 20, 4, 8, rgb(c)); a.r(x, 23, 4, 2, shade(rgb(c), 0.72)); a.r(x + 1, 19, 2, 1, rgb("e9eef2"))
    return a.outline().img


def fixture_endless():
    a = shelf_base(rgb("5a4390"), rgb("1f1638"))
    neon = ["ff5fd2", "58e6ff", "c78bff", "ffe45c"]
    for i, c in enumerate(neon):
        a.r(5 + i * 8, 8, 6, 8, rgb(c)); a.r(6 + i * 8, 9, 2, 2, (255, 255, 255, 255))
        a.r(5 + (3 - i) * 8, 21, 6, 7, shade(rgb(c), 0.8))
    return a.outline().img


def prop_plant():
    a = Art(24, 34)
    leaf, leaf_d, leaf_l = rgb("4fae3c"), rgb("2f7d34"), rgb("8ad94f")
    a.rows(3, 3, [(7, 4), (5, 8), (3, 12), (1, 16), (0, 18), (0, 18), (1, 16), (0, 18), (0, 18), (2, 14), (3, 12),
                  (5, 8), (6, 6), (7, 4)], leaf)
    for x, y in ((6, 9), (12, 7), (16, 10), (9, 13), (14, 14)):
        a.r(x, y, 3, 1, leaf_l); a.r(x + 1, y + 1, 1, 3, leaf_d)
    a.r(5, 19, 14, 3, rgb("28b8a4")); a.r(6, 22, 12, 9, rgb("1c9285")); a.r(15, 22, 3, 9, rgb("14736b"))
    a.r(6, 19, 12, 1, rgb("7a4a2c"))
    return a.outline().img


# ── Pickups, weapons, icons ──────────────────────────────────────────────────

def coupon():
    a = Art(24, 18)
    p, e = rgb("ffd45c"), rgb("ff8a34")
    a.r(2, 3, 20, 12, p); a.r(2, 3, 20, 2, shade(p, 1.12)); a.r(2, 13, 20, 2, e)
    a.r(1, 5, 1, 2, p); a.r(1, 10, 1, 2, p); a.r(22, 5, 1, 2, p); a.r(22, 10, 1, 2, p)
    red = rgb("d9402f")
    a.r(6, 6, 2, 2, red); a.r(14, 10, 2, 2, red)       # %
    for i in range(6):
        a.r(14 - i, 6 + i, 2, 1, red)
    return a.outline().img


def xp_orb():
    a = Art(16, 16)
    c = rgb("2fd3e8")
    a.rows(2, 2, [(5, 2), (4, 4), (3, 6), (2, 8), (1, 10), (0, 12), (1, 10), (2, 8), (3, 6), (4, 4), (5, 2)], c)
    a.rows(8, 2, [(0, 1), (0, 2), (0, 3), (0, 4), (0, 5), (0, 6), (0, 5), (0, 4), (0, 3), (0, 2), (0, 1)], rgb("1598b8"))
    a.r(5, 6, 2, 2, (235, 255, 255, 255)); a.r(7, 4, 1, 2, (200, 250, 255, 255))
    return a.outline().img


def pricetag():
    a = Art(18, 18)
    o = rgb("ff8a34")
    a.rows(3, 2, [(4, 4), (3, 6), (2, 8), (1, 10)], o)
    a.r(4, 6, 10, 10, o); a.r(12, 6, 2, 10, shade(o, 0.8))
    a.r(8, 4, 2, 2, INK)
    w = (255, 248, 230, 255)
    a.r(8, 7, 2, 8, w); a.r(6, 8, 5, 1, w); a.r(6, 9, 2, 1, w); a.r(6, 11, 6, 1, w); a.r(10, 12, 2, 1, w); a.r(6, 13, 5, 1, w)
    return a.outline().img


def receipt():
    a = Art(18, 18)
    p = rgb("fbf7ea")
    a.r(4, 2, 10, 13, p)
    for i in range(5):
        a.r(4 + i * 2, 15, 1, 1, p)
    a.r(12, 2, 2, 13, shade(p, 0.88))
    a.r(6, 4, 5, 1, rgb("1fb59a"))
    for y in (6, 8, 10):
        a.r(6, y, 6, 1, rgb("9aa2b2"))
    a.r(6, 12, 3, 1, rgb("e0483a"))
    return a.outline().img


def laser():
    a = Art(18, 18)
    g = rgb("4a5670")
    a.r(3, 4, 10, 5, g); a.r(3, 4, 10, 1, shade(g, 1.4)); a.r(5, 9, 4, 6, shade(g, 0.8)); a.r(9, 9, 2, 2, rgb("ffd45c"))
    a.r(13, 5, 1, 3, rgb("ff4f5a"))
    a.outline()
    for i, x in enumerate((15, 17)):
        a.r(x, 4 - i, 1, 5 + i * 2, rgb("ff4f5a"))
    return a.img


def bag():
    a = Art(18, 18)
    t = rgb("1fb59a")
    a.r(3, 7, 12, 9, t); a.r(12, 7, 3, 9, shade(t, 0.76)); a.r(3, 7, 12, 1, shade(t, 1.25))
    h = rgb("fbf7ea")
    a.r(6, 3, 1, 4, h); a.r(11, 3, 1, 4, h); a.r(6, 2, 6, 1, h)
    a.r(6, 10, 5, 3, rgb("ffd45c"))
    return a.outline().img


def icon_sneaker():
    a = Art(18, 18)
    r = rgb("ff5a4f")
    a.r(3, 6, 5, 6, r); a.r(3, 9, 12, 4, r); a.r(7, 7, 4, 2, r); a.r(3, 13, 13, 2, (250, 250, 250, 255))
    a.r(7, 8, 1, 1, (255, 255, 255, 255)); a.r(9, 9, 1, 1, (255, 255, 255, 255)); a.r(12, 10, 3, 2, shade(r, 0.8))
    a.outline()
    for y, w in ((5, 2), (8, 2), (11, 2)):
        a.r(0, y, w, 1, (255, 255, 255, 255))
    return a.img


def icon_heart():
    a = Art(18, 18)
    p = rgb("ff6fa3")
    a.rows(3, 4, [(1, 4), (0, 12), (0, 12), (0, 12), (0, 12), (1, 10), (2, 8), (3, 6), (4, 4), (5, 2)], p)
    a.r(10, 4, 4, 1, p); a.r(8, 4, 2, 1, (0, 0, 0, 0))
    a.r(5, 6, 2, 2, (255, 235, 242, 255)); a.r(13, 6, 2, 3, shade(p, 0.8))
    return a.outline().img


def icon_cash():
    a = Art(18, 18)
    g = rgb("4cc26a")
    for i in range(3):
        a.r(2, 10 - i * 3 + 2, 14, 4, shade(g, 0.8 + i * 0.12)); a.r(2, 15 - i * 3, 14, 1, shade(g, 0.6))
    a.r(7, 6, 4, 4, rgb("e8ffe9")); a.r(8, 7, 2, 2, rgb("2f8a4a"))
    return a.outline().img


def coin():
    a = Art(10, 10)
    c = rgb("ffce3a")
    a.rows(1, 1, [(2, 4), (1, 6), (0, 8), (0, 8), (0, 8), (0, 8), (1, 6), (2, 4)], c)
    a.r(4, 3, 2, 4, rgb("c98a12")); a.r(3, 2, 2, 1, (255, 246, 200, 255))
    return a.outline().img


# ── Floors (seamless 64×64 art, tiled by the scene) ──────────────────────────

def floor(base, grout, speck, checker, seed):
    rnd = random.Random(seed)
    img = Image.new("RGBA", (64, 64), base)
    d = ImageDraw.Draw(img)
    for ty in range(4):
        for tx in range(4):
            x, y = tx * 16, ty * 16
            c = checker if (tx + ty) % 2 == 0 else base
            d.rectangle([x, y, x + 15, y + 15], fill=c)
            d.rectangle([x, y, x + 15, y], fill=shade(c, 1.05))
            d.rectangle([x, y, x, y + 15], fill=shade(c, 1.05))
            d.rectangle([x + 15, y, x + 15, y + 15], fill=grout)
            d.rectangle([x, y + 15, x + 15, y + 15], fill=grout)
            for _ in range(2):
                sx, sy = x + rnd.randint(3, 12), y + rnd.randint(3, 12)
                d.rectangle([sx, sy, sx + rnd.randint(0, 1), sy], fill=speck)
    return img


FLOORS = {
    "floor_electronics": ("cfdfe6", "b4c9d3", "bccfd9", "d7e6ec"),
    "floor_fashion": ("f0d9cd", "dcbcae", "e4c8ba", "f5e2d8"),
    "floor_grocery": ("e6dfb9", "cdc493", "d8cfa2", "ece7c8"),
    "floor_endless": ("4a3c78", "382c60", "5a4b8c", "524384"),
    "floor_hub": ("ecdcb8", "d6c298", "e0cea6", "f1e4c6"),
}


def main():
    ATLAS.mkdir(parents=True, exist_ok=True)
    (ATLAS / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
    for name, spec in CHARACTERS.items():
        for frame in ("idle", "walk1", "walk2"):
            save(f"{name}_{frame}", character(spec, frame))
    for name, fn in {
        "prop_electronics": fixture_electronics, "prop_fashion": fixture_fashion,
        "prop_grocery": fixture_grocery, "prop_endless": fixture_endless, "prop_plant": prop_plant,
        "coupon": coupon, "xp_orb": xp_orb, "proj_pricetag": pricetag, "proj_receipt": receipt,
        "proj_laser": laser, "proj_bag": bag, "icon_speed": icon_sneaker, "icon_willpower": icon_heart,
        "icon_budget": icon_cash, "coin": coin,
    }.items():
        save(name, fn())
    # Floors tile as whole textures, so they stay outside the atlas.
    for i, (name, colors) in enumerate(FLOORS.items()):
        save(name, floor(*[rgb(c) for c in colors], seed=i), folder=ROOT, upscale=2)

    if "--sheet" in sys.argv:
        sheet = Image.new("RGBA", (1200, 760), rgb("ecdcb8"))
        x = y = 10
        for name, img in made.items():
            k = 2 if name.startswith("floor") else 4
            im = img.resize((img.width * k, img.height * k), Image.NEAREST)
            if x + im.width > 1190:
                x, y = 10, y + 140
            sheet.paste(im, (x, y), im)
            x += im.width + 10
        sheet.save(sys.argv[sys.argv.index("--sheet") + 1])
    print(f"wrote {len(made)} images")


if __name__ == "__main__":
    main()
