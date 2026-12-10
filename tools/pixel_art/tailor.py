"""Hunter wardrobe on the same joints and foot anchors as the unarmoured body."""
from .canvas import Canvas, INK, OAK, WALNUT, BRASS, GOLD, SILVER, IRON, MID, ICE, PARCH
from . import hunter

CLOSED_HELMETS = {"helm_t4_inquisitor", "helm_t6_crimson", "helm_t3_bone", "helm_t5_dragon"}

class WearPattern:
    """Draft on the joint grid and ink the garment directly at world resolution."""

    def __init__(self, width=20, height=24):
        self.surface = Canvas(2*width, 2*height)

    def poly(self, color, *points, edge=None):
        self.surface.poly(color, *((2*x,2*y) for x,y in points), edge=edge)

    def line(self, color, *points, width=1):
        self.surface.line(color, *((2*x,2*y) for x,y in points), width=2*width-1)

    def box(self, color, bounds, edge=None):
        x,y,right,bottom = bounds
        self.surface.box(color,(2*x,2*y,2*right+1,2*bottom+1),edge)

    def dot(self, color, *points):
        for x,y in points:
            self.surface.line(color,(2*x,2*y),(2*x+1,2*y))

# Lines are painted at the logical brush size. Gaps in visors, horns and hood openings
# show the hunter's face underneath in every pose.
HELMETS = {
    "helm_t2_steel": (5,0, [
        "....####","..##mllm##",".#mllmssmm#",".#mmmsmsmm#","##sssmsmmm##",
        "#smmmllllmmm#",".#ss##.....#",".#ms#",".###"]),
    "helm_iron_sallet": (4,0, [
        ".....#####","...##mllmm#","..#mlmmsss##",".#mlmmss#gll#",".#mmssmm#gxg#",
        "##ssmmsss#g##","..#ss####..##","..#sms#","...#ss#","....##"]),
    "helm_t4_inquisitor": (4,1, [
        ".....##","....#lg##","...#mllmm#","..#mmsmsmm#",".#mssmsmmml#",
        ".#mmmlllllm#","##ss#####m#",".#ssmll#ms#","..#smmsmms#","...#sm#ms#","....#m###",".....##"]),
    "helm_abyss_crown": (2,0, [
        ".##.....#......#",".#l#...#g#....#g","..#lm##mmm#..#g#","..#mmmmmggm##ms#",
        "...#ssmmmggmmm#","....#mlgmxmgl#","....##ssggms##","....#ms##..#",".....#s#","......#"]),
    "helm_t6_crimson": (1,0, [
        "....####","..##xxmm##",".#xmmsssmx#####","#xx##..#mllmmm#",".##...#mlgssmmm#",
        ".....#mmssmggmml#",".....#mgglllmmms#","......#s#####ss#","......#smg#msms#",".......#xmmssm#","........##mss#","..........###"]),
    "helm_t1_miner": (4,0, [
        "....#####","..##gllgm##",".#ggmmsslg##",".#mgmsss#glg#",".#smssss#lxl#",
        "##gggggmgllg##",".#mss##","..#ss#","...##"]),
    "helm_t2_hood": (2,0, [
        "........###",".....###mll#","...##llmmmsm#",".##lmmmssmmmm#","##smmssssmmssm#",
        ".#ssssssmms##m#","..#ssmmlms#...#","...#smmmms#","...#mssmms#","..#mmsmsmsm#",".#ss##mss##","###...###"]),
    "helm_t3_bone": (2,0, [
        ".##.........##",".#l#.......#l#","..#lm#..###lm#","...#mm##mlmm#","....#mllmllm#",
        "....#lmmlmlmm#","....#ms###s##m#","....#mm##mm##m#",".....#mmllllm#","......#m#mm#m#",".......#.#m#.#","..........#"]),
    "helm_t4_mithril": (3,0, [
        "...#......##","..#l#.....#g","..#ml#....#g#","..#mml#....#g#","...#mmm#####x#",
        "....#mmmlllmm#",".....#lgmxgll#","....##mmsmm##","...#ms##.##","...##"]),
    "helm_t5_dragon": (0,0, [
        "##............##","#l#..........#g#",".#lm#...###.#gm#","..#ll###mmmgmm#",
        "...#mmmmlmlmm#","....##mmmsmmm##",".....#mms#ggmmm#",".....#smmmsllmlm#",
        "....#ms#####mss##","....#s#....#ms#","....##.....##m#",".............#"]),
    "helm_t6_void": (2,0, [
        ".##......#....##",".#l#....#x#..#l#",".#ml#...#m#.#ms#","..#mm#.#ll##ms#",
        "...#ms#mxxmms#","...#mmmmxlmm#","....#sslmlms#","...#ms##s##sm#","...#s#..#..#m#","...##.......#"]),
}
# Dark, middle, light, trim, accent. Metal, cloth, mail and dragon bone each have a value range.
LEATHER=("#4e3936","#976545","#d3a46b",BRASS,PARCH)
STEEL=("#374351","#6d8090","#b8c9c9",BRASS,GOLD)
ASH=("#373749","#646276","#aaa4b2",BRASS,PARCH)
CRIMSON=("#492b43","#964458","#ea9291","#c28b5e","#dd636d")
ASTRAL=("#34465a","#668597","#b6d8ce","#8fabb0","#d4f0d6")
VOID=("#382e50","#6f567d","#b9a1c7","#9391aa","#b9e0d5")
BONE=("#5e4547","#b79578","#ead1a2","#ad785b",PARCH)
MOSS=("#374746","#657765","#afbb91","#977956",PARCH)
LINEN=("#573e41","#a47e68","#ead1a3","#986347","#fff1c8")
CANVAS=("#313044","#62647c","#aca9b4","#8a5b46","#dbba86")
EMBER=("#61363f","#af6044","#eeb474","#e4a24e","#ffdf93")
DEEP_TEAL=("#253d45","#3f706c","#8cb5a0","#8e694e","#e9bc77")
DRESS={
    "helmet":[LEATHER,STEEL,STEEL,ASH,VOID,CRIMSON,EMBER,VOID,BONE,ASTRAL,EMBER,VOID],
    "armor":[LINEN,LEATHER,STEEL,ASH,("#302536","#58465e","#a183ac",IRON,ICE),CRIMSON,
             LEATHER,STEEL,VOID,CRIMSON,ASTRAL,VOID],
    "legs":[CANVAS,STEEL,ASTRAL,ASH,EMBER,CRIMSON,LEATHER,MOSS,VOID,DEEP_TEAL,ASTRAL,VOID],
}


