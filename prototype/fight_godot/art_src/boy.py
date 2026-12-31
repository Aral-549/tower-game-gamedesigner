"""Jointed cut-out boy: every part is drawn around its own joint, poses are joint angles."""
import math, itertools, subprocess
INK='#10141d'; COAT='#3b4a58'; COATS='#26323f'; COATL='#5b6f7d'; UNDER='#1c2430'
PANT='#2a2f40'; PANTS='#1b1f2d'; BOOT='#4a3b36'; BOOTS='#2d2424'
SKIN='#e9bd9f'; SKINS='#b9806f'; HAIR='#1d1b29'; HAIRL='#4b4a68'
SCARF='#8f2f33'; SCARFS='#5f1d28'
MET='#7d8890'; METS='#4b5560'; RUST='#8a5238'; RUSTS='#5a3228'; HOT='#ff8a1f'; HOTL='#ffe1a0'
ids=itertools.count()
def P(d,fill,sh=None,shc=None,hi=None,hic=None,w=4):
    i=next(ids); s=f'<path d="{d}" fill="{fill}"/>'
    if sh or hi:
        s+=f'<clipPath id="c{i}"><path d="{d}"/></clipPath><g clip-path="url(#c{i})">'
        if sh: s+=f'<path d="{sh}" fill="{shc}"/>'
        if hi: s+=f'<path d="{hi}" fill="{hic}"/>'
        s+='</g>'
    return s+f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
def L(d,w=2.5,c=INK): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def C(x,y,r,f,w=3): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" stroke="{INK}" stroke-width="{w}"/>'
def G(s,x=0,y=0,a=0): return f'<g transform="translate({x:.1f},{y:.1f}) rotate({a:.1f})">{s}</g>'
def rot(x,y,a):
    a=math.radians(a); return x*math.cos(a)-y*math.sin(a), x*math.sin(a)+y*math.cos(a)

def jup():
    s=P('M-13,10 L13,10 L12,104 L-12,104 Z',METS)+L('M-20,16 L-15,100',8)+L('M-20,16 L-15,100',4,'#a8652f')+P('M4,18 L18,18 L16,66 L6,66 Z',MET,w=3)+L('M11,66 L9,98',5,'#c4ccd0')
    s+=P('M-42,14 Q-46,-34 0,-42 Q46,-36 42,12 Q22,26 0,24 Q-22,26 -42,14 Z',RUST,'M-60,-50 L-14,-50 Q-22,-8 2,30 L-60,40 Z',RUSTS,'M12,-36 Q32,-32 36,-6 L28,-8 Q24,-26 8,-30 Z','#c98a5c')
    return s+''.join(C(x,y,3.5,INK,0) for x,y in((-28,8),(0,14),(28,7)))
def jfo(heat):
    s=P('M-24,-2 L22,-2 Q38,26 36,72 L28,122 L-28,122 L-38,72 Q-40,26 -24,-2 Z',MET,'M-60,-10 L-12,-10 Q-22,60 -8,130 L-60,130 Z',METS,'M27,14 Q34,40 31,76 L25,76 Q28,44 22,16 Z','#c3ccd0')
    s+=P('M-37,78 L37,78 L33,98 L-34,98 Z',RUST,'M-60,70 L-10,70 L-10,110 L-60,110 Z',RUSTS,w=3)
    s+=P('M-12,20 L16,20 L18,68 L-14,68 Z',HOT,hi=f'M-4,26 L9,26 L10,{40+22*heat:.0f} L-5,{40+22*heat:.0f} Z',hic=HOTL)+L('M-13,32 L16,32 M-13,44 L17,44 M-13,56 L18,56',4)
    s+=L('M-30,20 Q-56,44 -34,84',9)+L('M-30,20 Q-56,44 -34,84',4.5,'#a8652f')
    return s+C(0,-2,25,MET)+C(0,-2,14,RUST)+C(0,-2,5,INK,0)
def jhand(fist):
    s=P('M-26,-6 L26,-6 L30,24 L-30,24 Z',METS)
    if fist: 
        s+=P('M-32,14 L32,14 Q40,40 28,58 L-26,58 Q-40,40 -32,14 Z',MET,'M-60,0 L-8,0 L-12,70 L-60,70 Z',METS)+L('M-13,34 L-13,57 M4,34 L4,58 M20,32 L20,57 M-32,33 L34,33',3)
        s+=P('M30,8 Q46,18 38,38 L14,42 L12,28 L24,24 Z',RUST,w=3)
    else:
        for x,a in((-20,10),(0,2),(19,-8)): s+=G(P('M-9,-2 L9,-2 L8,28 L-8,28 Z',MET,'M-9,-4 L-2,-4 L-2,40 L-9,40 Z',METS,w=3)+G(P('M-8,-2 L8,-2 L3,30 L-6,24 Z',RUST,w=3),0,28,14),x,22,a)
        s+=G(P('M-8,0 L8,0 L4,34 L-8,28 Z',RUST,w=3),28,8,-34)
    return s


