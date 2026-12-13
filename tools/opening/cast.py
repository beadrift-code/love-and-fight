"""Moon Terrace cast. One source per character for every focal length.
Face landmarks, hair attachment and props refer to the native 152px cells.
Only the feet/boots are borrowed from manor_walk for moving poses."""
from stage import *
@lru_cache(None)
def source(viv):
 l=152 if viv else 0
 a=terrace('residents').crop((l,0,l+152,152))
 a.putalpha(a.getchannel('A').point(lambda x:0 if x<=42 else min(255,1.1*x)))
 a.paste((0,0,0,0),(128,0,152,152))
 return a
@lru_cache(None)
def mouth():return json.loads((W/'mouth.json').read_text())
def expression(a,t,afraid,down):
 # Lids and voice are stepped on the native grid. Keep the far eye in shadow.
 shut=max([0]+[1-abs(t-b)/.117 for b in (15.12,16.92,18.81,20.72,23.12,41.9,45.86,47.91)])
 d=D(a)
 if shut>.23 or down:
  n=1 if down else shut
  for x in (80,89):
   w=4 if x<83 else 1
   top=32 if x<83 else 34
   y=round(top+(38-top)*n)
   d.rectangle((x-w,top,x+w-1,y),'#e2ac9e')
   if x==80:
    d.line((74,34,76,top+2),'#be837f',2)
    d.line((74,y-1,78,y,83,y-1),'#3e1731',2)
   else:d.line((88,y,90,y-1),'#4e1933')
 else:
  d.point((79,35),'#ffefd1')
  d.point((80,38),'#ff574a' if not afraid else '#dc4154')
  if afraid:d.line((76,31,80,30),'#9d5e64')
 if afraid:d.line((83,44,86,43),'#b66971')
 voice=mouth()[min(1859,round(t*F))]
 if voice>.18:
  d.line((83,43,86,44),'#9a4353')
  if voice>.46:d.line((84,44,86,44),'#6c2739',2)
  if voice>.8:d.point((85,45),'#ef8885')
 if afraid and t>44.5:
  u=smooth(44.5,46.18,t)
  y=round(39+12*smooth(45.9,47.82,t))
  d.line((77,39,77,y),fill=(200,221,228,255))
  d.line((76,y,76+round(2*u),y),'#fff8ec')
  if y>40:d.point((77,y+1),'#85b7d3')
def piece(a,outline):
 m=Image.new('L',a.size);D(m).polygon(outline,255)
 b=a.copy();b.putalpha(ImageChops.multiply(a.getchannel('A'),m))
 return b
# Overlapping pieces ensure the back of the neck stays covered during a nod.
HAIR=[(8,12),(54,43),(75,50),(61,71),(65,78),(57,91),(47,100),(42,105),(26,115),(6,107)]
HEAD=[(21,1),(110,1),(107,56),(94,52),(87,50),(82,54),(71,49),(50,59),(18,57)]
@lru_cache(None)
def strands():
 a=source(True)
 hair=piece(a,HAIR)
 body=a.copy();D(body).polygon([(5,28),(49,50),(70,51),(59,71),(61,79),(52,89),(43,94),(38,106),(20,112),(4,112)],0)
 D(body).rectangle((22,0,105,47),fill=(0,0,0,0))
 return hair,body
@lru_cache(None)
def feet(viv,k):
 path=P/'tools/pixel_art/masters/manor_walk.png'
 j=2 if viv else 0
 a=Image.open(path).convert('RGBA').crop((315*k,312*j,315*(k+1),312*j+312))
 a.putalpha(a.getchannel('A').point(lambda v:255 if v>120 else 0))
 a=a.crop(a.getbbox())
 a=fit(a,140)
 b=a.crop((0,106,a.width,140))
 if viv:
  mask=Image.new('L',b.size)
  D(mask).polygon([(b.width*.36,1),(b.width*.69,2),(b.width,21),(b.width,34),(0,34),(0,15)],255)
  b.putalpha(ImageChops.multiply(b.getchannel('A'),mask))
 return b
@lru_cache(None)
def flower():
 a=source(True).crop((39,17,66,40))
 m=Image.new('L',a.size);D(m).ellipse((1,0,26,22),255)
 a.putalpha(ImageChops.multiply(a.getchannel('A'),m))
 return a
