"""Register transparent manor art to a shared 50 × 54 foot-anchored frame."""
from functools import lru_cache

from PIL import Image
from .canvas import SPRITES
from .estate import MASTERS, finish_sprite


def cut(sheet, bounds):
    image = sheet.crop(bounds)
    alpha = image.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
    return image.crop(alpha.getbbox())


PEOPLE = {
    "manor_people": ((0, 278, 526, 779, 1017, 1271, 1536), (50, 49, 50, 46, 50, 50)),
    "manor_walk": ((0, 300, 610, 919, 1247), (50, 50, 49, 49)),
    "manor_resident_walk": ((0, 308, 586, 875, 1199), (50, 46, 50, 50)),
    "manor_axial": ((0, 262, 514, 775, 1021, 1282, 1536), (50, 49, 50, 46, 50, 50)),
    "manor_side_seats": ((0, 252, 508, 769, 1025, 1280, 1536), (50, 49, 50, 46, 50, 50)),
}


@lru_cache(maxsize=None)
def person_frames(name):
    rows, heights = PEOPLE[name]
    with Image.open(MASTERS / f"{name}.png") as master:
        source = master.convert("RGBA")
    result = []
    for row, height in enumerate(heights):
        frames = [cut(source, (col*source.width//4, rows[row],
                               (col+1)*source.width//4, rows[row+1])) for col in range(4)]
        scale = min(height / frames[0].height, 48 / max(i.width for i in frames))
        cells = []
        for art in frames:
            size = (round(art.width*scale), min(53, round(art.height*scale)))
            frame = finish_sprite(art.resize(size, Image.Resampling.LANCZOS), 100)
            cell = Image.new("RGBA", (50, 54))
            cell.paste(frame, ((50-frame.width)//2, 54-frame.height))
            cells.append(cell)
        result.append(cells)
    return result


def people(name):
    frames = person_frames(name)
    sheet = Image.new("RGBA", (200, 54 * len(frames)))
    for row, cells in enumerate(frames):
        for col, cell in enumerate(cells):
            sheet.paste(cell, (col*50, row*54))
    sheet.save(SPRITES / "characters" / f"{name}.png")


def build_directions():
    for name in ("manor_axial", "manor_side_seats"):
        people(name)


def build():
    for name in PEOPLE:
        people(name)
    from . import manor_models
    manor_models.build()
