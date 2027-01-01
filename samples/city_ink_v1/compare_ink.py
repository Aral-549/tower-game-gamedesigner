import numpy as np, sys
from pathlib import Path
from PIL import Image
from scipy import ndimage as nd
L=Path.home()/"Downloads/tower-game-gamedesigner/prototype/snowy_anime_godot/living"
S=Path(sys.argv[1]); PPM=69.8
cells=sorted(f.stem for f in (L/"paint_ink/cells").glob("*.jpg"))
cs=[tuple(map(int,c.split("_")[1:])) for c in cells]; c0=min(c for c,_ in cs); r0=min(r for _,r in cs)
nc=max(c for c,_ in cs)-c0+1; nr=max(r for _,r in cs)-r0+1
T=300; sh={k:Image.new("RGB",(nc*T,nr*T)) for k in("paint_rust","paint_ink")}
def edge(g): return nd.gaussian_filter(np.hypot(nd.sobel(g,0),nd.sobel(g,1)),2)
off=[];seam=[];arr={}
for (c,r),n in zip(cs,cells):
    im={}
    for k in sh:
        i=Image.open(L/k/"cells"/(n+".jpg")).convert("RGB")
        if k=="paint_ink": size=i.size
        i=i.resize((2048,2048),Image.LANCZOS); im[k]=i
        sh[k].paste(i.resize((T,T),Image.LANCZOS),((c-c0)*T,(r-r0)*T))
    a,b=[np.asarray(im[k].convert("L")).astype(float) for k in("paint_rust","paint_ink")]
    arr[c,r]=np.asarray(im["paint_ink"]).astype(float)
    for y in range(0,2048,512):
        for x in range(0,2048,512):
            p,q=a[y:y+512,x:x+512],b[y:y+512,x:x+512]
            if p.std()<12: continue
            p,q=edge(p),edge(q); p=p-p.mean(); q=q-q.mean()
            w=np.hanning(512)[:,None]*np.hanning(512)
            F=np.fft.fft2(p*w)*np.conj(np.fft.fft2(q*w)); cc=np.fft.ifft2(F).real
            d=np.array(np.unravel_index(cc.argmax(),cc.shape)); d[d>256]-=512
            off.append((np.hypot(*d)/PPM,(p*q).mean()/p.std()/q.std(),n,x,y))
# cell borders: step across border against normal steps beside it
for (c,r),A in arr.items():
    for o,ax in(((c+1,r),1),((c,r+1),0)):
        if o in arr:
            B=arr[o]; u=A if ax else A.transpose(1,0,2); v=B if ax else B.transpose(1,0,2)
            st=np.abs(u[:,-1]-v[:,0]).mean(); nb=np.abs(u[:,-2]-u[:,-1]).mean()/2+np.abs(v[:,0]-v[:,1]).mean()/2
            seam.append((st/max(nb,.5),st,(c,r),o))
print("cells",len(cells),"last size",size,"blocks",len(off))
o=np.array([v[0] for v in off]); print("edge shift m: median %.3f p95 %.3f max %.3f, over 0.3: %d"%(np.median(o),np.quantile(o,.95),o.max(),(o>.3).sum()))
print("worst",sorted(off,reverse=True)[:8]); print("lowest likeness",sorted(off,key=lambda v:v[1])[:6])
print("cell border ratio worst",sorted(seam,reverse=True,key=lambda v:v[0])[:4])
for k in sh: sh[k].save(S/(k+".jpg"),quality=88); print(sh[k].size)
