"""Original masters for the mine museum. Coordinates follow the inventory's 2× export grid."""
from math import cos, pi, sin

from .canvas import Canvas, save, INK, MID, IRON, SILVER, PARCH, GOLD, BRASS, OAK, WALNUT, WINE, ROSE, ICE
from .inventory_art import fit_pixels

IVORY = "#f7e9c8"
COPPER = "#c18059"
BLUE = "#557885"
GLASS = "#739da3"
TEAL = "#37646a"


def shift_tally(c):
    c.line(WALNUT, (12, 15), (8, 8), (12, 2), (18, 4), (16, 12), width=3)
    c.line(BRASS, (10, 9), (13, 4), (16, 5))
    c.poly(WALNUT, (6, 15), (21, 8), (36, 22), (34, 29), (24, 38), (20, 35), (16, 36), (4, 22), edge=INK)
    c.poly(COPPER, (7, 15), (21, 10), (34, 22), (32, 27), (23, 35), (20, 32), (17, 33), (6, 21), edge=BRASS)
    c.line(GOLD, (8, 16), (19, 12), (22, 12))
    c.oval(GOLD, (10, 15, 15, 20)); c.oval(INK, (11, 16, 14, 18))
    c.line(WALNUT, (17, 22), (19, 20), (22, 26), width=2)
    c.line(WALNUT, (21, 18), (26, 16), (25, 24), width=2)
    c.line(GOLD, (17, 29), (29, 21))


def wick_spool(c):
    c.oval(OAK, (6, 24, 29, 35), INK)
    c.box(PARCH, (9, 11, 26, 29), WALNUT)
    for y in range(13, 29, 3):
        c.line(BRASS, (10, y + 1), (25, y - 1))
        c.line(IVORY, (11, y), (20, y - 1))
    c.oval(BRASS, (5, 6, 30, 16), INK); c.oval(OAK, (10, 8, 25, 12))
    c.oval(INK, (15, 9, 20, 12)); c.line(GOLD, (8, 11), (13, 8))
    c.line(INK, (26, 22), (32, 24), (30, 29), (36, 31), width=3)
    c.line(PARCH, (26, 21), (32, 23), (30, 28), (35, 30))


def chalk_reel(c):
    c.poly(TEAL, (4, 24), (8, 14), (18, 9), (33, 14), (32, 24), (24, 32), (11, 34), edge=INK)
    c.poly(BLUE, (5, 22), (9, 15), (19, 11), (31, 14), (23, 26), (11, 31), edge=IRON)
    c.oval(IRON, (10, 15, 25, 27), INK); c.oval(TEAL, (12, 17, 23, 25), ICE)
    c.line(BRASS, (18, 20), (20, 15), (27, 16), width=3); c.dot(GOLD, (27, 15))
    c.line(ICE, (32, 19), (35, 12), (37, 10), (38, 11))
    c.line(SILVER, (6, 23), (9, 16), (14, 14))


def tram_punch(c):
    c.poly(IRON, (7, 2), (14, 4), (17, 10), (15, 16), (28, 35), (25, 38), (11, 19), (9, 11), (4, 8), edge=INK)
    c.poly(SILVER, (17, 3), (20, 5), (19, 13), (15, 18), (10, 37), (6, 36), (10, 16), (15, 11), edge=INK)
    c.line(WINE, (14, 22), (24, 36), width=3); c.line(WALNUT, (11, 22), (8, 35), width=3)
    c.oval(BRASS, (11, 13, 16, 18), INK); c.dot(GOLD, (13, 14))
    c.box(INK, (7, 4, 10, 6)); c.line(IVORY, (16, 9), (18, 5))


