"""Reliquia • a 42-second through-composed score and effects stem."""
from pathlib import Path
import numpy as np
import soundfile as sf
from scipy import signal
from functools import lru_cache
from math import pi

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT.parent / ".cache" / "teaser"
SR = 24000
TAU = 2 * pi
rng = np.random.default_rng(431)
music, effects, room = [np.zeros((42*SR, 2)) for _ in range(3)]


def span(d):
    return np.arange(int(d*SR))/SR


def hz(k):
    return 440*2**((k-69)/12)


def noise(t, lo, hi):
    bands = signal.butter(3, [lo, hi], 'bandpass', fs=SR, output='sos')
    src = signal.sosfilt(bands, rng.standard_normal(len(t)))
    return src / (np.std(src)+1.e-7)


def fade(t):
    k = np.clip(t, 0, 1)
    return k*k*(3-2*k)


def place(s, mono, level, pan=0., wet=.2, fx=False):
    a = round(s*SR)
    length = min(len(mono), len(music)-a)
    if length <= 0:
        return
    at = slice(max(0,a),a+length)
    data = mono[max(0,-a):length, None] * level * np.sqrt([[1-pan, 1+pan]])
    (effects if fx else music)[at] += data
    room[at] += data * wet


def string(s, k, d, level, pos, attack=.48, brass=False, count=4):
    # Independent vibrato, bow changes and slightly different tuning on each desk.
    t = span(d+.36)
    for j in range(count):
        f = hz(k)*2**((rng.uniform(-4,4)+(j-count*.5+0.5)*3.15)/1200)
        vibr = rng.uniform(4.71,5.94)
        phi = rng.uniform(0,TAU)
        phase = TAU*f*t + .0029*f/vibr*np.sin(t*vibr*TAU+phi) + .00028*f*np.sin(t*5.7+phi)
        amp = fade(t/min(d*.68,attack)) * fade((d+.36-t)/min(.69,d*.78))
        amp *= .81+.095*np.sin(t*3.21+phi)+.08*np.cos(t*6.-phi)
        bow = np.zeros_like(t)
        for h in range(1, min(19, int(7400/f))):
            z = h*f
            form = .45+.49*np.exp(-((z-501)/205)**2)+.31*np.exp(-((z-1670)/490)**2)
            if brass:
                form = (.23+1.12*np.exp(-((z-441)/276)**2))*(.74+.4*amp)
            bow += form*h**(-.89 if brass else -1.12)*np.sin(h*phase+rng.uniform(-pi,pi))
        bow += noise(t,1700,6400)*.008
        pan = np.clip(pos + (j/(count-1)-.5)*.51,-.96,.96)
        place(s+rng.uniform(0,.037), bow*amp,level/np.sqrt(count),pan,.48)


def whistle(s,k,d,amp,pan=.06):
    t=span(d+.35)
    f=hz(k)
    ph=TAU*f*(t-.0017*(1-np.exp(-35*t)))+.255*np.sin(t*31.)*fade(t/.39)
    x=np.sin(ph)+.144*np.sin(2*ph+.71)+.081*np.sin(3*ph)+noise(t,1600,7200)*.021
    place(s,x*fade(t/.136)*fade((d+.27-t)/.49),amp,pan,.66)


def bell(s,k,amp,pan=.0,small=False):
    t=span(2.7 if small else 6.4)
    f=hz(k)
    v=0.
    # Inharmonic partials and a close pair around the nominal strike tone.
    for ratio,weight,decay in [(.5,.186,.69),(1.,.644,.82),(1.003,.29,1.11),(1.196,.14,1.42),
                               (1.508,.078,.91),(2.008,.29,1.68),(2.629,.27,2.08),(3.103,.174,2.36),
                               (4.26,.096,3.34),(5.43,.047,4.4),(7.05,.03,5.61)]:
        v+=weight*np.sin(TAU*f*ratio*t)*np.exp(-decay*t*(2.14 if small else 1.))
    v+=noise(t,2260,8240)*np.exp(-134*t)*.12
    place(s, v*fade(t/.003)*fade((t[-1]-t)/.35),amp,pan,.68,True)


