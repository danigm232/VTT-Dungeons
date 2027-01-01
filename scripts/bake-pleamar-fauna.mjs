// Offline sprite bake. Run from repository root with Node and FFmpeg.
import fs from 'node:fs';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
const colonyOnly=process.argv.includes('--colony');
const art='campaigns/stormwreck-isle/public/art/characters/pleamar-'+(colonyOnly?'colony':'fauna')+'-v1', defs='prototypes/godot-shared/characters/definitions/animations';
const load=id=>JSON.parse(fs.readFileSync(defs+'/'+id+'.json'));
const hash=p=>createHash('sha256').update(fs.readFileSync(p)).digest('hex');
const ff=(args,input)=>execFileSync('ffmpeg',['-v','error','-y',...args],{input,maxBuffer:40e6});
const rgba=p=>ff(['-i',p,'-pix_fmt','rgba','-f','rawvideo','pipe:1']);
const ramp=x=>Math.min(1,Math.max(0,x)), {sin,cos,PI}=Math;
function bake(base,pose,source,w,h,frames,loop=false,fps=10){
 const id=base.character+'-pleamar-'+pose,dir=art+'/'+base.character+'/'+pose;
 fs.mkdirSync(dir,{recursive:true});
 ff(['-f','rawvideo','-pix_fmt','rgba','-s',w+'x'+h,'-i','pipe:0','-c:v','libwebp','-lossless','1','-compression_level','1','-f','image2',dir+'/%02d.webp'],Buffer.concat(frames));
 const paths=frames.map((_,i)=>dir+'/'+String(i+1).padStart(2,'0')+'.webp');
 const d={version:1,kind:'animation',id,character:base.character,campaign:base.campaign,anatomy:base.anatomy,action:'pleamar_'+pose,direction:base.sourceDirection??({front:'s',near:'se',side:'e',far:'ne',rear:'n'})[pose]??'e',fps,loop,referenceHeight:base.referenceHeight,pivot:base.pivot,dependencies:[base.character],compatibility:{preservesAppearance:true,embeddedSlotsRetained:true,overlay:'none'},frames:paths,minimumDistinctFrames:new Set(paths.map(hash)).size,production:{base:base.id,...(base.extraSheet&&base.extraSheet!==source?{extraSheet:base.extraSheet,extraHash:hash(base.extraSheet)}:{}),source,sourceHash:hash(source),rig:'scripts/bake-pleamar-fauna.mjs'},review:{visual:'pending',userAcceptance:'pending'}};
 if(d.minimumDistinctFrames<frames.length*.8)throw Error(id);
 fs.writeFileSync(defs+'/'+id+'.json',JSON.stringify(d,null,2)+'\n');
 console.log(id,frames.length);
}
// Sample premultiplied colours so transparent padding does not create dark outlines.
function sample(src,w,h,x,y,out,i){
 let a=Math.floor(x),b=Math.floor(y);
 if(a<0||b<0||a>=w-1||b>=h-1)return;
 let u=x-a,v=y-b,A=0,R=0,G=0,B=0;
 for(let j=0;j<4;j++){
  const z=4*((b+(j>>1))*w+a+(j&1)),q=(j&1?u:1-u)*(j&2?v:1-v)*src[z+3];
  A+=q;R+=src[z]*q;G+=src[z+1]*q;B+=src[z+2]*q;
 }
 if(A>2){out[i]=Math.round(R/A);out[i+1]=Math.round(G/A);out[i+2]=Math.round(B/A);out[i+3]=Math.round(A)}
}
function cell(sheet,n,bug){
 const s=1254,x0=Math.round(n%4*s/4),y0=Math.round(Math.floor(n/4)*s/4);
 let left=s,top=s,right=0,bottom=0;
 for(let y=y0;y<Math.round((Math.floor(n/4)+1)*s/4);y++)for(let x=x0;x<Math.round((n%4+1)*s/4);x++){
  const i=(y*s+x)*4;
  if(bug)sheet[i+3]*=ramp((239-sheet[i+2])/47);
  if(sheet[i+3]<32)continue;
  left=Math.min(x,left);right=Math.max(x,right);top=Math.min(y,top);bottom=Math.max(y,bottom);
 }
 const w=right-left+5,h=bottom-top+5,buf=Buffer.alloc(w*h*4);
 for(let y=2;y<h-2;y++)sheet.copy(buf,4*(y*w+2),4*((top+y-2)*s+left),4*((top+y-2)*s+right+1));
 return {buf,w,h};
}
if(!colonyOnly&&!process.argv.includes('--heroes')&&!process.argv.includes('--violet'))for(const animal of ['stirge','fume-drake','fire-snake']){
 const bug=animal==='stirge',snake=animal==='fire-snake',base=load('sw-'+animal+'-pleamar-idle');
 const path=art+'/masters/'+animal+'.png',sheet=rgba(path);
 const cells=Array.from({length:16},(_,i)=>cell(sheet,i,bug));
 const H=bug?192:300,W=bug?260:336,ref=bug?142:244;
 base.referenceHeight=ref;base.pivot=[.5,(H-12)/H];
 directional(animal,cells,base,W,H,ref,path);
 if(process.argv.includes('--motion'))continue;
 function frame(n,t,pose){
  const {w,h,buf}=cells[n],out=Buffer.alloc(W*H*4);
  const scale=Math.min((W-26)/w,ref/(bug?221:280), (H-34)/h);
  const airborne=!snake&&n!==15&&n!==12;
  const bottom=H-12-(airborne?(ref-h*scale)*.49:0);
  const beat=sin(t*(bug?5:2)),recoil=pose==='hurt'?sin(t/2):0;
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){
   let u=(x-W/2)/(scale*w),v=1+(y-bottom)/(scale*h);
   if(v<-.18||v>1.17||Math.abs(u)>.66)continue;
   const neck=ramp((.76-v)*2.8),wing=ramp((Math.abs(u)-.12)*3.1)*ramp((.79-v)*3);
   let du=.009*sin(t-.5)*neck+.052*neck*recoil,dv=.019*sin(t)*neck;
   if(n===15){du=0;dv=(1-v)*.013*sin(t)}
   else if(bug){
    if(n===12){du=.021*sin(t)*v;dv=.02*sin(t)*v}
    else{
     dv+=wing*(pose==='feed'?.028:.112)*beat+.036*ramp((v-.63)*3)*cos(t*3+u*5);
     du+=wing*u*.092*cos(5*t);
     if(pose==='feed'){du+=.08*sin(t)*Math.min(u,0);dv+=.035*sin(t)*(v-.54)}
    }
   }else if(snake){
    du+=neck*.044*sin(t+v*3)+.014*cos(4*t+u*7)*ramp((.26-v)*5);
    if(pose==='crawl'){dv+=.057*sin(t+u*6)*ramp((1-v)*5);du+=.022*cos(t+u*6)}
   }else{
    du+=.036*sin(t*2+v*7)*v+.01*sin(t*3+v*12);
    dv+=wing*.07*beat+.026*sin(t*2+u*7)*v;
   }
   sample(buf,w,h,(u+.5+du)*w,(v+dv)*h,out,4*(y*W+x));
  }
  return out;
 }
 function action(pose,keys,loop=false,fps=10){
  bake(base,pose,path,W,H,keys.map((n,i)=>frame(n,(i+.16)*2*PI/keys.length,pose)),loop,fps);
 }
 for(const [j,key] of ['front','near','side','far','rear'].entries())action(key,Array(bug?20:30).fill(j),true);
 action('hurt',[2,11,11,11,7,2],false,12);
 action('death',[11,11,14,14,14,14,15,15,15,15],false,10);
 if(bug){
  action('roost',Array(30).fill(12),true);
  action('launch',[12,13,13,8,8,6,1,1]);
  action('strike',[7,8,8,9,9,10,10,10,10,10,9,8,2,2]);
  action('feed',Array(10).fill(10),true);
  action('release',[10,10,11,8,8,2]);
 }else if(snake){
  action('guard',[1,6,8,8,8,8,8,8,6,1]);
  action('crawl',[12,12,12,13,13,13,13,12],true);
  action('strike',[6,8,8,9,9,10,10,10,9,7,2,2]);
 }else{
  action('land',[8,2,7,13,13,12,12,12]);
  action('launch',[12,12,13,13,8,8,2,2]);
  action('strike',[7,8,8,9,9,9,10,10,10,7,2,2]);
 }
}

