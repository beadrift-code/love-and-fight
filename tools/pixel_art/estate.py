"""Build the estate scenery and its animated work crews."""
from pathlib import Path
from PIL import Image
from .canvas import (
    Canvas, SPRITES, INK, MID, IRON, SILVER, PARCH, GOLD, BRASS, OAK, WALNUT, WINE,
    ROSE, ICE, flame, save, strip,
)

from .people import boots, worker_face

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


def storey_front(master, left, right, width, courses):
    """Register the painted sills to the walkable floors, measured from the ground."""
    source = Image.open(MASTERS / master).convert("RGBA")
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
    native = canvas.im.resize((100,54),Image.Resampling.NEAREST)
    worker = Canvas(48,48)
    boots(worker,"smith",step*2)
    body = Canvas(48,48)
    cloth = "#547e7d" if porter else "#60768a"
    body.poly("#414752",(16,21),(22,17),(27,18),(31,20),(32,25),(29,29),
              (29,35),(25,37),(21,35),(15,37),(14,32),(16,27),(13,24),edge=INK)
    body.poly(cloth,(16,21),(21,19),(26,21),(28,25),(25,31),(19,34),(16,32),(18,27))
    body.line("#a4b4ac",(17,22),(21,20),(24,22))
    body.line("#463b41",(15,32),(21,33),(28,30),width=2)
    body.box(BRASS,(22,31,24,33))
    worker_face(body,"furniture" if porter else "smith")
    if not porter:
        body.poly("#73625c",(20,14),(23,15),(25,17),(29,16),(32,16),(31,20),
                  (28,22),(24,21),(22,19),(20,19))
        body.line("#ad9280",(24,18),(27,20),(29,19))
    body.poly("#625667" if porter else "#876749",(14,10),(15,6),(19,3),(24,3),
              (28,5),(30,8),(35,8),(36,9),(32,11),(27,10),(22,10),(17,12),(14,12),edge=INK)
    body.line("#b19aab" if porter else "#c2a072",(16,8),(19,5),(24,4),(26,5))
    body.line("#96867a",(24,9),(29,9),(32,9))
    if porter:
        body.poly("#947452",(3,21),(4,12),(8,7),(14,5),(18,7),(19,11),
                  (17,20),(13,25),(5,24),edge=INK)
        body.poly("#b99469",(5,18),(6,13),(10,9),(14,8),(16,9),(13,12),(11,20),(7,22))
        body.line("#745544",(12,8),(12,13),(9,22))
        body.line("#d0b08a",(6,14),(8,11),(10,10))
        arm=[(27,22),(23,28),(16,18)]
    else:
        arm=[(28,22),(30,28),(38,24-bob)]
    body.line(INK,*arm,width=5)
    body.line(cloth,*arm[:2],width=4)
    body.line("#bc8d70",*arm[1:],width=3)
    body.line("#e5bb91",(arm[1][0],arm[1][1]-1),(arm[2][0],arm[2][1]-1))
    worker.paste(body.im,(0,bob))
    native.alpha_composite(worker.im,(27 if porter else -1,4))
    return native


def build_workers():
    sheet=Canvas(400,108)
    for row in range(2):
        frames=[shift_worker(frame,porter=row==1) for frame in range(4)]
        sheet.paste(strip(frames),(0,row*54))
    sheet.im.save(SPRITES / "characters/estate_workers.png")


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


def build_scenery():
    build_lords_house()
    hall = storey_front("estate_guildhall.png", 14, 1238, 264,
                        ((0, 576, 128), (576, 854, 64), (854, 1230, 64)))
    hall.save(SPRITES / "furniture/estate_guildhall.png")
    joinery = storey_front("estate_joinery.png", 39, 1291, 232,
                           ((5, 802, 148), (802, 1149, 64)))
    sprite_sheet("estate_architecture.png", ARCHITECTURE, (320, 340), 3,
                 "furniture/estate_buildings.png", {1: joinery})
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
