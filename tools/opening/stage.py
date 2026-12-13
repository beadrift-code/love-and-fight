"""Shared stage, lens, atmosphere and lighting for The Second Moon.
All blocking is specified at the same 640x360 reference resolution as the game.
The only final sampling operation is in reel.finish()."""
from layers import *
D=ImageDraw.Draw
F=30
SIZE=(640,360)
INK='#060716'
BOX=(0,0,*SIZE)
L=Image.Resampling.LANCZOS
B=Image.Resampling.BICUBIC
CALM=os.getenv('CROW_CALM')=='1'
def pulse(t,a,rate=7):
 return 0 if t<a else exp(-rate*(t-a))
def blank(c=INK):
 return Image.new('RGB',SIZE,c)
def clear(size=SIZE):return Image.new('RGBA',size)
def veil(im,col,power):
 if power>0:D(im,'RGBA').rectangle(BOX,(*rgb(col),round(255*q(power))))
def black(im,power):veil(im,'#01010a',power)
def flash(im,c,amount):veil(im,c,amount*(.09 if CALM else 1))
def move(t,marks):return (0,0) if CALM else shake(t,marks)
def fit(a,h):
 return a.resize((max(1,round(a.width*h/a.height)),max(1,round(h))),L)
def alpha(a,power):
 if power>=1:return a
 b=a.copy();b.putalpha(a.getchannel('A').point(lambda x:x*q(power)))
 return b
def color(a,ink,power=1):
 b=Image.new('RGBA',a.size,ink);b.putalpha(a.getchannel('A').point(lambda x:x*power))
 return b
def rim(im,a,x,y,side=-1,col='#afebff',width=2,light=.78):
 # Only light the bevel facing the practical light.
 m=a.getchannel('A')
 h=ImageChops.subtract(m,m.transform(m.size,Image.Transform.AFFINE,(1,0,width*side,0,1,-width)))
 b=Image.new('RGBA',a.size,col);b.putalpha(h.point(lambda n:n*light))
 paste(im,a,(x,y));paste(im,b,(x,y))
def terrace(name):return spr('terrace/'+name)
def bg(name):return spr('backgrounds/'+name)
def prop(name):
 a=spr('items/inspection/'+name);return a.crop(a.getbbox())
@lru_cache(None)
def item(name,h):
 return fit(prop(name),h)
@lru_cache(None)
def frost():
 g=Image.radial_gradient('L').resize(SIZE)
 return g.point(lambda x:1.0*max(0,x-91))
def night(a,level=.8,sat=.70,cast='#888fbe',power=.24):
 a=ImageEnhance.Color(a.convert('RGB')).enhance(sat)
 b=ImageOps.colorize(a.convert('L'),'#08061b','#fff4cd',cast,midpoint=132)
 return Image.blend(dull(a,level),dull(b,level),power)
def view(a,x,y,width,anchor=(320,180),drift=(0,0)):
 w=min(a.width,width,a.height*16/9);h=w*9/16
 l=min(a.width-w,max(0,x-w*(anchor[0]+drift[0])/640))
 t=min(a.height-h,max(0,y-h*(anchor[1]+drift[1])/360))
 return a.transform(SIZE,Image.Transform.EXTENT,(l,t,l+w,t+h),Image.Resampling.BILINEAR)
@lru_cache(None)
def plate(n):
 if n=='sky':return night(terrace('overlook'),.89,.87)
 if n=='glass':return night(terrace('salon'),.91,1)
 if n=='viaduct':return night(bg('rose_viaduct'),.84,.68,'#6259a5',.55)
 if n=='mine':return night(spr('cutscenes/prologue_06_father_shaft'),.8,.68)
 if n in ('blue','sanctum','rift'):
  i=('blue','sanctum','rift').index(n)
  return night(bg('subterranean').crop((0,512*i,1024,512*(i+1))),.8,.72,'#6b67a9',.49)
 return night(bg('boss_arenas/'+n),.76,.78,'#73699f',.52)
