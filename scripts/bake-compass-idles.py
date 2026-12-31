from pathlib import Path
import cv2 as cv, numpy as np, json, hashlib, sys
cv.setNumThreads(3)
lib=Path("prototypes/godot-shared/characters")
defs=lib/"definitions/animations"
def read(path): return json.loads(path.read_text(encoding="utf-8-sig"))
def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def save(d,frames,scope):
    folder=lib/"sources"/scope/d["id"]
    folder.mkdir(exist_ok=True,parents=True)
    paths=[]
    hashes=set()
    for i,frame in enumerate(frames):
        path=folder/f"{i+1:02}.webp"
        assert cv.imwrite(str(path),frame,[cv.IMWRITE_WEBP_QUALITY,101])
        paths.append(path.as_posix())
        hashes.add(sha(path))
    assert len(hashes)==len(paths),(d["id"],len(hashes))
    d.update(frames=paths,minimumDistinctFrames=len(paths),fps=10,loop=True,review=dict(visual="pending",userAcceptance="pending"))
    (defs/(d["id"]+".json")).write_text(json.dumps(d,indent=2,ensure_ascii=False)+"\n",encoding="utf8")
    print(d["id"],len(paths),flush=True)

def grid(img):
    h,w=img.shape[:2]
    return np.dstack(np.meshgrid(np.arange(w,dtype=np.float32),np.arange(h,dtype=np.float32)))
def premul(im):
    x=im.astype(np.float32)
    x[:,:,:3]*=x[:,:,3:]/255
    return x
def straight(x):
    x[:,:,:3]*=255/np.maximum(x[:,:,3:],1)
    return np.rint(x).clip(0,255).astype(np.uint8)
def warp(img,xy):
    return cv.remap(img,xy,None,cv.INTER_LINEAR,borderMode=cv.BORDER_CONSTANT)
def tween(paths,n):
    imgs=[premul(cv.imread(p,cv.IMREAD_UNCHANGED)) for p in paths]
    xy=grid(imgs[0])
    dis=cv.DISOpticalFlow_create(cv.DISOPTICAL_FLOW_PRESET_MEDIUM)
    dis.setFinestScale(0)
    def grey(x):return (x[:,:,:3].mean(axis=2)*.72+x[:,:,3]*.28).astype(np.uint8)
    for i in range(n):
        pos=i*len(imgs)/n
        k=int(pos)
        a,b=imgs[k],imgs[(k+1)%len(imgs)]
        t=pos-k
        if not i or int((i-1)*len(imgs)/n)!=k:
            l,r=grey(a),grey(b)
            f=dis.calc(l,r,None)
            g=dis.calc(r,l,None)
        if not t:
            yield straight(a.copy())
            continue
        def back(flow,v):
            at=xy-flow*v
            return xy-warp(flow,at)*v
        u,v=back(f,t),back(g,1-t)
        left,right=warp(a,u),warp(b,v)
        # Prefer the nearest pose around occlusion edges.
        diff=np.abs(left[:,:,3:]-right[:,:,3:])/255
        weight=t+(t*t*(3-2*t)-t)*diff
        yield straight(left*(1-weight)+right*weight)

def octopus():
    for prefix in ["","scar"]:
        for pose in "wide body quarter flank profile aft back quarterfar flankfar profilefar aftfar".split():
            if not prefix and pose.endswith("far"):continue
            base="sw-spore-octopus-pleamar-"
            d=read(defs/(base+prefix+pose+".json"))
            paths=d["frames"]
            key="flow"+prefix+pose
            d.update(production=dict(base=d["id"],baseHashes=list(map(sha,paths)),method="Bidirectional DIS, cyclic premultiplied RGBA"),id=base+key,action="pleamar_"+key)
            save(d,tween(paths,40 if pose=="wide" else 33),"pleamar-current")
if __name__=="__main__" and sys.argv[1]=="octopus":octopus()

