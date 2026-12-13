"""Render the manor and mine cues. No input samples, plug-ins or third-party modules."""

import math
import random
import struct
import wave
from pathlib import Path


RATE = 44100
OUTPUT = Path(__file__).resolve().parents[1] / "assets/audio"


class Sound:
    def __init__(self, name, duration):
        self.name = name
        self.data = [0.0] * round(RATE * duration)
        self.rng = random.Random(name)

    def layer(self, start, samples, level):
        # Calibrate layers independently so changing a filter doesn't change the mix.
        index = round(RATE * start)
        scale = level / max(map(abs, samples))
        for i, value in enumerate(samples[:len(self.data) - index], index):
            self.data[i] += scale * value

    def ring(self, start, hz, level, decay, attack=.001, bend=0, glide=.03):
        """Damped mode with a short, integrated pitch transient. Decay is time to 1/e."""
        frames = min(round(RATE * decay * 8), len(self.data) - round(RATE * start))
        samples = []
        for i in range(frames):
            t = i / RATE
            env = (1 - math.exp(-t / attack)) * math.exp(-t / decay)
            phase = hz * t + bend * glide * (1 - math.exp(-t / glide))
            samples.append(env * math.sin(math.tau * phase))
        self.layer(start, samples, level)

    def air(self, start, lo, hi, level, attack, decay):
        # Two cascaded low passes on high-passed noise for fabric, air and friction.
        alpha, beta = (1 - math.exp(-math.tau * f / RATE) for f in (lo, hi))
        low = body = top = 0.
        samples = []
        for i in range(min(round(RATE * decay * 8), len(self.data) - round(RATE * start))):
            t = i / RATE
            white = self.rng.uniform(-1, 1)
            low += alpha * (white - low)
            body += beta * (white - low - body)
            top += beta * (body - top)
            samples.append(top * (1 - math.exp(-t / attack)) * math.exp(-t / decay))
        self.layer(start, samples, level)

    def tap(self, t, note, gain, sustain=1):
        # An iron catch, with slightly inharmonic upper partials.
        self.air(t, 850, 6200, .63 * gain, .00035, .007)
        for ratio, level, tail in [(1, .7, .022), (1.58, .44, .016), (2.76, .29, .027), (4.1, .17, .012)]:
            self.ring(t, note * ratio, gain * level, tail * sustain, .00045, note * .16, .002)

    def write(self, peak=-3, reflections=0, prefix="sfx_", drive=1.3):
        dry = self.data.copy()
        if reflections:
            for delay, amount in [(.017, .41), (.029, -.32), (.046, .21), (.071, .16), (.115, -.12), (.147, .08)]:
                lag = round(RATE * delay)
                for i in range(lag, len(dry)):
                    self.data[i] += reflections * amount * dry[i - lag]
        peak_value = max(map(abs, self.data))
        out = []
        for i, v in enumerate(self.data):
            fade = min(1, i / 17, (len(self.data) - 1 - i) / 1200)
            out.append(math.tanh(drive * v / peak_value) * fade)
        scale = 32767 * 10 ** (peak / 20) / max(map(abs, out))
        with wave.open(str(OUTPUT / (prefix + self.name + ".wav")), "wb") as stream:
            stream.setparams((1, 2, RATE, 0, "NONE", ""))
            stream.writeframes(struct.pack("<%dh" % len(out), *(round(v * scale) for v in out)))


def alarm():
    # The same cracked bell heard from far away, nearer twice, then under pressure.
    for stage, (name, times, duration) in enumerate([
            ("far", [0], 1.38), ("near", [0, .32], 1.48), ("surge", [0, .20, .405], 1.83)]):
        sound = Sound("miasma_" + name, duration)
        for t in times:
            sound.tap(t, 354, .52 + .09 * stage, 1.8)
            sound.ring(t, 103, .45, .065, .003, 110)
            for hz, level, tail in [(174, .36, .35), (348, .54, .28), (352, .26, .22),
                                    (416, .27, .17), (815, .23, .22), (1142, .15, .16), (1610, .15, .117)]:
                sound.ring(t, hz, level, tail, .004, hz * .01)
        sound.air(.012, 80, 390, .42, .024, .23)
        if stage == 2:
            sound.air(.4, 136, 711, .92, .14, .37)
            sound.air(.51, 720, 3330, .5, .15, .33)
            sound.ring(.42, 69, .4, .4, .22, 91, .29)
        sound.write(-3.5, .85)


