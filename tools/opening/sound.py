"""Music, isolated English performance, and diegetic effects. Python 3.9-3.12."""
from layers import *
import wave,audioop
SR=44100
SIZE=SR*4
out=Path(os.getenv('CROW_AUDIO_OUT',str(A)))
for dest in ['cinema','audio']:(out/dest).mkdir(parents=True,exist_ok=True)
score,fxbus,voice=[bytearray(SIZE*62) for j in range(3)]
def run(args,data=None):
 return subprocess.run([ff,'-nostdin','-loglevel','error','-y']+args,input=data,check=True,stdout=subprocess.PIPE).stdout
def time(t):return round(SR*t)*4
def write(path,s):
 with wave.open(str(path),'wb') as w:
  w.setparams((2,2,SR,0,'NONE',''));w.writeframes(s)
def filt(s,af):
 return run(['-f','s16le','-ar',str(SR),'-ac','2','-i','-','-af',af,'-ar',str(SR),'-ac','2','-f','s16le','-'],s)
@lru_cache(128)
def read(name):
 if name in ('en','home','moon','whis'):file=Path(__file__).resolve().parent/'sources'/(name+'.flac')
 else:
  m='sfx_'+name if not name.startswith('amb_') else name
  file=next(path for path in (A/'audio').glob(m+'.*') if path.suffix in ('.wav','.mp3','.ogg'))
 return run(['-i',str(file),'-ar',str(SR),'-ac','2','-f','s16le','-'])
def layer(name,start,peak,speed=1,dur=99,offset=0,attack=.004,release=.028,pan=0,af='',dest=fxbus,normalize=True):
 s=(read(name) if isinstance(name,str) else name)[time(offset):time(offset+dur*speed)]
 if speed!=1:s=audioop.ratecv(s,2,2,round(SR*speed),SR,None)[0]
 if af:s=filt(s,af)
 if pan!=0:
  s=audioop.tostereo(audioop.tomono(s,2,.5,.5),2,1-max(0,pan),1+min(0,pan))
 mult=(32767/max(1,audioop.max(s,2)) if normalize else 1)*10**(peak/20)
 t=time(start);end=min(len(s),len(dest)-t)
 for i in range(0,end,4*220):
  n=min(end-i,880)
  g=q(min((i+n/2)/max(1,SIZE*attack),(end-i-n/2)/max(1,SIZE*release)))
  x=t+i;dest[x:x+n]=audioop.add(dest[x:x+n],audioop.mul(s[i:i+n],2,mult*g),2)
def M(name,t,db,a,b,fi=0.03,fo=.25,af=''):
 layer(name,t,db,1,b-a,a,fi,fo,af=af,dest=score)
def V(start,begin,end,gain=-7,tempo=1,source='whis',bus=voice):
 f='highpass=f=95,acompressor=threshold=0.061:ratio=3:attack=5:release=101:makeup=2'
 if tempo!=1:f+=',atempo='+str(tempo)
 f+=',aecho=0.90:0.92:64|108:0.076|0.052'
 layer(source,start,gain,1,end-begin,begin,.026,.108,af=f,dest=bus)
def thud(t,db,low=41,d=.85):
 from array import array
 a=array('h')
 for i in range(int(d*SR)):
  v=i/SR;e=exp(-5*v/d)*q(v*175)
  p=tau*(v*low+2.3*(1-exp(-32*v)))
  a.append(int(23333*e*(sin(p)+.29*sin(2*p)+.09*sin(3*p))))
 layer(audioop.tostereo(a.tobytes(),2,1,1),t,db)
# The Moon. Split the downbeats and leave the blink exposed.
M('moon',0,-11.8,0,7.2,.05,1.25)
M('home',.12,-11.1,0,6.65,.15,.63)
M('moon',13.48,-17.4,7.99,15.94,.96,.82)
M('moon',21.39,-14.5,13.40,15.99,.62,.03)
M('moon',23.96,-5.5,23.96,40.62,.013,.65)
M('moon',49.05,-6.2,49.05,62,.55,1.54)
M('home',51.83,-9.5,87.24,98.73,.48,1.43,'highpass=f=155,atempo=1.152')
# Performance is timed separately from ambience. Mouth movement follows the dry dialogue.
V(14.75,.28,3.31,-5.6,.98)
V(17.22,7.03,9.84,-5.3,.968)
V(20.49,9.905,12.54,-5.7,.878)
V(39.98,4.10,5.0,-14)
V(42.17,49.38,50.30,-14,1,'en')
V(43.63,44.48,45.18,-10,1,'en')
V(44.66,43.48,45.38,-5.4,.79)
V(47.46,49.48,51.36,-10,1,'en')
result=bytearray(SIZE*2)
V(.12,45.46,47.66,-3.8,.9,bus=result)
write(out/'audio/sfx_vivian_return.wav',result)
env=[round(q((audioop.rms(voice[time(i/30):time((i+1)/30)],2)-270)/3170),3) for i in range(1860)]
(W/'mouth.json').write_text(json.dumps(env))
# Passage through the wood, sleepers, and shaft.
layer('amb_prologue_rain',.28,-20,1,4.8,0,1.2,1)
for t,p in [(.63,-.32),(1.12,.44),(1.62,-.50),(2.10,.30)]:layer('bat_wing',t,-24,.67,pan=p)
layer('prologue_approach',1.03,-10,1.22,4.35,6.6,.54,.36)
layer('lift_descent',2.38,-13,.89)
layer('chain_swing',3.61,-19,.7,pan=-.25)
layer('heavy_swing_02',4.57,-11,.75,pan=.47)
thud(5.25,-12,37)
layer('amb_mine_cave',3.61,-19,.78,4.27,0,.36,1.17)
layer('prologue_arrow',8.063,-11,1.47)
layer('prologue_dragon',8.28,-6,.9,1.62,0,.024,.27)
layer('arena_fall',8.48,-7,.79,1.45,0,.012,.20)
thud(8.48,-6.5,36)
layer('heartbeat',9.14,-6,.79)
thud(9.24,-8,54,.63)
thud(9.45,-11,43,.50)
layer('amb_prologue_rain',9.98,-15.9,1,14.42,.5,.52,.56)
for i,t in enumerate([10.12,10.69,11.32]):
 layer('prologue_knock3',t,-4,[.83,.87,.73][i],.214,0,.002,.031)
 layer('prologue_knock3',t+.115,-17,.67,.230,0,.002,.04,-.56)
 thud(t+.04,-10,69,.32)