# Palette: hues step by the golden angle from the arm's orange; lightness uses Fibonacci numbers.
import colorsys
def F(n,sat,l):
    r=colorsys.hls_to_rgb(((28+n*137.508)%360)/360,l/100,sat/100); return '#'+''.join(f'{round(v*255):02x}' for v in r)
HOT=F(0,100,55); HOTL=F(0,100,89); RUST=F(0,45,34); RUSTS=F(0,45,21)
NEO=F(1,85,55); NEOD=F(1,75,34)
CABLE=F(2,75,55); PANT=F(2,34,21); PANTS=F(2,38,13); POCK=F(2,28,34)
PINK=F(3,85,55)
JK=F(4,42,21); JKS=F(4,46,13); JKL=F(4,34,34); STR=F(4,40,8); UNDER=F(4,30,13); GREY=F(4,16,55); MET=F(4,12,55); METS=F(4,16,34)
HAIR=F(4,34,13); HAIRL=F(4,34,34); BOOT=STR
def neon(d,w=3.5,c=NEO): return L(d,w+4,INK)+L(d,w,c)
def thigh(): return (P('M-29,-12 Q0,-26 29,-10 Q32,50 20,122 Q0,132 -19,122 Q-32,50 -29,-12 Z',PANT,'M-40,-30 L-4,-30 Q-10,50 -2,140 L-40,140 Z',PANTS)
    +P('M-29,36 L29,34 L28,46 L-29,48 Z',STR,w=2)+P('M-16,50 L18,48 L18,86 L-14,88 Z',POCK,'M-20,40 L-4,40 L-4,95 L-20,95 Z',PANT,w=3)+L('M-15,60 L18,58',2.5)+P('M10,30 L22,30 L22,50 L10,50 Z',GREY,w=2.5))
def shin(): return (P('M-20,-8 Q0,-18 20,-6 Q20,40 15,84 L-16,84 Q-26,36 -20,-8 Z',PANT,'M-40,-20 L-3,-20 Q-10,40 -2,100 L-40,100 Z',PANTS)
    +P('M-10,-20 L18,-20 L27,-2 L20,20 L-4,18 L-14,-2 Z',MET,'M-20,-30 L2,-30 L0,30 L-20,30 Z',METS,w=3)
    +P('M-23,42 L20,38 L22,70 L20,118 L-20,118 L-22,70 Z',JK,'M-40,30 L-4,30 L-2,130 L-40,130 Z',JKS)+P('M-24,54 L22,50 L22,62 L-23,66 Z',GREY,w=2.5)+P('M-23,84 L22,80 L21,92 L-22,96 Z',GREY,w=2.5)+neon('M9,68 L9,78',3))
def foot(): return (P('M-24,-16 L20,-16 Q28,-4 46,2 Q60,8 60,20 L-26,20 Q-30,2 -24,-16 Z',JK,'M-40,4 L10,2 L60,14 L60,40 L-40,40 Z',JKS)
    +P('M24,2 L46,2 Q60,8 60,20 L30,20 Z',MET,w=3)+P('M-30,16 L62,16 L60,31 L24,31 L20,26 L4,26 L0,31 L-30,31 Z','#e4e8ee',w=3)+L('M-24,21 L54,21',4,NEO))
def torso():
    s=P('M-32,8 L-36,-60 L34,-60 L31,8 Z',UNDER,'M-60,-70 L-8,-70 L-8,20 L-60,20 Z',STR)+L('M4,-40 L30,-40 M4,-30 L30,-30 M4,-20 L30,-20',2,JKL)
    s+=P('M-40,-34 Q-50,-70 -46,-116 Q-34,-144 0,-146 Q32,-142 40,-116 Q46,-76 38,-38 Q0,-28 -40,-34 Z',JK,'M-60,-160 L-14,-160 Q-22,-90 4,-26 L-60,-20 Z',JKS,'M32,-140 L50,-140 L48,-30 L32,-30 Q38,-80 28,-124 Z',JKL)
    s+=P('M-42,-48 Q0,-40 41,-50 L38,-36 Q0,-27 -40,-33 Z',STR,w=3)+neon('M22,-126 Q32,-90 26,-52')
    s+=P('M-30,-130 L-16,-138 L34,-66 L28,-54 Z',STR,w=3)+P('M4,-100 L16,-108 L26,-92 L14,-84 Z',GREY,w=3)
    s+=P('M-37,-12 L33,-12 L33,4 L-37,4 Z',STR,w=3)+P('M10,-15 L28,-15 L28,7 L10,7 Z',GREY,w=3)+L('M15,-4 L23,-4',3,PINK)
    return s
