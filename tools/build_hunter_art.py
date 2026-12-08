"""Paint the hunter, held equipment and first mine bay on the world's two-pixel grid."""
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw

SPRITES = Path(__file__).resolve().parents[1] / "assets/sprites"
PAL = {
    "k": "#211d2a", "z": "#322b39", "d": "#373946", "n": "#424754",
    "b": "#566575", "s": "#738998", "l": "#a2b1aa", "i": "#d1d1b1",
    "v": "#513444", "r": "#854652", "p": "#bb6970", "m": "#533b3b",
    "w": "#805744", "a": "#ae7952", "t": "#d39a65", "g": "#efc780",
    "h": "#543b35", "f": "#ac7757", "u": "#d9a47a", "e": "#f3c899",
}
INK = {key: ImageColor.getcolor(value, "RGBA") for key, value in PAL.items()}


def bitmap(image, x, y, rows):
    for dy, row in enumerate(rows):
        for dx, value in enumerate(row):
            if value != "." and 0 <= x + dx < image.width and 0 <= y + dy < image.height:
                image.putpixel((x + dx, y + dy), INK[value])


def line(draw, points, color, width=1):
    draw.line(points, fill=PAL[color], width=width)


def save(image, relative):
    image.resize((image.width * 2, image.height * 2), Image.Resampling.NEAREST).save(SPRITES / relative)


# Each leg follows hip, knee, ankle, toe. Far boot first keeps the stride readable.
STANDARD = (((9, 16), (8, 19), (7, 22), (9, 23)), ((11, 16), (11, 19), (11, 22), (14, 23)))
STRIDES = [
    STANDARD, STANDARD,
    (((9, 16), (7, 19), (5, 21), (6, 22)), ((11, 16), (13, 19), (14, 22), (16, 23))),
    (((9, 16), (7, 18), (8, 20), (10, 21)), ((11, 16), (11, 19), (10, 22), (13, 23))),
    (((9, 16), (12, 18), (13, 22), (16, 23)), ((11, 16), (8, 19), (5, 21), (7, 22))),
    (((9, 16), (10, 19), (9, 22), (12, 23)), ((11, 16), (12, 18), (10, 20), (12, 21))),
    (((9, 15), (7, 18), (5, 17), (5, 19)), ((11, 15), (14, 16), (13, 19), (15, 19))),
    (((9, 16), (8, 19), (7, 21), (9, 22)), ((11, 16), (13, 18), (13, 20), (15, 21))),
    (((9, 16), (6, 18), (6, 16), (8, 16)), ((11, 16), (13, 18), (13, 15), (15, 15))),
    (((9, 19), (7, 21), (6, 22), (9, 23)), ((12, 19), (15, 19), (13, 22), (16, 23))),
]
# idle, breathe, four walk contacts, rising, falling, tucked roll, kneeling at the box
OFFSETS = [(0, 0), (0, 1), (1, 0), (0, 1), (1, 0), (0, 1), (0, -1), (0, 0), (0, 1), (1, 4)]


def legs(image, frame):
    draw = ImageDraw.Draw(image)
    for far, (hip, knee, ankle, toe) in enumerate(STRIDES[frame]):
        line(draw, (hip, knee, ankle), "k", 4)
        line(draw, (hip, knee), "n" if not far else "b", 2)
        line(draw, (knee, ankle), "z" if not far else "m", 2)
        line(draw, [(ankle[0] - 1, ankle[1]), (toe[0], toe[1])], "k", 3)
        line(draw, [(ankle[0], ankle[1]), (toe[0] - 1, toe[1] - 1)], "m" if not far else "w", 2)
        if far:
            line(draw, [(knee[0], knee[1]), (knee[0] + 1, knee[1])], "a")


