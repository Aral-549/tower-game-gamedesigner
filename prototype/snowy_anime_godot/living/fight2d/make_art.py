"""Art for the 2D street fight. Draws the Coat-cutter's parts with the same tools as the Matron (fight_godot/art_src,
read only) and grades the rust-house painting to a neon dusk. The boy and Moth are copies of fight_godot/parts.
Run: python3 make_art.py"""
import base64, io, json, re, sys
from pathlib import Path
HERE=Path(__file__).resolve().parent; PROTO=HERE.parents[2]; SRC=PROTO/'fight_godot'/'art_src'
sys.path.insert(0,str(SRC)); sys.dont_write_bytecode=True
code=(SRC/'villains.py').read_text().split('# ---- Matron')[0].replace('__file__',repr(str(SRC/'villains.py')))
exec(code.replace("split('meta={}')[0]","split('meta={}')[0].replace('__file__',repr(str(Path("+repr(str(SRC))+")/'export_parts.py')))"))
from PIL import Image, ImageFilter, ImageChops, ImageEnhance
import numpy as np
OUT=HERE/'parts'
# worn canvas, and patches cut from other people's coats
CN='#6b4f3c'; CNS='#3f2d28'; CNL='#8f6d50'; T1='#2f6f70'; T2='#8a3040'; T3='#a9782c'; T4='#4c4a78'
HD='#4d3a33'; HDS='#291f22'; LEA='#3d2822'; LEAS='#21161a'; STL='#a9b6c6'; STLS='#5d6a80'; SCF='#9a3b24'; SCFS='#5c2018'; CP='#3a3a4a'; CPS='#22222f'; BAND='#9c8f80'
def patch(d,c,st):   # a patch and its rough stitches
    return P(d,c,w=3)+L(st,2.6,'#d9c9a6')
def c_thigh(): return P('M-32,-14 Q0,-30 32,-12 Q36,56 23,146 Q0,156 -21,146 Q-36,60 -32,-14 Z',CP,'M-60,-40 L-5,-40 Q-12,60 -3,170 L-60,170 Z',CPS)+patch('M-6,70 L24,66 L22,104 L-4,108 Z',T4,'M-10,78 L-2,80 M-9,92 L-1,93 M6,64 L7,73 M15,62 L17,71')
def c_shin(): return (P('M-23,-10 Q0,-22 23,-8 Q28,44 19,128 L-18,128 Q-34,50 -23,-10 Z',CP,'M-60,-30 L-4,-30 Q-16,50 -2,150 L-60,150 Z',CPS)
    +P('M-27,40 L25,34 L24,56 L-27,62 Z',BAND,'M-40,30 L-6,30 L-6,70 L-40,70 Z','#6c6260',w=3)+P('M-25,66 L24,58 L22,80 L-24,88 Z',BAND,'M-40,50 L-6,50 L-6,100 L-40,100 Z','#6c6260',w=3)
    +P('M-25,84 L24,80 L24,132 L-24,132 Z',LEA,'M-50,70 L-3,70 L-3,140 L-50,140 Z',LEAS)+L('M-6,92 L20,90 M-6,104 L20,102 M-6,116 L20,114',3,BAND))