def fuse_plug(c):
    c.poly(BRASS, (12, 18), (25, 17), (29, 29), (25, 34), (16, 35), (13, 31), edge=INK)
    for y in [22, 26, 30]:
        c.line(WALNUT, (14, y + 2), (27, y - 1), width=2)
        c.line(GOLD, (15, y + 1), (24, y - 1))
    c.poly(SILVER, (6, 9), (11, 5), (24, 3), (31, 9), (32, 15), (27, 21), (12, 23), (7, 19), edge=INK)
    c.oval(PARCH, (7, 4, 30, 16), MID)
    for x in [11, 17, 24]:
        c.line(IVORY, (x, 16), (x + 1, 21)); c.line(IRON, (x + 2, 17), (x + 2, 20))
    c.line(BRASS, (12, 11), (24, 7), width=2)


def cage_hook(c):
    c.oval(IRON, (15, 2, 26, 13), INK); c.oval(INK, (18, 5, 23, 10))
    c.poly(IRON, (19, 12), (24, 11), (22, 20), (15, 27), (16, 31), (21, 32), (27, 27), (29, 21), (31, 25), (30, 32), (24, 37), (16, 37), (10, 32), (10, 25), (16, 19), edge=INK)
    c.line(SILVER, (20, 14), (18, 20), (12, 26), (12, 31), (17, 35))
    c.line(GOLD, (24, 33), (28, 29)); c.line(BRASS, (18, 13), (24, 11), width=2)


def canteen_lid(c):
    c.poly(BLUE, (2, 19), (9, 11), (27, 7), (36, 13), (38, 21), (32, 28), (12, 33), (4, 28), edge=INK)
    c.poly(PARCH, (4, 19), (11, 12), (26, 9), (34, 13), (35, 20), (29, 25), (13, 29), (6, 25), edge=ICE)
    c.line(BRASS, (8, 22), (12, 25), (29, 21))
    c.line(MID, (14, 20), (14, 16), (23, 14), (25, 17), width=3)
    c.line(SILVER, (14, 16), (22, 14))
    c.poly(WALNUT, (28, 26), (31, 24), (34, 25), (31, 27))


def pay_envelope(c):
    c.poly(OAK, (2, 15), (27, 7), (36, 12), (39, 29), (11, 36), (4, 31), edge=INK)
    c.poly(PARCH, (3, 14), (29, 7), (35, 12), (38, 27), (10, 34), (4, 29), edge=WALNUT)
    c.line(BRASS, (9, 30), (18, 21), (36, 26))
    c.poly(GOLD, (4, 14), (29, 8), (34, 11), (24, 23), (19, 24), edge=OAK)
    c.oval(WINE, (18, 18, 26, 26), WALNUT); c.line(ROSE, (20, 20), (22, 19))
    c.line(INK, (21, 23), (23, 21), (24, 23)); c.line(OAK, (8, 26), (12, 25))


def stretcher_buckle(c):
    c.poly(BLUE, (3, 25), (11, 22), (22, 9), (30, 5), (36, 10), (33, 16), (20, 29), (13, 35), (6, 34), edge=INK)
    c.line(SILVER, (6, 29), (11, 27), (26, 11), (32, 8))
    c.line(TEAL, (9, 32), (15, 30), (29, 15), width=2)
    pts = [(10, 19), (20, 10), (31, 21), (21, 31), (10, 19)]
    c.line(INK, *pts, width=5); c.line(BRASS, *pts, width=3)
    c.line(GOLD, (11, 19), (20, 11), (24, 15))
    for offset in [0, 4]:
        c.line(SILVER, (15 + offset, 22 + offset), (22 + offset, 16 + offset), width=2)


def tea_strainer(c):
    c.line(INK, (23, 22), (36, 10), width=5); c.line(SILVER, (24, 21), (36, 9), width=3)
    c.oval(MID, (3, 15, 28, 34), INK)
    for k in range(6):
        x = 6 + k * 3
        c.line(SILVER, (x, 22), (min(x + 6, 25), 30 - abs(k - 3)))
        c.line(IRON, (x + 3, 21), (max(x - 2, 7), 30 - abs(k - 3)))
    c.oval(SILVER, (3, 13, 28, 23), INK); c.oval(MID, (6, 15, 25, 21))
    c.line(PARCH, (7, 17), (12, 15), (21, 15)); c.oval(BRASS, (33, 5, 39, 11), INK); c.dot(INK, (36, 8))


