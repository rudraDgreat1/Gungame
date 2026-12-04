# Synthesises every game sound (no third-party samples, so no licences).
import numpy as np, sys
from scipy.signal import butter, lfilter
from scipy.io import wavfile
SR=44100
rng=np.random.default_rng(7)
out=sys.argv[1]
def t(d): return np.arange(int(SR*d))/SR
def noise(d): return rng.uniform(-1,1,int(SR*d))
def lp(x,f,o=2): b,a=butter(o,f/(SR/2),'low'); return lfilter(b,a,x)
def hp(x,f,o=2): b,a=butter(o,f/(SR/2),'high'); return lfilter(b,a,x)
def bp(x,f1,f2,o=2): b,a=butter(o,[f1/(SR/2),f2/(SR/2)],'band'); return lfilter(b,a,x)
def env(d,att,dec):
    tt=t(d); e=np.minimum(1,tt/max(att,1e-4))*np.exp(-np.maximum(0,tt-att)/dec); return e
def sweep(d,f0,f1,shape='exp'):
    tt=t(d); f=f0*(f1/f0)**(tt/d) if shape=='exp' else f0+(f1-f0)*tt/d
    return np.sin(2*np.pi*np.cumsum(f)/SR)
def pad(x,d): y=np.zeros(int(SR*d)); y[:min(len(x),len(y))]+=x[:len(y)]; return y
def at(base,x,sec): i=int(sec*SR); base[i:i+len(x)]+=x[:len(base)-i]; return base
def verb(x,dec=0.25,mix=0.25):
    # cheap reverb: a few decaying delayed copies, lowpassed
    y=x.copy()
    for k,dl in enumerate([0.023,0.037,0.051,0.067,0.089,0.113]):
        n=int(dl*SR); g=mix*np.exp(-dl/dec*3)*(0.9**k)
        y[n:]+=lp(x[:-n],3000)*g
    return y
def save(name,x,gain=0.9):
    x=x/ (np.max(np.abs(x))+1e-9)*gain
    fade=int(0.004*SR); x[-fade:]*=np.linspace(1,0,fade)
    wavfile.write(f"{out}/{name}.wav",SR,(x*32767).astype(np.int16))

def gunshot(d=0.45,crack=2400,body=110,tail=0.18,big=False):
    x=np.zeros(int(SR*d))
    n=noise(d)
    cr=bp(n,crack*0.5,min(crack*2.5,20000))*env(d,0.0005,0.012)*1.2
    bd=lp(n,1800)*env(d,0.001,0.05 if not big else 0.09)*1.3
    th=sweep(d,body*2.2,body*0.45)*env(d,0.001,0.06 if not big else 0.11)*(1.0 if not big else 1.5)
    tl=lp(n,900)*env(d,0.01,tail)*0.35
    x=cr+bd+th+tl
    x=np.tanh(x*2.2)
    return verb(x,0.3,0.3)
save("shot",gunshot(),0.8)
save("shot_big",gunshot(0.7,1500,70,0.3,True),0.9)
# hit: punchy thud with a slap
d=0.18; n=noise(d)
save("hit", lp(n,1200)*env(d,0.001,0.025)+sweep(d,260,90)*env(d,0.001,0.04)*0.8+bp(n,2500,6000)*env(d,0.0005,0.006)*0.6,0.75)
# hurt: heavier, lower, a little crunchy
d=0.3; n=noise(d)
save("hurt", np.tanh(3*(lp(n,700)*env(d,0.001,0.05)+sweep(d,160,55)*env(d,0.002,0.08))),0.8)
# block: shield ping
d=0.35
save("block",(np.sin(2*np.pi*1850*t(d))+0.6*np.sin(2*np.pi*2790*t(d))+0.3*np.sin(2*np.pi*4100*t(d)))*env(d,0.001,0.07),0.5)
# empty: dry click
d=0.08; n=noise(d)
save("empty", bp(n,2000,7000)*env(d,0.0003,0.004)+np.sin(2*np.pi*900*t(d))*env(d,0.0005,0.01)*0.4,0.6)
# reload: mag out click + slide, mag in clack, bolt rack (1.4 s)
d=1.4; x=np.zeros(int(SR*d))
def clk(f1,f2,dec,g=1.0,dd=0.12):
    nn=noise(dd); return (bp(nn,f1,f2)*env(dd,0.0004,dec)+np.sin(2*np.pi*(f1*0.6)*t(dd))*env(dd,0.0005,dec*1.5)*0.3)*g
