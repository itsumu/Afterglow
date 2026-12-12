"""Render AFTERGLOW's original score and foley. Python 3.11+, numpy, scipy, soundfile.
All sounds start with oscillators and noise. No sound bank, samples or network required.
"""
import argparse
import math
from pathlib import Path
import numpy as np
from scipy import signal
import soundfile as sf

ROOT = Path(__file__).resolve().parent
SR = 44100
TAU = math.tau
rng = np.random.default_rng(1901)


def seconds(n):
    return np.arange(round(n*SR))/SR


def hz(key):
    return 440*2**((key-69)/12)


def sine(phase):
    return np.sin(TAU*phase)


def sweep(t, start, end, decay):
    return end*t + (start-end)*decay*(1-np.exp(-t/decay))


def fall(t, decay, attack=.0007):
    return np.exp(-t/decay)*np.minimum(1, t/attack)


def unit(x):
    return x/(np.max(np.abs(x))+1e-8)


def level(x):
    return np.sqrt(np.mean(x*x))+1e-8


def filt(x, low=0, high=0, order=2):
    if not (low or high):
        return x
    if low and high:
        limit, mode = [low,high], 'bandpass'
    else:
        limit, mode = low or high, 'highpass' if low else 'lowpass'
    return signal.sosfilt(signal.butter(order, limit, btype=mode, fs=SR, output='sos'), x, axis=0)


def noise(t, low=0, high=0):
    x = filt(rng.normal(size=len(t)),low,high)
    return x / level(x)


def shift(x,duration):
    n = round(duration*SR)
    if n <= 0:
        return x
    y = np.zeros_like(x)
    if n < len(x):
        y[n:] = x[:-n]
    return y


def resonator(t, freq, decay, attack=.001):
    return sum(sine(f*t)*fall(t,decay/(1+i*.41),attack)/(1+.55*i) for i,f in enumerate(freq))


def ir(length, low, high, predelay, decay):
    t = seconds(length)
    kernel = noise(t,low,high) * fall(t,decay,.007)*np.minimum(1,(length-t)*12)
    return shift(kernel/np.linalg.norm(kernel),predelay)


def space(x, duration):
    # Independent impulse responses simulate early reflections and long diffuse stone tails.
    kernel = ir(duration,270,7000,.022,duration*.18)
    return signal.oaconvolve(x,kernel)[:len(x)]


def stereo(x, wet=.11, duration=.44):
    return np.array([x+wet*space(x,duration) for _ in range(2)]).T


