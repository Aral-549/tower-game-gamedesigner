"""Draws every rig part to parts/*.png (2x size) and writes parts/parts.json with each joint offset."""
import json, subprocess, sys, io
from pathlib import Path
from PIL import Image, ImageFilter
import numpy as np, re
sys.path.insert(0, str(Path(__file__).parent))
from boy import *
OUT = Path(__file__).parent.parent / 'parts'
R = 290
W='#e9eff3'; WS='#a9bac7'; WL='#ffffff'; DK='#232b3a'; DKS='#141a26'; EYE=NEO; RED='#ff2f4a'

def p_head(mood):
    s=P('M-16,10 L-12,-20 L14,-20 L16,10 Z',DK)
    s+=P('M-50,-22 Q-58,-92 0,-98 Q58,-92 54,-22 Q0,-4 -50,-22 Z',W,'M-70,-110 L-18,-110 Q-34,-50 -10,0 L-70,0 Z',WS,'M10,-94 Q44,-88 48,-54 L40,-58 Q34,-80 8,-86 Z',WL,w=5)
    s+=P('M2,-74 Q46,-78 52,-48 Q54,-28 48,-26 Q20,-20 4,-26 Q-6,-50 2,-74 Z',DKS,w=4)
    if mood=='happy': s+=L('M14,-48 Q19,-58 25,-48 M36,-48 Q41,-58 46,-48',4.5,EYE)+L('M22,-36 Q30,-31 38,-36',3,EYE)
    elif mood=='angry': s+=L('M12,-60 L27,-50 M48,-60 L36,-50',5,RED)+L('M18,-36 L42,-36',3,RED)
    else: s+=L('M13,-57 L25,-45 M25,-57 L13,-45 M36,-57 L47,-45 M47,-57 L36,-45',4,'#6d7f90')
    return s+L('M-24,-90 L-32,-118',4)+C(-33,-122,7,RED if mood=='angry' else EYE,3)+C(-26,-46,13,WS)+C(-26,-46,5,DK,2)
def p_torso(panel):
    s=P('M-62,8 Q-92,-60 -78,-140 Q-60,-194 0,-196 Q64,-192 78,-138 Q92,-60 60,8 Z',W,'M-120,-210 L-34,-210 Q-60,-90 -16,20 L-120,20 Z',WS,'M50,-186 Q84,-140 74,-40 L64,-44 Q70,-130 38,-180 Z',WL,w=5)
    s+=P('M-4,-128 L62,-128 Q70,-86 60,-44 L0,-44 Q-10,-86 -4,-128 Z','#c9d6de',w=3)+L('M4,-100 L62,-100 M2,-72 L64,-72',2.5)+P('M24,-120 h16 v8 h8 v14 h-8 v8 h-16 v-8 h-8 v-14 h8 Z',NEO,w=2.5)
    if panel: s+=P('M-84,-132 L-56,-136 L-52,-52 L-82,-48 Z',DKS,w=4)+C(-68,-92,16,HOT,4)+C(-68,-92,8,HOTL,0)
    else: s+=P('M-86,-134 L-54,-138 L-50,-50 L-84,-46 Z',WS,w=4)+L('M-78,-98 L-58,-100 M-78,-88 L-58,-90 M-78,-78 L-58,-80',3.5,HOT)
    return s+P('M-60,-10 Q0,6 60,-10 L58,12 L-60,12 Z',DK,w=4)