def tail(sw,ln=150):
    b=-sw; f=lambda x,y,k:f'{x+b*k:.0f},{y-abs(sw)*k*.32:.0f}'
    return P(f'M6,-6 L-36,-6 Q{f(-46,ln*.5,.4)} {f(-58,ln+6,1)} L{f(-26,ln-14,.9)} Q{f(-10,ln*.5,.3)} 6,-6 Z',JKS)+neon(f'M{f(-52,ln-8,.97)} L{f(-28,ln-24,.87)}',3)
def panel(sw,ln=112):
    return (P(f'M-37,-6 L-2,-6 Q{2-sw*.2:.0f},{ln*.4:.0f} {-8-sw*.5:.0f},{ln*.72:.0f} L{-46-sw*.65:.0f},{ln*.86:.0f} Q{-44-sw*.3:.0f},{ln*.4:.0f} -37,-6 Z',JK,f'M-80,-10 L-24,-10 L{-30-sw*.6:.0f},{ln+20} L-160,{ln+20} Z',JKS)
      +G(P('M-14,0 L14,0 L16,34 L-14,36 Z',POCK,'M-20,-4 L-2,-4 L-2,40 L-20,40 Z',PANT,w=3)+P('M-16,-2 L16,-2 L15,10 L-15,12 Z',STR,w=2.5)+L('M-4,22 L8,21',3,PINK),-18,10,sw*.2))
def scarfwrap(): return (P('M-36,10 L-40,-30 Q-34,-38 -24,-32 Q4,-20 34,-30 Q44,-30 43,-18 L38,4 Q10,18 -36,10 Z',JK,'M-60,-50 L-16,-50 L-12,30 L-60,30 Z',JKS,'M30,-40 L50,-40 L46,10 L28,10 Z',JKL)
    +neon('M-32,-21 Q4,-8 36,-18')+L('M20,-6 L19,8',3,GREY))
def scarftail(a,ln,wv):
    pts=[(-ln*k/8, math.sin(k/8*5.2+wv)*18*k/8) for k in range(9)]
    d='M'+' L'.join(f'{x:.0f},{y-8:.0f}' for x,y in pts)+' L'+' L'.join(f'{x:.0f},{y+8:.0f}' for x,y in reversed(pts))+' Z'
    x,y=pts[-1]
    return G(P(d,STR,w=3)+L('M'+' L'.join(f'{x:.0f},{y:.0f}' for x,y in pts),2.5,CABLE)+P(f'M{x-12:.0f},{y-11:.0f} h16 v22 h-16 Z',GREY,w=3),-24,0,a)
