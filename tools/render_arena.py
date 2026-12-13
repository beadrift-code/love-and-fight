"""Render boss guards, body responses, exposed cores and major releases for the arena."""

from render_impacts import Impact


def arena(name, seconds):
    return Impact(name, seconds, prefix="arena_")


def silk():
    # Brittle chitin with two tight secondary cracks.
    g = arena("guard_silk", .245)
    g.splice("armor_block", .54, speed=1.19, highpass=540)
    g.splice("crate_smash", .93, .003, speed=1.22)
    g.body(150, .027, .55)
    for t, f in [(.011, 981), (.027, 1450), (.046, 1740)]:
        g.tap(t, f, .49, .63)
    g.write(-1.4, .14, drive=1.78)

    h = arena("hit_silk", .218)
    h.splice("bone_cast", .89, .009, offset=.014, speed=1.18, decay=.044)
    h.splice("crate_smash", .66, .025, speed=1.34, decay=.052)
    h.air(.008, 355, 1210, .68, .001, .031)
    h.splice("brood_web", .64, .052, speed=1.34, highpass=580, decay=.068)
    h.write(-2.1, .11, drive=1.58)

    s = arena("strike_silk", .51)
    s.splice("heavy_shatter", .95, speed=1.12)
    s.splice("brood_web", .84, .023, speed=.78, decay=.18, highpass=340)
    s.body(89, .065, .93)
    for t, speed, gain in [(.002, 1.28, .97), (.049, .96, .80), (.114, 1.12, .51)]:
        s.splice("beast_snap", gain, t, speed=speed, decay=.06)
        s.tap(t, 946 * speed, gain * .49, .9)
    s.air(.086, 690, 4700, .34, .007, .075)
    s.write(-1.25, .33, drive=1.92)


def spore():
    # Root fibre tears, then a mass of rubble settles.
    g = arena("guard_spore", .29)
    g.splice("mine_rock_02", .91, speed=.87)
    g.splice("heavy_stagger", .63, .012, speed=.83)
    g.body(105, .041, .84)
    g.ring(.005, 432, .43, .043, .001, 68, .013)
    g.write(-1.35, .2, drive=1.83)

    h = arena("hit_spore", .26)
    h.splice("mine_break", .88, .012, speed=.94, decay=.077)
    h.splice("mob_slime_02", .62, .027, speed=.79, decay=.09)
    h.air(.019, 116, 389, .73, .003, .046)
    h.splice("crate_smash", .56, .046, speed=.79, decay=.051)
    h.write(-1.8, .14, drive=1.68)

    s = arena("strike_spore", .735)
    s.splice("mine_break", .97, speed=.74, decay=.19)
    s.splice("land_heavy", .76, .005, speed=.82, highpass=125)
    s.body(62, .106, 1.16)
    s.air(.035, 78, 226, .62, .012, .116)
    s.ring(.021, 109, .54, .072, .002, 72, .012)
    s.splice("spore_burst", .81, .046, speed=.72, decay=.18)
    for i, t in enumerate((.085, .157, .228, .348)):
        s.splice("mine_rock_0" + str(1 + i % 2), .52 * .75**i, t, speed=.72 + .12 * i)
    s.write(-1.25, .30, drive=2.04)