def dose_spoon(c):
    c.line(INK, (9, 29), (30, 10), width=5); c.line(BRASS, (9, 29), (31, 9), width=3)
    c.line(GOLD, (12, 25), (24, 15))
    for x, y in [(17, 20), (20, 17), (23, 14)]: c.line(WALNUT, (x, y), (x + 2, y + 2))
    c.oval(BRASS, (2, 24, 15, 36), INK); c.oval(OAK, (4, 26, 12, 33)); c.line(GOLD, (4, 30), (5, 27), (8, 26))
    c.oval(BRASS, (27, 3, 36, 13), INK); c.oval(WALNUT, (29, 5, 34, 10)); c.dot(GOLD, (30, 5))


def pump_gauge(c):
    c.box(BRASS, (17, 25, 23, 34), INK); c.box(OAK, (14, 33, 26, 38), INK)
    for y in [33, 35]: c.line(GOLD, (16, y + 1), (25, y))
    c.oval(IRON, (4, 2, 35, 32), INK); c.oval(BRASS, (6, 4, 33, 30), WALNUT)
    c.oval(PARCH, (9, 7, 30, 27), MID)
    for i in range(9):
        ang = pi * (1.12 + i * 0.095)
        c.line(INK, (20 + round(9 * cos(ang)), 19 + round(9 * sin(ang))),
               (20 + round(7 * cos(ang)), 19 + round(7 * sin(ang))))
    c.line(WINE, (19, 20), (27, 13), width=2); c.oval(MID, (17, 17, 21, 21))
    c.line(IVORY, (9, 10), (13, 7), (17, 6)); c.line(IRON, (15, 24), (22, 24))


def chem_retort(c):
    c.poly(GLASS, (4, 23), (6, 18), (12, 15), (14, 6), (18, 3), (22, 4), (24, 8), (24, 13), (37, 24), (38, 28), (36, 29), (20, 19), (18, 27), (15, 33), (7, 34), (3, 30), edge=INK)
    c.poly(TEAL, (4, 26), (8, 24), (13, 25), (18, 22), (16, 29), (13, 32), (7, 32), (5, 30))
    c.line(ICE, (5, 24), (8, 19), (13, 17), (16, 7), (20, 5))
    c.line(IVORY, (25, 15), (35, 24)); c.dot(IVORY, (8, 26))
    for x in [28, 31, 34]: c.line(BLUE, (x, x - 10), (x - 1, x - 8))


def telegram_key(c):
    c.poly(WALNUT, (2, 26), (29, 17), (38, 22), (38, 28), (11, 37), (2, 33), edge=INK)
    c.poly(OAK, (3, 26), (29, 19), (37, 22), (10, 32), edge=WALNUT)
    c.oval(BRASS, (6, 26, 12, 30), INK); c.oval(GOLD, (29, 20, 34, 24), WALNUT)
    c.box(BRASS, (15, 18, 20, 27), INK); c.box(BRASS, (24, 16, 27, 24), INK)
    c.line(INK, (9, 23), (28, 15), (30, 11), width=4)
    c.line(GOLD, (9, 21), (27, 14), (29, 10), width=2)
    c.oval(MID, (24, 6, 35, 13), INK); c.line(SILVER, (26, 8), (31, 7))


