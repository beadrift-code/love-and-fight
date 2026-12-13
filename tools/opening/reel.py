"""The Second Moon, cut two. A single, side-on Gothic pixel stage."""
from cast import *
LENGTH=62
CALM_RANGES=[(8.08,9.93),(10.1,11.8),(14.4,15.34),(19.6,20.39),(26.2,27.34),(28.2,28.95),(29.95,30.68),(31.95,32.69),(33.86,34.7),(34.9,36.65),(39,39.65),(40.48,40.94),(41.48,41.94),(42.48,42.94),(43.5,43.92),(46.6,47.04),(53.08,53.52)]
def center(d,x,y,text,f,col,stroke=0,border='#150612'):
 d.text(pt((x,y)),text,font=f,anchor='mm',fill=col,stroke_width=stroke,stroke_fill=border)
def film(im):
 im.paste((3,3,13),BOX,frost())
 d=D(im);d.rectangle((0,0,639,19),fill='black');d.rectangle((0,340,639,359),fill='black')
 return im
def finish(im):return final_art(film(im))
def talk(t,afraid=False):
 # Two sides of the same rose arch. Rain and a blue key on the mine side.
 u=smooth(43.7,48.18,t) if afraid else smooth(20.33,23.98,t)
 h=round(329+76*u if afraid else 305+48*u)
 x=(228+28*u) if afraid else (418-30*u)
 y=85+h*.92
 if afraid:
  im=view(plate('viaduct'),1044+2*u,270,920-132*u)
  veil(im,'#111030',.24)
  glow(im,457,114,175,'#96e5ff',.44)
  haze(im,t,203,'#a5bce9',.62)
  rain(im,t,143,.77)
  crank(im,-120-84*u,309,459,11*t,.26)
  glow(im,421,131,193,'#42abff',.49)
  glow(im,393,144,107,'#f0faff',.38)
  glow(im,310,84,132,'#99faff',.26)
  sparks(im,t,59,'#f47554',4,-15)
 else:
  im=view(plate('sky'),751+78*u,348,734-100*u)
  haze(im,t,254,'#9dbbfa',.46)
  rain(im,t,196)
  glow(im,113,209,177,'#f4966b',.55)
  floral(im,347,-20,838,.49)
  worlddots(im,t,66,61,9,'#ffe098')
 actor(im,t,True,x,y,h,not afraid,'fear' if afraid else 'idle',dark=.86 if afraid else 1,edge='#c3ebff' if afraid else '#ffdda2')
 if afraid:
  glow(im,116,301,166,'#f72d46',.42+.14*cos(t*4))
  glow(im,301,123,87,'#e4faff',.1)
  rain(im,t+.77,43,.78)
  haze(im,t,302,'#5e63b4',.22,1)
  sparks(im,t,36,'#ffbb6b',71,-56)
  black(im,smooth(47.94,48.18,t))
 else:
  glow(im,307,159,122,'#ffe8bd',.18)
  glow(im,313,195,110,'#ffb46b',.18)
  rain(im,t+.77,41,.55)
  sparks(im,t,22)
 return im
def welcome(t):
 u=smooth(13.4,17.4,t)
 x=416-19*u
 im=view(plate('sky'),640,349,1060-155*u,anchor=(320,165))
 rain(im,t,256,1.32,y1=260)
 haze(im,t,228,'#9eb6fa',.43)
 wet(im,253,t,.82)
 floral(im,320,76,739+93*u,.84)
 glow(im,315,170,180,'#b4bfff',.39)
 for s in (-1,1):lit(im,320+s*(111+14*u),41-6*u,t,1.1)
 actor(im,t,True,x,265,136+25*u,True,'down' if t<14.76 else 'idle',edge='#ffdeaa',echo=True)
 actor(im,t,False,224+21*u,272,138+17*u,False,lamp=True,dark=.78,echo=True)
 lip=im.crop((0,278,640,360))
 ripples(im,t,278)
 im.paste(lip.crop((0,0,181,82)),(0,278))
 im.paste(lip.crop((465,0,640,82)),(465,278))
 sparks(im,t,16)
 rain(im,t+.33,89,.9)
 return im

@lru_cache(None)
def gate():
 # Cast brass, old glass and the two ravens from the same three Terrace sheets.
 a=view(plate('glass'),640,356,1248)
 a=dull(a,.73)
 p=terrace('works').crop((336,0,672,336))
 case=fit(p,405)
 mid(a,case,320,185)
 glass=view(plate('glass'),453,285,160)
 g=glass.resize((80,172),L)
 g=ImageOps.colorize(g.convert('L'),'#160921','#fece7a','#903137',midpoint=136).convert('RGBA')
 mid(a,g,278,187);mid(a,ImageOps.mirror(g),362,187)
 baton=terrace('salon').crop((340,145,366,474)).resize((13,180),L)
 mid(a,baton,320,187)
 ring=item('find_oldmoon_astrolabe',137);mid(a,ring,320,181)
 # The actual key comes from the tiara on the display case.
 jewel=p.crop((152,44,184,73)).resize((26,25),L)
 mid(a,jewel,320,189)
 veil(a,'#100a29',.27)
 D(a,'RGBA').line((320,0,320,360),fill=(13,6,22,190),width=2)
 return a
