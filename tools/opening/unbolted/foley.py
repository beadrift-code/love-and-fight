"""Original foley and spoken dialogue from The Unbolted Door, isolated before mastering."""
from pathlib import Path
from array import array
from math import exp,pi,sin
import subprocess,wave,audioop,os
from functools import lru_cache
P=Path(os.environ['P']);ff=os.getenv('FF','ffmpeg')
rate=44100
def at(t):return round(rate*t)*4
effects=bytearray(at(94))
speech=bytearray(at(94))
def run(args,data=None):
 return subprocess.run([ff,'-v','error','-nostdin','-y']+args,input=data,check=True,stdout=subprocess.PIPE).stdout
R=['-f','s16le','-ar','44100','-ac','2']
@lru_cache(52)
def read(n):
 if n in ('whis','home'): name=P/'tools/opening/sources'/(n+'.flac')
 else:
  base= n if n.startswith('amb_') else 'sfx_'+n
  name=next(f for f in (P/'assets/audio').glob(base+'.*') if f.suffix in ['.mp3','.wav','.ogg'])
 return run(['-i',str(name)]+R+['-'])
def sfx(n,t,db,speed=1,dur=50,offset=0,attack=.004,release=.04,pan=0.,af='',echo=0.):
 buf=speech if n=='whis' else effects
 b=read(n) if type(n)==str else n
 b=b[at(offset):at(offset+dur*speed)]
 if speed!=1:b=audioop.ratecv(b,2,2,int(speed*rate),rate,None)[0]
 if af:b=run(R+['-i','-','-af',af]+R+['-'],b)
 if pan:b=audioop.tostereo(audioop.tomono(b,2,.5,.5),2,1-max(pan,0),1+min(pan,0))
 amp=32767/max(1,audioop.max(b,2))*10**(db/20)
 if echo:
  sfx(b,t+.138,db-14-echo,1.0,pan=-pan*.85,attack=.02,af="lowpass=f=2450")
  sfx(b,t+.327,db-24-echo,.994,pan=.42,attack=.034,af="lowpass=f=1390")
 start=at(t);total=min(len(b),len(buf)-start)
 for j in range(0,total,4*95):
  m=min(total-j,4*95)
  env=min(1.,(j+.5*m)/max(1,at(attack)),(total-j-.5*m)/max(1,at(release)))
  k=start+j
  buf[k:k+m]=audioop.add(buf[k:k+m],audioop.mul(b[j:j+m],2,amp*max(0,env)),2)
def rail(t,power,pitch,side):
 sfx('place_wood',t,power,pitch*.55,pan=side,af='lowpass=f=960')
 sfx('lift_latch',t+.022,power-3.2,pitch*.75,pan=side,af='highpass=f=380,lowpass=f=4600')
 sfx('place_wood',t+.114,power-4,pitch*.57,pan=side+.05,af='lowpass=f=1200')
# Iron and wood. The wheel slows down, then the latch catches.
sfx('amb_mine_cave',0,-22,.90,12.10,0,.38,1.53)
sfx('amb_prologue_rain',.17,-28,.94,8.7,.4,.98,1.44,af='lowpass=f=2100')
sfx('prologue_gears',.05,-20,.67,3.10,0,.32,.87,-.16,'highpass=f=72,lowpass=f=2300')
sfx('lift_descent',.22,-17,.48,1.96,0,.26,.58,-.3,'lowpass=f=1400')
for i,t in enumerate([.31,.686,1.09,1.58,2.21,3.16]):
 rail(t,[-26,-23,-22,-20,-18,-15][i],.86+i*.023,-.39+.1*i)