def p_up(): return P('M-15,0 L15,0 L13,92 L-13,92 Z',DK,'M-30,-10 L-3,-10 L-3,100 L-30,100 Z',DKS)+L('M7,18 L6,84',3,'#5c6b80')+P('M-34,20 Q-40,-28 0,-34 Q40,-28 34,20 Q0,32 -34,20 Z',W,'M-60,-50 L-10,-50 Q-18,0 0,40 L-60,40 Z',WS)
def p_fo(): return (P('M-30,8 Q0,-10 30,8 Q50,60 44,112 L-44,112 Q-50,60 -30,8 Z',W,'M-60,-10 L-12,-10 Q-24,60 -14,130 L-60,130 Z',WS,'M30,20 Q42,60 38,104 L30,104 Q34,60 22,22 Z',WL,w=5)
    +P('M-48,106 Q0,98 48,106 Q54,150 36,166 L-36,166 Q-54,150 -48,106 Z',DK,'M-70,90 L-14,90 L-18,180 L-70,180 Z',DKS,w=5)+L('M-14,126 L-14,164 M10,126 L10,164',3.5)+C(0,0,20,WS,4)+C(0,0,8,DK,2)+L('M-22,84 L26,84',4,NEO))
def p_th(): return P('M-20,-10 L20,-10 L17,88 L-17,88 Z',DK,'M-40,-20 L-4,-20 L-4,100 L-40,100 Z',DKS)+P('M-30,-14 Q0,-26 30,-14 L26,46 Q0,54 -26,46 Z',W,'M-50,-30 L-8,-30 L-8,60 L-50,60 Z',WS)
def p_sh(): return P('M-26,-10 Q0,-22 26,-10 Q34,40 28,78 L-28,78 Q-34,40 -26,-10 Z',W,'M-50,-30 L-8,-30 L-8,90 L-50,90 Z',WS,w=5)+L('M-29,56 L29,56',4,NEO)
def p_ft(): return P('M-34,-14 L28,-14 Q56,2 60,31 L-38,31 Z',DK,'M-60,8 L20,8 L70,24 L70,50 L-60,50 Z',DKS,w=5)
def mentor():
    """Seen from behind, always: long open coat in the wind, loose hair, one hand half open."""
    B='#000000'; f=lambda d:f'<path d="{d}" fill="{B}" stroke="{B}" stroke-width="3" stroke-linejoin="round"/>'
    s=f('M-26,60 L-4,60 L-8,222 L4,232 L-34,232 L-30,214 Z')+f('M6,60 L28,60 L30,214 L40,232 L4,232 L10,216 Z')
    s+=f('M-14,-176 L14,-176 Q22,-160 50,-152 Q62,-140 60,-104 L64,-34 L72,34 L64,60 L52,56 L54,36 L44,-30 L42,-70 Q34,-30 40,30 Q52,96 78,150 L50,140 L44,164 L22,140 L4,168 L-14,142 L-46,172 L-60,150 L-104,166 Q-62,90 -44,30 Q-36,-20 -42,-70 L-50,-28 L-54,36 L-52,58 L-66,60 L-72,34 L-62,-34 L-60,-104 Q-62,-140 -50,-152 Q-22,-160 -14,-176 Z')
    s+=f('M2,-252 Q36,-250 36,-214 Q36,-186 24,-172 L30,-140 L18,-154 L12,-120 L0,-150 L-16,-112 L-20,-146 L-48,-116 L-40,-146 L-78,-134 Q-48,-156 -36,-186 Q-40,-250 2,-252 Z')
    return s+L('M18,-248 Q38,-238 37,-208 M24,-158 Q58,-154 61,-132 L63,-60 M42,40 Q56,100 76,146 M29,170 L31,212',4,'#ffffff')
