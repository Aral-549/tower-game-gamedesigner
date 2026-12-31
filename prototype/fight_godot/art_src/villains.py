"""Floor 1 villains, redesigned: Matron (crook, coat, full legs) and Porter (four-legged carrier).
Same jointed-part rules as boy.py. Limbs hang down +y from their joint; poses are solved with two-bone IK.
Run: python3 art_src/villains.py <output folder>   -> matron.png, porter.png"""
import base64, functools, io, math, subprocess, sys
from pathlib import Path
src=(Path(__file__).parent/'export_parts.py').read_text().split('meta={}')[0]
exec(src)                                    # palette, drawing helpers and paint(), without exporting
ell=lambda x,y,a,b,f,w=3: f'<ellipse cx="{x}" cy="{y}" rx="{a}" ry="{b}" fill="{f}" stroke="{INK}" stroke-width="{w}"/>'
CO='#3a2438'; COS='#1c1120'; COL_='#5c3a54'; LIN='#8a1a30'; LINS='#4d0d1f'; TR='#262331'; TRS='#14121d'; WD='#6b4a34'; WDS='#3c281f'

@functools.lru_cache(None)
def part(s):
    svg=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{-R} {-R} {2*R} {2*R}" width="{4*R}" height="{4*R}">{s}</svg>'
    im=paint(Image.open(io.BytesIO(subprocess.run(['rsvg-convert'],input=svg.encode(),capture_output=True,check=True).stdout)).convert('RGBA'))
    b=im.getbbox(); o=io.BytesIO(); im.crop(b).save(o,'PNG')
    return f'<image x="{b[0]/2-R}" y="{b[1]/2-R}" width="{(b[2]-b[0])/2}" height="{(b[3]-b[1])/2}" href="data:image/png;base64,{base64.b64encode(o.getvalue()).decode()}"/>'
def ik(s,t,l1,l2,bend):
    dx,dy=t[0]-s[0],t[1]-s[1]; d=min(max(math.hypot(dx,dy),abs(l1-l2)+1),l1+l2-.5)
    a=math.atan2(-dx,dy)+bend*math.acos((l1*l1+d*d-l2*l2)/(2*l1*d))
    e=(s[0]-l1*math.sin(a),s[1]+l1*math.cos(a)); b=math.atan2(-(t[0]-e[0]),t[1]-e[1])
    return math.degrees(a),e,math.degrees(b),(e[0]-l2*math.sin(b),e[1]+l2*math.cos(b))
def limb(s,t,l1,l2,bend,up,lo,end,enda=None):
    a,e,b,k=ik(s,t,l1,l2,bend); return G(part(up),*s,a)+G(part(end),*k,b if enda is None else enda)+G(part(lo),*e,b)

# ---- Matron
def mt_thigh(): return P('M-36,-14 Q0,-34 36,-12 Q42,60 25,178 Q0,190 -23,178 Q-42,70 -36,-14 Z',TR,'M-60,-40 L-6,-40 Q-14,70 -4,200 L-60,200 Z',TRS)+P('M-8,8 Q30,2 38,18 Q40,70 30,128 L4,122 Q-10,60 -8,8 Z',PO,'M-20,0 L8,0 Q4,70 14,135 L-20,135 Z',POS)+L('M-30,96 L-2,104 M-28,110 L0,118',5,LIN)
def mt_shin(): return (P('M-24,-10 Q0,-24 25,-8 Q30,50 19,150 L-18,150 Q-44,64 -24,-10 Z',IR,'M-60,-30 L-4,-30 Q-22,60 -2,170 L-60,170 Z',IRS)
    +P('M-6,18 Q24,14 29,34 Q30,90 21,142 L2,142 Q-6,80 -6,18 Z',PO,'M-20,0 L8,0 Q4,80 10,150 L-20,150 Z',POS)+P('M-22,-20 Q8,-40 32,-16 Q38,10 18,30 Q-8,28 -20,8 Z',PO,'M-40,-40 L-2,-40 Q-10,0 6,40 L-40,40 Z',POS)+L('M-30,60 L-8,64 M-28,78 L-8,82',3))