def armup(): return P('M-24,-14 Q0,-28 24,-14 Q30,36 18,88 L-17,88 Q-30,40 -24,-14 Z',JK,'M-40,-30 L-4,-30 L-2,100 L-40,100 Z',JKS)+P('M-26,34 L27,32 L25,46 L-25,48 Z',STR,w=2.5)+L('M-18,41 L18,39',3.5,NEO)
def head(mood='calm',hair='A'):
    s=P('M-16,8 L-14,-26 L16,-26 L15,8 Z',SKINS)
    s+=P('M-26,-88 Q10,-112 34,-84 Q37,-70 35,-62 L45,-43 Q46,-39 38,-38 L39,-31 L36,-27 Q37,-15 27,-10 Q8,-10 -10,-30 Z',SKIN,'M-40,-100 L10,-100 L2,-60 L8,-34 L30,-18 L38,-22 L30,0 L-40,0 Z',SKINS)
    s+=P('M26,-86 Q18,-112 -8,-112 Q-44,-108 -46,-70 Q-46,-42 -30,-24 L-14,-20 L-12,-40 L-8,-62 L6,-60 L10,-78 Z',JKL,'M-60,-60 L-20,-60 L-10,-10 L-60,-10 Z',JK,w=3.5)
    s+=neon('M-36,-50 L-28,-50 L-24,-42',2)
    s+='<path d="M17,-58 Q26,-64 34,-57 L32,-46 Q25,-43 20,-47 Z" fill="#f4efe8"/>'+f'<path d="M24,-60 Q33,-60 33,-54 L31,-46 Q26,-45 25,-49 Z" fill="{NEOD}"/>'+'<path d="M28,-58 L32,-57 L30,-48 L28,-48 Z" fill="#07151a"/><circle cx="27.500" cy="-56" r="2" fill="#fff"/>'
    s+=L('M14,-56 Q24,-65 36,-57',5)+L('M20,-45 L29,-43',2)
    s+=L('M16,-70 L36,-65' if mood!='calm' else 'M15,-71 Q26,-76 36,-70',4)+L('M27,-24 L37,-28' if mood!='calm' else 'M29,-26 L37,-27',2.6)
    s+=L('M12,-38 L24,-36 L28,-30',1.8,'#8a4f4a')
    s+=P('M-20,-58 L-4,-60 L0,-48 L-6,-34 L-18,-34 L-24,-46 Z',MET,'M-30,-60 L-14,-60 L-14,-30 L-30,-30 Z',METS,w=3)+C(-11,-47,5.5,NEO,2.5)+L('M-14,-34 Q-20,-18 -14,0',5)+L('M-14,-34 Q-20,-18 -14,0',2,CABLE)
    # layered back shards, then the long cut fringe in front
    s+=P('M-34,-116 L-66,-122 L-54,-108 L-80,-100 L-58,-92 L-76,-74 L-54,-78 L-60,-58 L-40,-70 L-10,-84 L0,-110 Z',HAIR,'M-90,-130 L-58,-126 L-50,-100 L-52,-50 L-90,-50 Z',NEOD)
    s+=P('M-44,-84 Q-50,-126 -14,-138 L-20,-128 Q22,-146 48,-116 Q62,-98 60,-66 L50,-30 L48,-66 L41,-50 L38,-72 L30,-62 L26,-76 L17,-64 L12,-78 L6,-62 L4,-34 L-6,-62 L-12,-80 L-24,-74 L-28,-84 Z',HAIR,
        'M2,-66 L70,-84 L70,-20 L-4,-20 Z',NEOD,'M-34,-108 L-8,-124 L24,-122 L42,-104 L30,-106 L24,-98 L14,-108 L4,-98 L-6,-108 L-18,-96 L-22,-104 Z',HAIRL)
    s+=L('M56,-84 L51,-46',3.5,NEO)+L('M44,-96 L41,-62 M30,-92 L27,-76 M14,-92 L12,-78',2.2)+neon('M-30,-92 L-12,-100 L0,-92',2,PINK)
    return s
def armfo(): return (P('M-14,0 Q0,-6 15,0 Q18,26 12,70 L-11,70 Q-18,26 -14,0 Z',SKIN,'M-30,-10 L-4,-10 Q-8,30 -2,80 L-30,80 Z',SKINS)
    +P('M-21,-12 Q0,-22 21,-12 L20,16 L-20,18 Z',JK,'M-40,-20 L-4,-20 L-2,30 L-40,30 Z',JKS)+L('M-19,10 L19,8',2.5)
    +P('M-14,46 L14,43 L13,66 L-12,67 Z','#e6e0d4',w=3)+L('M-13,55 L14,50 M-12,62 L13,57',2,'#a89f92'))
def fing(d,w=7.5): return L(d,w+6)+L(d,w,SKIN)
def hand(k='open'):
    pal=lambda d:P(d,SKIN,'M-30,-10 L-5,-10 L-4,50 L-30,50 Z',SKINS,w=3)
    if k=='fist':
        s=pal('M-13,-4 L13,-4 Q24,8 21,24 Q16,36 0,36 Q-16,35 -18,20 Q-18,6 -13,-4 Z')
        s+=L('M-10,34 L-9,20 M0,36 L1,21 M10,34 L11,21',2.5)+fing('M13,4 Q22,12 8,17',7)
    elif k=='tap':
        s=''.join(fing(d) for d in('M-9,18 Q-9,34 -2,44','M-2,18 Q0,36 6,48','M5,18 Q9,34 14,46','M11,16 Q17,28 21,38'))
        s+=pal('M-13,-4 L12,-4 Q18,8 16,20 Q2,28 -14,21 Q-17,8 -13,-4 Z')+fing('M11,3 Q24,8 27,20')
    else:
        s=''.join(fing(d) for d in('M-10,18 Q-13,30 -8,40','M-3,18 Q-5,34 0,46','M4,18 Q4,34 8,46','M11,16 Q13,28 16,38'))
        s+=pal('M-13,-4 L12,-4 Q18,8 16,20 Q2,28 -14,21 Q-17,8 -13,-4 Z')+fing('M11,3 Q24,12 23,26')
    return f'<g transform="scale(1.12)">{s}</g>'

