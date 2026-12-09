"""Counter portraits and four in-world trade gestures on a 24-pixel grid."""
from pathlib import Path
from PIL import Image
from .canvas import Canvas, INK, MID, PARCH, BRASS, GOLD, OAK, WALNUT, SILVER, IRON, strip, save


def stamp(c, x, y, rows, palette):
    for dy, row in enumerate(rows):
        for dx, code in enumerate(row):
            if code != ".": c.dot(palette[code], (x + dx, y + dy))


def merchant(kind, f):
    c = Canvas(24, 24)
    lift = (0, 0, -1, 0)[f]
    skin, shade, light = "#c38b67", "#955f53", "#f3be88"
    c.box(INK, (7, 17, 11, 23)); c.box(INK, (13, 17, 16, 23))
    c.line("#646070", (8,18), (9,21)); c.line("#8b7373",(14,18),(14,21))
    c.line("#835e4e",(7,22),(10,22)); c.line("#b58763",(14,22),(17,22))
    if kind == "smith":
        c.poly("#805344",(4,11),(9,8),(14,9),(18,11),(19,14),(16,15),(17,21),(13,22),(7,21),(5,17),(3,15),edge=INK)
        c.poly("#bbad93",(4,11),(8,10),(9,13),(7,16),(3,15),edge="#705858")
        c.line("#e1ccb0",(4,12),(7,11)); c.line("#c99d75",(3,16),(4,18),(7,18),width=2)
        c.poly("#935746",(9,11),(13,11),(15,13),(15,20),(12,21),(7,20),edge="#503b42")
        c.line("#bc7954",(8,17),(13,18)); c.line("#664349",(8,19),(13,20))
        c.line("#e6a768",(9,10),(9,13)); c.dot(GOLD,(9,13),(14,13),(9,18))
        p={"k":INK,"a":"#665653","s":"#8f7c70","l":"#c8b298","r":"#795048","m":skin,"e":light,"b":"#cca064","g":"#fae1a1","h":"#524453"}
        stamp(c,6,1+lift,["...kkakkk","..aslssask",".kbsbbbbbb",".kabghgbgk","kslaaaarrk",
            ".sllreeemk",".ksrmkermm","..asmmreem","..lsaslsa.","..kallslk.","...kaask.."],p)
        c.line("#813e4c",(8,11+lift),(12,12+lift),(15,10+lift),width=2);c.dot("#da8070",(10,11+lift),(14,11+lift))
        hand=[(16,15),(17,12),(16,10),(18,16)][f]
        head=[(20,10),(20,7),(18,4),(21,12)][f]
        c.line(INK,(14,12+lift),hand,width=4); c.line(skin,(15,12+lift),hand,width=2)
        c.line(WALNUT,(hand[0]-1,hand[1]+2),head,width=2)
        x,y=head;c.poly("#677582",(x-3,y),(x-2,y-2),(x+2,y-1),(x+2,y+2),(x+1,y+3),(x-3,y+1),edge=INK)
        c.line("#c8cacf",(x-2,y-1),(x+1,y));c.dot(light,hand)
    elif kind == "alchemy":
        c.poly("#294d4e",(7,7),(13,8),(17,11),(16,15),(19,22),(14,21),(10,23),(7,21),(3,22),(6,15),edge=INK)
        c.poly("#46706a",(8,10),(11,11),(10,15),(7,20),(6,20));c.line("#a58e61",(8,12),(8,15),(6,19))
        c.line("#5e8480",(13,15),(15,20));c.line("#844f4e",(8,17),(12,17));c.dot(GOLD,(11,17))
        p={"k":INK,"d":"#25383c","h":"#355755","u":"#587a6a","b":"#aa8d61","s":"#aca5aa","l":"#e2d8c2","r":"#9f847b","m":"#d3b59c","e":"#efcfaa","g":"#7bb385","j":"#cee6a3"}
        stamp(c,4,1+lift,[".....kddkk.","...kdhuuhdk","..dhuhbbhhk",".khuhbhdslh",
            ".dhhddlsrmm","dhhddslmekm","dhdkslsmgjg",".dkksslrmge","..ksslkrmm.","...kslk.r.."],p)
        hand=[(16,14),(17,13),(17,11),(16,13)][f]
        c.line(INK,(12,12+lift),(14,15),hand,width=3);c.line("#597271",(12,12+lift),(14,15),hand);c.dot(light,hand)
        x,y=hand[0]+2,hand[1]-2
        c.line(BRASS,(x,y-3),(x+1,y-3));c.poly("#314c4b",(x,y-2),(x+1,y-2),(x+1,y),(x+3,y+1),(x+2,y+4),(x-2,y+4),(x-3,y+1),(x,y),edge=INK)
        c.line("#80bf8c",(x-1,y+2),(x+1,y+2));c.dot("#e3f0b9",(x-1,y+1))
    else:
        c.poly("#88536a",(7,9),(14,8),(17,11),(16,16),(18,21),(13,22),(7,21),(5,19),(6,15),(4,13),edge=INK)
        c.poly("#a39391",(6,10),(9,10),(9,13),(7,16),(4,13),edge="#71565d")
        c.line("#debe9e",(5,12),(7,11));c.line("#ad7581",(10,12),(10,16),(8,19))
        c.line("#c6a065",(11,9),(12,13),(15,17));c.dot("#f2d292",(12,12),(13,15),(15,16))
        c.line("#664052",(10,18),(15,18));c.dot(GOLD,(12,18))
        p={"k":INK,"d":"#533843","a":"#754956","h":"#975b62","v":"#9c6481","b":"#b98864","g":"#edcc87","r":shade,"m":skin,"e":light}
        stamp(c,3,1+lift,["..dakk..aa..","kdhhhdkahhak","khvavahhhadh","dhhaahbvhdad",
            ".dhdadvrrmmk","..kaavmmeer.","...dhhmkermm","....drmmeeem","....kggrmrm.",".....k..rr.."],p)
        c.line(GOLD,(4,6+lift),(8,1+lift)); c.dot(PARCH,(8,1+lift))
        end=[(17,15),(17,14),(18,12),(18,14)][f]
        c.line(INK,(12,12+lift),(14,15),end,width=3);c.line("#c7aca1",(13,12+lift),(14,14),end)
        x,y=end;c.line("#c49465",(x-2,y+1),(x+3,y-4),width=2);c.line(GOLD,(x+2,y-3),(x+4,y-1))
        c.dot(light,(x,y),(x-1,y+1))
    return c.im


def build():
    source = Image.open(Path(__file__).parent / "masters/merchants.png")
    save(source, "portraits/market_merchants.png")
    for kind, file in [("smith","npc_smith"),("alchemy","npc_alchemist"),("furniture","npc_carpenter")]:
        save(strip([merchant(kind, f) for f in range(4)]), "characters/" + file + ".png")
