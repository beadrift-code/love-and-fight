"""Render the manor and excavation Foley with the project's deterministic synth."""
from render_signals import Sound


def wood(s, t, tone, weight=1):
    """Short contact, hollow board, and the dull tail of a wooden surface."""
    s.air(t, 170, 2200, .56*weight, .0007, .014)
    for f, level, decay in [(1, .72, .034), (1.53, .43, .026), (2.81, .31, .012), (5.16, .25, .007)]:
        s.ring(t, f*tone, weight*level, decay, .0013, tone*.21, .004)


def glass(s, t, note, weight):
    s.air(t, 700, 4600, .31*weight, .0005, .004)
    for f, level, decay in [(1, .6, .137), (1.009, .26, .18), (2.38, .14, .068), (3.07, .11, .029)]:
        s.ring(t, note*f, weight*level, decay, .0007)


def grain(s, start, span, count, weight, pitch):
    for i in range(count):
        t = s.rng.random()
        level = s.rng.uniform(.35, 1)*weight*(1-.7*t)
        f = pitch*s.rng.uniform(.65, 1.28)
        s.air(start+span*t, f*.75, 3.5*f, level, .0005, .003+s.rng.random()*.007)
        s.ring(start+span*t, f, level*.34, .005, .0008, .35*f, .0021)


def indoor():
    # Muted air behind thick walls. No fixed repeating footsteps or voices.
    s = Sound("manor", 18)
    for t in [0, 2.6, 5.8, 8.1, 11.4, 14.5]:
        s.air(t, 48, s.rng.uniform(220, 376), .57, .69, 2.45)
        s.air(t, 340, 1360, .074, 1.1, 1.86)
    for t in [2.6, 12.8]:
        s.ring(t, 174.3, .035, 1.3, .61, -1.6, 1.5)
        s.ring(t+.67, 221, .021, 1.26, .32, 1.8, .79)
    s.write(-9, prefix="amb_")
    s = Sound("room_latch", .76)
    s.air(.002, 140, 1400, .26, .03, .094)
    s.tap(.027, 816, .24, .7)
    s.tap(.072, 493, .34, .5)
    for t in [.105, .143, .167, .185]:
        s.ring(t, 392-585*t, .091, .034, .01, 28, .01)
    wood(s, .255, 102, .95)
    wood(s, .306, 212, .21)
    s.write(-4.5, .27)

    for i in range(1, 4):
        s = Sound("room_floor_%02d" % i, .34)
        s.air(.001, 220, 1650, .28, .006, .047)
        wood(s, .018, 121+i*8, .72)
        wood(s, .083-.006*i, 189+i*10, .37)
        s.air(.067, 350, 1800, .21, .009, .026)
        s.write(-5.6, .16)
        s = Sound("step_loam_%02d" % i, .29)
        s.air(.001, 63, 500, .95, .008, .035)
        s.air(.017, 390, 2670, .45, .01, .048)
        s.ring(.007, 80+i*5, .32, .018, .005, 103)
        grain(s, .02, .123, 24, .21, 1370)
        s.write(-5.3)

    for i in (1, 2):
        s = Sound("room_seat_%02d" % i, .54)
        s.air(.003, 190, 1340, .63, .017, .104)
        wood(s, .108, 123+i*14, .69)
        for j in range(4):
            s.ring(.12+j*.019, 350+i*52-j*18, .16, .05, .008, 42, .015)
        wood(s, .236+i*.016, 222, .2)
        s.write(-5, .14)
        s = Sound("room_embers_%02d" % i, 2.3)
        s.air(.002, 52, 422, .34, .22, .56)
        s.air(.035, 620, 2490, .082, .29, .49)
        for _ in range(36):
            t = s.rng.uniform(.12, 1.85)
            s.air(t, 380, 3900, s.rng.uniform(.04, .56)*(1-t*.4), .0003, .005)
        s.write(-5, .1)


