"""Build the estate's scenery at the same two-to-one pixel scale as the hunter."""
from pathlib import Path
from PIL import Image
from .canvas import (
    Canvas, INK, MID, IRON, SILVER, PARCH, GOLD, BRASS, OAK, WALNUT, WINE,
    ROSE, ICE, flame, save, strip,
)

MASTERS = Path(__file__).parent / "masters"
STONE = "#706670"
DARK_STONE = "#504954"
MOSS = "#747658"
ARCHITECTURE = (
    ((3, 12, 502, 423), (115, 94)),
    ((508, 15, 1023, 424), (116, 88)),
    ((1032, 10, 1534, 423), (113, 92)),
    ((22, 429, 288, 991), (60, 128)),
    ((292, 525, 992, 991), (153, 90)),
    ((993, 425, 1530, 991), (132, 125)),
)


def cutout(source, bounds, max_size, colors):
    part = source.crop(bounds)
    solid = part.getchannel("A").point(lambda a: 255 if a >= 116 else 0)
    part.putalpha(solid)
    part = part.crop(solid.getbbox())
    part.thumbnail(max_size, Image.Resampling.BOX)
    alpha = part.getchannel("A").point(lambda a: 255 if a >= 110 else 0)
    result = part.convert("RGB").quantize(colors=colors, method=Image.Quantize.MEDIANCUT,
                                          dither=Image.Dither.NONE).convert("RGBA")
    result.putalpha(alpha)
    return result


