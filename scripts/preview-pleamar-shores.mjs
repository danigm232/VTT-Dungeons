import fs from 'node:fs';
import {createHash} from 'node:crypto';
const base='campaigns/stormwreck-isle/public/art/characters/pleamar-shores-v1/';
const clips=[];
const next=process.argv.includes('--next');
for(const group of next?['cave','care']:['shore','water','linked']){
 for(const c of JSON.parse(fs.readFileSync(base+group+'.json'))){
  c.frames.forEach((f,i)=>{
   if(createHash('sha256').update(fs.readFileSync(f)).digest('hex')!==c.hashes[i])throw Error(f);
  });
  const [actor,pose]=c.id.split('-pleamar-');
  clips.push({group,actor:c.character||actor,action:c.action||pose.replace(/^plate/,'').slice(0,-c.direction.length),dir:c.direction,fps:c.fps||10,frames:c.frames});
 }
}
function gallery(data){
 const labels={'sw-myconid-adult':'Micónido adulto','sw-myconid-sprout':'Brote','sw-sinensa':'Sinensa',study:'Inspeccionar',gather:'Recoger hongo',sample:'Buscar muestras',mineral:'Examinar cristal',fracture:'Golpear cristal',triage:'Atender',prepare:'Preparar remedio',administer:'Ofrecer remedio',shelter:'Esconderse',peek:'Asomarse',rejoice:'Celebrar',accept:'Recibir ayuda',relief:'Recobrar fuerzas',recover:'Incorporarse',maria:'Trinity',mia:'Mía',mike:'Mike','sw-fire-snake':'Serpiente de fuego','sw-stirge':'Estirge','sw-violet-fungus':'Hongo violeta','sw-fume-drake':'Draco de humo',tumble:'Caída y derrota',slither:'Desplazamiento',wilt:'Marchitamiento',perch:'Reposo en tierra',sidehurt:'Impacto lateral',fanghit:'Mordisco recibido',tailhit:'Coletazo recibido',unhook:'Retirar estirge',freeally:'Liberar al compañero',liftally:'Ayudar a levantarse',kneewade:'Agua a las rodillas',waistwade:'Agua a la cintura',tread:'A flote',slip:'Resbalón y equilibrio',splashdown:'Caída al agua',rockclimb:'Trepar a la roca',embark:'Embarcar',disembark:'Desembarcar',surface:'Salir a la superficie',seat:'Sentado',row:'Remar',swim:'Nadar',dive:'Sumergirse'};
 const get=id=>document.getElementById(id);
 const group=get('group'),actor=get('actor'),grid=get('grid'),play=get('play'),pos=get('pos');
 let running=true,elapsed=0,last=performance.now(),images=[];
 function draw(){
  for(const [img,c] of images){
   const f=c.frames[Math.floor(elapsed*c.fps/1000)%c.frames.length];
   if(img.dataset.file!==f){img.src='../../'+f;img.dataset.file=f}
  }
  pos.value=Math.floor(elapsed/100)%10;
 }
 function show(){
  images=[];grid.replaceChildren();elapsed=0;
  for(const c of data.filter(c=>c.group===group.value&&c.actor===actor.value)){
   const box=document.createElement('article'),img=new Image();
   box.innerHTML='<b>'+ (labels[c.action]||c.action)+'</b><small>'+c.dir.toUpperCase()+' · '+(c.frames.length===1?'Fijo':c.fps+' fps')+'</small>';
   box.prepend(img);grid.append(box);images.push([img,c]);
  }
  draw();
 }
 function choose(){
  const old=actor.value;
  actor.replaceChildren(...Array.from(new Set(data.filter(c=>c.group===group.value).map(c=>c.actor)),a=>new Option(labels[a]||a,a)));
  if([...actor.options].some(o=>o.value===old))actor.value=old;
  show();
 }
 group.onchange=choose;actor.onchange=show;
 play.onclick=()=>{running=!running;play.textContent=running?'Pausar':'Reproducir'};
 pos.oninput=()=>{if(running)play.click();elapsed=100*pos.value;draw()};
 choose();
 setInterval(()=>{const now=performance.now();if(running){elapsed+=now-last;draw()}last=now},33);
}
fs.mkdirSync('output/pleamar-fauna',{recursive:true});
fs.writeFileSync(next?'output/pleamar-fauna/tandas-3-4.html':'output/pleamar-fauna/tandas-1-2.html',`<!doctype html><html lang="es"><meta charset=utf-8><meta name="viewport" content="width=device-width"><title>Pleamar · Sprites</title>
<style>body{background:#0b1720;color:#dfeeed;font:16px system-ui;margin:4vw}h1{font:40px Georgia;color:#ffda99}nav{position:sticky;top:0;background:#0b1720;padding:16px 0;display:flex;flex-wrap:wrap;gap:12px}select,button{background:#254251;color:white;font:inherit;border:0;border-radius:8px;padding:10px}main{display:grid;grid-template-columns:repeat(5,1fr);gap:10px}article{background:radial-gradient(#35515a,#162934);border-radius:12px;text-align:center;padding:12px}img{width:100%;height:210px;object-fit:contain;display:block;margin-bottom:12px}small{display:block;color:#9edfd4;margin:6px}@media(max-width:850px){main{grid-template-columns:repeat(2,1fr)}}</style>
<h1>Cuevas de Pleamar</h1>Vistas originales · Sin reflejos automáticos ni efectos del mapa
<nav><select id=group>${next?'<option value=cave>03 · Exploración</option><option value=care>04 · Colonia</option>':'<option value=shore>01 · Combate y fauna</option><option value=water>02 · Agua y barca</option><option value=linked>02 · Clips reutilizados</option>'}</select><select id=actor></select><button id=play>Pausar</button><input type=range id=pos min=0 max=9 aria-label="Décimas de segundo"></nav><main id=grid></main><script>(${gallery.toString()})(${JSON.stringify(clips)})</script></html>`);
console.log(clips.length,clips.reduce((n,c)=>n+c.frames.length,0));

