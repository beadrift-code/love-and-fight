"""Native 40 × 48 artwork for the Crow, registered to the combat wardrobe."""
from functools import lru_cache

from PIL import Image

from .canvas import Canvas
from .estate import MASTERS, cutout

INK = "#211b2c"
COAT_SHADOW = "#32334a"
COAT_MID = "#485270"
COAT_LIGHT = "#74829e"
WINE = "#a94955"
WINE_LIGHT = "#eb8b7b"
TRIM = "#bf8756"
BRASS = "#f0cb87"

@lru_cache(maxsize=1)
def _manor_head():
    # Same facing-down-right master the manor uses. Keep the head at native world scale.
    with Image.open(MASTERS / "manor_people.png") as image:
        full = cutout(image.convert("RGBA"), (0, 0, 256, 278), (48, 50), 100)
    return full.crop((0, 10, full.width, 20))


def face(c, fitted=False, pose=0):
    c.poly(INK, (12, 8), (15, 4), (23, 4), (27, 8), (28, 14),
           (31, 17), (30, 20), (25, 22), (18, 21), (13, 17))
    c.poly("#584251", (13, 9), (17, 6), (24, 6), (27, 10), (25, 15),
           (19, 19), (14, 16))
    c.line("#907179", (15, 10), (17, 8), (22, 7))
    c.paste(_manor_head(), (9, 10))
    c.poly("#533946", (19, 15), (28, 14), (30, 16), (31, 18), (30, 21),
           (25, 23), (21, 21), (18, 18))
    c.poly("#d3a193", (20, 16), (27, 15), (29, 16), (30, 18), (29, 20),
           (25, 22), (21, 20), (19, 18))
    c.poly("#f6d7b9", (23, 16), (27, 16), (29, 17), (29, 19), (27, 21), (23, 20))
    c.line("#9c6b69", (28, 18), (29, 19))
    c.dot("#ffe9d4", (27, 19), (26, 20))
    c.dot("#543748", (27, 21))
    # The near eye and a shorter far eye stay visible below the brim.
    c.line("#2b202d", (23, 16), (23, 18))
    c.dot("#392632", (28, 16), (28, 17))
    c.dot("#fff0d5", (24, 16))
    if not fitted:
        c.line("#866773", (14, 13), (15, 17), (18, 19))
    if pose in (10, 17, 20, 24):
        c.line("#5a3d4a", (22, 16), (24, 17))


def hat(c, frame=0):
    # Raised rear brim in the loaded and airborne silhouettes, flat at rest.
    back = 1 if frame in (2, 4, 6, 11, 12, 14, 17, 18, 20, 24, 25) else 0
    c.poly(INK, (9, 11-back), (13, 9), (14, 5), (17, 2), (22, 1),
           (26, 3), (29, 6), (30, 8), (34, 9), (35, 11), (34, 13),
           (29, 15), (21, 15), (14, 16-back), (9, 15-back), (7, 13-back))
    c.poly("#38354e", (11, 11-back), (15, 9), (16, 5), (19, 3), (23, 3),
           (26, 4), (28, 8), (25, 11), (18, 12), (13, 13-back))
    c.poly("#56546f", (16, 6), (19, 4), (23, 4), (26, 6), (25, 8), (20, 9), (16, 8))
    c.line("#88849a", (17, 6), (19, 5), (23, 5), (24, 6))
    c.poly("#4c4964", (9, 13-back), (14, 12), (19, 13), (29, 11),
           (33, 10), (34, 11), (32, 13), (25, 14), (15, 15-back), (11, 14-back))
    c.line("#622f49", (15, 10), (19, 11), (25, 10), (29, 8), width=2)
    c.line(WINE, (16, 10), (19, 10), (23, 9), (27, 8))
    c.line(WINE_LIGHT, (20, 10), (23, 9))
    c.line(TRIM, (26, 9), (28, 8))
    c.dot(BRASS, (27, 8))


def shirt(c, fitted=False, pose=0):
    c.poly(INK, (13, 22), (19, 19), (24, 20), (30, 23), (29, 34), (23, 37),
           (15, 35), (12, 29))
    c.poly("#514256", (15, 23), (21, 21), (27, 22), (28, 25),
           (27, 32), (21, 35), (15, 33))
    c.poly("#c8bac1", (19, 21), (22, 23), (25, 21), (25, 25), (22, 30), (18, 25))
    c.poly("#7b354c", (22, 23), (24, 24), (23, 26), (24, 30), (22, 31), (21, 28))
    c.dot(WINE_LIGHT, (22, 25), (22, 26))
    c.line(TRIM, (18, 32), (25, 33))
    c.box(BRASS, (22, 32, 24, 34), "#6f4d50")
    if not fitted:
        face(c, pose=pose)


