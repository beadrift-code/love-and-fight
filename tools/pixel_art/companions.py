"""Export original street sprites with a common height and foot anchor."""
from PIL import Image

from .canvas import SPRITES, strip, save
from .world_profiles import RESIDENTS
from .street_people import MASTERS, read_pose_rows, register_poses

STREET_HEIGHTS = (50, 50, 46, 50, 50)


def build():
    with Image.open(MASTERS / "residents.png") as atlas:
        portraits = atlas.convert("RGB")
    main = read_pose_rows("street_residents.png", 3, [0, 312, 607, 894, 1198, 1536])
    walk = read_pose_rows("street_resident_steps.png", 2, [0, 312, 607, 894, 1198, 1536])
    for row, kind in enumerate(RESIDENTS):
        save(portraits.crop((0, row*80, 256, (row+1)*80)), f"portraits/{kind}_portraits.png")
        idle, stride, greeting = main[row]
        opposite, passing = walk[row]
        poses = register_poses([idle, stride, passing, opposite, passing, greeting], STREET_HEIGHTS[row])
        strip(poses).save(SPRITES / f"characters/girl_{kind}_sheet.png")