def upper(image, frame, layer):
    dx, dy = OFFSETS[frame]

    def stamp(x, y, rows):
        bitmap(image, x + dx, y + dy, rows)

    if layer == 1:  # Shirt and exposed head remain visible with both armour slots empty.
        stamp(6, 8, [
            "...kmmkk", "..kffukk", ".kndduuk", "kbbnnnkk", "knbnnnbk",
            ".kdnnbbk", ".knddnnk", ".kwwwwmk", ".kkddnkk",
        ])
        stamp(7, 3, [
            "....kkk", "..khwwhk", ".khwwahhk", ".khhwwffk", ".khhwfuuk",
            "..khfukuk", "..khfueeuk", "...khfuuk", "....khffk",
        ])
    elif layer == 2:  # Split duster, its turned-up collar and the diagonal cartridge strap.
        trail = 2 if frame in (2, 4, 6, 7) else 0
        d = ImageDraw.Draw(image)
        d.polygon([(7+dx, 10+dy), (11+dx, 11+dy), (9+dx, 17+dy),
                   (7+dx, 19+dy), (6+dx, 17+dy), (3+dx-trail, 19+dy),
                   (4+dx-trail, 15+dy)], fill=PAL["k"])
        line(d, [(6+dx, 13+dy), (5+dx-trail, 16+dy), (4+dx-trail, 17+dy)], "b", 2)
        stamp(5, 9, [
            "...kk...k", "..ksnk.kk", ".klssrrpk", ".ksbbaurk", "..kbabslk",
            "..kwabnbk", "..kmmgtwk", ".ksbdnbkk", ".klsdkbsk", ".kbk..kbk",
        ])
    elif layer == 3:  # Pinched felt crown, weathered band and right-facing tilted brim.
        stamp(2, 2, [
            ".....knk..kk", "....ksbbkkbk", "....kbbnbnbk",
            "...kmwtagtwk", ".kksbsnnnsbkkk", "kbnndzzkndkkk",
            ".kkzzkk",
        ])
    elif layer == 4:  # Metal helmet for non-leather headgear.
        stamp(5, 3, [
            "....kkk", "..knsslk", ".kbsbbssk", ".knbbnbbk", "kdbblslssk",
            ".kndkkk", ".knbk", "..kk",
        ])
    elif layer == 5:  # Breastplate worn over the duster by higher-tier armour.
        stamp(7, 11, [
            ".kkddk", "knsllbk", "kbsbbbk", ".knsbnk", ".kbnsgk", "..kdkk",
        ])


def build_hunter():
    atlas = Image.new("RGBA", (20 * len(OFFSETS), 24 * 7))
    for frame in range(len(OFFSETS)):
        for layer in range(7):
            cell = Image.new("RGBA", (20, 24))
            if layer == 0:
                legs(cell, frame)
            elif layer == 6:  # Independent gaiters wrap the visible shin on every pose.
                _, knee, ankle, _ = STRIDES[frame][1]
                d = ImageDraw.Draw(cell)
                line(d, [knee, ankle], "w", 2)
                line(d, [(knee[0]-1, knee[1]), (knee[0]+1, knee[1])], "s")
                d.point((knee[0]+1, knee[1]+1), fill=PAL["g"])
            else:
                upper(cell, frame, layer)
            atlas.paste(cell, (frame * 20, layer * 24))
    save(atlas, "characters/hunter_layers.png")


def build_held():
    # 20x14 cells. Gear is drawn around the same grip at native (4, 8).
    cells = [
        (2, 2, [  # Copper pick. The haft forms a diagonal with an asymmetric curved head.
            ".....kkkkk", "...kkttaaakk", "..ktaaaaawwakk", ".kakkkgwk..kwwk",
            ".kk..kawk....kwk", "....kawk.......k", "...kawk",
            "..kawk", ".kawk", "kwmk", ".kk",
        ]),
        (0, 5, [  # Steel shortsword. Bright cutting edge against a cool shaded fuller.
            "......gk", "......tk..kkkkkkkkk", ".kk..kwkkssllllllik",
            "kgwawtgassbblllllk", ".kk..ktk.kkkkkkk", "......ak",
        ]),
        (0, 2, [  # Repeater. Stock, brass magazine, pulley bow and a visible quarrel.
            "............kk", "...........klsk", "......kkk..kwk",
            "......kgak.kbk", "......kttkkbdkkkk", "....kkktalssllliigk",
            ".kkkawwwwwnnnabkk", "kwawwwmawkkkkbk", ".kkkakmwk..kbk",
            "....kkwwk..ksk", ".....kkk....kk",
        ]),
        (0, 6, ["ksskk", "sbbbnnkk", "nbdnnbak", ".kkdwwmk", "....kkk"]),  # sleeved forearm
        (0, 7, ["kffk", "mueuk", ".wufk", "..kk"]),  # glove over the grip
    ]
    atlas = Image.new("RGBA", (20 * len(cells), 14))
    for i, (x, y, rows) in enumerate(cells):
        cell = Image.new("RGBA", (20, 14))
        bitmap(cell, x, y, rows)
        atlas.paste(cell, (20 * i, 0))
    save(atlas, "characters/hunter_held.png")


