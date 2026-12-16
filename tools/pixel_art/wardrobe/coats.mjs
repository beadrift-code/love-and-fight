import {ink,ivory,brass,gold,ramp,thread} from './loom.mjs'

// Dye ramp, shoulder cut, bodice, hem, trailing panel and hip fitting.
// Named cuts are shared by a craft, not tied to a quality tier.
const cuts={
  arm_t1_padded:'615044 ab8968 e7ce96 bf9560 | roll quilt 34',
  arm_t1_leather:'4a2d2c 875035 c68350 da9b55 | strap cross 33',
  rat:'423137 64504b 9c8261 c8a078 | torn patch 37 rag',
  thorn:'4a2027 853335 b8573d e2a468 | puff lace 35',
  sexton:'54352a 895532 b78953 d3b680 | folded rope 40 habit cross',
  fox:'71311d b95121 e68d35 ffd788 | fox clasp 38 pelt',
  barrel:'403343 79635c af9681 d8b978 | bands rivet 36',
  arm_hunter_coat:'212138 394764 677896 e2ae5b | raven cross 39',
  arm_t2_chain:'34303a 675953 a6998b b77448 | mesh cross 35',
  lamp:'633a29 b56b2a d09a42 ffcb65 | cape clasp 38 short lamp',
  shroud:'43343b 64545a 998281 d3b496 | rag mesh 36 wrap',
  vial:'592337 912d41 c66250 f4b466 | rose clasp 40 skirt',
  votive:'52463e a59880 e9dcb6 f4bb61 | cap crosslet 37 banner',
  forge:'42272b 754231 ae6d39 c49665 | apron scales 39 - tongs',
  arm_t3_brigandine:'403039 6c4843 9d7260 ce9962 | stud scales 35',
  arm_t3_spider:'231e31 3a344b 665775 9985be | web lace 34 fork',
  sapper:'423c3d 766658 c1976b e7c17f | rope breast 35 - rope',
  leech:'4b1e30 972f3c d96046 ec965d | redscale scales 38 fins',
  vow:'817261 ccb291 fff1ce eed192 | leaves clasp 41 habit',
  stag:'253935 3b5b4b 799169 eeb462 | antler hunt 37 pine',
  kite:'41343f 796861 b49c7b ebcd9a | wing cross 36 wing',
  arm_inquisitor_plate:'2d2039 674168 9e7896 f6b957 | spire crosslet 38 split',
  arm_t4_bloodcoat:'461a32 8a1932 ca3044 f3b64e | braid waistcoat 40 split',
  shaft:'352733 5e4441 947055 db9b47 | guard waistcoat 41 skirt wheel',
  monk:'696068 af927c ebdfb0 f3ddb2 | hood mesh 39 habit',
  wolf:'262231 493944 897377 e2d7bd | wolf cross 40 pelt',
  eclipse:'232235 45445d 84849e e3e1ca | crescent breast 35 fins',
  clock:'492f2c 8d5132 c88b55 efba5e | linen waistcoat 36 - watch',
  arm_t5_obsidian:'1d1c2e 393848 716c7a cf8a50 | spike breast 36 fins',
  arm_t5_astral:'25415d 567f9c a5d4df e3fafa | moon breast 35 star',
  wine:'500d27 9f1532 e3384a ffd37c | ruff waistcoat 41 silk',
  choir:'796153 d4b688 fff0cb f7c05c | star clasp 42 habit',
  gryphon:'1f2946 364b73 7088a9 fdc157 | eagle hunt 36 wing',
  wisp:'34243f 653958 aa6085 f1ae72 | cowl mesh 38 rag',
  gild:'563032 9a6637 e3a445 ffd97d | scroll hunt 36 fillet',
  arm_crimson_aegis:'4d1329 a52337 f34342 fcc166 | tower breast 37 split',
  arm_t6_sovereign:'232737 435668 82919b ffca62 | sun crosslet 36 banner',
  abyss:'241f29 46363b 846253 fca547 | fur cross 39 pelt lantern',
  oracle:'1b2032 30344c 656889 e7d6b6 | quill clasp 42 wing coin',
  envoy:'8e2530 c74c3e f5d790 ffc059 | flag waistcoat 41 banner',
  night:'211d30 41384b 716077 fc423c | blade scales 39 fins',
  celestial:'53302c 9c5936 d99244 ffda72 | jewel breast 40 star dial',
}
export function design(item) {
  const key=item.id.replace('arm_guild_','')
  const [palette,spec]=cuts[key].split(' | ')
  const [cap,chest,hem,tail,pendant]=spec.split(' ')
  const r=ramp(palette)
  return {key,cap,chest,hem:+hem,tail,pendant,r,c:thread(r)}
}