at(x,clk(1500,5000,0.008),0.05)
at(x,lp(noise(0.18),2500)*env(0.18,0.03,0.05)*0.25,0.08)
at(x,clk(800,3500,0.012,1.2),0.72)
at(x,clk(1200,4500,0.006,0.8),0.76)
at(x,lp(noise(0.12),3000)*env(0.12,0.02,0.03)*0.3,1.08)
at(x,clk(1000,5000,0.01,1.1),1.2)
save("reload",verb(x,0.15,0.15),0.6)
# dash: whoosh
d=0.28; n=noise(d); e=np.sin(np.pi*np.clip(t(d)/d,0,1))**1.5
f=np.linspace(600,2400,len(n))
w=np.zeros_like(n)
for i in range(0,len(n),512):
    seg=n[i:i+512]; w[i:i+512]=bp(seg,f[i]*0.6,f[i]*1.6,1)
save("dash",lp(n,1600)*e*0.6+w*e,0.55)
# portal: whoosh + rising tone
d=0.5
save("portal",lp(noise(d),2000)*np.sin(np.pi*t(d)/d)*0.5+sweep(d,300,1200)*env(d,0.05,0.15)*0.5,0.5)
# kill: bright two-note chime
d=0.6; x=np.zeros(int(SR*d))
def bell(f,dd,dec): tt=t(dd); return (np.sin(2*np.pi*f*tt)+0.4*np.sin(2*np.pi*f*2.01*tt)+0.15*np.sin(2*np.pi*f*3.02*tt))*env(dd,0.002,dec)
at(x,bell(988,0.5,0.12),0); at(x,bell(1480,0.5,0.18),0.07)
save("kill",verb(x,0.3,0.25),0.55)
# death: low thump + rumble
d=0.8; n=noise(d)
save("death",sweep(d,140,35)*env(d,0.002,0.18)+lp(n,400)*env(d,0.005,0.2)*0.7,0.85)
# pickup: quick rising arpeggio
d=0.45; x=np.zeros(int(SR*d))
for i,f in enumerate([660,880,1320]):
    at(x,(np.sign(np.sin(2*np.pi*f*t(0.12)))*0.3+np.sin(2*np.pi*f*t(0.12)))*env(0.12,0.002,0.05),i*0.06)
save("pickup",lp(x,6000),0.5)
# spawn: soft shimmer when pickups appear
d=0.9; x=np.zeros(int(SR*d))
for i,f in enumerate([1320,1760,2093,2637]):
    at(x,np.sin(2*np.pi*f*t(0.5))*env(0.5,0.01,0.15)*0.6,i*0.05)
save("spawn",verb(x,0.4,0.35),0.35)
# boom: cluster explosion
d=1.0; n=noise(d)
save("boom",np.tanh(2*(lp(n,600)*env(d,0.002,0.25)*1.3+sweep(d,90,30)*env(d,0.002,0.2)+bp(n,1500,5000)*env(d,0.001,0.03)*0.6)),0.9)
# fire: ignition whoomp + crackle
d=0.9; n=noise(d); cr=np.zeros_like(n)
for _ in range(40):
    i=rng.integers(0,len(n)-400); cr[i:i+200]+=bp(noise(200/SR),2000,8000)*env(200/SR,0.0002,0.001)*rng.uniform(0.3,1)
save("fire",lp(n,900)*env(d,0.03,0.2)+cr*np.exp(-t(d)/0.5),0.6)
# vortex: falling warble
d=1.0; tt=t(d)
save("vortex",sweep(d,500,90)*(0.6+0.4*np.sin(2*np.pi*14*tt))*env(d,0.03,0.35)+lp(noise(d),500)*env(d,0.05,0.3)*0.4,0.55)
# zap: electric buzz
d=0.25; tt=t(d)
z=np.sign(np.sin(2*np.pi*120*tt))*0.5+bp(noise(d),3000,9000)*(rng.uniform(0,1,len(tt))>0.7)
save("zap",z*env(d,0.001,0.06),0.5)
# glass: car lights break
d=1.0; x=np.zeros(int(SR*d))
at(x,bp(noise(0.15),3000,12000)*env(0.15,0.0005,0.03),0)
for _ in range(14):
    f=rng.uniform(2500,6000); s=rng.uniform(0.03,0.6)
    at(x,np.sin(2*np.pi*f*t(0.15))*env(0.15,0.0005,0.02)*rng.uniform(0.15,0.5),s)
save("glass",verb(x,0.25,0.3),0.6)
# ui click
d=0.06
save("click",bp(noise(d),1500,6000)*env(d,0.0003,0.005)+np.sin(2*np.pi*1200*t(d))*env(d,0.0005,0.012)*0.5,0.45)
print("ok")

# heartbeat (low HP): "lub-dub", two soft low thumps
def thump(f, d, g):
    tt=t(d); x=np.sin(2*np.pi*f*tt*(1-0.25*tt/d))*env(d,0.004,0.07)
    return lp(x+0.25*lp(noise(d),180)*env(d,0.002,0.04),400)*g
