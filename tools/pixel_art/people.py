"""Native world sprites. Faces, clothing and held props move on the same two-pixel grid."""
from pathlib import Path
from PIL import Image
from .canvas import Canvas, INK, BRASS, GOLD, PARCH, SILVER, WALNUT

ORDER = ("smith", "alchemy", "furniture", "vivian", "arachne", "luna", "ignis", "celine", "hunter")
SHEET = Image.open(Path(__file__).parent / "masters/town_people.png").convert("RGBA")
# Sleeve shade, sleeve light, hand, fingertip.
ARMS = {
    "smith": ("#88716b", "#e7c49b", "#c98b69", "#f4c294"),
    "alchemy": ("#294745", "#638379", "#d2ada0", "#f6dbc1"),
    "furniture": ("#77596d", "#c697a3", "#d19477", "#f5c099"),
    "vivian": ("#703449", "#b95c6a", "#deb3aa", "#ffddc4"),
    "arachne": ("#54364f", "#a17891", "#ae745d", "#ebb38b"),
    "luna": ("#528f93", "#b9e1ce", "#8fc7bf", "#d9edcf"),
    "ignis": ("#78424b", "#c78a62", "#c48661", "#f2bf88"),
    "celine": ("#595068", "#aa9db9", "#c5adad", "#f0dad0"),
}


def base(kind):
    left = ORDER.index(kind) * 24
    return SHEET.crop((left, 0, left + 24, 24))


def pose(kind, bob=0, stride=0, reach=None):
    src = base(kind)
    c = Canvas(24,24)
    # Keep the foot line fixed. The hem follows the leading foot and the two boots travel separately.
    for x0, x1, offset in ((0,12,-stride), (12,24,stride)):
        c.paste(src.crop((x0,18,x1,24)), (x0+offset,18))
    c.paste(src.crop((0,9,24,19)), (0,9))
    c.paste(src.crop((0,0,24,10)), (0,bob))
    if reach is not None:
        shoulder, elbow, hand = reach
        sleeve, seam, skin, light = ARMS[kind]
        # The far hand stays by the body. Remove the near hand that belongs to the standing pose.
        c.d.rectangle((17,13,19,17),fill=(0,0,0,0))
        c.line(INK,shoulder,elbow,hand,width=4)
        c.line(sleeve,shoulder,elbow,width=3)
        c.line(seam,(shoulder[0],shoulder[1]-1),(elbow[0],elbow[1]-1))
        c.line(skin,elbow,hand,width=2)
        c.dot(light,hand)
    return c


def merchant(kind, frame):
    bob = int(frame == 1)
    if kind == "smith":
        hand = ((17,16),(18,12),(17,10),(19,16))[frame]
        c = pose(kind,bob,reach=((16,11+bob),(16,14),hand))
        x,y = hand
        c.line(WALNUT,(x-1,y+2),(x+3,y-5),width=2)
        c.poly("#65717d",(x,y-5),(x+1,y-7),(x+5,y-5),(x+4,y-2),edge=INK)
        c.line("#c4c9bf",(x+1,y-6),(x+4,y-5))
    elif kind == "alchemy":
        hand = ((16,15),(17,14),(17,12),(17,14))[frame]
        c = pose(kind,bob,reach=((15,11+bob),(15,15),hand))
        x,y = hand[0]+3, hand[1]-1
        c.line(BRASS,(x-1,y-4),(x+1,y-4))
        c.poly("#4b8076",(x-1,y-3),(x+1,y-3),(x+1,y-1),(x+3,y+1),(x+2,y+3),(x-2,y+3),(x-3,y+1),(x-1,y-1),edge=INK)
        c.line("#83c796",(x-2,y+1),(x+1,y+1)); c.dot("#def3b7",(x-1,y))
    else:
        hand = ((16,16),(17,14),(18,12),(17,15))[frame]
        c = pose(kind,bob,reach=((15,11+bob),(15,15),hand))
        x,y = hand
        c.line(WALNUT,(x-2,y+3),(x+3,y-4),width=3)
        c.line("#c48d61",(x-1,y+2),(x+3,y-3)); c.line(GOLD,(x+3,y-4),(x+5,y-2))
    return c.im


def resident(kind, frame):
    reach = None
    if frame == 3:
        reach = ((15,11),(16,14),(13,14))
    elif frame == 4:
        reach = ((15,11),(17,13),(21,12))
    c = pose(kind,int(frame==1), (0,-1,2,0,0)[frame], reach)
    if kind == "celine":
        # A silver star lantern hangs from the other hand even while accepting a gift.
        c.line(BRASS,(6,17),(4,15),(2,17))
        c.box("#302e3d",(1,17,6,21)); c.box("#77b1a5",(2,18,5,20))
        c.dot(PARCH,(3,18))
    elif kind == "luna" and frame in (1,3):
        c.dot("#e3f0d7",(9,2),(8,17))
    return c.im