export function coat(p,item) {
  const {key,cap,chest,hem,tail,pendant,r,c}=design(item)
  const {low:z,shadow:s,body:b,light:l,trim:g,rim:t,edge:h}=r
  const {fill,line,box,stamp,dot}=p
  const heavy=item.cut==='heavy', light=item.cut==='light', wide=heavy?11:light?14:13
  const hemX=heavy?11:wide-Math.floor((hem-32)*.52)
  // Split skirts clear the moving knees. A fauld breaks into short overlapping plates.
  const edge=heavy?29:light?26:27
  fill(z,wide,24,15,20,25,20,edge,23,edge-2,31,edge,hem-2,25,hem,22,34,18,hem-1,hemX,hem-2,wide+2,31)
  fill(s,wide,26,24,25,edge-1,30,24,33,17,hem-2,hemX+1,hem-2,wide+2,31)
  fill(b,16,30,23,31,16,hem-3,12,hem-3)
  line(l,15,31,hemX+2,hem-3)
  fill(b,24,32,edge-1,31,edge,hem-3,25,hem-2)
  line(t,hemX+1,hem-2,16,hem-2,20,hem-5)
  if(heavy||chest==='scales'){
    for(let n=0;n<3;n++){
      const x=12+n*5
      fill(s,x,31,x+5,31,x+5,hem-3,x+2,hem-1,x-1,hem-3)
      line(l,x,32,x+4,32)
      line(t,x-1,hem-3,x+2,hem-2,x+5,hem-3)
    }
  }else if(hem>=37){
    line(g,20,33,17,hem-2,hemX+2,hem-2)
    line(t,25,33,27,hem-2)
    line(z,14,33,hemX+3,hem-4)
  }
  // Curved breast and receding shoulder for a right-facing three-quarter stance.
  fill(s,wide+2,29,wide,23,16,19,20,20,25,20,edge,23,edge,26,edge-3,31,16,31)
  fill(b,16,21,25,20,edge,23,edge-1,27,23,30,17,28)
  line(l,16,21,22,23,25,21,edge,23)
  line(z,16,19,23,22,27,19)
  line(g,16,20,23,23,26,20)
  if(heavy){
    fill(l,19,23,23,24,21,25,18,24)
    line(z,16,26,24,29,29,26)
    line(t,15,27,23,30,28,28)
    line(g,16,27,20,28)
    line(h,26,24,28,23)
  }
  if(chest==='mesh'||chest==='quilt'||chest==='scales'||chest==='rivet'){
    for(let y=23;y<30;y+=3)for(let x=13+(y%2)*2;x<28;x+=4){
      line(s,x,y,x+2,y+2,x+4,y)
      if(chest==='scales')line(l,x,y,x+2,y+1,x+3,y)
      else if(chest==='quilt')line(l,x,y+1,x+2,y-1)
      else dot(chest==='mesh'?l:g,x+1,y)
    }
  }
  if(chest==='cross'||chest==='rivet'){
    line(z,15,21,26,31)
    line('9b5636',15,20,27,30)
    line('673b31',16,20,28,30)
    box(t,20,24,4,4);box(s,21,25,2,2);line(g,20,25,22,24)
  }else if(chest==='rope'){
    line(t,12,30,23,32,28,30)
    line(g,24,32,23,37);dot(ivory,23,36)
  }else if(chest==='patch'){
    box('664537',15,25,5,4);line(t,15,25,17,25)
    box(s,8,33,3,3);box(b,12,35,3,2)
  }else if(chest==='crosslet'){
    stamp(20,21,c,'...g.../..ghg../...g.../gghwhgg/.ttgtt./...g.../...g.../..tgt../...g...')
  }else if(chest==='waistcoat'||chest==='clasp'||chest==='lace'){
    fill(z,17,20,23,22,27,20,24,30,22,30)
    line(t,17,20,18,24,21,24,23,30)
    line(g,27,21,25,24,26,25,24,30)
    for(let y=24;y<=29;y+=2) {
      if(chest==='lace')line(l,20,y,24,y+2)
      dot(g,23,y)
    }
    if(key==='wine'||key==='clock'){
      stamp(20,20,{...c,f:'fff3cf',d:'ccab84'},'dfffffd/.dfdfd./.fdfdf./dffdffd/.dfffdd/.ffdfd./.dd.ff./....d..')
    }
    if(key==='envoy'){
      fill('edd7a6',14,22,19,21,22,30,15,30)
      line(g,23,24,27,22,24,27)
    }
  }else if(chest==='hunt'){
    line(t,16,22,18,26,22,26,24,29,26,25,29,23)
    line(g,17,21,19,25,22,24,24,26,27,24,28,21)
    dot(ivory,23,26)
  }
  if(cap==='crescent'||cap==='jewel'||cap==='moon'){
    stamp(20,22,c,'..ggg../.hzzzg./gzslzzg/gzlgzzg/tzzslzt/.tzzzt./..ttt..')
    if(cap==='crescent')box(ink,23,22,3,6)
  }
  if(cap==='blade')line(g,16,22,22,26,24,29,25,26,29,23)
  // Upright collar, receding waist, and a bright forward edge. A single
  // uninterrupted value group remains visible between the arm and the hand.
  fill(s,14,20,16,18,21,20,23,22,17,23)
  line(l,14,20,16,18,20,20)
  if(heavy){
    fill(z,19,24,24,26,edge,24,edge-1,28,23,30,20,28)
    line(l,20,26,24,28,edge-1,26)
    line(g,23,29,edge-2,28)
    line(h,edge-3,22,edge-1,23)
    dot(h,24,27)
  }else if(light){
    line(z,22,23,24,26,24,29)
    line(t,23,23,25,26,25,29)
    dot(h,24,24)
  }else{
    line(t,21,22,25,25,edge-1,25)
    line(s,22,27,25,29)
    dot(h,edge-1,23)
  }
  const belt=heavy?13:15
  if(chest==='lace'){
    fill(z,19,23,23,25,25,24,24,30,20,29)
    for(const y of [24,27]){
      line(l,20,y,24,y+2)
      line(t,24,y,20,y+2)
    }
    dot(h,22,25)
  }
  box(z,belt,30,edge-belt,3)
  line(t,belt+1,30,22,31,edge-1,30)
  box(t,22,30,4,3);box(s,23,31,2,1);line(g,22,30,25,30);dot(h,22,30)
  if(pendant)line(t,13,31,11,34)
  if(tail==='rag'||tail==='pelt'){
    for(let i=0;i<4;i++)fill(i%2?s:b,9+2*i,34,11+2*i,34,8+2*i,hem+i%3)
  }
  p.outline()
}

