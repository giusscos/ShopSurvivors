#!/usr/bin/env python3
"""Draws the app icon as 64x64 pixel art, scaled to 1024x1024 without smoothing.

  python3 scripts/generate_icon.py <friend|clerk|bag|versus|piggy|hands|horde> out.png
"""
import math
import sys

from PIL import Image, ImageDraw, ImageFilter

N = 64
INK = (38, 28, 40, 255)
SKIN, SKIN_D = (255, 209, 163, 255), (232, 170, 124, 255)
WHITE, CREAM = (255, 255, 255, 255), (255, 246, 226, 255)
MOUTH, TONGUE = (120, 24, 40, 255), (240, 96, 96, 255)
TEAL, TEAL_D, TEAL_L = (32, 178, 160, 255), (20, 128, 122, 255), (96, 220, 196, 255)
ORANGE, ORANGE_D, ORANGE_L = (255, 138, 48, 255), (214, 92, 28, 255), (255, 178, 92, 255)
HAIR, HAIR_D, HAIR_L = (226, 116, 34, 255), (176, 78, 20, 255), (250, 158, 72, 255)
BROWN, BROWN_D, BROWN_L = (122, 72, 44, 255), (84, 48, 32, 255), (160, 100, 62, 255)
BLUE, BLUE_D, BLUE_L = (44, 168, 224, 255), (24, 116, 176, 255), (120, 214, 248, 255)
GREEN, GREEN_D, GREEN_L = (74, 200, 108, 255), (36, 140, 76, 255), (150, 236, 160, 255)
YELLOW, RED, SWEAT = (255, 206, 64, 255), (226, 58, 62, 255), (120, 226, 255, 255)


def layer():
    image = Image.new("RGBA", (N, N))
    return image, ImageDraw.Draw(image)


def stamp(canvas, art, outline=1, shadow=None):
    """Pastes art with an ink outline (and an optional hard drop shadow)."""
    alpha = art.getchannel("A")
    grown = alpha
    for _ in range(outline):
        grown = grown.filter(ImageFilter.MaxFilter(3))
    if shadow:
        canvas.paste(Image.new("RGBA", (N, N), shadow), (0, 2), grown)
    canvas.paste(INK, (0, 0, N, N), grown)
    canvas.paste(art, (0, 0), alpha)


def rays(a, b, cx, cy, count):
    image, _ = layer()
    for y in range(N):
        for x in range(N):
            turn = (math.atan2(y - cy, x - cx) / (2 * math.pi)) * count
            image.putpixel((x, y), a if math.floor(turn) % 2 else b)
    return image


GLYPHS = {
    "%": ["##....#", "##...##", "....##.", "...##..", "..##...", "##...##", "#....##"],
    "$": ["...#...", ".######", "##.#...", ".#####.", "...#.##", "######.", "...#..."],
}


def tag(cx, cy, angle, mark, color=ORANGE, light=ORANGE_L, size=1.0, ink=CREAM):
    """A price tag; only its outline is rotated, so the sign stays crisp."""
    art, d = layer()
    turn = math.radians(angle)

    def at(x, y):
        x, y = x * size, y * size
        return (cx + x * math.cos(turn) + y * math.sin(turn), cy - x * math.sin(turn) + y * math.cos(turn))

    d.polygon([at(-4, -13), at(4, -13), at(9, -7), at(9, 10), at(-9, 10), at(-9, -7)], fill=color)
    d.line([at(-8, -7), at(-3, -12)], fill=light)
    d.line([at(-8, -6), at(-8, 9)], fill=light)
    hx, hy = at(0, -9)
    d.rectangle([round(hx) - 1, round(hy) - 1, round(hx), round(hy)], fill=INK)
    gx, gy = at(0, 2)
    for row, line in enumerate(GLYPHS[mark]):
        for col, cell in enumerate(line):
            if cell == "#":
                d.point((round(gx) - 3 + col, round(gy) - 3 + row), fill=ink)
    return art


def eye(d, x, y, w, h, px, py, pw=3, ph=4):
    d.rectangle([x + 1, y, x + w - 2, y + h - 1], fill=WHITE)
    d.rectangle([x, y + 1, x + w - 1, y + h - 2], fill=WHITE)
    d.rectangle([x + px, y + py, x + px + pw - 1, y + py + ph - 1], fill=INK)
    d.point((x + px, y + py), fill=WHITE)


def drop(cx, cy):
    art, d = layer()
    d.polygon([(cx, cy - 4), (cx + 3, cy + 1), (cx + 2, cy + 3), (cx - 2, cy + 3), (cx - 3, cy + 1)], fill=SWEAT)
    d.point((cx - 1, cy + 1), fill=WHITE)
    return art