def greatcoat(c, frame):
    # Tail and front knee are staged together on the planted, airborne and strike frames.
    if frame in (8, 9, 10, 17, 26):
        tail = [(15, 42), (10, 43), (6, 40), (9, 37), (11, 28)]
        front = (30, 39)
    elif frame in (2, 4, 6, 11, 12, 14, 16, 18, 22, 25):
        tail = [(14, 42), (8, 44), (3, 42), (6, 38), (11, 29)]
        front = (32, 38)
    elif frame in (19, 20, 24):
        tail = [(16, 44), (11, 44), (7, 41), (10, 36), (12, 28)]
        front = (28, 41)
    else:
        tail = [(17, 44), (12, 45), (8, 43), (11, 37), (12, 29)]
        front = (28, 42)
    hem, fold, tip, mid, waist = tail
    c.poly(INK, (12, 22), (17, 20), (20, 23), (23, 28), (25, 23),
           (26, 21), (30, 23), (31, 28), (28, 32), front,
           (front[0]-3, front[1]+1), (22, 39), (20, 42), *tail, (11, 25))
    c.poly(COAT_SHADOW, (13, 23), (17, 21), (20, 25), (21, 31),
           (18, 37), (hem[0], hem[1]-1), (fold[0], fold[1]-1), (tip[0]+2, tip[1]),
           mid, waist, (12, 26))
    c.poly(COAT_MID, (14, 23), (17, 22), (18, 25), (16, 28), (16, 34),
           (13, 40), (tip[0]+3, tip[1]-1), (mid[0]+2, mid[1]-2), (13, 29))
    c.line(COAT_LIGHT, (13, 25), (15, 23), (17, 23))
    c.line("#63708e", (15, 29), (14, 33), (13, 36))
    c.line("#5f6886", (17, 32), (16, 37), (fold[0]+2, fold[1]-2))
    c.poly(COAT_SHADOW, (27, 22), (29, 24), (30, 27), (26, 32),
           (front[0]-1, front[1]-1), (front[0]-3, front[1]), (23, 38), (24, 29))
    c.poly((0, 0, 0, 0), (19, 22), (25, 22), (24, 27), (22, 30), (20, 26))
    c.line(COAT_MID, (28, 24), (28, 27), (26, 30))
    c.line("#a17f87", (16, 23), (19, 26), (21, 29))
    c.line("#9f7f87", (26, 23), (25, 26), (24, 28))
    c.line("#7c584f", (16, 33), (20, 34), (24, 34), (27, 33), width=2)
    c.box(TRIM, (21, 33, 24, 35), "#704c46")
    c.line(BRASS, (22, 33), (24, 33))
    c.dot(BRASS, (25, 30), (26, 37))


def _boot(c, knee, ankle, toe, near):
    kx, ky = knee
    ax, ay = ankle
    tx, ty = toe
    direction = 1 if tx >= ax else -1
    outline = [(kx-3, ky), (kx+2, ky), (ax+2, ay-2), (tx+direction, ty-1),
               (tx+direction, ty+1), (ax-3, ay+2), (ax-3, ay-2)]
    c.poly(INK, *outline)
    c.poly("#865e51" if near else "#614751", (kx-2, ky+1), (kx+1, ky+1),
           (ax+1, ay-1), (tx, ty), (ax-2, ay+1), (ax-2, ay-1))
    c.line("#ce9467" if near else "#9e6e63", (kx-2, ky+1), (kx+1, ky+1))
    c.line("#b08069" if near else "#775666", (ax, ay-1), (tx, ty))


def legs(c, stride, gaiters=False):
    for near, joints in enumerate(stride):
        hip, knee, ankle, toe = [tuple(2*v for v in point) for point in joints]
        x, y = hip
        kx, ky = knee
        c.poly(INK, (x-4, y-4), (x+4, y-4), (kx+3, ky+2), (kx-3, ky+2))
        c.poly("#51546d" if near else "#37354d", (x-3, y-3), (x+3, y-3),
               (kx+2, ky+1), (kx-2, ky+1))
        c.line("#828293" if near else "#555970", (x-1, y), (kx, ky))
        _boot(c, knee, ankle, toe, near)
        if gaiters:
            c.line("#b89980", (kx-2, ky+2), (kx+1, ky+2))
            c.dot("#dac79b", (kx, ky+2))


# Elbow and hand in the original joint grid. Draw their silhouette at full world resolution.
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
    elbow, hand_tip = REAR_GESTURES.get(pose, ((7, 14), (8, 16)))
    points = [(2*(x+dx), 2*(y+dy)) for x, y in ((8, 11), elbow, hand_tip)]
    c = Canvas(40, 48)
    c.line(INK, *points, width=7)
    c.line(COAT_MID, *points, width=5)
    c.line("#667696", points[0], points[1], width=2)
    wrist = tuple(round(e*0.25 + h*0.75) for e, h in zip(points[1], points[2]))
    c.line(TRIM, wrist, points[2], width=3)
    tx, ty = points[2]
    c.box("#433045", (tx-2, ty-2, tx+2, ty+2))
    c.line("#b78776", (tx-1, ty-1), (tx+1, ty-1))
    return c.im


def near_sleeve():
    c = Canvas(40, 28)
    c.poly(INK, (1, 15), (4, 12), (8, 12), (11, 14), (16, 14),
           (17, 17), (15, 20), (8, 20), (5, 21), (1, 19))
    c.poly(COAT_MID, (2, 16), (5, 13), (8, 13), (11, 15), (14, 15),
           (14, 18), (8, 19), (5, 20), (2, 18))
    c.line(COAT_LIGHT, (3, 16), (5, 14), (8, 14), (10, 15))
    c.line(TRIM, (14, 15), (15, 18))
    c.dot(BRASS, (14, 16))
    return c.im


def hand():
    c = Canvas(40, 28)
    c.poly(INK, (2, 14), (4, 12), (7, 12), (10, 14), (10, 17), (8, 19), (3, 18))
    c.poly("#b38772", (3, 14), (5, 13), (7, 13), (9, 15), (8, 17), (4, 17))
    c.line("#f1c6a7", (5, 13), (7, 13), (8, 15))
    c.dot("#714b58", (7, 16), (8, 16))
    return c.im
