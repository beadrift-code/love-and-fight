import {ramp,ink,thread,mix} from './loom.mjs'

// Knee, ankle and toe caps are cut once and used both on painted poses and on
// the distance-driven step. Far and near profiles have separate values.
const cuts={
  legs_t1_cloth:'fold 614751 865e51 ce9467',
  legs_t1_leather:'pad 4e3936 976545 d3a46b',
  legs_t2_iron:'band 374351 6d8090 b8c9c9',
  legs_t2_scout:'leaf 374746 657765 afbb91',
  legs_t3_chain:'mesh 34465a 668597 b6d8ce',
  legs_t3_spider:'weave 382e50 6f567d b9a1c7',
  legs_t4_plate:'kite 373749 646276 aaa4b2',
  legs_t4_wind:'fin 253d45 3f706c 8cb5a0',
  legs_t5_dragon:'scale 61363f af6044 eeb474',
  legs_t5_astral:'star 34465a 668597 b6d8ce',
  legs_t6_crimson:'chevron 492b43 964458 ea9291',
  legs_t6_phantom:'shard 382e50 6f567d b9a1c7',
  rag:'tape',strap:'buckle',pot:'hinge',vial:'vine',lamp:'roll',linen:'puff',
  ore:'rivets',spring:'gear',ash:'lily',rose:'rose',fang:'fur',bell:'bell',
  dial:'dial',owl:'feather',saint:'spire',star:'key',spire:'guard',orbit:'coin',
}
const knees={
  fold:'..bbb../.llbbbs/.bbsbs./..sbb../..llb..',
  pad:'..sss../.bltlb./.tlbbls/.tbssbt/.sbbbs./..tbt..',
  band:'.ssbbbs./blttttbb/blllllls/.sbbbs../.tbtbt..',
  leaf:'b...lb./slbllbs/.slbbs./..tblt./..sbs..',
  mesh:'.slblls./lslbbbls/blbssbls/.stllts./.zsbbs../..tblt..',
  weave:'..b.s../..tbst./.bbltb./..tbl../..btt..',
  kite:'...tg.../..tllb../.tlblsb./tsblbbst/.tllbbt./..tlbt../...tt...',
  fin:'b......./blb...../.blbbbs./..llblbt/..bbttt./..stbs..',
  scale:'bb....s./.tlbllbs/.bllbblb/bbtlltt./.sbtbts./..stts../...b....',
  star:'...w.../.bblbbs/.blhlbl/hlhwhlh/.blhlbl/..blbs./...l...',
  chevron:'t......t/gtsbbstg/blgllglb/.bbggbb./.ssbbss./..sbbs../...tt...',
  shard:'..b..bl./.blblbl./.bllblb./.bsbbs../.sslb.../..ss....',
  tape:'..lbb../.bbbll./.slbss./..lbbb./..ssb..',
  buckle:'.bbbbs./.bbbbss/.gggggg/.gssgsb/.ggggg./..bbs..',
  hinge:'..sssss./lblbblbs/bbtllbtb/lbtbbbtb/bbtllbtb/.gggbbg./..sbbbs.',
  vine:'...g..g/.sgbbgb/.lbbgb./gbbgbb./.ggsss./..gbs..',
  roll:'..bss../.bbbss./gllllll/bllbbbs/.bbssbs/.ssbbbs',
  puff:'..lbbb../.lllbbl./lblblblb/sblblbls/.sbbbbt./..gggg../..bbs...',
  rivets:'..stttt../.tblglbt./tllbbblbt/tlbbbbbgt/tlsbbsbbt/.tbllbbt./..ttttt..',
  gear:'...gtg.../.gtblbtg./.tggtggt./gltbbbtlg/.gtlhlgt./gtbtttbtg/..tgggt../...gtg...',
  lily:'...lh.../..blhbb./.tlbhlbt/.blhwhlb/.sblhlbs/..tgggt./...bb...',
  rose:'..btgg../.gstggt./gltlblsg/.gtgtgt./..bggs../.tggss../.gbbs...',
  fur:'w..w..w./hwwwwwwh/hlwhlhlw/.hlwllw./.sltgbs./..bbss..',
  bell:'.slbbbs./lblllllb/.bsblbb./.gtgggg./..gt..g./..t...t.',
  dial:'..tgggt../.gtbbbtg./gtbgggbtg/gtbgwgbtg/gtbgggbtg/.gtbbbtg./..tgggt..',
  feather:'..bbbl../.bllblb./blbbblbb/lbslbsbb/bsllssb./.bsbsb../.s.ss...',
  spire:'...hg.../...hgg../..ghllg./.ghtthtg/.hlbgbh./.tsbbbt./..tggt..',
  key:'...bbb../.gbbllb./gtgggggg/.gbbbgt./..sbbs../..sbtgg.',
  guard:'..g..gg../.gllglbg./.lbbglbbg/gbblgbbbg/.tbbgbbt./.sgglggs./..sttts..',
  coin:'..ggg.../.gwglgb./.glgtgb./..gggbb./.bbbgb../..bbs...',
}