if(!process.argv.includes('--motion'))for(const hero of ['mike','mia','maria']){
 const base=load('sw-compass-'+hero+'-guard-se'),p=base.frames[0],src=rgba(p);
 const [w,h]=ffProbe(p);
 for(const pose of (colonyOnly?['toxin']:process.argv.includes('--violet')?['wither']:['drain','choke','scorch','wither'])){
  const frames=[],N=pose==='drain'?13:8;
  for(let j=0;j<N;j++){
   const out=Buffer.alloc(src.length),t=(j+.2)/N;
   const hit=Math.sin(PI*Math.pow(t,.63)),spasm=Math.sin(5*PI*t)*hit;
   for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    let u=x/w-.5,v=y/h;
    const torso=ramp((.81-v)*3.3),head=ramp((.38-v)*7),arm=ramp((Math.abs(u)-.095)*5)*ramp((v-.18)*8)*ramp((.71-v)*7);
    let dx=torso*hit*(hero==='mia'?.031:hero==='maria'?.076:.058),dy=-.031*hit*torso;
    if(pose==='toxin'){
     dx+=.037*hit*torso-.068*head*hit+.012*spasm*arm;
     dy+=.086*arm*hit-.055*torso*hit+.015*spasm*head;
    }else if(pose==='drain'){
     dx+=.024*head*spasm;
     dy+=arm*(u<0?.102:.062)*hit+.018*torso*spasm;
    }else if(pose==='wither'){
     dx+=.046*torso*hit-.058*head*hit+.019*spasm*arm;
     dy+=arm*.075*hit-head*.043*hit+spasm*.014*torso;
    }else if(pose==='choke'){
     dx-=head*.072*hit;
     dy+=arm*.094*hit-head*(.039*hit+.019*spasm);
    }else{
     dx+=head*.032*hit+.017*spasm*torso;
     dy+=arm*.072*hit+.039*torso*hit;
    }
    sample(src,w,h,x+w*dx,y+h*dy,out,4*(y*w+x));
   }
   frames.push(out);
  }
  bake(base,pose,p,w,h,frames);
 }
}
function ffProbe(p){
 return execFileSync('ffprobe',['-v','error','-select_streams','v','-show_entries','stream=width,height','-of','csv=p=0',p],{encoding:'utf8'}).trim().split(',').map(Number);
}

