"""Type score. Times include the entry and release of each phrase. Bars are breath marks."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import sys, os
from functools import lru_cache
fonts=Path(os.getenv('VIGIL_FONTS','/System/Library/Fonts/Supplemental'))
language=sys.argv[1]
english=language=='en'
localized={
 "老铁匠　巴林": [
  "老鐵匠　巴林",
  "老鍛冶師　バリン"
 ],
 "你爹|下井那年，": [
  "你爹|下井那年，",
  "親父さんが|坑に下りた年、"
 ],
 "你还没|矿车高。": [
  "你還沒|礦車高。",
  "お前はまだ|鉱車より小さくてな。"
 ],
 "「巴林叔，|抱我高点。": [
  "「巴林叔，|抱我高一點。",
  "「バリンおじさん、|もっと上！"
 ],
 "我看不见！」": [
  "我看不見！」",
  "見えないよ！」"
 ],
 "「那……": [
  "「那……",
  "「じゃあ……"
 ],
 "我爹坐|后头那辆吧？」": [
  "我爹坐|後面那輛吧？」",
  "父ちゃん、|次のに乗ってる？」"
 ],
 "你趴我肩上|睡着了。": [
  "你趴在我肩上|睡著了。",
  "お前は俺の肩で|寝ちまった。"
 ],
 "我还在听。": [
  "我還在聽。",
  "俺はまだ|耳を澄ましてた。"
 ],
 "十年后": [
  "十年後",
  "十年後"
 ],
 "灰鸦古堡": [
  "灰鴉古堡",
  "灰鴉の館"
 ],
 "「可算开门了。」": [
  "「總算開門了。」",
  "「待ちくたびれたわ。」"
 ],
 "「怎么，|灰鸦家的小领主……": [
  "「怎麼，|灰鴉家的小領主……",
  "「ねえ、|灰鴉の若様……"
 ],
 "": [
  "",
  ""
 ],
 "腾不出间屋，": [
  "騰不出一間房，",
  "小さな吸血鬼を一人、"
 ],
 "收留一只|小吸血鬼？」": [
  "收留一隻|小吸血鬼？」",
  "泊めてくれない？」"
 ],
 "薇薇安说，|就借宿一晚。": [
  "薇薇安說，|就借住一晚。",
  "ヴィヴィアンが|一晩だけって。"
 ],
 "天刚亮，|她就来敲我的门。": [
  "天剛亮，|她就來敲我的門。",
  "夜明けに|うちの戸を叩いた。"
 ],
 "「门轴上|能抹点油吗？」": [
  "「門軸能不能|上點油？」",
  "「蝶番に|油を差してくれる？」"
 ],
 "「吵醒你啦？」": [
  "「吵醒妳啦？」",
  "「音で目が覚めたか？」"
 ],
 "「没。|他怕吵醒我，": [
  "「沒。|他怕吵醒我，",
  "「ううん。|起こさないように、"
 ],
 "每回都|托着门进来。」": [
  "每次都|托著門進來。」",
  "あの人、いつも|扉を支えるの」"
 ],
 "「那门|多沉啊。」": [
  "「那門|多沉啊。」",
  "「あんなに|重いのに……」"
 ],
 "教会的赎罪税": [
  "教會的贖罪稅",
  "教会の贖罪税"
 ],
 "白袍子|撂了话，": [
  "那群白袍子|放話了，",
  "白い法衣の連中が|言うには、"
 ],
 "月底交不齐，|就烧房子。": [
  "月底繳不清，|就燒房子。",
  "月末に払えなきゃ|家を焼く。"
 ],
 "「巴林，|旧测站那箱东西，": [
  "「巴林，|舊測站那箱東西，",
  "「バリン、|旧観測所のあの箱で、"
 ],
 "够交|几个月的？」": [
  "夠繳|幾個月的？」",
  "何か月分|払えるかしら？」"
 ],
 "薇薇安下井的第三夜": [
  "薇薇安下井的第三夜",
  "ヴィヴィアンが坑道に入って三晩目"
 ],
 "我在东井口|瞧见朵玫瑰。": [
  "我在東井口|瞧見一朵玫瑰。",
  "東の縦坑に|薔薇が一輪。"
 ],
 "头一个岔口，|又一朵。": [
  "頭一個岔口，|又一朵。",
  "最初の分かれ道に|もう一輪。"
 ],
 "旧测站　撤离闸": [
  "舊測站　撤離閘",
  "旧観測所　脱出ゲート"
 ],
 "「你会来接我的，": [
  "「你會來接我的，",
  "「迎えに|来てくれる……"
 ],
 "对吧？」": [
  "對吧？」",
  "よね？」"
 ],
 "「巴林叔，|门别闩。」": [
  "「巴林叔，|門別閂。」",
  "「おじさん、|鍵はかけないで」"
 ],
 "「打你爹走那晚起，": [
  "「打你爹走那晚起，",
  "「親父が行った晩から、"
 ],
 "我哪晚|闩过？」": [
  "我哪晚|閂過？」",
  "一度でも|鍵をかけたか？」"
 ],
 "鸦|巢": [
  "鴉|巢",
  "鴉の|巣"
 ]
}
Q=4
# Font size at 720p, tracking, paper tint, leading time and release.
styles={
 'aside':(22,18,5.7,3.3,(210,169,114),1.20,1.02),
 'smith':(36,35,1.35,.32,(237,226,205),1.10,1.04),
 'boy':(40,39,1.40,.32,(253,228,182),1.02,1.10),
 'viv':(38,37,1.15,.29,(251,223,210),1.00,1.03),
 'reply':(37,37,1.15,.29,(239,225,201),.97,1.04),
 'title':(104,55,19,3.95,(245,215,158),2.23,1.41),
 'roman':(21,21,5,5.0,(211,166,106),1.82,1.24)}
@lru_cache(100)
def face(size,style,en):
 if en:return ImageFont.truetype(str(fonts/'Baskerville.ttc'),size*Q,index=4 if style=='title' else (2 if style in ('viv','boy','reply') else 0))
 if language=='ja':
  path=os.getenv('VIGIL_MINCHO') or next(fonts.parent.glob('*明朝 ProN.ttc'))
  return ImageFont.truetype(str(path),size*Q,index=2 if style=='title' else 0)
 return ImageFont.truetype(str(fonts/'Songti.ttc'),size*Q,index=(1 if style=='title' else 6)+(language=='zh_tw'))
stream=open("lettering.bin","wb")
def line(start,end,y,who,zh,eng,x=94,cen=False,z=0,e=0,in_d=0,out_d=0,release=0,limit=450):
 # Each phrase is drawn at production resolution, then optically spaced on a common baseline.
 en=english or who=='roman'
 sz,esz,tracking,etracking,col,entry,finish=styles[who]
 s=e or esz if en else z or sz
 entry=in_d or entry
 finish=out_d or finish
 words=eng if en else zh
 if not en and language in ('zh_tw','ja'):words=localized[zh][language=='ja']
 if not words:return
 pieces=words.split('|')
 def set_type(s):
  f=face(s,who,en)
  pos=0; layouts=[]
  for piece in pieces:
   run=[]
   for j,c in enumerate(piece):
    # Set opening quotes outside the measure and close punctuation against the full stop.
    if not en and c=='「':pos-=s*.51
    if not en and c=='」' and j and piece[j-1] in '。？！':pos-=s*.32
    if en and c=='“':pos-=s*.33
    run.append((pos,c))
    if en:
     pos+=f.getlength(c)/Q+etracking
     if j+1<len(piece):pos+=(f.getlength(c+piece[j+1])-f.getlength(c)-f.getlength(piece[j+1]))/Q
    else:
     pos+=f.getlength(c)/Q+tracking
     if c in '，。？！、':pos-=s*.34
   layouts.append(run)
  return f,pos,layouts
 f,width,layouts=set_type(s)
 while width>limit:
  s-=1;f,width,layouts=set_type(s)
 if who not in ('aside','roman'):assert s>=29,(words,s)
 shift=round(x-width/2) if cen else x
 target_y=y+round(s*(.35 if not en else .29))
 group=len(pieces)
 lag=(.48 if who!='title' else .7)*entry if group>=2 else 0
 for u,run in enumerate(layouts):
  page=Image.new('L',(1280*Q,200*Q))
  d=ImageDraw.Draw(page)
  for dx,c in run:d.text((round((shift+dx)*Q),130*Q),c,fill=255,font=f,anchor='ls')
  l,t,r,b=page.getbbox()
  l=l//Q-15;t=t//Q-15;r=(r+Q-1)//Q+15;b=(b+Q-1)//Q+15
  w=r-l;h=b-t
  assert l>=0 and r<1280,(words,l,r)
  img=page.crop((l*Q,t*Q,r*Q,b*Q)).resize((w,h),Image.Resampling.LANCZOS)
  ypos=t+target_y-130
  frac=u/max(1,group-1)
  begin=start+lag*frac
  depart=end-(.21*finish*(1-frac) if group>1 else 0)
  duration=entry-lag
  fade=finish*(.83 if group>1 else 1.)
  assert depart-fade-(begin+duration)>.68,(words,depart-fade-begin-duration)
  mode={'title':2,'aside':1,'roman':1,'boy':3,'viv':4}.get(who,0)
  print('%.4f %.4f %.4f %.4f %d %d %d %d %d %d %d %d %d'%(begin,depart,duration,fade,l,ypos,w,h,*col,mode,release))
  # Separate coverage, compact diffusion and broad point-spread masks for ink and reflected light.
  for mask in (img,img.filter(ImageFilter.GaussianBlur(1.17)),img.filter(ImageFilter.GaussianBlur(4.25))):stream.write(mask.tobytes())
 if os.environ.get('PROOF'):print(round(start,2),s,shift,round(shift+width),words,file=sys.stderr)

# I. The cart. The child's question waits until the audience has looked inside.
line(.39,5.21,267,'aside','老铁匠　巴林','BALIN, THE SMITH',x=90)
line(.78,5.40,340,'smith','你爹|下井那年，','The year| your dad went down,',x=88,in_d=1.03)
line(1.93,5.56,401,'smith','你还没|矿车高。','you couldn’t see| over the cart.',x=88)
line(5.56,9.10,328,'boy','「巴林叔，|抱我高点。','“Uncle Balin,| higher!',x=92,limit=410,in_d=.88)
line(6.69,9.39,392,'boy','我看不见！」','I can’t see!”',x=94,limit=419,in_d=.73,out_d=1.04,release=1)
line(11.48,15.72,337,'boy','「那……','“Is Dad…',x=98,in_d=.96)
line(12.61,15.93,402,'boy','我爹坐|后头那辆吧？」','is he in| the next one?”',x=101,limit=403,in_d=.97,release=1)
line(16.00,20.36,326,'smith','你趴我肩上|睡着了。','You fell asleep| on my shoulder.',x=87,limit=410)
line(18.80,21.96,394,'smith','我还在听。','I kept listening.',x=87,z=40,e=38,in_d=1.06,out_d=1.23,release=1)
# II. The visitor. Give the door the first word.
line(22.00,25.13,319,'aside','十年后','TEN YEARS LATER',x=92,z=21,e=17,limit=415,in_d=.85,out_d=.94)
line(22.44,25.24,379,'smith','灰鸦古堡','Graycrow Keep',x=90,z=37,e=37,limit=398,in_d=.86,out_d=.94)
line(24.93,27.96,360,'viv','「可算开门了。」','“Took you| long enough.”',x=82,limit=389,in_d=.72,out_d=.80)
line(27.92,30.94,355 if not english else 325,'viv','「怎么，|灰鸦家的小领主……','“Well,| my little lord',x=76,z=33,e=36,limit=410,in_d=.82,out_d=.75)
line(28.60,31.02,387,'viv','','of House Graycrow…',x=76,in_d=.72,out_d=.70)
line(30.93,34.62,325,'viv','腾不出间屋，','Surely you have room',x=82,limit=387,in_d=.78)
line(31.65,34.73,386,'viv','收留一只|小吸血鬼？」','for one little| vampire?”',x=82,limit=390,in_d=.76,out_d=.92,release=1)
line(34.81,40.04,321,'smith','薇薇安说，|就借宿一晚。','Vivian said| she’d stay one night.',x=84,limit=439)
line(36.68,40.32,383,'smith','天刚亮，|她就来敲我的门。','At dawn| she knocked on my door.',x=84,limit=445)
line(40.39,44.93,314,'viv','「门轴上|能抹点油吗？」','“Could you oil| the hinges?”',x=91,limit=435)
line(42.47,45.24,403,'reply','「吵醒你啦？」','“Woke you up,| did it?”',x=155,limit=388,in_d=.83,out_d=.8)
line(45.14,49.85,323,'viv','「没。|他怕吵醒我，','“No.| He lifts the door',x=89,limit=416,in_d=.95)
line(46.32,50.08,386,'viv','每回都|托着门进来。」','so it won’t| wake me.”',x=89,limit=443,in_d=1.05)
line(50.13,53.82,359,'viv','「那门|多沉啊。」','“It’s such| a heavy door.”',x=89,z=41,limit=442,in_d=1.26,out_d=.87,release=1)
# III. One night. Then a question about months.
line(54.40,59.69,278,'aside','教会的赎罪税','THE CHURCH’S PENANCE TAX',x=81,limit=384,in_d=.85)
line(55.00,59.96,350,'smith','白袍子|撂了话，','If we don’t pay| by month’s end,',x=79,limit=397)
line(56.50,60.10,411,'smith','月底交不齐，|就烧房子。','they’ll burn| the house down.',x=79,limit=397)
line(60.20,64.96,256,'viv','「巴林，|旧测站那箱东西，','“Balin, that chest| at the old station…',x=81,limit=482)
line(61.98,65.20,322,'viv','够交|几个月的？」','how many months| would it buy us?”',x=81,limit=502,release=1)
line(65.44,71.72,274,'aside','薇薇安下井的第三夜','VIVIAN’S THIRD NIGHT BELOW',x=83,z=21,e=18,limit=420)
line(66.17,70.96,347,'smith','我在东井口|瞧见朵玫瑰。','One rose| at the East Shaft.',x=82,limit=427)
line(68.08,71.90,408,'smith','头一个岔口，|又一朵。','Another| at the first fork.',x=82,limit=427,in_d=.96,out_d=1.1,release=1)
line(72.20,77.70,277,'aside','旧测站　撤离闸','OLD STATION  ·  EXIT GATE',x=94,limit=401)
line(73.55,77.80,354,'viv','「你会来接我的，','“You’ll come back| for me…',x=94,limit=408,in_d=.8)
line(74.89,78.08,416,'viv','对吧？」','won’t you?”',x=94,z=39,in_d=.84,out_d=1.16,release=1)
# IV. Same address, now in the grown boy's voice.
line(78.39,82.42,350,'boy','「巴林叔，|门别闩。」','“Uncle Balin,| don’t bolt the door.”',x=87,limit=447,in_d=1.08)
line(82.42,87.22,320,'reply','「打你爹走那晚起，','“Since the night| your dad left,',x=87,limit=431)
line(83.95,87.57,386,'reply','我哪晚|闩过？」','have I bolted it| once?”',x=87,z=43,e=39,limit=439,in_d=1.14,out_d=1.37,release=1)
line(87.22,93.99,345 if not english else 363,'title','鸦|巢','CROW’S| NEST',x=303,cen=True,limit=508)
if not english:line(87.96,93.98,424,'roman','','CROW’S NEST',x=303,cen=True,limit=456)
stream.close()