// Painted in torso space. It can overlap the strap, but never turns with the wrist.
// Coordinates are for a standing frame with the humerus centred on (20,24).
export function shoulder(p,item) {
  const {cap,r,c}=design(item)
  const {low:z,shadow:s,body:b,light:l,trim:g,rim:t,edge:h}=r
  const {fill,line,box,stamp,dot}=p
  const fringe=(edge,color,shade)=>{
    for(let i=0;i<5;i++){
      const x=5+i*3,y=21+Math.abs(i-3)
      fill(shade,x,y,x+4,y-2,x+5,y+1,x+1,y+5,x+1,y+3,x-2,y+5)
      line(color,x,y+2,x+2,y-1,x+4,y-1)
      line(edge,x,y+2,x+2,y)
    }
    line(color,8,23,12,20,17,20,21,22)
  }
  function plates(n,x=8,y=19){
    for(let j=n-1;j>=0;j--){
      const u=x+1-Math.floor(j*.5),v=y+3*j
      fill(z,u-1,v+4,u+2,v+1,u+6,v,u+10,v+3,u+9,v+6,u+5,v+4,u,v+6)
      fill(b,u,v+4,u+2,v+1,u+6,v+1,u+9,v+3,u+5,v+3)
      line(l,u+1,v+3,u+3,v+1,u+6,v+1,u+8,v+2)
      line(t,u,v+5,u+5,v+3,u+9,v+5)
      line(g,u+3,v+4,u+5,v+3,u+7,v+4)
      dot(h,u+3,v+1)
    }
  }
  function folds(x,y,n){
    fill(s,x,y+n,x+3,y+1,15,y,19,21,17,25,x+1,y+n+1)
    fill(b,x+1,y+n-1,x+4,y+1,14,y+1,18,22,14,23)
    line(l,x+1,y+n-2,x+4,y+2,14,y+1)
    line(t,x,y+n,12,24,16,24)
    line(z,10,24,14,21)
  }
  switch(cap){
    case 'antler':
      folds(5,19,9)
      for(const path of [[15,23,11,20,8,17,5,16,3,12],[7,16,8,12,7,10],[11,20,12,16,11,14],[4,15,1,14]]){
        line('70402a',...path.map((v,i)=>i%2?v+1:v))
        line(g,...path)
      }
      line('aade80',3,21,9,23,13,22)
      for(let x=4;x<10;x+=2)line('509052',x,22,x-2,19)
      stamp(12,21,c,'.ttt./tgwgt/tgsgt/.tgt./..t..')
      break
    case 'eagle':
      fringe(g,brass,'553933')
      stamp(5,15,{...c,o:brass,d:'673438'},
        '...g...g......../.g.oggogggg...../..ogwwwgggogg.../gggghgggwwwwog../.ooooggggoooggo./..ggggogkkwkoggg/.gooogggdokgwwgg/..oggggoottggotg/.ggoggoooddgt..o/..ooggoood..g.../.g.ogoood......./..oogood......../..og.od........./..o.............')
      break
    case 'fox':case 'wolf':{
      const pale=cap==='wolf'
      const fur=pale?'d9d2bb':'f68831'
      const skin=pale?'98918a':'c34d22'
      fringe(fur,skin,s)
      stamp(7,15,{...c,x:fur,m:skin,f:'fff0be'},
        '.m......m.../.xm....mx.../.xfmmmmfx.../.mxxxxxxm.../mmxmmxmxmm../xmmfkxmkfm../.mfffxxffm../.mxffmkfmm../..mfffffx.../.m.mxffx.m../....mxm...../.....m......')
      line(fur,18,22,21,20,25,21)
      break
    }
    case 'fur':
      fringe('bda387','816957','392934')
      stamp(6,17,c,'...ssl.ls..../..sblbllbs.s./.ssblssblbls./.slbsbssbbbll/sblsbslszbbs./sbszsbzzbsbs./sz.szss..zs../z..z.z....z..')
      line('b79a77',14,19,16,18,19,20,22,21)
      break
    case 'quill':case 'wing':case 'raven':
      for(let i=3;i>=0;i--){
        const x=(cap==='quill'?1:cap==='wing'?4:6)+i,y=23+i*3
        fill(z,x,y,11,y-6,16,18+i*2,17,21+i*2,12,y-2,x+2,y)
        line(b,x,y,10,y-4,15,y-5)
        line(l,x+1,y-1,10,y-5,14,y-5)
      }
      if(cap==='quill')line(g,17,20,14,23,10,24)
      break
    case 'braid':
      fill(s,7,26,7,22,11,19,17,20,18,24)
      for(let i=0;i<6;i++){
        const x=7+i*2,y=23-Math.min(i,3)
        line(t,x,y,x-1,y+5)
        line(g,x,y,x,y+4)
      }
      line(g,6,23,11,20,17,20,18,22,8,24)
      line(h,9,21,12,20)
      line(g,17,21,20,26)
      break
    case 'ruff':
      folds(8,20,7)
      line(g,8,24,11,21,15,22,19,26)
      stamp(13,18,{...c,f:'fff4cb',i:'d9ae8b'},
        'fi.fi........../iffifi.f......./ifffififf....if/.ifffifififiiff/..iiffiffiffifi/....iiiifiifii./........iiffi../........ififi../.........ifi...')
      box('c62841',21,23,3,2);dot(ivory,21,23)
      break

    case 'star':case 'leaves':case 'hood':case 'cowl':case 'cape':case 'folded':
      folds(cap==='hood'?4:6,cap==='cowl'?18:19,cap==='leaves'?10:8)
      fill(b,10,21,13,18,16,19,21,22,26,21,21,24)
      line(l,11,20,15,19,21,22,25,22)
      if(cap==='star'){
        stamp(8,20,c,'..g.g../.gtgtg./..gag../ggawagg/..gag../.gtgtg./..g.g..')
        line(g,5,27,13,26,18,27)
      }
      if(cap==='leaves'){
        line(t,7,28,13,22)
        for(let i=0;i<3;i++)box(h,7+i*2,25-i*2,2,2)
      }
      if(cap==='cowl'){
        line(l,9,20,14,23,21,24,26,21)
        box(g,16,21,3,3);dot(ivory,16,21)
      }
      if(cap==='folded')line(t,10,25,7,30,8,30)
      break
    case 'linen':case 'puff':case 'apron':
      stamp(cap==='linen'?9:8,20,{...c,d:'bd9069',f:'f2d195',o:'704738'},
        '..ddddoo../.dffdfdoo./dfddfdddo./dfddfoddo./fdddooodo./dddooddoo./odoooddoo./oooodddoo./.ooodooo..')
      if(cap==='apron'){
        line(b,13,19,12,25,17,29)
        box(t,12,21,3,4);dot(ivory,12,22)
      }else if(cap==='puff')line(g,9,26,16,25)
      else line(g,13,21,17,26)
      break
    case 'rag':case 'torn':
      folds(7,20,8)
      for(let i=0;i<3;i++)fill(s,6+i*3,25,9+i*3,24,4+i*3,31-i)
      box(t,9,22,4,3);line(l,10,22,11,23)
      if(cap==='rag')line(l,9,21,17,24,24,23)
      break
    case 'rose':case 'web':
      folds(8,19,8)
      if(cap==='rose')stamp(9,19,{...c,r:'fc4640',d:'af1433'},'..rrdd./.rdrrdr/rdrkdrd/rrddrdd/.drrdd./..dd.../..gt...')
      else for(let x=9;x<=16;x+=3)line(l,13,21,x,26)
      break
    case 'roll':case 'strap':case 'mesh':
      folds(9,20,6)
      if(cap==='roll'){
        line(s,9,23,13,26,17,22);line(t,11,22,15,25)
      }else if(cap==='strap'){
        line(g,10,20,14,23,13,26);box(t,12,22,3,2)
      }else for(let i=0;i<3;i++)for(let j=0;j<4;j++)dot(l,10+j*2+i%2,23+i*2)
      break
    case 'rope':
      plates(2)
      for(let i=0;i<3;i++){
        const x=6+2*i
        line(brass,x,29,x,23,x+3,20,x+6,20,x+7,23,x+6,29,x+4,31,x+1,31,x,29)
        line(g,x,28,x,23,x+3,20,x+4,20)
      }
      break
    case 'blade':case 'spire':case 'spike':
      plates(3,7,18)
      for(let i=0;i<3;i++){
        const x=5+4*i,y=cap==='spike'?14+i:cap==='spire'?18-i*2:17-i
        fill(s,x,y,x+3,19,x+5,21,x+2,22)
        line(l,x,y,x+1,18,x+2,20)
      }
      line(g,6,23,12,20,17,23)
      break
    case 'redscale':case 'bands':case 'stud':case 'cap':case 'tower':
      plates(cap==='cap'?1:cap==='tower'||cap==='bands'?3:2,cap==='tower'?6:8,cap==='stud'?20:19)
      if(cap==='stud'||cap==='bands')for(let i=0;i<3;i++)dot(h,8+i*3,24-i%2)
      if(cap==='redscale')for(let i=0;i<3;i++)line(l,8+i*3,25,8+i*3,29,10+i*3,26)
      if(cap==='tower')line(g,8,18,14,17,18,24)
      break
    case 'crescent':case 'moon':case 'sun':case 'scroll':case 'jewel':case 'flag':case 'guard':
      plates(cap==='moon'||cap==='guard'?2:3,cap==='jewel'?6:7,cap==='flag'?17:19)
      if(cap==='moon'||cap==='crescent'){
        stamp(7,17,c,'..lg..../.lh...g./lh....lg/lg...gl./.lgggl../..ll.../')
        if(cap==='crescent')line(l,7,20,4,17,5,21)
      }else if(cap==='sun'){
        stamp(8,16,c,'...g.../.g.g.g./..ggg../gggwggg/..ggg../.g.g.g./...g...')
      }else if(cap==='scroll'||cap==='jewel'){
        stamp(6,17,{...c,r:cap==='jewel'?'e3353b':g},'...ggtt../..gtwwtg./.grrtg.gt/grwrtgtgt/.grr.tgt./..tg.....')
      }else if(cap==='flag')fill(g,8,18,10,13,11,17,16,21,11,20)
      else dot(g,14,22)
      break
    default:throw Error('Unknown cut '+cap)
  }
  p.outline()
}