def c_foot(): return P('M-24,-20 L22,-20 Q28,-4 50,4 Q72,10 74,26 L-28,26 Q-33,4 -24,-20 Z',LEA,'M-50,6 L14,4 L80,20 L80,50 L-50,50 Z',LEAS,w=4.5)+P('M-32,22 L76,22 L75,34 L-32,34 Z',INK,w=3)+L('M2,-8 L20,-10 M6,2 L26,-2',3,BAND)
def c_torso():
    s=P('M-46,14 Q-40,-40 -54,-86 Q-64,-138 -36,-164 L34,-168 Q64,-140 54,-84 Q42,-40 46,14 Z',CN,'M-90,-190 L-20,-190 Q-34,-90 -8,24 L-90,24 Z',CNS,'M36,-160 Q62,-130 50,-80 L42,-84 Q50,-130 24,-160 Z',CNL,w=4.5)
    s+=patch('M-4,-132 L36,-138 L40,-96 L2,-90 Z',T1,'M-10,-122 L2,-121 M-8,-106 L3,-104 M8,-142 L10,-128 M24,-144 L26,-131 M14,-96 L15,-84 M30,-99 L31,-88')
    s+=patch('M-42,-78 L-10,-82 L-8,-46 L-38,-42 Z',T2,'M-46,-68 L-36,-68 M-44,-54 L-34,-54 M-28,-86 L-27,-75 M-16,-87 L-15,-76')
    s+=patch('M10,-66 L40,-70 L38,-40 L12,-36 Z',T3,'M5,-58 L15,-58 M6,-45 L16,-45 M20,-73 L21,-62 M31,-74 L32,-64')
    s+=P('M-48,-20 Q0,-8 46,-22 L48,-2 Q0,12 -47,2 Z',LEA,w=3.5)+P('M14,-22 L36,-25 L38,0 L16,3 Z',STL,w=3)+L('M22,-12 L31,-13',3)
    return s+L('M-30,-156 Q10,-90 44,-26',15)+L('M-30,-156 Q10,-90 44,-26',9,'#5b3a28')
def c_hem(back):
    if back: return P('M-46,-10 L44,-10 Q46,70 42,150 L22,142 L10,166 L-10,146 L-30,172 L-46,150 L-62,160 Q-60,70 -46,-10 Z',CNS,'M-90,-20 L-16,-20 L-24,200 L-90,200 Z',HDS,w=4.5)
    return (P('M-48,-12 L30,-12 Q28,60 14,138 L-4,126 L-18,150 L-38,130 L-58,146 Q-64,60 -48,-12 Z',CN,'M-90,-20 L-24,-20 Q-30,80 -34,170 L-90,170 Z',CNS,w=4.5)
        +patch('M-14,40 L18,38 L12,82 L-16,84 Z',T4,'M-20,50 L-9,50 M-21,68 L-10,68 M-4,35 L-4,45 M8,34 L8,44')+patch('M-48,70 L-24,72 L-26,108 L-50,104 Z',T1,'M-54,80 L-44,81 M-55,94 L-45,95'))
def c_bag(): return (P('M-44,-4 L30,-8 Q38,30 32,62 Q-6,72 -42,64 Q-50,30 -44,-4 Z','#6e452c','M-80,-20 L-12,-20 L-12,90 L-80,90 Z','#3f2720')+P('M-48,-10 L34,-14 L33,20 Q-6,36 -46,24 Z','#875636','M-80,-20 L-12,-20 L-12,50 L-80,50 Z','#55341f',w=3.5)
    +P('M-14,14 L4,13 L4,34 L-14,35 Z',STL,w=2.5)+P('M8,-34 L26,-35 L26,-10 L8,-9 Z',DK,w=3)+P('M8,-30 L26,-31 L26,-24 L8,-23 Z',HOT,w=2))