layer('room_latch',13.50,-10,.79)
layer('gate',13.64,-12,.67)
layer('prologue_thunder',14.26,-16,1.07,3.20,0,.008,1.41)

layer('prologue_rewind',22.88,-19,1.9,1.32,.6,.4,.25)
# Disaster, four original boss timbres, and a rose striking the rails.
for i in range(8):layer('bat_wing',24.23+i*.18,-19-i,.63+i*.069,pan=sin(i)*.79)
layer('bell',25.44,-15,.40)
layer('prologue_thunder',25.86,-15,1.42)
layer('prologue_shatter',26.24,-11,.8)
layer('dig_scatter_02',26.60,-14,.74)
for i,(name,hit,t) in enumerate(zip(['brood_call','colossus_draw','duke_draw','warden_draw'],['silk','spore','blood','storm'],[28.22,29.97,31.97,33.89])):
 layer(name,t-.8,-14,.88,1.1,0,.014,.14)
 layer('arena_strike_'+hit,t,-7,.89)
 layer('heavy_hit_02' if i%2==1 else 'heavy_swing_01',t+.03,-12,.87)
 thud(t,-11,43-i)
layer('arena_fall',34.55,-13,.94)
for i in range(11):layer('step_wood_0'+str(i%2+1),34.73+i*.179,-14,.98+.013*i,pan=.055*i-.26)
layer('prologue_shatter',35.57,-13,.83)
layer('chain_swing',36.39,-17,.87)
layer('prologue_drop',37.51,-13,.54)
layer('prologue_dragon',37.94,-8,1.13,2.02,0,.29,.11)
thud(39.03,-8,32)
# A common game/film sample. The three pitches are also used at the playable extraction.
tic=bytearray(time(.96))
layer('extract_tick',0,-5,dest=tic)
layer('prologue_gears',0,-8,.81,.32,0,.003,.075,dest=tic)
layer('heartbeat',.018,-5,.87,dest=tic)
tic=filt(tic,'alimiter=limit=.89:level=false:latency=true')
write(out/'audio/sfx_east_gate.wav',tic)
layer('amb_mine_cave',39.93,-22,1,8.26,0,.36,.54)
layer('lift_latch',40.04,-11,.76)
for i in range(3):
 layer(tic,40.5+i,-5.6,1+i*.08)
 thud(40.5+i,-12,51+i*4,.49)
layer('prologue_gears',40.75,-21,1.17)
layer('prologue_arrow',43.27,-15,1.26)
layer('heartbeat',44.17,-17,.76)
layer('heartbeat',46.64,-19,.78)

# Strike, swing and fall.
layer('forge',49.59,-15,1.44,.26,0,.006,.11)
layer('prologue_ignite',49.61,-10,1.32)
layer('lift_latch',50.66,-16,.69)
layer('chain_swing',51.75,-24,.73)
layer('step_wood_01',52.31,-12,.8)
layer('step_wood_02',52.72,-11,.87)
layer('land_heavy',53.10,-8,.91)
layer('prologue_approach',52.26,-13,1.4,3.5,7.31,.45,.36)
for i in range(8):layer('bat_wing',54.43+i*.16,-18+i*.4,.81+i*.04,pan=cos(i)*.81)
layer('heavy_execute',55.91,-8,.76)
thud(55.95,-8,41)
layer('bell',56.17,-15,.68)

for name,bus in [('music',score),('effects',fxbus),('dialogue',voice)]:
 print(name, audioop.rms(bus,2),audioop.max(bus,2))
 write(W/(name+'.wav'),bus)
 run(['-i',str(W/(name+'.wav')),'-c:a','libmp3lame','-b:a','224k',str(out/'cinema'/('opening_'+name+'.mp3'))])
run(['-i',str(W/'music.wav'),'-i',str(W/'effects.wav'),'-i',str(W/'dialogue.wav'),'-filter_complex','amix=inputs=3:normalize=0,volume=1.12,alimiter=limit=0.88:level=false:latency=true',str(W/'mix.wav')])
