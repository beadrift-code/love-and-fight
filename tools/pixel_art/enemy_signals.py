"""Native two-world-pixel cues for committed enemy attacks in the dark mine."""
import math
from PIL import Image, ImageDraw

from .canvas import SPRITES, INK


def star(d, x, y, radius, light):
    d.line((x-radius,y,x+radius,y),fill=light)
    d.line((x,y-radius-1,x,y+radius+1),fill=light)


def shell_point(x, y, rx, ry, angle):
    return round(x+rx*math.cos(angle)), round(y+ry*math.sin(angle))


def queen(d, k, release):
    # Crocheted silk catches between the front legs. The web tears at the knots on release.
    x,y = 25,24
    r = (6,8,10,9)[k] if not release else (10,13,15,16,17,18)[k]
    for i in range(6):
        a = i*math.pi/3-0.26
        tip = shell_point(x,y,r,r*0.72,a)
        node = shell_point(x,y,r*0.56,r*0.40,a)
        next_node = shell_point(x,y,r*0.56,r*0.40,a+math.pi/3)
        knot = shell_point(x,y,r*0.40,r*0.29,a+math.pi/6)
        if not release or k == 0:
            d.line([tip,node,knot,next_node],fill="#b8a4ce")
            if not release and k >= 2: d.line([node,shell_point(x,y,2,2,a)],fill="#8976a2")
        else:
            d.line([tip,shell_point(x,y,r-3,r*0.72-2,a-0.08)],fill="#9789af")
        if not release or k < 4: d.point(tip,fill="#f2def4")
    if (not release and k == 3) or (release and k <= 1): star(d,x,y,2,"#fff0ed")


def colossus(d, k, release):
    # Gills unfold over the cap, then break into rising luminous seeds.
    rx = (5,8,11,13)[k] if not release else (13,15,17,18,19,20)[k]
    cy = 20 - (k if release else 0)
    for i in range(7):
        a = math.pi*(1.08+i*0.14)
        root = shell_point(24,cy,rx*0.37,4,a)
        end = shell_point(24,cy,rx,rx*0.82,a)
        if not release or k < 3:
            bend = (round((root[0]+end[0])/2),root[1]-3)
            d.line([root,bend,end],fill="#60a688",width=2)
            d.line([bend,end],fill="#d5ed98")
        if release:
            x,y = end
            y -= (k+i%3)//2
            d.ellipse((x-1,y-1,x+1,y+1),fill="#80c78a" if k < 4 else "#739a82")
            if k < 4: d.point((x,y-1),fill="#f4ffcb")
    if not release and k >= 2: d.arc((24-rx,cy-rx,24+rx,cy+3),200,338,fill="#daef9d")


