#!/usr/bin/env python3
"""
Minimalist Archetype Pixel Icon Generator for Love and Fight's 150+ Equipment Catalog.
Generates crisp 16x16/16x32/32x16/32x32 placeholder icons per weapon archetype,
armor slot (helmet/chest/legs), backpack/rig tier (T1~T6), and Terraria-style accessory group
using the locked Dark Moon Abyss palette + 1px #100c16 outline.
"""
import os
from PIL import Image, ImageDraw

OUT_DIR = "/Users/libenshi/Desktop/godot/love_and_fight/assets/sprites/items"
INK = (16, 12, 22, 255)
WOOD = (122, 84, 66, 255)
WOOD_D = (61, 40, 36, 255)
STEEL = (156, 154, 181, 255)
STEEL_D = (81, 78, 104, 255)
WHITE = (247, 242, 245, 255)

TIER_COL = {
    1: ((184, 174, 178, 255), (114, 112, 140, 255)),  # T1 White/Ash
    2: ((110, 224, 138, 255), (56, 120, 82, 255)),    # T2 Green
    3: ((73, 166, 191, 255), (36, 86, 114, 255)),     # T3 Blue
    4: ((185, 128, 240, 255), (107, 63, 160, 255)),   # T4 Purple
    5: ((250, 224, 120, 255), (168, 117, 44, 255)),   # T5 Gold
    6: ((255, 92, 108, 255), (130, 29, 50, 255)),     # T6 Secret Red
}


def add_outline(img: Image.Image) -> Image.Image:
    out = img.copy()
    src = img.load()
    dst = out.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 200:
                        dst[x, y] = INK
                        break
    return out


def save_ico(img: Image.Image, name: str):
    os.makedirs(OUT_DIR, exist_ok=True)
    add_outline(img).save(os.path.join(OUT_DIR, name))