@lru_cache(None)
def haze_layer(k):
 # Turbulent cloud banks. Tile only along the travelling axis.
 r=random.Random(149+k)
 size=(880,144);v=Image.new('L',size,0)
 for step in (12,27,55,130,240):
  u=Image.new('L',(step,max(3,step//6)))
  u.putdata([r.randrange(256) for i in range(u.width*u.height)])
  v=ImageChops.add(v,u.resize(size,B),1,offset=-110) if step==12 else Image.blend(v,u.resize(size,B),.23)
 v=v.point(lambda i:(i-85)*2)
 a=Image.new('L',(1,144));a.putdata([int(250*sin(i*pi/144)**2.1) for i in range(144)])
 return ImageChops.multiply(v,a.resize(size))
def haze(a,t,y,ink='#a5bde6',strength=.45,k=0,vel=-18):
 m=haze_layer(k);offset=round(120+110*sin(.0091*vel*t+k*2))
 m=m.crop((offset,0,offset+640,144)).point(lambda v:v*strength)
 a.paste(ink,(0,round(y-72),640,round(y+72)),m)
def rain(im,t,n=160,strength=1,x0=0,x1=640,y1=356):
 d=D(im,'RGBA');r=random.Random(71)
 for i in range(n):
  z=.35+r.random()**2*1.4
  x=x0+(r.random()*(x1-x0)-t*(118*z+55))%(x1-x0)
  y=(r.random()*(y1+45)+t*(250*z+200))%(y1+45)-40
  if y>y1-3:continue
  d.line((x,y,x-3.5*z,min(y+11*z,y1)),(184,222,255,round(51*z*strength)))
def mirror(im,actor,x,foot,strength=.38):
 # Stage reflection shares each exact pose and the boot's contact point.
 a=ImageOps.flip(actor)
 hh=min(a.height,360-round(foot))
 if hh<2:return
 a=a.crop((0,0,a.width,hh))
 m=Image.new('L',(1,hh));m.putdata([round(255*strength*exp(-i/60)) for i in range(hh)])
 a.putalpha(ImageChops.multiply(m.resize(a.size),a.getchannel('A')))
 mid(im,a,x,foot,.5,0)
def ripples(im,t,y,amt=2):
 a=im.crop((0,y,640,360))
 for i in range(0,360-y,2):
  u=round((sin(3.7*t+.7*i)+.55*cos(7*t+3*i))*amt)
  if u:im.paste(a.crop((0,i,640,i+2)),(u,y+i))
def wet(im,y,t,level=.53,rx=0):
 # Keep the reflected columns and lit floor in the same perspective in every reverse shot.
 h=360-y
 a=plate('glass')
 tx=round(300+rx)
 b=night(a.crop((tx,546,tx+680,702)).resize((640,h),L),level)
 top=ImageOps.flip(im.crop((0,y-h,640,y)))
 im.paste(Image.blend(b,top,.19),(0,y))
 d=D(im,'RGBA')
 d.line((0,y,640,y),fill=(200,201,233,65))
def sparks(im,t,n=40,tint='#ffbd65',seed=5,travel=18):
 r=random.Random(seed);d=D(im,'RGBA')
 for i in range(n):
  z=r.uniform(.5,1.6);x=(r.random()*656+sin(t*2+i)*6-t*travel*z)%656-8
  y=(r.random()*384-t*(15*z+13))%384-12
  a=round(219*(.55+.45*sin(t*3+i)))
  d.line((x,y,x+(1.4 if travel>0 else -1.4)*z,y+z),fill=(*rgb(tint),a),width=2 if z>1.3 else 1)
  if i<3:glow(im,x,y,13,tint,a/520)
@lru_cache(None)
def archway():
 return terrace('works').crop((0,0,336,336))
@lru_cache(None)
def flowers(h):
 return fit(archway(),h)
def floral(im,cx,y,h,dim=.38):
 a=flowers(round(h));a=Image.blend(color(a,'#09071c'),a,dim)
 mid(im,a,cx,y)
def lit(im,x,y,t,k=1,power=1):
 glow(im,x,y,round(54*k),'#ff8426',(.63+.07*cos(t*21)+.08*cos(t*13))*power)
 glow(im,x,y-2,round(14*k),'#ffe4a5',.8*power)
def crank(im,x,y,h,t,power=.72):
 a=item('find_spur_gear',h).rotate(t,resample=B,expand=True)
 a=Image.blend(color(a,'#170e24'),a,power)
 mid(im,a,x,y)
def orbit(im,x,y,h,t,bright=.72):
 a=item('find_oldmoon_astrolabe',h).rotate(t,resample=B,expand=True)
 mid(im,Image.blend(color(a,'#0b0719'),a,bright),x,y)
def bolt(im,x,h,age,seed=5,col='#d4eaff'):
 if not 0<=age<.26:return
 r=random.Random(seed);d=D(im,'RGBA')
 u=x+r.randint(-98,98);v=0
 w=fade(.24,.024,age)*(.21 if CALM else 1)
 for i in range(17):
  a=x+(u-x)*(16-i)/(17-i)+r.uniform(-18,18)*(16-i)/16;b=h*(i+1)/17
  d.line((u,v,a,b),(*rgb(col),int(55*w)),8)
  d.line((u,v,a,b),(*rgb(col),int(255*w)),2)
  if i%4==1:d.line([(u,v),(u+19,v+5),(u+10,v+13),(u+29,v+24)],(*rgb(col),int(185*w)))
  u,v=a,b
 glow(im,x,h,140,col,w*.72)