def duke(d, k, release):
    # A thorn winds around the hilt. Its hard, straight cut sheds individual petals.
    pink,red,full = "#f69da1","#b45275","#ffecd6"
    if not release:
        x,y = 22,25
        r = 6-k
        for i in range(4):
            a = i*math.pi/2+k*0.4
            p = shell_point(x,y,r+2,r,a)
            q = shell_point(x,y,r,r,a+0.6)
            d.polygon([p,q,shell_point(x,y,1,1,a)],fill=pink if i%2 else red)
        d.line([(10+k,31),(15+k,28),(15+k,26),(x,y)],fill=red)
        if k == 3: star(d,x,y,2,full)
        return
    x,y = 27+k,23
    if k < 4:
        d.polygon([(9+k*2,32),(x-3,23),(42,17+k//2),(x+1,24)],fill=red)
        d.line([(14+k*2,30),(x,23),(42,17+k//2)],fill=full if k < 2 else pink)
        if k <= 1: star(d,x,y,2,full)
    for i in range(5):
        px,py = (17+i*3+k, 29-i*2+(1 if i%2 else -1)*(2+k))
        if k < 5 or i%2:
            d.polygon([(px-2,py),(px,py-2),(px+2,py-2),(px+1,py)],fill=pink if k < 3 else red)


def warden(d, k, release):
    # Separate runes assemble into a vertical oath-blade and fracture at the crossguard.
    gold,pale,violet = "#daa85d","#fff0b9","#bda2de"
    y = 10 if release else 15-k*2
    if not release or k < 3:
        d.polygon([(24,y-5),(26,y),(25,23),(24,26),(23,22)],fill=violet)
        d.line([(24,y-4),(24,21)],fill=pale)
        w = (3+k if not release else 8+k*2)
        d.line([(24-w,19),(22,22),(26,22),(24+w,19)],fill=gold,width=2)
        d.line((24,23,24,27),fill=gold)
        if k in (0,3): star(d,24,y-4,1,pale)
    for i in (-1,1):
        gap = 11-k if not release else 6+k*2
        x,ry = 24+i*gap, 17+(k*2 if release else k)
        d.line([(x-i*2,ry-3),(x+i,ry-1),(x-i,ry+1),(x+i*2,ry+2)],fill=violet if k%2 else gold)
        if release and k < 4: d.point((x+i*2,ry-4),fill=pale)


def knife_cast(d, k, release):
    pale, lilac, plum = "#f4e6e9", "#d0a8d4", "#714e7f"
    if not release:
        # A reverse edge is drawn toward the elbow, with the empty wedge in front of the point.
        x,y=20+k,24-k
        d.polygon([(x-10,y+5),(x-5,y),(x+3,y-2),(x-1,y+2)],fill=plum)
        d.line([(x-8,y+4),(x-2,y),(x+3,y-2)],fill=lilac,width=2)
        if k==3: d.polygon([(23,21),(27,17),(25,22),(21,24)],fill=pale)
    else:
        for i in range(2):
            x,y=24+2*k-i*5,22+i*6
            d.polygon([(x-9+k,y+4),(x-4,y-1),(x+8-k,y-2),(x+2,y+1)],fill=plum)
            if k<4: d.line([(x-4,y),(x+7-k,y-2)],fill=lilac if i else pale)


def iron_cast(d, k, release):
    dark, bronze, gold, white = "#4b4350", "#ae7856", "#f0bc76", "#fff1bb"
    if not release:
        # Upper and lower shutters lift away from a rivet held in the port.
        gap=2+k
        for side in (-1,1):
            y=24+side*gap
            d.polygon([(18,y),(25,y),(29,y-side),(30,y+side*2),(20,y+side*2)],fill=dark)
            d.line([(20,y),(26,y),(29,y-side)],fill=gold,width=2)
            d.point((17,y+side*2),fill=bronze)
        d.polygon([(21,24),(24,22),(28,23),(29,24),(26,26),(23,26)],fill=bronze)
        if k>0: d.line((23,23,27+k,23),fill=white if k==3 else gold)
    else:
        for side in (-1,1):
            x,y=27+k*2,24+side*(2+k)
            d.polygon([(x-7,y),(x-2,y-side*2),(x+5-k,y),(x-2,y+side)],fill=gold if k<3 else bronze)
            if k<3: d.line([(x-4,y),(x+2,y)],fill=white)
        if k<2: d.polygon([(25,24),(32,21),(37,24),(32,26)],fill=white)


def orb_cast(d, k, release):
    wine, rose, cream = "#773952", "#e28096", "#ffe0b2"
    radius=(7+k) if not release else (11+k*2)
    for side in (-1,1):
        x,y=24+side*radius,24+side*(2 if k%2 else 3)
        d.polygon([(x-side*4,y-4),(x,y-3),(x+side*2,y),(x-side,y+4),(x-side*5,y+6),(x-side*2,y)],fill=wine)
        d.line([(x-side*4,y-4),(x,y-2),(x+side,y)],fill=rose,width=2)
    if not release:
        r=3+k
        d.ellipse((24-r,24-r,24+r,24+r),fill="#592d49",outline=rose)
        d.polygon([(22,24),(24,24-r+1),(26,24),(24,24+r-1)],fill=cream)
    elif k<3:
        d.line([(17-k,23-k),(21,20-k),(24,20-k)],fill=cream)


def blink_seam(d, k):
    # The projected hood sits at the future feet, already visibly facing the threatened side.
    violet,lit="#9d78ae","#e5c9e4"
    gap=(11,9,7,5)[k]
    for side in (-1,1):
        x=24+side*gap
        d.polygon([(x-side*4,23),(x,20),(x+side*3,14+k),(x+side*4,20),(x+side,24)],fill="#58425f")
        d.line([(x-side*3,23),(x+side,20),(x+side*3,15+k)],fill=violet,width=2)
    if k>=1:
        d.polygon([(18,22),(20,17),(23,14),(27,16),(29,19),(25,22)],fill="#533d5d")
        d.line([(20,18),(23,15),(26,16)],fill=violet)
        d.line((25,19,28,18),fill=lit)
    d.line([(15,24),(19,24),(21,23)],fill=lit)


def mend_mark(d, k):
    mint, pale="#78c9aa","#e0f5bf"
    spread=6-k
    for side in (-1,1):
        x=24+side*spread
        d.polygon([(x-side,26),(x+side*3,23),(x+side*4,19),(x,20),(x-side*2,23)],fill="#437d73")
        d.line([(x,24),(x+side*2,21)],fill=mint,width=2)
    d.polygon([(24,17-k),(26,21-k),(24,23-k),(22,21-k)],fill=pale)


def wing_pressure(d, k, release):
    for side in (-1,1):
        x=(19-k*2) if release else 24
        radius=8+k if not release else 6+k
        y=24+side*radius
        d.polygon([(x-6,y+side*2),(x-2,y-side*3),(x+4,y-side*4),(x,y),(x-3,y)],fill="#865879")
        if k<4: d.line([(x-6,y+side*2),(x-2,y-side*2),(x+2,y-side*3)],fill="#e1b5cc")


def gel_pressure(d, k, release):
    for side in (-1,1):
        x=24+side*((5+k*2) if not release else (7+k*2))
        y=24-(round(math.sin((k+1)*math.pi/7)*8) if release else 1)
        d.ellipse((x-3,y-2,x+3,y+1),fill="#548a87")
        d.line((x-2,y-1,x,y-2),fill="#c6ead4")
        if release: d.point((x+side*3,y-3),fill="#9bccb9")


def common_release(d, k, group):
    if group == "wing":
        for n in range(3):
            x,y = 23-k*2-n*2, 19+n*4
            d.line([(x+5,y),(x,y+1),(x-3,y-1)],fill=("#d4bddc" if k < 3 else "#857694"))
    elif group == "pounce":
        for side in (-1,1):
            x = 24+side*(4+2*k)
            d.line([(x-side*3,22),(x,21-k),(x+side*2,22-k)],fill=("#d6bd97" if k < 3 else "#8e7973"))
            d.point((x+side*3,20-k),fill="#ae957f")
    elif group == "sight":
        for side in (-1,1):
            d.line([(23+k,24+side*6),(27+k,24+side*3),(26+k,24+side)],fill=("#eecaa5" if k < 3 else "#9b8287"))
        if k < 2: d.line((25,24,36,24),fill="#ffecc7")
    elif group == "bone":
        for i in range(3):
            x,y = 25+i*2+k*2,21+i*3+(i-1)*k
            d.line([(x-4,y+1),(x,y)],fill=("#e5c9a1" if k < 3 else "#8c7e82"))
    elif group == "ember":
        for i in range(5):
            x,y = 22+i*2+k*(1+i%2),24+(i-2)*(2+k)-k
            d.polygon([(x-2,y+2),(x-1,y-1),(x+1,y-2),(x+1,y)],fill=("#f8b76d" if k < 3 else "#aa6955"))
            if k < 2: d.point((x,y-1),fill="#fff2ba")
    elif group == "shadow":
        for i in range(3):
            x,y = 20+i*2+k,24+i*3-3
            d.line([(x-5,y+2),(x+8-k,y-2)],fill=("#e8bbde" if k < 2 else "#966a9a"))
    elif group == "iron":
        for side in (-1,1):
            x,y = 25+k*2,24+side*(3+k)
            d.line([(x-4,y+side*3),(x,y),(x+1,24+side*2)],fill=("#e2cb9d" if k < 3 else "#8f8592"))
    elif group == "orb":
        for i in range(3):
            a = i*math.tau/3+k*0.33
            x,y = shell_point(24,24,4+k*2,4+k*2,a)
            d.polygon([(x-2,y),(x,y-2),(x+2,y),(x,y+2)],fill=("#e7b7dc" if k < 3 else "#9e78a6"))
    elif group == "bomb":
        for n in range(3):
            x,y=26+k*2+n*3,21-k-n*2
            d.rectangle((x,y,x+1,y+1),fill="#ffcb88" if n==1 else "#bc6d52")
    elif group == "gel":
        for n in range(4):
            x=24+(-1 if n%2 else 1)*(3+k*2+n)
            y=24-round(math.sin((k+1)*math.pi/7)*(4+n))
            d.ellipse((x-2,y-1,x+2,y+2),fill="#537c8b")
            d.point((x-1,y-1),fill="#b5e4d9")
    elif group == "jaw":
        for side in (-1,1):
            x,y=24+side*(4+k*2),24-k
            d.polygon([(x-2,y),(x+2,y-2),(x+1,y+3)],fill="#efcc91")
            d.point((x+side*3,y+1),fill="#a2785b")


def flourishes():
    # Four pre-release keys and six release keys share a registered muzzle/foot origin.
    bosses = (queen,colossus,duke,warden)
    small = ("wing","pounce","sight","bone","ember","shadow","iron","orb","bomb","gel","jaw")
    special={"shadow":knife_cast,"iron":iron_cast,"orb":orb_cast,"wing":wing_pressure,"gel":gel_pressure}
    sheet = Image.new("RGBA",(48*10,48*(len(bosses)+len(small)+2)))
    for row in range(len(bosses)+len(small)):
        for key in range(10):
            tile = Image.new("RGBA",(48,48))
            d = ImageDraw.Draw(tile)
            if row < len(bosses): bosses[row](d, key if key < 4 else key-4, key >= 4)
            elif small[row-len(bosses)] in special:
                special[small[row-len(bosses)]](d,key if key<4 else key-4,key>=4)
            elif key >= 4: common_release(d,key-4,small[row-len(bosses)])
            sheet.paste(tile,(key*48,row*48))
    for row,paint in enumerate((blink_seam,mend_mark),len(bosses)+len(small)):
        for key in range(4):
            tile=Image.new("RGBA",(48,48))
            paint(ImageDraw.Draw(tile),key)
            sheet.paste(tile,(key*48,row*48))
    sheet.resize((sheet.width*2,sheet.height*2),Image.Resampling.NEAREST).save(SPRITES.parent/"vfx/enemy_flourish.png")


def build():
    flourishes()
    # Rows match EnemyAttackCue.Mark. The last column is the locked, open shape.
    palette = [
        ("#a46761", "#e8a989"), ("#917d9b", "#e1cad9"), ("#739875", "#d6e3a4"),
        ("#ad644c", "#ffca81"), ("#946588", "#e4b1c9"), ("#ad6173", "#f2c1bc"),
        ("#8e7099", "#dec6e5"), ("#be9458", "#ffeab0"), ("#858397", "#ead7ae"),
        ("#99718f", "#e8bdd9"), ("#998873", "#e5d4ac"), ("#a38bb6", "#ffe7a8"),
    ]
    cell = 15
    sheet = Image.new("RGBA", (cell * 4, cell * len(palette)))
    for row, (mid, light) in enumerate(palette):
        for k in range(4):
            tile = Image.new("RGBA", (cell, cell))
            d = ImageDraw.Draw(tile)
            def stroke(points, color=light):
                d.line(points, fill=INK, width=3)
                d.line(points, fill=color)
            n = 2 + k
            if row == 0:  # Two half-brackets close on the bolt axis.
                stroke([(5-k//2,7-n),(7,6),(5-k//2,7+n)], mid)
                stroke([(9,5),(11,7),(9,9)])
            elif row == 1:
                stroke([(7-n,7),(7,7-n),(7+n,7),(7,7+n),(7-n,7)], mid)
                stroke([(7,5),(9,7),(7,9)])
            elif row == 2:
                for x,y in [(4,8),(8,5),(10,9)]:
                    d.ellipse((x-1,y-1-k//2,x+1+k//2,y+1), fill=mid, outline=INK)
                    d.point((x,y-1), fill=light)
            elif row == 3:
                stroke([(3,10),(6,9),(8+k,6)], mid)
                stroke([(7,10),(10,9),(12,7)])
                d.point((8,6-k), fill=light)
            elif row == 4:
                stroke([(3,10),(6,9),(9+k,4)])
                stroke([(5,7),(7,9)], mid)
            elif row == 5:
                stroke([(5,4-k//2),(8,5),(10,7),(9,9),(5,10+k//2)], mid)
                stroke([(8,5),(10,7),(9,9)])
            elif row == 6:
                stroke([(4,10+k//2),(7,7),(9,3)], mid)
                stroke([(7,11),(9,8),(11,5-k//2)])
            elif row == 7:
                stroke([(8,2),(5,7),(9,6),(6,10+k)])
            elif row == 8:
                stroke([(4,4),(9,4),(11,7),(9,10),(4,10)], mid)
                stroke([(6,7),(9+k//2,7)])
            elif row == 9:
                stroke([(4,8),(4,5),(7,3),(10,5)], mid)
                stroke([(10,6),(10,9),(7,11),(5,10)])
                d.point((7,7),fill=light)
            elif row == 10:
                stroke([(2,10),(5,8),(6+k//2,5)], mid)
                stroke([(8,11),(10,10),(12,8)])
            else:
                stroke([(4,4),(7,7),(4,10)],mid)
                stroke([(3,7),(9+k,7)])
                d.point((6,5), fill=light)
            sheet.paste(tile, (k*cell,row*cell))
    sheet.resize((sheet.width*2,sheet.height*2),Image.Resampling.NEAREST).save(SPRITES.parent/"vfx"/"enemy_cast_marks.png")