def draw_weapon(subtype: str, tier: int):
    hi, lo = TIER_COL[tier]
    if subtype == "shortbow":
        img = Image.new("RGBA", (16, 28), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.arc([3, 3, 13, 24], 270, 90, fill=hi, width=2)
        d.line([(6, 4), (6, 23)], fill=WHITE, width=1)
        d.line([(4, 14), (13, 14)], fill=lo, width=1)
    elif subtype == "longbow":
        img = Image.new("RGBA", (16, 36), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.arc([3, 2, 13, 33], 270, 90, fill=hi, width=2)
        d.line([(6, 3), (6, 32)], fill=WHITE, width=1)
        d.line([(3, 18), (14, 18)], fill=hi, width=2)
    elif subtype == "crossbow":
        img = Image.new("RGBA", (28, 16), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle([3, 7, 24, 9], fill=WOOD)
        d.rectangle([16, 3, 20, 13], fill=hi)
        d.line([(12, 8), (25, 8)], fill=WHITE, width=1)
    elif subtype == "matchlock":
        img = Image.new("RGBA", (32, 16), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle([2, 8, 11, 12], fill=WOOD)
        d.rectangle([10, 6, 29, 9], fill=hi)
        d.rectangle([10, 8, 28, 9], fill=lo)
        d.rectangle([12, 5, 15, 7], fill=WHITE)
    elif subtype == "handcannon":
        img = Image.new("RGBA", (26, 16), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle([3, 9, 10, 13], fill=WOOD)
        d.rectangle([9, 5, 22, 11], fill=lo)
        d.rectangle([10, 5, 23, 8], fill=hi)
        d.rectangle([21, 4, 24, 12], fill=WHITE)
    elif subtype == "blade":
        img = Image.new("RGBA", (16, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.line([(10, 3), (8, 12), (7, 22)], fill=hi, width=3)
        d.line([(11, 3), (9, 12)], fill=WHITE, width=1)
        d.rectangle([4, 22, 11, 24], fill=lo)
        d.rectangle([6, 24, 8, 29], fill=WOOD)
    elif subtype == "sword":
        img = Image.new("RGBA", (16, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle([7, 3, 9, 22], fill=hi)
        d.line([(8, 3), (8, 21)], fill=WHITE, width=1)
        d.rectangle([3, 22, 13, 24], fill=lo)
        d.rectangle([7, 24, 9, 29], fill=WOOD)
    elif subtype == "dagger":
        img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.polygon([(8, 2), (10, 9), (6, 9)], fill=hi)
        d.rectangle([5, 9, 11, 11], fill=lo)
        d.rectangle([7, 11, 9, 14], fill=WOOD)
    elif subtype == "mace":
        img = Image.new("RGBA", (18, 28), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle([8, 12, 10, 26], fill=WOOD)
        d.ellipse([4, 3, 14, 13], fill=lo)
        d.ellipse([6, 4, 12, 10], fill=hi)
        for sx, sy in ((9, 2), (3, 8), (15, 8), (9, 14)):
            d.rectangle([sx - 1, sy - 1, sx + 1, sy + 1], fill=WHITE)
    elif subtype == "flail":
        img = Image.new("RGBA", (22, 28), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle([4, 14, 6, 26], fill=WOOD)
        d.line([(5, 14), (11, 8), (15, 10)], fill=STEEL, width=2)
        d.ellipse([11, 6, 20, 15], fill=lo)
        d.ellipse([13, 7, 18, 12], fill=hi)
    elif subtype == "axe":
        img = Image.new("RGBA", (22, 30), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle([10, 4, 12, 27], fill=WOOD)
        d.polygon([(12, 5), (19, 3), (19, 15), (12, 13)], fill=hi)
        d.polygon([(10, 6), (4, 4), (4, 14), (10, 12)], fill=lo)
    elif subtype == "spear":
        img = Image.new("RGBA", (16, 36), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle([7, 11, 9, 34], fill=WOOD)
        d.polygon([(8, 2), (12, 11), (4, 11)], fill=hi)
        d.line([(8, 2), (8, 11)], fill=WHITE, width=1)
    elif subtype == "shield":
        img = Image.new("RGBA", (24, 26), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.polygon([(4, 4), (20, 4), (19, 16), (12, 23), (5, 16)], fill=lo)
        d.polygon([(6, 6), (18, 6), (17, 15), (12, 20), (7, 15)], fill=hi)
        d.rectangle([10, 10, 14, 14], fill=WHITE)
    save_ico(img, f"ico_{subtype}_t{tier}.png")


def draw_armor_or_bag(kind: str, tier: int):
    hi, lo = TIER_COL[tier]
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if kind == "helmet":
        d.chord([4, 4, 20, 20], 180, 360, fill=hi)
        d.rectangle([4, 12, 20, 19], fill=lo)
        d.rectangle([6, 13, 18, 15], fill=INK)
        d.rectangle([10, 5, 14, 9], fill=WHITE)
    elif kind == "armor":
        d.rectangle([5, 5, 19, 19], fill=lo)
        d.rectangle([7, 6, 17, 15], fill=hi)
        d.rectangle([3, 5, 7, 11], fill=hi)
        d.rectangle([17, 5, 21, 11], fill=hi)
        d.rectangle([10, 8, 14, 12], fill=WHITE)
    elif kind == "legs":
        d.rectangle([5, 4, 19, 9], fill=hi)
        d.rectangle([5, 9, 10, 20], fill=lo)
        d.rectangle([14, 9, 19, 20], fill=lo)
        d.rectangle([6, 11, 9, 18], fill=hi)
        d.rectangle([15, 11, 18, 18], fill=hi)
    elif kind == "bag":
        d.rounded_rectangle([4, 5, 20, 20], radius=3, fill=lo)
        d.rectangle([6, 7, 18, 13], fill=hi)
        d.rectangle([9, 3, 15, 5], fill=WOOD)
        d.rectangle([10, 13, 14, 16], fill=WHITE)
    elif kind == "rig":
        d.rectangle([4, 6, 20, 19], fill=lo)
        for px_x in (6, 11, 16):
            d.rectangle([px_x, 9, px_x + 3, 17], fill=hi)
        d.rectangle([5, 4, 8, 7], fill=STEEL)
        d.rectangle([16, 4, 19, 7], fill=STEEL)
    save_ico(img, f"ico_{kind}_t{tier}.png")


def draw_accessory(group: str):
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    teal = (104, 242, 232, 255)
    deep = (45, 136, 155, 255)
    gold = (250, 224, 120, 255)
    if group == "boot":
        d.rectangle([5, 3, 10, 11], fill=deep)
        d.rectangle([4, 10, 13, 13], fill=teal)
        d.rectangle([10, 5, 13, 7], fill=gold)
    elif group == "bottle":
        d.rectangle([6, 2, 10, 5], fill=WOOD)
        d.ellipse([3, 5, 13, 14], fill=deep)
        d.ellipse([5, 7, 11, 12], fill=teal)
    elif group == "charm":
        d.polygon([(8, 2), (13, 8), (8, 14), (3, 8)], fill=gold)
        d.ellipse([6, 6, 10, 10], fill=teal)
    elif group == "cloak":
        d.polygon([(8, 2), (13, 13), (3, 13)], fill=deep)
        d.polygon([(8, 4), (11, 12), (5, 12)], fill=teal)
    elif group == "gear":
        d.ellipse([3, 3, 13, 13], fill=STEEL)
        d.ellipse([6, 6, 10, 10], fill=teal)
    elif group == "shield":
        d.polygon([(4, 3), (12, 3), (12, 10), (8, 14), (4, 10)], fill=deep)
        d.polygon([(6, 5), (10, 5), (10, 9), (8, 12), (6, 9)], fill=teal)
    elif group == "gem":
        d.polygon([(8, 2), (13, 6), (11, 13), (5, 13), (3, 6)], fill=teal)
        d.polygon([(8, 4), (10, 7), (8, 10), (6, 7)], fill=WHITE)
    elif group == "ring":
        d.ellipse([3, 4, 13, 14], outline=gold, width=2)
        d.rectangle([6, 2, 10, 5], fill=teal)
    elif group == "glove":
        d.rectangle([4, 5, 12, 12], fill=deep)
        d.rectangle([5, 3, 11, 8], fill=teal)
    elif group == "eye":
        d.ellipse([2, 4, 14, 12], fill=WHITE)
        d.ellipse([5, 5, 11, 11], fill=teal)
        d.ellipse([7, 7, 9, 9], fill=INK)
    save_ico(img, f"ico_acc_{group}.png")


def main():
    for st in ("shortbow", "longbow", "crossbow", "matchlock", "handcannon",
               "blade", "sword", "dagger", "mace", "flail", "axe", "spear", "shield"):
        for t in range(1, 7):
            draw_weapon(st, t)
    for k in ("helmet", "armor", "legs", "bag", "rig"):
        for t in range(1, 7):
            draw_armor_or_bag(k, t)
    for g in ("boot", "bottle", "charm", "cloak", "gear", "shield", "gem", "ring", "glove", "eye"):
        draw_accessory(g)
    print("Generated 118 minimalist equipment & accessory icons in", OUT_DIR)


if __name__ == "__main__":
    main()