# Character coordinates follow the height-normalised joints in bake-idle-hd.gd.
# Inputs are the registered directional poses exported from the native player.
def heroes(folder):
    for hero,count in [("mia",34),("mike",36),("maria",32)]:
        for index,direction in enumerate("s se e ne n nw w sw".split()):
            src=folder/f"{hero}-idle-{direction}.png"
            img=cv.imread(str(src),cv.IMREAD_UNCHANGED)
            h,w=img.shape[:2]
            reference=h
            pivot=1.
            base=None
            if hero=="maria" or direction=="se":
                base="sw-retreat-maria-idle-"+direction if hero=="maria" else "sw-"+hero+"-idle8"
                origin=read(defs/(base+".json"))
                reference=h*origin["referenceHeight"]/cv.imread(origin["frames"][0] if isinstance(origin["frames"][0],str) else origin["frames"][0]["file"],cv.IMREAD_UNCHANGED).shape[0]
                pivot=origin["pivot"][1]
            # Pad overhead for inhalation. Keep the floor at exactly its source Y.
            pad=int(np.ceil(h*.04))
            img=cv.copyMakeBorder(img,pad,0,pad,pad,cv.BORDER_CONSTANT)
            pivot=(pivot*h+pad)/(h+pad)
            if h>300:
                scale=300/h
                img=cv.resize(img,(2*round(img.shape[1]*scale/2),round(img.shape[0]*scale)),interpolation=cv.INTER_AREA)
                reference*=img.shape[0]/(h+pad)
            xy=grid(img)
            height,width=img.shape[:2]
            y=(xy[:,:,1]/height-.04)*1.04
            x=(xy[:,:,0]-width*.5)/height
            def smooth(a,b,z):
                q=np.clip((z-a)/(b-a),0,1)
                return q*q*(3-2*q)
            facing=np.sin(index*np.pi/4)
            torso=1-smooth(.53,.84,y)
            head=1-smooth(.20,.36,y)
            limb=smooth(.08 if hero!="mia" else .13,.19 if hero!="mia" else .28,abs(x))*smooth(.24,.38,y)*(1-smooth(.59,.77,y))
            chest=torso*(1-head)
            cloth=smooth(.48,.69,y)*(1-smooth(.74,.87,y))*smooth(.04,.14,abs(x))
            rgba=premul(img)
            for guard in [False,True]:
                state="combat_idle" if guard else "idle"
                length=30 if guard else count
                def cycle():
                    for j in range(length):
                        t=j*np.pi*2/length
                        breath=.5-.5*np.cos(t+.18*np.sin(t))
                        sway=np.sin(t-.48)
                        lift={"mia":.012,"mike":.016,"maria":.014}[hero]
                        dx=torso*(.003*sway+.002*facing*breath)
                        dy=torso*(lift*breath-.002*np.sin(2*t))
                        dx+=chest*x*.018*breath
                        dy+=head*(.002*np.sin(t-.7)+.014*x*facing*sway)
                        dy+=limb*(.006*np.sin(t-.8)+.004*np.sign(x)*sway)
                        dx+=limb*(.004*np.sign(x)*breath)
                        if hero=="mike":dx+=cloth*.007*np.sin(t-1.1+y*4)
                        if hero=="mia":dy+=limb*.005*np.cos(t-.4)*np.cos(index*np.pi/4)*np.sign(x)
                        if hero=="maria":dx+=head*.003*np.sin(t+.72)
                        if guard:
                            dx+=torso*facing*(.012+.004*sway)
                            dy+=limb*(.031+.006*sway)-torso*.012
                        yield straight(warp(rgba,xy+np.dstack((-dx,dy)).astype(np.float32)*height))
                d=read(defs/f"sw-hd-{hero}-rest.json")
                del d["directionAliases"]
                d.update(id=f"sw-compass-{hero}-{'guard' if guard else 'rest'}-{direction}",action=state,direction=direction,referenceHeight=reference,pivot=[.5,pivot],production=dict(method="Directional joint bake with fixed soles",profile=hero,direction=direction,base=base or f"assets/tokens/{'cleric' if hero=='mia' else 'wizard'}-rest-v1.png",sourceHash=sha(src),rig="scripts/bake-compass-idles.py"))
                save(d,cycle(),"idle-compass")
if __name__=="__main__" and sys.argv[1]=="heroes":heroes(Path(sys.argv[2]))

