"""Build the close combat impacts from the game's dry takes and synthesized layers."""

import math
import struct
import wave
from functools import lru_cache

from render_signals import OUTPUT, RATE, Sound


class Noise:
    """Keep the noise and fragments identical to the audition across renders."""

    def __init__(self, name):
        self.seed = 8789
        for char in name:
            self.seed = (self.seed * 31 + ord(char)) & 0xffffffff

    def uniform(self, lo, hi):
        self.seed = (1664525 * self.seed + 1013904223) & 0xffffffff
        return lo + (hi - lo) * self.seed / 4294967296


@lru_cache(None)
def take(name):
    path = OUTPUT / ("sfx_" + name + ".wav")
    with wave.open(str(path), "rb") as stream:
        if stream.getparams()[:3] != (1, 2, RATE):
            raise ValueError(f"Expected mono PCM16 at {RATE} Hz in {path}")
        n = stream.getnframes()
        return struct.unpack(f"<{n}h", stream.readframes(n))


class Impact(Sound):
    def __init__(self, name, seconds, prefix="impact_"):
        super().__init__(prefix + name, seconds)
        self.rng = Noise(name)

    def splice(self, name, gain, start=0, *, offset=0, speed=1, decay=.095, highpass=180):
        # Skip the lead-in of the old take. The game already plays a separate swing.
        data = take(name)
        n = int((len(data) - 1 - offset * RATE) / speed)
        alpha = 1 - math.exp(-math.tau * highpass / RATE)
        low = 0
        samples = []
        for i in range(min(n, len(self.data) - round(start * RATE))):
            p = offset * RATE + i * speed
            k = int(p)
            v = data[k] + (data[k + 1] - data[k]) * (p - k)
            low += alpha * (v - low)
            samples.append((v - low) * min(1, i / 28, (n - i) / 340) * math.exp(-i / (RATE * decay)))
        self.layer(start, samples, gain)

    def body(self, hz, decay, gain):
        # Short upper modes carry the strike on small speakers. Low modes follow the contact.
        self.ring(.001, hz * 2.26, gain * .53, decay * .46, .0008, 115, .0042)
        self.ring(.003, hz, gain, decay, .002, 38, .014)
        self.ring(.008, hz * 1.42, gain * .41, decay * .81, .002, 26, .018)
        self.air(.001, 135, 590, gain * .88, .0008, decay * .54)
        self.air(.011, 58, 188, gain * .66, .005, decay * .82)
        self.air(.001, 480, 3000, gain * .43, .00035, .011)

    def flakes(self, start, gain):
        for i, dt in enumerate((0, .013, .036, .075, .119, .174)):
            t = start + dt
            g = gain * .76 ** i
            self.tap(t, self.rng.uniform(780, 1610), g, .85)
            self.air(t, 1900, 7150, g, .0003, .009)

    def render(self, peak, space):
        # Let the blade speak first, then the short body, then the original debris.
        # The second band survives on speakers that roll off the fundamental.
        kind = self.name.split("_")[1]
        quick = kind in ("cut", "pierce", "bash")
        dense = kind in ("crush", "chop", "execute", "shatter", "stagger")
        tone = self.rng.uniform(.92, 1.08)
        scale = max(map(abs, self.data))
        for i, sample in enumerate(self.data):
            t = i / RATE
            envelope = .54 + .46 * math.exp(-max(0, t - .041) / .034) if quick else 1.0
            self.data[i] = sample * envelope / scale
        edge = .34 if kind in ("crush", "bash") else .72
        self.air(.0002, 2100, 9300, edge, .0002, .0058)
        self.air(.002, 610, 3850, .52, .0004, .010)
        self.splice("heavy_shatter" if dense else "hit_03", .54, .003, speed=tone * .76,
                    highpass=570, decay=.018)
        self.ring(.002, 289 * tone, .28, .014, .0005, 228, .004)
        self.ring(.006, (133 if dense else 172) * tone, .41, .032 if dense else .021,
                  .001, 102, .008)
        self.air(.010, 140, 510, .68 if dense else .56, .0015, .027 if dense else .016)
        # A short delayed tear. Avoid a second low-end transient on successive swings.
        self.splice("crate_smash" if dense else "hit_pierce", .42, .032 if dense else .019,
                    speed=tone * .87, decay=.034, highpass=400)
        if dense:
            self.air(.025, 95, 218, .53, .004, .048)
            self.air(.053, 340, 2200, .23, .003, .034)
        if kind in ("chop", "execute"):
            self.splice("execute", .54, .018, offset=.154, speed=.84 * tone, decay=.062)
            self.splice("armor_graze", .23, .058, speed=.67, decay=.063)
            self.ring(.026, 77 * tone, .27, .057, .004, 41, .012)
        elif kind == "crush":
            self.ring(.010, 64 * tone, .4, .062, .004, 85, .022)
            self.splice("mine_rock_01", .31, .041, speed=.65, highpass=185, decay=.085)
        elif kind == "cut":
            self.splice("armor_graze", .26, .021, speed=1.13 * tone, decay=.043)
        self.write(peak + .35, space * .76, drive=2.12 if dense else 2.04)