def choir_fork(c):
    c.line(INK, (9, 3), (12, 18), (17, 22), (23, 20), (25, 14), (23, 2), width=5)
    c.line(SILVER, (9, 3), (12, 17), (17, 21), (22, 19), (24, 14), (22, 2), width=3)
    c.line(IVORY, (8, 3), (11, 16)); c.line(ICE, (21, 3), (23, 14))
    c.line(INK, (18, 21), (22, 35), width=5); c.line(BRASS, (18, 22), (22, 35), width=3)
    c.oval(BRASS, (19, 33, 26, 38), INK)
    for y in [24, 27, 30]: c.line(WALNUT, (18 + (y - 24) // 3, y), (21 + (y - 24) // 3, y))


def star_sextant(c):
    c.poly(BRASS, (24, 3), (35, 27), (30, 32), (21, 36), (10, 36), (3, 32), edge=INK)
    c.poly((0, 0, 0, 0), (23, 10), (29, 26), (22, 30), (10, 31))
    c.line(OAK, (5, 32), (12, 34), (21, 33), (30, 29))
    for x, y in [(8, 32), (13, 33), (19, 33), (25, 31), (30, 28)]: c.line(IVORY, (x, y), (x, y + 2))
    c.line(GOLD, (24, 6), (15, 32), width=2); c.oval(BRASS, (20, 3, 27, 10), INK)
    c.line(INK, (10, 18), (31, 12), width=5); c.line(TEAL, (10, 18), (31, 12), width=3)
    c.line(ICE, (10, 16), (17, 14)); c.line(GOLD, (29, 10), (31, 15), width=2)


def rook_seal(c):
    c.poly(BRASS, (8, 26), (25, 22), (33, 26), (33, 32), (16, 37), (7, 32), edge=INK)
    c.line(GOLD, (9, 26), (17, 30), (31, 26)); c.line(WALNUT, (17, 32), (31, 28))
    c.poly(MID, (12, 25), (15, 17), (12, 10), (15, 5), (22, 3), (26, 7), (31, 9), (25, 11), (23, 15), (27, 23), (30, 25), (21, 24), (17, 27), edge=INK)
    c.poly(IRON, (14, 9), (17, 6), (21, 5), (23, 7), (18, 7))
    c.line(BLUE, (17, 12), (21, 15), (24, 21), (19, 18)); c.dot(GOLD, (23, 7))
    for x in [19, 23, 27]: c.line(OAK, (x, 32 - (x - 19) // 4), (x, 34 - (x - 19) // 4))


def tide_clock(c):
    c.poly(WALNUT, (5, 35), (9, 31), (9, 13), (13, 7), (20, 2), (27, 7), (31, 13), (31, 31), (35, 35), (35, 38), (5, 38), edge=INK)
    c.line(BRASS, (8, 34), (12, 30), (12, 13), (16, 8), (20, 5), (25, 9), (28, 13), (28, 31))
    c.oval(GOLD, (11, 9, 29, 26), INK); c.oval(PARCH, (13, 11, 27, 24), OAK)
    for x, y in [(20, 12), (25, 17), (20, 22), (15, 17)]: c.dot(MID, (x, y))
    c.line(INK, (16, 15), (20, 17), (23, 13))
    c.box(TEAL, (13, 26, 27, 32), INK); c.poly(GOLD, (16, 28), (22, 28), (21, 30), (18, 30))
    c.line(ICE, (15, 30), (18, 31), (22, 30), (25, 30)); c.line(GOLD, (8, 35), (32, 35))


MASTERS = [shift_tally, wick_spool, chalk_reel, tram_punch, fuse_plug, cage_hook,
           canteen_lid, pay_envelope, stretcher_buckle, tea_strainer, dose_spoon, pump_gauge,
           chem_retort, telegram_key, choir_fork, star_sextant, rook_seal, tide_clock]


def build():
    for draw in MASTERS:
        canvas = Canvas(42, 42)
        draw(canvas)
        master = canvas.im.crop(canvas.im.getbbox())
        name = f"find_{draw.__name__}.png"
        save(master, f"items/inspection/{name}")
        save(fit_pixels(master, 17, 17), f"items/{name}")


if __name__ == "__main__":
    build()
