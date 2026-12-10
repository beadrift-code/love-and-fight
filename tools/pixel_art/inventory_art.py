"""Export the illustrated catalogue at inventory and inspection scale on the game's 2× grid."""
from functools import lru_cache
import json
from pathlib import Path

from PIL import Image, ImageFilter

from .canvas import save, strip

SOURCE = Path(__file__).with_name("masters") / "inventory"
CELL = 64


@lru_cache(maxsize=1)
def illustrations():
    result = {}
    targets = set()
    for page, entries in json.loads((SOURCE / "pages.json").read_text()).items():
        with Image.open(SOURCE / f"{page}.png") as atlas:
            if atlas.size != (4 * CELL, 4 * CELL) or len(entries) != 16:
                raise ValueError(f"Invalid inventory page: {page}")
            for index, entry in enumerate(entries):
                if entry is None:
                    continue
                item, filename = (entry, entry) if isinstance(entry, str) else entry
                x, y = index % 4 * CELL, index // 4 * CELL
                cell = atlas.crop((x, y, x + CELL, y + CELL)).convert("RGBA")
                bounds = cell.getchannel("A").getbbox()
                if bounds is None or item in result or filename in targets:
                    raise ValueError(f"Empty or duplicate inventory illustration: {item}")
                result[item] = (filename, cell.crop(bounds))
                targets.add(filename)
    # Hand poses and both catalogue scales use the same registered weapon master.
    weapon_dir = SOURCE / "weapons"
    pages = json.loads((weapon_dir / "pages.json").read_text())
    for number, ids in enumerate(pages, 1):
        with Image.open(weapon_dir / f"page_{number}.png") as atlas:
            for index, item in enumerate(ids):
                x, y = index % 3 * 192, index // 3 * 192
                cell = atlas.crop((x, y, x + 192, y + 192)).convert("RGBA")
                bounds = cell.getchannel("A").getbbox()
                if not bounds:
                    raise ValueError(f"Empty weapon illustration: {item}")
                result[item] = (result[item][0], cell.crop(bounds))
    return result


def fit_pixels(master, width, height, colors=20):
    """Sample opaque strokes, including thin ropes and bowstrings, onto a smaller grid."""
    scale = min(width / master.width, height / master.height)
    size = (max(1, round(master.width * scale)), max(1, round(master.height * scale)))
    small = master.resize(size, Image.Resampling.LANCZOS)
    alpha = small.getchannel("A").point(lambda a: 255 if a >= 87 else 0)
    rgb = small.convert("RGB").filter(ImageFilter.UnsharpMask(radius=0.7, percent=115, threshold=3))
    samples = [c for c, a in zip(rgb.getdata(), alpha.getdata()) if a]
    palette = Image.new("RGB", (len(samples), 1))
    palette.putdata(samples)
    palette = palette.quantize(colors=colors, method=Image.Quantize.MEDIANCUT)
    artwork = rgb.quantize(palette=palette, dither=Image.Dither.NONE).convert("RGBA")
    artwork.putalpha(alpha)
    return artwork


def build(only=None):
    art = illustrations()
    for item, (filename, master) in art.items():
        if only is not None and item not in only:
            continue
        span = max(master.size)
        small_edge = 15 if span <= 36 else (19 if span <= 48 else 23)
        icon_master = master
        if item.startswith("wpn_"):
            small_edge = 24
            if master.height > 1.65 * master.width and not any(key in item for key in ("bow", "shd_", "staff", "scepter")):
                icon_master = master.rotate(-23, Image.Resampling.BICUBIC, expand=True)
                icon_master = icon_master.crop(icon_master.getbbox())
        save(fit_pixels(icon_master, small_edge, small_edge), f"items/{filename}.png")
        save(master, f"items/inspection/{item}.png")
    if only is not None:
        return
    # The wrist is at (5, 11) in these 20×17 side-view frames.
    carried = []
    for item, size, at in [
        ("item_torch", (11, 15), (3, 0)),
        ("item_platform", (16, 8), (2, 5)),
        ("item_bomb", (12, 14), (3, 2)),
        ("pot_heal", (10, 13), (3, 3)),
    ]:
        frame = Image.new("RGBA", (20, 17))
        frame.alpha_composite(fit_pixels(art[item][1], *size), at)
        carried.append(frame)
    save(strip(carried), "characters/held_supplies.png")