def threshold(t):
 u=smooth(13.46,14.93,t)
 step=t-10
 dx,dy=move(t,[(10.12,3),(10.69,3),(11.32,5)])
 im=welcome(t) if u else blank()
 press=sum(pulse(t,i) for i in (10.12,10.69,11.32))
 g=gate().copy()
 # Small, diegetic answers on the three knocks, without UI burned into the movie.
 lit(g,320,187,t,1.2,.48+.7*press)
 for x in (55,585):lit(g,x,129,t+x,1.42)
 if u<1:
  shift=round(326*u)
  for l,r,sign in ((0,320,-1),(320,640,1)):
   im.paste(g.crop((l,0,r,360)),(l+dx+shift*sign,dy))
   if u>0:glow(im,320+sign*shift,179,108,'#9cc4ff',.34*(1-u))
  sparks(im,t,27)
  black(im,1-smooth(9.98,10.64,t))
 if t>14.44:flash(im,'#dceaff',.33*pulse(t,14.46,9))
 return im
def reverse(t):
 u=smooth(17.32,20.48,t)
 im=view(plate('glass'),541-45*u,291,970-74*u)
 veil(im,'#0a0b22',.3)
 actor(im,t,False,225+19*u,397,300+22*u,lamp=True,dark=.92)
 glow(im,247,178,84,'#ffc472',.32)
 sparks(im,t,39)
 glow(im,508,153,174,'#bba4f9',.31)
 actor(im,t,True,555+40*u,514,435+60*u,True,dark=.52,edge='#ffc39e')
 haze(im,t,268,'#ec87c3',.19)
 flash(im,'#bcd6ff',.18*pulse(t,19.64,9))
 return im
def visit(t):
 if t<17.3:return threshold(t)
 if t<20.36:return reverse(t)
 return talk(t)

@lru_cache(None)
def rose_window():
 # Rebuild the window's obscured quarter from its intact upper right quadrant.
 a=bg('rose_viaduct').crop((1157,68,1322,233))
 b=clear((330,330))
 for x in (0,1):
  c=a if x else ImageOps.mirror(a)
  paste(b,c,(165*x,0));paste(b,ImageOps.flip(c),(165*x,165))
 return b.convert('L')
@lru_cache(None)
def moon_plates():
 size=330
 side=size//2
 r=random.Random(19);texture=Image.new('L',(size,size),130)
 for k,mix in [(9,.49),(17,.39),(39,.29),(70,.19),(182,.101)]:
  a=Image.new('L',(k,k));a.putdata([r.randint(0,255) for i in range(k*k)])
  texture=Image.blend(texture,a.resize((size,size),B),mix)
 l=Image.radial_gradient('L').resize((size,size))
 texture=ImageChops.add(texture,l.point(lambda v:abs(v-88)*.57))
 window=rose_window()
 cold=ImageOps.colorize(Image.blend(texture,window,.27),'#264798','#ffffef','#a7ddff',midpoint=120)
 hot=ImageOps.colorize(Image.blend(texture,window,.88),'#130718','#ffbd81','#c91631',midpoint=175)
 m=Image.new('L',cold.size);d=D(m);d.ellipse((6,6,size-7,size-7),255)
 for im in [cold,hot]:im.putalpha(m)
 return cold,hot
def lunar(im,x,y,diameter,power,slit,aperture=1,spin=0):
 cold,hot=moon_plates()
 disk=Image.blend(cold,hot,power)
 if spin:disk=disk.rotate(spin,resample=B)
 r=round(diameter*.5)
 glint='#8bcaff' if power<.5 else '#ff182c'
 glow(im,x,y,int(2.52*r),glint,.93*aperture)
 if power:
  m=Image.new('L',disk.size)
  w=round(93*slit)
  D(m).ellipse((165-w,50,165+w,280),round(255*power))
  disk.paste('#0b0619',(0,0,330,330),m)
 if aperture<.99:
  m=Image.new('L',disk.size);v=round(165*aperture)
  D(m).ellipse((0,165-v,329,165+v),255)
  disk.putalpha(ImageChops.multiply(disk.getchannel('A'),m))
 mid(im,fit(disk,diameter),x,y)
 if power<.45:
  glow(im,x-.35*r,y-.39*r,round(.74*r),'#fffad7',.63)
 else:
  glow(im,x+.29*r,y+.06*r,round(.43*r),'#fa4025',.74)
 if power>.84 and aperture>.85:
  glow(im,x-.13*r,y-.27*r,round(r*.26),'#ffa355',.84)
  star(im,x-.13*r,y-.27*r,round(r*.055),'#ffe3b1')
