import {ink,brass,ivory,ramp} from './loom.mjs'

export const satchels=[
  '482b26 805233 b47c50 d7ad75', '422a29 6f3f2b a96037 e29552',
  '2c2d36 41504c 768065 c19b64', '342536 62444a 996455 e1ad60',
  '262039 3c3654 675d86 61ccca', '231e32 43304d 7d5069 d59961',
]
// Keep the top of a full pack below the plate rim. Each rig has a clear
// opening from the left shoulder across to the right hip for the coat crest.
export function luggage(p,slot,tier) {
  const {low:z,shadow:s,body:b,light:l,trim:g,rim:t}=ramp(satchels[tier-1])
  const {box,line,dot,fill}=p
  if(slot==='bag'){
    const x=8-Math.min(5,tier),y=tier<3?26:tier===4?21:22
    const w=14-x
    fill(s,x,y+2,x+2,y,x+w-2,y,x+w,y+2,x+w,34,x+w-2,36,x+1,35)
    box(b,x+1,y+2,w-3,32-y)
    box(z,x,31,w,2)
    box(b,x+2,33,w-4,2)
    line(l,x+1,y+3,x+1,30)
    line(t,x,y+2,x+3,y,x+w-2,y)
    for(let i=0;i<(tier>3?2:1);i++){
      const u=x+2+i*5
      line(s,u,y+1,u,34)
      box(t,u-1,y+5,3,3);dot(ink,u,y+6);dot(g,u-1,y+5)
    }
    if(tier>=3){
      box(z,x-1,y+1,4,10);box(b,x,y+1,2,9);line(l,x,y+2,x,y+8)
      for(let v of [y+3,y+8])line(brass,x-1,v,x+2,v)
    }
    if(tier>=5){
      line(g,x+3,28,x+5,26,x+7,28,x+5,30,x+3,28)
      dot(ivory,x+5,28)
    }
  }else{
    const n=tier<=2?1:2
    line(z,13,23,19,29,27,31)
    line('744236',13,22,20,29,25,30)
    line(z,12,31,28,31)
    line(t,14,32,27,32)
    for(let i=0;i<n;i++){
      const x=i===0?14:24
      box(z,x,30,5,5)
      box(b,x,31,4,3)
      line(l,x,31,x+3,31)
      dot(g,x+2,32)
    }
    if(tier>=4){box(brass,19,30,3,3);dot(ink,20,31);dot(g,19,30)}
  }
  p.outline()
}