IR='#3a3f52'; IRS='#1d2030'; IRL='#6b7389'; PO='#d9d2c6'; POS='#8d8494'; BL='#c4ccd8'; BLS='#6f7a90'; BD='#ff2440'; CL='#241a2c'; CLS='#130e1a'
def m_head(dead):
    s=P('M-20,16 L-14,-30 L14,-30 L16,16 Z',IRS)+L('M-8,-24 L-10,12 M4,-24 L4,12',4,IRL)
    s+=P('M10,-150 Q-62,-150 -66,-80 Q-68,-20 -96,40 Q-40,20 -26,-10 L20,-20 L40,-120 Z',CL,'M-110,-160 L-34,-160 Q-50,-60 -50,60 L-110,60 Z',CLS)
    s+=P('M8,-142 Q52,-138 54,-92 L58,-66 L66,-52 L56,-46 L52,-22 Q38,2 22,0 Q-8,-24 -14,-70 Q-16,-126 8,-142 Z',PO,'M-30,-150 L8,-150 Q-6,-70 26,10 L-30,10 Z',POS)
    s+=P('M18,-84 Q36,-98 52,-82 Q40,-62 22,-68 Z','#0a0610',w=3)+(L('M26,-80 L46,-78',2,'#4a1020') if dead else f'<path d="M24,-79 L50,-84 L46,-73 L28,-73 Z" fill="{BD}"/>'+L('M30,-78 L46,-79',2.5,'#ffe0d8'))
    return s+L('M34,-66 L31,-34 M42,-66 L41,-44',3,'#2a0a18')+L('M22,-24 Q38,-8 54,-34',3.5)+L('M27,-24 L29,-15 M34,-20 L36,-12 M42,-20 L45,-14',2.2)+L('M22,-140 L14,-116 L28,-104 L20,-92 M-6,-60 L6,-48 L2,-34',2.5)
def m_crown(): return C(0,0,74,'none',9)+L('M-74,0 A74,74 0 1 1 74,0 A74,74 0 1 1 -74,0',4,IRL)+''.join(G(P('M-9,-72 L9,-72 L6,-112 L0,-162 L-6,-112 Z',BL,'M-20,-60 L0,-60 L0,-170 L-20,-170 Z',BLS,w=3)+L('M0,-84 L0,-120',2,BD),0,0,a) for a in range(0,360,40))
def halo(): return ''.join(f'<circle r="{r}" fill="#fff" opacity="{o}"/>' for r,o in((230,.03),(190,.04),(150,.05),(112,.07),(78,.1),(48,.18),(24,.4)))
def jheat(): return f'<path d="M-12,20 L16,20 L18,68 L-14,68 Z" fill="{HOTL}"/>'+L('M-13,32 L16,32 M-13,44 L17,44 M-13,56 L18,56',4)
def moth_body(): return P('M-24,-12 Q-40,8 -30,26 Q-14,20 -8,10 Z',MET,w=3)+C(0,0,27,MET,4)+f'<path d="M-20,-16 A26,26 0 0 0 14,21 A30,30 0 0 1 -20,-16" fill="{METS}"/>'+C(9,-1,14,HOT)+f'<path d="M9,-11 L16,-1 L9,9 L3,-1 Z" fill="{HOTL}"/>'+L('M8,-26 Q14,-46 30,-48 M0,-27 Q0,-48 12,-56',3)
def wing(c,cs): return P('M0,0 Q-8,-56 -56,-74 Q-78,-56 -64,-34 L-76,-24 Q-52,0 0,10 Z',c,'M-90,-40 L0,-4 L0,30 L-90,20 Z',cs)+L('M-4,-4 L-54,-60 M-6,0 L-62,-32',2.5)
def face(mood):
    s=head('hard' if mood in('hard','shout') else 'calm')
    if mood=='shout': s+=P('M24,-30 L38,-32 L36,-19 L27,-18 Z','#5a1420',w=3)+L('M27,-28 L36,-29',2.5,'#ffffff')
    if mood=='closed': s+=f'<path d="M14,-62 L36,-62 L36,-43 L16,-43 Z" fill="{SKIN}"/>'+L('M17,-51 Q26,-46 34,-52',4.5)
    return s