sfx('chain_swing',3.37,-17,.58,pan=.26,echo=1)
sfx('land_light',3.57,-17,.45,af='lowpass=f=900')
sfx('step_wood_01',4.26,-25,1.09,pan=-.3)
sfx('step_wood_02',4.48,-23,1.04,pan=-.19)
sfx('step_wood_01',4.73,-22,1.0,pan=-.08)
sfx('step_wood_02',5.03,-24,1.01,pan=.07)
sfx('room_seat_01',5.37,-28,1.14,dur=.33,af='lowpass=f=1900')
def voice(t,begin,end,volume,tempo=1.,stone=False):
 space='aecho=0.90:0.92:64|108:0.076|0.052' if not stone else 'aecho=.89:.91:64|108|211:.075|.055|.064'
 sfx('whis',t,volume,dur=end-begin,offset=begin,attack=.026,release=.115,af='highpass=f=95,acompressor=threshold=0.061:ratio=3:attack=5:release=101:makeup=2,atempo='+str(tempo)+','+space)
def body(t,db,low=45,d=.64):
 a=array('h')
 for i in range(round(d*rate)):
  v=i/rate
  e=exp(-6*v/d)*min(1,v*217)
  a.append(int(19700*e*(sin(2*pi*(low*v+1.31*(1-exp(-41*v))))+.24*sin(2*pi*low*2.015*v))))
 sfx(audioop.tostereo(a.tobytes(),2,1,1),t,db,attack=.002,release=.08)
def knock(t,g,h,side=-.18):
 sfx('prologue_knock3',t,g,h,.214,0,.002,.028,side)
 sfx('prologue_knock3',t+.125,g-13,.66,.226,0,.004,.045,-side)
 body(t+.025,g-4,63,.34)
# The cart is silent. Remain a little longer than is comfortable before the child's question.
sfx('room_seat_02',8.29,-22,.73,.48,0,.023,.16,.18,'lowpass=f=1560')
sfx('amb_mine_cave',9.28,-22,.76,12.24,.26,1.44,2.63)
sfx('bell',9.41,-20,.58,pan=.2,af='lowpass=f=2624,aecho=.78:.83:197|371|478:.3|.19|.13')
sfx('chain_swing',9.82,-23,.48,pan=.40,echo=1)
body(9.78,-18,38,2.16)
# No second cart. Its place in the rhythm is taken by the wind.
sfx('amb_manor',13.45,-30,.61,10.1,1.4,2.25,2.32,af='lowpass=f=870')
sfx('amb_prologue_rain',19.35,-21,.87,16.09,1.01,3.57,2.25,af='highpass=f=60,lowpass=f=4450')
sfx('prologue_thunder',21.52,-23,.86,3.65,0,.64,2.3,.1,'lowpass=f=920')
for i,t in enumerate([22.28,22.85,23.48]):knock(t,[-12,-11,-10][i],[.82,.87,.73][i])
sfx('room_latch',24.12,-16,.71,pan=-.1)
sfx('gate',24.30,-17,.68,af='lowpass=f=1983')
sfx('prologue_thunder',24.59,-23,.89,2.24,0,.02,.74,.15,'lowpass=f=1205')
sfx('amb_estate',24.41,-30,.84,11.91,.6,1.8,2.71,af='lowpass=f=2700')
# The guest is the first voice we hear. Same takes as the in-game door.
voice(24.86,.28,3.31,-10.2,.98)
voice(28.15,7.03,9.84,-10.1,.965)
voice(31.12,9.905,12.54,-10.5,.878)
sfx('room_vivian_01',34.00,-25,.80,1.9,0,.082,.9,.26,'lowpass=f=3500')
sfx('amb_manor',33.02,-24,.84,20.72,0,1.88,1.46,af='lowpass=f=2200')
sfx('amb_prologue_rain',33.6,-31,.82,19.75,1.43,1.24,2.13,af='lowpass=f=1280')
sfx('step_wood_02',35.70,-26,.93,pan=-.26)
sfx('step_wood_01',36.26,-24,.9,pan=-.16)
for i,t in enumerate([37.40,37.85]):knock(t,-22,.96+i*.045,.37)
sfx('room_seat_01',40.21,-24,.72,.47,0,.06,.16,.27,'lowpass=f=1300')
sfx('chain_swing',41.73,-29,.68,.19,0,.004,.06,.3,'highpass=f=1500')
sfx('prologue_drop',42.20,-25,1.24,.45,0,.016,.13,.28,'lowpass=f=3800')
sfx('amb_prologue_rain',44.94,-25,.92,8.08,6.55,1.12,2.43,af='highpass=f=80,lowpass=f=3540')
# Hands on the door. His footfall and a short hinge, then the wood is held.
sfx('room_floor_02',45.13,-23,.70,pan=.26)
sfx('room_latch',45.55,-25,.57,.49,0,.033,.14,.26,'lowpass=f=1470')
sfx('room_seat_02',46.28,-25,.50,.82,0,.094,.43,.24,'lowpass=f=1520')
sfx('step_wood_01',48.3,-27,.70,pan=.33)
sfx('step_wood_02',49.16,-27,.73,pan=.29)
sfx('amb_manor',49.20,-29,.89,16.75,2.35,1,1.55,af='lowpass=f=1200')
# The Church uses the same door. Two heavy blows instead of the three impatient knocks.
for i,t in enumerate([54.06,54.58]):
 g=-11.3-i*.32
 sfx('place_wood',t,g,.70-.055*i,pan=.27,echo=2)
 sfx('forge',t+.006,g-2,.82-.08*i,.35,0,.002,.18,.25,'lowpass=f=3500')
 body(t+.015,g-1,46,.94)
