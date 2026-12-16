"""Original short auction accents. Existing recorded wood strikes stay separate."""
from render_signals import Sound
from render_gatehouse import strike


def desk(s, t, note, gain):
    s.air(t, 280, 3900, .64*gain, .00045, .015)
    s.ring(t, note, .86*gain, .049, .0006, 72, .004)
    s.ring(t, note*2.65, .38*gain, .023)
    s.ring(t, note*.54, .46*gain, .053)


def render():
    s = Sound("auction_rush", .54)
    for t, pitch, gain in [(0, 221, .55), (.095, 271, .75), (.166, 316, 1)]:
        desk(s, t, pitch, gain)
        s.tap(t+.008, pitch*3.2, gain*.39)
    s.air(.01, 240, 2000, .42, .083, .096)
    s.write(-3, .48)

    s = Sound("auction_wait", .73)
    for t in [0, .31]:
        s.ring(t, 81, .78, .097, .003, 84, .019)
        desk(s, t+.048, 182, .52)
    s.air(.29, 120, 1870, .29, .26, .21)
    s.write(-3, .29)

    s = Sound("auction_answer", .85)
    desk(s, 0, 320, .76)
    for t, hz in [(0, 494), (.076, 740), (.15, 988)]:
        strike(s, t, hz, .51, .126)
    s.air(0, 260, 4800, .33, .003, .092)
    s.write(-3, .39)

    s = Sound("auction_break", 1.07)
    s.air(0, 670, 6600, .86, .002, .035)
    s.air(.025, 170, 1600, .54, .015, .108)
    for i in range(13):
        s.tap(.013*i, s.rng.uniform(370, 1550), .42*(1-i/16))
    s.ring(0, 79, .98, .21, .002, 275, .058)
    s.ring(.043, 127, .37, .17, .01, 185, .033)
    for t, hz in [(.21, 260), (.35, 177), (.417, 163)]:
        desk(s, t, hz, .58-t)
    s.write(-2, .38)

    s = Sound("auction_empty", 1.4)
    s.air(0, 110, 1680, .32, .025, .29)
    s.ring(.008, 148, .40, .34, .007, 27, .086)
    s.ring(.01, 219, .30, .32, .038, 7, .25)
    s.ring(.038, 444, .11, .22, .03, 29, .14)
    s.write(-5.5, .63)

    s = Sound("auction_gilt", 1.58)
    # The live gavel contacts its block at 122 ms. Let it speak first.
    s.ring(.125, 98, .67, .17, .003, 54, .035)
    s.air(.122, 250, 5600, .44, .012, .151)
    for t, hz, gain in [(.14,392,.61),(.242,587,.46),(.315,784,.44),(.409,988,.34),(.498,1175,.34)]:
        strike(s, t, hz, gain, .23)
    for i in range(18):
        s.tap(.53+i*.028, s.rng.uniform(880,2300), .15*(1-i/23), 1.74)
    s.write(-3, .68)


if __name__ == "__main__":
    render()
