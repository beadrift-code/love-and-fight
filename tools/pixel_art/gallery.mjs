// GODOT_BIN=godot node tools/pixel_art/gallery.mjs
// Read the same dyes and joints used by guild.mjs, never the previous bake.
import {specs} from './wardrobe/helms.mjs'
import {design} from './wardrobe/coats.mjs'
import {legStyle} from './wardrobe/legs.mjs'
import {satchels} from './wardrobe/leather.mjs'
import {ramp,thread} from './wardrobe/loom.mjs'
import {readFileSync,writeFileSync,mkdtempSync,rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {execFileSync} from 'node:child_process'
import {fileURLToPath} from 'node:url'
process.chdir(fileURLToPath(new URL('../../',import.meta.url)))
const dyes={}
const rows=JSON.parse(readFileSync('scripts/data/armor_lines.json'))
for(const item of rows){
  const id=item.id
  let c
  if(item.slot==='legs')c=legStyle(item,true).c
  if(item.slot==='armor')c=design(item).c
  if(item.slot==='helmet')c=thread(ramp(specs[id.replace('helm_guild_','')]))
  dyes[id]=[c.s,c.b,c.l,c.g]
}
dyes.helm_leather=['211a30','312941','756681','d89b58']
dyes.arm_hunter_coat=['211a30','312941','756681','d89b58']
for(const row of JSON.parse(readFileSync('scripts/data/equipment_art.json')).wear.armor){
  if(!dyes[row])throw Error(row)
}
for(const match of readFileSync('scripts/data/armor_bags_catalog.gd','utf8').matchAll(/"id":\s*"((?:bag|rig)_[^"]+)"[^}]*?"rarity":\s*([1-6])/g))
  dyes[match[1]]=satchels[Number(match[2])-1].split(' ')
if(Object.keys(dyes).length!==114)throw Error('Missing wear dyes')
const tmp=mkdtempSync(join(tmpdir(),'laf-gallery-'))
try{
  const path=join(tmp,'colors.json')
  writeFileSync(path,JSON.stringify(dyes))
  execFileSync(process.env.GODOT_BIN||'godot',['--headless','-s','tools/bake_gallery.gd','--',path],{stdio:'inherit'})
}finally{rmSync(tmp,{recursive:true,force:true})}
