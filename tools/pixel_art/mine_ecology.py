"""Original masters. Run python3 -m tools.pixel_art.mine_ecology from the project root."""
from .canvas import Canvas, INK, MID, IRON, SILVER, PARCH, GOLD, BRASS, OAK, WALNUT, WINE, ROSE, ICE, save, strip

# All outlines and light accents snap to the same grid as the bestiary.
BONE, WHITE, MOSS, MINT = "#abaa95", "#fff0c9", "#397268", "#abe7bc"
CARBON, RUBY, LILAC, AMBER = "#332738", "#db4258", "#bca0df", "#f99544"
LAV, PLUM, EMBER, TEAL = "#7865a5", "#493f70", "#9d4435", "#367580"
NAMES = ("gland","resin","pinion","silk","ivory","jaw","sac","lens","shade","plate","pact","heart")


def facet(c, x, y, w, h, shadow, flat, light):
    c.poly(shadow,(x-w,y),(x-1,y-h),(x+w,y-1),(x+1,y+h),edge=INK)
    c.poly(flat,(x-w+1,y),(x-1,y-h+2),(x+1,y),(x,y+h-2))
    c.line(light,(x-w+1,y),(x-1,y-h+2),(x+1,y-2))
    c.dot(WHITE,(x-2,y-1))


def bottle(c, a, b, glint):
    c.oval(MID,(4,7,19,21),INK)
    c.oval(a,(6,9,17,19),SILVER)
    c.poly(b,(7,14),(10,15),(16,12),(16,16),(14,18),(9,18),(7,16))
    c.line(glint,(7,14),(10,15),(16,12))
    c.box(MID,(8,3,15,10),INK)
    c.box(BRASS,(9,2,14,6),INK)
    c.box(GOLD,(7,6,16,8),WALNUT)
    c.line(WHITE,(7,13),(7,11),(9,10))
    c.dot(glint,(14,11),(12,13),(9,17))
    c.line(WHITE,(8,6),(11,6))


def gear(c,x,y):
    for a,b in [(-2,-9),(5,-7),(7,-2),(5,4),(-2,6),(-8,4),(-10,-2),(-8,-7)]:
        c.box(BRASS,(x+a,y+b,x+a+4,y+b+3),INK)
        c.line(GOLD,(x+a+1,y+b+1),(x+a+2,y+b+1))
    for r,col in [(8,WALNUT),(7,BRASS),(5,GOLD),(4,INK),(2,MID)]:
        c.oval(col,(x-r,y-r,x+r,y+r))
    c.line(WHITE,(x-6,y-3),(x-3,y-6),(x,y-6))


