"""Original sound design: every effect is synthesised here from noise, modes and envelopes. Output: assets/audio/*.wav"""
import numpy as np,wave,os
SR=44100;OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','audio');os.makedirs(OUT,exist_ok=True)
R=np.random.default_rng(11);PI2=2*np.pi
def T(d): return np.arange(int(d*SR))/SR
def N(d): return R.standard_normal(int(d*SR))
def bp(x,lo,hi,o=2):
    F=np.fft.rfft(x);f=np.fft.rfftfreq(len(x),1/SR)+1e-9;H=np.ones_like(f)
    if lo: H/=np.sqrt(1+(lo/f)**(2*o))
    if hi: H/=np.sqrt(1+(f/hi)**(2*o))
    return np.fft.irfft(F*H,len(x))
def ex(d,k,a=.0005): t=T(d);return np.exp(-t*k)*np.minimum(1,t/max(a,1e-5))
def nz(x): return x/(np.abs(x).max()+1e-9)
def conv(x,ir): n=len(x)+len(ir);m=1<<int(np.ceil(np.log2(n)));return np.fft.irfft(np.fft.rfft(x,m)*np.fft.rfft(ir,m),m)[:n]
def add(a,b,at=0.,g=1.):
    i=int(at*SR);n=max(len(a),i+len(b));o=np.zeros(n);o[:len(a)]+=a;o[i:i+len(b)]+=b*g;return o