def helmet(c, identity, palette):
    x,y,rows=HELMETS[identity]
    colors=dict(zip("#smlgx",(INK,*palette)))
    if identity in CLOSED_HELMETS:
        c.poly(palette[0],(7,5),(10,3),(14,4),(15,7),(13,10),(9,10),(7,8),edge=INK)
    else:
        hunter.face(c.surface, fitted=True)
    plate = Canvas(40,48)
    for dy, row in enumerate(rows):
        for dx,mark in enumerate(row):
            if mark == ".": continue
            px,py = 2*(x+dx),2*(y+dy)
            plate.box(colors[mark],(px,py,px+1,py+1))
            left = row[dx-1] if dx else "."
            above = rows[dy-1][dx] if dy and dx<len(rows[dy-1]) else "."
            if mark == "#" and above == "." and left == ".":
                plate.dot((0,0,0,0),(px,py))
            elif mark == "m" and above == "l":
                plate.line(palette[2],(px,py),(px+1,py))
            elif mark == "l" and left != "l" and above != "l":
                plate.dot("#ede0c4",(px,py))
    c.surface.paste(plate.im,(0,0))


def chest(c,row):
    s,m,l,g,a=DRESS["armor"][row]
    cloth=row in (0,8,9,10,11)
    if cloth:
        hem={0:17,8:19,9:21,10:18,11:20}[row]
        c.poly(s,(5,10),(9,9),(12,11),(15,9),(15,14),(17,hem-1),(13,hem),(11,17),(8,hem-1),(4,hem),(6,14),edge=INK)
        c.poly(m,(6,11),(8,10),(11,13),(14,11),(13,15),(10,16),(7,14))
        c.line(l,(6,12),(8,11),(10,13))
        if row==0:
            for x in (7,10,13): c.line(s,(x,12),(x-2,14)); c.dot(l,(x,15))
        elif row==8:
            for y in (12,15,17): c.line(m,(5,y),(8,y+1),(11,y-1))
            c.line(l,(13,11),(10,13),(8,17))
        else:
            c.poly(m,(4,9),(5,7),(9,11),(12,12),(16,8),(15,12),(11,15),(7,12),edge=s)
            c.line(g,(5,8),(9,12),(11,13)); c.line(g,(13,17),(15,hem-1))
            if row==11: c.line(g,(5,hem-1),(7,15),(8,13)); c.dot(a,(12,12))
            if row==10: c.poly(l,(3,12),(4,8),(7,10),(8,13),(6,12))
    else:
        wide=2 if row in (3,4,5) else 0
        c.poly(s,(5-wide,11),(7,9),(10,10),(13,10),(15+wide,9),(16,13),(14,15),(15,18),(11,19),(6,18),(7,14),edge=INK)
        c.poly(m,(6,11),(9,10),(12,12),(15,10),(14,14),(11,16),(8,14))
        c.line(l,(6,11),(9,10),(11,12))
        if row==6:
            c.line(g,(7,11),(13,16),width=2); c.dot(l,(11,15))
        elif row==7:
            # A chain hauberk has short sleeves and a scalloped skirt below the belt.
            c.poly(s,(4,10),(7,10),(8,14),(5,15),(3,14),edge=INK)
            c.poly(s,(7,15),(14,15),(15,18),(13,20),(11,19),(9,20),(6,18),edge=INK)
            for y in (12,14,17,18):
                for x in range(7+(y%3),14,3): c.dot(l if y<17 else m,(x,y),(x+1,y+1))
        elif row==2:
            for y in (12,14,16):
                for x in range(7+(y==14),15,3): c.line(l,(x,y),(x+1,y)); c.dot(s,(x+1,y+1))
        else:
            c.poly(m,(2,12),(4,9),(7,8),(10,11),(9,13),(5,13),(3,14),edge=s)
            c.line(l,(3,11),(6,9),(8,10))
            c.line(s,(9,13),(12,14),(15,12))
            if row==4:
                c.poly(m,(2,11),(1,7),(4,9),(6,6),(8,10),(7,12),edge=INK)
                c.line(l,(2,8),(4,10))
            if row==5:
                c.poly(m,(2,12),(1,8),(3,9),(4,6),(7,10),(7,12),edge=INK)
                c.line(g,(2,9),(4,11)); c.dot(l,(4,8))
                c.poly(g,(8,12),(10,13),(12,12),(15,11),(12,15),(10,16),edge=s)
                c.dot(a,(12,13))
    if row == 3:  # Inquisitor brass ridge crossing the layered breastplate.
        c.line(GOLD,(8,11),(11,12),(14,11))
        c.line(BRASS,(11,12),(11,15)); c.dot(PARCH,(10,11))
    if row == 7:  # Chain catches isolated light between rows of dark links.
        for x,y in [(7,12),(10,12),(13,12),(8,14),(11,14)]:
            c.line(s,(x,y),(x+1,y+1)); c.dot(l,(x+1,y))
    c.line(g,(7,16),(13,16)); c.dot(l,(11,16))