def build_inventory_art():
    # Portrait grips and blades fit the original inventory footprints.
    specs = {
        "pick_copper": ((8, 16), (0, 1), [
            "...kk", "..ktaak", ".ktgwawk", "katkkgak", "kk..kwak", "....kawk",
            "...kawk", "...kwkk", "..kawk", "..kwk", ".kawk", ".kwk", "kwmk", ".kk",
        ]),
        "wpn_shortsword": ((8, 16), (0, 0), [
            ".....kk", "....kik", "....klk", "...kslk", "...klsk", "..kslk",
            "..klbk", ".kslk", ".kslk", "kgalkk", ".ktgak", "..gkwgk",
            ".kwk.kk", ".kak", "kgk", ".k",
        ]),
        "wpn_crossbow": ((16, 8), (0, 0), [
            ".........kk", "........klsk", ".....kgakbk", "..kkktatdsliligk",
            "kawwawwwnbwbdkk", "kwkkkmwkkkkbk", ".k..kwk...ksk", ".....k.....kk",
        ]),
    }
    for item, (size, offset, rows) in specs.items():
        cell = Image.new("RGBA", size)
        bitmap(cell, *offset, rows)
        save(cell, "items/" + item + ".png")
    for item, layer in [("helm_leather", 3), ("arm_hunter_coat", 2)]:
        raw = Image.new("RGBA", (20, 24))
        upper(raw, 0, layer)
        detail = raw.crop(raw.getbbox())
        cell = Image.new("RGBA", (16, 16))
        cell.paste(detail, ((cell.width-detail.width)//2, (cell.height-detail.height)//2))
        save(cell, "items/" + item + ".png")


def wooden_chest(state):
    chest = Image.new("RGBA", (16, 16))
    bitmap(chest, 0, 8, [
        ".kkkkkkkkkkkkkk", "kawndwaaawwndtwk", "ktwbnwwwwwwnbawk", "kawdwmmwwmwdnwk",
        "kwmndawwawwndawk", "kwmzbwmmmmmbnwwk", "kmkdbwwwwwwndkwk", ".kkkzzzzzzzzkkk",
    ])
    if state == 0:
        bitmap(chest, 0, 4, [
            "...kkkkkkkkkk", "..kwstaaatsswk", ".kwlbwawwwnbtak",
            "kwabdwttawbdwwwk", "kwwnbwwawwbnnwwk", "kknzzkkggkkdznkk",
            "..ksk..gak..ksk", ".......kk",
        ])
    else:
        bitmap(chest, 0, 2, [
            "..kkkkkkkkkkkk", ".kwlbaaaatbswak", ".kbndmmmmmmnbwk", ".kwnmwwmmmwndwk",
            ".kmndwwmmmwbdwk", ".kkkkzzzzzzkkkk", "kknzzzzzzzzzznkk",
            "kazzkkkkkkkkzzak", ".kallwwaawwlwak",
        ])
        if state == 1:
            bitmap(chest, 4, 7, ["......ig", ".sa..gtz", "awbbgazz"])
    return chest


def build_timber():
    bay = Image.new("RGBA", (48, 32))
    d = ImageDraw.Draw(bay)
    # Slabs at the sides and sill leave a dark, quiet recess behind the face and latch.
    slabs = [
        ([(5, 4), (16, 3), (19, 6), (13, 8), (5, 8)], "#3d3948", [(6, 5), (14, 4), (17, 5)]),
        ([(4, 9), (13, 8), (15, 10), (11, 12), (4, 13)], "#454151", [(5, 10), (12, 9)]),
        ([(4, 14), (11, 13), (12, 15), (7, 17), (4, 17)], "#393747", [(5, 14), (9, 14)]),
        ([(28, 4), (41, 3), (43, 7), (39, 9), (34, 7)], "#454254", [(32, 5), (38, 4), (41, 5)]),
        ([(38, 10), (44, 8), (44, 14), (39, 15), (36, 13)], "#454556", [(38, 11), (43, 9)]),
        ([(38, 17), (43, 15), (44, 22), (41, 24), (38, 22)], "#383946", [(39, 17), (42, 16)]),
        ([(5, 28), (11, 25), (15, 27), (17, 31), (6, 31)], "#4a4957", [(6, 28), (11, 26), (13, 27)]),
        ([(32, 30), (37, 27), (42, 28), (43, 31), (31, 31)], "#454453", [(34, 29), (38, 28)]),
    ]
    for shape, fill, edge in slabs:
        d.polygon(shape, fill=fill)
        d.line(edge, fill="#585467")
    # A few hand-placed copper faces catch the grazing light along the left wall.
    for x, y in [(7, 12), (9, 11), (8, 14), (10, 12)]:
        bitmap(bay, x, y, ["ta", "mw"])
    # Two uneven posts, a lintel and mortised knee braces. Dark wood lives behind the actors.
    for x, slant in [(2, 1), (43, -1)]:
        d.polygon([(x, 2), (x+4, 2), (x+4+slant, 31), (x+slant, 31)], fill=PAL["k"])
        line(d, [(x+2, 4), (x+2+slant, 30)], "w", 3)
        line(d, [(x+3, 9), (x+3, 17)], "a")
        line(d, [(x+1+slant, 20), (x+1+slant, 28)], "m")
        line(d, [(x+1, 5), (x+(12 if slant == 1 else -9), 1)], "k", 5)
        line(d, [(x+1, 7), (x+(11 if slant == 1 else -8), 2)], "w", 3)
        line(d, [(x+2, 7), (x+(8 if slant == 1 else -6), 3)], "a")
        line(d, [(x+slant, 27), (x+4+slant, 27)], "n", 2)
        d.point((x+2+slant, 27), fill=PAL["s"])
    d.polygon([(0, 0), (17, 1), (31, 0), (47, 1), (47, 5), (28, 4), (13, 5), (0, 4)], fill=PAL["k"])
    line(d, [(1, 1), (16, 2), (31, 1), (46, 2)], "w", 2)
    line(d, [(6, 1), (15, 2)], "a")
    line(d, [(27, 2), (35, 1)], "a")
    for x in (3, 4, 42, 43):
        line(d, [(x, 1), (x, 4)], "d")
        d.point((x, 2), fill=PAL["s"])
    # The hook lines up with the lantern tile placed at local (4, 1).
    line(d, [(36, 3), (36, 8)], "z", 2)
    for y in (4, 6, 8):
        d.point((36, y), fill=PAL["s"])
    save(bay, "furniture/prop_mine_timber_frame.png")

    barrel = Image.new("RGBA", (10, 12))
    bitmap(barrel, 0, 0, [
        "...wk", "..kggkk", ".ksbbslkk", ".kvrpvrrk", "kzmrrvprvk", "kbsnnnssbk",
        "kzvrptrrvk", "kmrpggvrvk", "kbsnnnssbk", ".kwrvrvrk", ".kkzzzzkk",
    ])
    save(barrel, "furniture/prop_barrel.png")


def build():
    build_hunter()
    build_held()
    build_inventory_art()
    build_timber()


if __name__ == "__main__":
    build()
