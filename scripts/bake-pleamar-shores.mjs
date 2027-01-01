// Bake only the specified batch. Input originals are immutable.
import fs from 'node:fs';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
const art='campaigns/stormwreck-isle/public/art/characters/pleamar-shores-v1',defs='prototypes/godot-shared/characters/definitions/animations';
const sha=p=>createHash('sha256').update(fs.readFileSync(p)).digest('hex');
const ff=(args,input)=>execFileSync('ffmpeg',['-v','error','-y',...args],{input,maxBuffer:40e6});
const rgba=p=>ff(['-i',p,'-pix_fmt','rgba','-f','rawvideo','pipe:1']);
const load=id=>JSON.parse(fs.readFileSync(defs+'/'+id+'.json'));
const ids=new Set(),index=[],dirs=['s','se','e','ne','n'],heroes=['mike','mia','maria'];
const water=process.argv.includes('--water'),scope=process.argv.includes('--cave')?'cave':process.argv.includes('--care')?'care':water?'water':'shore';
function extract(pixels,W,x,y,w,h,source,threshold=35){
 const seen=new Uint8Array(w*h),groups=[],off=i=>4*((y+Math.floor(i/w))*W+x+i%w);
 for(let i=0;i<w*h;i++){
  if(seen[i]||pixels[off(i)+3]<threshold)continue;
  const q=[i];seen[i]=1;
  for(let k=0;k<q.length;k++){
   let a=q[k];
   for(let v of [a-1,a+1,a-w,a+w])if(v>=0&&v<w*h&&!seen[v]&&Math.abs(v%w-a%w)<=1&&pixels[off(v)+3]>=threshold){seen[v]=1;q.push(v)}
  }
  groups.push(q);
 }
 groups.sort((a,b)=>b.length-a.length);
 if(!groups[0]||groups[0].length<500)throw Error('Empty '+source+' '+x+','+y);
 const buf=Buffer.alloc(w*h*4);
 let l=w,r=0,t=h,b=0;
 for(const g of groups){
  if(g.length<groups[0].length*.009)break;
  if((scope==='care'||scope==='cave') && g!==groups[0] &&
     g.every(v=>v%w<14||v%w>=w-14||v<14*w||v>=(h-14)*w))continue;
  for(const k of g){
   const u=k%w,v=Math.floor(k/w);
   l=Math.min(l,u);r=Math.max(r,u);t=Math.min(t,v);b=Math.max(b,v);
   buf.writeUInt32LE(pixels.readUInt32LE(off(k)),4*k);
  }
 }
 if(!l||!t||r===w-1||b===h-1)console.log('edge',source.split('/').pop(),x,y,l,t,r,b,w,h);
 return {source,buf,w,l,r,t,b};
}
function atlas(name){
 const source=art+'/masters/'+name+'.png',p=rgba(source),n=Math.sqrt(p.length/4);
 if(!Number.isInteger(n))throw Error(source);
 const alpha=name.includes('-water')||name.includes('-boat')||['cave','care'].includes(scope)?104:name.startsWith('mike')?105:name==='fume-drake'?54:42;
 function cuts(start,end,axis){
  let a=[0];
  for(let i=1;i<5;i++){
   let best=1e9,cut=0;
   for(let j=Math.round(n*i/5)-38;j<=Math.round(n*i/5)+38;j++){
    let cost=Math.abs(j-n*i/5)*.03;
    for(let k=start;k<end;k++)if(p[4*(axis?k*n+j:j*n+k)+3]>=alpha)cost++;
    if(cost<best){best=cost;cut=j}
   }
   a.push(cut);
  }
  return [...a,n];
 }
 const rows=cuts(0,n,false);
 return dirs.map((_,y)=>{
  const cols=cuts(rows[y],rows[y+1],true);
  return dirs.map((_,x)=>{
   const pad=['cave','care'].includes(scope)?10:0;
   const l=Math.max(0,cols[x]-pad),t=Math.max(0,rows[y]-pad);
   return extract(p,n,l,t,Math.min(n,cols[x+1]+pad)-l,Math.min(n,rows[y+1]+pad)-t,source,alpha);
  });
 });
}
const rawCache=new Map();
function original(id,j=0){
 const d=load(id),f=d.frames[j],source=f.file||f;
 if(rawCache.has(source))return rawCache.get(source);
 const [w,h]=String(execFileSync('ffprobe',['-v','error','-show_entries','stream=width,height','-of','csv=p=0',source])).trim().split(',').map(Number);
 const p=extract(rgba(source),w,0,0,w,h,source);
 rawCache.set(source,p);return p;
}
const height=p=>p.b-p.t+1;
function bake(who,action,direction,keys,ref,fn,loop=false){
 const hero=heroes.includes(who),base=load(who+'-pleamar-'+(hero?'scorch':'front'));
 const key=(hero?'':'plate')+action+direction,id=who+'-pleamar-'+key,dir=art+'/clips/'+id;
 const W=hero?320:336,H=280,goal=hero?218:215;
 const frames=[];
 for(let i=0;i<10;i++){
  const pose=fn(i),{k,sx=1,sy=1,shift=0,lean=0,dy=0,shade=1,cut=0,alpha=1}=pose;
  const p=keys[k],size=goal/(pose.ref||ref),xs=size*sx,ys=size*sy;
  const out=Buffer.alloc(W*H*4),cx=(p.l+p.r)/2,baseY=H-9+dy;
  const surface=H-9-Math.round(cut*goal);
  for(let y=0;y<H;y++){
   const sy0=p.b+Math.round((y-baseY)/ys);
   if(sy0<p.t||sy0>p.b||y>surface)continue;
   const move=shift+lean*(p.b-sy0)/height(p);
   for(let x=0;x<W;x++){
    const u=Math.round(cx+(x-W/2-move)/xs);
    if(u<p.l||u>p.r)continue;
    const a=4*(sy0*p.w+u),z=4*(y*W+x);
    if(p.buf[a+3]===0)continue;
    if(x===0||x===W-1||y===0)throw Error('clipped '+id+' '+i);
    for(let c=0;c<3;c++)out[z+c]=Math.min(255,Math.round(p.buf[a+c]*shade));
    out[z+3]=Math.round(p.buf[a+3]*alpha*(cut?Math.min(1,(surface-y+1)/4):1));
   }
  }
  frames.push(out);
 }
 fs.mkdirSync(dir,{recursive:true});
 ff(['-f','rawvideo','-pix_fmt','rgba','-s',W+'x'+H,'-i','pipe:0','-c:v','libwebp','-lossless','1','-compression_level','1','-f','image2',dir+'/%02d.webp'],Buffer.concat(frames));
 const paths=frames.map((_,j)=>dir+'/'+String(j+1).padStart(2,'0')+'.webp'),hashes=paths.map(sha);
 const sources=[...new Set(keys.map(p=>p.source))];
 const d={...base,id,direction,action:'pleamar_'+key,frames:paths,fps:10,loop,pivot:[.5,(H-8)/H],referenceHeight:goal,minimumDistinctFrames:new Set(hashes).size,production:{base:base.id,source:sources[0],sourceHash:sha(sources[0]),rig:'scripts/bake-pleamar-shores.mjs'},review:{visual:'pending',userAcceptance:'pending'}};
 fs.writeFileSync(defs+'/'+id+'.json',JSON.stringify(d,null,2)+'\n');
 index.push({id,direction,sources:sources.map(path=>({path,hash:sha(path)})),frames:paths,hashes});
 ids.add(who);ids.add(id);
}
if(scope==='cave'||scope==='care'){
 const party=scope==='cave';
 const actors=party?heroes:['sw-myconid-adult','sw-myconid-sprout','sw-sinensa'];
 for(const [a,who] of actors.entries()){
  const sheet=atlas(who+'-'+scope);
  for(const [j,d] of dirs.entries()){
   const keys=sheet.map(row=>row[j]);
   const rest=original(party?'sw-compass-'+who+'-rest-'+d:who+'-pleamar-'+['front','near','side','far','rear'][j]);
   keys.push(rest);
   const full=Math.max(...keys.slice(0,5).map(height));
   const poses=party?[
    ['study',[5,0,0,1,1,1,1,0,0,5]],
    ['gather',[5,0,1,1,1,2,2,2,2,2]],
    ['sample',[5,0,1,1,1,0,0,0,5,5]],
    ['mineral',[5,0,0,3,3,3,3,3,3,3]],
    ['fracture',[5,5,5,4,4,4,4,0,0,5]]
   ]:[
    [['triage',[5,0,0,0,1,1,1,1,1,1]],['prepare',[1,1,2,2,2,3,3,3,3,3]],['administer',[3,3,3,4,4,4,4,4,1,1]]],
    [['shelter',[0,0,1,1,1,2,2,2,2,2]],['peek',[2,2,3,3,3,3,3,3,2,2]],['rejoice',[2,3,3,0,4,4,4,4,0,5]]],
    [['accept',[0,0,1,1,1,1,2,2,2,2]],['relief',[2,2,2,2,3,3,3,3,3,3]],['recover',[3,3,3,4,4,4,4,4,5,5]]]
   ][a];
   for(const [name,path] of poses){
    bake(who,name,d,keys,full,i=>{
     const k=path[i],p=keys[k],t=i/9,s=Math.sin(t*Math.PI),pulse=Math.sin(t*Math.PI*2);
     const force=name==='fracture'?[0,-4,-10,5,16,11,7,5,2,0][i]:s*7;
     const hop=name==='rejoice'&&k===4;
     const ref=k===5?height(p):Math.max(full,(p.r-p.l+1)*.79);
     return {k,ref,lean:force*[.16,.65,1,.65,.16][j]+pulse*2,sy:1-.003*force+.021*pulse,dy:hop?-Math.round(17*Math.sin((i-3)*Math.PI/5)):0};
    });
   }
  }
 }
}else if(!water){
 for(const [name,action,ref] of [['snake','slither',248],['stirge','tumble',186],['violet-fungus','wilt',217],['fume-drake','perch',254]]){
  const cells=atlas(name);
  for(const [j,d] of dirs.entries()){
   if(name==='snake'&&[1,2].includes(j))continue;
   const keys=cells.map(row=>row[j]),who='sw-'+(name==='snake'?'fire-snake':name);
   bake(who,action,d,keys,ref,i=>{
    const t=i/9;
    if(action==='wilt')return {k:[0,0,1,1,2,2,4,4,4,4][i],sy:1-t*.26,shade:1-.49*t,lean:6*Math.sin(t*5)};
    if(action==='tumble')return {k:Math.floor(i/2),lean:Math.sin(t*7)*9,sy:1-.13*t,shade:1-.25*t};
    return {k:Math.floor(i/2),lean:Math.sin(i*Math.PI/5)*(action==='slither'?9:3),sy:1+.018*Math.sin(i*Math.PI/5)};
   },action==='perch'||action==='slither');
   if(name==='fume-drake'&&d==='e'){
    const hurt=[original(who+'-pleamar-side'),original(who+'-pleamar-hurt',2),keys[1]];
    bake(who,'sidehurt',d,hurt,204,i=>{const k=[0,0,1,1,1,2,2,2,0,0][i],t=Math.sin(i*Math.PI/9);return {k,ref:height(hurt[k]),lean:-19*t,sy:1-.15*t,shift:-7*t}});
   }
  }
 }
 for(const hero of heroes){
  const sheet=atlas(hero+'-combat');
  for(const [j,d] of dirs.entries()){
   if(j===1)continue;
   const guard=original('sw-compass-'+hero+'-guard-'+d);
   for(const [row,action] of ['fanghit','tailhit','unhook','freeally','liftally'].entries()){
    const reach=row>2,hit=sheet[row][j],keys=[hit,guard];
    bake(hero,action,d,keys,214,i=>{
     const k=i===0||i===9?1:0,t=Math.sin(Math.pow(i/9,reach?1.26:0.66)*Math.PI);
     return {k,ref:k?height(guard):Math.max(207,height(hit)),lean:(reach?13:-12)*t*(d==='s'||d==='n'?.35:1)+(row===2?6*Math.sin(i*2):0),sy:1-.055*t,shift:reach?4*t:-4*t,dy:row===0?-Math.round(t*5):0};
    });
   }
  }
 }
}
if(water){
 const linked=[];
 for(const who of heroes){
  const wet=atlas(who+'-water'),boat=atlas(who+'-boat');
  for(const d of [...dirs,'nw','w','sw']){
   for(const action of ['seat','row','swim','dive']){
    const id='sw-'+who+'-'+action+'-'+d,clip=load(id);
    linked.push({id,direction:d,action,character:who,fps:clip.fps,frames:clip.frames,hashes:clip.frames.map(sha)});
   }
  }
  for(const [j,d] of dirs.entries()){
   const a=wet.map(row=>row[j]),b=boat.map(row=>row[j]);
   const stand=original('sw-compass-'+who+'-rest-'+d);
   const sequence=(name,keys,order,animate,loop=false)=>{
    bake(who,name,d,keys,219,i=>{
     const k=order[i],p=keys[k],t=i/9;
     return {k,ref:p===stand?height(p):Math.max(214,height(p)),...animate(i,t)};
    },loop);
   };
   const wave=i=>Math.sin(i*Math.PI/5);
   for(const [name,depth] of [['kneewade',.28],['waistwade',.52]]){
    sequence(name,[a[0],a[1],stand],[2,0,0,0,0,2,1,1,1,1],(i,t)=>({
     cut:depth,lean:wave(i+.35)*(depth>.4?9:5),shift:Math.round(wave(i)*3),
     dy:-Math.round(Math.abs(wave(i))*6),sy:1-.026*Math.cos(i*1.2566+.42),shade:1-.035*Math.abs(wave(i))
    }),true);
   }
   sequence('tread',[b[0]],[0,0,0,0,0,0,0,0,0,0],i=>({dy:Math.round(wave(i)*6),lean:4*Math.cos(i*Math.PI/5),cut:.59,sy:1+.018*wave(i)}),true);
   sequence('slip',[stand,a[2],a[0],a[1]],[0,1,1,1,1,3,3,2,2,0],(i,t)=>({lean:-14*Math.sin(t*5.7),sy:1-.09*Math.sin(Math.PI*t),shift:-6*wave(i)}));
   sequence('splashdown',[stand,a[2],a[3],b[0]],[0,1,1,2,2,2,2,3,3,3],(i,t)=>({
    lean:-7*Math.sin(t*5),sy:1-.05*t,cut:[0,0,0,0,.12,.32,.5,.75,.66,.59][i],dy:Math.round(-7*Math.sin(Math.PI*t))
   }));
   sequence('rockclimb',[b[0],b[1],b[2],a[4],a[0],stand],[0,1,1,2,2,3,3,3,4,5],(i,t)=>({
    cut:[.59,.55,.49,.40,.32,.18,.10,0,0,0][i],lean:7*wave(i),sy:1-.04*Math.sin(t*4.4)
   }));
   sequence('embark',[stand,a[0],b[3],a[4],b[4]],[0,1,1,2,2,3,3,4,4,4],(i,t)=>({
    lean:6*Math.sin(t*4.5),sy:1-.055*t,dy:-Math.round(9*Math.sin(Math.PI*t))
   }));
   sequence('disembark',[b[4],b[2],b[3],a[1],stand],[0,0,1,1,2,2,3,3,4,4],(i,t)=>({
    lean:7*wave(i),sy:.94+.06*t,dy:-Math.round(10*Math.sin(Math.PI*t))
   }));
   sequence('surface',[b[1],b[0]],[0,0,0,0,0,1,1,1,1,1],(i,t)=>({
    cut:.59+.34*Math.pow(1-t,2),lean:5*wave(i),sy:.98+.03*t,alpha:.4+.6*t
   }));
  }
 }
 fs.writeFileSync(art+'/linked.json',JSON.stringify(linked,null,2)+'\n');
}
fs.writeFileSync(art+'/'+scope+'.json',JSON.stringify(index,null,2)+'\n');
fs.writeFileSync(art+'/'+scope+'.txt',[...ids].join(',')+'\n');
console.log(scope,index.length);

