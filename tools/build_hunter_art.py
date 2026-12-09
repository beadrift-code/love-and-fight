"""Paint the hunter, held equipment and first mine bay on the world's two-pixel grid."""
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw
if __package__:
    from .pixel_art.people import base as person_base
else:
    from pixel_art.people import base as person_base

SPRITES = Path(__file__).resolve().parents[1] / "assets/sprites"
PAL = {
    "k": "#211d2a", "z": "#322b39", "d": "#373946", "n": "#424754",
    "b": "#566575", "s": "#738998", "l": "#a2b1aa", "i": "#d1d1b1",
    "v": "#513444", "r": "#854652", "p": "#bb6970", "m": "#533b3b",
    "w": "#805744", "a": "#ae7952", "t": "#d39a65", "g": "#efc780",
    "h": "#543b35", "f": "#ac7757", "u": "#d9a47a", "e": "#f3c899",
    "E": "#f5d8b4", "A": "#7c5145", "S": "#bf8b73", "H": "#413642",
    "R": "#ab6263", "C": "#556777", "B": "#91a49e", "L": "#e1bd85",
    "o": "#422937", "j": "#69414b", "c": "#a36d56", "q": "#e8cea9",
    "D": "#354f60", "T": "#598d9d", "I": "#9ad6d3", "V": "#92505c",
    "F": "#bc6c71", "N": "#342938", "U": "#edbe90",
}
INK = {key: ImageColor.getcolor(value, "RGBA") for key, value in PAL.items()}
HUNTER = person_base("hunter")
SHIRT_UNDER_HELMET = 7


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
    (((9,16),(6,19),(5,22),(8,23)), ((11,16),(13,19),(14,22),(16,23))),
    # Upward cut: one knee leads the weapon, the trailing boot drops below the coat.
    (((9,15),(7,19),(5,22),(7,23)), ((11,15),(15,15),(13,18),(16,18))),
    # Flying lunge: both heels trail the hips, leaving the space below the point clear.
    (((10,16),(6,17),(2,15),(2,17)), ((12,16),(12,19),(7,21),(8,23))),
    # Suspended: one long leg hangs below the harness, the other braces against the wall.
    (((9,15),(8,18),(8,22),(10,23)), ((11,15),(16,16),(16,19),(18,18))),
    # Plunge: the feet trail high behind the centre of mass.
    (((9,16),(6,17),(3,13),(2,15)), ((11,16),(13,19),(9,19),(8,17))),
    # Airborne marksman: bent far leg and extended forward boot balance the stock.
    (((9,16),(6,18),(3,17),(3,19)), ((11,16),(14,19),(16,22),(18,22))),
    # Kick: the extended boot, rather than the equipped axe, leads the strike.
    (((8,17),(7,20),(7,22),(9,23)), ((10,17),(14,16),(17,14),(18,14))),
    # Loaded rear leg, front toe light. Drive transfers weight onto a bent front knee.
    (((7,17),(4,20),(4,22),(7,23)), ((9,17),(13,19),(15,21),(17,21))),
    (((10,17),(6,19),(2,21),(4,22)), ((12,17),(17,18),(15,22),(18,23))),
    # As the blade passes, the back heel peels up and the coat swings past the hip.
    (((10,16),(6,18),(5,20),(3,20)), ((12,16),(15,19),(14,22),(17,23))),
    # Heavy overhead load, both soles planted. The marksman's rear boot braces the stock.
    (((8,16),(5,20),(4,22),(7,23)), ((10,16),(13,19),(14,22),(17,23))),
    (((8,17),(6,20),(4,22),(7,23)), ((10,17),(14,18),(15,22),(18,23))),
    # Low knife entry and a pivot on the lead heel for reverse cuts.
    (((10,19),(6,21),(2,21),(3,22)), ((12,19),(16,18),(15,22),(18,23))),
    (((9,16),(12,18),(14,20),(12,21)), ((11,16),(8,19),(8,22),(11,23))),
    # Finisher: lift the lead foot, plant beyond the hips, then sink the hammer into the floor.
    (((7,17),(4,20),(4,22),(7,23)), ((9,17),(14,15),(13,18),(15,19))),
    (((10,16),(7,17),(2,20),(2,22)), ((13,16),(17,18),(16,22),(19,23))),
    (((9,19),(5,21),(3,22),(6,23)), ((12,19),(16,19),(15,22),(18,23))),
]
# Same order as CharacterRig.Pose. All worn atlases inherit these registration points.
OFFSETS = [(0, 0), (0, 1), (1, 0), (0, 1), (1, 0), (0, 1), (0, -1), (0, 0),
           (0, 1), (1, 4), (-1, 1), (0, -1), (1, 0), (0, -1), (0, 0), (-1, 0), (-1, 1),
           (-2, 2), (2, 1), (1, 0), (-1, 0), (-1, 1), (2, 3), (0, 0), (-2,1), (2,0), (1,3)]


