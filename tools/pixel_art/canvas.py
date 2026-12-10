"""Small integer-pixel drawing surface shared by the town, equipment and bestiary masters."""
from functools import lru_cache
from pathlib import Path
from shutil import copyfile
from PIL import Image, ImageDraw

SPRITES = Path(__file__).resolve().parents[2] / "assets" / "sprites"
INK = "#241e30"
MID = "#494454"
IRON = "#656a79"
SILVER = "#a1a8a8"
PARCH = "#e7d3aa"
GOLD = "#eac181"
BRASS = "#b38859"
OAK = "#886044"
WALNUT = "#533c3d"
WINE = "#834353"
ROSE = "#bf6972"
ICE = "#95ced2"


class Canvas:
    def __init__(self, width, height, color=(0, 0, 0, 0)):
        self.im = Image.new("RGBA", (width, height), color)
        self.d = ImageDraw.Draw(self.im)
        self.w, self.h = width, height

    def poly(self, color, *xy, edge=None):
        self.d.polygon(xy, fill=color, outline=edge)

    def line(self, color, *xy, width=1):
        self.d.line(xy, fill=color, width=width)

    def box(self, color, bounds, edge=None):
        self.d.rectangle(bounds, fill=color, outline=edge)

    def oval(self, color, bounds, edge=None):
        self.d.ellipse(bounds, fill=color, outline=edge)

    def dot(self, color, *points):
        self.d.point(points, fill=color)

    def paste(self, image, pos):
        self.im.alpha_composite(image, pos)


def save(im, relative):
    path = SPRITES / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.parent == SPRITES / "items/inspection":
        master = Path(__file__).with_name("masters") / "inspection" / path.name
        if master.is_file():
            copyfile(master, path)
            return
    im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST).save(path)


def strip(frames):
    width, height = frames[0].size
    image = Image.new("RGBA", (width * len(frames), height))
    for i, frame in enumerate(frames):
        image.paste(frame, (i * width, 0))
    return image


@lru_cache(maxsize=None)
def character_cells(filename, width):
    """Read a strip of registered, native-size frames from an editable pixel master."""
    with Image.open(Path(__file__).with_name("masters") / filename) as master:
        sheet = master.convert("RGBA")
    if sheet.width % width:
        raise ValueError(f"{filename} has a partial {width}-pixel cell")
    return tuple(sheet.crop((x, 0, x + width, sheet.height)) for x in range(0, sheet.width, width))


def gem(c, x, y, size, color, glint=GOLD):
    c.poly(color, (x, y-size), (x+size, y-1), (x+size-1, y+1), (x, y+size+1), (x-size, y), edge=INK)
    c.line(glint, (x-size+1, y-1), (x, y-size+1))


def flame(c, x, y, color=BRASS, center="#fff0af"):
    c.poly(color,(x-2,y),(x-2,y-2),(x,y-5),(x,y-3),(x+1,y-4),(x+2,y-1),(x+1,y))
    c.line(center,(x,y-2),(x,y))


def plank(c, x, y, w, h):
    c.box(WALNUT,(x,y,x+w-1,y+h-1),INK)
    c.line(OAK,(x+1,y+1),(x+w-2,y+1))
    if w>9:
        c.line("#a47a56",(x+3,y+1),(x+w//2,y+1))
        c.dot(IRON,(x+1,y+2),(x+w-2,y+2))