def combat():
    # Two short rising fissures before lightning. Finish before the fastest strike.
    sound = Sound("storm_warning", .393)
    sound.tap(0, 737, .5)
    for t, hz in [(0, 651), (.115, 962)]:
        sound.ring(t, hz, .34, .074, .007, -hz * .45, .063)
        sound.ring(t, 2.03 * hz, .16, .059, .012, -hz, .061)
        sound.air(t, 800, 4500, .64, .006, .049)
        for j in range(8):
            sound.air(t + sound.rng.uniform(.003, .072), 1800, 8400, .38, .0003, .0018)
    sound.air(.09, 270, 1250, .7, .036, .08)
    sound.write(-3, .27)

    # Fracture and two resonating glass edges make the opportunity audible in a crowd.
    sound = Sound("core_open", .71)
    sound.air(0, 550, 5200, .79, .0006, .035)
    sound.ring(0, 132, .5, .043, .002, 202, .012)
    sound.tap(0, 731, .65)
    for i in range(10):
        sound.tap(.018 + i * .012, sound.rng.uniform(670, 1800), .22 - i * .014, .7)
    for t, hz in [(.012, 587.33), (.088, 880)]:
        sound.ring(t, hz, .54, .131, .004, -32, .009)
        sound.ring(t, hz * 2.012, .24, .083, .001)
        sound.ring(t, hz * 3.03, .14, .062, .002)
    sound.write(-2.6, .57)

    sound = Sound("plate_fail", .44)
    sound.tap(0, 826, .88, 1.7)
    sound.air(.006, 310, 4300, .97, .001, .05)
    sound.ring(.008, 112, .58, .049, .003, 248, .011)
    for i in range(6):
        sound.tap(.041 + i * .039, 523 - i * 56, .67 - i * .095)
    sound.write(-3.9)

    for i in (1, 2):
        sound = Sound("pact_leap_%02d" % i, .33)
        sound.air(0, 90, 510, 1, .012, .048)
        sound.air(.011, 450, 2450, .68, .022, .036)
        sound.air(.052 + .011 * i, 970, 5400, .39, .009, .04)
        for j in range(5):
            sound.air(.055 + .015 * j, 2240, 6900, .23 - .032 * j, .002, .009)
        sound.ring(.018, 587, .112, .055, .014, -110, .027)
        sound.ring(.079, 698, .078, .055, .019, -44, .024)
        sound.write(-4)


def returns():
    sound = Sound("extract_tick", .196)
    sound.tap(0, 427, .58, .65)
    sound.tap(.027, 831, 1, 1.18)
    sound.ring(.026, 1348, .43, .034, .002)
    sound.ring(.026, 285, .61, .022, .001, 67)
    sound.write(-3)

    # Return the motif to the home key after the metal gate locks.
    sound = Sound("extract_done", 1.24)
    sound.tap(0, 530, .72, .73)
    sound.tap(.052, 290, .92, .85)
    sound.air(.045, 113, 930, 1, .005, .079)
    sound.ring(.056, 89, .59, .092, .003, 61)
    for t, hz in [(.073, 440), (.212, 587.33), (.219, 293.66), (.3, 880)]:
        sound.ring(t, hz, .33, .242, .009)
        sound.ring(t, hz * 2.01, .155, .118, .006)
        sound.ring(t, hz * 3.17, .084, .087, .001)
    sound.write(-3, .75)

    sound = Sound("extract_break", .5)
    sound.air(0, 240, 2240, .8, .004, .08)
    for i, t in enumerate([0, .032, .06, .084, .105]):
        sound.tap(t, 940 - i * 106, .56 - i * .044)
    sound.tap(.155, 240, 1.05, 1.5)
    sound.ring(.155, 96, .65, .062, .001, 127, .015)
    sound.air(.154, 210, 1300, .83, .002, .057)
    sound.write(-3, .24)

    sound = Sound("raid_lost", 1.46)
    sound.air(0, 105, 1100, .8, .035, .19)
    sound.ring(.01, 68, .51, .24, .03, 116, .139)
    for t, hz in [(.086, 293.66), (.34, 220), (.59, 146.83)]:
        sound.tap(t, hz, .26, 2.6)
        sound.ring(t, hz, .34, .219, .015)
        sound.ring(t, hz * 2.007, .14, .19, .009)
    sound.write(-4.3, .93)

    sound = Sound("exhibit", 1.1)
    sound.ring(0, 156, .6, .042, .001, 93, .008)
    sound.air(0, 340, 1800, .66, .001, .028)
    sound.tap(.056, 516, .31)
    for t, hz in [(.08, 587.33), (.204, 698.46), (.36, 880)]:
        sound.ring(t, hz, .32, .16, .007)
        sound.ring(t, hz * 2.004, .119, .116, .005)
        sound.ring(t, hz * 3.98, .06, .044, .002)
        sound.ring(t, hz * .5, .174, .146, .009)
    sound.write(-3.8, .64)