def legwear(c,row,stride):
    s,m,l,g,a=DRESS["legs"][row]
    if row == 0:
        hunter.legs(c.surface,stride,gaiters=True)
        return
    plated=row in (1,3,4,5,10)
    for front,(hip,knee,ankle,toe) in enumerate(stride):
        x,y=knee
        color=m if front else s
        c.line(INK,hip,knee,ankle,width=4 if plated else 3)
        c.line(color,hip,knee,ankle,width=3 if plated else 2)
        c.line(s,ankle,toe,width=3); c.line(color,ankle,toe)
        if plated:
            c.poly(color,(x-2,y),(x,y-2),(x+2,y-1),(x+2,y+1),(x,y+2),edge=s)
            c.line(l if front else m,(x-1,y),(x+1,y-1))
            if row==3:
                c.line(s,(ankle[0]-2,ankle[1]-1),(toe[0],toe[1]),width=3)
                c.dot(l,(ankle[0]-2,ankle[1]-2))
            if row==4:
                c.poly(g,(x-2,y),(x-3,y-3),(x,y-1)); c.dot(l,toe)
            if row==5:
                c.poly(m,(x-2,y),(x-3,y-4),(x+1,y-3),(x+2,y),(x,y+2),edge=s)
                c.line(g,(x-2,y-3),(x,y-1)); c.dot(l,toe)
            if row==10: c.line(a,(x-2,y),(x-3,y-2)); c.dot(l,ankle)
        elif row in (7,9,11):
            tail={7:2,9:4,11:5}[row]
            c.poly(m,(x,y),(x-tail,y-3),(x-2,y),(x-tail,y+1),(x,y+2),edge=s)
            c.line(l if front else m,(x-tail+1,y-2),(x-1,y))
            if row==11: c.dot(a,toe)
        else:
            c.line(l if front else m,(x-1,y),(x+1,y))
            if row==2:
                c.box(s,(x-2,y-2,x+2,y)); c.dot(l,(x-1,y-1),(x+1,y))
            elif row==6:
                c.line(m,(ankle[0]-1,ankle[1]-2),(toe[0],toe[1]),width=3)
                c.line(g,(ankle[0]-1,ankle[1]-2),(ankle[0]+1,ankle[1]-1))
            elif row==8:
                c.line(m,(hip[0]-1,hip[1]),(x-2,y+2),(x,y+1))
                c.dot(l,(x-2,y+1))