def c_battery(): return P('M-20,-36 L20,-36 L20,36 L-20,36 Z',DK,'M-40,-50 L-5,-50 L-5,50 L-40,50 Z',DKS)+P('M-20,-14 L20,-14 L20,8 L-20,8 Z',HOT,hi='M-4,-10 L12,-10 L12,4 L-4,4 Z',hic=HOTL,w=3)+P('M-9,-46 L9,-46 L9,-36 L-9,-36 Z',STL,w=3)
def c_head(mood):
    s=P('M-20,16 L-16,-26 L16,-26 L20,16 Z',HDS)
    s+=P('M-4,-112 Q52,-112 56,-70 L58,-44 Q52,-6 24,0 Q-14,-6 -18,-50 Z','#1a1218')                       # the dark inside the hood
    s+=P('M10,-84 Q46,-92 52,-66 L55,-52 L64,-42 L55,-36 L54,-28 L12,-26 Z','#a8735a','M0,-100 L22,-100 L20,-20 L0,-20 Z','#5d3a38',w=3)   # brow, nose
    if mood=='hurt': s+=L('M26,-62 L46,-58 M28,-56 L44,-57',4)+L('M24,-72 L48,-68',4.5,'#2a1a1e')
    elif mood=='scared': s+=P('M26,-68 Q36,-76 48,-68 Q48,-54 37,-53 Q27,-54 26,-68 Z','#f0e6da',w=3)+C(40,-62,3.6,'#1a1014',0)+L('M24,-78 L48,-82',4.5,'#2a1a1e')
    else: s+=P('M25,-64 L49,-62 Q46,-52 36,-52 Q28,-54 25,-64 Z','#f0e6da',w=3)+C(41,-58,4,'#1a1014',0)+L('M22,-72 L50,-64',5.5,'#2a1a1e')
    s+=P('M4,-40 Q34,-50 60,-38 L58,-14 Q44,10 18,10 Q0,0 4,-40 Z',SCF,'M-10,-60 L22,-60 L22,20 L-10,20 Z',SCFS,w=4)+L('M26,-36 Q42,-36 56,-30 M22,-22 Q40,-20 54,-18 M24,-8 Q36,-6 46,-4',2.5,SCFS)
    s+=P('M24,-132 Q-22,-142 -50,-104 Q-76,-66 -62,-22 Q-54,8 -24,20 L16,16 Q-6,-10 -2,-46 Q0,-84 34,-102 L60,-98 Q52,-124 24,-132 Z',HD,'M-100,-150 L-34,-150 Q-48,-60 -20,40 L-100,40 Z',HDS,'M-10,-128 Q30,-128 48,-106 L36,-108 Q10,-116 -16,-112 Z',CNL,w=5)
    return s+patch('M-44,-92 L-16,-102 L-10,-70 L-36,-60 Z',T3,'M-50,-82 L-38,-85 M-46,-68 L-34,-71 M-34,-102 L-31,-90 M-22,-106 L-19,-94')+L('M-2,-46 Q0,-84 34,-102',3,CNL)
def c_up(): return P('M-29,-14 Q0,-34 29,-14 Q34,40 26,106 Q0,118 -26,106 Q-36,44 -29,-14 Z',CN,'M-60,-40 L-5,-40 Q-12,40 -3,130 L-60,130 Z',CNS,w=4.5)+patch('M-10,30 L22,26 L21,62 L-8,66 Z',T2,'M-15,38 L-4,38 M-14,54 L-3,54 M2,23 L3,33 M13,21 L14,31')
def c_fore(): return (P('M-16,-8 L16,-8 L13,96 L-13,96 Z',LEA,'M-30,-10 L-3,-10 L-3,110 L-30,110 Z',LEAS)+P('M-25,-14 Q0,-24 25,-14 L28,52 L16,46 L4,58 L-10,48 L-28,56 Z',CN,'M-60,-30 L-5,-30 L-3,70 L-60,70 Z',CNS)
    +P('M-17,62 L17,58 L16,74 L-16,78 Z',BAND,w=3)+P('M-16,78 L16,74 L15,88 L-15,92 Z',BAND,w=3))
def c_hand(k):
    if k=='grip': return P('M-18,-8 L16,-8 Q26,8 20,28 Q2,38 -18,30 Q-24,10 -18,-8 Z',LEA,'M-30,-10 L-5,-10 L-5,40 L-30,40 Z',LEAS,w=3.5)+L('M-16,10 L21,8 M-17,20 L20,18',2.6,'#8a6a58')
    s=''.join(L(d,13)+L(d,7.5,'#a8735a') for d in('M-10,20 Q-14,34 -10,46','M-2,22 Q-3,38 1,52','M6,20 Q8,36 12,48','M13,16 Q18,28 22,38','M12,4 Q28,10 30,24'))
    return s+P('M-16,-6 L14,-6 Q22,8 18,24 Q2,32 -16,24 Q-21,8 -16,-6 Z',LEA,'M-30,-10 L-5,-10 L-5,40 L-30,40 Z',LEAS,w=3.5)
EDGE='M10,26 L11,96 Q14,126 46,128'
def c_blade(): return (P('M-8,-30 L8,-30 L9,24 L-9,24 Z',LEA,'M-20,-40 L-2,-40 L-2,40 L-20,40 Z',LEAS,w=3.5)+L('M-8,-14 L8,-18 M-8,-2 L8,-6',3,BAND)+P('M-16,20 L18,20 L17,30 L-15,30 Z',STLS,w=3)
    +P('M-10,30 L10,30 L11,94 Q14,124 48,126 L44,142 Q-2,148 -9,100 Z',STL,'M-20,20 L-1,20 L0,100 Q6,130 50,136 L50,160 L-20,160 Z',STLS,w=3.5))
