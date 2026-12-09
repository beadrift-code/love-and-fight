"""Render the hand-composed mine collection onto the game's integer pixel grid."""
from functools import lru_cache
import json
from pathlib import Path

from PIL import Image, ImageDraw

from .canvas import save
from .inventory_art import fit_pixels
from .museum_models import MODELS
from .museum_treasures import draw_master

VOLUMES = Path(__file__).resolve().parents[2] / "scripts/data/museum"
# Ink, shadow, local colour, reflected light, specular edge.
PALETTES = {
    "iron": "242531 414553 6c7380 96a1a9 cdd2d2",
    "silver": "302b3b 5c6072 98a0b1 cbd4d6 f4ebd9",
    "brass": "35272b 654936 aa7849 d5a964 f3d894",
    "gold": "3f2831 835336 bf853f eabc65 fff1b1",
    "copper": "3b272d 764738 ae6749 d99268 f5bd8b",
    "wood": "30232b 553b37 8e6044 bc8c5d e1b67e",
    "leather": "302329 52383a 88513e b97951 dba674",
    "linen": "35313c 62595b 9c9282 c9bea6 eee2c3",
    "paper": "3b3034 726048 b29a71 d9c393 f7e9bb",
    "ivory": "393038 74635e b5a28d decdb1 fff0cc",
    "bone": "382d33 66504b 9d8166 c6aa83 e6d3a6",
    "blue": "202740 354c68 557e97 86b6c2 c5e0db",
    "green": "263035 3c5850 648771 97b296 c9d5ac",
    "red": "392433 793c4b b05260 e98488 ffd2b0",
    "dark": "1e1b29 312e40 49465c 6b687b 94909b",
    "coal": "1b1b25 2c2a39 41434d 666775 91929b",
    "purple": "32233e 51364f 825675 b181a0 e6bfd0",
    "glass": "293848 466374 77a0ac a5cdd1 e1ebdc",
    "stone": "2d2934 4d4851 797378 9f9995 c7bfb0",
}
DEFAULTS = {"knot": "linen", "cord": "linen", "crack": "dark", "chain": "iron", "bolt": "iron", "pin": "silver"}


@lru_cache(maxsize=None)
def model_strokes(name):
    strokes = []
    left, top, right, bottom = 31, 31, 0, 0
    for stroke in MODELS[name].split(";"):
        token, *coordinates = stroke.split()
        kind = token[0]
        shade, _, width = token[1:].partition("/")
        width = int(width or 1)
        points = [tuple(map(int, xy.split(","))) for xy in coordinates]
        strokes.append((kind, int(shade or 0), width, points))
        if kind in ("X", "Y"):
            continue
        margin = width // 2 if kind.lower() == "l" else 0
        for x, y in points:
            left, top = min(left, x - margin), min(top, y - margin)
            right, bottom = max(right, x + margin), max(bottom, y + margin)
    return strokes, (max(0, left), max(0, top), min(31, right), min(31, bottom))


@lru_cache(maxsize=None)
def component(name, material, width, height):
    # Draw at the target grid so a one-pixel incision survives on a small fitting.
    strokes, (left, top, right, bottom) = model_strokes(name)
    sx, sy = (width - 1) / max(1, right - left), (height - 1) / max(1, bottom - top)
    palette = ["#" + value for value in PALETTES[material].split()]
    out = Image.new("RGBA", (width, height))
    draw = ImageDraw.Draw(out)
    for kind, shade, weight, coordinates in strokes:
        points = [(round((x-left)*sx), round((y-top)*sy)) for x, y in coordinates]
        color = palette[shade]
        edge = palette[0] if kind.isupper() else None
        if kind == "X":
            draw.ellipse(points, fill=(0, 0, 0, 0))
        elif kind == "Y":
            draw.polygon(points, fill=(0, 0, 0, 0))
        elif kind.lower() == "l":
            draw.line(points, fill=color, width=max(1, round(min(sx, sy) * weight)))
        elif kind.lower() == "p":
            draw.polygon(points, fill=color, outline=edge)
        elif kind.lower() == "e":
            draw.ellipse(points, fill=color, outline=edge)
        elif kind.lower() == "b":
            draw.rectangle(points, fill=color, outline=edge)
        else:
            raise ValueError(f"Unknown stroke {kind} in {name}")
    return out


def illustration(recipe):
    if recipe.startswith("master:"):
        return draw_master(recipe.removeprefix("master:"))
    # Leave room for rotated handles, projecting spouts and trailing cords.
    sheet = Image.new("RGBA", (112, 112))
    for layer in recipe.split():
        part, layout = layer.split("@")
        name, _, material = part.partition(":")
        left, top, w, h, *rotation = map(float, layout.split(","))
        sprite = component(name, material or DEFAULTS[name], round(w * 5), round(h * 5))
        if rotation:
            sprite = sprite.rotate(rotation[0], resample=Image.Resampling.NEAREST, expand=True)
        sheet.alpha_composite(sprite, (26 + round((left + w/2)*5) - sprite.width//2,
                                       26 + round((top + h/2)*5) - sprite.height//2))
    return sheet.crop(sheet.getbbox())


def build():
    for volume in sorted(VOLUMES.glob("*.json")):
        for group in json.loads(volume.read_text(encoding="utf-8")):
            for item in group["items"]:
                name = f"find_{item['id']}.png"
                master = illustration(item["art"])
                w, h = map(int, item["size"].split("x"))
                # Small sprites get their own pixel sampling to preserve thin lines at bag scale.
                edge = 17 if w*h == 1 else (21 if w*h <= 3 else 25)
                icon = fit_pixels(master, edge, edge, colors=20)
                save(icon, f"items/{name}")
                save(master, f"items/inspection/{name}")


if __name__ == "__main__":
    build()
