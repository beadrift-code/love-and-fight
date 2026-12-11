"""Paint each held sprite directly on its 60 × 46 world-pixel frame."""
import json
from typing import NamedTuple

from PIL import Image

from .canvas import Canvas
from .inventory_art import SOURCE

FRAMES = json.loads((SOURCE / "held.json").read_text())
INK = "#231e30"
LEATHER = "#553646"
OAK = "#9d654b"
WOOD_LIGHT = "#cd9367"
BRASS = "#d0a367"
LAMP = "#ffe5ad"


class HeldFrame(NamedTuple):
    image: Image.Image
    grip: tuple
    tip: tuple


class Material(NamedTuple):
    shade: str
    middle: str
    light: str
    detail: str


METALS = (
    Material("#594e57", "#a59183", "#e5cab0", "#d7a273"),
    Material("#46576d", "#8299aa", "#d6e1e8", "#bc8f75"),
    Material("#41596b", "#789dab", "#c7eadf", "#71c0bc"),
    Material("#545274", "#9296b8", "#e7e5fa", "#dfa77c"),
    Material("#744756", "#ba6370", "#f4adb1", "#e5b87e"),
    Material("#473953", "#886dab", "#ead1ff", "#eea9d7"),
)
GILT = Material("#785137", "#bf8c52", "#ffe2a2", "#f5ba72")
BONE = Material("#76614f", "#ccb495", "#fff1ca", "#9e7f9c")


def _material(tier, item):
    name = item or ""
    if any(tag in name for tag in ("bone", "fang", "shiv")):
        return BONE
    if any(tag in name for tag in ("silver", "mithril", "ironwood")):
        return METALS[2]
    if any(tag in name for tag in ("crimson", "blood", "hellfire", "berserk")):
        return METALS[4]
    if any(tag in name for tag in ("phantom", "void", "eclipse", "abyss", "spider")):
        return METALS[5]
    if any(tag in name for tag in ("inquisitor", "valkyrie", "sovereign", "aegis", "judgement", "longinus", "dragoon")):
        return GILT
    return METALS[tier - 1]


def _bind(c, start, stop, y=22, color=OAK, trim=WOOD_LIGHT):
    c.box(INK, (start, y-4, stop, y+4))
    c.box(color, (start+1, y-2, stop-1, y+2))
    c.line(trim, (start+1, y-2), (stop-1, y-2))
    for x in range(start+3, stop, 4):
        c.line(LEATHER, (x+1, y-2), (x, y+2))
        c.dot(trim, (x+1, y-1))


