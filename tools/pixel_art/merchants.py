"""Counter portraits and four in-world trade gestures for each vendor."""
from pathlib import Path
from PIL import Image
from .canvas import SPRITES, strip, save
from .people import figure


def build():
    faces = Image.open(Path(__file__).parent / "masters/merchants.png")
    save(faces, "portraits/market_merchants.png")
    for kind, file in (("smith", "npc_smith"), ("alchemy", "npc_alchemist"), ("furniture", "npc_carpenter")):
        strip([figure(kind, frame) for frame in range(4)]).save(SPRITES / f"characters/{file}.png")