N=dict(air=0,hs='open',hair='A',t=11,h=8,bt=(14,6),ft=(-12,14),bf=0,ff=0,ba=(44,-16),ja=(-12,-24),sw=16,sc=(-62,90,0),fist=0,heat=.2,mood='calm',front=0)
def boy(gx,gy,size=1,flat=None,**kw):
    p={**N,**kw}; T=p['t']
    def leg(a,b,f):
        x,y=rot(0,118,a); x2,y2=rot(0,112,b+a); k=(x+x2,y+y2)
        fy=max(rot(px,31,f)[1] for px in(-24,56))
        return G(thigh(),0,0,a)+G(shin(),x,y,a+b)+G(foot(),k[0],k[1],f), k[1]+fy
    B,yb=leg(*p['bt'],p['bf']); F,yf=leg(*p['ft'],p['ff']); hy=0 if p['air'] else -max(yb,yf)
    def tp(x,y): return rot(x,y,T)
    sx,sy=tp(16,-122); a,b=p['ba']; ex,ey=rot(0,80,a); hx,hyy=rot(0,68,a+b)
    up=G(armup(),sx,sy,a); fo=G(armfo(),sx+ex,sy+ey,a+b)+G(hand(p['hs']),sx+ex+hx,sy+ey+hyy,a+b)
    jx,jy=tp(-14,-116); a,b=p['ja']; ex,ey=rot(0,106,a); hx,hyy=rot(0,122,a+b)
    J=G(jup(),jx,jy,a)+G(jhand(p['fist']),jx+ex+hx,jy+ey+hyy,a+b)+G(jfo(p['heat']),jx+ex,jy+ey,a+b)
    nx,ny=tp(2,-140); a,ln,wv=p['sc']
    s=G(scarftail(a+12,ln*.8,wv+1.5)+scarftail(a,ln,wv),nx,ny)
    if not p['front']: s+=up+fo
    s+=G(tail(p['sw']),0,0,T*.4)+B+F+G(panel(p['sw']),0,0,T*.4+p['ft'][0]*.25)+G(torso(),0,0,T)+G(head(p['mood'],p['hair']),nx,ny,p['h'])+G(scarfwrap(),nx,ny,T*.6)+J
    if p['front']: s+=up+fo
    if flat:
        import re; s=re.sub(r'(fill|stroke)="#[0-9a-fA-F]{3,6}"',lambda m:f'{m[1]}="{flat}"',s)
    return f'<g transform="translate({gx},{gy}) scale({size}) translate(0,{hy:.1f})">{s}</g>'
def moth(x,y,sc=1,flap=0):
    w=P('M0,0 Q-20,-46 -70,-52 Q-84,-30 -66,-14 L-74,-4 Q-50,14 0,8 Z',METS,'M-90,-20 L0,-6 L0,30 L-90,30 Z','#343d48')+L('M-6,-2 L-62,-40 M-6,2 L-62,-14',2.5)
    n=P('M0,0 Q-8,-56 -56,-74 Q-78,-56 -64,-34 L-76,-24 Q-52,0 0,10 Z',RUST,'M-90,-40 L0,-4 L0,30 L-90,20 Z',RUSTS)+L('M-4,-4 L-54,-60 M-6,0 L-62,-32',2.5)
    s=G(w,4,-14,30+flap)+P('M-24,-12 Q-40,8 -30,26 Q-14,20 -8,10 Z',MET,w=3)+C(0,0,27,MET,4)+'<path d="M-20,-16 A26,26 0 0 0 14,21 A30,30 0 0 1 -20,-16" fill="#4b5560"/>'
    s+=C(9,-1,14,HOT)+f'<path d="M9,-11 L16,-1 L9,9 L3,-1 Z" fill="{HOTL}"/>'+L('M8,-26 Q14,-46 30,-48 M0,-27 Q0,-48 12,-56',3)+G(n,-6,-12,flap)
    return G(f'<g transform="scale({sc})">{s}</g>',x,y)