export function sleeve(p,item){
  const {cap,chest,r}=design(item)
  const {low:z,shadow:s,body:b,light:l,trim:g,rim:t}=r
  const {line,fill,box,dot}=p
  const plated=item.cut==='heavy'
  const cuff=['ruff','puff','linen','hood'].includes(cap)
  const y=plated?3:4
  fill(s,1,5,5,y,10,4,13,4,13,9,7,9,4,10,1,8)
  fill(b,1,6,4,y,8,y+1,11,5,10,7,6,7,4,8)
  line(l,2,5,5,y,8,y+1)
  if(plated){
    line(z,6,3,4,8,4,9)
    line(g,7,4,5,8)
    line(l,10,4,8,7)
    dot(ivory,3,4)
  }else if(chest==='mesh'||chest==='scales'){
    for(let x=3;x<=9;x+=2)dot(l,x,6+x%3)
  }else if(cuff){
    for(let x of [8,10])line('ebd6af',x,4,x-1,9)
    line('fff1c3',10,4,10,7)
  }else{
    line(s,7,5,5,8)
    line(t,8,5,7,8)
  }
  // Two separate 9px patches hinge at the elbow. Keep the cuff on the wrist half.
  box(z,10,4,7,5)
  box(b,11,4,5,3)
  line(l,11,4,14,4)
  if(plated){
    line(s,12,8,14,4)
    line(t,13,8,15,4)
    dot(r.edge,15,4)
  }
  line(g,16,4,16,8)
  dot(r.edge,16,5)
  p.outline()
}