def residents():
    for i in (1, 2):
        # Vivian opens the cabinet, pours, and rests the glass against the rim.
        s = Sound("room_vivian_%02d" % i, 1.72)
        wood(s, .008, 184, .73)
        glass(s, .115, 1230+i*30, .52)
        s.air(.24, 430, 2310, .225, .047, .36)
        for j in range(26):
            t = s.rng.uniform(.242, .882)
            f = s.rng.uniform(550, 1220)
            s.ring(t, f, .09, .023, .002, -f*.46, .009)
        wood(s, .95, 348, .29)
        glass(s, .972, 974+i*39, .57)
        s.write(-4, .19)

        # Arachne's shuttle travels twice. The beater lands after each pass.
        s = Sound("room_arachne_%02d" % i, 1.45)
        for t in [.008, .565+i*.044]:
            s.air(t, 350, 2470, .67, .055, .122)
            grain(s, t+.04, .166, 34, .091, 1220)
            wood(s, t+.224, 282+i*14, .54)
            wood(s, t+.292, 169, .85)
            for j in range(7):
                s.ring(t+.23+j*.008, 365+j*27+i*3, .056, .082, .001, 13, .022)
        s.write(-4, .18)

        # Luna's drops rise in pitch as the flask fills.
        s = Sound("room_luna_%02d" % i, 1.55)
        glass(s, .03, 1570-i*31, .44)
        glass(s, .079, 1244+i*24, .36)
        for j,t in enumerate([.27, .55+.035*i, .82+.06*i]):
            f = 519+i*33+42*j
            s.ring(t, f, .32, .041, .003, -370, .009)
            s.ring(t, 2.32*f, .154, .034, .003, -614, .006)
            s.air(t, 740, 2940, .24, .0015, .024)
            glass(s, t+.018, 937+.48*f, .118)
        s.write(-4.8, .28)

        # Ignis sifts the gold in the treasure chest. No auction fanfare.
        s = Sound("room_ignis_%02d" % i, 1.34)
        wood(s, .012, 130, .91)
        s.tap(.103, 543, .49, 1)
        s.air(.186, 190, 920, .32, .07, .19)
        for j in range(15):
            t = s.rng.uniform(.23, .77)
            s.tap(t, s.rng.uniform(840, 1730), s.rng.uniform(.07, .21), 1.34)
        wood(s, .88+i*.03, 144, .58)
        s.write(-4.2, .21)

        # Celine turns the star dial. Two nearly unison tines beat gently.
        s = Sound("room_celine_%02d" % i, 1.79)
        for j in range(6):
            s.tap(.04+j*(.037+.003*i), 780-j*39, .32-.034*j, .61)
        s.air(.09, 630, 3450, .146, .043, .21)
        wood(s, .267, 293, .28)
        for f, level in [(878, .16), (881, .127), (1759, .067), (2204, .024)]:
            s.ring(.281, f, level, .28, .019)
        s.write(-5.6, .29)


def digging():
    for i in (1, 2, 3):
        s = Sound("dig_soil_%02d" % i, .39)
        s.air(.006, 45, 610, 1, .0018, .055)
        s.air(.003, 270, 2500, .44, .0017, .077)
        s.ring(.006, 99+i*11, .47, .036, .002, 138, .012)
        grain(s, .008, .258, 49, .33, 911)
        s.write(-3.9, .11)

        s = Sound("dig_crystal_%02d" % i, .48)
        s.air(.001, 287, 3410, 1, .0006, .042)
        s.tap(.005, 394+i*9, .43)
        s.ring(.016, 173+i*9, .47, .042, .001)
        for j in range(8):
            s.ring(s.rng.uniform(.002, .048), s.rng.uniform(1104, 2356), .095, .067, .001)
        grain(s, .03, .189, 21, .18, 1409)
        s.write(-4, .25)

    for i in (1, 2):
        s = Sound("dig_denied_%02d" % i, .33)
        s.tap(.003, 493+i*13, .91, .73)
        s.air(.006, 990, 4310, .67, .004, .045)
        for j in range(4):
            s.ring(.004+.009*j, 1127-j*74, .211, .04, .008, 288, .039)
        s.ring(.081, 191, .43, .022, .001, 189, .009)
        s.write(-4.6)

        s = Sound("dig_scatter_%02d" % i, .66)
        grain(s, .003, .335, 36, .43, 863)
        for j in range(7):
            t = s.rng.uniform(.004, .319)
            s.tap(t, s.rng.uniform(590, 1470), .43-.036*j, 1.42)
        s.write(-4.5, .19)


if __name__ == "__main__":
    indoor()
    residents()
    digging()