hb=pad(np.zeros(1),0.55); hb=at(hb,thump(58,0.22,1.0),0.0); hb=at(hb,thump(52,0.2,0.7),0.17)
save('heartbeat',hb,0.95)

# ---- ability gunshots: a base shot (normal / bass-boosted Big Bore / Shotgun
# blast) plus a short layer per ability so every bullet type sounds different.
def bassboost(d=0.8):
    x=gunshot(d,1300,60,0.32,True)
    tt=t(d); sub=np.sin(2*np.pi*(48+40*np.exp(-tt/0.05))*tt)*env(d,0.002,0.22)*1.6
    return np.tanh(1.8*(x+sub))
save("shot_bass",bassboost(),0.95)
def blast(d=0.6):
    n=noise(d); x=gunshot(d,1900,90,0.22,True)
    return np.tanh(1.5*(x+lp(n,2500)*env(d,0.002,0.08)*1.2))
save("shot_shotgun",blast(),0.9)
def layer(name,x,g=0.7): save("ab_"+name,x,g)
# ricochet: metallic ping that bends down
d=0.45; tt=t(d)
layer("ricochet",np.sin(2*np.pi*(3200-1500*tt/d)*tt)*env(d,0.002,0.09)+0.4*np.sin(2*np.pi*(4700-2000*tt/d)*tt)*env(d,0.002,0.05),0.5)
# piercing: supersonic snap, very bright
d=0.2; layer("piercing",hp(noise(d),5000)*env(d,0.0003,0.01)+sweep(d,6000,2500)*env(d,0.001,0.03)*0.5,0.6)
# splitter: glassy split, two quick ticks
d=0.3; x=np.zeros(int(SR*d)); b=bell(2600,0.2,0.03); at(x,b,0.0); at(x,bell(3400,0.2,0.03),0.03)
layer("splitter",x,0.45)
# phantom: ghostly airy whoosh with long verb
d=0.6; n=noise(d); layer("phantom",verb(bp(n,900,3000)*np.sin(np.pi*t(d)/d)**2*0.8+sweep(d,700,350)*env(d,0.02,0.2)*0.3,0.5,0.6),0.45)
# boomerang: whirr (amplitude wobble)
d=0.5; tt=t(d); layer("boomerang",bp(noise(d),500,2200)*(0.5+0.5*np.sin(2*np.pi*22*tt))*env(d,0.01,0.2),0.45)
# seeker: rising lock-on chirp
d=0.3; tt=t(d); layer("seeker",np.sign(np.sin(2*np.pi*(900+2400*tt/d)*tt))*env(d,0.003,0.08)*0.5,0.35)
# long shot: sniper crack with a long echo
d=1.0; x=np.zeros(int(SR*d)); s=gunshot(0.4,3500,130,0.12)*0.7
at(x,s,0); at(x,lp(s,1500)*0.35,0.22); at(x,lp(s,1000)*0.18,0.45)
layer("long_shot",x,0.55)
# twin barrel: a second, slightly higher shot right after
d=0.5; x=np.zeros(int(SR*d)); at(x,gunshot(0.4,2800,130,0.12),0.055); layer("twin_barrel",x,0.6)
# cluster: hollow launcher thoomp
d=0.35; tt=t(d); layer("cluster",np.tanh(2*(sweep(d,180,70)*env(d,0.002,0.07)+lp(noise(d),500)*env(d,0.001,0.03))),0.7)
# frost: icy shimmer, high bells and crackle
d=0.6; x=np.zeros(int(SR*d))
for f,dl in [(2800,0),(3700,0.02),(4600,0.045),(5600,0.07)]: at(x,bell(f,0.5,0.09)*0.6,dl)
x+=hp(noise(d),6000)*env(d,0.001,0.05)*0.5
layer("frost",verb(x,0.3,0.3),0.45)
# incendiary: whoosh of flame plus sizzle
d=0.55; n=noise(d); layer("incendiary",lp(n,1400)*np.sin(np.pi*t(d)/d)*0.9+bp(n,3000,9000)*(rng.random(len(n))<0.02)*1.5*env(d,0.01,0.25),0.6)
# gravity: deep warping wobble that bends down
d=0.7; tt=t(d); layer("gravity",np.sin(2*np.pi*(260*np.exp(-tt/0.25)+50)*tt)*(0.6+0.4*np.sin(2*np.pi*9*tt))*env(d,0.01,0.25)+lp(noise(d),300)*env(d,0.01,0.2)*0.4,0.7)
# shock: electric buzz
d=0.35; tt=t(d); saw=2*((110*tt)%1)-1
layer("shock",np.tanh(3*(saw*0.6+bp(noise(d),2000,8000)*0.5))*env(d,0.002,0.08),0.5)