def mt_foot(): return (P('M-24,-24 L22,-24 Q26,-4 52,4 Q82,12 84,28 L-28,28 Q-34,4 -24,-24 Z',IR,'M-50,6 L20,4 L90,22 L90,50 L-50,50 Z',IRS,w=4.5)+P('M42,2 Q80,8 84,28 L44,28 Q36,14 42,2 Z',PO,w=3)
    +P('M-32,24 L86,24 L85,36 L34,36 L28,30 L0,30 L-2,44 L-32,44 Z',INK,w=3)+P('M-28,-28 L25,-28 L27,-12 L-29,-12 Z',LIN,w=3)+L('M-22,0 L-6,2',3,IRL))
def mt_torso(torn): 
    s=P('M-42,14 Q-34,-40 -46,-84 Q-62,-140 -34,-172 L36,-174 Q64,-140 48,-84 Q34,-40 44,14 Z',CO,'M-80,-190 L-18,-190 Q-34,-90 -8,20 L-80,20 Z',COS,'M40,-160 Q60,-130 44,-80 L36,-84 Q46,-130 30,-160 Z',COL_,w=4.5)
    s+=L('M10,-150 Q22,-80 12,8',4)+''.join(C(15 if y<-60 else 13,y,5,PO,2.5) for y in(-128,-98,-68,-38))
    s+=P('M-44,-22 Q0,-10 42,-24 L45,4 Q0,20 -44,6 Z',LIN,'M-60,-30 L-8,-30 L-8,30 L-60,30 Z',LINS)+P('M6,-22 L32,-25 L34,5 L8,8 Z',PO,w=3)
    s+=P('M-52,-134 Q-60,-186 -8,-196 L34,-194 Q62,-180 58,-138 Q28,-160 0,-154 Q-30,-154 -52,-134 Z',PO,'M-80,-210 L-20,-210 Q-34,-160 -22,-120 L-80,-120 Z',POS)
    if torn: s+=P('M-10,-122 L26,-138 L40,-92 L22,-58 L-2,-70 L-20,-96 Z','#19060f')+ell(12,-98,17,23,BD)+ell(13,-97,7,11,'#ffd0c8',0)+L('M-6,-110 L34,-116 M-8,-92 L36,-96 M0,-76 L30,-80',4,IRL)
    return s
def mt_up(torn):
    if torn: return P('M-17,-6 L17,-6 L14,122 L-14,122 Z',IR,'M-30,-10 L-3,-10 L-3,130 L-30,130 Z',IRS)+L('M7,34 L6,112',5,IRL)+P('M-32,20 Q-42,-26 0,-34 Q38,-28 32,18 L22,46 L10,26 L-4,52 L-16,28 L-28,40 Z',CO,'M-60,-40 L-8,-40 Q-14,0 -4,60 L-60,60 Z',COS)
    return P('M-28,-14 Q0,-34 28,-14 Q36,50 27,126 Q0,138 -28,126 Q-36,50 -28,-14 Z',CO,'M-60,-40 L-6,-40 Q-14,50 -4,140 L-60,140 Z',COS)+P('M-34,20 Q-44,-30 0,-40 Q42,-32 34,18 Q0,34 -34,20 Z',PO,'M-60,-50 L-10,-50 Q-18,0 0,40 L-60,40 Z',POS)
def mt_fore(torn): return (P('M-17,-8 Q0,-16 17,-8 Q20,40 12,110 L-12,110 Q-22,40 -17,-8 Z',IR,'M-40,-20 L-3,-20 L-2,120 L-40,120 Z',IRS)+('' if torn else P('M-27,-14 Q0,-26 27,-14 L36,44 L18,36 L4,52 L-14,38 L-34,48 Z',CO,'M-60,-30 L-5,-30 L-3,60 L-60,60 Z',COS))
    +P('M-14,58 L16,58 L15,104 L-13,104 Z',PO,'M-20,50 L-2,50 L-2,110 L-20,110 Z',POS,w=3))
