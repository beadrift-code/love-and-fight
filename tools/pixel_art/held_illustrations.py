"""Pose the illustrated equipment on the existing hand and muzzle sockets."""
import json
from statistics import median_low

from PIL import Image, ImageDraw

from .inventory_art import SOURCE, fit_pixels, illustrations

FRAMES = json.loads((SOURCE / "held.json").read_text())
TIPS = {"crossbow": (21, 8), "matchlock": (28, 8), "handcannon": (18, 8)}
ANGLES = {"sword": 74, "blade": 72, "dagger": 70, "spear": 75, "axe": 67,
          "flail": 70, "mace": 70, "staff": 88, "pick": 48}
LENGTHS = {"dagger": 17, "sword": 24, "blade": 26, "axe": 24, "flail": 25,
           "mace": 24, "spear": 29, "staff": 27, "pick": 24}


def _column_y(image, x):
    alpha = image.getchannel("A")
    for column in sorted(range(image.width), key=lambda c: abs(c - x)):
        ys = [y for y in range(image.height) if alpha.getpixel((column, y))]
        if ys:
            return median_low(ys)
    raise ValueError("A held illustration has no opaque pixels")


def _bow(master, longbow, released, draw_ratio):
    # Remove the display string before drawing the gameplay string at the live nocks.
    limb = master.copy()
    for y in range(limb.height // 8, limb.height * 7 // 8):
        xs = [x for x in range(limb.width) if limb.getpixel((x, y))[3]]
        for i in range(len(xs) - 1, 0, -1):
            if xs[i] - xs[i-1] > 3:
                if len(xs) - i <= 3:
                    for x in xs[i:]:
                        limb.putpixel((x, y), (0, 0, 0, 0))
                break
    pic = fit_pixels(limb, 14 if longbow else 12, 23 if longbow else 19)
    middle = pic.height // 2
    shaft = [x for x in range(pic.width) if pic.getpixel((x, middle))[3]]
    at = (5 - (median_low(shaft) if shaft else 1), 11 - middle)
    frame = Image.new("RGBA", (30, 23))
    d = ImageDraw.Draw(frame)
    points = [(x, y) for y in range(pic.height) for x in range(pic.width) if pic.getpixel((x, y))[3]]
    top = max((p for p in points if p[1] <= 2), key=lambda p: (p[0], -p[1]))
    foot = max((p for p in points if p[1] >= pic.height - 3), key=lambda p: (p[0], p[1]))
    tips = [(x + at[0], y + at[1]) for x, y in [top, foot]]
    relaxed_x = (tips[0][0] + tips[1][0]) // 2
    nock_x = relaxed_x if released else round(relaxed_x + (1 - relaxed_x) * draw_ratio)
    nock = (nock_x, 11)
    d.line([tips[0], nock, tips[1]], fill="#a6a0a4")
    frame.alpha_composite(pic, at)
    if not released:
        tip_x = nock_x + 22 - relaxed_x
        d.line([nock, (tip_x - 1, 11)], fill="#c39e71")
        d.polygon([(tip_x-4, 9), (tip_x, 11), (tip_x-4, 12)], fill="#eee0c6")
    return frame


def frame(item, kind, tip=None, released=False, size=(30, 23), grip=(5, 11), draw_ratio=1.0):
    master = illustrations()[item][1]
    if kind in ("shortbow", "longbow"):
        return _bow(master, kind == "longbow", released, draw_ratio)
    if kind in TIPS:
        tx, ty = tip or TIPS[kind]
        pic = fit_pixels(master, tx + 1, min(19, size[1]))
        x, y = tx - pic.width + 1, ty - _column_y(pic, pic.width - 1)
    elif kind == "shield":
        pic = fit_pixels(master, 17, 21)
        x, y = 2, grip[1] - pic.height // 2
    else:
        rotated = master.rotate(-ANGLES[kind], Image.Resampling.NEAREST, expand=True)
        rotated = rotated.crop(rotated.getbbox())
        pic = fit_pixels(rotated, min(size[0], LENGTHS[kind]), size[1] - 1)
        handle = max(1, pic.width // 6)
        x, y = grip[0] - handle, grip[1] - _column_y(pic, handle)
        if kind == "staff":
            crown = pic.width - 3
            x, y = 25 - crown, 9 - _column_y(pic, crown)
    x = max(0, min(x, size[0] - pic.width))
    y = max(0, min(y, size[1] - pic.height))
    posed = Image.new("RGBA", size)
    posed.alpha_composite(pic, (x, y))
    if not posed.getpixel(grip)[3]:
        handle_y = y + _column_y(pic, max(0, min(pic.width-1, grip[0]-x)))
        ImageDraw.Draw(posed).line([grip, (grip[0], handle_y)], fill="#85573e", width=2)
    return posed
