"""Counter portraits and distinct trade gestures for the three street vendors."""
from PIL import Image

from .canvas import SPRITES, strip, save
from .street_people import MASTERS, register_poses, trade_poses


def build():
    with Image.open(MASTERS / "merchants.png") as faces:
        save(faces, "portraits/market_merchants.png")
    for row, name in enumerate(("npc_smith", "npc_carpenter", "npc_alchemist")):
        poses = register_poses(trade_poses()[row], 47, (48, 48))
        strip(poses).save(SPRITES / "characters" / f"{name}.png")