def lanternbob(a,t):
 x,y=114,105+round(cos(t*6))
 obj=item('find_pilgrim_lantern',43).rotate(5*cos(t*5),center=(12,0),resample=B)
 mid(a,obj,x,y)
def figure(viv,t,action='idle',phase=None,lamp=False):
 running=phase is not None
 src=source(viv)
 a=clear((168,168));k=(int(phase)%4 if running else 0)
 lift=(0,-2,0,-2)[k] if running else round(.88*sin(t*3))
 if running:
  legs=feet(viv,k)
  mid(a,legs,86,153,.5,1)
 if viv:
  hair,body=strands()
  afraid=action=='fear'
  down=action=='down'
  face=src.copy();expression(face,t,afraid,down)
  head=piece(face,HEAD)
  bend=3.7*sin(t*4.7)+2.6*sin(t*2.8+.7)
  if running:bend-=7
  if afraid:bend-=3
  lean=-9 if running else (-11 if down else 1.55*sin(t*2.6))
  if afraid:lean+=-6+8*smooth(44.14,45.52,t)-5*smooth(46.5,47.82,t)
  hair=hair.rotate(bend,resample=B,center=(58,51))
  chest=body
  if running:
   # Train trails the hips, with the toe revealed at the contact frame.
   chest=body.crop((0,0,152,145)).resize((152,136),L)
   skirt=piece(body,[(8,91),(67,96),(88,148),(5,150)])
   paste(a,skirt.rotate(-15+4*cos(phase*pi/2),center=(74,94),resample=B),(-6,-5+lift))
   chest=chest.rotate(-5,center=(78,97),resample=B)
  if running:paste(a,piece(src,[(46,46),(61,40),(74,45),(76,66),(39,68)]),(8,1+lift))
  paste(a,hair,(5+(5 if running else 0),5+lift))
  paste(a,chest,(5,5+lift))
  # A fixed shoulder pivot, no facial interpolation across source images.
  paste(a,head.rotate(lean,center=(77,51),resample=B),(5+(5 if running else 0),2+lift-(1 if running else 0)+(1 if down else 0)))
 else:
  if not running:
   paste(a,src,(5,5+lift))
  else:
   cape=piece(src,[(6,94),(70,66),(83,115),(54,150),(8,150)])
   paste(a,cape.rotate(-18+6*sin(phase*pi/2),center=(80,70),resample=B),(5,5+lift))
   paste(a,src.crop((0,0,152,123)).rotate(-8,center=(93,94),resample=B),(5,5+lift))
  if lamp:lanternbob(a,t)
 return a
def actor(im,t,viv,x,y,h,flip=False,action='idle',phase=None,lamp=False,
          dark=.89,edge='#c2efff',echo=False,angle=0,side=None):
 # x = centre of mass, y = standing plane, h = anatomical height, not texture bounds.
 k=h/140
 a=figure(viv,t,action,phase,lamp)
 pivot=80 if viv else 95
 if angle:a=a.rotate(angle,center=(pivot,89),resample=B)
 if flip:a=ImageOps.mirror(a);pivot=168-pivot
 a=fit(a,168*k)
 a=Image.blend(color(a,'#0e081e'),a,dark)
 # Use the same dark plum contact shadow and cool rim at all sizes.
 xo=round(x-pivot*k);yo=round(y-152*k)
 if echo:
  mirror(im,a,xo+a.width/2,y-1)
  shadow(im,x,y,h*.29,max(2,h*.025),138)
 if side is None:side=-1 if flip else 1
 rim(im,a,xo,yo,side,edge,max(1,round(1.35*k)),.76)
 if lamp:
  lx=x+(114-95)*k*(-1 if flip else 1)
  ly=y-47*k
  lit(im,lx,ly,t,k*1.16,1.28)
  glow(im,lx,ly,round(13*k),'#fff4ad',1.4)
 if viv and action=='fear' and t>46:
  yy=y-k*(108-12*smooth(45.9,47.82,t))
  glow(im,x+k*2*(-1 if flip else 1),yy,max(4,round(k*5)),'#95e5ff',.64)