@lru_cache(None)
def strings_plucked(k,short):
    t=span(.56 if short else 2.53)
    x=np.zeros_like(t)
    for i in range(1,10):
        f=hz(k)*i*(1+.000133*i*i)
        x+=np.sin(i*2.05)*np.cos(TAU*f*t)*np.exp(-t*(1.62+.51*i)*(3.75 if short else 1.))/i**1.24
    return fade(t/.008)*x*fade((t[-1]-t)/.17)


def pluck(s,k,amp=.113,pos=-.23,short=False):
    place(s,strings_plucked(k,short),amp,pos,.29 if short else .5)


def drum(s,k,amp,side=0,heavy=False):
    t=span(2.92 if heavy else 1.34)
    f=hz(k)
    ph=TAU*f*(t+.019*(1-np.exp(-t*69))+.029*(1-np.exp(-t*9)))
    body=np.sin(ph)+.37*np.sin(ph*1.536+.43)+.28*np.sin(ph*2.13-.4)+.11*np.sin(ph*2.87)
    decay=2.5 if heavy else 5.6
    v=body*np.exp(-t*decay)+.57*noise(t,78,286)*np.exp(-t*11.)
    v+=noise(t,490,2840)*.29*np.exp(-t*35.)+noise(t,2250,6000)*.17*np.exp(-78*t)
    if heavy:
        v+=noise(t,33,124)*.48*np.exp(-t*2.)
        v+=noise(t,207,524)*.13*np.exp(-t*3.8)
    place(s,fade(t/.0017)*v*fade((t[-1]-t)/.2),amp,side,.31,True)


def whoosh(s,amp,d,lo,hi,pos=0,peak=.76):
    t=span(d)
    env=fade(t/(peak*d))*fade((d-t)/((1-peak)*d))
    for j in [-1,1]:
        x=noise(t,lo,hi)*.29+noise(t,lo/3,lo*1.32)*.42
        x+=noise(t,hi, min(10400,hi*3))*.11*env
        place(s,x*env**2.4,amp,pos+.29*j,.29,True)


def crash(s,amp,brilliant=False):
    whoosh(s-.23,amp*(.23 if s<16 else .41),.61 if s<16 else .72,196,2180,0,.42)
    for j in range(34):
        t=span(.54)
        pitch=rng.uniform(83,338) * (4. if brilliant else 1.)
        sound=noise(t,pitch*.61,pitch*2.7)+.37*noise(t,700,6820)
        sound+=.49*np.sin(TAU*t*pitch*2.65)
        sound*=fade(t/.002)*np.exp(-t*rng.uniform(11,43))
        at=(j/34)**1.43
        place(s+at,sound,(1-at)*amp*rng.uniform(.04,.13),rng.uniform(-.89,.89),.41,True)


def game(name,s,amp,pos=0,rate=1.,swells=False):
    v,sr=sf.read(ROOT/"art"/"audio"/(name+".wav"))
    v=signal.resample(v,int(len(v)*SR/(sr*rate)))
    t=np.arange(len(v))/len(v)
    v*=fade(t/(.18 if swells else .006))*fade((1.-t)/(.28 if swells else .056))
    place(s,v*amp,1.,pos,.36,True)


