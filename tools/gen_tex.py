"""Bakes uniforms, sprites, decals and noise into assets/gen."""
import numpy as np, os, struct, json, io
from PIL import Image, ImageFilter, ImageDraw
A=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets');G=A+'/gen'
def tn(n,cells,seed,oct=4):
    o=np.zeros((n,n));amp=1
    for k in range(oct):
        c=cells*2**k;r=np.random.default_rng(seed+k).standard_normal((c,c)).astype('f4');r=np.pad(r,2,'wrap')
        s=n//c;im=np.asarray(Image.fromarray(r).resize(((c+4)*s,(c+4)*s),Image.BICUBIC))[2*s:2*s+n,2*s:2*s+n];o[:im.shape[0],:im.shape[1]]+=im*amp;amp*=.5
    return o
def norm(a): return (a-a.min())/(a.max()-a.min())
def sm(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def nm(h,s):
    gy,gx=np.gradient(h);n=np.dstack([-gx*s,gy*s,np.ones_like(h)]);n/=np.linalg.norm(n,axis=2,keepdims=True);return ((n*.5+.5)*255).astype('u1')
# ---- uniforms
b=open(A+'/chars/soldier.glb','rb').read();n=struct.unpack('<I',b[12:16])[0];j=json.loads(b[20:20+n]);bn=b[28+n:]
v=j['bufferViews'][j['images'][1]['bufferView']];src=Image.open(io.BytesIO(bn[v.get('byteOffset',0):][:v['byteLength']])).convert('RGB').resize((2048,2048),Image.LANCZOS)
med=np.asarray(src.filter(ImageFilter.MedianFilter(9)).filter(ImageFilter.MedianFilter(9))).astype(float)/255;raw=np.asarray(src).astype(float)/255
lum=raw.mean(2);ml=med.mean(2);warm=sm(.10,.22,med[:,:,0]-med[:,:,2]);warm=np.asarray(Image.fromarray((warm*255).astype('u1')).filter(ImageFilter.GaussianBlur(1.5)))/255.
det=np.clip(lum/np.maximum(ml,.05),.55,1.25);det=1+(det-1)*.45
big=tn(2048,16,3,4);big2=tn(2048,16,9,4);sp=tn(2048,64,15,3);weave=1+.07*np.sin(np.arange(2048)*2.2)[None,:]*np.sin(np.arange(2048)*2.2)[:,None]
dirt=norm(tn(2048,8,27,5))
def uniform(name,cols,dark,rough):
    c=np.array(cols)/255.;m=np.ones((2048,2048,3))*c[0]
    for i,(f,t) in enumerate([(big,.35),(big2,.6),(sp,1.0)]): w=sm(t-.05,t+.05,f)[:,:,None];m=m*(1-w)+c[i+1]*w
    m*=(det*weave)[:,:,None];d=np.array(dark)/255.*(.55+1.1*np.clip(lum,0,.5))[:,:,None]*weave[:,:,None]
    o=m*warm[:,:,None]+d*(1-warm[:,:,None]);mud=np.array([62,52,40])/255.;w=(sm(.55,.85,dirt)*.5)[:,:,None];o=o*(1-w)+mud*w*(.8+.4*det[:,:,None])
    Image.fromarray((o.clip(0,1)*255).astype('u1')).save(f'{G}/{name}.png')
uniform('uni_ally',[(104,100,76),(72,78,54),(56,50,38),(128,120,94)],(70,70,58),.9)
uniform('uni_enemy',[(74,76,72),(48,52,50),(34,36,37),(96,94,86)],(46,46,46),.9)
uniform('uni_player',[(98,97,76),(68,75,54),(54,50,40),(120,114,90)],(58,58,50),.9)
import sys
if 'uniforms' in sys.argv: sys.exit()
# ---- sprites
S=256;yy,xx=np.mgrid[0:S,0:S];r=np.hypot(xx-S/2+.5,yy-S/2+.5)/(S/2)
f=norm(tn(S,4,50,5));a=np.clip(sm(1,.15,r+.55*(f-.5))*(.35+.9*f),0,1);l=np.clip(.62+.5*(f-.5)+.25*(-(yy/S-.5)),0,1)
def rgba(l,a,name): Image.fromarray((np.dstack([l,l,l,a])*255).clip(0,255).astype('u1'),'RGBA').save(f'{G}/{name}.png')
rgba(l,a*sm(1,.8,r),'smoke')
f2=norm(tn(S,8,60,4));rgba(np.clip(.5+.7*(f2-.5),0,1),np.clip(sm(.55,.8,f2)*sm(1,.3,r)*1.3,0,1),'dirt')
rgba(np.ones((S,S)),np.clip(np.exp(-(r*3.2)**2),0,1),'glow')
th=np.arctan2(yy-S/2,xx-S/2);star=np.zeros((S,S))
rr=np.random.default_rng(4)
for k in range(9): star=np.maximum(star,np.exp(-((np.angle(np.exp(1j*(th-rr.uniform(0,6.28)))))/(.10+.12*rr.random()))**2)*np.exp(-(r/(.35+.5*rr.random()))**2*2))
fl=np.clip(np.exp(-(r*4)**2)*1.6+star*(.6+.7*f),0,1);Image.fromarray((np.dstack([fl**.5,fl**1.0*.85,fl**1.8*.6,fl])*255).clip(0,255).astype('u1'),'RGBA').save(f'{G}/flash.png')
# ---- decals (albedo rgba + normal)
D=128;yy,xx=np.mgrid[0:D,0:D];r=np.hypot(xx-D/2,yy-D/2)/(D/2);th=np.arctan2(yy-D/2,xx-D/2)
def ang(seed,k=14):
    q=np.random.default_rng(seed).random(k);q=np.r_[q,q[:1]];return np.interp((th+np.pi)/(2*np.pi)*k,np.arange(k+1),q)
for i in range(3):
    n_=norm(tn(D,8,70+i*5,3));R=.26+.34*ang(80+i);cr=1-sm(R*.75,R,r+.12*(n_-.5));hole=1-sm(.07,.13,r);dust=(1-sm(.4,1,r+.3*(n_-.5)))*.35
    col=(np.array([.66,.63,.58])*cr[...,None]+np.array([.72,.69,.63])*(1-cr[...,None]))*(1-.93*hole[...,None])*(.75+.5*n_[...,None]);al=np.maximum(cr*.95,dust)
    Image.fromarray((np.dstack([col,al])*255).clip(0,255).astype('u1'),'RGBA').save(f'{G}/hole_concrete{i}.png');Image.fromarray(nm(-cr*(1-r)*6-hole*5+n_*cr*2,1.3)).save(f'{G}/hole_concrete{i}_n.png')
    R=.15+.05*ang(90+i);hole=1-sm(R*.6,R*.8,r);rim=np.exp(-((r-R)/.05)**2);bare=1-sm(R,R+.12*(.6+ang(95+i)),r)
    col=np.array([.55,.55,.56])*(bare*.9)[...,None]*(1-hole[...,None])+.012;Image.fromarray((np.dstack([col,np.maximum(bare,hole)])*255).clip(0,255).astype('u1'),'RGBA').save(f'{G}/hole_metal{i}.png');Image.fromarray(nm(rim*4-hole*8,1.2)).save(f'{G}/hole_metal{i}_n.png')
    st=np.clip(1-sm(.0,.5+.5*n_,np.hypot((xx-D/2)/(D*.10),(yy-D/2)/(D*.42))),0,1);hole=1-sm(.09,.15,r)
    col=np.array([.62,.47,.30])*(1-.95*hole[...,None])*(.6+.6*n_[...,None]);Image.fromarray((np.dstack([col,np.maximum(st,hole)])*255).clip(0,255).astype('u1'),'RGBA').save(f'{G}/hole_wood{i}.png');Image.fromarray(nm(-hole*8-st*2,1.2)).save(f'{G}/hole_wood{i}_n.png')
    n2=norm(tn(D,8,120+i*7,4));bl=np.clip(sm(.62,.35,r+.75*(n2-.5)),0,1);Image.fromarray((np.dstack([np.full((D,D),.19),np.full((D,D),.012),np.full((D,D),.010),bl*.92])*255).astype('u1'),'RGBA').save(f'{G}/blood{i}.png')
n_=norm(tn(D,4,140,5));sc=np.clip(sm(1,.2,r+.8*(n_-.5)),0,1);Image.fromarray((np.dstack([np.full((D,D,3),.035),sc*.93])*255).astype('u1'),'RGBA').save(f'{G}/scorch.png')
# ---- noise for shaders
Image.fromarray((np.dstack([norm(tn(512,4,200,6)),norm(tn(512,8,210,5)),norm(tn(512,32,220,4))])*255).astype('u1')).save(f'{G}/noise.png')
# hessian for sandbags
w=512;q=np.arange(w);h=.5+.25*np.sin(q*2*np.pi/8)[None,:]*np.sign(np.sin(q*2*np.pi/16))[:,None]+.25*np.sin(q*2*np.pi/8)[:,None];nz=norm(tn(w,8,300,5))
c=np.array([.46,.41,.31])*(.55+.4*h+.35*(nz-.5))[...,None];Image.fromarray((c.clip(0,1)*255).astype('u1')).save(f'{A}/tex/hessian_diff.jpg',quality=92);Image.fromarray(nm(h*2+nz*3,1.0)).save(f'{A}/tex/hessian_nor.jpg',quality=95);Image.fromarray((np.dstack([np.full((w,w),.95),np.full((w,w),.95),np.zeros((w,w))])*255).astype('u1')).save(f'{A}/tex/hessian_arm.jpg')
# gunmetal: fine grain with edge wear noise
g=norm(tn(w,64,310,3));s=norm(tn(w,8,320,5));c=(.052+.02*(g-.5)+.03*sm(.72,.95,s))[...,None]*np.array([1,1.0,1.03]);Image.fromarray((c.clip(0,1)*255).astype('u1')).save(f'{A}/tex/gunmetal_diff.jpg',quality=95);Image.fromarray(nm(g*.7,1.0)).save(f'{A}/tex/gunmetal_nor.jpg',quality=95);Image.fromarray((np.dstack([np.ones((w,w)),np.clip(.46+.14*(g-.5)-.14*sm(.65,.9,s),0,1),np.full((w,w),.75)])*255).astype('u1')).save(f'{A}/tex/gunmetal_arm.jpg',quality=95)
g=norm(tn(w,128,330,2));c=(.040+.022*(g-.5))[...,None]*np.array([1,1,.97]);Image.fromarray((c.clip(0,1)*255).astype('u1')).save(f'{A}/tex/polymer_diff.jpg',quality=95);Image.fromarray(nm(g*2.2,1.0)).save(f'{A}/tex/polymer_nor.jpg',quality=95);Image.fromarray((np.dstack([np.ones((w,w)),np.full((w,w),.72),np.zeros((w,w))])*255).astype('u1')).save(f'{A}/tex/polymer_arm.jpg',quality=95)
print('ok')
# chain-link mesh with alpha
w=256;yy,xx=np.mgrid[0:w,0:w]/w;a1=np.abs(((xx+yy)*2)%1-.5);a2=np.abs(((xx-yy)*2)%1-.5);d=np.maximum(a1,a2);al=sm(.445,.475,d);c=np.dstack([np.full((w,w),.34)*(.6+.8*np.minimum(1,(d-.44)*18).clip(0,1))]*3)
Image.fromarray((np.dstack([c,al])*255).clip(0,255).astype('u1'),'RGBA').save(f'{G}/chainlink.png')
