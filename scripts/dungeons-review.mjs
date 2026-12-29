import fs from 'node:fs';
import { createHash, randomUUID } from 'node:crypto';
import { join, relative, resolve, isAbsolute } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const dir = join(root, '.dungeons-review');
const [action = 'list', id, priority, explanation, ...args] = process.argv.slice(2);
const valid = name => /^[a-f0-9]{32}$/.test(name);
const read = name => JSON.parse(fs.readFileSync(join(dir,name,'review.json'),'utf8'));
const hash = data => createHash('sha256').update(data).digest('hex');
function targets(r) {
  return r.marks.flatMap((m,i)=>{
    const t=m.target||m;
    if(m.candidates)return [{mark:i+1,candidates:m.candidates.map(c=>c.label)}];
    if(!t.character&&!t.node)return [];
    return [{mark:i+1,character:t.label||t.character,animation:t.animation,clip:t.clip,
      frameIndex:t.frame,node:t.node,resource:t.resource}];
  });
}

function dimensions(data) {
  if (data.readUInt16BE() !== 0xffd8 || data.readUInt16BE(data.length-2)!==0xffd9) throw Error('Se requiere JPEG');
  for(let i=2; i<data.length-9 && data[i]===255;){
    const type=data[i+1], length=data.readUInt16BE(i+2);
    if([192,193,194].includes(type))return data.subarray(i+5,i+9).toString('hex');
    if(length<2)break;
    i+=length+2;
  }
  throw Error('JPEG inválido');
}

function write(file,data){
  const temp=file+'.'+randomUUID()+'.part';
  fs.writeFileSync(temp,data,{flag:'wx',flush:true});
  fs.renameSync(temp,file);
}

if(action==='archive'){
  const archiveDir=join(dir,'_archived');
  let archived=0, failed=0;
  for(const name of fs.existsSync(dir)?fs.readdirSync(dir).filter(valid):[]){
    if(!fs.existsSync(join(dir,name,'review.json')))continue;
    const r=read(name);
    if(r.draft||r.state!=='Aprobado')continue;
    try{
      fs.mkdirSync(archiveDir,{recursive:true});
      let dst=join(archiveDir,name);
      if(fs.existsSync(dst))dst=join(archiveDir,name+'-'+Date.now());
      fs.renameSync(join(dir,name),dst);
      archived++;
    }catch{failed++;}
  }
  console.log(JSON.stringify({archived,failed,destination:'.dungeons-review/_archived'}));
  if(failed>0)process.exitCode=1;
}else if(action==='list'){
  const stateRank=s=>({ 'Para validar':0, 'Reabierto':1, 'Pendiente':2, 'En desarrollo':3, 'Aprobado':4 }[s]??5);
  const prioRank=p=>({ P0:0, P1:1, P2:2, P3:3 }[p]??4);
  const items=[];
  for(const name of fs.existsSync(dir)?fs.readdirSync(dir).filter(valid):[]){
    if(!fs.existsSync(join(dir,name,'review.json')))continue;
    const r=read(name);
    if(!r.draft)items.push(r);
  }
  items.sort((a,b)=>{
    if(a.map!==b.map){
      if(a.map==='Carga')return 1;
      if(b.map==='Carga')return -1;
      return String(a.map).localeCompare(String(b.map),'es');
    }
    const ds=stateRank(a.state)-stateRank(b.state);
    if(ds!==0)return ds;
    const dp=prioRank(a.priority)-prioRank(b.priority);
    if(dp!==0)return dp;
    return String(b.updated||'').localeCompare(String(a.updated||''));
  });
  for(const r of items){
    const entry={id:r.id,state:r.state,priority:r.priority,map:r.map,
      category:r.category,skill:r.loading?.skill,destination:r.loading?.destination,targets:targets(r),comment:r.comment};
    if(r.scene_batch)entry.scene_batch=r.scene_batch;
    if(r.scene_index!=null)entry.scene_index=r.scene_index;
    if(r.scene_general)entry.scene_general=true;
    if(r.scene_note)entry.scene_note=r.scene_note;
    console.log(JSON.stringify(entry));
  }
}else{
  if(!valid(id)||!['start','ready'].includes(action)||!/^P[0-3]$/.test(priority)||!explanation?.trim())
    throw Error('Uso: start|ready ID P0–P3 "nota" [resultado.jpg para ready] archivos...');
  const path=join(dir,id), r=read(id), revision=r.revision;
  if(r.id!==id||r.draft||!['Pendiente','Reabierto','En desarrollo'].includes(r.state))throw Error('Estado incompatible');
  let image;
  if(action==='ready'){
    if(r.state!=='En desarrollo')throw Error('Primero usa start');
    image=fs.readFileSync(args.shift());
    const before=fs.readFileSync(join(path,'original.jpg'));
    if(hash(before)!==r.original_sha256||dimensions(before)!==dimensions(image))throw Error('Comprueba original y resolución');
    r.result=explanation;
    r.after_sha256=hash(image);
  }
  r.files=args.map(file=>{
    const local=relative(root,resolve(file)).replaceAll('\\','/');
    if(!local||isAbsolute(local)||local.startsWith('..')||/^(data|\.git|\.dungeons-review)\/|\/private\//i.test(local))throw Error('Ruta inválida');
    return local;
  });
  r.priority=priority;
  r.state=image?'Para validar':'En desarrollo';
  r.revision++;
  r.updated=new Date().toISOString();
  r.history.push({at:r.updated,state:r.state,note:explanation,files:r.files,...(image?{sha256:r.after_sha256}:{})});
  const json=JSON.stringify(r,null,2);
  const context=r.loading?'\n'+(r.loading.name||r.loading.skill)+' · '+r.location+' · '+r.loading.elapsed_ms+' ms\n':'';
  const marks=targets(r).map(t=>'\nMarca '+t.mark+' · '+(t.candidates?'Posibles personajes: '+t.candidates.join(', '):
    [t.character,t.animation,t.clip!=null?'clip '+t.clip:null,t.frameIndex!=null?'fotograma '+(t.frameIndex+1):null,t.node].filter(Boolean).join(' · '))+'\n').join('');
  const md='# '+id+' · '+priority+' · '+r.state+'\n\n'+r.comment+'\n\n'+r.map+' · '+r.category+'\n'+context+marks+r.history.map(h=>'\n- '+h.at+' · '+h.state+' · '+h.note).join('');
  const used=fs.readdirSync(dir).filter(valid).reduce((sum,name)=>sum+fs.readdirSync(join(dir,name)).reduce((n,f)=>n+fs.statSync(join(dir,name,f)).size,0),0);
  if(used+Buffer.byteLength(json+md)+(image?.length??0)>1048576*(Number(process.env.DUNGEONS_REVIEW_MB)||512))throw Error('Límite de almacenamiento');
  if(read(id).revision!==revision)throw Error('Revisión modificada');
  if(image)write(join(path,'after.jpg'),image);
  write(join(path,'review.md'),md);
  write(join(path,'review.json'),json);
  console.log(id,r.state);
}