export function fitting(p,item){
  const {pendant,c}=design(item)
  if(!pendant)return
  const {stamp,line,dot}=p
  const metal={...c,o:'ff8621',e:'fffca7',f:'e45217',g:gold,t:brass}
  line(brass,20,4,20,7)
  dot(gold,20,5)
  switch(pendant){
    case 'lantern': case 'lamp':
      if(pendant==='lantern'){
        stamp(16,5,metal,'....g..../...tkt.../..ggggt../.tttottt./.tfgggft./.toeeoot./.toewett./.toewett./.tfgeoft./.ttttttt./..gggtt../...tgt...')
      }else stamp(17,6,metal,'..gt../.gttt./tggttt/ttoott/toeeot/totfot/ttgttt/.ttgt.')
      break
    case 'cross':stamp(18,7,c,'..h../..g../ghwhg/..g../..g../..g../..t..');break
    case 'tongs':
      line(gold,19,6,21,9,18,15)
      line('9fa1a2',22,6,19,9,21,15)
      break
    case 'rope':
      stamp(16,6,c,'..tggt../.gt..tt./tg.gt.tt/tgt..ttt/tgt..ttt/tg.gt.tt/.tggttt./..tt.tt.')
      break
    case 'dial':case 'coin':case 'wheel':case 'watch':
      stamp(17,6,c,'..ggt../.gllgt./glzzlgt/glzzggt/tlzlltt/.tlltt./..ttt..')
      if(pendant==='dial'||pendant==='wheel')line(gold,20,6,20,12)
      break
    default: throw Error('Unknown fitting '+pendant)
  }
  p.outline()
}