def icon(name):
    c=Canvas(24,24)
    if name=="gland":
        for x,y in [(15,9),(9,14)]:
            c.line(WINE,(x-1,y-4),(x-3,y-8),(x-6,y-7),width=2)
            c.oval(PLUM,(x-6,y-6,x+5,y+6),INK)
            c.oval(LAV,(x-5,y-5,x+3,y+4))
            c.oval(ICE,(x-4,y-4,x+1,y+3))
            c.box(TEAL,(x-2,y-3,x-1,y+2))
            c.dot(WHITE,(x-4,y-1),(x-3,y-2))
    elif name=="resin": bottle(c,MOSS,"#63ae72",MINT)
    elif name=="pinion": gear(c,12,12)
    elif name=="silk":
        c.line(LILAC,(3,20),(8,17),(16,21),(21,18),(18,16))
        c.poly(PLUM,(3,8),(9,2),(19,9),(20,14),(14,20),(8,18),edge=INK)
        for i in range(5):
            x=4+i*2
            c.line(SILVER,(x,9+i*2),(x+5,4+i*2),(x+7,4+i*2),width=2)
            c.line(WHITE,(x+1,8+i*2),(x+4,5+i*2))
        for i in [0,2]: c.line(BRASS,(6,6+i),(15,15+i))
    elif name=="ivory":
        for x,y in [(5,13),(9,19)]:
            c.line(INK,(x,y),(x+9,y-9),width=6)
            c.line(BONE,(x,y),(x+9,y-9),width=4)
            c.line(PARCH,(x-1,y),(x+9,y-10))
            for u,v in [(x,y),(x+9,y-9)]:
                c.oval(BONE,(u-3,v-3,u+3,v+3),INK)
                c.line(WHITE,(u-2,v),(u-1,v-2),(u+1,v-2))
    elif name=="jaw":
        c.poly(WALNUT,(2,6),(19,2),(21,7),(19,18),(5,21),(2,17),edge=INK)
        c.poly(CARBON,(3,7),(20,4),(19,14),(4,18))
        for x in [4,8,12,16]:
            y=8-x//5
            c.poly(GOLD,(x,y),(x+3,y-1),(x+1,y+5),edge=BRASS)
            c.line(WHITE,(x+1,y),(x+1,y+2))
            c.poly(BRASS,(x+1,y+10),(x+3,y+4),(x+4,y+9))
        c.line(GOLD,(3,18),(18,15),(19,17),(5,20))
    elif name=="sac":
        for i in range(4):
            x=6+i*3
            c.line(MOSS,(11,12),(x,16),(x-2,20),(x,21))
        for x,y,r in [(7,10,5),(13,7,5),(16,11,5),(10,13,5)]:
            c.oval(MOSS,(x-r,y-r,x+r,y+r),INK)
            c.oval("#7eae57",(x-r+1,y-r+1,x+2,y+2))
            c.oval(MINT,(x-3,y-3,x-1,y-1))
            c.dot(GOLD,(x+2,y-1),(x,y+2))
    elif name=="lens":
        c.line(INK,(11,12),(19,20),width=6)
        c.line(BRASS,(11,12),(19,20),width=4)
        c.line(GOLD,(12,12),(20,20))
        for r,col in [(9,INK),(8,BRASS),(7,GOLD),(6,PLUM),(5,TEAL),(4,ICE)]:
            c.oval(col,(10-r,10-r,10+r,10+r))
        c.line(WHITE,(6,10),(10,6),(12,6))
        c.line(MOSS,(10,14),(13,11))
    elif name=="shade":
        for x,y,w,h in [(6,14,5,6),(17,12,5,8),(11,12,6,11)]:
            facet(c,x,y,w,h,PLUM,LAV,LILAC)
    elif name=="plate":
        for i in [0,5]:
            c.poly(MID,(2,6+i),(15,2+i),(21,5+i),(18,14+i),(8,17+i),(3,14+i),edge=INK)
            c.poly(IRON,(3,7+i),(14,3+i),(20,5+i),(13,12+i),(5,13+i))
            c.line(SILVER,(4,7+i),(15,4+i),(19,5+i))
            c.line(BRASS,(5,14+i),(8,15+i),(17,13+i))
            for x in (6,15): c.box(GOLD,(x,9+i,x+1,10+i))
        c.line(INK,(11,9),(10,12),(13,13),(9,16))
    elif name=="pact":
        c.poly(BRASS,(4,2),(19,5),(18,12),(20,15),(14,21),(3,18),(5,14),(3,11),edge=INK)
        c.poly(PARCH,(6,4),(17,6),(16,12),(18,15),(14,19),(5,17))
        for i in [0,2,4]: c.line(OAK,(7,7+i),(13-i,8+i))
        c.poly(WINE,(11,15),(10,21),(14,19),(17,22),(16,15))
        c.oval(RUBY,(9,9,18,17),WINE)
        c.line(GOLD,(11,12),(14,15),(16,11))
        c.dot(WHITE,(12,10),(13,10))
    else:
        facet(c,12,12,10,11,EMBER,AMBER,GOLD)
        for i in [0,1]:
            x=3 if i==0 else 20
            d=1 if i==0 else -1
            c.poly(MID,(x,6),(x+d*3,12),(x+d*6,14),(x+d*8,21),(x,16),edge=INK)
            c.line(IRON,(x,9),(x+d*3,14),(x+d*5,15))
        c.line(WHITE,(11,6),(9,11),(13,9),(11,14),width=2)
    return c.im


