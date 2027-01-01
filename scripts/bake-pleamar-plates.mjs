// Bake only the delivered plates. Never promote thumbnails or replace live animations.
import fs from 'node:fs';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
const root='campaigns/stormwreck-isle/public/art/characters/pleamar-gemini-v1';
const defs='prototypes/godot-shared/characters/definitions/animations';
const sha=p=>createHash('sha256').update(fs.readFileSync(p)).digest('hex');
const ff=(args,input)=>execFileSync('ffmpeg',['-v','error','-y',...args],{input,maxBuffer:40e6});
const actions='illness help meditation recovery sunlight distress guide leader awaken lash launch flight latch feed detach form land bite dissolve uncoil'.split(' ');
const directions=['s','se','e','ne','n'];
const index=[],ids=new Set();
for(let n=1;n<=21;n++){
 const source=root+'/masters/'+(n===4?'sinensa-04.png':(n===21?'revised-03b':(n<=5||n===18?'revised-':'')+String(n).padStart(2,'0'))+'.webp'),action=n===21?'meditate':actions[n-1];
 const character='sw-'+(n===4||n===8?'sinensa':n===2||n===6?'myconid-sprout':n<=7||n===21?'myconid-adult':n<=10?'violet-fungus':n<=15?'stirge':n<=19?'fume-drake':'fire-snake');
 const raw=ff(['-i',source,'-pix_fmt','rgba','-f','rawvideo','pipe:1']);
 const size=Math.sqrt(raw.length/4),thumb=size===200;
 if(![200,1024,1254,2048].includes(size))throw Error(source);
 const side=thumb?40:Math.ceil(size/5)+16;
 const base=JSON.parse(fs.readFileSync(defs+'/'+character+'-pleamar-front.json'));
 const rec={source,hash:sha(source),size,action,character,referenceOnly:thumb,views:[]};
 for(const [col,direction] of directions.entries()){
  const seq=[],keys=[];
  for(let row=0;row<5;row++){
   const cut=i=>Math.round(size*i/5);
   const x=n===4?[0,263,519,756,1003,size]:[0,1,2,3,4,5].map(cut);
   const y=n===4?[0,248,492,736,988,size]:[0,1,2,3,4,5].map(cut);
   const x0=x[col],y0=y[row],w=x[col+1]-x0+(n===10&&row===3&&col===2?16:0),h=y[row+1]-y0;
   const pixels=Buffer.alloc(w*h*4);
   for(let y=0;y<h;y++)raw.copy(pixels,y*w*4,4*((y0+y)*size+x0),4*((y0+y)*size+x0+w));
   // Preserve the five original cells including sparse particles and soft smoke.
   if(thumb){seq.push(pixels);continue}
   const seen=new Uint8Array(w*h),groups=[];
   for(let i=0;i<w*h;i++){
    if(seen[i]||pixels[i*4+3]<12)continue;
    const q=[i];seen[i]=1;
    for(let k=0;k<q.length;k++){
     let u=q[k];
     for(let v of [u-1,u+1,u-w,u+w])if(!seen[v]&&pixels[4*v+3]>=12&&Math.abs(v%w-u%w)<2){seen[v]=1;q.push(v)}
    }
    groups.push(q);
   }
   groups.sort((a,b)=>b.length-a.length);
   if(!groups.length)throw Error(source+': empty '+row+','+col);
   const smoke=n>=16&&n<=19,air=n>=11&&n<=19;
   let l=w,r=0,t=h,b=0;
   for(const g of groups){
    if(g.length<groups[0].length*(smoke?.002:.012)){for(const u of g)pixels[4*u+3]=0;continue}
    for(const u of g){let x=u%w,y=Math.floor(u/w);l=Math.min(l,x);r=Math.max(r,x);t=Math.min(t,y);b=Math.max(b,y)}
   }
   const dx=Math.round((side-l-r)/2),dy=air?Math.round((side-t-b)/2):side-8-b;
   keys.push({row,box:[l,t,r,b],edge:l===0||t===0||r===w-1||b===h-1});
   for(let phase=0;phase<2;phase++){
    const frame=Buffer.alloc(side*side*4);
    for(let y=t;y<=b;y++){
     const drift=phase?Math.round((b-y)/(b-t+1)*side*.009)*(row%2?1:-1):0;
     const out=4*((y+dy)*side+l+dx+drift);
     pixels.copy(frame,out,4*(y*w+l),4*(y*w+r+1));
    }
    seq.push(frame);
   }
  }
  const id=character+'-pleamar-plate'+action+direction;
  const dir=root+'/'+(thumb?'references':'clips')+'/'+id;
  fs.mkdirSync(dir,{recursive:true});
  ff(['-f','rawvideo','-pix_fmt','rgba','-s',side+'x'+side,'-i','pipe:0','-c:v','libwebp','-lossless','1','-compression_level','1','-f','image2',dir+'/%02d.webp'],Buffer.concat(seq));
  const frames=seq.map((_,j)=>dir+'/'+String(j+1).padStart(2,'0')+'.webp');
  const hashes=frames.map(sha);
  rec.views.push({direction,keys,frames,hashes});
  if(thumb)continue;
  const d={...base,id,direction,action:'pleamar_plate'+action+direction,frames,fps:10,loop:n===12,pivot:[.5,n>=11&&n<=19?base.pivot[1]:(side-8)/side],referenceHeight:Math.round(side*.83),minimumDistinctFrames:new Set(hashes).size,production:{base:base.id,source,sourceHash:rec.hash,rig:'scripts/bake-pleamar-plates.mjs'},review:{visual:'pending',userAcceptance:'pending'}};
  if(n===4)d.referenceHeight=286;
  fs.writeFileSync(defs+'/'+id+'.json',JSON.stringify(d,null,2)+'\n');
  ids.add(character);ids.add(id);
 }
 index.push(rec);console.log(n,action,rec.views.flatMap(v=>v.keys).filter(k=>k.edge).length);
}
fs.writeFileSync(root+'/index.json',JSON.stringify(index,null,2)+'\n');
fs.writeFileSync(root+'/scope.txt',[...ids].join(',')+'\n');