def light():
    for i, hz in enumerate((109, 118, 104), 1):
        s = Impact(f"cut_0{i}", .20)
        s.splice(f"hit_0{i}", 1, speed=1.015, decay=.122, highpass=250)
        s.body(hz * 1.06, .027, .30)
        s.air(.003, 920, 5500, .25, .0005, .021)
        s.render(-1.75, .105)

    for i, speed in enumerate((1.01, .93), 1):
        s = Impact(f"pierce_0{i}", .19)
        s.splice("hit_pierce", 1.0, offset=.045, speed=speed, decay=.07)
        s.splice("hit_02", .52, .014, speed=speed, decay=.058)
        s.body(126 * speed, .022, .39)
        s.ring(.004, 1720 * speed, .25, .025, .0005, 219, .005)
        s.render(-1.8, .09)

    s = Impact("bash", .245)
    s.splice("hit_blunt", .92, highpass=154)
    s.splice("armor_block", .33, .012, speed=.77, decay=.049)
    s.body(92, .042, .84)
    s.render(-1.7, .125)

    s = Impact("stun", .285)
    s.splice("stagger_break", .95, speed=.87, decay=.112)
    s.splice("heavy_stagger", .50, .021, speed=1.12)
    s.body(89, .048, .78)
    s.render(-1.65, .165)

    for name, source, offset, hz in [("crit", "hit_crit", .157, 97),
                                     ("break", "armor_break", 0, 95),
                                     ("finish", "execute", .154, 85)]:
        s = Impact(name, .31)
        s.splice(source, .97, offset=offset, decay=.11)
        s.splice("hit_01", .44, .003, speed=.82, decay=.053)
        s.body(hz, .048, .62 if name == "break" else .69)
        if name == "break":
            s.flakes(.013, .55)
        elif name == "finish":
            s.splice(source, .52, .025, decay=.165)
        else:
            s.splice("hit_crit", .70, decay=.054)
            s.ring(.009, 1250, .27, .042, .001, 84, .007)
        s.render(-1.6, .17)


def heavy():
    for i, hz in [(1, 75), (2, 70)]:
        s = Impact(f"chop_0{i}", .32)
        source = f"heavy_hit_0{i}"
        s.splice(source, 1.09, offset=.149 if i == 1 else .182, speed=.90)
        s.splice(source, .62, .014, speed=.94, decay=.112)
        s.splice("hit_03", .43, .008, speed=.86, decay=.048)
        s.splice("hit_blunt", .75, speed=.92, decay=.071, highpass=110)
        s.body(hz, .072, 1.04)
        s.air(.023, 255, 1300, .30, .006, .051)
        s.render(-1.25, .22)

        b = Impact(f"crush_0{i}", .33)
        b.splice("hit_blunt", .89, speed=.92 if i == 1 else .83, highpass=148)
        b.splice("heavy_stagger", .72, .003, speed=.81)
        b.body(hz - 4, .078, 1.06)
        for f, amp in [(356, .33), (649, .20), (1122, .17)]:
            b.ring(.006, f * hz / 75, amp, .057, .0006, 59, .004)
        b.render(-1.45, .25)

    s = Impact("stagger", .33)
    s.splice("heavy_stagger", .98, speed=.89)
    s.body(77, .064, .99)
    s.ring(.025, 402, .23, .064, .002, 231, .029)
    s.splice("armor_graze", .47, .043, speed=.74)
    s.render(-1.45, .20)

    s = Impact("shatter", .38)
    s.splice("heavy_shatter", .93, speed=.96, decay=.154)
    s.splice("armor_break", .59, .023, speed=.75, decay=.105)
    s.body(72, .070, 1.06)
    s.flakes(.012, .98)
    s.splice("armor_graze", .30, .065, speed=.79)
    s.splice("armor_graze", .20, .142, speed=.91)
    s.ring(.007, 451, .24, .073, .001, 64, .005)
    s.render(-1.25, .24)

    s = Impact("execute", .405)
    s.splice("heavy_execute", 1.08, offset=.170, speed=.87, decay=.164)
    s.splice("execute", .63, .051, offset=.146, speed=.82, decay=.109)
    s.splice("heavy_hit_02", .51, .004, speed=.80, decay=.059)
    s.body(65, .088, 1.11)
    s.splice("heavy_shatter", .57, .033, speed=.83)
    s.air(.039, 48, 223, .66, .009, .081)
    s.ring(.043, 109, .39, .064, .005, 57, .014)
    s.flakes(.092, .39)
    s.render(-1.2, .26)


if __name__ == "__main__":
    light()
    heavy()
