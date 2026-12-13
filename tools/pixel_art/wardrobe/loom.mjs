// Integer brushwork in each joint's native coordinate system. No atlas neighbour reads.
export const ink='191420', dark='322433', brass='b07843', gold='ecb964', ivory='fff0bc'
export function mix(a,b,t) {
  return [0,2,4].map(i=>Math.round(parseInt(a.slice(i,i+2),16)*(1-t)+parseInt(b.slice(i,i+2),16)*t)
    .toString(16).padStart(2,'0')).join('')
}
export function ramp(spec) {
  const [shadow,body,light,trim=gold,accent=ivory]=spec.split(' ')
  return {shadow,body,light,trim,accent,edge:mix(light,ivory,.6),low:mix(shadow,ink,.45),rim:mix(trim,dark,.47)}
}

export function sheet(width,height,cols,rows=1) {
  const stride=width*cols
  const buffer=Buffer.alloc(stride*height*rows*4)
  function cell(col,row=0,dx=0,dy=0) {
    const at=(x,y)=>4*((row*height+y)*stride+col*width+x)
    const dot=(c,x,y)=>{
      x=Math.round(x)+dx
      y=Math.round(y)+dy
      if(x<0||x>=width||y<0||y>=height)return
      buffer.writeUInt32BE(c?Number.parseInt(c+'ff',16):0,at(x,y))
    }
    const box=(c,x,y,w,h)=>{
      for(let j=0;j<h;j++)for(let i=0;i<w;i++)dot(c,x+i,y+j)
    }
    const line=(c,...points)=>{
      for(let k=0;k+2<points.length;k+=2){
        const [x,y,u,v]=points.slice(k,k+4)
        const n=Math.max(1,Math.ceil(Math.max(Math.abs(u-x),Math.abs(v-y))))
        for(let i=0;i<=n;i++)dot(c,x+(u-x)*i/n,y+(v-y)*i/n)
      }
    }
    const fill=(c,...p)=>{
      const ys=p.filter((_,i)=>i%2)
      for(let y=Math.ceil(Math.min(...ys));y<=Math.max(...ys);y++){
        const intersections=[]
        for(let i=0;i<p.length;i+=2){
          const a=p[i],b=p[i+1],x=p[(i+2)%p.length],h=p[(i+3)%p.length]
          if((b>y)!=(h>y))intersections.push(a+(x-a)*(y-b)/(h-b))
        }
        intersections.sort((a,b)=>a-b)
        for(let j=0;j<intersections.length;j+=2){
          const x=Math.round(intersections[j])
          box(c,x,y,Math.round(intersections[j+1])-x+1,1)
        }
      }
      line(c,...p,p[0],p[1])
    }
    const stamp=(x,y,colors,pattern)=>{
      for(const [v,row] of pattern.trim().split('/').entries()){
        for(const [u,key] of [...row].entries()){
          if(key==='.')continue
          if(!(key in colors))throw Error('Unknown thread '+key)
          dot(colors[key],x+u,y+v)
        }
      }
    }
    // The outline is local to the complete piece; internal highlights stay connected.
    const outline=()=>{
      const rim=[]
      for(let y=0;y<height;y++)for(let x=0;x<width;x++){
        if(buffer[at(x,y)+3])continue
        if((x>0&&buffer[at(x-1,y)+3])||(x+1<width&&buffer[at(x+1,y)+3])||
           (y>0&&buffer[at(x,y-1)+3])||(y+1<height&&buffer[at(x,y+1)+3]))rim.push(at(x,y))
      }
      for(const address of rim)buffer.writeUInt32BE(0x191420ff,address)
    }
    return {dot,box,line,fill,stamp,outline}
  }
  return {cell,buffer,size:[stride,height*rows]}
}

export function thread(r) {
  return {k:ink,z:r.low,s:r.shadow,b:r.body,l:r.light,h:r.edge,g:r.trim,t:r.rim,a:r.accent,w:ivory}
}