def arm(row):
    c=WearPattern(10,7); s,m,l,g,a=DRESS["armor"][row]
    heavy=row in (2,3,4,5,7)
    c.poly(s,(0,3),(1,1),(4,0 if heavy else 1),(6,2),(6,3),(9,4),(8,6),(4,5),(1,5),edge=INK)
    c.line(m,(1,3),(3,1 if heavy else 2),(6,3),width=2); c.dot(l,(2,2),(3,1 if heavy else 2))
    if row in (4,5,10,11): c.line(g,(5,3),(4,4)); c.dot(a,(7,4))
    return c.surface.im


def load_carriage(c,slot,tier):
    # Portions actually visible from the side. Keep the face, grip and knees clear.
    if slot=="bag":
        if tier == 2:
            # The delver's rolled blanket and oilcloth pack sit behind the scarf.
            bag = c.surface
            bag.poly("#36434e",(2,20),(4,16),(11,15),(15,19),(14,30),(12,35),
                     (5,36),(1,32),edge=INK)
            bag.poly("#556967",(3,22),(7,19),(11,19),(11,28),(9,33),(4,32))
            bag.line("#8a9382",(3,23),(5,21),(8,20))
            bag.poly("#53616a",(1,16),(3,14),(11,14),(14,16),(14,19),(11,21),
                     (3,21),(1,19),edge=INK)
            bag.line("#93a398",(3,16),(5,15),(10,15))
            bag.line("#37414a",(3,18),(4,19),(6,19))
            bag.line("#745444",(8,15),(9,20),(8,29),width=2)
            bag.box("#b18d63",(7,24,10,26)); bag.dot("#534542",(9,25))
            return
        edge=[6,6,5,5,4,4][tier-1]; left=[3,2,1,1,0,0][tier-1]
        shade,body,hi,trim,_=[LINEN,LEATHER,DEEP_TEAL,VOID,EMBER,VOID][tier-1]
        c.poly(shade,(left,11),(left+1,edge+2),(5,edge+1),(7,edge+3),(7,15),(5,18),(left+1,17),edge=INK)
        c.box(body,(left+1,edge+3,5,12)); c.line(hi,(left+1,edge+4),(3,edge+3),(5,edge+3))
        c.line(trim,(left+1,13),(5,13)); c.dot(GOLD,(4,13))
        if tier>=3: c.box(body,(left,14,3,16),INK)
        if tier in (2,5): c.box(body,(left,edge,6,edge+3),INK); c.line(hi,(left+1,edge+1),(4,edge+1))
        if tier==6: c.line(ICE,(1,10),(3,8),(5,10),(3,12),(1,10))
    else:
        if tier == 1:
            rig = c.surface
            rig.poly("#654b45",(13,23),(15,22),(26,29),(26,31),(23,30),edge=INK)
            rig.line("#b5906b",(15,23),(19,25))
            rig.poly("#765348",(21,29),(26,28),(29,29),(28,34),(24,35),(21,33),edge=INK)
            rig.line("#b18661",(22,30),(26,29),(28,30))
            rig.dot("#d4ad79",(25,32))
            return
        c.line(WALNUT,(7,10),(13,15),width=2); c.line(BRASS,(7,10),(12,14))
        for x in ([11] if tier==1 else ([8,12] if tier<4 else [6,10,14])):
            c.box(OAK if tier<=3 else MID,(x,14,x+2,17),INK); c.dot(BRASS if tier<5 else SILVER,(x+1,15))