def mt_hand(): return P('M-15,-6 L15,-6 Q23,10 18,28 Q0,38 -18,28 Q-22,10 -15,-6 Z',IR,'M-30,-10 L-4,-10 L-4,40 L-30,40 Z',IRS,w=3)+L('M-16,12 L17,12 M-16,20 L17,20',2.5)
def mt_grip(): return P('M-20,-20 Q0,-26 18,-20 Q24,0 18,20 Q0,26 -20,20 Z',IR,'M-30,-30 L-6,-30 L-6,30 L-30,30 Z',IRS,w=3.5)+L('M-20,-10 L20,-10 M-20,0 L21,0 M-20,10 L20,10',2.5)
def crook_a(): return P('M-9,-260 L9,-260 L9,10 L-9,10 Z',WD,'M-20,-270 L-2,-270 L-2,20 L-20,20 Z',WDS)+''.join(P(f'M-13,{y} L13,{y} L13,{y+18} L-13,{y+18} Z',IRL,w=3) for y in(-250,-120,-10))
def crook_b(): return P('M-9,0 L9,0 L9,230 L-9,230 Z',WD,'M-20,-10 L-2,-10 L-2,240 L-20,240 Z',WDS)+P('M-14,110 L14,110 L14,126 L-14,126 Z',IRL,w=3)+P('M-15,212 L15,212 L13,262 L0,284 L-13,262 Z',IR,'M-20,200 L-2,200 L-2,290 L-20,290 Z',IRS)
def crook_h():
    d='M0,20 L0,-60 Q0,-170 84,-170 Q160,-168 158,-92 Q152,-36 100,-42 Q70,-50 80,-78'
    return L(d,31)+L(d,23,IR)+L('M-6,14 L-6,-60 Q-4,-176 84,-177 Q160,-174 164,-96',5,IRL)+L('M12,-60 Q14,-156 84,-156 Q142,-154 143,-94',3,LIN)+P('M-14,-4 L14,-4 L14,24 L-14,24 Z',PO,w=3)+L('M62,-158 L62,-126',4)+P('M44,-92 Q46,-128 62,-128 Q78,-128 80,-92 L86,-82 L38,-82 Z','#c9a25a','M30,-130 L56,-130 L52,-80 L30,-80 Z','#7d5a2c')+C(62,-78,6,'#c9a25a')
def crook(): return G(part(crook_h()),0,-255)+G(part(crook_a()))+G(part(crook_b()))
def skirt(sw,torn,back):
    if torn:
        d=f'M-44,-10 L30,-10 L{10-sw*.3:.0f},70 L{-8-sw*.5:.0f},52 L{-24-sw*.8:.0f},128 L{-44-sw*.8:.0f},84 L{-74-sw:.0f},140 L{-72-sw*.7:.0f},64 Z'
        return P(d,CO if back else LIN,'M-200,-20 L-20,-20 L-60,200 L-300,200 Z',COS)
    if back: return P(f'M-44,-10 L44,-10 Q{40-sw*.2:.0f},120 {24-sw*.5:.0f},236 L{-6-sw*.6:.0f},218 L{-30-sw*.8:.0f},262 L{-66-sw*.9:.0f},234 L{-98-sw:.0f},256 Q{-70-sw*.4:.0f},120 -44,-10 Z',LIN,f'M-44,-10 L0,-10 Q{-30-sw*.3:.0f},120 {-50-sw*.8:.0f},280 L-290,280 Z',LINS)
    return P(f'M-46,-12 L4,-12 Q{-8-sw*.25:.0f},110 {-22-sw*.6:.0f},206 L{-50-sw*.75:.0f},190 L{-86-sw*.85:.0f},222 Q{-66-sw*.35:.0f},110 -46,-12 Z',CO,f'M-60,-12 L-24,-12 Q{-40-sw*.3:.0f},110 {-62-sw*.7:.0f},240 L-290,240 Z',COS,w=4.5)+L(f'M-4,0 Q{-16-sw*.25:.0f},110 {-30-sw*.6:.0f},196',4,COL_)