def auction():
    # A hard wood block, hollow table and quick rebound. The initial impact
    # aligns with the auctioneer's animation. Only a sale gets the coin tail.
    for sold in [True, False]:
        sound = Sound("sold" if sold else "unsold", .82 if sold else .51)
        for t, gain, pitch in ([(0, 1, 1), (.135, .61, 1.072)] if sold else [(0, 1, .81)]):
            sound.air(t, 1350, 7900, .8 * gain, .0002, .004)
            sound.air(t, 330, 3000, .65 * gain, .0005, .014)
            sound.air(t + .008, 126, 690, .32 * gain, .003, .028)
            for hz, vol, decay in [(118, .44, .055), (217, .46, .036), (408, .67, .024),
                                   (729, .33, .013), (1211, .27, .009), (1986, .15, .006)]:
                sound.ring(t, hz * pitch, gain * vol, decay, .00045, hz * .115, .003)
        if sold:
            for i, t in enumerate([.216, .26, .292, .337, .388]):
                hz = [1394, 1863, 1743, 2485, 2106][i]
                sound.tap(t, hz, .18)
                sound.ring(t, hz, .16 - i * .017, .054, .0008)
                sound.ring(t, hz * 1.743, .051, .046, .0004)
            sound.ring(.251, 698.46, .09, .111, .017)
        else:
            sound.air(.093, 230, 1110, .37, .039, .077)
        sound.write(-2.4, .66)


def keepsakes():
    """Five variations on the D/F/A figure played on the manor's display shelf."""
    sound = Sound("wish_vivian", 3.16)
    # The cylinder winds up, plays a miniature in 3/4 and settles back on D.
    sound.air(0, 360, 2200, .26, .009, .062)
    for j in range(7):
        sound.tap(.01 + .024 * j, 538 + 20 * j, .19 - j * .016, .38)
    for tick, hz, vol in [(0, 293.66, .26), (0, 587.33, .42), (1, 698.46, .34),
                          (2, 880, .39), (3, 220, .19), (3, 1046.5, .34), (4.5, 880, .26),
                          (5, 783.99, .24), (6, 233.08, .24), (6, 698.46, .37),
                          (7, 659.25, .28), (8, 440, .23), (9, 293.66, .27), (9, 587.33, .39)]:
        t = .126 + tick * .213 + sound.rng.uniform(-.008, .008)
        sound.tap(t, 1327, .27 * vol, .42)
        sound.ring(t, hz, vol, .225, .003)
        sound.ring(t, hz * 2.009, vol * .39, .129, .003)
        sound.ring(t, hz * 3.918, vol * .19, .049, .001)
        sound.ring(t, hz * .998, vol * .29, .192, .026)
    sound.write(-4, .56)

    sound = Sound("wish_arachne", 1.3)
    for t, hz in [(0, 293.66), (.153, 349.23), (.34, 440), (.52, 587.33)]:
        sound.air(t, 320, 1910, .55, .019, .066)
        sound.tap(t + .078, 283, .25, .45)
        for n in range(1, 6):
            sound.ring(t + .061, hz * n, .5 / n, .16 / n ** .5, .004, 13 * n)
    sound.write(-4, .49)

    sound = Sound("wish_luna", 1.42)
    for t, hz in [(0, 587.33), (.24, 880), (.43, 1174.66)]:
        sound.air(t, 515, 1700, .46, .004, .023)
        sound.ring(t, hz, .48, .052, .006, -hz * .57, .014)
        sound.ring(t + .014, hz, .17, .173, .022)
        sound.ring(t + .02, hz * 2.63, .062, .129, .003)
    sound.write(-4, .83)

    sound = Sound("wish_ignis", 1.52)
    sound.tap(0, 440, .86, .74)
    sound.tap(.097, 587, 1, 1.16)
    sound.ring(.094, 148, .36, .117, .001)
    sound.air(.108, 73, 562, .95, .16, .28)
    for i in range(26):
        sound.air(sound.rng.uniform(.25, 1.22), 1032, 5100, sound.rng.uniform(.07, .32), .0003, .004)
    for i, hz in enumerate([293.66, 349.23, 440]):
        sound.ring(.14 + i * .1, hz, .19, .239, .046)
    sound.write(-4, .5)

    sound = Sound("wish_celine", 1.96)
    sound.tap(0, 871, .85)
    for t, hz, gain in [(0, 440, .33), (.22, 587.33, .26), (.44, 880, .21)]:
        sound.ring(t, hz, gain, .38, .024)
        sound.ring(t + .032, hz + 2.5, gain * .42, .31, .043)
        sound.ring(t, hz * 2.01, gain * .33, .22, .011)
    sound.write(-4.4, 1)


if __name__ == "__main__":
    alarm()
    combat()
    returns()
    auction()
    keepsakes()