def flock(im,t,count,seed,center,flight=1):
 # Far and mid-distance only. Hand-timed pinion positions on the pixel grid.
 r=random.Random(seed)
 d=D(im)
 for i in range(count):
  u=t-r.uniform(-.68,.72)
  speed=r.uniform(.55,2.1);z=r.uniform(.45,1.7)
  x=center[0]+r.uniform(-68,83)+flight*u*speed*(83+18*z)+16*sin(i*12+u*1.5)
  y=center[1]+r.uniform(-40,60)-u*z*(93+23*sin(i))+7*sin(u*5+i)
  f=i+round(t*(11+2*z))
  k=max(.27,z*min(2.3,.42+.53*u))
  if not (0<u and -40<x<680 and -26<y<370):continue
  c='#08071a' if k>.7 else '#26233b'
  a=(-8,-5,0,4,6,2,-3)[f%7];b=(-1,1,1,-1,-2,-2,-2)[f%7]
  def offset(m,n):return pt((x+k*m*flight,y+k*n))
  d.polygon([offset(-4,2),offset(-2,0),offset(3,-1),offset(5,0),offset(1,1),offset(0,2)],c)
  for s in (-1,1):
   d.polygon([offset(-1,0),offset(4*s-1,a*.68-1),offset(7*s-1,a+b),offset(4*s-1,a*.68+1),offset(-1,2)],c)
def eclipse(t):
 u=smooth(5.51,8.41,t);beat=smooth(8.29,8.51,t)
 m=smooth(8.41,9.91,t)
 dx,dy=move(t,[(8.5,6),(9.25,4)])
 im=view(plate('sanctum'),511,212,900-u*215-m*140,drift=(dx,dy))
 tint=ImageOps.colorize(im.convert('L'),'#0f081a','#ffeabd','#ae1b34')
 im=Image.blend(im,tint,.76*beat)
 glow(im,320,156,224,'#567cdd',.45*(1-beat))
 veil(im,'#0a061d',.15)
 stars=1-smooth(8.02,8.23,t)+smooth(8.29,8.49,t)
 lunar(im,320+dx,154+dy,134+51*u+126*m,beat,.67-.50*smooth(8.49,8.79,t),stars,9*t-64)
 haze(im,t,186,'#a72237' if beat>.5 else '#cfe4ff',.39,3,15)
 haze(im,t,217,'#c04a6b' if beat else '#98b4ec',.62,1,29)
 haze(im,t,268,'#9d2a55' if beat else '#7795d2',.52,0,-18)
 # One altar, two colours. Keep the centre readable at the short cut.
 sparks(im,t,62,'#ffb940' if beat else '#abe3ff',11)
 if t>8.4:
  particle(im,320+dx,175+dy,t-8.47,19,n=85,energy=630,g=82,life=.63)
  flash(im,'#ff9490',.22*pulse(t,8.49,10))
  flock(im,t-8.57,49,12,(210,305),1)
 black(im,max(1-smooth(5.54,6.21,t),smooth(9.43,9.88,t)))
 return im
@lru_cache(None)
def spire():
 a=Image.open(P/'tools/pixel_art/masters/estate_architecture.png').convert('RGBA')
 a=a.crop((10,440,285,981))
 # Remove subthreshold paper pixels in the master. Anchor the bell housing.
 a.putalpha(a.getchannel('A').point(lambda v:255 if v>=108 else 0))
 a.paste((0,0,0,0),(0,0,109,90));a.paste((0,0,0,0),(209,0,275,86))
 return fit(a,484)
def city(t,event=False):
 u=t-23.97 if event else t
 x=590+316*smooth(0,2.7,u) if event else 593-250*smooth(-.53,2.71,u)
 w=970-270*u/2.42 if event else 989-380*smooth(.0,2.83,t)
 im=view(plate('sky'),x,270+48*u,w)
 haze(im,t,231,'#a0afff',.41)
 worlddots(im,t,86,19,3*t,'#deb990',155)
 if event:
  veil(im,'#471435',.16)
  flock(im,u,155,47,(528,251),-1)
  rain(im,t,164)
 else:
  flock(im,u,49,15,(194,250),1)
  rain(im,t,107,.57+.36*u)
  glow(im,278-20*u,211,113,'#cda7e7',.33)
  black(im,max(1-smooth(-.05,.35,t),smooth(2.07,2.36,t)))
 return im
def bell(t):
 dx,dy=move(t,[(26.24,7)])
 u=smooth(25.51,27.47,t);hit=smooth(26.25,27.41,t)
 im=view(plate('sky'),763,271,712-137*u,drift=(dx,dy))
 veil(im,'#180d2e',.31)
 haze(im,t,231,'#a0adff',.74)
 x=407-69*u+dx;y=77-63*u+dy
 glow(im,x-6,178,188,'#f99292',.51)
 bolt(im,x,193,t-26.23,95)
 a=spire()
 top=a.crop((0,0,a.width,276));foot=a.crop((0,276,a.width,a.height))
 def darken(a):return Image.blend(a,color(a,'#100d28'),.35)
 mid(im,darken(foot),x,y+276,.5,0)
 aa=clear((top.width+316,276));paste(aa,top,(158,0))
 top=aa.rotate(-26*hit,center=(aa.width/2,275),resample=B)
 mid(im,darken(top),x+hit*11,y+hit*39,.5,0)
 lit(im,x+15+25*hit,y+237,t,.79)
 particle(im,x,y+272,t-26.23,818,n=90,energy=538,life=.92)
 flash(im,'#dfeaff',.35*pulse(t,26.24,7))
 flock(im,t-25.28,84,40,(494,295),-1)
 rain(im,t,213)
 return im