sfx('bell',54.715,-16,.42,pan=-.21,af='lowpass=f=2108,aecho=.76:.89:188|374|562:.35|.23|.14')
sfx('page_01',59.76,-15,.64,pan=-.08,af='highpass=f=164')
sfx('page_02',60.18,-22,.82,pan=-.13)
sfx('room_embers_02',60.11,-30,.94,2.27,0,.36,.65,.39)
sfx('room_embers_01',62.19,-31,.88,2.44,0,.27,.62,.43)
# Down the East Shaft: the intervals of the original three knocks in deep stone.
sfx('amb_mine_cave',63.31,-19,.685,15.52,0,1.67,2.37,af='highpass=f=55')
sfx('lift_descent',64.58,-19,.60,2.84,0,.63,1.29,-.18,'lowpass=f=1370')
sfx('chain_swing',65.55,-20,.48,pan=.34,echo=-2)
body(65.61,-17.64,37,1.53)
for i,t in enumerate([68.83,69.40,70.03]):
 sfx('step_0'+str(i+1),t,-21+i*.5,.7+.027*i,pan=-.3+i*.28,echo=1)
sfx('east_gate',71.32,-15.2,.68,pan=.27,echo=1,af='lowpass=f=3520')
sfx('lift_latch',71.77,-21,.64,pan=.24,echo=1)
sfx('heartbeat',72.46,-23,.81)
sfx('heartbeat',73.60,-26,.73)
voice(73.82,43.48,45.38,-10.4,.79,True)
sfx('amb_prologue_rain',76.33,-27,.87,15.85,1.04,2.24,3.65,af='lowpass=f=2660')
sfx('amb_manor',77.04,-26,.85,16.8,0,1.42,2.46,af='lowpass=f=1850')
# The boy is grown. Same steps as the first ones, with the longer gait.
sfx('room_seat_01',77.79,-23,.78,dur=.46,attack=.04,release=.17,af='lowpass=f=1340')
for i,t in enumerate([79.19,79.89,80.63,81.41]):
 sfx('step_wood_0'+str(i%2+1),t,-20-i*1.35,.84-.024*i,pan=.3-i*.13)
sfx('room_floor_03',82.61,-25,.7,pan=.28)
sfx('chain_swing',86.48,-21,.81,pan=.28)
sfx('forge',87.06,-16,1.47,.21,0,.006,.08,.19)
sfx('prologue_ignite',87.13,-14.6,.94,2.6,0,.012,.54,.18,'lowpass=f=4500')
for i in range(3):sfx('room_embers_01',87.34+1.96*i,-27,.93-.04*i,2.35,0,.27,.53,.37)
sfx('bell',88.39,-24,.75,pan=.04,af='lowpass=f=1920,aecho=.9:.83:104|237|419:.24|.16|.09')
for name,buf in [('speech',speech),('effects',effects)]:
 with wave.open(name+'.wav','wb') as w:
  w.setparams((2,2,rate,0,'NONE',''))
  w.writeframes(buf)