def score():
    # The bell's ascending fifth returns over the closing major chord.
    for start,d,notes,level,attack in [
        (-.58,4.91,[38,45,57,62,64],.105,2.4),(3.36,4.8,[34,41,53,57,62,65],.149,1.18),
        (7.64,3.2,[36,43,55,60,64],.116,.79),(10.94,2.94,[26,38,45,50,53],.174,.52),
        (13.79,2.26,[27,39,46,51,57],.193,.54),(15.86,1.94,[34,41,50,53,57,62],.129,.54),
        (17.83,1.88,[36,43,52,55,60,64],.139,.43),(19.7,1.25,[33,45,52,55,61],.178,.43),
        (20.95,2.13,[26,38,45,50,53,57],.159,.24),(22.87,1.08,[27,39,46,51],.172,.29),
        (23.92,1.97,[34,41,50,53,57,62],.18,.39),(25.86,1.26,[36,43,52,55,60,64],.2,.33),
        (26.88,1.08,[33,40,52,57,61,64],.191,.22),(27.9,1.17,[33,45,57,61,67],.214,.28),
        (30.6,3.6,[34,41,53,57,62,65],.11,1.38),(33.68,2.44,[36,43,55,60,64,67],.132,1.16),
        (36.12,4.85,[38,45,50,57,62,64,66],.147,.68)]:
        for i,k in enumerate(notes):
            string(start,k,d,level*(1.28 if i<2 else .76),[.03,-.23,.34,-.49,.21,-.36,.43][i],attack,
                   10<start<29 and i<3,4 if start<10 or start>29 else 3)
    for start,notes in [(0,[62,69,76,77,74,69]),(4,[58,65,69,72,74,77,76,69]),
                        (8,[60,67,76,74,67]),(30.95,[62,69,76,77,74,69]),
                        (34,[60,67,72,79]),(36.1,[62,69,74,76,78,81,76,74])]:
        for i,k in enumerate(notes):
            pluck(start+.27+.49*i,k,.096 if start<4 else .115,-.42+.1*i)
    for start,k,d in [(4.41,69,1.43),(5.86,72,.47),(6.4,74,1.54),(7.96,76,.91),(8.87,72,1.03),
                      (15.94,65,.91),(16.91,69,.8),(17.87,72,.95),(18.81,76,.36),
                      (23.89,69,.81),(24.75,74,.95),(25.78,76,.92),(26.74,73,.56),
                      (31.78,74,1.79),(33.67,76,1.27),(35.,79,.64),(36.22,78,1.5),(37.77,76,.83),(38.69,74,1.92)]:
        whistle(start,k,d,.095 if start>=30 else .082)
    for i,base in enumerate([38,38,38,39,39,34,34,36,36,33,38,38,39,34,34,36,33,33]):
        start=11.+i
        for j,up in enumerate([0,7,12,7]):
            pluck(start+.25*j,base+up,.125 if j==0 else .08,-.37+.25*j,True)
            if i>=5:
                pluck(start+.125+.25*j,base+up+12,.081,.47 if j%2 else -.48,True)
    for s,k,amp in [(4.,33,.21),(11.19,26,.58),(12.89,31,.34),(14.97,27,.61),
                    (16.,34,.3),(19.18,33,.27),(20.71,31,.56),(21.08,28,.42),
                    (23.12,27,.68),(23.25,33,.25),(24.,34,.44),(26.,36,.45),(27.31,33,.49),
                    (28.,33,.45),(28.94,26,.79),(36.23,38,.46),(36.27,26,.31)]:
        drum(s,k,amp,0,True)
    for beat in [11.94,12.18,13.54,13.78,14.,15.53,16.55,16.81,17.,17.73,18.,18.38,18.5,18.75,
                 19.98,20.29,21.48,21.75,22.,22.5,22.62,22.75,24.5,24.78,25.,25.35,25.5,25.78,26.36,26.52,
                 26.75,26.87,27.,27.57,27.75,28.25,28.5,28.625,28.75]:
        drum(beat,rng.choice([40,45,50]),rng.uniform(.122,.236),rng.uniform(-.45,.45))