def shaft(t):
 u=t-2.36
 if u<.66:
  im=view(plate('mine'),370+51*u,185,636-471*u)
  glow(im,145-260*u,155,112,'#ffb35b',.65)
  sparks(im,t,34)
  black(im,max(1-smooth(0,.15,u),smooth(.52,.71,u)))
  return im
 d=u-.66;drop=d*193+d*d*162
 im=view(plate('blue'),482+41*sin(2*d),104+drop*.19,610+56*d)
 veil(im,'#060619',.24)
 haze(im,t,179,'#6377b6',.44)
 for x,s in ((49,1),(592,-1)):
  crank(im,x,266-(drop*.38)%513,311,s*drop*.39,.49)
  crank(im,x,779-(drop*.38)%513,311,s*drop*.39,.49)
  a=plate('mine').crop((49,74,112,302)).resize((78,312),L)
  for j in range(3):
   y=j*312-round(drop%312)
   im.paste(a,(x-43,y))
   if j==1:lit(im,x+24*s,y+23,t,1.25)
 bar=plate('mine').crop((30,20,560,57)).resize((640,48),L)
 bar=dull(bar,.52)
 for j in range(2):
  v=round(j*424-(drop*1.15)%424)
  im.paste(bar,(0,v+30))
 sparks(im,drop/55,97,'#ffbb6c',15,1)
 black(im,max(1-smooth(-.03,.13,d),smooth(5.07,5.49,t)))
 return im
def descent(t):
 if t<2.36:return city(t)
 if t<5.54:return shaft(t)
 return eclipse(t)

NAMES=('spider_queen','fungal_colossus','crimson_duke','abyss_warden')
HITS=(28.22,29.97,31.97,33.89)
CUES=(27.34,29.02,30.94,32.90)
LIGHTS=('#f1aaff','#efb65b','#ff425d','#ffcb76')
@lru_cache(None)
def adversary(j):
 a=spr('monsters/arenas/'+NAMES[j]+('_rooted' if j==1 else '_phase_two')).copy()
 a.putalpha(a.getchannel('A').point(lambda x:0 if x<22 else x))
 return a
@lru_cache(None)
def strip():
 # One plane of cut stone for every encounter, including the flight back to the gate.
 floor=terrace('overlook').crop((0,551,1280,687)).resize((960,102),L)
 return night(floor,.71,.66,'#776c9d')
def stone(im,level,x=0,fracture=0):
 offset=round(x)%320
 if not fracture:
  im.paste(strip(),(-offset,level));return
 for i in range(16):
  l=i*40
  f=fracture-abs(10-i)*.025
  fall=round(max(0,f)**2*(193+107*cos(i*2)))
  b=strip().crop((l+offset,0,l+offset+40,102))
  im.paste(b,(l,level+fall))
def tear(im,t,emitter):
 # Broken fragments come from the bridge itself.
 r=random.Random(103)
 for i in range(33):
  x=emitter+r.uniform(-170,152)
  u=t-r.uniform(-.07,.19)
  h=int(r.uniform(4,17))
  v=r.uniform(-352,142);g=r.uniform(163,459)
  if u<0:continue
  cell=strip().crop((i*21,18,i*21+h,18+h))
  a=cell.convert('RGBA').rotate(u*460,resample=B,expand=True)
  mid(im,a,x+v*u,288-u*g+u*u*550)
def swing(a,path,pivot,angle):
 # Separate hinged parts on the boss's native art sheet. Never stretch the face.
 seg=piece(a,path)
 rest=a.copy()
 D(rest).polygon(path,fill=(0,0,0,0))
 paste(rest,seg.rotate(angle,center=pivot,resample=B),(0,0))
 return rest
def attack_pose(j,a,u):
 anticipation=smooth(-.53,-.14,u)
 slash=smooth(-.12,.0,u)
 settle=smooth(.13,.61,u)
 f=anticipation-1.79*slash+.79*settle
 if j==0:
  # Mandibles splay during anticipation and close on the downbeat.
  a=swing(a,[(21,92),(38,80),(50,73),(43,102),(67,121),(67,160),(17,160)],(36,85),-12*f)
  a=swing(a,[(122,160),(112,126),(148,106),(146,93),(145,80),(168,82),(180,160)],(155,88),13*f)
 if j==2:
  a=swing(a,[(118,29),(134,0),(192,0),(192,77),(142,75),(124,45)],(124,32),-8*f)
 if j==3:
  a=swing(a,[(198,55),(195,27),(243,0),(281,0),(281,88),(220,83),(209,60)],(203,49),-15*(1-f))
 return a
