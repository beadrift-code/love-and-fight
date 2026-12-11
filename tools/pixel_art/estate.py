"""Build the estate scenery and its animated work crews."""
from pathlib import Path
from PIL import Image
from .canvas import (
    Canvas, SPRITES, INK, MID, IRON, SILVER, PARCH, GOLD, BRASS, OAK, WALNUT, WINE,
    ROSE, ICE, flame, save, strip,
)

from .street_people import register_poses, trade_poses

MASTERS = Path(__file__).parent / "masters"
STONE = "#706670"
DARK_STONE = "#504954"
MOSS = "#747658"
ARCHITECTURE = (
    ((3, 12, 502, 423), (230, 188)),
    ((508, 15, 1023, 424), (232, 176)),
    ((1032, 10, 1534, 423), (226, 184)),
    ((22, 429, 288, 991), (120, 256)),
    ((292, 525, 992, 991), (306, 180)),
    ((993, 425, 1530, 991), (264, 250)),
)


def finish_sprite(part, colors):
    alpha = part.getchannel("A").point(lambda a: 255 if a >= 115 else 0)
    result = part.convert("RGB").quantize(colors=colors, method=Image.Quantize.MEDIANCUT,
                                          dither=Image.Dither.NONE).convert("RGBA")
    result.putalpha(alpha)
    return result


def cutout(source, bounds, max_size, colors):
    part = source.crop(bounds)
    silhouette = part.getchannel("A").point(lambda a: 255 if a >= 116 else 0)
    part = part.crop(silhouette.getbbox())
    part.thumbnail(max_size, Image.Resampling.LANCZOS)
    return finish_sprite(part, colors)


def storey_front(source, bounds, width, courses):
    """Align the masonry sills in each painted elevation with its walkable floors."""
    left, _, right, _ = bounds
    front = Image.new("RGBA", (width, sum(height for _, _, height in courses)))
    y = 0
    for top, bottom, height in courses:
        band = source.crop((left, top, right, bottom))
        front.paste(band.resize((width, height), Image.Resampling.LANCZOS), (0, y))
        y += height
    return finish_sprite(front, 144)

def sprite_sheet(master, entries, cell_size, columns, destination, replacements=None):
    source = Image.open(MASTERS / master).convert("RGBA")
    width, height = cell_size
    rows = (len(entries) + columns - 1) // columns
    sheet = Image.new("RGBA", (columns * width, rows * height))
    for i, (bounds, fit) in enumerate(entries):
        if replacements and i in replacements:
            part = replacements[i]
        else:
            part = cutout(source, bounds, fit, 112)
        x = (i % columns) * width + (width - part.width) // 2
        y = (i // columns + 1) * height - part.height
        sheet.paste(part, (x, y))
    sheet.save(SPRITES / destination)


def room_walls():
    source = Image.open(MASTERS / "estate_rooms.png").convert("RGB")
    names = ("manor_stone", "gothic_crimson", "spider_silk",
             "glow_alchemy", "lava_hearth", "astral_mystic")
    for i, name in enumerate(names):
        column, row = i % 2, i // 2
        left, right = (0, 949) if column == 0 else (949, source.width)
        top, bottom = (0, 276, 554)[row], (276, 554, source.height)[row]
        wall = source.crop((left, top, right, bottom)).resize((256, 112), Image.Resampling.LANCZOS)
        wall = wall.quantize(colors=112, dither=Image.Dither.NONE).convert("RGB")
        wall.save(SPRITES / f"furniture/room_{name}.png")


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


def build_workers():
    porter, hauler = trade_poses()[3:]
    atlas = Image.new("RGBA", (400, 108))
    atlas.paste(strip(register_poses(hauler, 48, (100, 54), head_anchor=27)), (0, 0))
    atlas.paste(strip(register_poses(porter, 48, (100, 54))), (0, 54))
    atlas.save(SPRITES / "characters/estate_workers.png")


def smoke(frame):
    canvas = Canvas(26, 34)
    for i in range(4):
        age = (i + frame / 6) % 4
        x = round(5 + 1.5 * age + 0.65 * age ** 2)
        y = round(31 - age * 7)
        radius = round(1 + age)
        canvas.oval((112, 101, 111, round(137 - age * 27)), (x - radius, y - radius, x + radius + 1, y + radius))
    return canvas.im


def build_lords_house():
    source = Image.open(MASTERS / "estate_lords_house.png").convert("RGBA")
    cutout(source, (0,0,*source.size), (608,255), 144).save(SPRITES / "furniture/estate_lords_house.png")


def build_shopfronts():
    source = Image.open(MASTERS / "estate_shopfronts.png").convert("RGBA")
    hall = storey_front(source, (62, 31, 646, 608), 264,
                        ((31, 329, 128), (329, 467, 64), (467, 608, 64)))
    hall.save(SPRITES / "furniture/estate_guildhall.png")
    joinery = storey_front(source, (800, 134, 1316, 608), 232,
                           ((134, 472, 148), (472, 608, 64)))
    smith_master = Image.open(MASTERS / "estate_smithy_gable.png").convert("RGBA")
    smithy = cutout(smith_master, (0, 0, *smith_master.size), (230, 179), 144)
    alchemy = cutout(source, (754, 650, 1372, 1102), (226, 174), 144)
    sprite_sheet("estate_architecture.png", ARCHITECTURE, (320, 340), 3,
                 "furniture/estate_buildings.png", {0: smithy, 1: joinery, 2: alchemy})


def build_scenery():
    build_lords_house()
    build_shopfronts()
    sprite_sheet("estate_gate.png", (
        ((25, 0, 1120, 710), (180, 152)), ((1136, 0, 1423, 710), (38, 94)),
        ((1425, 0, 2172, 710), (132, 76)),
    ), (180, 152), 3, "furniture/estate_gate.png")
    sprite_sheet("estate_roofs.png", (
        ((0, 0, 2172, 399), (300, 102)), ((0, 399, 2172, 724), (300, 102))
    ), (300, 102), 2, "furniture/estate_roofs.png")
    sprite_sheet("estate_props.png", (
        ((7, 4, 423, 479), (84, 74)), ((440, 16, 1090, 478), (140, 90)),
        ((1092, 9, 1536, 477), (68, 70)), ((0, 579, 533, 1013), (86, 54)),
        ((585, 479, 909, 1013), (54, 78)), ((969, 566, 1532, 1013), (94, 70)),
    ), (144, 96), 3, "furniture/estate_fittings.png")
    room_walls()
    skyline = Image.open(MASTERS / "estate_skyline.png").convert("RGBA")
    strip_art = cutout(skyline, (0, 0, *skyline.size), (1536, 470), 80)
    strip_art.save(SPRITES / "backgrounds/estate_skyline.png")


def build():
    build_scenery()
    save(boundary(), "furniture/estate_boundary.png")
    save(banners(), "furniture/estate_livery.png")
    build_workers()
    save(strip([smoke(frame) for frame in range(6)]), "furniture/estate_chimney.png")