def foley():
    for name,s,amp,pan,speed in [
        ("drops",-.4,.127,-.26,.95),("breeze",2.56,.119,.23,.83),("breeze",6.42,.074,-.48,1.05),
        ("depth",9.15,.118,-.24,.85),("rush",12.04,.132,.26,.73),
        ("breeze",15.33,.091,-.34,1.1),("rush",18.75,.145,.5,.97),
        ("depth",22.52,.123,-.31,.83),("drops",28.99,.125,.21,1.),
        ("breeze",31.55,.136,.48,.85),("depth",35.,.051,.07,.8)]:
        game(name,s,amp,pan,speed,True)
    for s,k,lev,pos in [(1.34,81,.091,-.38),(2.15,88,.089,.31),(3.11,86,.087,-.17),
                        (8.6,81,.07,.25),(14.95,46,.31,0.),(17.83,86,.09,-.4),
                        (19.17,93,.139,.13),(24.68,74,.129,.43),(25.18,81,.148,-.29),
                        (25.68,86,.129,.57),(26.81,91,.137,.24),(27.24,86,.28,-.31),
                        (30.046,74,.383,.04),(30.46,86,.163,-.24),(32.,81,.138,.3),
                        (36.31,62,.287,.0),(37.37,81,.127,-.33),(39.53,86,.127,.27)]:
        bell(s,k,lev,pos,small=lev<.23)
    for s,amp,d,l,h in [
        (2.77,.113,1.64,343,1710),(7.58,.038,.75,512,2490),(9.61,.225,1.84,119,805),
        (11.16,.091,2.41,53,268),(13.78,.169,1.64,169,738),(15.46,.054,.74,477,2810),
        (17.91,.061,1.54,410,3510),(18.85,.21,.51,565,3940),(19.11,.177,1.98,130,989),
        (21.01,.178,1.51,124,493),(22.36,.382,1.04,121,1349),(23.39,.144,.79,347,2397),
        (24.13,.17,2.4,411,2152),(26.23,.28,1.42,210,2446),(26.96,.206,.46,470,3897),
        (27.01,.232,2.49,166,2801),(28.53,.24,.96,820,5160),(31.2,.031,1.05,389,2722),
        (34.44,.145,2.46,274,2475),(36.23,.11,2.37,302,4235)]:
        whoosh(s,amp,d,l,h)
    for s,amp in [(11.54,.25),(12.76,.23),(14.88,.24),(20.73,.41),(23.119,.54),(28.956,.53)]:
        crash(s,amp,s>28.)
    game("silk",8.66,.072,-.18,.74)
    game("pick_bow",16.12,.113,-.17,.74)
    game("silk",17.28,.145,.22,.43)
    game("hit",19.145,.28,.23,1.31)
    game("slash",19.15,.24,.41,1.23)
    game("hit",20.73,.41,.16,.61)
    game("silk",22.74,.175,.4,.71)
    game("hit",23.12,.47,-.23,.59)
    game("pick_sword",24.44,.19,-.42,.76)
    game("echo",25.48,.145,.32,.77)
    game("silk",26.71,.161,-.33,.74)
    game("slash",27.046,.37,.23,.694)
    game("hit",28.942,.28,-.13,.648)
    t=span(1.4)
    # String release, descending arrow whistle and the answering growl.
    place(19.144,np.exp(-t*11.2)*np.sin(1250*t+4*np.sin(t*62)),.199,.23,.38,True)
    place(19.42,signal.chirp(t,1590,1.3,393)*np.sin(pi*t/1.4)**2,.044,-.29,.45,True)
    place(14.4,np.sin(471*t+6*np.sin(61*t)+np.sin(344*t))*np.sin(pi*t/1.4)**2,.186,0,.54,True)


def master():
    # A short stereo space with separate early reflections and a long diffusion tail.
    reverb=np.zeros_like(room)
    t=span(3.45)
    for k in [0,1]:
        ir=noise(t,188,6853)*np.exp(-t*2.47)*fade((t-.031)/.11)
        ir+=.43*noise(t,77,1530)*np.exp(-t*2.09)*fade((t-.04)/.15)
        ir *= .69/np.linalg.norm(ir)
        for sec,gain in [(.027,.31),(.054,.18),(.073,.19),(.119,.19),(.17,.13)]:
            ir[int((sec+.009*k)*SR)]+=gain
        reverb[:,k]=signal.fftconvolve(ir,.71*room[:,k]+.41*room[:,1-k])[:len(room)]
    x=music+effects*.94+reverb
    x=signal.sosfilt(signal.butter(2,29,'highpass',fs=SR,output='sos'),x,axis=0)
    env=signal.fftconvolve((x*x).mean(axis=1),np.ones(6240)/6240,'same')
    vol=np.maximum(.197,np.sqrt(np.maximum(env,.0)))
    x*=np.minimum(1.,(.206/vol)**.64)[:,None]
    t=span(42)
    x*=(fade(t/.43)*fade((42-t)/1.54))[:,None]
    y=signal.resample_poly(x,2,1,axis=0)
    y=.902*np.tanh(1.15*y)
    print('Peak',round(20*np.log10(abs(y).max()),1),'dBFS')
    print('RMS by second',np.round(10*np.log10((y.reshape(42,-1)**2).mean(axis=1))).astype(int))
    OUT.mkdir(exist_ok=True,parents=True)
    sf.write(OUT/'score.wav',y,48000,subtype="PCM_24")


if __name__=="__main__":
    score()
    foley()
    master()