def nest(index):
    c=Canvas(40,28)
    for u in range(2,38,4):
        y=24-u%3
        c.poly(MID,(u-2,26),(u,y-2),(u+3,y),(u+4,26),edge=INK)
        c.dot(IRON,(u,y-1),(u+1,y-1))
    if index in (0,2,4):
        c.poly(INK,(4,24),(6,7),(12,2),(26,2),(34,9),(36,24))
        for x,y in [(3,18),(4,11),(7,5),(13,1),(20,1),(27,4),(31,10),(32,17)]:
            c.box(MID,(x,y,x+6,y+6),INK)
            c.line(IRON,(x+1,y+4),(x+1,y+1),(x+5,y+1))
        c.line(CARBON,(10,22),(11,8),(27,8),(30,21),width=2)
        for x in [12,17,22,27]: c.line(WALNUT,(x,8),(x,24),width=2)
        c.line(INK,(10,13),(29,13))
    if index==0:
        for x in [9,24]:
            c.line(OAK,(x,21),(x+4,3),width=3)
            c.line(BRASS,(x,19),(x+4,4))
        c.box(WALNUT,(4,4,33,8),INK)
        c.line(OAK,(6,5),(30,5))
        c.line(BRASS,(6,23),(28,14),width=2)
        c.dot(GOLD,(9,6),(29,6),(30,20),(32,20))
    if index==1:
        for x,y in [(2,6),(15,1),(35,3),(38,19),(26,24)]:
            c.line(IRON,(14,16),(x,y))
        for s in [1,2,3]:
            c.line(SILVER,(14-3*s,16-2*s),(14,16-4*s),(14+6*s,16-3*s),(14+6*s,16+s),(14+2*s,16+2*s),(14-3*s,16-2*s))
        for x,y in [(9,19),(22,16),(29,20)]:
            c.oval(IRON,(x-4,y-6,x+4,y+5),INK)
            c.oval(SILVER,(x-3,y-5,x+1,y+3))
            c.line(PARCH,(x-2,y-2),(x+2,y+1),(x,y+3))
    if index==2:
        c.poly(WINE,(15,4),(25,4),(26,19),(23,16),(21,22),(16,16),edge=INK)
        c.line(ROSE,(15,5),(16,13),(18,16))
        c.line(GOLD,(18,9),(20,12),(23,8))
        c.line(BRASS,(9,6),(29,6))
        for x in [8,30]:
            c.box(BRASS,(x,13,x+2,21),INK)
            c.oval(GOLD,(x,10,x+2,13))
    if index==3:
        for x,y,w in [(8,10,6),(28,12,6),(18,5,9),(33,18,4),(11,18,4),(23,16,5)]:
            c.line(PLUM,(x-2,24),(x+1,y+1),width=4)
            c.line(ICE,(x-2,23),(x,y+2))
            c.oval(TEAL,(x-w,y-3,x+w,y+4),INK)
            c.line(MINT,(x-w+1,y+2),(x,y+3),(x+w-1,y+2))
            c.dot(ICE,(x-w//2,y),(x,y-2),(x+2,y-1))
    if index==4:
        for x,y in [(8,18),(31,14),(25,7),(12,9)]:
            facet(c,x,y,4,6,WINE,RUBY,ROSE)
        c.line(AMBER,(12,25),(18,21),(21,23),(24,21),(31,25))
    if index==5:
        for x in range(9,32,5):
            c.line(WALNUT,(x,24),(34-(x-10),18),width=4)
            c.dot(BRASS,(x,22))
        for x,y in [(13,12),(24,10),(17,5)]:
            c.poly(EMBER,(x-5,20),(x-3,14),(x,y),(x+2,14),(x+5,15),(x+5,21),edge=INK)
            c.poly(AMBER,(x-3,19),(x,11),(x,16),(x+3,17),(x+2,21))
            c.line(GOLD,(x-1,19),(x,16),(x+1,20))
    return c.im

def crest(i):
    c=Canvas(24,20)
    if i==0:
        for side in [-1,1]:
            p=lambda x,y:(12+side*x,y)
            c.line(WINE,p(1,11),p(6,8),p(9,2),p(8,10),p(5,14),width=2)
            c.line(RUBY,p(0,7),p(5,5),p(8,2))
            c.dot(ROSE,p(1,8),p(3,7),p(6,5))
        facet(c,12,9,3,5,WINE,RUBY,GOLD)
    if i==1:
        for x,y in [(4,10),(17,11),(20,7),(7,6)]:
            facet(c,x,y,3,6,PLUM,MID,ICE)
    if i==2:
        for k in [0,4,8]:
            c.line(PLUM,(1,17-k),(5,16-k),(10,10-k),(11,8-k),width=2)
            c.line(LILAC,(4,16-k),(8,12-k))
        c.line(LAV,(16,4),(21,8),(18,13),width=2)
    if i==3:
        for x,y in [(6,9),(18,7),(15,4),(8,4)]:
            c.line(MOSS,(12,12),(x,y))
            c.oval(MOSS,(x-3,y-3,x+3,y+2),INK)
            c.line(MINT,(x-2,y),(x+2,y))
            c.dot(GOLD,(x,y-2))
    if i==4:
        for x in [2,15]:
            c.poly(BRASS,(x,6),(x+6,4),(x+6,9),(x+3,13),(x+1,11),edge=INK)
            c.line(GOLD,(x+1,7),(x+5,6),(x+2,9))
        c.line(GOLD,(9,4),(11,2),(13,4))
    if i==5:
        for x in [2,16]:
            c.poly(EMBER,(x,3),(x+5,11),(x+4,14),(x+1,10),edge=INK)
            c.line(AMBER,(x,2),(x+3,9),(x+3,7),(x+6,12))
            c.dot(GOLD,(x+2,7),(x,1))
    return c.im


def inspection(name):
    # Independent 72-unit drawings for inspection. Gleams share the icon palette.
    from math import sin, cos, tau
    c=Canvas(72,72)
    def ring(x,y,r,colors):
        for col in colors:
            c.oval(col,(x-r,y-r,x+r,y+r))
            r-=1
    def gem(x,y,base,light):
        ring(x,y,4,[INK,base,light])
        c.line(WHITE,(x-2,y),(x,y-2))
        c.dot(base,(x+1,y+2))
    if name=="gland":
        for x,y in [(45,31),(28,45)]:
            for col,w in [(INK,6),(WINE,4),(ROSE,1)]:
                c.line(col,(x-1,y-13),(x-9,y-24),(x-18,y-21),(x-19,y-16),width=w)
            c.oval(PLUM,(x-17,y-18,x+16,y+18),INK)
            c.oval(LAV,(x-15,y-16,x+12,y+14),LILAC)
            c.oval(TEAL,(x-13,y-13,x+9,y+12),INK)
            c.oval(ICE,(x-12,y-12,x+6,y+8))
            for i in range(-2,3):
                c.line(TEAL,(x+i*3,y-9+abs(i)*2),(x+i*2-1,y),(x+i*2-2,y+9-abs(i)))
            c.line(WHITE,(x-10,y-2),(x-9,y-5),(x-5,y-9),width=2)
            c.dot(WHITE,(x-9,y+1),(x+2,y-9),(x+7,y+8))
            c.line(ROSE,(x+4,y+15),(x+9,y+10),(x+9,y+5),(x+13,y+1))
    elif name=="resin":
        ring(35,42,23,[INK,MID,IRON,SILVER,TEAL,MOSS])
        c.oval("#63ae72",(18,29,49,57))
        c.poly(MOSS,(15,41),(29,44),(46,36),(54,37),(53,50),(41,59),(33,60),(20,54))
        c.line(MINT,(16,41),(28,44),(45,36),(54,37),width=2)
        c.box(IRON,(24,11,46,28),INK)
        c.box(ICE,(28,13,35,26))
        for i in range(3):
            c.box([OAK,BRASS,GOLD][i],(26+i*2,5+i,44-i*2,16-i),INK if not i else None)
        c.box(BRASS,(21,16,49,22),INK)
        c.line(GOLD,(22,17),(48,17),width=2)
        for j in range(2): c.line(OAK,(24,24+j*3),(46,27+j*3),width=2)
        gem(44,29,WALNUT,GOLD)
        c.line(WHITE,(19,39),(20,34),(24,31),width=3)
        c.line(ICE,(50,54),(53,48))
        for x,y in [(27,49),(32,36),(36,53),(45,44)]:
            ring(x,y,2,[MINT,MOSS])
            c.dot(WHITE,(x-1,y-1))
    elif name in ("pinion","lens"):
        lens=name=="lens"
        x=y=30 if lens else 35
        if lens:
            for w,col in [(16,INK),(12,OAK),(8,BRASS),(3,GOLD)]: c.line(col,(39,39),(61,61),width=w)
            for i in range(43,59,4): c.line(WALNUT,(i+4,i-4),(i-4,i+4),width=2)
            gem(61,61,BRASS,GOLD)
        else:
            for i in range(10):
                a=i*tau/10
                p=[(x+round(cos(a+t)*r),y+round(sin(a+t)*r)) for t,r in [(-.23,21),(-.14,31),(.13,31),(.22,21)]]
                c.poly(BRASS,*p,edge=INK)
                c.line(GOLD,p[1],p[2],width=2)
                c.line(OAK,p[2],p[3],width=2)
        ring(x,y,25,[INK,WALNUT,OAK,BRASS,GOLD,BRASS,INK])
        if lens:
            ring(x,y,18,[PLUM,TEAL,ICE])
            c.poly(TEAL,(x-14,y+7),(x-6,y+10),(x+14,y-9),(x+16,y-3),(x+13,y+8),(x+4,y+16),(x-5,y+16))
            c.line(WHITE,(x-14,y),(x-8,y-10),(x-4,y-12),(x+4,y-12),width=2)
            c.line(MINT,(x-8,y+7),(x+11,y-10))
            c.line(LILAC,(x,y-17),(x+3,y-6),(x+1,y-3),(x+8,y+4))
            c.dot(WHITE,(x-11,y+2),(x-9,y+4),(x-2,y-9))
        else:
            for i in range(6):
                a=i*tau/6
                u,v=x+int(cos(a)*18),y+int(sin(a)*18)
                c.line(OAK,(x,y),(u,v),width=9)
                c.line(BRASS,(x,y),(u,v),width=6)
                gem(u,v,OAK,GOLD)
            ring(x,y,10,[INK,BRASS,GOLD,BRASS,OAK,INK,MID])
            c.box(INK,(32,32,38,38))
        c.line(WHITE,(x-20,y-8),(x-15,y-15),(x-6,y-20))
    elif name=="silk":
        c.line(LILAC,(6,59),(23,51),(44,63),(60,58),(52,49),width=2)
        c.poly(PLUM,(8,23),(25,7),(34,7),(62,31),(61,42),(42,59),(33,58),(9,34),edge=INK)
        for i in range(14):
            x,y=10+i*2,24+i*2
            c.line([IRON,LAV,SILVER][i%3],(x,y+7),(x+3,y),(x+15,y-13),(x+20,y-15),width=3)
            c.line(WHITE,(x+4,y-1),(x+12,y-10))
        for j in (0,3,7):
            c.line(OAK,(16,18+j),(40,39+j),(50,45+j),width=3)
            c.line(GOLD,(16,17+j),(40,38+j),(50,44+j))
        gem(36,39,WINE,RUBY)
    elif name=="ivory":
        for x,y in [(14,37),(27,56)]:
            for col,w in [(INK,16),(IRON,13),(BONE,10),(PARCH,6)]: c.line(col,(x,y),(x+29,y-27),width=w)
            for u,v in [(x,y),(x+29,y-27)]:
                c.oval(BONE,(u-9,v-8,u+10,v+9),INK)
                c.oval(PARCH,(u-8,v-7,u+6,v+5))
                c.line(WHITE,(u-6,v+1),(u-5,v-4),(u,v-6),width=2)
                c.line(IRON,(u+6,v+3),(u+1,v),(u+4,v-3))
                c.dot(OAK,(u-1,v+4),(u+1,v+5))
            c.line(WHITE,(x+4,y-8),(x+19,y-21),width=2)
            c.line(OAK,(x+11,y-14),(x+14,y-12),(x+14,y-8))
    elif name=="jaw":
        c.poly(WALNUT,(6,20),(58,6),(65,14),(61,53),(14,65),(7,57),edge=INK)
        c.poly(CARBON,(9,24),(62,12),(58,46),(12,57))
        for x in range(12,58,10):
            y=24-x//4
            c.poly(BRASS,(x,y),(x+9,y-2),(x+8,y+8),(x+3,y+17),edge=INK)
            c.poly(PARCH,(x+1,y+1),(x+5,y),(x+3,y+13))
            c.line(WHITE,(x+3,y+1),(x+4,y+6))
            c.poly(GOLD,(x+1,y+30),(x+8,y+16),(x+9,y+28),edge=OAK)
            c.line(WHITE,(x+4,y+26),(x+7,y+20))
        for k in (0,38):
            c.line(BRASS,(8,20+k),(60,7+k),width=5)
            c.line(GOLD,(8,19+k),(60,6+k),width=2)
            for n in (15,53): gem(n,22+k-n//4,OAK,GOLD)
    elif name=="sac":
        for x in range(18,53,6):
            c.line(MOSS,(33,35),(x,49),(x-7,60),(x-4,65),width=3)
            c.line(MINT,(x,49),(x-7,60))
        for x,y in [(20,28),(39,20),(50,34),(29,39)]:
            ring(x,y,15,[INK,MOSS,"#688448","#7eae57"])
            c.oval(MINT,(x-9,y-9,x+4,y+3))
            for i,j in [(-4,-4),(6,-2),(-7,4),(2,8)]:
                ring(x+i,y+j,3,[MOSS,GOLD])
                c.dot(WHITE,(x+i-1,y+j-1))
            c.line(WHITE,(x-10,y-4),(x-6,y-10),(x-2,y-11))
    elif name in ("shade","heart"):
        dark,flat,light=(PLUM,LAV,LILAC) if name=="shade" else (EMBER,AMBER,GOLD)
        for x,y,w,h in [(21,41,15,19),(50,36,15,23),(33,35,18,31)]:
            facet(c,x,y,w,h,dark,flat,light)
            c.poly(light,(x-w+4,y),(x-2,y-h+6),(x-6,y-2),(x+1,y+9))
            c.line(INK,(x+3,y+5),(x+10,y-4),(x+6,y-9))
            c.line(WHITE,(x-w+3,y-1),(x-w+9,y-10),width=2)
            c.dot(WHITE,(x-6,y+3),(x-4,y+5),(x+7,y+3))
        if name=="heart":
            c.poly(CARBON,(4,39),(20,46),(27,41),(38,55),(44,42),(59,38),(67,27),(59,54),(35,67),(10,55),edge=INK)
            c.line(AMBER,(9,46),(24,51),(22,55),(37,62),(47,49),(54,48),(60,41),width=2)
            c.line(GOLD,(12,47),(21,50),(27,48))
        else:
            for j in range(3): c.line(LILAC,(8,57+j*2),(21,59+j*2),(36,49+j*2),(54,56+j*2),(64,52+j*2))
    elif name=="plate":
        for i in (0,16):
            c.poly(MID,(6,18+i),(45,5+i),(64,14+i),(56,41+i),(25,50+i),(9,42+i),edge=INK)
            c.poly(IRON,(9,20+i),(44,8+i),(60,15+i),(38,36+i),(13,39+i))
            c.line(SILVER,(10,20+i),(45,10+i),(58,15+i),width=2)
            c.line(BRASS,(11,40+i),(25,46+i),(54,39+i),width=3)
            c.line(GOLD,(12,39+i),(25,45+i),(53,38+i))
            for x in (17,47): gem(x,30+i-x//8,BRASS,GOLD)
            c.line(WHITE,(19,24+i),(27,21+i))
        c.line(INK,(29,28),(36,34),(30,41),(38,45),(24,55),(30,62),width=3)
        c.line(SILVER,(30,42),(36,45),(23,54))
    elif name=="pact":
        c.poly(BRASS,(13,5),(60,15),(55,32),(62,44),(43,64),(9,54),(13,43),(8,36),edge=INK)
        c.poly(PARCH,(17,8),(56,17),(52,33),(58,44),(43,60),(12,51),(17,43),(11,36))
        c.line(OAK,(20,12),(52,19),(47,32))
        for i in range(6):
            c.line(BRASS,(19,19+i*4),(27,22+i*4),(34-i,22+i*4))
            c.line(OAK,(38,23+i*4),(47-i,25+i*4))
        c.poly(WINE,(35,41),(28,65),(40,59),(49,68),(52,43),edge=INK)
        ring(43,41,15,[WALNUT,WINE,RUBY,ROSE,WINE,RUBY])
        c.line(GOLD,(35,37),(43,46),(51,36),(43,40),(35,37),width=2)
        c.line(WHITE,(33,33),(38,30),(43,30))
    return c.im


if __name__=="__main__":
    for key in NAMES:
        save(icon(key),f"items/harvest_{key}.png")
        save(inspection(key),f"items/inspection/harvest_{key}.png")
    save(strip([nest(i) for i in range(6)]),"monsters/mine_dens.png")
    save(strip([crest(i) for i in range(6)]),"monsters/mutation_mantles.png")