def friend():
    """The friend, terrified, hugging the wallet while price tags close in."""
    c = rays(TEAL, (40, 194, 172, 255), 32, 36, 14)
    stamp(c, tag(9, 13, 20, "%", RED, (255, 128, 120, 255)))
    stamp(c, tag(55, 13, -20, "$", ORANGE, ORANGE_L))
    tail, d = layer()
    d.ellipse([44, 20, 59, 36], fill=HAIR)
    d.polygon([(50, 32), (59, 30), (57, 46), (51, 42)], fill=HAIR_D)
    d.rectangle([45, 22, 48, 29], fill=TEAL_D)
    stamp(c, tail, 2)
    head, d = layer()
    d.rounded_rectangle([13, 12, 48, 49], 10, fill=SKIN)
    d.rectangle([15, 45, 46, 48], fill=SKIN_D)
    d.pieslice([11, 5, 50, 41], 180, 360, fill=HAIR)
    d.rectangle([11, 22, 15, 35], fill=HAIR)
    d.rectangle([46, 22, 50, 35], fill=HAIR_D)
    d.polygon([(15, 22), (47, 22), (43, 25), (38, 22), (33, 26), (26, 22), (20, 27), (16, 25)], fill=HAIR)
    d.arc([15, 8, 42, 34], 200, 280, fill=HAIR_L, width=2)
    eye(d, 18, 28, 11, 11, 4, 4)
    eye(d, 33, 28, 11, 11, 4, 4)
    d.line([(19, 26), (26, 24)], fill=HAIR_D)
    d.line([(36, 24), (43, 26)], fill=HAIR_D)
    d.rounded_rectangle([25, 41, 37, 48], 3, fill=MOUTH)
    d.rectangle([28, 46, 34, 48], fill=TONGUE)
    d.rectangle([27, 41, 35, 42], fill=WHITE)
    stamp(c, head, 2)
    stamp(c, drop(12, 30))
    wallet, d = layer()
    d.rounded_rectangle([12, 51, 51, 66], 3, fill=GREEN)
    d.rectangle([12, 51, 51, 53], fill=GREEN_L)
    d.rectangle([12, 59, 51, 66], fill=GREEN_D)
    d.rectangle([28, 55, 35, 62], fill=YELLOW)
    d.rectangle([30, 57, 33, 60], fill=GREEN_D)
    stamp(c, wallet, 2)
    for x in (8, 46):
        hand, d = layer()
        d.rounded_rectangle([x, 52, x + 9, 61], 3, fill=SKIN)
        for k in (3, 6):
            d.line([(x + k, 52), (x + k, 55)], fill=SKIN_D)
        stamp(c, hand)
    return c