def legs(image, frame):
    draw = ImageDraw.Draw(image)
    for far, (hip, knee, ankle, toe) in enumerate(STRIDES[frame]):
        line(draw, (hip, knee, ankle), "k", 4)
        line(draw, (hip, knee), "n" if not far else "C", 3 if far else 2)
        line(draw, (knee, ankle), "z" if not far else "m", 2)
        line(draw, [(ankle[0] - 1, ankle[1]), (toe[0], toe[1])], "k", 3)
        line(draw, [(ankle[0], ankle[1]), (toe[0] - 1, toe[1] - 1)], "m" if not far else "w", 2)
        if far:
            line(draw, [(knee[0]-1, knee[1]-1),knee], "B")
            draw.point((ankle[0],ankle[1]-1),fill=PAL["t"])
            draw.point((toe[0]-1,toe[1]-1),fill=PAL["c"])


def upper(image, frame, layer):
    dx, dy = OFFSETS[frame]

    def stamp(x, y, rows):
        bitmap(image, x + dx, y + dy, rows)

    if layer in (1, SHIRT_UNDER_HELMET):
        stamp(6, 9, [
            "...kDDDk", "..kTTIITk", ".kTTTIIIk", "kDbTTTTDk", "kDbDDDbbk",
            ".kbbCCbk", ".kbCCbbk", ".kmmwmwk", ".kkddnkk",
        ])
        if layer == SHIRT_UNDER_HELMET:
            return  # The equipped helmet supplies its own opening and fitted face.
        # Hair behind the brim also supplies a complete silhouette with the hat unequipped.
        stamp(5, 1, [
            "....NNNNNN", "..NNaaccwwN", ".NwaccwwwawN", "NwwaawwwaaaaN",
            "NwwwwwNNaaN", "NwwwwN", ".NwwNN", ".NwwN", "..NN",
        ])
        image.alpha_composite(HUNTER.crop((9, 4, 21, 11)), (7+dx, 4+dy))
    elif layer == 2:
        trail = 2 if frame in (2, 4, 6, 7, 11, 12, 14, 15, 18, 19, 22, 23, 25, 26) else 0
        d = ImageDraw.Draw(image)
        d.polygon([(7+dx,10+dy),(11+dx,12+dy),(9+dx,17+dy),(7+dx,20+dy),
                   (6+dx,18+dy),(2+dx-trail,20+dy),(4+dx-trail,15+dy)],fill=PAL["o"])
        line(d, [(7+dx,12+dy),(5+dx-trail,16+dy),(3+dx-trail,18+dy)], "V",2)
        if frame in (18, 19, 25, 26):
            tip_y = 12 if frame in (18,25) else 15
            d.polygon([(8,12),(7,18),(1,tip_y+3),(0,tip_y),(4,tip_y+1)], fill=PAL["o"])
            line(d, [(1,tip_y+1),(4,tip_y+3),(7,16)], "j")
        stamp(5, 9, [
            "....oDDDDo", "...oTTIIITk", "..oVVTTIITo", ".oFVVVTTDVo",
            "oVVVVVVDVVo", "ojVVVVDoVVo", ".jVjjjoFVVo", ".jVVoojFFVo",
            ".jVjjo.VVVo", "ojVjo..jVVo", "ojjo....jjo",
        ])
    elif layer == 3:
        # The brim and feather are an independent equipment part. Leave an entire row above the eyes.
        image.alpha_composite(HUNTER.crop((2, 0, 22, 4)), (dx, dy))
        image.alpha_composite(HUNTER.crop((3, 4, 10, 5)), (1+dx, 4+dy))
        image.alpha_composite(HUNTER.crop((4, 5, 9, 6)), (2+dx, 5+dy))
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
    atlas = Image.new("RGBA", (20 * len(OFFSETS), 24 * (SHIRT_UNDER_HELMET + 1)))
    for frame in range(len(OFFSETS)):
        for layer in range(SHIRT_UNDER_HELMET + 1):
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
    rear = Image.new("RGBA", (20*len(OFFSETS), 24))
    for frame,(dx,dy) in enumerate(OFFSETS):
        cell=Image.new("RGBA",(20,24)); d=ImageDraw.Draw(cell)
        elbow, hand = {
            11: ((7,14),(10,10)), 12: ((5,12),(2,10)), 13: ((6,9),(7,6)),
            14: ((6,10),(7,7)), 15: ((10,14),(15,13)), 16: ((5,12),(3,10)),
            17: ((5,13),(6,10)), 18: ((4,12),(1,9)), 19: ((6,14),(10,15)),
            20: ((5,9),(8,5)), 21: ((11,14),(16,11)),
            22: ((4,11),(1,8)), 23: ((12,12),(15,9)),
            24: ((4,12),(4,7)), 25: ((4,11),(0,8)), 26: ((12,13),(15,15)),
        }.get(frame, ((7,14), (6,16) if frame in (2,6,10) else (13,15)))
        elbow=(elbow[0]+dx,elbow[1]+dy)
        hand=(hand[0]+dx,hand[1]+dy)
        line(d, [(9+dx,11+dy),elbow,hand],"k",3)
        line(d, [(9+dx,11+dy),elbow,hand],"C",2)
        d.point((elbow[0],elbow[1]-1),fill=PAL["B"])
        d.point(hand,fill=PAL["S"]);d.point((hand[0]+1,hand[1]),fill=PAL["u"])
        rear.paste(cell,(frame*20,0))
    save(rear, "characters/hunter_rear_arm.png")


def build_held():
    if __package__:
        from .pixel_art.held_illustrations import frame
    else:
        from pixel_art.held_illustrations import frame
    # The starting gear shares a 20×14 frame, with the wrist at (4, 8).
    atlas = Image.new("RGBA", (100, 14))
    for i, (item, kind) in enumerate([("pick_copper", "pick"), ("wpn_shortsword", "sword"), ("wpn_crossbow", "crossbow")]):
        held = frame(item, kind, tip=(18, 7), size=(20, 14), grip=(4, 8))
        atlas.paste(held, (20 * i, 0))
    bitmap(atlas, 60, 6, [".kDDNk", "kbbDDNk", "kbbDDNNmk", ".kDDNwwak", "...NNmmk"])
    bitmap(atlas, 80, 7, [".muk", "mUeUk", ".fUUk", "..mk"])
    save(atlas, "characters/hunter_held.png")


def build_inventory_art():
    if __package__:
        from .pixel_art import inventory_art
    else:
        from pixel_art import inventory_art
    inventory_art.build({"pick_copper", "wpn_shortsword", "wpn_crossbow", "helm_leather", "arm_hunter_coat"})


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
