"""Paint the native-size hunter, held equipment and first mine bay."""
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw
if __package__:
    from .pixel_art import hunter
    from .pixel_art.canvas import Canvas, strip
else:
    from pixel_art import hunter
    from pixel_art.canvas import Canvas, strip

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


def body_layer(frame, layer):
    cell = Canvas(40, 48)
    if layer == 0:
        hunter.legs(cell, STRIDES[frame])
        return cell.im
    if layer == 6:
        hunter.legs(cell, STRIDES[frame], gaiters=True)
        return cell.im
    if layer in (1, SHIRT_UNDER_HELMET):
        hunter.shirt(cell, fitted=layer == SHIRT_UNDER_HELMET, pose=frame)
    elif layer == 2:
        hunter.greatcoat(cell, frame)
    elif layer == 3:
        hunter.hat(cell,frame)
    elif layer == 4:
        cell.poly("#647581",(12,13),(13,7),(17,4),(25,3),(29,6),(31,11),(29,13),(23,13),(18,15),(17,19),(13,19),edge=hunter.INK)
        cell.line("#bbcac5",(14,10),(17,6),(22,5),(25,5))
    elif layer == 5:
        cell.poly("#596976",(12,23),(18,19),(24,22),(29,21),(29,26),(25,32),(20,34),(15,31),edge=hunter.INK)
        cell.line("#b0bbb6",(14,23),(18,21),(24,24),(27,23))
    dx, dy = OFFSETS[frame]
    pose = Image.new("RGBA", cell.im.size)
    pose.paste(cell.im, (2*dx, 2*dy))
    return pose


def build_hunter():
    atlas = Image.new("RGBA", (40*len(OFFSETS), 48*(SHIRT_UNDER_HELMET+1)))
    for layer in range(SHIRT_UNDER_HELMET+1):
        atlas.paste(strip([body_layer(i,layer) for i in range(len(OFFSETS))]),(0,layer*48))
    atlas.save(SPRITES / "characters/hunter_layers.png")
    strip([hunter.rear_arm(i,shift) for i,shift in enumerate(OFFSETS)]).save(SPRITES / "characters/hunter_rear_arm.png")


def build_held():
    if __package__:
        from .pixel_art.held_illustrations import frame
    else:
        from pixel_art.held_illustrations import frame
    cells = []
    for item, kind in (("pick_copper", "pick"), ("wpn_shortsword", "sword"), ("wpn_crossbow", "crossbow")):
        weapon = frame(item, kind, tip=(18,7), size=(20,14), grip=(4,8))
        cells.append(weapon.resize((40,28), Image.Resampling.NEAREST))
    cells.extend((hunter.near_sleeve(), hunter.hand()))
    strip(cells).save(SPRITES / "characters/hunter_held.png")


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