def clerk():
    """A clerk grinning straight at you, price tag raised."""
    c = rays((250, 92, 70, 255), (255, 116, 78, 255), 30, 40, 14)
    body, d = layer()
    d.rounded_rectangle([7, 52, 50, 70], 5, fill=(52, 108, 214, 255))
    d.polygon([(21, 52), (36, 52), (29, 62)], fill=WHITE)
    d.rectangle([27, 55, 31, 66], fill=RED)
    stamp(c, body, 2)
    head, d = layer()
    d.rounded_rectangle([10, 14, 47, 53], 10, fill=SKIN)
    d.rectangle([13, 50, 44, 52], fill=SKIN_D)
    d.pieslice([8, 6, 49, 42], 180, 360, fill=BLUE)
    for x in (11, 19, 27, 35, 43):
        d.polygon([(x - 4, 14), (x + (x - 28) // 6, 3 + abs(x - 28) // 4), (x + 5, 14)], fill=BLUE)
    d.rectangle([8, 22, 12, 34], fill=BLUE)
    d.rectangle([45, 22, 49, 34], fill=BLUE_D)
    d.polygon([(12, 22), (46, 22), (42, 27), (37, 22), (31, 27), (25, 22), (18, 28), (13, 25)], fill=BLUE)
    d.arc([13, 9, 42, 36], 200, 280, fill=BLUE_L, width=2)
    eye(d, 15, 29, 11, 8, 5, 2, 4, 5)
    eye(d, 32, 29, 11, 8, 3, 2, 4, 5)
    for a, b in (((14, 26), (26, 30)), ((43, 26), (31, 30))):
        d.line([a, b], fill=INK, width=2)
    d.pieslice([15, 32, 42, 51], 0, 180, fill=INK)
    d.pieslice([17, 33, 40, 49], 0, 180, fill=WHITE)
    for x in (22, 28, 34):
        d.line([(x, 41), (x, 48)], fill=(200, 206, 220, 255))
    stamp(c, head, 2)
    stamp(c, tag(51, 45, -12, "%", YELLOW, WHITE, ink=RED), 2)
    hand, d = layer()
    d.rounded_rectangle([44, 56, 57, 67], 3, fill=SKIN)
    for x in (48, 52):
        d.line([(x, 56), (x, 60)], fill=SKIN_D)
    stamp(c, hand)
    return c


def bag():
    """A frightened shopping bag."""
    c = rays((58, 38, 122, 255), (70, 48, 142, 255), 32, 38, 14)
    stamp(c, tag(9, 14, 18, "%", RED, (255, 128, 120, 255)))
    stamp(c, tag(55, 14, -18, "$", TEAL, TEAL_L))
    handles, d = layer()
    d.arc([21, 5, 42, 34], 180, 360, fill=CREAM, width=3)
    stamp(c, handles, 2)
    b, d = layer()
    d.polygon([(12, 21), (51, 21), (55, 59), (8, 59)], fill=ORANGE)
    d.polygon([(46, 21), (51, 21), (55, 59), (48, 59)], fill=ORANGE_D)
    d.rectangle([12, 21, 51, 23], fill=ORANGE_L)
    eye(d, 16, 28, 13, 14, 5, 5, 4, 5)
    eye(d, 33, 28, 13, 14, 5, 5, 4, 5)
    d.rounded_rectangle([24, 45, 38, 55], 4, fill=MOUTH)
    d.rectangle([27, 52, 35, 55], fill=TONGUE)
    d.rectangle([26, 45, 36, 46], fill=WHITE)
    stamp(c, b, 2)
    stamp(c, drop(53, 33))
    return c


def clerk_head(hair, hair_d, hair_l):
    head, d = layer()
    d.rounded_rectangle([12, 12, 51, 56], 11, fill=SKIN)
    d.pieslice([9, 3, 54, 44], 180, 360, fill=hair)
    for x in (13, 22, 32, 42, 50):
        d.polygon([(x - 5, 13), (x + (x - 32) // 6, 1 + abs(x - 32) // 4), (x + 5, 13)], fill=hair)
    d.rectangle([9, 22, 13, 36], fill=hair)
    d.rectangle([50, 22, 54, 36], fill=hair_d)
    d.polygon([(13, 22), (50, 22), (45, 27), (39, 22), (32, 28), (25, 22), (18, 28)], fill=hair)
    d.arc([15, 7, 46, 36], 280, 340, fill=hair_l, width=2)
    eye(d, 17, 30, 12, 9, 5, 2, 4, 5)
    eye(d, 35, 30, 12, 9, 3, 2, 4, 5)
    d.line([(15, 26), (28, 31)], fill=INK, width=2)
    d.line([(48, 26), (35, 31)], fill=INK, width=2)
    d.pieslice([16, 32, 47, 55], 0, 180, fill=INK)
    d.pieslice([18, 33, 45, 53], 0, 180, fill=WHITE)
    for x in (24, 31, 38):
        d.line([(x, 43), (x, 52)], fill=(200, 206, 220, 255))
    return head


def friend_head():
    head, d = layer()
    d.rounded_rectangle([12, 12, 51, 56], 11, fill=SKIN)
    d.pieslice([9, 4, 54, 44], 180, 360, fill=HAIR)
    d.rectangle([9, 23, 14, 42], fill=HAIR)
    d.rectangle([49, 23, 54, 42], fill=HAIR_D)
    d.polygon([(14, 23), (50, 23), (44, 27), (38, 23), (32, 28), (25, 23), (18, 29)], fill=HAIR)
    d.arc([14, 7, 46, 36], 200, 262, fill=HAIR_L, width=2)
    eye(d, 16, 29, 14, 14, 6, 5, 3, 4)
    eye(d, 34, 29, 14, 14, 6, 5, 3, 4)
    d.rounded_rectangle([18, 45, 46, 54], 4, fill=MOUTH)
    d.rectangle([22, 52, 42, 54], fill=TONGUE)
    d.rectangle([21, 45, 43, 46], fill=WHITE)
    return head


def versus():
    """One face, two halves: the terrified friend and the grinning clerk."""
    left = Image.new("RGBA", (N, N), (40, 194, 172, 255))
    stamp(left, friend_head(), 2)
    stamp(left, drop(6, 24))
    right = Image.new("RGBA", (N, N), (240, 66, 62, 255))
    stamp(right, clerk_head(BLUE, BLUE_D, BLUE_L), 2)
    c = left.copy()
    for y in range(N):
        edge = 32 + abs(y % 22 - 11) // 2 - 3
        for x in range(N):
            if x > edge + 2:
                c.putpixel((x, y), right.getpixel((x, y)))
            elif x >= edge - 2:
                c.putpixel((x, y), YELLOW if abs(x - edge) < 2 else INK)
    return c


def piggy():
    """The budget: a battered piggy bank that is still standing."""
    pink, pink_d, pink_l = (255, 142, 170, 255), (222, 92, 128, 255), (255, 196, 212, 255)
    c = rays((36, 120, 208, 255), (50, 138, 224, 255), 32, 38, 14)
    for x in (12, 42):
        ear, d = layer()
        d.polygon([(x, 8), (x + 9, 12), (x + 9, 24), (x - 1, 24)] if x < 30 else [(x + 9, 8), (x, 12), (x, 24), (x + 10, 24)], fill=pink_d)
        stamp(c, ear, 2)
    b, d = layer()
    d.rounded_rectangle([6, 13, 57, 60], 19, fill=pink)
    d.rounded_rectangle([12, 54, 51, 60], 5, fill=pink_d)
    d.arc([9, 18, 46, 50], 195, 250, fill=pink_l, width=2)
    eye(d, 13, 28, 13, 11, 7, 4, 4, 5)
    eye(d, 38, 28, 13, 11, 3, 4, 4, 5)
    d.line([(13, 27), (25, 30)], fill=INK, width=2)
    d.line([(51, 27), (39, 30)], fill=INK, width=2)
    d.rounded_rectangle([22, 37, 42, 49], 5, fill=pink_d)
    d.rounded_rectangle([23, 38, 41, 47], 4, fill=pink_l)
    d.rectangle([27, 41, 29, 44], fill=MOUTH)
    d.rectangle([35, 41, 37, 44], fill=MOUTH)
    d.line([(26, 54), (38, 54)], fill=INK)
    d.line([(45, 49), (52, 42)], fill=CREAM, width=4)
    d.point([(47, 47), (50, 44)], fill=ORANGE)
    d.point([(48, 45), (49, 46)], fill=SKIN_D)
    stamp(c, b, 2)
    band, d = layer()
    d.rectangle([7, 20, 56, 24], fill=RED)
    d.rectangle([7, 24, 56, 24], fill=(170, 34, 48, 255))
    stamp(c, band)
    knot, d = layer()
    d.polygon([(56, 22), (63, 17), (63, 24)], fill=RED)
    d.polygon([(56, 23), (63, 27), (60, 32)], fill=(170, 34, 48, 255))
    stamp(c, knot)
    slot, d = layer()
    d.ellipse([24, 1, 40, 17], fill=YELLOW)
    d.arc([26, 3, 38, 15], 0, 360, fill=(226, 158, 28, 255))
    d.rectangle([31, 5, 33, 12], fill=(200, 128, 16, 255))
    coin = Image.new("RGBA", (N, N))
    stamp(coin, slot, 2)
    cut, d = layer()
    d.rectangle([22, 14, 42, 15], fill=INK)
    c.paste(coin.crop((0, 0, N, 14)), (0, 0), coin.crop((0, 0, N, 14)))
    c.paste(cut, (0, 0), cut)
    return c


def hands():
    """Clerks' hands grabbing at your wallet from every side."""
    c = rays((255, 196, 48, 255), (255, 210, 84, 255), 32, 33, 16)
    w, d = layer()
    d.rounded_rectangle([11, 18, 52, 48], 4, fill=GREEN)
    d.rectangle([12, 18, 51, 20], fill=GREEN_L)
    d.rectangle([12, 45, 51, 48], fill=GREEN_D)
    eye(d, 19, 23, 12, 13, 4, 4, 4, 5)
    eye(d, 33, 23, 12, 13, 4, 4, 4, 5)
    d.rounded_rectangle([26, 38, 37, 45], 3, fill=MOUTH)
    d.rectangle([28, 43, 35, 45], fill=TONGUE)
    bill, d = layer()
    d.rectangle([20, 8, 43, 24], fill=(190, 240, 180, 255))
    d.rectangle([22, 10, 41, 22], outline=GREEN_D)
    d.rectangle([30, 12, 33, 15], fill=GREEN_D)
    stamp(c, bill, 2)
    stamp(c, w, 2)
    sleeves = [(BLUE, BLUE_D), (RED, (160, 32, 48, 255)), ((150, 84, 220, 255), (104, 52, 168, 255)), ((60, 180, 90, 255), GREEN_D)]
    for n, (sleeve, dark) in enumerate(sleeves):
        arm = Image.new("RGBA", (34, 34))
        d = ImageDraw.Draw(arm)
        d.polygon([(0, 18), (9, 10), (18, 19), (9, 34), (0, 34)], fill=sleeve)
        d.polygon([(4, 34), (18, 19), (15, 16), (0, 31), (0, 34)], fill=dark)
        d.polygon([(9, 9), (12, 6), (22, 16), (19, 19)], fill=CREAM)
        d.rounded_rectangle([13, 5, 24, 16], 3, fill=SKIN)
        for x, y in ((14, 1), (18, 0), (22, 1)):
            d.rounded_rectangle([x, y, x + 2, y + 9], 1, fill=SKIN)
        d.rounded_rectangle([22, 11, 28, 14], 1, fill=SKIN)
        d.line([(17, 4), (17, 9)], fill=SKIN_D)
        d.line([(21, 4), (21, 9)], fill=SKIN_D)
        if n == 1 or n == 2:
            arm = arm.transpose(Image.FLIP_LEFT_RIGHT)
        if n >= 2:
            arm = arm.transpose(Image.FLIP_TOP_BOTTOM)
        art, _ = layer()
        art.paste(arm, [(-9, 40), (39, 40), (39, -10), (-9, -10)][n], arm)
        stamp(c, art, 2)
    return c


def horde():
    """You, alone under the lights, with a mall full of glowing eyes behind you."""
    c = rays((92, 48, 168, 255), (108, 58, 188, 255), 32, 40, 14)
    shade, rim = (34, 22, 70, 255), (62, 40, 116, 255)
    for x, y in ((18, 13), (46, 13), (32, 9), (6, 27), (58, 27)):
        mob, d = layer()
        d.rounded_rectangle([x - 9, y - 8, x + 9, y + 9], 5, fill=shade)
        d.rounded_rectangle([x - 11, y + 11, x + 11, y + 40], 5, fill=shade)
        d.line([(x - 5, y - 8), (x + 5, y - 8)], fill=rim)
        for side in (-1, 1):
            d.polygon([(x + side * 7, y - 3), (x + side * 2, y), (x + side * 2, y + 2), (x + side * 7, y + 2)], fill=YELLOW)
            d.rectangle([x + side * 3 - (side < 0), y, x + side * 3 + (side > 0), y + 2], fill=RED)
        stamp(c, mob)
    body, d = layer()
    d.rounded_rectangle([15, 51, 48, 70], 6, fill=TEAL)
    d.rectangle([15, 58, 18, 66], fill=TEAL_D)
    d.rectangle([45, 58, 48, 66], fill=TEAL_D)
    body = body.transform((N, N), Image.AFFINE, (1, 0, 0, 0, 1, -6))
    stamp(c, body, 2)
    head, d = layer()
    d.rounded_rectangle([14, 21, 49, 54], 10, fill=SKIN)
    d.rectangle([18, 52, 45, 54], fill=SKIN_D)
    d.pieslice([12, 14, 51, 46], 180, 360, fill=BROWN)
    for x in (18, 27, 37, 45):
        d.polygon([(x - 5, 20), (x + 2, 11 + abs(x - 32) // 4), (x + 5, 20)], fill=BROWN)
    d.rectangle([12, 29, 16, 38], fill=BROWN)
    d.rectangle([47, 29, 51, 38], fill=BROWN_D)
    d.polygon([(16, 29), (47, 29), (42, 33), (36, 29), (30, 34), (24, 29), (18, 34)], fill=BROWN)
    d.arc([17, 17, 42, 40], 205, 280, fill=BROWN_L, width=2)
    eye(d, 18, 35, 11, 10, 5, 3, 4, 5)
    eye(d, 34, 35, 11, 10, 2, 3, 4, 5)
    d.line([(17, 32), (28, 35)], fill=BROWN_D, width=2)
    d.line([(46, 32), (35, 35)], fill=BROWN_D, width=2)
    d.rounded_rectangle([25, 47, 38, 51], 1, fill=WHITE)
    d.line([(25, 49), (38, 49)], fill=INK)
    d.line([(31, 47), (31, 51)], fill=INK)
    head = head.transform((N, N), Image.AFFINE, (1, 0, 0, 0, 1, -6))
    stamp(c, head, 2)
    return c


if __name__ == "__main__":
    art = {"friend": friend, "clerk": clerk, "bag": bag,
           "versus": versus, "piggy": piggy, "hands": hands, "horde": horde}[sys.argv[1]]()
    art.convert("RGB").resize((1024, 1024), Image.NEAREST).save(sys.argv[2])
