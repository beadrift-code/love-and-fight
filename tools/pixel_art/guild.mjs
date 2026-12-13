// GODOT_BIN=… node tools/pixel_art/guild.mjs [--wear-only]
// Rebuilds both banks, preserving every legacy and guild row in existing saves.
import {sheet} from './wardrobe/loom.mjs'
import {helm} from './wardrobe/helms.mjs'
import {coat,shoulder,sleeve,fitting,train} from './wardrobe/coats.mjs'
import {leg,stride} from './wardrobe/legs.mjs'
import {luggage} from './wardrobe/leather.mjs'
import {readFileSync,writeFileSync,mkdtempSync,rmSync,existsSync} from 'node:fs'
import {tmpdir,homedir} from 'node:os'
import {join} from 'node:path'
import {execFileSync} from 'node:child_process'
import {fileURLToPath} from 'node:url'
process.chdir(fileURLToPath(new URL('../../',import.meta.url)))
const catalog=JSON.parse(readFileSync('scripts/data/armor_lines.json'))
const legacy=JSON.parse(readFileSync('scripts/data/equipment_art.json')).wear
const macEngines=[homedir()+'/Applications','/Applications'].map(dir=>dir+'/Godot.app/Contents/MacOS/Godot')
const engine=process.env.GODOT_BIN || macEngines.find(path=>existsSync(path)) || 'godot'
// The paper doll has 27 registered poses. Read the two literal joint tables without importing the art tool.
const joints=JSON.parse(execFileSync("python3",["-c",`
import ast,json
tables={}
for node in ast.parse(open('tools/build_hunter_art.py').read()).body:
    if isinstance(node,ast.Assign) and isinstance(node.targets[0],ast.Name):
        key=node.targets[0].id
        if key in ('STANDARD','STRIDES','OFFSETS'):
            class Values(ast.NodeTransformer):
                def visit_Name(self,n): return ast.Constant(tables[n.id])
            tables[key]=ast.literal_eval(Values().visit(node.value))
print(json.dumps(tables))
`]))
const tmp=mkdtempSync(join(tmpdir(),'laf-wardrobe-'))
const pages={}
const poseCount=joints.OFFSETS.length
function atlas(name,w,h,n,m=1){
  const page=sheet(w,h,n,m)
  pages[name]=page
  return page
}

// Compare what the eye sees without relying on dyes or tiny metallic inlays.
// Include the fixed shoulder in the standing silhouette, but no optional baggage.
function silhouette(page,row,trim,joint){
  const mask=Buffer.alloc(40*48)
  for(let frame=0;frame<poseCount;frame++){
    let opaque=0
    for(let y=0;y<48;y++)for(let x=0;x<40;x++){
      const a=page.buffer[4*((48*row+y)*page.size[0]+40*frame+x)+3]
      if(a)opaque++
      if(frame===0){
        const cap=trim && y<32?trim.buffer[4*(y*trim.size[0]+40*joint+x)+3]:0
        mask[y*40+x]=a|cap
      }
    }
    if(!opaque)throw Error('Empty pose '+frame+' in row '+row)
  }
  return mask.toString('base64')
}

function build(){
  const count=slot=>catalog.filter(it=>it.slot===slot).length
  const trim=atlas('worn_trim',40,32,count('armor'),2)
  const tails=atlas('worn_tails',40,32,8,count('armor'))
  const boots=atlas('worn_stride',16,16,6,count('legs'))
  const seen=new Set()
  for(const slot of Object.keys(legacy)){
    const parts=catalog.filter(it=>it.slot===slot)
    const first=legacy[slot].length
    const outlines=new Map()
    for(const guild of [false,true]){
      const prefix=guild?'guild_':'worn_'
      const items=parts.filter(it=>(it.row!==undefined)===guild)
      const page=atlas(prefix+slot,40,48,poseCount,items.length)
      const sleeves=slot==='armor'?atlas(prefix+'sleeves',20,14,items.length):null
      for(const item of items){
        const row=guild?item.row:legacy[slot].indexOf(item.id)
        const key=prefix+slot+'/'+row
        if(!Number.isInteger(row)||row<0||row>=items.length||seen.has(key))throw Error('Invalid row '+item.id)
        seen.add(key)
        const joint=row+(guild?first:0)
        for(const [pose,[x,y]] of joints.OFFSETS.entries()){
          if(slot==='legs')leg(page.cell(pose,row),item,joints.STRIDES[pose])
          else (slot==='helmet'?helm:coat)(page.cell(pose,row,x*2,y*2),item)
        }
        if(sleeves){
          sleeve(sleeves.cell(row),item)
          shoulder(trim.cell(joint,0),item)
          fitting(trim.cell(joint,1),item)
          for(let i=0;i<8;i++)train(tails.cell(i,joint),item,i)
        }else if(slot==='legs')stride(boots,item,joint)
        const shape=silhouette(page,row,sleeves?trim:null,joint)
        if(outlines.has(shape))throw Error('Duplicate silhouette: '+outlines.get(shape)+' / '+item.id)
        outlines.set(shape,item.id)
      }
    }
  }
  if(seen.size!==catalog.length)throw Error('Missing wardrobe row')
  for(const slot of ['bag','rig']){
    const page=atlas('worn_'+slot,40,48,poseCount,6)
    for(let i=0;i<6;i++)for(const [pose,[x,y]] of joints.OFFSETS.entries()){
      luggage(page.cell(pose,i,2*x,2*y),slot,i+1)
    }
  }
  const sizes={}
  for(const [name,page] of Object.entries(pages)){
    writeFileSync(join(tmp,name+'.rgba'),page.buffer)
    sizes[name]=page.size
  }
  writeFileSync(join(tmp,'sizes.json'),JSON.stringify(sizes))
  const flags=process.argv.includes('--wear-only')?['--wear-only']:[]
  execFileSync(engine,
    ['--headless','--path','.','--script','res://tools/forge_assets.gd','--',tmp,...flags],{stdio:'inherit'})
}
try{build()}finally{rmSync(tmp,{recursive:true,force:true})}