def matron(hip,t,h,nf,ff,ck,near,far,sw=30,torn=0,nfa=0,ffa=0,bn=-1,bf=-1):
    """ck=(x,y,angle); near/far = distance along the shaft (up is negative) or an (x,y) point for a free hand."""
    hx,hy=hip; at=lambda x,y:(lambda r:(hx+r[0],hy+r[1]))(rot(x,y,t))
    def arm(sh,g):
        free=isinstance(g,tuple); r=(0,0) if free else rot(0,g,ck[2]); p=(hx+g[0],hy+g[1]) if free else (ck[0]+r[0],ck[1]+r[1])
        return limb(sh,p,125,112,1,mt_up(torn),mt_fore(torn),mt_hand() if free else mt_grip(),None if free else ck[2])
    leg=lambda x,f,fa,b: limb((hx+x,hy),f,172,150,b,mt_thigh(),mt_shin(),mt_foot(),fa)
    s=G(part(skirt(sw,torn,1)),hx,hy,t*.35)+leg(10,ff,ffa,bf)
    s+=arm(at(24,-150),far) if far is not None else ''
    nk=at(2,-182)
    s+=leg(-8,nf,nfa,bn)+G(part(skirt(sw*.8,torn,0)),hx,hy,t*.35)+G(part(mt_torso(torn)),hx,hy,t)
    s+=f'<g transform="translate({nk[0]:.1f},{nk[1]:.1f}) rotate({h}) scale(.86)">'+G(f'<g transform="scale(.8)">{part(m_crown())}</g>',-10,-82)+part(m_head(0))+'</g>'
    c=G(f'<g transform="scale({ck[3] if len(ck)>3 else 1},1)">{crook()}</g>',ck[0],ck[1],ck[2])
    return s+c+arm(at(-20,-150),near)

# ---- Porter
SK='#dfe5e8'; SKS='#8fa0ae'
def q_body(open_):
    s=P('M-176,-30 Q-170,-84 -90,-86 L70,-92 Q160,-96 178,-40 Q186,20 140,52 Q60,40 -20,46 Q-110,66 -160,40 Q-184,10 -176,-30 Z',SK,'M-220,10 Q0,-6 220,8 L220,90 L-220,90 Z',SKS,w=5)
    s+=P('M58,-92 Q160,-104 178,-40 Q186,20 140,52 Q92,30 72,-20 Z',W,'M40,0 L200,10 L200,80 L40,80 Z',WS,w=4.5)+L('M-92,-84 Q-112,-20 -88,54 M-30,-88 Q-44,-20 -24,46',3.5)
    s+=P('M-4,-60 h20 v14 h14 v18 h-14 v14 h-20 v-14 h-14 v-18 h14 Z','#a3283a',w=3)+L('M-150,10 L-104,18 M96,26 L150,18',4,RUST)
    if open_: s+=P('M-190,-44 L-138,-66 L-126,24 L-176,34 Z',DKS,w=4)+C(-156,-14,24,HOT,4)+C(-156,-14,12,HOTL,0)
    else: s+=P('M-184,-40 L-140,-62 L-130,22 L-172,32 Z',DK,w=4)+L('M-172,-22 L-146,-32 M-170,-6 L-142,-14 M-167,10 L-140,4',4,HOT)
    return s
def q_rail(): return L('M-200,-6 L300,-6',19)+L('M-214,-6 L300,-6',11,IRL)+P('M-226,-16 L-176,-16 L-176,4 L-226,4 Z',DK)+P('M222,-20 L286,-20 L322,-6 L286,8 L222,8 Z',DK)+''.join(P(f'M{x},-22 L{x+26},-22 L{x+30},38 L{x-4},38 Z',LIN,w=3)+P(f'M{x+3},2 L{x+23},2 L{x+23},18 L{x+3},18 Z',IRL,w=2.5) for x in(-120,-10,96))
def q_head(): return (P('M-44,-40 Q0,-66 40,-44 L58,30 L30,52 L-30,44 Z',DK,'M-60,0 L70,10 L70,70 L-60,70 Z',DKS)+P('M-30,-56 Q30,-74 68,-40 L96,24 Q92,56 62,64 L40,20 L-18,4 Z',W,'M-40,-10 L40,-4 L100,44 L60,80 L-40,20 Z',WS,w=5)
    +P('M8,-34 L62,-22 L70,-4 L20,-12 Z',DKS,w=3)+L('M22,-24 L62,-12',5,RED)+L('M52,24 L78,34 M56,40 L74,48',3.5)+L('M-20,30 L24,38',4,IRL))
