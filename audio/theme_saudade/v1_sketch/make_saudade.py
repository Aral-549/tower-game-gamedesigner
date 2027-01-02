"""Saudade: slow synth opening theme. Pure numpy. Run: python3 make_saudade.py"""
import numpy as np, wave, subprocess
SR=44100; BPM=68; BEAT=60/BPM; BARS=16
N=int(SR*BEAT*4*BARS); rng=np.random.default_rng(7)
t_all=np.arange(N)/SR
def hz(m): return 440*2**((m-69)/12)
def env(n,a,r):
    e=np.ones(n); na=min(int(a*SR),n); nr=min(int(r*SR),n)
    e[:na]=np.linspace(0,1,na); e[-nr:]*=np.linspace(1,0,nr); return e
def add(buf,start,sig):
    s=int(start*SR); e=min(N,s+len(sig)); buf[s:e]+=sig[:e-s]
    w=s+len(sig)-N                      # wrap tail so loop is seamless
    if w>0: buf[:w]+=sig[len(sig)-w:]
def lp(x,fc):  # one-pole lowpass
    a=np.exp(-2*np.pi*fc/SR); y=np.empty_like(x); p=0.0
    for i in range(len(x)): p=(1-a)*x[i]+a*p; y[i]=p
    return y
# Am9 | Fmaj7 | Cmaj7 | Gsus2 (4 bars each x2 loops of 8 bars... 16 bars = 4 cycles)
chords=[([57,60,64,67,71],33),([53,57,60,64,67],29),([55,59,64,67,71],24),([50,55,57,62,69],31)]
pad=np.zeros(N); bass=np.zeros(N); lead=np.zeros(N)
for b in range(BARS):
    notes,root=chords[b%4]; st=b*4*BEAT; d=4*BEAT+1.5; n=int(d*SR); t=np.arange(n)/SR
    for m in notes:
        s=sum(np.sin(2*np.pi*hz(m)*(1+c)*t+rng.random()*6) for c in(-.004,0,.004))
        s+=0.3*sum(np.sin(2*np.pi*hz(m)*2*(1+c)*t) for c in(-.003,.003))
        add(pad,st,s*env(n,1.2,1.5)*0.05*(1+0.15*np.sin(2*np.pi*.15*t+m)))
    for k in(0,1.5,2.5):  # bass pulse
        nn=int(1.4*SR); tt=np.arange(nn)/SR
        add(bass,st+k*BEAT,np.sin(2*np.pi*hz(root)*tt)*env(nn,.02,.9)*0.32*np.exp(-tt*1.2))
# melody: (bar, beat, midi, beats)
mel=[(0,0,76,2),(0,2,72,1),(0,3,74,1),(1,0,72,3),(2,1,71,1),(2,2,72,2),(3,0,69,3),
     (4,0,76,2),(4,2,79,1),(4,3,77,1),(5,0,76,2),(5,2,72,2),(6,0,74,1.5),(6,2,71,1),(6,3,67,1),(7,0,69,4),
     (8,0,72,2),(8,2,76,2),(9,0,77,2),(9,2,76,1),(9,3,72,1),(10,0,74,3),(11,0,71,2),(11,2,74,2),
     (12,0,76,1.5),(12,2,79,2),(13,0,77,2),(13,2,76,2),(14,0,74,2),(14,2,71,1),(14,3,74,1),(15,0,69,3)]
for bar,bt,m,ln in mel:
    d=ln*BEAT+0.8; n=int(d*SR); t=np.arange(n)/SR
    vib=np.sin(2*np.pi*5*t)*0.004*np.minimum(t,1)
    s=np.sin(2*np.pi*hz(m)*t*(1+vib))+0.25*np.sin(2*np.pi*hz(m)*2*t)+0.1*np.sin(2*np.pi*hz(m)*3*t)
    add(lead,(bar*4+bt)*BEAT,s*env(n,.05,.8)*0.11)
# delay on lead
for i,g in enumerate([.4,.25,.15],1):
    sh=int(BEAT*0.75*i*SR); lead=lead+g*np.roll(lead,sh)
# reverb (noise IR, circular convolution keeps loop seamless)
irn=int(2.6*SR); ir=rng.standard_normal(irn)*np.exp(-np.arange(irn)/SR*2.2); ir=lp(ir,3500)
ir[0]=0; ir/=np.abs(ir).sum()/6
def rev(x): return np.fft.irfft(np.fft.rfft(x)*np.fft.rfft(ir,N),N)
synth=pad+bass+lead
mix=synth+0.55*rev(pad+lead)
# rain + distant traffic hum + faint crackle
rain=lp(rng.standard_normal(N),9000)-lp(rng.standard_normal(N),1500)
rain*=0.05*(1+0.3*np.sin(2*np.pi*t_all/(N/SR)*3))
hum=np.sin(2*np.pi*55*t_all)*0.012*(1+np.sin(2*np.pi*t_all/(N/SR)*2))
crk=(rng.random(N)>0.9996)*rng.standard_normal(N)*0.05
L=mix+rain+hum+crk; R=mix+np.roll(rain,2000)+hum+np.roll(crk,300)
st=np.stack([L,R],1); st/=np.abs(st).max()/0.89
pcm=(st*32767).astype('<i2')
with wave.open('saudade.wav','wb') as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
subprocess.run(['ffmpeg','-y','-loglevel','error','-i','saudade.wav','-c:a','libvorbis','-q:a','5','saudade.ogg'],check=True)
print('seconds',N/SR)