def boss(t,j):
 u=t-HITS[j]
 stride=(t-CUES[0])*10.6
 rush=smooth(-.2,.02,u)
 floaty=smooth(CUES[j],HITS[j]+.8,t)
 p=1+.045*floaty+.112*rush-.058*smooth(.07,.64,u)
 dx,dy=move(u,[(0,6),(.13,3)])
 col=LIGHTS[j]
 b=plate(NAMES[j])
 im=view(b,b.width*(.47+.04*floaty),b.height*.446,b.height*1.65/p,drift=(dx,dy))
 veil(im,'#130f2a',.2 if j!=3 else .08)
 x=round((398-32*floaty-18*rush)+dx)
 y=round(286+dy)
 h=round((213,225,233,232)[j]*p)
 a=attack_pose(j,adversary(j),u)
 if j==0:
  # The queen descends on silk and snaps forward.
  y-=round(13+158*(1-smooth(-.91,-.27,u))+23*sin((u+.11)*7)-32*rush)
  x+=round(30*sin(5.8*u))
  h=round(h*(.86+.18*rush))
  d=D(im,'RGBA')
  for i in range(-3,4):
   d.line((x+i*78,0,x+i*33,y-h*.63),fill=(224,221,251,134),width=1)
  a=a.rotate(6*sin(u*5),resample=B,expand=True)
 elif j==1:
  y+=round(132*(1-smooth(-.97,-.19,u)))
  x+=round(25*(1-rush))
 elif j==2:
  y-=round((15-12*rush)+13*sin(6*u))
  x+=round(62*(1-rush))
  a=a.rotate(7-14*rush+7*smooth(.07,.66,u),resample=B,expand=True)
 else:
  orbit(im,x,171,372,16*t,.44)
  glow(im,x,129,219,'#ffd281',.21+.37*rush)
  y+=round(145*(1-smooth(-1.07,-.33,u)))
 haze(im,t,206,'#8371d5',.48)
 glow(im,x-13,y-h*.65,183,col,.48)
 obj=fit(a,h)
 if u<-.15:
  obj=Image.blend(color(obj,'#110a22'),obj,.53+.47*smooth(-.84,-.15,u))
 # The same moonlit edge as the cast, independent of the boss arena's local colour.
 rim(im,obj,x-obj.width*.5,y-h,-1,'#dbeaff',2,.61)
 if j==0:glow(im,x-25,y-.63*h,32,'#f997ff',.95)
 if j==3:glow(im,x,y-.204*h,59,'#ff9d37',.97+.49*sin(6*u))
 floor=284+dy
 stone(im,floor,round((t-CUES[0])*154),u if j==1 and u>0 else 0)
 haze(im,t,296,'#554986',.54,1,34)
 position=119+dx+28*floaty-13*rush
 shadow(im,position,floor,35,4,151)
 # A constant eyeline, horizon and scale cue across all four cuts.
 actor(im,t,True,position,floor-round(5*abs(sin(stride*pi/2))),78,action='fear',phase=stride,dark=.99,edge='#ffedbc',angle=-2)
 glow(im,position+16,232,78,'#fd7f74',.17+.12*rush)
 if j==1 and -.97<u<0:
  for i in (-1,1):particle(im,x+i*91,278,u+.72,21+i,('#867059','#a86146','#eda961'),47,331,281,.63)
 if j==1:tear(im,u,x)
 if j==3 and 0<=u<.42:
  for k in range(3):bolt(im,256+116*k,floor,u-.025*k,71+k,col)
 if 0<=u<.68:
  at=(234,271,190,248)[j]
  effect=('claw-swipe','ground-slam','sword-slash','ground-slam')[j]
  # Small animated accents are kept against the ground and in front of the action.
  fx(im,effect,u,(.41,.61,.47,.56)[j],x-99,at,(1.27,1.34,1.11,1.52)[j],True)
  glow(im,x-112,at,127,col,.85*pulse(u,0,5))
  particle(im,x-87,at,u,43+j,(col,'#fff2bc','#ffbd74'),62,519,244,.61,2,pi*.94,2.45)
  flash(im,col,.27*pulse(u,0,10))
  haze(im,t,265,col,.55*pulse(u,0,3),1)
 for offset in (0,1):
  cx=(80+offset*605)-142*floaty
  crank(im,cx,392,177,-31*t,.14)
 sparks(im,t,65,col,334+2*j,34+87*rush)
 haze(im,t,330,'#08071a',.85,2)
 return im
def chase(t):
 u=t-34.7;phase=u*12
 x=153+u*173
 dx,dy=move(t,[(35.05,2),(35.69,4),(36.39,4)])
 im=view(plate('blue'),282+210*u,285,529,drift=(dx,dy))
 for i in range(3):
  # Visible columns and work lamps are behind the running plane.
  px=475+i*488-652*u
  if -95<px<736:
   column=terrace('salon').crop((342,163,364,465)).resize((37,359),L)
   im.paste(night(column,.46,.66),(round(px)-18,0))
   mid(im,item('find_pilgrim_lantern',45),px,106)
   lit(im,px,112,t,1.45)
 glow(im,355-131*u,147,140,'#4d8cfc',.66)
 haze(im,t,217,'#5e91da',.57)
 y=273+dy
 stone(im,y,188*u)
 # Keep the behind-foot wake under her trailing skirt.
 for i in range(6):
  start=i*.32
  particle(im,162+start*173-(u-start)*182,266,u-start,92+i,n=12,energy=153,g=226,life=.36)
 shadow(im,x,273,60,4)
 actor(im,t,True,x+dx,y-round(8*abs(sin(.5*pi*phase))),129,action='fear',phase=phase,dark=.99)
 for i in range(3):
  px=570+i*511-742*u
  if -170<px<790:
   crank(im,px,373,236,208*u,.22)
 sparks(im,t,94,'#edb061',183,182)
 return im