// Eight drape keys, hanging to windblown. Neck pin (36,7) never moves.
export function train(p,item,frame){
  const {tail,cap,r}=design(item)
  if(!tail||tail==='-')return
  const {line,fill,dot}=p
  const {shadow:s,body:b,light:l,trim:g,rim:t,low:z}=r
  const k=frame/7
  const short=['pelt','short','fins','wrap','fork'].includes(tail)
  const size=short?14:tail==='habit'?20:19
  const border=tail==='silk'||tail==='banner'||tail==='star'||tail==='split'||tail==='fillet'
  const rag=['pelt','rag','wing','pine','fins'].includes(tail)
  const n=rag?4:tail==='split'||tail==='fork'?2:3
  for(let i=n-1;i>=0;i--){
    const len=size-(i===0?2:0)-(i===n-1&&rag?4:0)
    const x=Math.round(30-4*i-k*(len-3))
    const y=Math.round(7+len-i*(short?2:3)-k*(len-4+Math.sin(i+1)*3))
    const a=i===0?s:i===1?b:z
    const dx=rag?3:5
    fill(z,36,7,25,9,x-1,y-2,x-dx,y+1,x+4,y-1,34,15)
    fill(a,35,8,27,10,x,y-1,x-dx+1,y,x+3,y-2,34,15)
    line(i===1?l:b,31,9,x+1,y-4,x-dx+1,y)
    if(border)line(i===0?g:t,x-dx+2,y,x+3,y-1,Math.min(34,x+7),y-4)
    if(tail==='star'||tail==='banner')dot(g,x+1,y-3)
    if(tail==='pine')line('608767',x+3,y-5,x,y-3)
    if(cap==='braid')line('cd2440',29,10,x,y-1)
  }
  p.outline()
}
