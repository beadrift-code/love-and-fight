"""Registered artwork for the hunter's 40 × 48 world sprite and paper doll."""
from PIL import Image

from .canvas import Canvas, character_cells

INK = "#202536"
# Left to right in grey_crow.png. Garments share the foot registration.
# The sleeve and hand cells use the arm pivots expected by CharacterRig.
PARTS = (
    "face", "hair", "shirt", "hat", "hat_wind", "coat", "coat_step",
    "coat_drive", "sleeve", "hand", "pack", "harness", "coat_kneel",
)
WIND = {2, 6, 12, 14, 18, 22, 25}
DRIVE = {12, 14, 18, 22, 25}
STEP = {2, 4, 6, 7, 11, 19, 23, 26}


def costume(part):
    return character_cells("grey_crow.png", 40)[PARTS.index(part)]


def face(c, fitted=False, pose=0):
    c.paste(costume("face"), (0, 0))
    if pose in (10, 17, 20, 24):
        c.line("#79594f", (17, 11), (20, 12))
        c.line("#79594f", (28, 12), (30, 11))
    if not fitted:
        c.paste(costume("hair"), (0, 0))


def hat(c, frame=0):
    c.paste(costume("hat_wind" if frame in WIND else "hat"), (0, 0))


def shirt(c, fitted=False, pose=0):
    c.paste(costume("shirt"), (0, 0))
    # An open helmet supplies its own fitted face. A sealed helmet owns its visor.
    if not fitted:
        face(c, pose=pose)


def greatcoat(c, frame):
    part = "coat"
    if frame == 9:
        part = "coat_kneel"
    elif frame in DRIVE:
        part = "coat_drive"
    elif frame in STEP:
        part = "coat_step"
    c.paste(costume(part), (0, 0))


def world_scale(image):
    return image.resize((image.width * 2, image.height * 2), Image.Resampling.NEAREST)


def legs(c, stride, gaiters=False):
    drawing = Canvas(20, 24)
    for near, (hip, knee, ankle, toe) in enumerate(stride):
        cloth = "#5b6979" if near else "#374451"
        fold = "#82929b" if near else "#536070"
        boot = "#77594f" if near else "#50424a"
        heel = "#ae8669" if near else "#756055"
        kx, ky = knee
        ax, ay = ankle
        tx, ty = toe
        drawing.line(INK, hip, knee, ankle, toe, width=4)
        drawing.line(cloth, hip, knee, width=3)
        drawing.line(fold, (hip[0], hip[1] + 1), knee)
        drawing.line(boot, knee, ankle, toe, width=3)
        drawing.line(heel, (ax, ay), (tx, ty - 1))
        drawing.line("#3b3541", (ax, ay + 1), (tx, ty))
        if gaiters:
            drawing.line("#51454a", (kx - 1, ky), (kx + 1, ky))
            drawing.dot(heel, (kx + 1, ky))
    c.paste(world_scale(drawing.im), (0, 0))


# Elbow and hand in art pixels. The far glove counter-swings on the two contacts.
REAR_GESTURES = {
    2: ((5,14),(3,15)), 3: ((7,14),(8,16)), 4: ((8,14),(12,13)), 5: ((7,14),(8,15)),
    6: ((7,14),(6,16)), 10: ((7,14),(6,16)),
    11: ((7,14),(10,10)), 12: ((5,12),(2,10)), 13: ((6,9),(7,6)),
    14: ((6,10),(7,7)), 15: ((10,14),(15,13)), 16: ((5,12),(3,10)),
    17: ((5,13),(6,10)), 18: ((4,12),(1,9)), 19: ((6,14),(10,15)),
    20: ((5,9),(8,5)), 21: ((11,14),(16,11)), 22: ((4,11),(1,8)),
    23: ((12,12),(15,9)), 24: ((4,12),(4,7)), 25: ((4,11),(0,8)), 26: ((12,13),(15,15)),
}


def rear_arm(pose, offset):
    dx, dy = offset
    (ex, ey), (hx, hy) = REAR_GESTURES.get(pose, ((7, 14), (8, 16)))
    shoulder = (9 + dx, 11 + dy)
    elbow = (ex + dx, ey + dy)
    hand = (hx + dx, hy + dy)
    drawing = Canvas(20, 24)
    drawing.line(INK, shoulder, elbow, hand, width=3)
    drawing.line("#50647a", shoulder, elbow, width=2)
    drawing.line("#5d4b4b", elbow, hand, width=2)
    drawing.line("#b6806b", hand, (hand[0] + 1, hand[1]))
    return world_scale(drawing.im)


def near_sleeve():
    return costume("sleeve").crop((0, 0, 40, 28))


def hand():
    return costume("hand").crop((0, 0, 40, 28))
