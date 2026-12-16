"""Rebuild the four original counter cues with the project's modal synthesizer."""
from render_signals import Sound


def strike(sound, at, hz, gain, tail):
    # Hammered bell, with a slightly detuned pair of upper modes.
    sound.tap(at, hz * 1.48, gain * .30)
    for partial, level, decay in [(1, 1, 1), (2.006, .36, .65), (2.018, .2, .51),
                                   (2.76, .16, .37), (4.17, .13, .28)]:
        sound.ring(at, hz * partial, gain * level, tail * decay, .002, hz * .017, .009)


def twins():
    lift = Sound("counter_glint", .36)
    lift.tap(0, 886, .29)
    lift.air(.01, 350, 3200, .32, .19, .18)
    lift.ring(0, 784, .21, .26, .14, -390, .072)
    lift.ring(.052, 1175, .115, .22, .12, -420, .067)
    lift.write(-7, .22)
    pair = Sound("counter_twins", 1.29)
    pair.air(0, 140, 2300, .65, .003, .064)
    pair.ring(0, 84, .92, .12, .001, 146, .024)
    pair.ring(.01, 196, .49, .18)
    for t, hz, gain in [(0, 587, .6), (.086, 880, .46), (.182, 1175, .48), (.275, 1480, .28)]:
        strike(pair, t, hz, gain, .212)
    for i in range(9):
        pair.tap(.28 + .043*i, pair.rng.uniform(1220, 2290), .16*(1-i/12), 1.45)
    pair.write(-2.2, .62)


def reversal():
    flip = Sound("counter_flip", .96)
    flip.air(0, 350, 5300, .6, .012, .045)
    flip.ring(0, 315, .42, .09, .003, -204, .059)
    for t, hz in [(0, 580), (.049, 750), (.091, 1060), (.128, 1350)]:
        flip.tap(t, hz, .45)
    flip.ring(.16, 144, .72, .067, .001, 130, .016)
    strike(flip, .16, 659, .54, .103)
    strike(flip, .236, 988, .43, .152)
    flip.write(-3, .26)


def upset():
    loss = Sound("counter_loss", 1.14)
    loss.air(0, 85, 1070, .77, .001, .079)
    loss.air(0, 1220, 5800, .4, .0004, .024)
    loss.ring(0, 73, 1.0, .199, .002, 130, .026)
    loss.ring(0, 138, .73, .134, .003, 84, .044)
    loss.ring(.009, 286, .44, .102, .001, 95, .032)
    loss.ring(.029, 96, .32, .27, .06, 66, .164)
    for t, hz, gain in [(0, 902, .64), (.102, 673, .46), (.22, 451, .39),
                        (.31, 435, .26), (.368, 398, .17), (.417, 372, .11)]:
        loss.tap(t, hz, gain, 1.6)
    loss.write(-2.0, .36, drive=1.66)


if __name__ == "__main__":
    twins()
    reversal()
    upset()