// Five authored bearings plus camera mirrors. Each key is anchored either at
// the wing joint plane or at the coils, independent of atlas cell whitespace.
function directional(animal,cells,base,W,H,ref,original){
 const path=art+'/masters/'+animal+'-motion.png',atlas=rgba(path);
 if(atlas.length!==1254*1254*4)throw Error(path);
 const keys=Array.from({length:16},(_,i)=>cell(atlas,i,false));
 const bug=animal==='stirge',snake=animal==='fire-snake';
 const views=['front','near','side','far','rear'];
 function draw(src,t,mode,j,attack=0){
  const {w,h,buf}=src, out=Buffer.alloc(W*H*4);
  const move=mode==='move', profile=j===2, side=[0,.74,1,.74,0][j];
  let sx=Math.min((W-32)/w,(H-36)/h,ref/(bug?221:270));
  let sy=sx;
  if(snake&&move){
   // Foreshorten the receding part of the uncoiled body on the ground.
   sx=Math.min((W-28)/w,ref/248);
   sy=Math.min(ref*(profile?.57:.70)/h,sx*.91);
  }
  const bob=move&&!snake?cos(t-.55)*ref*(bug?.025:.034):0;
  let cy=snake?H-12-h*sy*.5:H-12-ref*.5+bob;
  const wind=sin(t), lean=attack*side, beating=bug?1:.78;
  const yShift=mode==='flinch'?-ref*.022*attack:0;
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){
   let u=(x-W/2)/(sx*w),v=.5+(y-cy-yShift)/(sy*h);
   if(v<-.18||v>1.17||Math.abs(u)>.66)continue;
   const neck=ramp((.78-v)*2.65);
   let du=0,dv=0;
   if(snake&&move){
    const along=profile?u:(j>=3?1-v:v);
    const wave=sin(t-along*PI*2.15);
    const tail=profile?ramp(.56-u):ramp(j>=3?v:1-v);
    du=(profile?.023:.068)*wave*(.3+tail);
    dv=(profile?.074:.018)*cos(t-along*PI*2)*ramp((1-v)*5)*(.35+tail);
   }else if(snake){
    du=neck*(.012*sin(t+v*4)-.034*lean);
    dv=neck*(.031*cos(t)-attack*.014);
    du+=.013*sin(t*3+u*5)*ramp((.23-v)*5);
   }else{
    const lateral=Math.abs(u+.058*side),wing=ramp((lateral-.105)*3.25)*ramp((.80-v)*3.2);
    const angle=(move?.52:.16)*beating*sin(t-lateral*.68);
    const span=Math.max(0,lateral-.11);
    // Rotate about the shoulder, then add a delayed flex at the tips.
    du=wing*(Math.sign(u)*span*(1/cos(angle)-1)+.016*cos(t+v*4));
    dv=wing*(span*sin(angle)+.035*sin(t-.76)*lateral);
    if(bug){
     dv+=.018*cos(t*2+u*5)*ramp((v-.58)*4);
     if(mode==='drink'){du+=u*.09*wind;dv+=.048*(v-.50)*wind}
    }else{
     du+=.034*v*sin(7*v-t)+.014*sin(t*2+10*v);
     dv+=.018*cos(t+7*u)*v;
    }
    du-=.025*lean*neck;
   }
   if(mode==='flinch'){
    du+=.065*side*neck*attack;
    dv-=neck*attack*.048;
   }
   sample(buf,w,h,(u+.5+du)*w,(v+dv)*h,out,4*(W*y+x));
  }
  return out;
 }
 for(let j=0;j<views.length;j++){
  const name=views[j],col=[0,1,-1,2,3][j],profile=j===2;
  const old=profile?(snake?[12,13]:bug?[9,7]:[8,2]).map(i=>cells[i]):null;
  const [up,down]=profile?old:[keys[col],keys[col+4]];
  const steps=bug?8:snake?14:12;
  const cycle=Array.from({length:steps},(_,i)=>{
   const t=i*PI*2/steps;
   let key=cos(t)>=0?up:down;
   if(profile && (bug || snake))key=up;
   else if(!snake&&Math.abs(cos(t))<.2)key=cells[j];
   return draw(key,t,'move',j);
  });
  const rig={...base,sourceDirection:['s','se','e','ne','n'][j],extraSheet:original};
  bake(rig,'move'+name,profile?original:path,W,H,cycle,true,bug?16:snake?12:14);
  if(profile)continue; // Retain original lateral attacks, recoil and feeding.
  // Straight away from the viewer, the head and breath are occluded by the wings.
  const backSmoke=j===4 && !bug && !snake;
  const strike=backSmoke?up:keys[col+8],contact=backSmoke?down:keys[col+12];
  const frames=Array.from({length:12},(_,i)=>{
   const phase=i/12,force=Math.sin(phase*PI)**2;
   let src=cells[j];
   if(i>=2&&i<=9)src=bug?(i<4?up:strike):i<5||i===9?strike:contact;
   return draw(src,phase*2*PI,'rush',j,force);
  });
  bake(rig,'rush'+name,path,W,H,frames);
  if(bug)bake(rig,'drink'+name,path,W,H,Array.from({length:10},(_,i)=>draw(contact,2*PI*i/10,'drink',j)),true);
  bake(rig,'flinch'+name,original,W,H,Array.from({length:6},(_,i)=>draw(cells[j],i*PI/3,'flinch',j,sin((i+.12)*PI/6))),false,12);
 }
}