def sprite_sheet(master, entries, cell_size, columns, destination, colors=52):
    source = Image.open(MASTERS / master).convert("RGBA")
    width, height = cell_size
    rows = (len(entries) + columns - 1) // columns
    sheet = Canvas(columns * width, rows * height)
    for i, (bounds, fit) in enumerate(entries):
        part = cutout(source, bounds, fit, colors)
        x = (i % columns) * width + (width - part.width) // 2
        y = (i // columns + 1) * height - part.height
        sheet.paste(part, (x, y))
    save(sheet.im, destination)


def room_walls():
    source = Image.open(MASTERS / "estate_rooms.png").convert("RGB")
    names = ("manor_stone", "gothic_crimson", "spider_silk",
             "glow_alchemy", "lava_hearth", "astral_mystic")
    for i, name in enumerate(names):
        column, row = i % 2, i // 2
        left, right = (0, 949) if column == 0 else (949, source.width)
        top, bottom = (0, 276, 554)[row], (276, 554, source.height)[row]
        wall = source.crop((left, top, right, bottom)).resize((128, 56), Image.Resampling.BOX)
        wall = wall.quantize(colors=64, dither=Image.Dither.NONE).convert("RGB")
        save(wall, f"furniture/room_{name}.png")


def boundary():
    canvas = Canvas(40, 18)
    canvas.box(DARK_STONE, (0, 12, 39, 17))
    canvas.line(STONE, (0, 12), (39, 12))
    canvas.line(INK, (0, 17), (39, 17))
    for x in (3, 12, 21, 30, 39):
        canvas.line(MID, (x, 14), (x, 16))
    for x in range(2, 40, 5):
        canvas.line('#545260', (x, 4), (x, 11))
        canvas.dot('#867a79', (x, 3))
    canvas.line('#544a55', (0, 7), (39, 7))
    canvas.line('#71636b', (0, 8), (39, 8))
    canvas.box(STONE, (0, 7, 3, 16), DARK_STONE)
    canvas.box('#8d807b', (0, 6, 4, 7))
    canvas.dot(MOSS, (2, 12), (13, 13), (28, 12))
    return canvas.im


def banners():
    frames = []
    for (mark, tone) in enumerate((WINE, '#873f59', '#686079', '#437a74', '#a45543', '#586985')):
        canvas = Canvas(12, 23)
        canvas.line(WALNUT, (0, 1), (11, 1), width=2)
        canvas.dot(BRASS, (0, 0), (11, 0))
        canvas.poly(tone, (2, 2), (9, 2), (9, 20), (6, 17), (2, 22), edge=INK)
        canvas.line(BRASS, (3, 3), (3, 18))
        canvas.line(BRASS, (8, 3), (8, 17))
        if mark in (0, 1):
            canvas.oval(GOLD, (4, 6, 8, 11))
            canvas.oval(tone, (6, 5, 9, 9))
            if mark == 1:
                canvas.dot(ROSE, (6, 13), (7, 12))
        elif mark == 2:
            canvas.line(PARCH, (3, 7), (7, 13), (8, 7), (4, 11), (7, 11))
        elif mark == 3:
            canvas.poly(ICE, (6, 6), (8, 10), (7, 12), (5, 12), (4, 10))
        elif mark == 4:
            flame(canvas, 6, 12, GOLD, PARCH)
        else:
            canvas.line(PARCH, (6, 6), (6, 13))
            canvas.line(PARCH, (4, 9), (8, 9))
            canvas.dot(GOLD, (7, 7))
        frames.append(canvas.im)
    return strip(frames)


def shift_worker(frame, porter=False):
    canvas = Canvas(50, 27)
    step = (0, 1, 0, -1)[frame]
    bob = frame % 2
    if not porter:
        canvas.line(IRON, (18, 14), (27, 18))
        canvas.poly(IRON, (23, 14), (47, 14), (44, 21), (28, 21), edge=INK)
        canvas.line(BRASS, (25, 15), (46, 15))
        canvas.line(MID, (29, 19), (43, 19))
        canvas.dot(SILVER, (29, 16), (41, 16))
        for x in (29, 42):
            canvas.oval(INK, (x - 3, 20, x + 3, 26))
            canvas.oval(IRON, (x - 2, 21, x + 2, 25))
            canvas.dot(WALNUT, (x, 23))
            canvas.dot(SILVER, (x + step, 22))
        for (x, dy) in ((27, 0), (32, -2), (37, -1), (42, 0)):
            canvas.poly(DARK_STONE, (x - 3, 14), (x - 2, 11 + dy), (x, 10 + dy), (x + 3, 12 + dy), (x + 4, 14), edge=INK)
            canvas.line(STONE, (x - 2, 12 + dy), (x, 11 + dy))
    x = 25 if porter else 11
    for (knee, foot) in ((x - 2, x - 4 + step * 3), (x + 2, x + 3 - step * 3)):
        canvas.line(INK, (knee, 17 + bob), (knee + 1, 21), (foot, 24), width=3)
        canvas.line(OAK, (foot - 1, 25), (foot + 2, 25), width=2)
    canvas.poly('#526365' if porter else '#6b5a4e', (x - 3, 10 + bob), (x + 2, 9 + bob), (x + 4, 14 + bob), (x + 2, 19 + bob), (x - 4, 18 + bob), edge=INK)
    canvas.poly('#b28671',(x-2,5+bob),(x+2,4+bob),(x+3,7+bob),(x+5,8+bob),
                (x+3,9+bob),(x+1,11+bob),(x-2,9+bob),edge='#644854')
    canvas.line('#d9a680',(x+1,7+bob),(x+2,7+bob))
    canvas.dot('#40353d',(x+3,7+bob));canvas.dot('#f1c9a0',(x+4,8+bob))
    canvas.poly('#8a755b' if not porter else '#746674', (x - 3, 6 + bob), (x - 2, 3 + bob), (x + 1, 2 + bob), (x + 3, 4 + bob), (x + 5, 6 + bob), edge=INK)
    canvas.line('#bba083',(x-2,5+bob),(x-1,4+bob),(x+1,3+bob))
    canvas.line('#503e41',(x-2,6+bob),(x+3,6+bob));canvas.dot(GOLD,(x+3,5+bob))
    canvas.line(BRASS, (x - 2, 16 + bob), (x + 2, 16 + bob))
    canvas.line('#938272' if not porter else '#8ca5a2',(x-2,11+bob),(x,10+bob),(x+2,12+bob))
    canvas.line('#473e48',(x,12+bob),(x-2,17+bob));canvas.dot('#d9b47f',(x,13+bob))
    canvas.dot('#bd9369',(x+1,21),(x+2,22))
    if porter:
        canvas.poly('#ab8965', (x - 7, 4 + bob), (x - 4, 1 + bob), (x + 1, 2 + bob), (x + 4, 6 + bob), (x + 2, 11 + bob), (x - 7, 10 + bob), edge=INK)
        canvas.line('#d3ad80', (x - 6, 5 + bob), (x - 3, 3 + bob))
        canvas.line(OAK, (x - 6, 9 + bob), (x + 1, 9 + bob))
        canvas.line('#b58a70', (x + 2, 12 + bob), (x + 5, 10 + bob), (x + 2, 7 + bob), width=2)
        canvas.line('#77624f',(x-4,4+bob),(x-3,8+bob));canvas.dot('#e1c59a',(x-4,5+bob),(x+3,8+bob))
    else:
        canvas.line('#bb9177', (x + 2, 12 + bob), (16, 15), (19, 14), width=2)
    return canvas.im


def smoke(frame):
    canvas = Canvas(26, 34)
    for i in range(4):
        age = (i + frame / 6) % 4
        x = round(5 + 1.5 * age + 0.65 * age ** 2)
        y = round(31 - age * 7)
        radius = round(1 + age)
        canvas.oval((112, 101, 111, round(137 - age * 27)), (x - radius, y - radius, x + radius + 1, y + radius))
    return canvas.im


def build():
    sprite_sheet("estate_architecture.png", ARCHITECTURE, (160, 170), 3,
                 "furniture/estate_buildings.png")
    sprite_sheet("estate_gate.png", (
        ((25, 0, 1120, 710), (90, 76)), ((1136, 0, 1423, 710), (19, 47)),
        ((1425, 0, 2172, 710), (66, 38)),
    ), (90, 76), 3, "furniture/estate_gate.png")
    sprite_sheet("estate_roofs.png", (
        ((0, 0, 2172, 399), (150, 51)), ((0, 399, 2172, 724), (150, 51))
    ), (150, 51), 2, "furniture/estate_roofs.png")
    sprite_sheet("estate_props.png", (
        ((7, 4, 423, 479), (42, 37)), ((440, 16, 1090, 478), (70, 45)),
        ((1092, 9, 1536, 477), (34, 35)), ((0, 579, 533, 1013), (43, 27)),
        ((585, 479, 909, 1013), (27, 39)), ((969, 566, 1532, 1013), (47, 35)),
    ), (72, 48), 3, "furniture/estate_fittings.png")
    room_walls()
    skyline = Image.open(MASTERS / "estate_skyline.png").convert("RGBA")
    strip_art = cutout(skyline, (0, 0, *skyline.size), (768, 235), 40)
    save(strip_art, "backgrounds/estate_skyline.png")
    save(boundary(), "furniture/estate_boundary.png")
    save(banners(), "furniture/estate_livery.png")
    workers = Canvas(4 * 50, 2 * 27)
    for row in range(2):
        frames = [shift_worker(frame, porter=(row == 1)) for frame in range(4)]
        workers.paste(strip(frames), (0, row * 27))
    save(workers.im, "characters/estate_workers.png")
    save(strip([smoke(frame) for frame in range(6)]), "furniture/estate_chimney.png")
