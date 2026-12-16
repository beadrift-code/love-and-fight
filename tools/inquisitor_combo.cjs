// Original pixel keys for the project's Inquisitor set. Node 22+, no dependencies.
// One row per cut. X faces right, Y up from floor. Hip, neck, elbow, fist,
// lead ankle, rear ankle, raised heel, trailing hand, visor rake, cloth tip.
const rows=[
[
[0,15,0,24,8,21,13,29,7,-7,0,-9,14,0,12],
[-2,14,-4,23,5,26,5,36,8,-8,0,-13,16,0,11],
[-4,12,-7,22,-11,31,-6,42,10,-9,0,-16,18,-1,9],
[-3,13,-4,24,6,32,5,42,12,-9,1,-17,20,-1,12],
[4,15,9,25,17,32,24,40,13,-10,3,-10,22,-1,17],
[6,14,12,23,21,27,30,33,13,-10,3,-9,24,0,21],
[7,12,14,20,24,21,33,23,13,-10,3,-7,26,1,26],
[7,10,15,17,24,15,33,13,13,-10,3,-5,27,2,30],
[5,10,12,17,21,14,30,12,13,-10,2,-7,24,2,28],
[3,11,8,19,17,16,26,14,13,-10,1,-10,21,1,23]],
[
[2,11,7,19,15,15,24,13,13,-10,1,-11,20,1,21],
[0,10,4,18,10,12,19,10,13,-10,0,-13,22,1,19],
[-3,9,1,17,6,10,14,8,13,-10,0,-15,24,2,16],
[0,10,6,18,15,16,24,20,13,-10,1,-12,25,1,15],
[5,14,10,24,18,30,26,37,13,-10,3,-8,19,0,12],
[5,16,9,27,15,35,20,44,13,-10,4,-9,16,-1,10],
[4,18,5,29,8,38,9,48,13,-10,4,-11,13,-2,10],
[2,18,0,29,-6,38,-5,48,13,-10,3,-14,14,-2,12],
[0,17,-4,27,-10,35,-9,45,13,-10,1,-15,15,-1,16],
[-2,16,-5,26,-11,34,-7,44,13,-10,0,-15,16,-1,20]],
[
[-3,15,-6,25,-12,33,-8,43,13,-10,0,-14,19,-1,22],
[-4,14,-8,24,-15,31,-11,41,13,-10,0,-13,24,0,21],
[-5,12,-9,22,-17,29,-14,39,13,-10,0,-12,27,1,17],
[-2,15,-4,26,5,34,1,43,15,-10,1,-6,31,0,14],
[6,15,11,25,19,33,26,42,16,-10,4,13,32,-1,19],
[8,13,15,22,24,28,33,35,16,-10,4,19,26,0,24],
[9,10,18,17,28,19,38,22,16,-10,4,24,17,1,29],
[10,8,20,13,30,11,39,8,16,-10,4,26,10,2,34],
[8,8,17,14,26,10,35,8,16,-10,3,20,10,2,30],
[4,11,9,19,17,15,26,13,13,-10,1,10,14,1,22]]]
const fs=require('fs'),z=require('zlib'), path=require('path')
const W=960,H=192,raw=Buffer.alloc(H*(4*W+1))
const pal='161423 292339 403b52 625e77 89849a b8b3b7 ece5c8 673d35 b47142 f3b94e fff3b2 421831 80203c d23a48 ff7962'.split(' ').map(x=>Buffer.from(x+'ff','hex'))
rows.flat().forEach(([x,y,n,m,e,f,h,j,a,b,r,t,u,k,v],i)=>{
 const px=(X,Y,c)=>{let l=Math.round(X)+48,s=59-Math.round(Y);if(l<0||l>=96||s<0||s>=64)throw Error(i)
 pal[c].copy(raw,(s+64*Math.floor(i/10))*(W*4+1)+1+(96*(i%10)+l)*4)}
 function bar(l,s,w,c){for(let d=0;d<w;d++)px(l+d,s,c)}
 function line(X,Y,A,B,c,size=0){let q=Math.max(1,Math.ceil(Math.hypot(A-X,B-Y)));for(let p=0;p<=q;p++)for(let d=-size;d<=size;d++)bar(X+(A-X)*p/q-size,Y+(B-Y)*p/q+d,2*size+1,c)}
 function plate(X,Y,R,C){R.forEach((w,d)=>{let l=X-Math.floor(w/2);bar(l,Y-d,w,0);if(d&&d<R.length-1){bar(l+1,Y-d,w-2,C);bar(l+2,Y-d,Math.ceil(w*.45),C+1);if(d==1)bar(l+2,Y-d,w-4,C+2)}})}
 function limb(A,B,C,D,E,F,col){for(let [c,w] of [[0,3],[col,2],[col+1,1]]){line(A,B,C,D,c,w);line(C,D,E,F,c,w)}
 line(C,D+2,E,F+2,col+2);plate(C,D+3,[4,6,7,6,5,3],col)}
 // two staggered folds of the surcoat
 for(let p=0;p<2;p++)for(let d=0;d<=29;d++){
 let q=d/29,L=n-5-d+p*4,M=Math.round(m+(v-m)*q+Math.sin(5*q-i*.7)*q*3-p*6*q),w=Math.round((1-q)*7)+2
 line(L,M,L,M-w,0);line(L,M-1,L,M-w+1,p?11:12);px(L,M-1,p?12:13);if(!p&&d<26)px(L,M-2,14)}
 limb(n-3,m,(n+t)/2-3,(m+u)/2-3,t,u,1);plate(t,u+3,[4,6,7,7,6,4],2)
 for(let near of [false,true]){
 let A=near?a:b,B=near?3:3+r,C=near?A+3:Math.round((x+b)/2)-2,D=near?Math.round(y*.55)+2:Math.round((y+B)/2),c=near?2:1
 limb(x,y,C,D,A,B,c);line(A-2,B,A+5,2,0,2);line(A-1,B,A+4,2,c+1,1);line(A-3,B-2,A+7,1,0);bar(A+3,3,4,c+3);bar(C-1,D+1,4,8)}
 // breastplate narrowing to a hinged belt
 for(let d=-3;d<=m-y+2;d++){let L=Math.round(x+(n-x)*Math.max(0,d)/(m-y)),w=d>3?8:6
 bar(L-w,y+d,2*w+1,0);bar(L-w+1,y+d,2*w-1,2);bar(L-3,y+d,w+1,3);bar(L+3,y+d,2,4)
 if(d==0||d==4){bar(L-w+1,y+d,2*w-1,7);bar(L,y+d,5,9)}}
 plate(x+2,y+2,[4,6,6,6,4],7);bar(x+1,y,3,1)
 plate(n,m+3,[10,14,16,17,16,13,10],11);bar(n-3,m+1,9,13)
 // engraved iron mask, amber cruciform visor
 const mask=['     0000000     ','   00345565400   ','  0345544954430  ',' 034533349433320 ',' 043333349333320 ',' 0422222382222210',' 0325555695555430','00234444994444300','01111111111111110',' 0220000090000000',' 0231001aa9100110',' 012310009000120 ',' 012310009012120 ','  0123100901210  ','  0112100801210  ','   00121081210   ','     00000000    ']
 const face=()=>mask.forEach((s,d)=>[...s].forEach((c,o)=>{if(c!=' ')px(n-8+o+Math.round(k*(8-d)/8),m+17-d,parseInt(c,16))}))
 face()
 limb(n-3,m-2,e,f,h,j,2)
 plate(n-4,m+3,[7,10,12,13,13,12,10,8,6],3)
 bar(n-9,m-2,10,7);bar(n-8,m-2,8,9);px(n-6,m,6)
 if(j>=m+10 && h<=n+5)face()
 plate(h,j+3,[5,7,8,8,7,6,4],2);bar(h-2,j+1,4,9)
})
const u=n=>{let b=Buffer.alloc(4);b.writeUInt32BE(n);return b}
function chunk(tag,data){let b=Buffer.concat([Buffer.from(tag),data]);return Buffer.concat([u(data.length),b,u(z.crc32(b))])}
const dest=path.join(__dirname,'../assets/sprites/characters/inquisitor_combo')
fs.writeFileSync(dest+'.png',Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',Buffer.concat([u(W),u(H),Buffer.from([8,6,0,0,0])])),chunk('IDAT',z.deflateSync(raw)),chunk('IEND',Buffer.alloc(0))]))
fs.writeFileSync(dest+'.json',JSON.stringify(rows.flat().map(r=>[r[6],-r[7]]))+'\n')
