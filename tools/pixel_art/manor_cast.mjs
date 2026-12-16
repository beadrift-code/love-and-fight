// GODOT_BIN=godot node tools/pixel_art/manor_cast.mjs
// Five native views + mirrors. The last two columns are chair-relative.
import {sheet,ink,gold,ivory,ramp,thread} from './wardrobe/loom.mjs'
import {specs} from './wardrobe/helms.mjs'
import {design,shoulder} from './wardrobe/coats.mjs'
import {legStyle,patch} from './wardrobe/legs.mjs'
import {satchels} from './wardrobe/leather.mjs'
import {readFileSync,writeFileSync,mkdtempSync,rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {execFileSync} from 'node:child_process'
import {fileURLToPath} from 'node:url'
process.chdir(fileURLToPath(new URL('../../',import.meta.url)))
const catalogue=JSON.parse(readFileSync('scripts/data/armor_lines.json'))
const old=JSON.parse(readFileSync('scripts/data/equipment_art.json')).wear
const rows=slot=>[null,...old[slot].map(id=>catalogue.find(it=>it.id===id)),...catalogue.filter(it=>it.slot===slot&&it.row!==undefined).sort((a,b)=>a.row-b.row)]
const heads=sheet(64,60,5,31), bodies=sheet(64,60,32,43), boots=sheet(64,60,32,31), packs=sheet(64,60,5,12)
const skin={k:ink,n:'301c2a',d:'563240',b:'835051',r:'bc6951',p:'ec906c',s:'ffce99',w:'fff2d8',g:'ffdf92'}
const closed=['cinder','helm_t3_bone','stag','helm_t4_inquisitor','hound','vessel','helm_abyss_crown','helm_t5_dragon','kiln','helm_t6_crimson','deep']
const lamps=['helm_t1_miner','helm_iron_sallet','quartz','deep']
const crowns=['helm_abyss_crown','helm_t6_void','helm_t4_mithril','clock','veil']
const hoods=['helm_t2_hood','bell','rag','moth','ruby']
const lord=thread(ramp('211a30 393449 675f79 d89b58'))
function portrait(item,row,v){
  const p=heads.cell(v,row,32,6),{fill,line,dot,stamp,box}=p
  const id=item?.id.replace('helm_guild_','')||''
  const profile=v===2, back=v>2, turn=[0,3,5,3,0][v]
  // Side profiles use the exact field actor's head, inserted at bake time.
  if(profile)return
  const {n,d,b}=skin
  fill(n,-8,10,-6,6,5,5,8,9,8,17,5,20,-5,20,-8,17)
  fill(d,-7,9,-3,5,4,6,7,11,5,16,1,17,-2,16,-5,18,-7,15)
  if(!back){
    const u=v===0?-6:-4
    stamp(u,11,skin,v===0?
      'dpppppssssppd/dpppppssspppd/prnnnpssnnnrp/rpwwkkpskkwwp/.pswkkpskksp./.pssspsssssp./..rpssrrssp../...rpssspr.../....rrrrr....':
      'ddppppppsssp./ndppppppsspp./dbprnnnpssnn./prdpwwkkpswk./rprpswkksswkp/g.rpsssssssp./..rpsssrrsp../...rpssspr.../....rrrrr....')
    dot(skin.g,u,16)
  }else{
    for(let x=-6;x<7;x+=3)line(b,x,14,x+1,17,x,18)
    line(n,-7,16,-4,18,-1,17,2,19,5,17)
    if(v===3)box(skin.p,7,15,2,3)
  }
  if(!id){
    fill(d,-9,14,-10,9,-7,4,-2,3,5,4,9,8,8,12,6,11,5,13,3,10,0,12,-1,10,-5,13,-6,16)
    fill(b,-8,9,-6,5,-2,4,4,5,7,8,4,7,3,9,0,7,-3,10,-3,7)
    line(skin.r,-5,6,-2,5,2,6)
    line(n,-9,11,-7,9,-8,13,-6,14)
    if(back)fill(d,-8,10,8,10,6,15,4,14,1,16,-1,14,-5,16)
  }else if(id==='helm_leather'){
    const {s,b,l}=lord
    fill(s,-10,10,-8,4,-5,2,6,2,9,5,10,10)
    fill(b,-8,7,-7,4,-4,3,4,3,7,5,6,7,1,6)
    line(l,-7,5,-4,3,-2,3,2,4,5,3)
    fill('731d33',-9,7,0,8,9,7,10,10,-10,10)
    line('cf4750',-9,8,-1,9,8,8)
    fill(s,-14,10,-10,9,1,10,10,9,14,10,12,12,1,12,-11,11)
    line(l,-13,10,-9,9,2,10,11,9,13,10)
    if(!back)stamp(-6+turn,7,{g:gold,k:ink,w:ivory},'wggg/gkkg/gggg')
    line(ink,-10,11,-4,12,7,12,11,11)
    if(v===3)stamp(6,13,skin,'dddb/bdpp/nrpp/nrpn/.gn.')
  }else{
    const c=thread(ramp(specs[id])),{s,b,l,h,g,t,z}=c
    const hood=hoods.includes(id),mask=closed.includes(id)
    const w=hood?11:10
    fill(s,-w,14,-w+1,7,-6,3,1,2,7,4,w,8,w,15,8,18,7,12,0,10,-7,12,-8,18)
    fill(b,-w+1,10,-8,6,-5,4,0,3,6,5,8,9,1,7,-6,9)
    line(l,-9,8,-6,5,-1,3,3,4)
    line(h,-7,6,-5,5)
    if(!hood)line(l,-1+turn,4,-2+turn,9)
    if(hood){
      fill(s,-9,7,-6,4,-12,7,-15,16,-14,21,-17,24,-10,22,-7,17)
      line(l,-14,18,-12,12,-9,7)
      line(t,-10,13,-6,9,turn,7,8,10,10,14)
    }else{
      line(z,-10,10,-6,9,turn,10,9,9,10,11)
      line(g,-10,11,turn,11,10,10)
      for(let x of [-8,-5,6,9])dot(h,x,10)
    }
    if(back||mask){
      fill(z,-9,12,9,11,8,18,turn,21,-8,18)
      fill(s,-8,12,6,12,6,17,turn,19,-7,17)
      if(back){
        line(b,-8,13,-6,16,2,18,7,16)
        line(t,-9,17,0,20,8,17)
        if(hood)fill(b,-9,8,8,8,6,15,-1,19,-7,17)
      }else{
        line(ink,-8,13,turn,14,8,13)
        line(g,-9,11,turn,13,9,11)
        for(let x=-6;x<8;x+=3)line(l,x,15,x,17)
        line(g,turn,10,turn,19,7,17)
        line(h,turn-1,11,turn-1,14)
        line(t,-8,17,turn,20,7,18)
        if(id==='helm_t3_bone'){
          box(ink,turn-6,12,5,3);box(ink,turn+2,12,4,3)
          for(let x=-3;x<=3;x+=2)box(h,turn+x,17,1,3)
        }
        if(id==='hound')fill(l,turn-4,14,turn+4,14,turn+6,17,turn,19,turn-3,17)
      }
    }
    if(crowns.includes(id)){
      for(let x=-11;x<=10;x+=5){
        fill(t,x,2,x+3,6,x+5,3,x+4,9,x+1,9)
        line(g,x,2,x+2,6,x+5,4);dot(h,x,2)
      }
      line(g,-10,8,0,9,10,8)
    }
    if(['stag','helm_t5_dragon','helm_t4_mithril','raven'].includes(id)){
      for(const sign of [-1,1]){
        const a=sign*8
        fill(t,a,8,sign*13,5,sign*16,1,sign*15,7,sign*10,11)
        line(g,a,8,sign*13,5,sign*16,1)
        if(id==='stag')line(g,sign*12,6,sign*11,2,sign*10,1)
      }
    }
    if(id==='helm_t6_crimson')fill(b,-6,4,-3,0,3,0,7,3,1,2,-2,5)
    if(id==='bowl')line(l,-13,11,1,10,13,11)
    if(!back){
      if(lamps.includes(id))stamp(turn-4,4,{...c,o:'f88c35',y:'ffce55'},'.ktgggtk./ktwhllotk/kgoyyyogk/kgoywwygk/ktoywwogk/.ktoootk./..ktttk..')
      else if(!hood)stamp(turn-2,6,c,'..h../.hgg./hgagg/.tgt./..t..')
      if(id==='rag')fill(s,-6,16,7,16,6,20,1,21,-6,19)
      if(id==='lens')for(const x of [turn-6,turn+1])stamp(x,12,c,'ggggg/gbbag/gllbg/ttttt')
    }
  }
  p.outline()
}
function frame(i){
  const seat=i>=30,v=seat?(i===30?1:3):Math.floor(i/6), key=seat?0:i%6
  return {v,seat,key,side:v===2,back:v>2,dx:[0,.75,1,.75,0][v],dy:[1,.5,0,-.5,-1][v],
    step:[0,1,0,-1,0,0][key],rise:key===2||key===4?-1:0}
}
function feet(item,row,i){
  const {v,seat,key,dx,dy,step,rise,back}=frame(i)
  const p=boots.cell(i,row,32,0),{fill,line,box,dot}=p
  for(const j of [-1,1]){
    const near=j>0, c=item?legStyle(item,near).c:thread(ramp(near?'372637 795040 b5734b':'211a2a 503442 825453'))
    const {s,b,l,t,g,z}=c
    const hip=-j*[4,3,2,2,4][v],spread=-j*[5,4,4,4,5][v]
    const lift=key===(near?2:4)?4:0
    const ankle=seat?spread+10:step?Math.round(-j*dx*step*8+(1-dx)*spread):spread+lift/2
    const floor=seat?(back?46:54)+j:54+(v>0&&v<4?j:0)-lift-Math.round(dy*step*j*2)
    const knee=seat?ankle-1:Math.round((hip+ankle)/2)+lift
    const mid=seat?(back?37:42)+j:45-lift
    const toe=ankle+(seat?5:Math.round(dx*3)-Math.round((1-dx)*j))
    fill(z,hip-3,36+rise,hip+3,36+rise,knee+3,mid+1,ankle+3,floor-1,ankle-3,floor-1,knee-3,mid)
    fill(s,hip-2,36+rise,hip+2,36+rise,knee+2,mid,knee-2,mid)
    fill(b,knee-2,mid,knee+2,mid,ankle+2,floor-2,ankle-2,floor-2)
    line(l,knee-2,mid+1,ankle-2,floor-3)
    line(t,knee-2,mid+2,knee+2,mid+2)
    fill(s,ankle-3,floor-4,ankle+2,floor-4,toe+3,floor-2,toe+3,floor,ankle-3,floor)
    line(b,ankle-2,floor-3,toe+1,floor-2,toe+2,floor-1)
    line(z,ankle-3,floor,toe+3,floor)
    dot(l,toe+1,floor-2)
    if(item){
      patch(p,item,0,knee,mid,near)
      if(!back)patch(p,item,1,ankle,floor-4,near)
    }
  }
  p.outline()
}
function torso(item,row,i){
  const {v,seat,key,side,back,dx,step,rise}=frame(i)
  const tailored=item?.id==='arm_hunter_coat', heavy=item?.cut==='heavy'
  const style=item?design(item):null
  const c=!item||tailored?lord:style.c
  const {z,s,b,l,g,t,h}=c
  const p=bodies.cell(i,row,32,28+rise),{dot,box,fill,stamp,line}=p
  const w=(heavy?11:9)-(side?2:0), front=[0,4,6,4,0][v]
  const hem=seat?13:tailored?21:item?Math.min(21,style.hem-20):13
  const tail=key>0&&key<5?Math.round(dx*(3+Math.abs(step)*2)):0
  if(hem>13){
    fill(z,-w+1,6,w-1,6,w+1,hem-3,-tail,hem,-w-tail-2,hem-1)
    fill(s,-w+2,7,3,8,-3-tail,hem-1,-w-tail-1,hem-2)
    line(b,-5,11,-w+1-tail,hem-2,-4-tail,hem-2)
    line(l,-6,12,-w-tail,hem-3,-7-tail,hem-3)
    line(z,-3,12,-4-tail,hem-3)
    if(tailored){
      line('962338',-w-tail-1,hem-1,-2-tail,hem-1,0,hem-3)
      line('c74344',-7-tail,hem-1,-4-tail,hem-1)
    }
    if(back)fill(b,-7,2,7,3,9,hem-3,3,hem-2,-1,hem-5,-4,hem-2,-9-tail,hem-2)
    else fill(b,front+2,9,w-1,9,w+2,hem-4,front+2,hem-3)
  }
  function arm(j){
    const near=j===1
    const u=-j*(w-1-(side?4:0))
    const reach=(key===5 && near)
    const hand=seat?front+2-j*4:reach?u+14:u+Math.round(dx*(step*j*5+1))
    const y=seat?10:reach?2:11+(v===1||v===3?j:0)-Math.abs(step)+(v===0||v===4?step*j:0)
    const elbow=Math.round((hand+u)/2)-(side?3:j*2)
    const shade=near||v===0||v===4?b:s
    fill(z,u-3,0,u+3,0,elbow+3,6,hand+2,y+2,hand-2,y+2,elbow-3,6)
    fill(shade,u-2,0,u+2,0,elbow+2,5,hand+1,y,hand-1,y,elbow-2,6)
    line(near?l:b,u-2,1,elbow-2,5,hand-2,y)
    line(item?t:l,hand-2,y-1,hand+2,y-1)
    stamp(hand-2,y,{k:ink,n:'49303a',b:'94614e',l:'cd8762'},'.kkk./kbbnk/klbnk/.knk.')
    if(item&&!tailored){
      if(near||v===0||v===4){
        const target=bodies.cell(i,row,32+u-14,5+rise)
        shoulder({...target,outline:()=>{}},item)
      }
      else{
        fill(s,u-4,3,u-3,-2,u+1,-3,u+4,-1,u+4,3)
        line(l,u-3,0,u,-2,u+3,-1);line(t,u-3,3,u,2,u+4,3)
      }
    }
  }
  arm(-1)
  fill(s,-w,-1,-4,-4,4,-4,w,0,w-2,9,w,13,-w,13,-w+2,8)
  fill(b,-w+2,0,-3,-3,w-2,-1,w-3,6,front,10,-w+3,8)
  line(l,-w+1,1,-w+3,-2,0,-3,w-3,-1)
  line(s,-w+3,6,0,7,w-2,5)
  if(back){
    line(l,-w+3,0,1,3,w-3,0)
    line(s,1,3,0,9)
    if(heavy)line(g,-6,1,0,5,5,2)
  }else if(!item||tailored){
    fill(z,front-6,-3,front+3,-2,front,7)
    line(l,front-7,-2,front-4,1,front-5,2,front,7)
    if(tailored)stamp(front-3,-2,{r:'6c1a33',w:'ab263c',h:'ff6559',g:gold},'rwwwr/rrhwr/.rgr./.wwr./.hwr./.wr../.r...')
    else line('d3a379',front-2,-1,front,3,front+1,0)
    for(let y=5;y<11;y+=3)dot(g,front-2,y)
  }else{
    if(heavy){
      line(l,-w+2,1,-3,4,front,3,w-2,1)
      line(t,-w+2,3,-2,6,front,5,w-2,3)
      for(let k=0;k<3;k++)line(z,-w+3,6+k*2,front,8+k*2,w-2,5+k*2)
    }else{
      line(z,front-3,-1,front,3,front,10)
      line(t,-w+1,0,front,6,w-2,0)
    }
    const crest=style.chest
    if(['cross','crosslet','clasp','breast','waistcoat'].includes(crest)){
      stamp(front-2,0,c,crest==='crosslet'?'..h../.hgl./hgggg/..g../..g../..t..':'..h../.hgg./hgtgg/.tgt./..t..')
    }else for(let y=2;y<9;y+=2)line(y===2?g:l,front-3,y,front+1,y+1)
  }
  box(z,-w+2,9,w*2-3,3)
  line(t,-w+2,10,w-2,10)
  if(!back)stamp(front-2,9,c,'hggg/gzzt/gttt')
  if(!back && tailored){
    line('69263a',front-1,11,front-2,16,front-4,18)
    dot(gold,front-3,7)
    line(l,-w+2,2,-w+3,5)
  }
  if(style?.pendant&&!back){
    const lamp=style.pendant==='lamp'||style.pendant==='lantern'
    stamp(1,10,{...c,a:lamp?'ff8e29':g,w:lamp?'fff2a9':h},'.gt../gggg/gwag/gaag/.tt.')
  }
  arm(1)
  p.outline()
}
function luggage(v,i){
  const p=packs.cell(v,i,32,28),{fill,box,dot,line,stamp}=p
  const c=thread(ramp(satchels[i%6])),{z,s,b,l,g,t}=c
  if(i>=6){
    if(v>=3)return
    line(s,-6,0,4,8);line(t,-5,0,5,8)
    for(let j=0;j<3;j++)stamp(-5+4*j,7,c,'ttt./lbl./sbg./sbs./zzz.')
  }else{
    const x=[0,-7,-10,-5,0][v],w=i<2?6:8,y=i<2?1:-2
    fill(s,x-w,y+1,x-w+2,y-1,x+w-2,y-1,x+w,y+1,x+w,11,x+w-1,13,x-w+1,13,x-w,11)
    box(b,x-w+1,y+2,w*2-2,9-y)
    line(l,x-w+1,9,x-w+1,y+1,x-3,y,x+w-2,y+1)
    line(z,x-w+1,5,x+w-2,5)
    for(let j of [-3,3]){
      line(t,x+j,y,x+j,11)
      box(g,x+j-1,4,3,3);dot(z,x+j,5)
    }
    box(z,x-w,10,w*2,2)
    line(t,x-w+1,10,x+w-1,10)
    line(l,x-w+1,2,x-3,1,x+1,1)
    line(s,x-w+1,7,x-2,8,x+4,8)
    if(i>=2)stamp(x-4,6,c,'ggg.ggg/bsb.bsb/gsg.gsg/sss.sss')
    if(i>0){
      box(s,x-w,y-2,w*2+1,4)
      line(l,x-w+1,y-2,x+w-2,y-2)
      line(b,x-w+1,y-1,x+w-1,y-1)
      for(let u of [x-3,x+3])line(t,u,y-2,u,y+2)
      stamp(x-w,y-2,c,'tlls/lsbl/ltbl/.st.')
    }
  }
  p.outline()
}
for(let v=0;v<5;v++){
  rows('helmet').forEach((it,row)=>portrait(it,row,v))
  for(let i=0;i<12;i++)luggage(v,i)
}
for(let i=0;i<32;i++){
  rows('armor').forEach((it,row)=>torso(it,row,i))
  rows('legs').forEach((it,row)=>feet(it,row,i))
}
const tmp=mkdtempSync(join(tmpdir(),'laf-manor-'))
try{
  writeFileSync(join(tmp,'visors.json'),JSON.stringify(rows('helmet').map(it=>closed.includes(it?.id.replace('helm_guild_','')))))
  for(const [id,page] of Object.entries({heads,bodies,boots,packs}))writeFileSync(join(tmp,id),page.buffer)
  execFileSync(process.env.GODOT_BIN||'godot',['--headless','-s','tools/bake_manor_cast.gd','--',tmp],{stdio:'inherit'})
}finally{rmSync(tmp,{recursive:true,force:true})}