def _blade(c, kind, tier, name, m):
    grip = (5, 11)
    x0 = 20 if kind != "dagger" else 17
    length = {
        "sword": (21, 25, 27, 24, 26, 28),
        "blade": (22, 24, 27, 23, 26, 28),
        "dagger": (17, 20, 19, 21, 18, 22),
    }
    tip = length[kind][tier-1] * 2
    y = 22
    _bind(c, 4, x0+2)
    c.box(m.shade, (3,19,6,25), edge=INK)
    c.dot(m.light, (4,20))
    if kind == "blade":
        bend = (5,4,3,7,6,9)[tier-1]
        y = 22 - 2*(1 if tier in (1,2,3,4) else 2)
        shape = ((x0-1,22),(x0+2,17),(tip-14,18),
                 (tip-7,y-3),(tip,y),(tip-7,y+bend),(tip-15,27),(x0,26))
        c.poly(m.shade, *shape, edge=INK)
        c.poly(m.middle, (x0+2,19),(tip-14,20),(tip-7,y-2),(tip-2,y),
               (tip-9,y+5),(tip-16,25),(x0+1,24))
        c.line(m.light,(x0+2,25),(tip-16,26),(tip-8,y+5),(tip,y))
    else:
        width = (4,6,5,5,7,6)[tier-1] if kind == "sword" else (4,3,5,5,4,6)[tier-1]
        spine = 20 if kind == "dagger" and tier in (1,4,6) else 22
        y = spine
        c.poly(m.shade,(x0,22-width),(x0+8,22-width-1),(tip-8,y-width),
               (tip,y),(tip-7,y+width-1),(x0+1,22+width),edge=INK)
        c.poly(m.middle,(x0+1,22-width+1),(tip-9,y-width+1),(tip-1,y),
               (tip-10,y+2),(x0+1,23))
        c.line(m.light,(x0+1,22-width+1),(tip-9,y-width+1),(tip,y))
        c.line(m.detail if tier>=4 else m.shade,(x0+4,22),(tip-7,y))
    if any(word in name for word in ("fang", "reaper", "crimson", "blood", "sovereign")):
        for x in range(x0+5,tip-7,7):
            c.line(m.detail,(x,22),(x+2,20),(x+4,21))
    c.line(INK,(x0-2,15 if kind!="dagger" else 17),(x0-3,22),(x0-2,29 if kind!="dagger" else 27),width=4)
    c.line(BRASS,(x0-2,16 if kind!="dagger" else 18),(x0-2,27 if kind!="dagger" else 26),width=2)
    if kind=="blade" and tier==2:
        c.line(GILT.middle,(x0-3,27),(x0-7,31),(7,30),(5,26),width=2)
    elif kind=="blade" and tier==3:
        c.line(m.light,(x0-6,19),(x0,19))
        c.line(m.middle,(x0-6,25),(x0,25))
    elif kind=="blade" and tier==6:
        c.poly(m.middle,(tip-14,21),(tip-10,14),(tip-5,11),(tip-7,17),(tip-5,22),edge=INK)
        c.line(m.light,(tip-13,21),(tip-10,15),(tip-6,12))
    elif kind=="dagger" and tier in (1,3,6):
        c.poly(m.middle,(x0+2,25),(x0+9,27),(x0+7,29),(x0+10,30),(x0+15,24),edge=INK)
        c.line(m.light,(x0+4,25),(x0+9,27))
    elif tier>=4:
        c.line(m.shade,(x0-7,17),(x0-2,14),(x0+2,15),width=2)
        c.line(m.light,(x0-6,17),(x0-2,15))
        c.line(m.detail,(x0-4,27),(x0+2,28))
    c.dot(m.light,(tip,y),(x0-2,17 if kind!="dagger" else 19))
    return grip, (tip//2, y//2)


def _firearm(c, kind, tier, name, register, m):
    tx, ty = register or {"matchlock": (28,8), "handcannon": (19,8), "crossbow": (25,9)}[kind]
    end, y = round(tx * 2), round(ty * 2)
    hand = (7 if kind!="handcannon" else 6, 11)
    gx = hand[0]*2
    receiver = 22 if kind!="handcannon" else 18
    broad = (5 if kind=="handcannon" else 3)
    if "blunder" in name or "mortar" in name:
        broad += 2
    c.poly(LEATHER,(3,25),(3,30),(8,31),(14,25),(receiver+4,y+5),
           (receiver+5,y+1),(16,y+1),(10,20),(5,22),edge=INK)
    c.poly(OAK,(5,25),(7,23),(13,21),(17,y+3),(21,y+3),(17,y+6),(10,26),(6,29))
    c.line(WOOD_LIGHT,(6,25),(11,23),(16,21))
    c.line(INK,(gx-1,23),(gx+2,27),(gx+6,26),(gx+7,22),width=2)
    c.line(BRASS,(gx+1,25),(gx+4,25),(gx+5,23))
    c.line(m.light,(4,23),(4,29))
    if kind=="crossbow":
        mid=end-10
        limbs=((end-15,3),(mid,5),(end-4,10),(end-5,y+2),(end-8,30),
               (mid-1,37),(end-16,38))
        c.line(m.shade,limbs[0],(mid-10,y),limbs[-1])
        c.line(INK,*limbs,width=5)
        c.line(m.middle,*limbs,width=3)
        c.line(m.light,limbs[0],limbs[1],limbs[2])
        c.line(m.detail,limbs[-3],limbs[-2],limbs[-1])
        c.line(INK,(receiver-6,y),(end,y),width=5)
        c.line(m.middle,(receiver-6,y),(end-1,y),width=3)
        c.line(LAMP,(receiver-2,y-1),(end-1,y-1))
        c.poly(m.light,(end-4,y-2),(end,y),(end-4,y+2))
        if tier>=3 or "crossbow" in name:
            c.box(m.shade,(receiver-5,y-5,receiver+2,y-2),edge=INK)
            c.line(m.detail,(receiver-4,y-4),(receiver+1,y-4))
        if "heavy" in name or "crossbow" in name:
            c.line(m.light,(receiver-3,y+4),(mid-1,y+4))
            c.line(m.middle,(mid,y+4),(mid+3,y+9),(mid+7,y+9))
        elif tier>=5:
            c.poly(m.detail,(mid-3,y-5),(mid-2,y-11),(mid+2,y-6),(mid+5,y-4),edge=INK)
            c.line(m.light,(mid-2,y-9),(mid+2,y-5))
    else:
        c.poly(m.shade,(receiver-2,y-broad),(end-5,y-broad),(end-2,y-broad-1),
               (end,y-broad),(end,y+broad),(end-4,y+broad+1),(receiver,y+broad+1),
               (receiver-3,y+3),edge=INK)
        c.line(m.middle,(receiver-1,y),(end-1,y),width=max(2,broad))
        c.line(m.light,(receiver,y-broad+1),(end-2,y-broad+1))
        c.line(m.detail,(end-3,y-broad+1),(end-3,y+broad-1))
        c.line(m.shade,(end,y-broad+1),(end,y+broad-1))
        c.dot(m.light,(end,y))
        for x in range(receiver+5,end-4,(7 if kind=="handcannon" else 12)):
            c.line(m.detail,(x,y-broad+1),(x,y+broad-1))
        if kind=="matchlock":
            c.line(INK,(receiver-7,y+2),(receiver-6,y-5),(receiver-1,y-7),(receiver+2,y-5),width=3)
            c.line(BRASS,(receiver-7,y+2),(receiver-6,y-5),(receiver-1,y-6),(receiver+1,y-5))
            c.box(m.middle,(receiver-4,y+2,receiver+2,y+5),edge=INK)
            if tier in (3,4,6) or "carbine" in name:
                c.line(INK,(receiver+4,y+4),(end-6,y+4),width=3)
                c.line(m.detail,(receiver+5,y+4),(end-7,y+4))
                c.line(m.light,(end-6,y-broad),(end-6,y-5))
        elif "mortar" in name or "blunder" in name:
            c.poly(m.shade,(end-8,y-4),(end,y-broad-2),(end,y+broad+2),(end-8,y+5),edge=INK)
            c.line(m.light,(end-6,y-4),(end-1,y-broad-1))
        elif any(word in name for word in ("scattergun","grape","hellfire")):
            c.line(INK,(receiver+2,y+1),(end-3,y+1))
            c.line(m.light,(receiver+2,y+broad-2),(end-5,y+broad-2))
    c.dot(WOOD_LIGHT,(gx,22))
    return hand,(tx,ty)


def _bow(c, kind, tier, name, m, released, amount):
    long = kind == "longbow"
    limb_tip = 6 if long else 8
    margin = (3 if long else 7) + (1 if tier==4 else 0)
    bow = ((limb_tip,margin),(limb_tip+5,margin+3),(17,13),(21,19),(22,22),
           (21,25),(17,31),(limb_tip+5,42-margin),(limb_tip,44-margin))
    if tier in (2, 4, 6):
        bow = ((limb_tip-2,margin),(limb_tip+4,margin+2),(18,13),(21,18),(22,22),
               (21,26),(18,31),(limb_tip+4,42-margin),(limb_tip-2,44-margin))
    bow_x = round(limb_tip * (1-amount))
    nock = (limb_tip if released else bow_x,22)
    c.line("#a99da7",bow[0],nock,bow[-1])
    c.line(INK,*bow,width=5)
    c.line(m.middle,*bow,width=3)
    c.line(m.light,*bow[:5])
    c.line(m.shade,*bow[4:],width=2)
    c.dot(m.detail,bow[0],bow[-1])
    for index in (2,6):
        x,y=bow[index]
        c.line(m.detail,(x-2,y+2),(x+2,y-2),width=2)
        if tier>=3:
            c.poly(m.shade,(x-1,y),(x+5,y-3),(x+3,y+2),(x+1,y+4),edge=INK)
            c.dot(m.light,(x+3,y-1))
        if "bone" in name:
            c.line(m.light,(x-1,y),(x+5,y-3),(x+7,y-2),width=2)
        elif "valkyrie" in name or "starfall" in name:
            for step in range(3):
                c.line(m.detail,(x+step,y+step),(x+5+step,y-4+step))
        elif "spider" in name or "void" in name:
            c.line(INK,(x,y),(x-4,y-2),(x-5,y+2),width=3)
            c.line(m.detail,(x,y),(x-4,y-2),(x-5,y+2))
    _bind(c,20,24,color=LEATHER,trim=m.detail)
    if not released:
        c.line("#d9b583",nock,(50,22))
        c.line(m.detail,nock,(nock[0]+5,22),width=2)
        c.poly("#ecddbb",(47,19),(52,22),(47,24))
        c.dot("#fff2d2",(52,22))
    return (11,11),(26,11)


def _haft(c, end, y=22, start=3):
    c.line(INK,(start,y),(end,y),width=7)
    c.line(OAK,(start+1,y),(end-1,y),width=5)
    c.line(WOOD_LIGHT,(start+2,y-1),(end-1,y-1))
    c.line(LEATHER,(start+1,y+2),(end-1,y+2))
    c.box(BRASS,(start,y-2,start+3,y+2),edge=INK)


def _pole(c, kind,tier,name,m):
    haft_end = 48 if kind=="spear" else 45
    _haft(c,haft_end)
    _bind(c,17,28,color=LEATHER,trim=m.detail)
    c.box(m.shade,(haft_end-9,18,haft_end,26),edge=INK)
    c.line(m.detail,(haft_end-7,19),(haft_end-2,19))
    if kind=="spear":
        end = 56
        if any(tag in name for tag in ("halberd","pike")) or tier==2:
            c.poly(m.shade,(43,20),(44,12),(38,8),(45,7),(52,12),(53,19),(50,23),edge=INK)
            c.line(m.light,(39,8),(45,8),(49,10),(51,15))
            c.line(m.middle,(43,19),(47,13),(50,17))
        c.poly(m.shade,(44,19),(49,15),(end,22),(49,28),(44,24),edge=INK)
        c.poly(m.middle,(45,20),(49,17),(end-1,22),(49,26))
        c.line(m.light,(46,20),(49,17),(end,22))
        if tier==6:
            c.poly("#a34d58",(44,24),(42,33),(36,36),(38,30),(34,29),(42,23),edge=INK)
            c.line("#e6917e",(43,25),(40,30),(37,33))
        elif "silver" in name:
            c.poly(m.middle,(43,19),(46,12),(49,15),(48,19))
            c.poly(m.middle,(43,24),(47,29),(49,28),(48,25))
            c.dot(m.light,(46,13),(47,29))
        return (11,11),(28,11)
    end = 54
    if "scepter" in name:
        c.poly(m.shade,(42,21),(49,12),(51,7),(54,12),(59,20),(54,27),(51,32),(48,27),edge=INK)
        c.poly(m.middle,(46,21),(50,13),(57,20),(52,27),(50,29))
        c.poly(m.detail,(48,21),(51,15),(54,20),(51,25))
        c.line(m.light,(47,20),(51,13),(55,19))
        c.line(m.middle,(41,17),(44,14),(46,11))
        c.dot(LAMP,(51,19))
        return (11,11),(27,11)
    c.poly(m.shade,(45,15),(50,9),(56,13),(57,21),(54,28),(47,30),(43,24),edge=INK)
    c.poly(m.middle,(46,15),(50,11),(54,14),(54,23),(49,27),(45,24))
    c.poly(m.detail,(48,15),(53,13),(56,19),(52,25),(47,22),edge=INK)
    c.line(m.light,(48,21),(50,16),(53,15),(55,19))
    c.dot(LAMP,(51,17),(53,19))
    c.line(m.middle,(40,16),(44,14),(46,10))
    c.dot(m.light,(end,22))
    return (11,11),(27,11)


def _weighted(c, kind,tier,name,m):
    massive = tier>=4
    _haft(c,43)
    _bind(c,6,18,color=LEATHER,trim=m.detail)
    c.box(m.shade,(38,18,45,26),edge=INK)
    c.line(m.light,(40,19),(43,19))
    if kind=="mace":
        if tier in (2,3,5) or "morning" in name:
            for points in (((45,16),(46,9),(50,16)),((50,17),(57,14),(55,21)),
                           ((50,25),(58,29),(49,29)),((43,26),(44,33),(48,27))):
                c.poly(m.middle,*points,edge=INK)
            c.oval(m.shade,(41,15,53,28),edge=INK)
            c.oval(m.middle,(43,17,51,25))
            c.line(m.light,(43,20),(46,17),(49,17))
            c.dot(m.detail,(52,22))
        else:
            span=10 if massive else 7
            c.poly(m.shade,(43,20-span),(50,19-span),(55,21-span),(55,23+span),
                   (50,25+span),(43,23+span),(42,22),edge=INK)
            c.poly(m.middle,(44,21-span),(50,20-span),(53,22-span),
                   (53,22+span),(49,23+span),(44,22+span))
            c.line(m.light,(45,21-span),(50,20-span),(53,22-span))
            for y in (17,24):
                c.line(m.detail,(44,y),(52,y))
            c.dot(m.light,(54,22))
        return (5,11),(26,11)
    if kind=="pick":
        c.poly(m.shade,(35,14),(38,10),(45,11),(51,15),(56,24),(54,28),(49,21),
               (44,18),(41,18),(34,22),(29,23),(30,19),edge=INK)
        c.poly(m.middle,(32,20),(39,12),(45,13),(51,17),(54,24),(49,20),(44,16),(40,16))
        c.line(m.light,(34,18),(39,13),(45,13),(51,17),(55,25))
        c.line(m.detail,(38,15),(42,14),(45,15))
        c.dot(m.light,(54,26))
        return (5,11),(27,13)
    double = tier in (2,5,6)
    curve = 2 if "hatchet" in name else 0
    c.poly(m.shade,(40,18),(43,16),(49,13),(55,12+curve),(57,20),(56,31),
           (52,37-curve),(49,36),(46,31),(42,28),(40,26),edge=INK)
    c.poly(m.middle,(43,19),(49,16),(54,14+curve),(55,21),(54,29),(52,34-curve),
           (49,32),(48,28),(42,25))
    c.line(m.light,(54,14+curve),(56,20),(55,29),(52,35-curve))
    c.line(m.detail,(45,22),(49,20),(51,20))
    if double:
        c.poly(m.shade,(42,20),(38,16),(34,9),(38,6),(44,7),(51,10),(49,14),(45,16),edge=INK)
        c.poly(m.middle,(37,10),(39,8),(44,9),(48,10),(47,13),(42,15))
        c.line(m.light,(35,9),(39,7),(44,8),(48,9))
        c.dot(m.detail,(43,12))
    c.dot(m.light,(56,22))
    return (5,11),(28,11)


def _shield(c,tier,name,m):
    if tier == 1:
        c.oval(m.shade,(5,8,29,36),edge=INK)
        c.oval(m.middle,(8,11,26,33),edge=LEATHER)
        for x in (11,16,21):
            c.line(LEATHER,(x,13),(x,30))
        c.oval(GILT.middle,(13,18,21,26),edge=INK)
        c.dot(GILT.light,(16,20))
        c.line(m.light,(8,18),(11,12),(17,10),(21,11))
        c.dot(LAMP,(9,23),(16,31),(23,24))
        return (8,11),(13,11)
    if "tower" in name or tier==5:
        c.poly("#633943",(6,8),(10,5),(25,5),(30,8),(28,35),(25,41),(10,41),(6,36),edge=INK)
        c.poly(m.shade,(8,9),(12,7),(25,7),(28,10),(26,35),(24,38),(11,38),(8,35),edge=m.light)
        for x in (12,16,20,24):
            c.line("#a35f64",(x,12),(x,35))
        c.line(m.detail,(9,17),(26,17),width=2)
        c.line(m.detail,(9,29),(25,29),width=2)
        c.box(GILT.middle,(14,21,20,26),edge=INK)
        c.dot(LAMP,(16,21),(11,11),(24,35))
        return (8,11),(13,11)
    else:
        rim=((4,10),(10,7),(17,5),(24,7),(31,10),(30,27),(24,35),(17,42),(10,36),(5,27))
    c.poly(m.shade,*rim,edge=INK)
    c.poly(m.middle,(7,12),(17,8),(28,12),(27,25),(22,33),(17,37),(10,32),(8,25),edge=m.light)
    c.poly(m.shade,(8,13),(17,10),(17,34),(11,30),(9,24))
    c.line(m.light,(17,11),(17,33))
    if tier>=4:
        c.poly(m.detail,(11,17),(16,18),(17,14),(19,18),(25,16),(21,22),(18,23),
               (17,28),(16,24),(12,23))
    else:
        c.line(m.light,(11,16),(14,15),(16,15))
    c.dot(LAMP,(9,13),(25,13),(11,27),(23,27))
    return (8,11),(14,11)


def _chain(c,tier,m):
    _haft(c,39)
    _bind(c,6,18,color=LEATHER,trim=m.detail)
    c.oval(m.middle,(36,18,44,26),edge=INK)
    c.line(m.light,(38,20),(42,19))
    shaft=c.im.copy()
    c.line(INK,(43,22),(45,27),(43,31),(39,35),(35,36),width=4)
    for x,y in ((44,25),(44,29),(41,33),(37,35)):
        c.line(m.light,(x-1,y),(x,y+1))
    c.oval(m.shade,(25,29,38,43),edge=INK)
    c.oval(m.middle,(26,30,36,40))
    c.line(m.light,(27,35),(29,32),(34,32))
    if tier>=2:
        for arm in (((29,32),(28,27),(32,31)),((35,32),(39,29),(37,34)),
                    ((36,37),(41,39),(37,40)),((27,36),(23,34),(25,38))):
            c.poly(m.detail,*arm,edge=INK)
        c.dot(m.light,(28,35),(34,34))
    return (5,11),(21,11),shaft


def frames(kind, tier, item, register=None, released=False, draw_ratio=1.0):
    c = Canvas(60,46)
    name = item or ""
    metal = _material(tier,name)
    shaft = None
    if kind in ("sword","blade","dagger"):
        grip,tip = _blade(c,kind,tier,name,metal)
    elif kind in ("matchlock","crossbow","handcannon"):
        grip,tip = _firearm(c,kind,tier,name,register,metal)
    elif kind in ("shortbow","longbow"):
        grip,tip = _bow(c,kind,tier,name,metal,released,draw_ratio)
    elif kind in ("spear","staff"):
        grip,tip = _pole(c,kind,tier,name,metal)
    elif kind in ("axe","mace","pick"):
        grip,tip = _weighted(c,kind,tier,name,metal)
    elif kind == "shield":
        grip,tip = _shield(c,tier,name,metal)
    else:
        grip,tip,shaft = _chain(c,tier,metal)
    # Gameplay metadata is expressed on the common 30 × 23 grip grid.
    if not (released and kind in ("shortbow","longbow")):
        c.dot(metal.light, (round(tip[0] * 2), round(tip[1] * 2)))
    return HeldFrame(c.im,grip,tip), shaft if shaft is not None else c.im