export function legStyle(item,near){
  const id=item.id.replace('legs_guild_','')
  const [pattern,...dyes]=cuts[id].split(' ')
  const [shadow,body,trim]=item.dyes?item.dyes.split(' '):dyes
  const light=mix(body,trim,.65)
  const r=ramp([shadow,body,light,trim].join(' '))
  const c=thread(r)
  if(!near)for(const key of Object.keys(c))c[key]=mix(c[key],ink,.48)
  return {pattern,c}
}
export function patch(p,item,part,x,y,near) {
  const {pattern,c}=legStyle(item,near)
  const {stamp,box,line,dot}=p
  const heavy=item.cut==='heavy'
  if(part===0){
    if(pattern==='spire'){
      p.fill(c.s,x-5,y-3,x-3,y,x+2,y-4,x+4,y+2,x-2,y+2)
      p.line(c.g,x-5,y-3,x-3,y-1,x+2,y-4)
    }
    if(pattern==='tape'){
      p.fill(c.b,x-2,y,x-5,y+3,x-4,y,x-6,y-1)
      p.line(c.l,x-4,y+2,x-2,y)
    }
    const rows=knees[pattern].split('/')
    stamp(x-Math.floor(Math.max(...rows.map(s=>s.length))/2),y-Math.floor(rows.length/2),c,knees[pattern])
  }else if(part===1){
    if(['rose','vine','leaf','tape','weave','shard','fold'].includes(pattern)){
      line(c.l,x-2,y,x+1,y-2)
      line(c.s,x-1,y+1,x+2,y-1)
      dot(c.g,x+1,y)
    }else if(heavy){
      box(c.s,x-2,y-2,5,3)
      line(c.l,x-2,y-2,x,y-1,x+2,y-2)
      line(c.g,x-2,y-1,x+1,y)
      if(pattern==='guard'||pattern==='chevron')line(c.g,x-4,y-4,x-3,y-1)
    }else{
      box(c.b,x-2,y-2,5,3)
      line(c.l,x-2,y-2,x+2,y-2)
      line(c.s,x-2,y,x+2,y)
      if(pattern==='bell')box(c.g,x-3,y-1,2,2)
    }
  }else{
    if(heavy){
      stamp(x-3,y-3,c,'..gg../.blhlb/llbbbl/sssstt')
    }else{
      stamp(x-3,y-2,c,'..lbb./bbbblb/ssssts')
      if(['coin','key','dial'].includes(pattern))line(c.g,x-1,y-2,x,y-1)
    }
  }
}
export function stride(page,item,row){
  for(let i=0;i<6;i++){
    const p=page.cell(i,row)
    patch(p,item,i%3,8,8,i>=3)
    p.outline()
  }
}
export function leg(p,item,stance) {
  for(const [near,joints] of stance.entries()){
    const [[hx,hy],[kneex,ky],[footx,y],[endx,ty]]=joints.map(([u,v])=>[u*2,v*2])
    // Separate the two boots in the neutral stance; other poses use their authored contacts.
    const standing=hy===32 && ky===38 && y===44 && ty===46 && (near?footx===22:footx===14)
    const spread=standing?(near?1:-1):0
    const kx=kneex+spread,x=footx+spread,tx=endx+spread
    const {c}=legStyle(item,near)
    const w=2
    // A cuff can face back when the feet cross. Paint it on the actual foot.
    for(let i=-w;i<=(item.cut==='heavy'?w:w-1);i++){
      const col=i===1?c.l:i<0?c.s:c.b
      p.line(i===1?c.b:c.s,hx+i,hy,kx+i,ky)
      p.line(col,kx+i,ky,x+i,y)
    }
    for(let j=-2;j<2;j++)p.line(j===1?c.s:c.b,x-1,y+j,tx,ty+j)
    p.line(ink,x-2,y+2,tx+1,ty+1)
    p.line(c.t,kx-2,ky+2,kx+1,ky+2)
    patch(p,item,1,x,y,near)
    patch(p,item,2,tx,ty,near)
    patch(p,item,0,kx,ky,near)
    p.outline()
  }
}