@lru_cache(None)
def brooch():
 # The keepsake is the in-game rose brooch, distinct from Vivian's hair flower.
 jewel=prop('acc_rose_brooch')
 velvet=ImageOps.colorize(jewel.convert('L'),'#1c0717','#ffcb95','#b22040',midpoint=148)
 velvet.putalpha(jewel.getchannel('A'))
 q=Image.blend(jewel,velvet,.78)
 return fit(q,81)
def keepsake(t):
 u=t-36.65
 im=view(plate('sanctum'),468+63*u,321+42*u,521)
 veil(im,'#10091c',.32)
 wet(im,239,t,.79)
 glow(im,309,221,161,'#8781fe',.48)
 haze(im,t,195,'#9883cf',.47,0)
 x=235+135*min(u,.90)+31*max(0,u-.90)
 y=26+181*(u/.86)**2 if u<.86 else 207-36*abs(sin((u-.86)*10))*exp(-4*(u-.86))
 turn=-120+141*smooth(-.22,.92,u)+24*exp(-5*max(0,u-.86))*sin(16*max(0,u-.86))
 a=brooch().rotate(turn,resample=B,expand=True)
 settle=smooth(.89,1.26,u)
 y+=19*settle
 if settle>0:a=a.resize((a.width,round(a.height*(1-.54*settle))),L)
 mirror(im,a,x,242+(206+19*settle-y)*.55)
 glow(im,x,y,83,'#f71e5c',.46)
 shadow(im,x,244,40,5,round(172*min(1,u)))
 rim(im,a,x-a.width/2,y-a.height/2,-1,'#ffa993',2)
 ripples(im,t,246)
 particle(im,355,243,u-.86,645,n=23,energy=156,g=253,life=.49)
 sparks(im,t,41,'#e97b67')
 return im
def dark(t):
 u=t-38.15;dx,dy=move(t,[(39.03,7)])
 im=view(plate('sanctum'),502,245,722-u*85,drift=(dx,dy))
 veil(im,'#190418',.59)
 lunar(im,320+dx,145+dy,176+65*u,.99,.28-.18*smooth(.83,.98,u),smooth(.32,.86,u),t*4)
 haze(im,t,232,'#c32057',.68)
 glow(im,305,264,177,'#e32755',.55)
 stone(im,296)
 actor(im,t,True,270+dx,296,86,False,'fear',dark=.39,edge='#f77b84')
 sparks(im,t,55,'#f06156')
 flash(im,'#ed2946',.16*pulse(t,39.03,8))
 black(im,smooth(39.06,39.51,t))
 return im
def disaster(t):
 if t<25.63:return city(t,True)
 if t<CUES[0]:return bell(t)
 if t<34.7:return boss(t,sum(t>=v for v in CUES)-1)
 if t<36.65:return chase(t)
 if t<38.15:return keepsake(t)
 return dark(t)

FONTDIR=Path(os.getenv('CROW_FONT_DIR','/System/Library/Fonts/Supplemental'))
@lru_cache(None)
def font(kind,size):
 return ImageFont.truetype(str(FONTDIR/['Baskerville.ttc','Songti.ttc','Georgia.ttf'][kind]),size,index=1 if kind==1 else 0)
def tracked(d,x,y,text,f,gap,fill):
 widths=[d.textlength(c,font=f) for c in text]
 l=x-(sum(widths)+(len(widths)-1)*gap)/2
 for c,w in zip(text,widths):
  d.text((round(l),round(y)),c,font=f,anchor='ls',fill=fill,stroke_width=1)
  l+=w+gap
@lru_cache(None)
def stamp(text,kind,size,gap):
 # Aged gold type with one highlight edge, the same on both editions.
 stencil=Image.new('L',(1320,416))
 tracked(D(stencil),660,322,text,font(kind,size),gap,255)
 mask=stencil.crop(stencil.getbbox())
 light=ImageChops.subtract(mask,ImageChops.offset(mask,2,4))
 shade=ImageChops.subtract(mask,ImageChops.offset(mask,-2,-4))
 m=Image.new('L',(1,mask.height))
 m.putdata([int(173+49*sin(y*5/mask.height+1)+26*cos(y*11/mask.height+1.9)) for y in range(mask.height)])
 metal=ImageOps.colorize(m.resize(mask.size),'#502238','#fff7c6','#eaae65',midpoint=141)
 metal.paste('#ffe8a4',(0,0,*mask.size),light)
 metal.paste('#a04a29',(0,0,*mask.size),shade)
 metal.putalpha(mask);return metal