// The mushroom remains rooted during its reach. A separate world-space
// tendril continues the leading arm to the actual target, in any camera view.
function violet(){
 const file=art+'/masters/violet-fungus.png',atlas=rgba(file);
 if(atlas.length!==1254*1254*4)throw Error(file);
 // Remove the diffuse matte outside the hand-painted contour.
 for(let i=3;i<atlas.length;i+=4)atlas[i]=Math.round(255*ramp((atlas[i]-207)/31));
 const keys=Array.from({length:16},(_,i)=>cell(atlas,i,false));
 const base=load('sw-violet-fungus-pleamar-idle');
 const W=304,H=300,ref=244;
 base.referenceHeight=ref;base.pivot=[.5,(H-12)/H];
 function frame(n,t,mode,dir,phase){
  const {w,h,buf}=keys[n],out=Buffer.alloc(W*H*4);
  const sx=Math.min((W-24)/w,ref/263),sy=Math.min(sx,(H-32)/h);
  const swing=sin(t),side=[0,.6,1,.6,0][dir],step=mode==='move';
  const recoil=mode==='flinch'?sin(phase*PI):0;
  const thrust=mode==='rush'?sin(phase*PI)**2:0;
  const collapse=mode==='death'?phase:0;
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){
   const u=(x-W/2)/(sx*w),v=1+(y-H+12)/(sy*h);
   if(v<-.18||v>1.16||Math.abs(u)>.66)continue;
   const cap=ramp((.69-v)*3.1),root=ramp((v-.62)*4),sideArm=ramp((Math.abs(u)-.095)*5.5)*ramp((v-.32)*9)*ramp((.8-v)*10);
   const freeArm=(u<0?-1:1)*(1+ramp((v-.49)/.14));
   const delay=freeArm*1.36+(v-.41)*2.1;
   let du=.011*cap*sin(t-.4)+.036*sideArm*sin(t+delay);
   let dv=.024*cap*swing+.049*sideArm*cos(t+delay);
   // Weight shift and opposing toe lift, with the planted root staying put.
   if(step){
    du+=.036*cap*swing+root*.036*cos(t+Math.tanh(u*10)*1.57);
    dv+=.033*cap*cos(t*2)+root*.055*Math.max(0,swing*Math.tanh(u*10));
   }
   if(recoil||thrust){
    du+=cap*side*(.073*recoil-.063*thrust);
    dv+=cap*(-.091*recoil+.025*thrust)+sideArm*.076*recoil;
   }
   if(mode==='death'){
    dv-=Math.min(.52,collapse*.86)*(1-v);
    du+=.06*cap*collapse;
    if(n===15){dv=-.11*collapse*(1-v);du=.012*cap*swing}
   }
   const i=4*(W*y+x);
   sample(buf,w,h,(u+.5+du)*w,(v+dv)*h,out,i);
   if(collapse>0&&out[i+3])for(let q=0;q<3;q++)out[i+q]*=1-.37*collapse;
  }
  return out;
 }
 const views=['front','near','side','far','rear'];
 for(let j=0;j<5;j++){
  const [idle,move,attack]=j===4?[12,13,14]:[j,j+4,j+8];
  base.sourceDirection=['s','se','e','ne','n'][j];
  for(const [mode,count,fps,loop] of [['',32,10,true],['move',16,10,true],['rush',12,10,false],['flinch',6,12,false]]){
   const frames=Array.from({length:count},(_,i)=>{
    const phase=i/count;
    let key=idle;
    if(mode==='move'&&i>=3&&i<=12)key=move;
    if(mode==='rush'&&i>=2&&i<=9)key=attack;
    return frame(key,phase*2*PI,mode,j,phase);
   });
   bake(base,mode+views[j],file,W,H,frames,loop,fps);
  }
 }
 base.sourceDirection='se';
 bake(base,'death',file,W,H,Array.from({length:10},(_,i)=>frame(i<5?1:15,i*.6,'death',1,i/9)));
}
if(!colonyOnly&&!process.argv.includes('--motion')&&!process.argv.includes('--heroes'))violet();