def q_up(): return P('M-38,-20 Q0,-44 40,-18 Q46,34 20,92 L-20,92 Q-46,40 -38,-20 Z',W,'M-60,-50 L-8,-50 Q-20,30 -4,110 L-60,110 Z',WS,w=5)+C(0,0,13,IR,4)
def q_lo(): return P('M-17,-6 L17,-6 L14,104 L-14,104 Z',DK,'M-30,-10 L-3,-10 L-3,110 L-30,100 Z',DKS)+C(0,0,20,IRL,4)+P('M-22,34 L22,34 L20,86 L-20,86 Z',W,'M-30,20 L-4,20 L-4,80 L-30,80 Z',WS)
def q_ft(): return P('M-28,-16 L26,-16 Q50,-2 58,22 L-42,22 Q-42,0 -28,-16 Z',W,'M-60,4 L70,8 L70,40 L-60,40 Z',WS,w=4.5)+P('M-46,18 L62,18 Q64,38 54,40 L-42,40 Q-50,36 -46,18 Z',DK,w=3.5)+L('M-20,22 L-20,38 M8,22 L8,38 M34,22 L34,38',3)
def porter(c,t,legs,head=0,hd=(176,14),open_=0):
    cx,cy=c; at=lambda x,y:(lambda r:(cx+r[0],cy+r[1]))(rot(x,y,t))
    def lg(x,y,f,b): return limb(at(x,y),f[:2],104,104,b,q_up(),q_lo(),q_ft(),f[2] if len(f)>2 else 0)
    nb,nf,fb,ff=legs
    return lg(-104,16,fb,-1)+lg(134,18,ff,1)+G(part(q_head()),*at(*hd),t+head)+G(part(q_body(open_)),cx,cy,t)+G(part(q_rail()),*at(-16,-78),t)+lg(-132,20,nb,-1)+lg(104,22,nf,1)

# ---- sheets
READY=dict(t=14,h=4,bt=(36,2),ft=(-38,44),bf=20,ba=(-50,-84),hs='fist',ja=(36,-62),sw=34,sc=(-14,150,.6),fist=1,heat=.6,mood='hard')
VAULT=dict(air=1,t=10,h=-14,bt=(-30,84),ft=(-84,104),bf=60,ff=20,ba=(70,-50),hs='open',ja=(-186,6),sw=40,sc=(-30,190,.3),heat=1,mood='hard')
PUNCH=dict(t=34,h=8,bt=(48,4),ft=(-58,62),bf=34,ba=(72,-34),hs='fist',ja=(-84,-6),sw=96,sc=(12,230,.2),fist=1,heat=1,mood='hard')
def kid(x,y,flip=1,size=1,**k):
    return f'<g transform="translate({x},{y}) scale({flip*size},{size})">{'<g transform="scale(1.4)">'+part(boy(0,0 if k.get('air') else 250/1.4,1/1.4,**k))+'</g>'}</g>'
def flat(s,x,y,sc):                          # one-colour silhouette for the readability check
    return f'<g transform="translate({x},{y}) scale({sc})" filter="url(#sil)">{s}</g>'