def countdown(t):
 u=smooth(39.98,43.81,t)
 dx,dy=move(t,[(40.5,4),(41.5,4),(42.5,4),(43.5,5)])
 im=view(plate('viaduct'),980+36*u,338,1185-248*u,drift=(dx,dy))
 veil(im,'#110b26',.39)
 haze(im,t,188,'#79a8ed',.53)
 x=424+dx-27*u;y=159+dy
 hand=sum(smooth(s-.067,s+.18,t) for s in (40.5,41.5,42.5,43.5))
 hit=sum(pulse(t,s,5) for s in (40.5,41.5,42.5,43.5))
 r=round(245+39*u)
 # Clockwork turns only on the three audible clicks. The petals surround the same aperture as the moon.
 for s in [-1,1]:
  crank(im,x+s*133,y+119,206,hand*60-t*8,.42)
  crank(im,x+s*126,y-127,167,hand*60+t*4,.36)
 orbit(im,x,y+10,round(1.17*r),-21*hand-3*t,.89)
 disc=fit(moon_plates()[1],round(r*.67))
 mid(im,Image.blend(color(disc,'#250722'),disc,.26),x,y)
 glow(im,x,y,r//2,'#ef1c2f',.43+.42*hit)
 if 40.5<=t<43.5:
  digit=str(3-int(t-40.5))
  a=fit(stamp(digit,2,228,0),round(84+9*u+7*hit))
  mid(im,color(a,'#280410'),x+2,y+3);mid(im,a,x,y)
  for s in [-1,1]:star(im,x+51*s,y,3+3*hit,'#f6c584')
 elif t>=43.5:lunar(im,x,y,r*.63,.98,.20,smooth(43.46,43.77,t))
 else:mid(im,fit(flower(),69),x,y)
 stone(im,281+dy)
 xx=152+54*smooth(40,41.29,t)-12*hit+dx
 actor(im,t,True,xx,282+dy,115+39*u,action='fear',phase=(t-40)*8 if t<40.49 else None,dark=.92,edge='#ffba9e')
 glow(im,258,203,125,'#e62948',.27+.25*hit)
 sparks(im,t,55,'#f3906d',55,-18)
 haze(im,t,291,'#694a88',.4,1)
 black(im,max(1-smooth(39.97,40.38,t),smooth(43.84,44.11,t)))
 return im
def last_seconds(t):
 if t<44.08:return countdown(t)
 if t<48.18:
  im=talk(t,True);black(im,1-smooth(44.07,44.39,t))
  return im
 return blank('#01010a')
def ignition(t):
 u=t-49.59
 k=smooth(-.03,1.85,u)
 im=view(plate('mine'),274,209,539-106*k)
 black(im,.44)
 # From her hair ornament to the lamp, both in the same pool of warm light.
 h=round(240-36*k)
 x=311-19*k;y=round(294-.5*h)
 table=spr('auction/gatehouse').crop((172,385,861,500)).resize((640,96),L)
 im.paste(night(table,.49,.61),(0,264))
 shadow(im,x,294,93,9,182)
 lit(im,x,294,t,1.4,smooth(0,.23,u))
 obj=item('find_pilgrim_lantern',h)
 obj=Image.blend(color(obj,'#100921'),obj,.36+.61*smooth(0,.38,u))
 rim(im,obj,x-obj.width/2,y-obj.height/2,-1,'#a9beff',2)
 mid(im,fit(brooch(),55),x+74,288)
 if u>=0:
  lit(im,x,y+26,t,3.7,1.2)
  glow(im,x,y+21,42,'#ffffb7',1.13)
  glow(im,x+8,y+57,168,'#fc9725',.44)
  particle(im,x,y+33,u,198,n=51,energy=434,g=220,life=.68,dir=-.93,spread=1.63)
  sparks(im,t,51,'#ffc477',143,-52)
 black(im,1-smooth(-.09,.11,u))
 return im
def leap(t):
 u=t-51.51
 track=smooth(.06,3.6,u)
 jump=max(0,t-53.10)
 dx,dy=move(t,[(53.10,3)])
 im=view(plate('blue'),422+148*track,181+142*track,547+325*track,drift=(dx,dy))
 haze(im,t,172,'#6662d4',.5)
 glow(im,398,131,177,'#52afff',.46)
 edge=round(339-315*track)+dx
 floor=round(261-93*track)+dy
 # Broken columns continue below the lip of the platform.
 pillar=plate('mine').crop((38,71,111,304)).resize((76,243),L)
 for a in range(5):im.paste(pillar,(edge-76-a*76,floor+45))
 im.paste(strip().crop((0,0,max(1,edge),95)),(0,floor))
 x=edge-123+123*smooth(.57,1.62,u)
 h=143-62*track
 if t<53.1:
  phase=max(0,t-52.21)*9 if t>=52.21 else None
  y=floor-round(4*abs(sin((phase or 0)*pi/2)))
  shadow(im,x,floor,51,5)
  actor(im,t,False,x,y,h,lamp=True,phase=phase,dark=.89)
 else:
  x=edge+23+302*jump-47*jump**2
  y=floor-223*jump+258*jump**2
  actor(im,t,False,x,y,h*(1-.21*min(1,jump)),phase=0 if jump<.44 else 2,lamp=True,dark=.91,angle=9-32*smooth(.23,1.12,jump))
  particle(im,edge,floor,jump,42,n=29,g=322,energy=258,life=.54)
  for i in range(3):
   particle(im,x-13*i,y-21-23*i,jump%(0.32+.03*i),195+i,n=7,energy=110,life=.39,dir=4.1,spread=.88,g=0)
 haze(im,t,318,'#6262c1',.52,1)
 sparks(im,t,61,'#e5b468',73,30)
 if t>54.1:
  flock(im,t-54.12,138,77,(147,377),1)
  flock(im,t-54.31,98,66,(465,377),-1)
 black(im,smooth(55.24,55.82,t))
 return im
@lru_cache(None)
def crest():
 p=terrace('works').crop((374,0,634,105))
 # Remove all but the matched pair of ravens and the small central jewel.
 a=piece(p,[(0,0),(260,0),(260,99),(226,91),(186,79),(148,76),(129,95),(107,75),(56,79),(0,97)])
 return fit(a,79)
def titlecard(t,lang):
 u=t-55.92
 im=view(plate('glass'),642,249,1240-51*smooth(0,6,u))
 im=ImageOps.colorize(im.convert('L'),'#050516','#57364d','#211832',midpoint=129)
 veil(im,'#090815',.44)
 glow(im,320,182,197,'#b7512f',.13)
 sparks(im,t,42,'#ffbb65',444,9)
 a=stamp('CROW’S NEST',0,144,7) if lang=='en' else stamp('鸦 巢',1,232,7)
 w=round((488 if lang=='en' else 224)*(1+.075*pulse(t,55.92,9)))
 a=a.resize((w,round(a.height*w/a.width)),L)
 y=183 if lang=='en' else 180
 mid(im,color(a,'#03000a'),320,y+4)
 mid(im,a,320,y)
 mid(im,crest(),320,86 if lang=='en' else 74)
 b=fit(stamp('CROW’S NEST',0,128,44),14)
 if lang!='en':mid(im,b,320,261)
 mid(im,fit(flower(),28),320,253 if lang=='en' else 302)
 if 0<=u<1.51:
  glow(im,92+446*smooth(.04,1.45,u),176,111,'#ffbd69',.38*fade(1.51,1,u))
  particle(im,320,186,u,121,n=72,energy=673,g=48,life=.92)
 black(im,max(1-smooth(-.016,.23,u),smooth(60.11,61.82,t)))
 return im
def resolve(t,lang):
 if t<51.51:return ignition(t)
 if t<55.92:return leap(t)
 return titlecard(t,lang)
def scene(t,lang='zh'):
 if t<10:return descent(t)
 if t<24:return visit(t)
 if t<40:return disaster(t)
 if t<49.5:return last_seconds(t)
 return resolve(t,lang)
def frame(t,lang='zh'):return finish(scene(t,lang))

# One project palette. The reference list is shot-balanced rather than duration-weighted.
# Build it once in the parent before rendering. Workers read the same immutable swatches.
KEYS=[.48,1.62,2.73,3.78,5.90,7.48,8.66,8.95,10.18,11.58,13.94,15.33,16.76,18.09,18.56,20.82,21.34,22.94,24.93,26.26,26.81,27.83,28.30,29.71,30.09,31.8,32.12,33.65,34.15,35.53,36.34,37.56,38.81,40.82,41.6,43.33,44.46,45.87,47.21,49.82,50.73,51.81,53.79,54.97,56.63,58.4,59.98,61]
def make_palette():
 ref=Image.new('RGB',(8*240,6*135))
 for i,t in enumerate(KEYS):
  art=film(scene(t,'en' if t==58.4 else 'zh')).resize((240,135),L)
  ref.paste(art,(240*(i%8),135*(i//8)))
 samples=ref.quantize(colors=225,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE)
 fixed=['000000','03020c','09061a','150e22','f8ecce','fffef6','fbe0c7','fff2da','d3e3ff','ffbf75','f8df8f','ffe494','eeb871','bb6c3e','ff5923','832736','be1742','aa143c','e3425c','ff7263','fe3244','5b0b27','581d4b','6fd0fc','8cb9fa','a1e3ff','d4f5ff','db96cd','de8db0','fbd5b4','fbdcc8']
 pal=samples.getpalette()[:225*3]+[c for f in fixed for c in rgb(f)]
 assert len(pal)==768
 sheet=Image.new('RGB',(16,16));sheet.frombytes(bytes(pal));sheet.save(W/'stage_colors.png')
@lru_cache(None)
def swatches():
 im=Image.new('P',(16,16));im.putpalette(Image.open(W/'stage_colors.png').tobytes())
 return im
def final_art(im):
 # The single sampling, palette and enlargement path, including the title, props and VFX.
 base=im.resize((320,180),L)
 base=ImageEnhance.Sharpness(base).enhance(1.18)
 # Conform to the show palette without flattening the secondary light on skin or glass.
 indexed=base.quantize(palette=swatches(),dither=Image.Dither.NONE).convert('RGB')
 return Image.blend(base,indexed,.32).point(lambda x:round(x/5)*5)
def render(i):
 if CALM and not any(a<=i/F<b for a,b in CALM_RANGES):return
 im=frame(i/F)
 im.save(W/'raw'/(('calm' if CALM else '')+'%04d.webp'%i),'WEBP',lossless=True,method=4,quality=53)
if __name__=='__main__':
 from multiprocessing import get_context
 folder=W/'raw';folder.mkdir(exist_ok=True)
 if not CALM or not (W/'stage_colors.png').exists():make_palette()
 if not CALM:final_art(gate()).save(W/'return_gate.png')
 first,stop=map(int,sys.argv[1:3]) if len(sys.argv)>2 else (0,F*LENGTH)
 with get_context('spawn').Pool(5) as workers:
  for n,_ in enumerate(workers.imap(render,range(first,stop),chunksize=15)):
   if n%150==0:print(first+n,flush=True)