def save(n,x,g=.95,loop=False,fade=.01):
    x=np.nan_to_num(x);x=nz(x)*g
    if not loop: k=min(int(fade*SR),len(x));x[-k:]*=np.linspace(1,0,k)
    w=wave.open(f'{OUT}/{n}.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((x*32767).astype('<i2').tobytes());w.close()
def looped(x,xf=.5):
    k=int(xf*SR);a=x[:k].copy();b=x[-k:].copy();r=np.sqrt(np.linspace(0,1,k));y=x[:-k].copy();y[:k]=a*r+b*np.sqrt(1-r*r+1e-9);return y
def modes(d,fs,ks,gs): t=T(d);return sum(g*np.sin(PI2*f*t+i)*np.exp(-t*k) for i,(f,k,g) in enumerate(zip(fs,ks,gs)))
def ir_out(d=2.6): # valley: sparse slaps from treelines and hills, then diffuse decay
    x=bp(N(d),120,2600)*np.exp(-T(d)*2.6)*.10;t=T(d);x*=np.minimum(1,t/.06)
    for k in range(16): at=.05+R.random()**1.4*1.3;s=bp(N(.09),150,2400/(1+at))*ex(.09,40,.01);x=add(x,nz(s),at,.42*np.exp(-at*2.2))
    return x[:int(d*SR)]
def ir_in(d=.9): x=bp(N(d),160,5200)*np.exp(-T(d)*8.5);x[:int(.004*SR)]*=.2;return x
IO,II=ir_out(),ir_in()
def shot(body=95,crack=1.,dur=.42,bright=6500,thump=1.,seed=0):
    t=T(dur);f=body*(1+2.6*np.exp(-t*55));p=np.sin(PI2*np.cumsum(f)/SR)*np.exp(-t*19)*1.25*thump
    b=bp(N(dur),110,1500)*ex(dur,30)*1.5;c=bp(N(dur),1400,bright,1)*ex(dur,62,.0002)*1.5*crack;s=bp(N(dur),2800,12500)*ex(dur,150,.0001)*1.1*crack
    m=bp(N(dur),300,900)*ex(dur,15,.002)*.38;x=np.tanh((p+b+c+s+m)*1.7)
    return x
for i in range(4):
    s=shot(86+i*3,1.,bright=6200+i*250);ac=bp(N(.09),1800,7500)*ex(.09,55,.002)*.13+modes(.09,[2350,3810,5200],[60,75,90],[.05,.04,.03]);s=add(s,ac,.038)
    save(f'rifle{i}',add(s,conv(s,IO)[:int(1.5*SR)],0,.0));save(f'pistol{i}',shot(135+i*5,.85,.3,5200,.75))
    e=shot(74+i*3,.8,.45,4300,1.1);save(f'enemy{i}',e);save(f'dist{i}',bp(conv(shot(62,.3,.5,1500),IO),45,1150+i*90)[:int(2.4*SR)])
s=shot();save('tail_out',conv(s,IO)[int(.03*SR):int(2.6*SR)],.8,fade=.3);save('tail_in',conv(s,II)[int(.008*SR):int(1.0*SR)],.8,fade=.2)
# supersonic crack and fly-by
for i in range(4):
    c=bp(N(.05),1800,11000)*ex(.05,170,.0002);w=bp(N(.28),700+i*150,4200)*np.exp(-((T(.28)-.05)/.055)**2)*.32;save(f'crack{i}',add(nz(c),w,.0));
    t=T(.55);f=(3300-i*350)*np.exp(-t*(1.6+.5*i))*(1+.02*np.sin(PI2*31*t));save(f'rico{i}',add(np.sin(PI2*np.cumsum(f)/SR)*np.exp(-t*6)*np.minimum(1,t/.004)*.6,nz(bp(N(.03),2000,9000)*ex(.03,150)),0,.8))
def click(fs,d=.09,k=70,n=.6,lo=1500,hi=9000): return nz(modes(d,fs,[k*(1+.2*i) for i in range(len(fs))],[1/(1+i*.4) for i in range(len(fs))]))*.6+nz(bp(N(d),lo,hi)*ex(d,110,.0004))*n
def seq(parts,d): x=np.zeros(int(d*SR));
def slide(d,lo,hi): return nz(bp(N(d),lo,hi)*np.sin(np.pi*np.linspace(0,1,int(d*SR)))**.7*(1+.5*np.sign(np.sin(PI2*70*T(d)))*.3))
save('mag_out',add(add(click([1240,2130,3300],.08),slide(.13,900,5200),.035,.35),click([420,760],.08,60,.3,300,2500),.16,.35),.7)
save('mag_in',add(add(slide(.08,800,4500)*.3,click([680,1150,2240],.12,55,.7,600,7000),.08),click([1900,3100],.05,90),.105,.5),.85)
save('bolt_back',add(slide(.10,1400,7500)*.45,click([1520,2480,3900],.10,60),.085),.8);save('bolt_fwd',add(slide(.05,1400,7500)*.35,click([930,1710,2900,4300],.14,48,.9),.04),.95)
save('dry',click([2100,3500],.05,100,.5),.55);save('switch',add(slide(.22,300,2600)*.35,click([1500,2600],.06),.17,.5),.55);save('pin',add(click([3800,5600,7900],.12,38,.3),click([2700,4200],.08,60),.09,.6),.6);save('bounce',click([310,840,1420],.12,45,.35,300,3000),.7)
save('raise',add(slide(.18,260,2200)*.5,slide(.09,900,5000)*.2,.08),.4);save('melee',add(bp(N(.25),250,1800)*np.exp(-((T(.25)-.1)/.05)**2),click([140,260],.15,30,.7,100,1200),.12,.9),.8)
# footsteps
def step(kind,i):
    d=.26;th=nz(np.sin(PI2*np.cumsum(70+60*np.exp(-T(d)*40))/SR)*ex(d,32,.003))
    def gr(n,lo,hi,sp,k): # granular crunch
        x=np.zeros(int(d*SR))
        for _ in range(n): x=add(x,bp(N(.02),lo,hi)*ex(.02,k,.0005),max(0,min(.2,R.normal(.045,sp))),R.uniform(.2,1))[:int(d*SR)]
        return nz(x)
    heel=nz(bp(N(d),100,700)*ex(d,42,.002))
    if kind=='dirt': x=th*.7+heel*.6+gr(14,300,2600,.03,220)*.30
    if kind=='grass': x=th*.45+heel*.35+nz(bp(N(d),1500,7000)*np.exp(-((T(d)-.07)/.045)**2))*.34+gr(18,1800,8000,.04,260)*.24
    if kind=='forest': x=th*.55+heel*.45+gr(26,900,6000,.045,300)*.42
    if kind=='mud': q=T(d);sq=nz(np.sin(PI2*np.cumsum(260+420*q/d+60*np.sin(PI2*23*q))/SR)*np.exp(-((q-.11)/.04)**2)*bp(N(d),80,900));x=th*.7+nz(bp(N(d),200,1700)*np.exp(-((q-.06)/.05)**2))*.7+sq*.45
    if kind=='gravel': x=th*.5+gr(48,1200,7500,.04,240)*.8+heel*.3
    if kind=='concrete': x=th*.45+heel*.55+click([980,1870],.05,120,.55,900,6000).tolist().__len__()*0+add(np.zeros(int(d*SR)),click([620,1240],.05,120,.5,900,6000),.004,.5)[:int(d*SR)]+gr(6,2000,7000,.03,300)*.12
    if kind=='wood': x=th*.6+nz(modes(d,[118,196,312,455],[24,30,42,55],[1,.7,.45,.3]))*.75+heel*.35+(nz(np.sin(PI2*np.cumsum(480+60*np.sin(PI2*9*T(d)))/SR)*np.exp(-((T(d)-.13)/.04)**2))*.05 if i==2 else 0)
    if kind=='metal': x=th*.4+nz(modes(d,[210,540,905,1490,2310],[14,17,22,30,40],[.8,1,.7,.5,.3]))*.7+heel*.4
    return x
for k in ('dirt','grass','forest','mud','gravel','concrete','wood','metal'):
    for i in range(4): save(f'step_{k}{i}',step(k,i),R.uniform(.75,.9))
for i in range(4): save(f'cloth{i}',bp(N(.24),500,4200)*np.sin(np.pi*np.linspace(0,1,int(.24*SR)))**2*(1+.6*bp(N(.24),3,24)*8)+add(np.zeros(int(.24*SR)),click([2600,4100],.03,140,.3),.07+.03*i,.05)[:int(.24*SR)],.4)
# impacts
def crumbs(d,n,lo,hi,k=90,tail=.12):
    x=np.zeros(int(d*SR))
    for _ in range(n): x=add(x,bp(N(.018),lo,hi)*ex(.018,260),min(d-.03,.02+R.exponential(tail)),R.uniform(.05,.6))[:int(d*SR)]
    return x
for i in range(3):
    h=lambda lo,hi,k:nz(bp(N(.6),lo,hi)*ex(.6,k,.0003))
    save(f'hit_concrete{i}',h(500,6500,60)+nz(crumbs(.6,26,1200,7000))*.35);save(f'hit_dirt{i}',h(90,900,34)+nz(crumbs(.6,24,400,3000))*.22);save(f'hit_wood{i}',nz(modes(.6,[240+20*i,530,880],[42,55,70],[1,.8,.5]))+h(700,5000,70)*.6+nz(crumbs(.6,9,900,4000))*.2)
    save(f'hit_metal{i}',nz(modes(.7,[520+i*70,1380,2240,3650,5100],[9,12,16,22,30],[.7,1,.8,.6,.4]))[:int(.6*SR)]*.7+h(1500,9000,90));save(f'hit_flesh{i}',h(120,700,40)+nz(bp(N(.6),500,2200)*np.exp(-((T(.6)-.03)/.02)**2))*.4)
    save(f'glass{i}',add(h(2500,12000,45),sum(add(np.zeros(int(.9*SR)),modes(.25,[R.uniform(2600,8800),R.uniform(3000,9500)],[22,30],[1,.7]),R.exponential(.16),R.uniform(.05,.35))[:int(1.1*SR)][:int(.9*SR)] for _ in range(34)),0,.8))
    save(f'wood_break{i}',add(nz(modes(.5,[150,290,470,760],[20,26,34,45],[1,.8,.6,.4]))+nz(bp(N(.5),500,5000)*ex(.5,22))*.8,nz(crumbs(.6,16,600,4500,tail=.18))*.7,0))
    save(f'body{i}',nz(np.sin(PI2*np.cumsum(52+40*np.exp(-T(.5)*30))/SR)*ex(.5,15,.004))+nz(bp(N(.5),150,1200)*ex(.5,20,.004))*.5+add(np.zeros(int(.5*SR)),click([1700,2900],.06),.09,.12)[:int(.5*SR)]);save(f'prop{i}',nz(modes(.4,[170+i*40,350,610],[30,38,50],[1,.7,.4]))+h(300,2500,60)[:int(.4*SR)]*.4,.7)
for i in range(3):
    d=3.4;t=T(d);x=np.tanh((np.sin(PI2*np.cumsum(34+75*np.exp(-t*16))/SR)*np.exp(-t*3.4)*1.7+bp(N(d),40,700)*np.exp(-t*5)*1.6+bp(N(d),500,6500)*np.exp(-t*17)*1.3+bp(N(d),1500,11000)*np.exp(-t*70)*1.2)*1.6);x=add(x,conv(x[:int(.5*SR)],IO)[:int(3*SR)],0,.10);x=x[:int(d*SR)]+crumbs(d,90,500,5000,tail=.7)*.12;save(f'explo{i}',x,fade=.8)
    t=T(5.);x=bp(N(5.),22,170+50*i)*np.exp(-t*1.05)*np.minimum(1,t/.05)*(1+.6*nz(bp(N(5.),.5,5)));save(f'explo_far{i}',x,.8,fade=1.);t=T(6.5);x=bp(N(6.5),25,420)*np.exp(-t*.62)*(.35+np.clip(nz(bp(N(6.5),.6,6)),0,1))*np.minimum(1,t/.02);x=add(x,bp(N(.5),300,5000)*ex(.5,9,.002),.02,.5 if i==0 else .1);save(f'thunder{i}',x,fade=1.5)
# doors
t=T(.9);x=np.zeros_like(t);ph=np.cumsum(220+130*np.sin(PI2*.9*t)+50*nz(bp(N(.9),2,12)))/SR;x=bp(np.sign(np.sin(PI2*ph))*(.4+.6*np.abs(nz(bp(N(.9),4,20)))),350,3200)*np.sin(np.pi*t/.9)**.6*.4;save('door_open',add(click([700,1300],.09,60),x,.06,.8),.55);save('door_bang',nz(modes(.6,[95,168,270,410],[14,20,28,36],[1,.8,.5,.4]))+nz(bp(N(.6),200,3500)*ex(.6,30))*.6,.95)
# ambience loops
def slow(d,lo=.05,hi=.4): return nz(bp(N(d),lo,hi,3))
d=16.;w=bp(N(d),90,520)*(.55+.40*slow(d))+bp(N(d),1500,5200)*np.clip(.12+.16*slow(d,.08,.5),0,1);save('wind',looped(w,2),.7,True)
b=np.zeros(int(24*SR))
def caw(p): t=T(.32);f=p*(1+.18*np.sin(np.pi*t/.32));x=np.zeros_like(t);
def caw(p):
    t=T(.3);f=p*(1+.15*np.sin(np.pi*t/.3));ph=np.cumsum(f)/SR;x=sum(np.sin(PI2*ph*h)/h**.6 for h in range(1,12));x*=1+.7*np.sin(PI2*78*t);return nz(bp(x,700,3600)*np.sin(np.pi*t/.3)**.5)
def tweet():
    t=T(.11);f0=R.uniform(3300,5200);f=f0*(1+R.uniform(-.22,.22)*t/.11+.05*np.sin(PI2*42*t));return np.sin(PI2*np.cumsum(f)/SR)*np.sin(np.pi*t/.11)**2
for _ in range(5):
    at=R.uniform(0,20);p=R.uniform(430,560)
    for k in range(R.integers(2,5)): b=add(b,caw(p),at+k*.42,.5*R.uniform(.5,1))[:len(b)]
for _ in range(9):
    at=R.uniform(0,22)
    for k in range(R.integers(2,7)): b=add(b,tweet(),at+k*.17,.13)[:len(b)]
b=conv(b,IO)[:len(b)]*.05*9+b;save('birds',bp(b,300,6500),.5,True)
d=12.;rn=bp(N(d),900,9500,1)*.5+bp(N(d),200,1200)*.35
for _ in range(900): rn=add(rn,bp(N(.012),1500,9000)*ex(.012,330),R.uniform(0,11.9),R.uniform(.3,1.6))[:int(d*SR)]
save('rain',looped(rn,1.5),.6,True);dr=bp(N(d),180,2400)*.5
for _ in range(1300): f=R.uniform(500,1900);dr=add(dr,np.sin(PI2*f*T(.03))*ex(.03,150)*1.2,R.uniform(0,11.9),R.uniform(.2,1.4))[:int(d*SR)]
save('rain_roof',looped(dr,1.5),.6,True)
d=4.;t=T(d);g=sum(np.sin(PI2*f*t+k)*a for k,(f,a) in enumerate([(50,.9),(100,.7),(150,.5),(25,.5),(200,.25),(300,.18)]));g=np.tanh(g*(1+.35*np.sin(PI2*25*t)))+bp(N(d),300,3000)*(.5+.5*np.sign(np.sin(PI2*25*t)))*.35;save('generator',looped(g,1),.7,True)
save('hum',looped(sum(np.sin(PI2*50*k*t)*a for k,a in ((1,.6),(2,1),(3,.3),(4,.4),(6,.2))),1),.4,True)
d=4.;t=T(d);r=5.0;ph=(t*r)%1;bl=np.exp(-((ph-.12)/.075)**2);h=bp(N(d),60,480)*bl*2.6+np.sin(PI2*np.cumsum(30+24*bl)/SR)*bl*1.5+bp(N(d),700,3800)*(.22+.5*bl)+.10*np.sin(PI2*612*t)+.06*np.sin(PI2*1840*t);save('heli',looped(np.tanh(h*.8),1.),.85,True)
d=8.;f=bp(N(d),200,1400)*.35*(1+.4*slow(d,.3,2));f=f[:int(d*SR)]
for _ in range(170): f=add(f,bp(N(.02),900,7000)*ex(.02,240),R.uniform(0,7.9),R.uniform(.3,3)*R.random())[:int(d*SR)]
save('fire',looped(f,1),.6,True)
# body
for i in range(3):
    d=1.25;t=T(d);x=bp(N(d),350,1500)*np.exp(-((t-.34)/.16)**2)*.8+bp(N(d),450,2300)*np.exp(-((t-.86)/.20)**2)*(1);save(f'breath{i}',x,.6,fade=.05);d=.6;save(f'pain{i}',bp(sum(np.sin(PI2*np.cumsum((128+i*9)*(1.25-.5*T(d)/d))/SR*h)/h for h in range(1,16)),350,1700)*ex(d,8,.02)+bp(N(d),500,2400)*ex(d,12,.02)*.8,.6)
t=T(.8);save('heart',np.sin(PI2*46*t)*(np.exp(-((t-.08)/.045)**2)+.7*np.exp(-((t-.30)/.05)**2)),.9);t=T(3.2);save('ring',np.sin(PI2*4150*t)*np.exp(-t*1.4)*.5+np.sin(PI2*4163*t)*np.exp(-t*1.6)*.4,.35,fade=.5)
save('ui_move',click([1450],.03,170,.25),.25);save('ui_ok',add(click([640,960],.09,60,.2),click([1280],.06,80,.1),.045,.7),.4);save('ui_back',click([520,390],.09,60,.2),.35);save('squelch',bp(N(.12),700,3400)*ex(.12,12),.35)
t=T(1.8);save('obj',nz(np.sin(PI2*110*t)*np.exp(-t*2.2)+.5*np.sin(PI2*164.8*t)*np.exp(-t*2.8)+.3*bp(N(1.8),60,300)*np.exp(-t*4)),.5,fade=.5)
# score: low strings, sub pulses and metallic swells in D minor
def pad(fs,d,br=900):
    t=T(d);x=np.zeros_like(t)
    for f in fs:
        for dt in (-.35,0,.41): ph=PI2*(f*(1+dt*.004))*t+R.random()*6;x+=sum(np.sin(ph*h+h)/h**1.35 for h in range(1,9))
    return bp(x,35,br)*(1+.25*slow(d,.1,.8))
def seqpad(ch,each,br): 
    x=np.zeros(int(len(ch)*each*SR)+SR*2)
    for i,c in enumerate(ch): p=pad(c,each+2,br);e=np.minimum(1,np.minimum(T(each+2)/1.8,(each+2-T(each+2))/1.8));p=p[:len(e)]*e[:len(p)];x=add(x,p,i*each)
    n=int(len(ch)*each*SR);x[:SR*2]+=x[n:n+SR*2];return x[:n]
D2,A2,Bb,C3,F2,G2=73.42,55.,58.27,65.41,87.31,49.
m=nz(seqpad([[D2,D2*1.5,D2*2.378],[Bb,Bb*2,D2*2],[G2,G2*2,D2*1.5874],[A2,A2*1.5,A2*2.52]],8,650))
for i,(f,at) in enumerate([(587,2),(698,6),(659,10),(523,14),(587,18),(440,22),(466,26),(440,29)]): t=T(4);m=add(m,sum(np.sin(PI2*f*h*t)*np.exp(-t*(1.2+h*.7))/h**1.5 for h in (1,2,3)),at,.10)[:32*SR]
save('mus_menu',m,.6,True);x=nz(seqpad([[A2/2*1.335,D2],[D2/2,Bb]],12,320))+nz(bp(N(24.),900,3000)*np.clip(slow(24.,.05,.2),0,1)**2)*.06;save('mus_tense',x,.5,True)
bar=60/104*4;L=bar*8;x=nz(seqpad([[D2,D2*1.5],[D2,D2*1.4142],[Bb,Bb*2],[A2,A2*1.5]],bar*2,800))*.42;n=len(x)
for b_ in range(8):
    for q in range(16):
        at=(b_+q/16)*bar
        if q in (0,3,6,8,11,14): t=T(.32);k=np.sin(PI2*np.cumsum(44+70*np.exp(-t*38))/SR)*np.exp(-t*11);x=add(x,k,at,.85 if q in(0,8) else .5)[:n]
        f=[D2,D2,D2,D2*1.189][b_%4]*(2 if q%4==2 else 1);t=T(.16);x=add(x,bp(sum(np.sin(PI2*f*h*t)/h for h in range(1,10)),60,1300)*np.exp(-t*19),at,.17)[:n]
        if q%2==0: x=add(x,bp(N(.05),3500,10000)*ex(.05,90),at,.05+.05*(q%4==2))[:n]
        if q in (4,12): x=add(x,bp(N(.4),150,1900)*ex(.4,15,.001),at,.40)[:n]
save('mus_action',x,.62,True);print('sfx',len(os.listdir(OUT)))