parts={'b_thigh':thigh(),'b_shin':shin(),'b_foot':foot(),'b_torso':torso(),'b_panel':panel(8),'b_collar':scarfwrap(),'b_up':armup(),'b_fore':armfo(),
 'b_hand_open':hand('open'),'b_hand_fist':hand('fist'),'b_hand_tap':hand('tap'),'b_jup':jup(),'b_jfore':jfo(0),'b_jheat':jheat(),'b_jhand0':jhand(0),'b_jhand1':jhand(1),
 **{f'b_head_{m}':face(m) for m in('calm','hard','shout','closed')},
 **{f'p_head_{m}':p_head(m) for m in('happy','angry','dead')},'p_torso':p_torso(0),'p_torso_open':p_torso(1),'p_up':p_up(),'p_fore':p_fo(),'p_thigh':p_th(),'p_shin':p_sh(),'p_foot':p_ft(),
 'm_head_angry':m_head(0),'m_head_dead':m_head(1),'m_crown':m_crown(),
 'mentor':mentor(),'halo':halo(),'moth_body':moth_body(),'moth_w1':wing(RUST,RUSTS),'moth_w2':wing(METS,'#343d48')}
rng=np.random.default_rng(7)
def noise(n,cells):
    return np.asarray(Image.fromarray((rng.random((cells,cells))*255).astype('uint8')).resize((n,n),Image.BICUBIC),float)/255
SZ=4*R
BRUSH=np.asarray(Image.fromarray((noise(SZ,90)*255).astype('uint8')).rotate(38,Image.BICUBIC).resize((SZ,SZ*3)).crop((0,SZ,SZ,SZ*2)),float)/255
CLOUD=noise(SZ,14)
yy,xx=np.mgrid[0:SZ,0:SZ]
HATCH=((xx*0.8+yy+noise(SZ,30)*14)%15<2.2)&(noise(SZ,40)>0.45)
def paint(im):
    """Flat drawing to painted look: soft form shading, brush grain, ink hatching in the shadows."""
    a=np.asarray(im,float)/255; al=a[...,3]
    soft=np.asarray(im.filter(ImageFilter.GaussianBlur(5)),float)/255
    c=a[...,:3]; lum=c.mean(-1); line=np.clip((0.16-lum)/0.08,0,1)[...,None]
    sc=soft[...,:3]/np.maximum(soft[...,3:],1e-3)
    glow=((c.max(-1)-c.min(-1))>0.52)[...,None]
    d=np.asarray(Image.fromarray((al*255).astype('uint8')).filter(ImageFilter.GaussianBlur(16)),float)/255
    edge=np.clip((d-0.5)*2,0,1)[...,None]
    o=c*0.45+np.clip(sc,0,1)*0.55
    o=o*(0.66+0.46*edge)*(0.84+0.32*BRUSH[...,None])*(0.90+0.2*CLOUD[...,None])
    o=np.where((HATCH&(lum<0.42)&(lum>0.1))[...,None],o*0.62,o)
    o=np.where(glow,c,o); o=o*(1-line)+np.array([0.045,0.055,0.11])*line
    return Image.fromarray((np.dstack([np.clip(o,0,1),al])*255).astype('uint8'))
meta={}
for n,s in parts.items():
    s=re.sub(r'stroke-width="([\d.]+)"',lambda m:f'stroke-width="{float(m[1])*0.85:.2f}"',s)
    svg=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{-R} {-R} {2*R} {2*R}" width="{4*R}" height="{4*R}">{s}</svg>'
    png=subprocess.run(['rsvg-convert'],input=svg.encode(),capture_output=True,check=True).stdout
    im=Image.open(io.BytesIO(png)).convert('RGBA')
    if n not in('halo','mentor'): im=paint(im)
    x0,y0,x1,y1=im.getbbox(); b=(max(x0-2,0),max(y0-2,0),min(x1+2,4*R),min(y1+2,4*R))
    im.crop(b).save(OUT/f'{n}.png'); meta[n]=[b[0]/2-R,b[1]/2-R]
g=np.clip(1-np.hypot(xx-SZ/2,yy-SZ/2)/(SZ/2),0,1)**2.2
Image.fromarray((np.dstack([np.ones((SZ,SZ,3)),g])*255).astype('uint8')).save(OUT/'halo.png'); meta['halo']=[-R,-R]
(OUT/'parts.json').write_text(json.dumps(meta))