def c_edge(): return L(EDGE,15,'#ff2030').replace('/>',' opacity=".35"/>')+L(EDGE,8,'#ff3a40')+L(EDGE,3.2,'#ffd0c8')
parts={'c_thigh':c_thigh(),'c_shin':c_shin(),'c_foot':c_foot(),'c_torso':c_torso(),'c_hem_b':c_hem(1),'c_hem_f':c_hem(0),'c_bag':c_bag(),'c_battery':c_battery(),
 'c_head_hard':c_head('hard'),'c_head_hurt':c_head('hurt'),'c_head_scared':c_head('scared'),'c_up':c_up(),'c_fore':c_fore(),'c_hand_grip':c_hand('grip'),'c_hand_open':c_hand('open'),'c_blade':c_blade()}
meta={k:v for k,v in json.loads((PROTO/'fight_godot/parts/parts.json').read_text()).items() if k[:2]=='b_' or k.startswith('moth') or k=='halo'}
for n,s in parts.items():
    t=part(s); im=Image.open(io.BytesIO(base64.b64decode(t.split('base64,')[1].split('"')[0]))); im.save(OUT/f'{n}.png')
    meta[n]=[float(v) for v in re.findall(r' [xy]="([-\d.]+)"',t)[:2]]
svg=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{-R} {-R} {2*R} {2*R}" width="{4*R}" height="{4*R}">{c_edge()}</svg>'
im=Image.open(io.BytesIO(subprocess.run(['rsvg-convert'],input=svg.encode(),capture_output=True,check=True).stdout)).convert('RGBA'); b=im.getbbox(); im.crop(b).save(OUT/'c_edge.png'); meta['c_edge']=[b[0]/2-R,b[1]/2-R]
(OUT/'parts.json').write_text(json.dumps(meta))

