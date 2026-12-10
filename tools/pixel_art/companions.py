"""Five animated world residents, with four existing portrait expressions apiece."""
from pathlib import Path
from PIL import Image
from .canvas import SPRITES, strip, save
from .people import figure

RESIDENTS = ("vivian", "arachne", "luna", "ignis", "celine")


def build():
    portraits = Image.open(Path(__file__).parent / "masters/residents.png").convert("RGB")
    for row, kind in enumerate(RESIDENTS):
        save(portraits.crop((0, row*80, 256, (row+1)*80)), f"portraits/{kind}_portraits.png")
        strip([figure(kind, frame) for frame in range(5)]).save(SPRITES / f"characters/girl_{kind}_sheet.png")
