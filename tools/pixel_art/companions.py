"""Five animated world residents, with four existing portrait expressions apiece."""
from pathlib import Path
from PIL import Image
from .canvas import strip, save
from .people import resident

RESIDENTS = ("vivian", "arachne", "luna", "ignis", "celine")


def build():
    portraits = Image.open(Path(__file__).parent / "masters/residents.png").convert("RGB")
    for row, kind in enumerate(RESIDENTS):
        save(portraits.crop((0, row*80, 256, (row+1)*80)), f"portraits/{kind}_portraits.png")
        save(strip([resident(kind, frame) for frame in range(5)]), f"characters/girl_{kind}_sheet.png")
