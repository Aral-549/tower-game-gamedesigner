"""samples/warm_shot_v1: the opening's city view with the lamps of the near streets on. Runs when the card is free."""
import subprocess
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
R=Path.home()/"Downloads/tower-game-gamedesigner"; A=Path.home()/".cache/tower-art"; O=R/"samples/warm_shot_v1"; O.mkdir(exist_ok=True)
base=Image.open(R/"prototype/snowy_anime_godot/living/shots/city.jpg").convert("RGB").resize((1344,756),Image.LANCZOS)
im=Image.new("RGB",(1344,768)); im.paste(base,(0,6)); im.paste(base.crop((0,0,1344,6)),(0,0)); im.paste(base.crop((0,750,1344,756)),(0,762))
c=np.asarray(im).astype(float)/255; h,w,_=c.shape; y=np.arange(h)[:,None]/h
l=c@[.3,.59,.11]; near=np.clip((y-.60)/.10,0,1)
gap=np.clip((.16-l)/.10,0,1)*near                       # dark walls and gaps between houses
glow=nd.gaussian_filter(gap,7)*np.clip((.34-l)/.2,0,1)*near
rng=np.random.default_rng(5); win=np.zeros((h,w))
for _ in range(900):
    x,yy=rng.integers(4,w-6),rng.integers(int(.60*h),h-8); k=1+3*(yy/h-.6)
    if l[yy-3:yy+5,x-2:x+4].max()<.17: win[yy:yy+int(4*k)+1,x:x+int(2.4*k)+1]=1
s=c*(1+.35*near[...,None])+glow[...,None]*np.array([.62,.27,.06])*.42+nd.gaussian_filter(win,4)[...,None]*np.array([.9,.45,.12])*.8
s=s*(1-win[...,None])+win[...,None]*np.array([1,.72,.28])
Image.fromarray((s.clip(0,1)*255).astype("uint8")).save(O/"start.png")
import sys
if len(sys.argv)>1:
    for seed,st in ((61,.38),(62,.46),(63,.54)):
        out=O/f"warm_{seed}.png"
        r=subprocess.run([str(A/"sd/sd-cli"),"-m",str(A/"models/ds.gguf"),"--vae",str(A/"models/vae.safetensors"),"-i",str(O/"start.png"),"--strength",str(st),
         "-p","view over snowy rooftops of a dark frozen city at night, the near streets glow with warm amber light between the houses, hundreds of lit yellow windows, smoke from chimneys, gigantic black tower with a cyan slit of light, purple storm clouds, black eclipse, hand drawn 2d anime background art, dip pen ink outlines, flat opaque gouache paint, cross hatching, deep navy shadows, detailed, masterpiece",
         "-n","photo, 3d render, cgi, realistic, plastic, blurry, text, letters, watermark, signature, frame, border, pixel art","-W","1344","-H","768","--steps","14","--cfg-scale","2.2","--sampling-method","dpm++2m","--scheduler","karras","-s",str(seed),"--vae-tiling","--clip-on-cpu","--diffusion-fa","-o",str(out)],
         capture_output=True,text=True,env={"LD_LIBRARY_PATH":str(A/"sd"),"PATH":"/usr/bin","HOME":str(Path.home()),"GGML_VK_VISIBLE_DEVICES":"1"})
        print(seed,out.exists(),"" if out.exists() else r.stderr[-300:],flush=True)