def sheet(name,cells,cols,cw,ch,out,sil=None):
    rows=math.ceil(len(cells)/cols); W_,H_=cw*cols,ch*rows+(330 if sil else 0)
    s=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W_} {H_}" width="{W_}" height="{H_}"><defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5f8199"/><stop offset="1" stop-color="#b9cdd9"/></linearGradient><filter id="sil"><feColorMatrix values="0 0 0 0 .1  0 0 0 0 .14  0 0 0 0 .22  0 0 0 1 0"/></filter></defs>'
    for i,(cap,ox,art) in enumerate(cells):
        x,y=(i%cols)*cw,(i//cols)*ch; g=ch-120
        s+=f'<clipPath id="k{i}"><rect x="{x}" y="{y}" width="{cw}" height="{ch}"/></clipPath><g clip-path="url(#k{i})"><rect x="{x}" y="{y}" width="{cw}" height="{ch}" fill="url(#s)"/><rect x="{x}" y="{y+g-14}" width="{cw}" height="{ch}" fill="#e9f0f5"/><g transform="translate({x+ox},{y+g})">{art}</g></g>'
        s+=f'<text x="{x+34}" y="{y+ch-34}" font-family="sans-serif" font-size="34" fill="#1b2735">{cap}</text>'
    if sil: s+=f'<rect y="{ch*rows}" width="{W_}" height="330" fill="#dfe8ee"/>'+''.join(flat(a,x,ch*rows+290,.27) for x,a in sil)
    f=Path(out)/f'{name}.svg'; f.write_text(s+'</svg>'); subprocess.run(['rsvg-convert','--unlimited',str(f),'-o',str(f.with_suffix('.png'))],check=True); f.unlink()
def shadow(x,w): return f'<ellipse cx="{x}" cy="6" rx="{w}" ry="15" fill="#5f7d98" opacity=".5"/>'
G0=-36
M1=matron((0,-352),2,0,(-46,G0),(48,G0),(118,-286,2),-70,(-46,-24),sw=22)
M2=matron((-20,-500),34,20,(-70,-270),(110,-360),(-36,-820,-62),200,90,sw=120,nfa=50,ffa=18)
M3=matron((-40,-236),44,-6,(-230,-40),(130,G0),(270,-128,99,-1),225,150,sw=80,nfa=14)
M4=matron((-30,-290),30,-8,(-226,-42),(140,G0),(230,-420,-94),-120,20,sw=96,nfa=16)
M5=matron((0,-338),-34,24,(0,G0),(318,-430),(-150,-560,-48),70,None,sw=70,torn=1,ffa=-72)+''
M6=matron((0,-344),12,14,(-56,G0),(54,G0),(128,-286,0),-90,-20,sw=16)
taps=L('M150,0 Q176,-34 206,0 M158,2 Q196,-70 246,2',5,'#c2203a')
P1=porter((0,-232),-2,[(-150,-38),(100,-38),(-86,-38),(160,-38)],head=4)
P2=porter((0,-206),7,[(-270,-60,34),(30,-52,30),(-190,-86,44),(262,-88,-24)],head=16,hd=(178,24))
P3=porter((0,-274),32,[(-330,-420,120),(110,-38),(-300,-330,110),(170,-38)],head=-10,hd=(172,26))
P4=porter((0,-196),-6,[(-180,-38),(120,-38),(-90,-38),(190,-38)],head=24,hd=(172,30),open_=1)
P1_,P2_,P3_,P4_=(f'<g transform="scale(1.15)">{p}</g>' for p in(P1,P2,P3,P4))
def export():
    '''Writes Matron's game parts next to the others and adds them to parts.json.'''
    OUT=Path(__file__).parent.parent/'parts'; meta=json.loads((OUT/'parts.json').read_text())
    ps={'thigh':mt_thigh(),'shin':mt_shin(),'foot':mt_foot(),'hand':mt_hand(),'grip':mt_grip(),'crook_h':crook_h(),'crook_a':crook_a(),'crook_b':crook_b()}
    for t,x in((0,''),(1,'_torn')): ps.update({'torso'+x:mt_torso(t),'up'+x:mt_up(t),'fore'+x:mt_fore(t),'skirt_b'+x:skirt(24,t,1),'skirt_f'+x:skirt(20,t,0)})
    for n,s in ps.items():
        im=Image.open(io.BytesIO(base64.b64decode(part(s).split('base64,')[1].split('"')[0]))); x,y=[float(v) for v in re.findall(r' [xy]="([-\d.]+)"',part(s))[:2]]
        im.save(OUT/f'm_{n}.png'); meta['m_'+n]=[x,y]
    (OUT/'parts.json').write_text(json.dumps(meta))
if __name__=='__main__' and sys.argv[1]=='--export': export()
elif __name__=='__main__':
    out=sys.argv[1]
    sheet('matron',[('Calm. One hand behind the back.',400,shadow(0,130)+M1+shadow(460,90)+kid(460,-250,-1,**READY)),('Leaping slam',600,shadow(20,150)+M2),('Low sweep: hooks the ankle',400,shadow(-30,260)+M3),
      ('Long thrust with the iron foot',500,shadow(-30,240)+M4),('Two taps, then the red attack',460,shadow(0,130)+M6+taps),('Second phase: coat torn, spinning kick',620,shadow(0,110)+M5)],3,1150,1220,out,[(250,M1),(820,M2),(1330,M3),(2020,M4),(2570,M6),(3080,M5)])
    sheet('porter',[('Side enemy: Porter',380,shadow(0,230)+P1_+shadow(600,90)+kid(600,-250,-1,**READY)),('Ram charge, handles first',520,shadow(0,270)+P2_),('Bucks him off',620,shadow(60,190)+P3_+kid(-330,-640,1,1,**VAULT)),('Weak spot open at the back',640,shadow(0,240)+P4_+shadow(-440,90)+kid(-440,-250,1,**PUNCH))],2,1150,1150,out,[(280,P1_),(840,P2_),(1420,P3_),(1980,P4_)])