# ---- the street: the city's own rust houses at a neon dusk, with room added above and below
im=Image.open(PROTO/'snowy_anime_godot/art/01_boroughs/rust_brooklyn/exteriors_RB_R1_R2_R3.jpg').convert('RGB'); W_,H_=im.size; UP,DN=420,260
a=np.asarray(im,float)/255
yy=np.linspace(0,1,H_)[:,None]; lum=a@np.array([.3,.59,.11])
mx,mn=a.max(-1),a.min(-1); warm=np.clip((a[...,0]-a[...,2]-.10)/.35,0,1)[...,None]
dusk=a*np.array([.60,.56,.86])                                         # night blue-violet over everything
rust=a*np.array([.62,.34,.60])+np.array([.03,.0,.05])                   # rust turns to plum
o=dusk*(1-warm*.72)+rust*warm*.72
snow=np.clip((lum-.58)/.25,0,1)[...,None]*np.clip((yy-.5)/.15,0,1)[...,None]
o=o*(1-snow*.5)+(np.array([.56,.66,.90])*(.35+.72*lum[...,None]))*snow*.5
sky=np.clip(1-np.abs(a-np.array([.455,.655,.735])).sum(-1)/.20,0,1)[...,None]*np.clip((.60-yy)/.06,0,1)[...,None]
skyc=np.array([.085,.10,.25])*(1-yy[...,None])+np.array([.36,.24,.50])*yy[...,None]*1.25
o=o*(1-sky)+(skyc*(.8+.4*lum[...,None]))*sky
im=Image.fromarray((np.clip(o,0,1)*255).astype('uint8'))
a=np.asarray(im,float)/255; tone=np.median(a[:40].reshape(-1,3),0); k=np.clip(np.arange(H_)/260,0,1)[:,None,None]; k=k*k*(3-2*k)
grad=np.repeat(np.repeat((tone*(.72+.28*np.linspace(0,1,UP))[:,None])[:,None,:],W_,1),1,0); a=tone*(1-k)+a*k      # the picture's top melts into the added sky
grain=np.random.default_rng(3).normal(0,.006,(UP,W_,1)); big=Image.new('RGB',(W_,UP+H_+DN)); big.paste(Image.fromarray((np.clip(grad+grain,0,1)*255).astype('uint8')),(0,0)); im=Image.fromarray((np.clip(a,0,1)*255).astype('uint8')); big.paste(im,(0,UP))
ov=90; low=im.crop((0,H_-DN-ov,W_,H_)).transpose(Image.FLIP_LEFT_RIGHT); fade=Image.fromarray((np.clip(np.arange(DN+ov)/ov,0,1)[:,None]*255*np.ones((1,W_))).astype('uint8')); big.paste(low,(0,UP+H_-ov),fade)
# neon: tubes drawn with the ink line, then their light on walls and snow
PK='#ff4fb0'; TL='#36f0dc'; AM='#ffb04a'
def tube(d,c,w=9): return L(d,w+9,'#171021')+L(d,w,c)+L(d,w*.34,'#ffffff')
def sign(x,y,sk,s): return f'<g transform="translate({x},{y}) skewY({sk})">{s}</g>'
coat='M-26,-30 L-10,-38 Q0,-30 10,-38 L26,-30 L34,2 L22,6 L20,-8 L20,40 L-20,40 L-20,-8 L-22,6 L-34,2 Z'
sg=sign(1590,770,-22,P('M-70,-70 L70,-70 L70,70 L-70,70 Z','#1d1430',w=6)+tube(coat,PK,7)+tube('M0,-28 L0,38',PK,4))
sg+=sign(1135,640,28,tube('M-74,0 L66,0',TL)+tube('M-60,18 L50,18',TL,5))
sg+=sign(2030,470,27,P('M-62,-46 L62,-46 L62,46 L-62,46 Z','#1d1430',w=6)+tube('M-36,-20 L28,-20 L28,20 L-36,20 Z M28,-8 L40,-8 L40,8 L28,8',TL,6)+tube('M-2,-12 L-14,2 L6,0 L-6,13',AM,5))
sg+=sign(660,700,-25,tube('M-110,0 L120,0',PK,8))+sign(225,690,24,tube('M-70,0 L80,0',AM,7))
lights=f'<path d="M1132,770 L1172,790 L1172,888 L1132,868 Z M172,792 L248,838 L248,905 L172,862 Z M718,790 L760,772 L760,826 L718,846 Z M2294,925 L2342,905 L2342,1000 L2294,1018 Z M1955,315 L2010,335 L2010,430 L1955,405 Z" fill="{AM}" opacity=".55"/>'
def ras(s): return Image.open(io.BytesIO(subprocess.run(['rsvg-convert','--unlimited'],input=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 {-UP} {W_} {UP+H_+DN}" width="{W_}" height="{UP+H_+DN}">{s}</svg>'.encode(),capture_output=True,check=True).stdout)).convert('RGBA')
sig=ras(sg); win=ras(lights); blk=Image.new('RGB',big.size)
def glow(l,r,k): b=blk.copy(); b.paste(l,(0,0),l); return np.asarray(b.filter(ImageFilter.GaussianBlur(r)),float)/255*k
pool=''.join(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{c}"/>' for x,y,rx,ry,c in((1640,1130,300,60,PK),(1120,1150,260,55,TL),(700,1190,260,50,PK),(2080,1200,260,55,TL),(230,1060,200,50,AM)))
base=np.asarray(big,float)/255; pl=ras(pool)
o=base+glow(win,3,.55)*(.4+base)+glow(win,46,.5)*(.3+base)+glow(pl,80,.55)*(base*1.5)
o=np.clip(o,0,1); p=Image.fromarray((o*255).astype('uint8')); p.paste(sig,(0,0),sig)
o=np.asarray(p,float)/255; o=o+glow(sig,16,.55)+glow(sig,90,1.1)*(.25+o)
yb=np.linspace(0,1,o.shape[0])[:,None,None]; o*=1-.34*np.clip((yb-.80)/.2,0,1)
Image.fromarray((np.clip(o,0,1)*255).astype('uint8')).save(HERE/'street.jpg',quality=93)