def blood():
    # The duelist gets a very short, ringing guard and a low reversed-pitch steel trail.
    g = arena("guard_blood", .305)
    g.splice("parry", .92, speed=1.06)
    g.splice("armor_block", .82, .004, speed=.86)
    g.body(128, .026, .50)
    for freq, level in [(875, .30), (1478, .36), (2203, .21)]:
        g.ring(.002, freq, level, .077, .0004, 27, .004)
    g.write(-1.65, .18, drive=1.64)

    h = arena("hit_blood", .245)
    h.splice("hit_crit", .76, .005, offset=.149, speed=.82)
    h.splice("armor_graze", .61, .019, speed=.80)
    h.splice("duke_crescent", .63, .043, speed=1.04, decay=.089, highpass=520)
    h.ring(.018, 779, .31, .056, .001, 120, .018)
    h.write(-1.95, .16, drive=1.66)

    s = arena("strike_blood", .585)
    s.splice("heavy_execute", .99, offset=.165, speed=1.06, decay=.108)
    s.splice("duke_crescent", 1.03, .009, speed=.83, highpass=185, decay=.172)
    s.body(79, .063, .91)
    s.air(.006, 370, 4250, .80, .002, .049)
    s.ring(.021, 463, .25, .065, .0005, 583, .049)
    s.ring(.008, 1046, .34, .112, .0005, 57, .007)
    s.ring(.018, 1593, .22, .096, .001, 107, .012)
    s.splice("parry", .34, .104, speed=.58, decay=.108)
    s.write(-1.35, .30, drive=1.82)


def storm():
    # A thick bell-like plate and a lightning crack followed by distant thunder.
    g = arena("guard_storm", .34)
    g.splice("armor_block", 1.0, speed=.71)
    g.splice("heavy_stagger", .50, .007, speed=.68)
    g.body(99, .05, .70)
    for freq, level in [(251, .36), (478, .25), (641, .32), (1430, .19)]:
        g.ring(.006, freq, level, .078, .0006, 22, .003)
    g.write(-1.5, .21, drive=1.65)

    h = arena("hit_storm", .295)
    h.splice("plate_fail", .75, .014, speed=.83, decay=.077)
    h.splice("heavy_stagger", .55, .027, speed=.69)
    h.splice("armor_graze", .36, .077, speed=.69)
    h.ring(.017, 212, .45, .065, .001, 74, .014)
    h.ring(.019, 584, .28, .054, .001, 30, .005)
    h.write(-2.0, .16, drive=1.59)

    s = arena("strike_storm", .89)
    s.splice("storm_strike", 1.0, offset=.095, speed=1.12, highpass=350, decay=.156)
    s.splice("heavy_shatter", .72, .002, speed=.93)
    s.body(64, .092, 1.07)
    s.air(.002, 1250, 8450, .63, .0003, .018)
    s.splice("warden_rune", .45, .041, speed=.87, highpass=460, decay=.122)
    s.splice("storm_strike", .58, .054, speed=.72, highpass=110, decay=.229)
    s.air(.078, 45, 174, .75, .016, .157)
    s.ring(.042, 55, .35, .112, .007, 42, .037)
    s.write(-1.35, .31, drive=1.93)


def finishing():
    for i, note in enumerate((626, 741), 1):
        h = arena(f"core_0{i}", .33)
        h.splice("heavy_shatter", .78, .012, speed=.89, decay=.089)
        h.splice("hit_blunt", .74, .015, speed=.81, highpass=158)
        h.air(.022, 97, 312, .54, .003, .050)
        h.ring(.014, note, .36, .07, .0007, 402, .015)
        h.ring(.036, note * 1.49, .24, .076, .001, 12)
        h.flakes(.031, .38)
        h.write(-1.9, .19, drive=1.78)

    # The initial space is intentional. The killing stroke already sounds at t=0.
    s = arena("fall", 1.09)
    s.splice("boss_die", .94, .044, speed=.75, decay=.26)
    s.splice("boss_roar", .66, .055, speed=.72, decay=.28, highpass=160)
    s.air(.051, 181, 880, .54, .012, .12)
    s.ring(.064, 54, .69, .17, .008, 97, .035)
    s.splice("mine_break", .53, .141, speed=.66, decay=.24)
    s.air(.137, 53, 206, .61, .035, .163)
    s.flakes(.185, .34)
    s.splice("mine_rock_01", .29, .34, speed=.58)
    s.splice("mine_rock_02", .15, .51, speed=.71)
    s.write(-1.75, .49, drive=1.79)


if __name__ == "__main__":
    silk()
    spore()
    blood()
    storm()
    finishing()
