// Offline processing for Pleamar B3 and B6. Source rows are poses for creatures, actions for heroes.
import fs from 'node:fs';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
const art='campaigns/stormwreck-isle/public/art/characters/pleamar-embers-v1',defs='prototypes/godot-shared/characters/definitions/animations';
const sha=p=>createHash('sha256').update(fs.readFileSync(p)).digest('hex');
const ff=(args,input)=>execFileSync('ffmpeg',['-v','error','-y',...args],{input,maxBuffer:40e6});
const ids=new Set(),index=[],dirs=['s','se','e','ne','n'];
const snake='sw-fire-snake', heroes=['mike','mia','maria'];
const actions=['fanghit','tailhit','unhook','freeally','liftally'];
const cuts={tail:[0,265,515,735,937,1254],cool:[0,260,535,774,1010,1254],fang:[0,244,495,736,955,1254],coil:[0,261,496,752,965,1254],slither:[0,270,484,705,930,1254]};
function read(name){
 const source=art+'/masters/'+name+'.png', pixels=ff(['-i',source,'-pix_fmt','rgba','-f','rawvideo','pipe:1']);
 const aid=name.endsWith('-aid'),n=aid?1619:1254,rows=aid?[0,328,637,971]:cuts[name]||[0,252,502,751,1000,n];
 if(pixels.length!==4*n*rows.at(-1))throw Error(source);
 if(aid)for(let i=3;i<pixels.length;i+=4)pixels[i]=Math.round(255*Math.max(0,pixels[i]-88)/167);
 return Array.from({length:rows.length-1},(_,row)=>{
  const cols=aid?[0,324,646,959,1283,n]:name==='slither'?[0,628,n]:name==='tail'&&row===2?[0,270,514,784,1025,n]:name==='cool'?[0,270,512,783,1000,n]:name==='tail'?[0,270,518,770,1010,n]:[0,251,502,752,1003,n];
  return cols.slice(1).map((right,col)=>{
   const split=name==='tail'&&row===2;
   const left=split&&col===3?770:cols[col],top=rows[row],bottom=rows[row+1],w=(split&&col===2?792:right)-left,h=bottom-top;
   const seen=new Uint8Array(w*h),groups=[];
   const off=i=>4*((top+Math.floor(i/w))*n+left+i%w);
   // The tip of the side view crosses above the next coil. Route the cut through the gap.
   if(split&&(col===2||col===3))for(let i=0;i<w*h;i++){
    const side=left+i%w<(top+Math.floor(i/w)<599?790:774);
    if(side!==(col===2))seen[i]=1;
   }
   for(let i=0;i<w*h;i++){
    if(seen[i]||pixels[off(i)+3]<20)continue;
    let q=[i];seen[i]=1;
    for(let k=0;k<q.length;k++){
     const a=q[k];
     for(const v of [a-1,a+1,a-w,a+w])if(v>=0&&v<w*h&&!seen[v]&&Math.abs(v%w-a%w)<=1&&pixels[off(v)+3]>=20){seen[v]=1;q.push(v)}
    }
    groups.push(q);
   }
   groups.sort((a,b)=>b.length-a.length);
   const main=groups[0];
   if(!main||main.length<3000)throw Error(name+row+col);
   let l=w,r=0,t=h,b=0;
   const buf=Buffer.alloc(w*h*4);
   for(const g of groups){
    if(g.length<main.length*.008)continue;
    for(const i of g){
     const x=i%w,y=Math.floor(i/w);
     l=Math.min(l,x);r=Math.max(r,x);t=Math.min(t,y);b=Math.max(b,y);
     buf.writeUInt32LE(pixels.readUInt32LE(off(i)),i*4);
    }
   }
   if(!l||!t||r===w-1||b===h-1)console.log('edge',name,row,col,l,t,r,b,w,h);
   return {buf,w,l,r,t,b,source};
  });
 });
}
function bake(character,action,direction,poses,scale,loop=false){
 const hero=character!==snake,wide=action==='slither',base=JSON.parse(fs.readFileSync(defs+'/'+character+'-pleamar-'+(hero?'scorch':'front')+'.json'));
 const key=hero?action:'plate'+action+direction,id=character+'-pleamar-'+key,dir=art+'/clips/'+id;
 const aid=poses[0].source.endsWith('-aid.png');
 const W=wide?660:aid?360:328,H=wide?240:aid?340:280,frames=[];
 fs.mkdirSync(dir,{recursive:true});
 for(const [j,p] of poses.entries()){
  for(let k=0;k<2;k++){
   const out=Buffer.alloc(W*H*4);
   for(let y=p.t;y<=p.b;y++){
    const u=(p.b-y)/(p.b-p.t+1);
    const shift=Math.round(k*(j%2?1:-1)*u*3);
    const sweep=action==='tail'&&j===2?[0,24,52,32,28][dirs.indexOf(direction)]:0;
    const start=Math.max(2,Math.round((W-(p.r-p.l+1))/2)+shift+sweep);
    const grounded=Math.min(start,W-(p.r-p.l+1)-2);
    const dest=H-9-(p.b-y);
    if(grounded<0||dest<0)throw Error('crop '+id);
    p.buf.copy(out,(dest*W+grounded)*4,(y*p.w+p.l)*4,(y*p.w+p.r+1)*4);
   }
   frames.push(out);
  }
 }
 const args=['-f','rawvideo','-pix_fmt','rgba','-s',W+'x'+H,'-i','pipe:0'];
 const factor=hero?base.referenceHeight/scale:1;
 if(hero)args.push('-vf','scale='+Math.round(W*factor)+':'+Math.round(H*factor)+':flags=lanczos');
 ff([...args,'-c:v','libwebp','-lossless','1','-compression_level','1','-f','image2',dir+'/%02d.webp'],Buffer.concat(frames));
 const paths=frames.map((_,j)=>dir+'/'+String(j+1).padStart(2,'0')+'.webp');
 const sources=[...new Set(poses.map(p=>p.source))],hashes=paths.map(sha);
 const d={...base,id,direction,action:'pleamar_'+key,frames:paths,fps:10,loop,pivot:[0.5,(H-8)/H],referenceHeight:scale*factor,minimumDistinctFrames:new Set(hashes).size,production:{base:base.id,source:sources[0],sourceHash:sha(sources[0]),rig:'scripts/bake-pleamar-embers.mjs'},review:{visual:'pending',userAcceptance:'pending'}};
 fs.writeFileSync(defs+'/'+id+'.json',JSON.stringify(d,null,2)+'\n');
 index.push({id,direction,sources:sources.map(path=>({path,hash:sha(path)})),frames:paths,hashes});
 ids.add(character);ids.add(id);
}
for(const hero of heroes){
 const cells=read(hero);
 const aid=hero==='maria'?null:read(hero+'-aid');
 for(const [i,row] of cells.entries()){
  if(aid&&i>=2)bake(hero,actions[i],'se',aid[i-2],hero==='mike'?301:285);
  else bake(hero,actions[i],'se',row,{mike:231,mia:200,maria:213}[hero]);
 }
}
const tail=read('tail'),cool=read('cool'),coil=read('coil'),fang=read('fang'),slide=read('slither');
for(const [i,d] of dirs.entries()){
 for(const [name,sheet] of Object.entries({tail,cool,fang}))bake(snake,name,d,sheet.map(row=>row[i]),217);
 bake(snake,'recoil',d,[coil[0][i],coil[2][i],cool[1][i],coil[1][i],coil[4][i]],217);
 if(i===1||i===2)bake(snake,'slither',d,slide.map(row=>row[i===2?0:1]),355,true);
}
fs.writeFileSync(art+'/index.json',JSON.stringify(index,null,2)+'\n');
fs.writeFileSync(art+'/scope.txt',[...ids].join(',')+'\n');