// Directional key poses. Isolate the principal silhouette before sampling near cell boundaries.
function colonySheet(name,cols=5){
 const path=art+'/masters/'+name+(name==='spread'?'.webp':'.png'), pixels=rgba(path),[w,h]=ffProbe(path);
 const rows=name==="flee"?[0,.201,.417,.602,.8,1]:name==="sovereign"?[0,.201,.415,.606,.8,1]:name==="protect"?[0,.201,.404,.606,.802,1]:name==='tend'?[0,.37,.657,1]:['spread','ruby','emission'].includes(name)?[0,1/3,2/3,1]:name==='union'?[0,.328,.665,1]:name==='extra-sinensa'?[0,.279,.513,.796,1]:[0,.25,.5,.75,1];
 return (row,col)=>{
  const boundary=k=>name==='tend'?[0,480,822,1160,1510,2000][k]:Math.round(k*w/cols);
  const X=boundary(col),Y=Math.round(rows[row]*h);
  const W=boundary(col+1)-X,H=Math.round(rows[row+1]*h)-Y;
  const a=Buffer.alloc(W*H*4),seen=new Uint8Array(W*H);
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){
   const j=4*((Y+y)*w+X+x),i=4*(y*W+x);
   a[i]=pixels[j];a[i+1]=pixels[j+1];a[i+2]=pixels[j+2];
   a[i+3]=255*(name==='extra-myconid-adult'?ramp((239-a[i+2])/58):ramp((pixels[j+3]-100)/136));
  }
  let best=[];
  for(let i=0;i<W*H;i++){
   if(seen[i]||!a[4*i+3])continue;
   const q=[i];seen[i]=1;
   for(let j=0;j<q.length;j++){
    const u=q[j];
    for(const v of [u-1,u+1,u-W,u+W])if(!seen[v]&&a[v*4+3]&&Math.abs(v%W-u%W)<2){seen[v]=1;q.push(v)}
   }
   if(q.length>best.length)best=q;
  }
  if(best.length<2000)throw Error(path+row+col);
  let l=W,r=0,t=H,b=0;
  seen.fill(0);
  for(const u of best){
   seen[u]=1;
   const x=u%W,y=Math.floor(u/W);
   l=Math.min(l,x);r=Math.max(r,x);t=Math.min(t,y);b=Math.max(b,y);
  }
  for(let i=0;i<seen.length;i++)if(!seen[i])a[i*4+3]=0;
  return {a,W,H,c:(l+r)/2,b,width:r-l+1,height:b-t+1,path};
 };
}
function colony(animal){
 const king=animal==='sinensa',small=animal==='myconid-sprout';
 const base=load('sw-'+animal+'-pleamar-'+(king?'recovered':'idle'));
 const spread=small&&colonySheet('spread');
 const special=(small||king)&&colonySheet(king?'sovereign':'flee');
 const protect=!king&&!small&&colonySheet('protect');
 const emission=!king&&!small&&colonySheet('emission');
 const ruby=!king&&!small&&colonySheet('ruby');
 const tend=!king&&!small&&colonySheet('tend');
 const union=!king&&!small&&colonySheet('union');
 const primary=colonySheet(animal),extra=colonySheet('extra-'+animal),reverse=king&&colonySheet('extra-reverse',3);
 const H=king?320:small?192:256,W=H+32,ref=Math.round(H*.86);
 base.referenceHeight=ref;base.pivot=[.5,(H-8)/H];
 for(const [i,dir] of ['front','near','side','far','rear','sw','w','nw'].entries()){
  if(i>=5&&!king)break;
  const left=i>=5,c=left?i-5:i,side=[0,.73,1,.73,0,-.73,-1,-.73][i];
  const [stand,step,back,fist]=[0,1,2,3].map(r=>(left?reverse:primary)(r,c));
  const [hurt,rest,work,dead]=[0,1,2,3].map(r=>extra(r,left?c+1:c));
  base.sourceDirection=['s','se','e','ne','n','sw','w','nw'][i];
  function cycle(prefix,n,loop,keys,draw){
   if(process.argv.includes('--last')&&!['alarm','escape','listen','welcome','visions'].includes(prefix))return;
   if(process.argv.includes('--protect')&&prefix!=='protect')return;
   if(process.argv.includes('--emission')&&!['rapport','pacify'].includes(prefix))return;
   if(process.argv.includes('--ruby')&&prefix!=='ruby')return;
   if(process.argv.includes('--tend')&&prefix!=='tend')return;
   if(process.argv.includes('--spread')&&prefix!=='spread')return;
   if(process.argv.includes('--union')&&!prefix.startsWith('dream'))return;
   if(process.argv.includes('--reactions')&&!['flinch','trance'].includes(prefix))return;
   const frames=[];
   for(let j=0;j<n;j++){
    const out=Buffer.alloc(W*H*4),p=j/n,t=p*2*PI;
    const {key=stand,size=1,lean=0,dip=0,swing=0,lift=0,mirror=false,breath=0}=draw(j,p,t);
    const scale=Math.min(ref*size/key.height,(W-12)/key.width);
    for(let y=0;y<H;y++){
     const v=(H-8-y)/ref,torso=ramp(v*1.65),head=ramp((v-.59)*4);
     for(let x=0;x<W;x++){
      const u=(x-W/2)/ref,arm=ramp((Math.abs(u)-.09)*6)*ramp((v-.18)*8)*(1-head);
      const dx=lean*torso+arm*swing+head*breath*.33;
      const dy=dip*torso+breath*head+arm*swing*Math.sign(u)*.6+lift*ramp((.36-v)*5)*ramp(.5+Math.sign(lift)*u*9)*Math.sign(lift);
      sample(key.a,key.W,key.H,key.c+(mirror?-1:1)*(u-dx)*ref/scale,key.b-(v-dy)*ref/scale,out,4*(y*W+x));
     }
    }
    // Stationary meld. Only the reflected light under the cap changes.
    if(prefix==='trance'||prefix.startsWith('dream'))for(let z=4*W*Math.floor(H*.24);z<4*W*Math.floor(H*.4);z+=4){
     if(out[z+3])out[z+2]=Math.min(255,out[z+2]+Math.round((6+6*sin(t+.28))*sin(PI*(z/(4*W*H)-.24)/.16)**2));
    }
    frames.push(out);
   }
   base.extraSheet=keys.find(k=>k.path!==keys[0].path)?.path;
   bake(base,prefix+dir,keys[0].path,W,H,frames,loop);
  }
  cycle('',king?40:small?20:30,true,[stand],(j,p,t)=>({breath:.014*sin(t),swing:.014*sin(t+.7),lean:.009*cos(t)}));
  cycle('move',10,true,[step],(j,p,t)=>({key:j%5===0?stand:j<5?step:back,mirror:!king&&!side&&j>5,lift:.065*sin(t),dip:-.036*cos(2*t),lean:.028*sin(t+.22),swing:-.034*sin(t)}));
  cycle('rush',12,false,[stand],(j,p,t)=>({key:j<2||j>=10?stand:j<4||j>=8?step:fist,lean:side*[-.01,-.04,-.07,-.04,.02,.055,.048,.03,.01,0,-.01,0][j],dip:-.06*sin(PI*p)**2,breath:.01*sin(t),swing:.024*cos(t)}));
  cycle('flinch',6,false,[hurt,stand],(j,p,t)=>({key:j===5?stand:hurt,lean:-side*.05*sin(PI*p)+.005*sin(t),dip:-.07*sin(PI*p),swing:.035*cos(t),mirror:left&&j!==5}));
  cycle('fallen',10,false,[hurt],(j,p,t)=>({key:j<4?hurt:dead,size:j<4?1-j*.12:(king?.50:.42),dip:j<4?0:.025*sin(t*2)*(1-p),lean:.035*sin(t+.18),mirror:left}));
  if(left)continue;
  if(king){
   const kingKeys=[0,1,2,3,4].map(row=>special(row,c));
   for(const [name,poses] of [['listen',[4,0,0,4]],['welcome',[0,1,1,4]],['visions',[2,3,3,4]]]){
    cycle(name,16,false,kingKeys,(j,p,t)=>({
     key:kingKeys[poses[Math.floor(j/4)]],size:name==='visions'&&j<4?.85:1,
     lean:-side*.021*cos(t+.13),swing:.014*sin(t+.14),dip:.014*sin(t+.33)
    }));
   }
   cycle('sick',50,true,[rest],(j,p,t)=>({key:rest,size:.76,breath:.007*sin(t),dip:.006*sin(t),lean:.003*cos(t)}));
   cycle('rise',16,false,[rest,stand],(j,p,t)=>({key:j<5?rest:j<12?work:stand,size:j<5?.76:j<12?.84+.016*(j-5):1,lean:.03*sin(t),dip:-.024*sin(t),swing:.012*sin(t)}));
  }else if(small){
   const flight=[0,1,2,3,4].map(row=>special(row,c));
   cycle('alarm',8,false,flight,(j,p,t)=>({key:flight[j<2?0:j<5?1:2],size:j>=5?.91:1,lean:.024*side*sin(t+.25),dip:.019*cos(t+.18)}));
   cycle('escape',8,true,flight,(j,p,t)=>({key:flight[j%4===0?2:j<4?3:4],size:j%4===0?.91:1,lift:.065*sin(t),dip:-.029*cos(2*t+.3),lean:.018*sin(t+.19)}));
   const sow=[0,1,2].map(row=>spread(row,c));
   cycle('spread',24,true,sow,(j,p,t)=>{
    const phase=j<6||j>=21?0:j<11||j>=18?1:2;
    return {key:sow[phase],size:[1,.93,1][phase],lean:.022*side*sin(t),breath:.012*sin(t+.2),swing:.023*cos(t+.33),dip:-.018*sin(t+.12)};
   });
   cycle('carry',20,true,[rest],(j,p,t)=>({key:rest,lean:.018*sin(t),breath:.02*cos(t),swing:.01*sin(t)}));
   cycle('gather',18,false,[work],(j,p,t)=>({key:work,size:.78,lean:.045*sin(t),dip:-.09*sin(PI*p),swing:.035*sin(t)}));
  }else{
   const shield=[0,1,2,3,4].map(row=>protect(row,c));
   cycle('protect',20,false,shield,(j,p,t)=>{
    const phase=j<3?0:j<6?1:j<9?2:j<17?3:4;
    return {key:shield[phase],size:[1,.94,.98,.98,1][phase],lean:-side*.021*cos(t+.13),swing:.014*sin(t+.14),dip:.014*sin(t+.33)};
   });
   const signals=[0,1,2].map(row=>emission(row,c));
   for(const [name,index] of [['rapport',1],['pacify',2]]){
    cycle(name,12,false,signals,(j,p,t)=>({
     key:signals[j<4||j>9?0:index],lean:(index===2?side*.034:.01)*sin(t+.3),
     dip:-.023*cos(t+.13),swing:.022*sin(t+.22),breath:.012*sin(t+.19)
    }));
   }
   const heal=[0,1,2].map(row=>ruby(row,c));
   cycle('ruby',36,true,heal,(j,p,t)=>{
    const phase=j<11||j>=33?0:j<23?1:2;
    return {key:heal[phase],size:phase===2?.965:1,lean:-.028*side*sin(t+.18),breath:.012*sin(t+.33),swing:.016*cos(t+.28),dip:.012*cos(t+.41)};
   });
   const crop=[0,1,2].map(row=>tend(row,c));
   cycle('tend',30,true,crop,(j,p,t)=>{
    const phase=j<5||j>=26?0:j<10||j>=21?1:2;
    return {key:crop[phase],size:[1,.875,.86][phase],lean:.024*side*sin(t+.18),breath:.009*sin(t+.4),swing:.021*cos(t*2+.32),dip:-.029*sin(t+.08)**2};
   });
   for(const [row,prefix] of ['dreamfold','dreambow','dreamopen'].entries()){
    const key=union(row,c);
    cycle(prefix,6,true,[key],()=>({key}));
   }
   cycle('trance',6,true,[rest],()=>({key:rest}));
   cycle('nurse',30,true,[work],(j,p,t)=>({key:work,lean:side*.032*sin(t),dip:-.024*sin(t),swing:.02*cos(t),breath:.012*sin(t)}));
  }
 }
}
if(colonyOnly)for(const id of ['myconid-adult','myconid-sprout','sinensa'])colony(id);