def foley(name,x,wet=.115,room=.46,loop=False):
    x = filt(x,32,16600)
    if wet:
        x = stereo(x,wet,room)
    if loop:
        n = round(.1*SR)
        blend = np.linspace(0,1,n)[:,None] if x.ndim==2 else np.linspace(0,1,n)
        # At the end of the sustain, approach the original sound just before its loop point.
        p = round(.85*SR)
        x[-n:] = x[-n:]*(1-blend) + x[p-n:p]*blend
    else:
        n = min(round(.027*SR),len(x)//5)
        x[-n:] *= np.linspace(1,0,n)[:,None] if x.ndim==2 else np.linspace(1,0,n)
    # Soft saturation tames needle transients without flattening the whole envelope.
    x = unit(np.tanh(unit(x)*1.65)) * .86
    sf.write(ROOT/'sfx'/f'{name}.wav',x,SR,subtype='PCM_16')
    print(f'{name:11} {len(x)/SR:5.2f}s   mean {20*np.log10(level(x)):5.1f} dBFS')


def spark(t,f=1800):
    return (noise(t,2300,13000)*.41 + resonator(t,[f,f*1.71,f*2.8],.0035))*fall(t,.009,.0002)


def punch(t, f=63, duration=.112):
    phase = sweep(t,362,f,.011)
    return np.tanh((sine(phase)+.26*sine(phase*2.03))*1.9)*fall(t,duration)


def clank(t,base=400):
    metal = resonator(t,[base,base*2.27,base*3.21,base*6.9],.035)
    return (.6*metal + noise(t,720,9200)*fall(t,.013)*.76 + spark(t,base*2.54)*.7)


def jet(t,f,falloff):
    phase = sweep(t,f*2.5,f*.47,falloff*.56)
    return np.tanh(1.2*(sine(phase)+.45*sine(phase*1.982)+.25*sine(phase*3.051)))*fall(t,falloff)


def effects():
    rng.bit_generator.state=np.random.default_rng(9284).bit_generator.state
    (ROOT/'sfx').mkdir(exist_ok=True)
    for i in range(5):
        t = seconds(.475)
        # A short attack, a hard-edged magnetic snap, then a decaying low pulse.
        f = 280+rng.uniform(-22,22)
        thud = punch(t,77+rng.uniform(-4,5),.053)*1.1
        arc = .56*jet(t,f,.042) + .22*jet(t,811+i*8,.019)
        snap = noise(t,460,8400)*(.35*fall(t,.013)+.18*fall(t,.039))
        low = noise(t,110,580)*fall(t,.065)*.43
        x = np.tanh((thud+snap+low+arc)*1.16)+.36*spark(t,2210)
        x += .19*shift(clank(t,781),.041) + .12*shift(filt(x,190,2900),.085)
        foley('shot'+str(i),x,.085,.36)
    t=seconds(1.85)
    interp = np.minimum(1,t/.85)
    a = 117 + interp**1.2*349
    phase=np.cumsum(a)/SR
    tone = (sine(phase)+.28*sine(phase*1.005)+.32*sine(phase*3))* (.12+.42*interp)
    x = (.22*noise(t,1300,4570)*interp+.28*noise(t,110,533)*interp+tone)
    x *= .68+.29*sine(phase/34)
    x += .27*clank(t,765)+.24*sine(phase*.25)*interp
    x += shift(.61*resonator(t,[1174.65,1760,2349.3],.107),.837)
    foley('charge',x,.093,.35,True)
    t=seconds(1.78)
    x = (punch(t,45,.25)*1.4 + .73*jet(t,315,.17)+.28*jet(t,952,.112)
         + .5*noise(t,240,11930)*fall(t,.091)+.64*noise(t,41,355)*fall(t,.32))
    x = np.tanh(x*1.4) + .3*spark(t,2380)
    x += .28*shift(filt(x,100,2470),.168)
    foley('blast',x,.17,1.42)
    t=seconds(1.379)
    x = .54*clank(t,440)+.83*shift(clank(t,641),.093)+.55*shift(clank(t,324),.259)
    ramp = .33*noise(t,180,1700)*fall(t,.112,.039)+.22*jet(t,560,.121)
    x += shift(ramp,.11) + .7*shift(ramp,.651)
    x += .29*noise(t,700,3900)*np.exp(-((t-.805)/.106)**2)
    x += .92*shift(clank(t,271),.845)+.55*shift(clank(t,795),.902)
    x += shift(.45*jet(t,166,.115)+.25*noise(t,313,2870)*fall(t,.116),.845)
    x += .66*shift(clank(t,532),1.145)+.6*shift(punch(t,97,.053),1.167)
    foley('reload',x,.11)
    t=seconds(.45)
    foley('ready',.48*clank(t,893)+.84*resonator(t,[587.33,1174.66,1760],.097))
    foley('dry',clank(t,332)+.54*shift(clank(t,778),.049),.06)
    for i in range(3):
        t=seconds(.255)
        x = .67*noise(t,1500,9700)*fall(t,.014) + .45*resonator(t,[973+i*28,2311,4611],.032)
        x += .42*jet(t,508,.013)
        foley('hit'+str(i),x,.063,.19)
    t=seconds(.49)
    x = resonator(t,[1760,2637,3550],.099)+.48*noise(t,2110,14670)*fall(t,.021)
    foley('crit',x+.6*jet(t,716,.032),.088)
    t=seconds(.78)
    x=.44*clank(t,392)+.73*punch(t,81,.073)+.58*jet(t,332,.043)
    x+=shift(.8*resonator(t,[880,1760,3110],.127),.052)+.39*shift(resonator(t,[1318,2637],.128),.083)
    foley('kill',x,.101,.6)
    for i in range(3):
        t=seconds(1.68)
        x = punch(t,49+i*4,.202)*1.44+.94*noise(t,48,303)*fall(t,.27)
        x += .47*noise(t,210,5100)*fall(t,.131)+.22*noise(t,1300,10900)*fall(t,.202)
        x = np.tanh(x*1.31)
        for _ in range(8):
            x+= shift(rng.uniform(.056,.25)*clank(t,rng.uniform(540,1770)),rng.uniform(.059,.63))
        foley('boom'+str(i),x,.176,1.37)
    for i in range(3):
        t=seconds(.63)
        x = punch(t,58+i*5,.113) + .56*noise(t,95,810)*fall(t,.089)
        x += .5*jet(t,419,.067)+.49*noise(t,1400,6300)*fall(t,.034)
        x += shift(.48*punch(t,63,.07),.105)
        foley('hurt'+str(i),x,.065)
    t=seconds(1.17)
    x = noise(t,850,5700)*np.exp(-((t-.214)/.158)**2)*.24
    x += .44*sine(148*t+271*t*t)*fall(t,.32,.128)
    for i,f in enumerate((440,587.33,880,1174.66)):
        x += shift(.61*resonator(t,[f,f*2],.17,.009),.044*i+.196)
    foley('shield',x,.24,.9)
    t=seconds(.82)
    x = .8*punch(t,54,.12)+.45*jet(t,188,.084)
    x += .52*noise(t,155,1770)*fall(t,.097,.018)+.28*noise(t,1310,11200)*fall(t,.132,.036)
    x += shift(.29*noise(t,680,4700)*fall(t,.08,.019),.108)
    foley('dash',x,.155,.62)
    t=seconds(.54)
    foley('jump',.29*noise(t,450,2120)*fall(t,.077,.03)+.44*punch(t,88,.06)+.14*clank(t,530))
    foley('land',.73*punch(t,63,.084)+.41*noise(t,64,840)*fall(t,.097)+.28*shift(clank(t,240),.016))
    for i in range(6):
        t=seconds(.39)
        x = .48*noise(t,73,410)*fall(t,.041) + .41*punch(t,86+4*i,.035)
        gravel = noise(t,720,4670)*np.maximum(0,noise(t,42,167))*.24*fall(t,.051)
        x += shift(gravel,rng.uniform(.006,.027)) + .124*shift(clank(t,380+i*25),.045)
        foley('step'+str(i),x,.125,.29)
    for i in range(3):
        t=seconds(.76)
        x=.53*noise(t,240,2800)*fall(t,.071)+.5*punch(t,117,.084)
        x+=.88*jet(t,575+i*25,.12)*(.7+.3*sine(47*t))
        x+=.33*jet(t,1250,.04)
        foley('hostile'+str(i),x,.15,.61)
    t=seconds(.85)
    x=.69*resonator(t,[733,1466,2057],.083)+.32*jet(t,550,.057)
    foley('alarm',x+shift(x,.159)+.77*shift(x,.318),.08)
    t=seconds(.86)
    x=.55*jet(t,105,.068)
    for i,f in enumerate([880,1174.66,1760]):
        x+=shift(.67*resonator(t,[f,f*2.004,f*3.1],.152,.003),.059*i)
    foley('pickup',x,.146,.62)
    t=seconds(1.15)
    x = noise(t,280,5100)*np.exp(-((t-.245)/.104)**2)*.25
    x += .52*sine(920*t-701*t*t)*np.exp(-((t-.201)/.165)**2)
    x += shift(.58*punch(t,73,.115)+.34*clank(t,394)+.32*jet(t,431,.094),.318)
    foley('spawn',x,.21,.83)
    t=seconds(2.52)
    x = .75*punch(t,48,.34)+.44*noise(t,91,550)*fall(t,.32)+.36*noise(t,710,6200)*fall(t,.24)
    x += .77*jet(t,288,.31)
    x += .58*resonator(t,[293.66,440,587.33],.53,.012)
    for i in range(5):
        x+=shift(.48*resonator(t,[1174.66,1760],.18,.004),.291*i)
    foley('pulse',x,.275,2.24)
    t=seconds(2.0)
    x = .71*resonator(t,[293.66,587.33,889],.132)
    x += shift(.88*resonator(t,[440,880,1760],.263),.138)
    x += shift(1.1*punch(t,52,.24)+.53*resonator(t,[146.83,220,293.66],.34),.14)
    foley('wave',x,.245,1.65)
    t=seconds(.198)
    foley('hover',resonator(t,[1174.66,2350],.027)+.27*spark(t,940),.072,.15)
    t=seconds(.61)
    foley('select',.37*clank(t,673)+.5*resonator(t,[587.33,1174.66],.082)+shift(.67*resonator(t,[880,1760],.13),.048),.127)
    for name,chord,last in [('win',[50,57,62,65,69,76],[38,45,50,53,57,64]),
                            ('lose',[62,57,53,51,45,39],[38,39,45,50])]:
        t=seconds(5.64)
        x = .88*punch(t,49,.42)+.37*noise(t,63,890)*fall(t,.39)
        for i,key in enumerate(chord):
            f=hz(key)
            x += shift(.57*resonator(t,[f,f*2.002,f*3.006],.72,.008),i*.224)
        for key in last:
            f=hz(key)
            x += shift(.298*resonator(t,[f,f*1.004,f*2.002,f*3.006],1.11,.097),1.35)
        x+=shift(.89*punch(t,47,.46)+.17*noise(t,75,1200)*fall(t,.49),1.351)
        foley(name,x,.27,3.15)
    secondary_cues()


def secondary_cues():
    rng.bit_generator.state=np.random.default_rng(8060).bit_generator.state
    t=seconds(1.08)
    x=.88*jet(t,311,.093)+.45*noise(t,1100,7400)*fall(t,.062)
    for _ in range(12):
        f=rng.uniform(920,3350)
        crack=resonator(t,[f,f*2.34,f*2.77],rng.uniform(.033,.084))
        x+=shift(crack*rng.uniform(.094,.39),rng.uniform(.017,.278))
    x+=shift(.49*punch(t,64,.121),.073)
    foley('shatter',x,.19,.83)
    t=seconds(1.35)
    x=.6*jet(t,196,.101)
    for i,key in enumerate((62,69,74,81)):
        f=hz(key)
        x+=shift(.52*resonator(t,[f,f*2.002,f*3.011],.252,.008),.086*i)
    foley('charged',x,.17,.84)
    t=seconds(.89)
    x=noise(t,650,5900)*.27*np.exp(-((t-.183)/.095)**2)
    x+=sine(220*t+840*t*t)*.46*np.exp(-((t-.131)/.068)**2)
    x+=shift(.57*clank(t,630)+.47*resonator(t,[880,1174.66],.125),.181)
    foley('release',x,.18,.52)


# "Aperture" · D minor / Phrygian inflections · 120 BPM · 32 measures
# One harmony per two measures. Pitch groups include the low anchor and four upper tones.
D = (38, 50, 57, 65, 76)
B = (34, 53, 57, 62, 70)
F = (29, 48, 57, 65, 72)
C = (36, 48, 55, 64, 74)
E = (39, 51, 58, 65, 70)
A = (33, 52, 55, 62, 69)
CHORDS = (D,B,F,C, D,B,E,A, D,F,B,C, D,B,C,A)
BAR = 2
LENGTH = len(CHORDS)*2*BAR
N = round(LENGTH*SR)


def add(track,at,sample,amp=1,pan=0):
    """Stereo overdub, wrapping release tails into the start of the next loop."""
    start = round(at*SR) % len(track)
    n = min(len(sample),len(track)-start)
    gain = amp*np.sqrt([1-pan,1+pan])
    track[start:start+n] += sample[:n,None]*gain
    if n<len(sample):
        track[:len(sample)-n]+=sample[n:,None]*gain


def echo(y,delay,amount):
    return y + amount*np.roll(y[:,::-1],round(delay*SR),axis=0)


def hall(y, duration, wet):
    src = np.mean(y,axis=1)
    for ch in range(2):
        h = ir(duration,124,5760,.043,duration*.2)
        z = signal.oaconvolve(src,h)
        y[:,ch] += z[:len(y)]*wet
        y[:len(h)-1,ch] += z[len(y):]*wet
    return y


def master(name,x,rms=.142):
    # Warm the high-pass filter with the end of the previous cycle to ensure continuity.
    x=filt(np.concatenate([x[-SR:],x]),29,15100)[SR:]
    x = x*(rms/level(x))
    x = .855*np.tanh(x/.855)
    sf.write(ROOT/'score'/f'{name}.ogg',x,SR,subtype='VORBIS',compression_level=.53)
    print(f'{name:11} {len(x)/SR:5.2f}s   RMS {20*np.log10(level(x)):5.2f} dBFS   peak {20*np.log10(np.max(np.abs(x))):5.2f} dBFS', flush=True)


def string(t,key,drift):
    f=hz(key)
    phase=f*(1+drift)*t+rng.random()+.014*sine(4.88*t+rng.random())+.072*sine(.32*t+rng.random())
    x=sine(phase)+.52*sine(phase*2)+.249*sine(phase*3)+.11*sine(phase*4)
    x+=.12*sine(phase*5)+.066*sine(phase*6)+.04*sine(phase*7)
    return x


def dusk():
    bed=np.zeros((N,2))
    melody=np.zeros_like(bed)
    for i,chord in enumerate(CHORDS):
        low,*notes=chord
        t=seconds(6.7)
        envelope=np.minimum(1,t/1.47)**1.28*np.exp(-np.maximum(0,t-3.9)*1.8)
        envelope*=np.clip((6.7-t)*4,0,1)
        for j,note in enumerate(notes):
            for pan in (-.74,.74):
                x = string(t,note,rng.uniform(-.0048,.0048))
                add(bed,i*4-.64+rng.uniform(-.09,.11),x*envelope,[.31,.225,.15,.084][j],pan)
        x=(sine(hz(low)*t)+.17*sine(hz(low)*2.003*t))*envelope
        add(bed,i*4-.64,x,.67)
        # A delayed glass motif, with an octave response in the second half.
        if i%4==0:
            line=[(0,81),(.75,76),(1.5,77),(2.75,69)]
        elif i%4==1:
            line=[(.5,74),(1.25,69),(2.5,65)]
        elif i%4==2:
            line=[(.25,notes[3]),(1.,notes[2]),(1.75,notes[1]),(2.75,notes[2])]
        else:
            line=[(.5,74),(1.25,76),(2.125,69)]
        for j,(at,key) in enumerate(line):
            if i>=8 and j%2==1:
                key+=12 if key<70 else -12
            f=hz(key)
            t=seconds(3.1)
            x=resonator(t,[f,f*1.003,f*2.002,f*3.031,f*5.014],.56,.014)
            x+=.26*noise(t,1250,3600)*fall(t,.035,.004)
            add(melody,i*4+at,x,.394*(.79**j),rng.uniform(-.46,.46))
            if i in (1,6,9,14) and j==0:
                add(melody,i*4+at-3.1,x[::-1],.17,.54)
    bed=hall(filt(bed,0,1880),4.5,.228)
    melody=echo(echo(melody,.375,.45),.75,.19)
    melody=hall(melody,4.65,.29)
    master('dusk',bed+melody)


def bass_voice(key,duration):
    t=seconds(duration+.119)
    f=hz(key)
    phase=f*t+.12*(1-np.exp(-t/.009))
    harmonics=sine(phase*2)+.57*sine(phase*3)+.38*sine(phase*4.031)+.23*sine(phase*5.021)
    harmonics+=.19*sine(phase*7.03)+.12*sine(phase*9.016)+.1*sine(phase*11.01)
    x=sine(phase)*1.32+.63*np.tanh(1.82*harmonics)*(.28+.72*np.exp(-t/.078))
    return np.tanh(x*1.32)*np.minimum(t/.008,1)*np.exp(-np.maximum(t-duration,0)/.025)


def drive():
    rhythm=np.zeros((N,2))
    low=np.zeros_like(rhythm)
    room=np.zeros_like(rhythm)
    t=seconds(.77)
    kick=punch(t,49,.167)+.213*noise(t,672,7100)*fall(t,.009)+.24*jet(t,153,.023)
    kick=np.tanh(kick*1.83)*np.exp(-t/.31)
    snare=.89*sine(sweep(t,362,191,.01))*fall(t,.075)
    snare+=.76*noise(t,1000,9450)*fall(t,.115)+.37*noise(t,300,960)*fall(t,.091)
    snare+=.31*clank(t,370)
    snare=np.tanh(snare*1.95)
    bass_cache={}
    patterns = [[0,5,8,11],[0,3,6,10,13],[0,6,8,14],[0,4,7,10,12,15]]
    for i in range(32):
        key=CHORDS[i//2][0]
        kicks=patterns[(i//2+i%2)%4]
        if i in (7,15,23,31):
            kicks=([0,5,6,8] if i%16==7 else [0,3,6,7,8])
        start=i*BAR
        for j in kicks:
            add(rhythm,start+.125*j,kick,1.01 if j==0 else .91)
        for j in (4,12):
            add(room,start+.125*j+.005,snare,.53 if j==4 else .62,rng.uniform(-.07,.07))
        if i%4==3:
            for j in (10,14,15):
                add(room,start+.125*j,snare,.195+(j-10)*.047,.32 if j==14 else -.34)
        for j in range(8):
            if i%8==7 and j>4:
                continue
            pitch=key+(12 if (i+j)%7==1 and j>0 else 0)
            duration=.098 if j in (2,5,7) else .185
            if i%4==3 and j==6:
                pitch+=7
            if (pitch,duration) not in bass_cache:
                bass_cache[pitch,duration]=bass_voice(pitch,duration)
            add(low,start+.25*j+.008,bass_cache[pitch,duration],.71 if j%2==0 else .58)
            if j in (2,7):
                add(low,start+.25*j+.131,bass_cache[pitch,.098],.37)
        for j in range(8):
            at=start+.25*j+.003
            x=noise(t,5630,13900)*fall(t,.026 if j%2==0 else .069)
            add(rhythm,at,x,.057 if j%2==0 else .102,(-1)**j*.367)
    low=filt(low,0,1100)
    pump=1-.76*np.exp(-np.mod(seconds(LENGTH),.5)/.072)
    low*=pump[:,None]
    master('drive',low+rhythm+hall(room,1.14,.17))


def flare():
    sync=np.zeros((N,2))
    cymbal=np.zeros_like(sync)
    for i in range(32):
        root,*ch=CHORDS[i//2]
        for j in range(16):
            if i%8==7 and j in [8,9,10,11,12]:
                continue
            at=i*2+j*.125
            key=([ch[0],ch[1],ch[2],ch[1],ch[0]+12,ch[1],ch[2],ch[3]][(j+2*(i%2))%8])
            f=hz(key)
            t=seconds(.36)
            p=f*t
            x=sine(p)+.61*sine(p*2)*np.exp(-t*21)+.32*sine(p*3.004)*np.exp(-t*27)
            x+=.23*sine(p*5.01)*np.exp(-t*41)
            x*=fall(t,.076,.004)
            amp=.77 if j in (0,3,6,10,14) else .33
            add(sync,at,x,amp,.64*sine(j/8+i/3))
            x=.19*noise(t,6560,15800)*fall(t,.019)
            add(cymbal,at+rng.uniform(.003,.014),x,rng.uniform(.45,.91),rng.uniform(-.63,.63))
        if i%4==0:
            t=seconds(2.6)
            x=noise(t,3680,14700)*fall(t,.429,.012)
            add(cymbal,i*2,x,.207,.38)
            add(cymbal,i*2-2.6,x[::-1],.169,-.44)
    sync=hall(echo(sync,.375,.38),1.66,.14)
    master('flare',sync+cymbal,.121)


def eclipse():
    metal=np.zeros((N,2))
    brass=np.zeros_like(metal)
    for i in range(32):
        start=i*2
        root,*ch=CHORDS[i//2]
        hits=[0,3,6,10,12,15] if i%2==0 else [0,3,6,8,11,14]
        for j in hits:
            t=seconds(.86)
            x=.64*punch(t,86+rng.uniform(-8,8),.166)+.28*noise(t,184,950)*fall(t,.093)
            x+=.32*clank(t,301+rng.uniform(-45,45))
            add(metal,start+.125*j,x,.84 if j%4==0 else .58,rng.uniform(-.48,.48))
        for j in ([0,6,12] if i%2==0 else [0,5,11]):
            duration=.54 if j in (0,6) else .276
            t=seconds(duration+.56)
            env=np.minimum(t/.093,1)*np.exp(-np.maximum(0,t-duration)/.089)
            for k,key in enumerate([root+12,ch[1],ch[2]]):
                f=hz(key)
                phase=f*t+.035*sine(5.7*t)+rng.random()
                x=np.zeros_like(t)
                for harmonic in range(1,14):
                    x+=sine(phase*harmonic)*(1/harmonic**.79)*env**(harmonic*.12)
                x+=.43*string(t,key,rng.uniform(-.009,.009))
                x=np.tanh(x*1.64)*env
                add(brass,start+.125*j,x,[.52,.27,.21][k],[-.13,.59,-.56][k])
    master('eclipse',hall(metal,2.7,.24)+hall(brass,2.18,.14))


def wind():
    t=seconds(26)
    x=np.zeros((len(t),2))
    for j in range(2):
        gust=.55+.23*sine(.167*t)+.13*sine(.298*t+.059*j)+.16*sine(.076*t+.32)
        x[:,j]=noise(t,54,328)*.43+noise(t,240,1280)*.26*gust+noise(t,910,7200)*.17*gust**2
        x[:,j]+=noise(t,380+j*4,414+j*4)*.41*gust**2+noise(t,848,903)*.09*gust
    x+=noise(t,32,93)[:,None]*.48
    for at,key in [(1.21,38),(10.55,45),(14.2,38),(19.83,50)]:
        t=seconds(3.91)
        f=hz(key)
        x1=resonator(t,[f,f*2.01,f*3.09,f*5.82],.79,.158)
        add(x,at,x1,.41,rng.uniform(-.84,.84))
    x=hall(x,2.85,.21)
    n=2*SR
    a=np.linspace(0,math.pi/2,n)[:,None]
    x[-n:]=np.cos(a)*x[-n:]+np.sin(a)*x[:n]
    master('wind',x[n:],.145)


def score():
    rng.bit_generator.state=np.random.default_rng(8942).bit_generator.state
    (ROOT/'score').mkdir(exist_ok=True)
    for render in [dusk,drive,flare,eclipse,wind]:
        render()


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('target',choices=['sfx','score','all'],default='all',nargs='?')
    args=parser.parse_args()
    if args.target in ['sfx','all']:
        effects()
    if args.target in ['score','all']:
        score()
