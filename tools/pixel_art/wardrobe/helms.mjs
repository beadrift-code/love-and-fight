import {ink,ivory,brass,gold,ramp,thread} from './loom.mjs'

// A fitted shirt has no head. Each open helm carries the same hairline, cheek,
// near eye and foreshortened far eye. The starter keeps its animated face.
const steel='323342 576274 9cabb6 e0b464', iron='262430 474452 847b7a c69253'
const red='44182b 982239 dc4350 f7bf5e', copper='4a2930 925038 ce8150 f2c071'
const linen='62504b b49b7d e5cfa3 f5dcad', night='211e31 383753 686483 c8ae8c'
const gilt='55322b ab6c35 e8ad52 ffdf8b', silver='334158 6883a3 bbddeb f3d491'
const specs={
  helm_leather:'342338 4c3e54 786877 dd5b4f',
  helm_t1_miner:copper,helm_t2_steel:steel,helm_iron_sallet:iron,
  helm_t2_hood:night,helm_t3_bone:'57413f ae8b65 e7cf99 fff2d3 f3654a',
  helm_t4_inquisitor:'322c40 676278 aba2a5 ffbc60',
  helm_t4_mithril:silver,helm_abyss_crown:iron,helm_t5_dragon:'2a1f2e 503944 91604e ff9741 f5472c',
  helm_t6_crimson:red,helm_t6_void:gilt,
  bell:linen,rag:'382534 6d4650 9e6a68 ab7555',bowl:'393239 6e5c53 9f8a79 d8ab71',
  cinder:'472f32 7d4735 c68142 ffcb62 6db8b4',ruby:'49182d 86273b bf4443 ecb568',
  quartz:'513335 936342 c88d54 e7b661',stag:'392e33 7a6355 c2a078 e9bd73',
  veil:'67584e a98e73 d5c9aa fde7b5',pliers:copper,
  moth:'31203a 613650 a26170 f0af53',hound:iron,vessel:red,
  lens:'272732 433c41 a98961 e1b466 5de9d6',kiln:'593332 99643c e8a860 fff0c0',
  lion:'24283a 42536d 7a8ba3 f3b957',raven:'20192b 38304b 645475 dca04a f43245',
  clock:gilt,deep:'26212d 4a4041 8a7156 e7a14d',
}
function face(p) {
  p.stamp(12,6,{k:ink,b:'4b2634',s:'70393b',r:'b85c43',m:'ca7755',d:'e98f65',f:'ffbe8a',
    w:'ffe0a8',p:'fff7d4',o:'a44a37'},
    '...bbbbbbbbbbb..../.bbsssrssrssssbb../bssrrrsmrmrrsssb../bsrrssmssmdmsmmsb./bssrsbsddmmmmmmmb./bsrsbbdddbbbfffdb./bssbsddfffffwwffdk/bsbmbmdffppkkwfpfk/bbdfmbdffpookwfkkk/.bmdbbdffpkkkwfkkk/.bsbssmdffwwwwffdb/..bbsbmmddfffdffdb/...bbbsmdfffffffmb/......bsmmdfffmmb./........bsmmmmmb..')
}
export function helm(p,item){
  const id=item.id.replace('helm_guild_','')
  const r=ramp(specs[id]),{shadow:s,body:b,light:l,edge:h,trim:g,low:z,rim:t,accent:a}=r
  const {dot,box,line,fill,stamp}=p, c=thread(r)
  if(id==='helm_leather'){
    // The moving feather and hatband belong to the existing starter mantle.
    fill(s,9,11,11,6,15,4,25,4,29,8,30,11)
    fill(b,10,9,14,5,24,5,27,8,17,8)
    line(l,12,7,15,5,20,5)
    fill(s,6,12,14,10,28,9,34,8,32,11,19,13,7,13)
    line(l,7,12,19,11,30,10,33,9)
    p.outline()
    return
  }
  face(p)
  function shell(x,y,w=31){
    fill(s,x,12,x+1,y+4,x+5,y+1,x+10,y,w-6,y+1,w-2,y+4,w,11)
    fill(b,x+2,10,x+3,y+4,x+7,y+1,w-7,y+1,w-3,y+4,w-1,9)
    fill(l,x+4,y+5,x+7,y+2,w-9,y+1,w-6,y+2,w-8,y+3,x+8,y+3,x+6,y+6)
    line(h,x+6,y+3,x+9,y+2)
    line(z,x+2,10,w-3,9)
    fill(s,x+1,11,x+7,11,x+6,18,x+9,20,x+3,19,x+1,16)
    line(b,x+3,12,x+4,17,x+6,19)
    line(l,x+2,12,x+3,16)
  }
  function brim(x,y,end,material=l){
    fill(z,x,y+1,15,y-2,end-3,y-3,end,y-1,21,y,x,y+2)
    line(material,x,y,15,y-2,end-4,y-3,end,y-2)
    line(h,x+4,y-1,x+9,y-2)
    for(let i=14;i<end-4;i+=6)dot(t,i,y-1-Math.round((i-14)/14))
  }
  function mask(x=17,y=11,end=30){
    fill(ink,x,y-1,end,y-2,end,17,end-4,21,x+1,19)
    fill(s,x,y+2,24,y+3,end,13,end-1,17,26,20,x+2,18)
    fill(b,22,y+3,27,14,26,19,23,18)
    line(l,26,14,26,19)
    line(g,x,y,25,y+1,end-1,y)
    line(t,x,13,20,18,25,20)
    box(a===ivory?'efad53':a,22,12,3,1)
    for(let i=21;i<=29;i+=2)line(ink,i,15,i,17)
  }
  function lamp(big,guard){
    const x=big?23:24
    fill(t,x,5,26,3,30,3,33,6,33,11,30,13,25,13,x,10)
    stamp(24,4,{...c,y:'ffbd42',o:'ee6a20',q:'fffbd9'},
      '.kttggtk./ktggggggk/kltoyyotg/ktoywwyog/ktowqqyog/ktoyqqyog/ktoyyyyog/kttoyoott/.ktgggtk.')
    if(guard){
      line(brass,x,6,33,6)
      line(g,25,5,25,11)
      line(brass,31,5,31,11)
      line(h,27,4,29,4)
    }
    box('ffffcf',28,8,2,2)
  }
  function hood(x,y){
    fill(s,x,17,x+1,10,x+5,y+3,17,y,25,y+1,30,y+4,32,11,27,9,20,10,17,14,15,20,x,21)
    fill(b,x,16,x+2,10,x+6,y+3,17,y+1,25,y+2,29,y+5,23,y+3,17,y+5,x+4,15)
    line(l,x+2,10,x+6,y+3,17,y+1,22,y+1)
    line(z,x+1,17,11,16,15,13)
    line(l,13,20,16,13,20,9,27,8,31,10)
    line(z,x,20,11,18,14,18)
    line(b,11,13,14,9,18,7)
  }
  function leaves(x,y,dir,count){
    for(let i=0;i<count;i++){
      const u=x+i*3*dir,v=y-i
      fill(t,u,v,u-dir*2,v-1,u-dir*3,v-5,u,v-3,u+dir,v-1)
      line(g,u-dir*3,v-5,u,v-2)
      dot(h,u-dir*2,v-4)
    }
  }
  function gem(x,y,color){
    stamp(x-2,y-2,{...c,a:color},'..g../.gwt./gwatg/.tat./..t..')
  }
  const lanterns=['helm_t1_miner','helm_iron_sallet','quartz','deep']
  switch(id){
    case 'bell':case 'helm_t2_hood':case 'rag':case 'moth':
      hood(id==='bell'?6:id==='rag'?8:id==='moth'?4:7,id==='rag'?4:2)
      if(id==='bell'){
        line(t,13,7,20,2,25,4)
        for(let i=0;i<4;i++)line(s,11+2*i,9-2*i,13+2*i,10-2*i)
        fill(b,6,16,10,20,6,23,4,21)
      }else if(id==='rag'){
        fill(s,16,15,23,17,30,15,30,19,26,21,19,20)
        line(l,17,16,23,17,29,16)
        line(b,19,19,24,20,27,19)
        fill(s,9,6,4,7,8,9,5,13,11,11)
        box(t,11,7,3,2)
      }else if(id==='moth'){
        stamp(7,7,c,'ll.....lg/glg.h.glg/.tgggggt./..tgwgt../.lgtgtgl./.gt.g.tg.')
        line(g,15,18,18,11,23,8,29,9,31,11)
        dot(g,10,5)
      }else{
        line(b,12,16,7,21,2,22,6,19)
        line(s,6,13,5,18,9,19)
        line(l,15,13,19,10,23,9)
      }
      break
    case 'veil':case 'helm_t4_mithril':case 'raven':case 'helm_t6_void':case 'clock':
      fill('492836',9,14,9,8,13,5,18,4,26,5,30,10,22,8,18,12,15,18,12,19)
      line('914438',11,12,14,8,20,6,26,7)
      line('bd6747',14,9,17,7,19,7)
      if(id==='veil'){
        leaves(10,12,1,7)
        leaves(31,9,-1,2)
        line(g,9,12,18,10,27,8)
        line(b,9,11,7,16,4,18,3,21)
        line(h,10,12,9,16,6,20)
      }else if(id==='raven'){
        for(let i=0;i<5;i++){
          let x=3+4*i, y=3-Math.min(1,i)+Math.max(0,3-i)
          fill(z,x,y,x+5,y+3,x+8,10,x+4,11,x,8)
          line(b,x,y,x+1,y+4,x+6,10)
          line(l,x+1,y+2,x+2,y+4)
        }
        line(t,8,11,17,10,24,8,30,9)
        line(g,9,11,17,9,24,7,28,8)
        gem(25,8,a)
      }else if(id==='clock'){
        for(const path of [[7,11,9,6,14,3,23,2,30,5,32,10],[9,5,18,6,28,11,32,9],[11,12,16,6,24,3,29,3,26,6,17,11],[20,1,20,10]]){
          line(t,...path.map((n,i)=>i%2?n+1:n))
          line(g,...path)
        }
        gem(26,8,'5cbba8')
        dot(h,20,1)
      }else{
        const moon=id==='helm_t4_mithril'
        for(let i=0;i<4;i++){
          const x=9+i*6,y=moon?4:2+(i%2)
          fill(b,x,11,x-1,y+3,x,y,x+2,7,x+5,9)
          line(l,x,y,x+1,7,x+4,9)
          dot(h,x,y)
        }
        fill(s,9,10,19,8,26,7,31,9,28,10,25,12,20,10,15,13,13,18,11,16)
        line(l,10,10,18,9,25,8,30,9)
        if(moon){
          stamp(20,1,c,'l......l/hl....hl/.hl..hl./.lhhhl../..lll.../')
          gem(24,8,'65c9f4')
        }else{
          line(g,12,3,15,7,19,9,24,2,30,10)
          gem(25,8,'c06538')
        }
      }
      break
    case 'ruby':
      fill(s,8,12,6,9,7,6,14,3,24,2,30,5,31,8,28,10,17,10,12,15,10,20,7,18)
      fill(b,7,9,9,6,16,3,24,3,27,5,21,7,12,8)
      line(l,8,7,13,5,18,4,20,4)
      line(l,14,10,21,6,28,7)
      line(t,13,11,22,9,29,9)
      fill(b,12,11,9,15,6,19,6,16)
      gem(14,10,'fc3249')
      break
    case 'lens':case 'cinder':
      shell(9,id==='lens'?2:4,30)
      if(id==='lens'){
        fill(s,9,7,6,9,6,13,10,15,13,11,22,9,30,8,30,5,23,4)
        for(let x=7;x<28;x+=3){
          const y=11-Math.floor((x-7)/4)
          line(l,x,y,x+1,y-2,x+2,y-1)
          line(h,x+1,y-2,x+2,y-2)
        }
        box(t,9,12,2,8);dot(g,9,19)
      }else{
        mask(17,13,30)
        for(let x=19;x<30;x+=2)dot(l,x,17)
        line(g,10,8,21,9)
      }
      for(let i=0;i<2;i++){
        const y=(id==='lens'?5:9)-i
        stamp(18+i*7,y,c,'..ggg../.gwhlg./glsbbsg/glazzzg/tszbsst/.tssst./..ttt..')
      }
      break
    default:{
      const low=['bowl','helm_t2_steel','helm_t1_miner','lion','quartz'].includes(id)
      shell(id==='bowl'?8:10,low?3:2)
      if(low||lanterns.includes(id))brim(id==='bowl'?4:7,12,id==='bowl'?34:33)
      if(!low&&!lanterns.includes(id)&&id!=='pliers')mask()
      if(lanterns.includes(id)){
        if(id==='helm_iron_sallet'){
          line(l,13,4,16,3,22,3,25,4)
          for(let y=12;y<=18;y+=3)line(b,14,y,9,y+2,7,y+2)
        }else if(id==='quartz'){
          line(g,11,10,19,3,24,3,26,5)
          line(brass,10,10,8,12,6,17,9,17)
        }else if(id==='deep'){
          mask(17,12,30)
          stamp(6,5,c,'..tlllbb./.tllbbslb/tlbssttsb/lbslgttbs/lbsglbbss/slsbblbs./.bsssss../..bbb..../')
          for(let i=0;i<3;i++)line(l,20+3*i,15,21+3*i,19)
          line(g,16,8,21,3,26,2)
        }else{
          line(g,12,8,20,7,25,7)
          box(brass,13,5,4,2)
        }
        lamp(id==='deep',id==='quartz'||id==='deep')
      }else if(id==='bowl'){
        line(l,17,3,17,9)
        for(let x of [11,17,23,29])dot(h,x,10)
      }else if(id==='helm_t2_steel'){
        line(h,18,3,19,9)
        line(b,28,12,30,16,29,18)
        box(l,11,12,3,5)
      }else if(id==='helm_t3_bone'){
        // Cheekbone flares and the two visible long teeth break the round sallet outline.
        fill(s,8,13,12,10,15,14,13,17,9,16)
        line(l,9,13,12,12,14,15)
        line(h,20,20,20,22)
        line(l,26,20,26,22)
        stamp(14,6,c,'..bblllllllb..../.bllhhhhhhllbb../bllhhhhhhhhhllb./bllhhhhhhhhhhhlb/blhhhhhhhhhhhhll/slbbllhhhhhlllbs/slkkkkblllbkkkks/bskkkkalblakkkks/bsskkkslllbkkksb/.slssbllsbllssb./..blhllskkllbl../..sblhbskkslhb../...sbhlllllhb.../...blblblblbl.../....lslslsls..../')
      }else if(id==='stag'){
        for(const path of [[16,9,10,7,7,4,7,2],[11,7,6,7,3,5,2,3],[9,6,11,3,11,2],[27,7,31,6,34,3,34,2],[31,6,35,6,37,4],[29,6,29,3]]){
          line(t,...path.map((n,i)=>i%2?n+1:n))
          line(g,...path)
        }
        line(g,15,9,30,8);line(g,24,6,25,18)
      }else if(id==='helm_t5_dragon'){
        for(const x of [10,29]){
          const d=x===10?-1:1
          fill(z,x+1,9,x+5*d,8,x+7*d,4,x+6*d,1,x+4*d,5,x,6)
          line(l,x+6*d,2,x+4*d,6,x,7)
          dot(g,x+3*d,7)
        }
        fill(b,19,7,25,4,28,6,25,12)
        line(g,22,13,26,12,29,12)
      }else if(id==='helm_t6_crimson'){
        fill(s,23,4,20,2,13,1,7,3,3,8,6,15,6,9,10,6,17,5)
        line(l,21,3,13,2,8,4,5,8)
        line(b,14,4,9,5,8,9)
        line(g,15,11,22,8,24,8,27,11,31,10)
        box(g,16,4,3,3)
        dot(h,16,4)
      }else if(id==='hound'){
        fill(b,10,8,9,2,14,4,15,7)
        fill(l,24,12,30,10,35,14,34,16,26,18,20,15)
        line(s,23,13,33,15)
        box(ink,33,14,3,2)
        dot(g,26,11)
        box(ink,26,14,2,1)
        box(ink,29,15,2,1)
      }else if(id==='lion'){
        stamp(18,4,{...c,o:brass},'ggo.....ogg./oggogggoggo./.ogggwgggo../.gogggggogo./..gkooogkg../.oggogoggo../.goowggwoog./.ooogkkgooo./..ogoogoog../....ogggo...')
        line(g,10,10,13,6,16,6,17,8)
      }else if(id==='kiln'){
        stamp(15,1,c,'...h..g..../.g.hh.g.g../.hghhgh.hg./hghhhghhhg./.gghhghhgh./..ggghhgg../...ggggg...')
        line(g,14,10,22,8,31,10)
        line(l,18,11,20,18)
      }else if(id==='helm_abyss_crown'){
        for(let i=0;i<4;i++){
          const x=9+6*i
          fill(t,x,3,x,8,x+6,8,x+6,2,x+4,5,x+2,6)
          line(g,x,3,x+2,6,x+4,6,x+6,3)
        }
        line(g,9,8,28,7)
        gem(23,7,'e94b48')
      }else if(id==='vessel'){
        fill(g,18,6,26,6,24,9,23,10,25,11,20,11,22,10,21,9)
        line(h,18,6,25,6)
        line(t,15,10,25,13,30,11)
        line(g,25,13,25,19)
      }else if(id==='pliers'){
        fill(s,10,8,9,15,13,19,17,18,18,12,27,11,31,10)
        line(g,12,9,16,6,23,5,31,9)
        for(let x=10;x<=16;x+=3)box(l,x,16+(x%3),2,4)
        gem(15,12,brass)
      }else if(id==='helm_t4_inquisitor'){
        line(g,22,3,23,10,26,13,26,19)
        line(h,15,8,24,9,29,8)
        line(l,12,8,12,3,16,6)
        for(let y=14;y<=18;y++)dot(l,18,y)
      }else throw Error('Unpainted helmet '+id)
    }
  }
  p.outline()
}
