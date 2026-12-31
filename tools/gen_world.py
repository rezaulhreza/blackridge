"""Bakes terrain height, ground masks and vegetation placement into assets/gen. Layout constants mirror src/world/layout.gd."""
import numpy as np, os
from PIL import Image, ImageFilter
R=np.random.default_rng(7741); N=641; HALF=320.0
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','assets','gen')
xs=np.linspace(-HALF,HALF,N); X,Z=np.meshgrid(xs,xs)
def noise(scale,seed,n=N):
    r=np.random.default_rng(seed); k=int(np.ceil(640/scale))+3
    g=r.standard_normal((k,k)).astype('f4'); im=Image.fromarray(g)
    step=int(round(scale*(n-1)/640)); big=np.asarray(im.resize(((k)*step,(k)*step),Image.BICUBIC))
    return big[step:step+n,step:step+n]
def sm(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def catmull(p,per=24):
    p=np.array(p,float); q=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]); o=[]
    for i in range(1,len(q)-2):
        for t in np.linspace(0,1,per,endpoint=False):
            a,b,c,d=q[i-1:i+3]; o.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    o.append(p[-1]); return np.array(o)
ROADS=[ # points, half width, kind
 ([(-160,320),(-150,240),(-138,170),(-112,105),(-82,62),(-55,34),(-10,14),(45,-2),(92,-28),(140,-40),(200,-52),(320,-70)],3.4,'main'),
 ([(-58,36),(-74,-4),(-92,-50),(-108,-96),(-118,-150),(-126,-220),(-130,-320)],2.5,'track'),
 ([(120,-128),(84,-152),(30,-160),(-30,-150),(-80,-142),(-114,-134)],2.2,'track'),
 ([(-82,62),(-104,44),(-128,22),(-150,4)],2.2,'track')]
PADS=[ # cx,cz,hx,hz,falloff
 (-70,40,62,46,34),(124,-90,64,54,26),(-104,-172,46,38,30),(36,2,15,12,14)]
H=7.6*noise(170,1)+4.2*noise(80,2)+2.0*noise(34,3)+.55*noise(13,4)+.16*noise(5,5)
H*= .82
edge=np.maximum(abs(X),abs(Z)); H+=sm(215,312,edge)*(17+5*noise(60,9))
base=H.copy()
for cx,cz,hx,hz,f in PADS:
    dx=np.maximum(abs(X-cx)-hx,0);dz=np.maximum(abs(Z-cz)-hz,0);d=np.hypot(dx,dz)
    core=(d<=0); h=base[core].mean(); keep=.10 if cx!=124 else .02
    w=1-sm(0,f,d); H=H*(1-w)+(h+keep*(base-h))*w
def dist(poly):
    D=np.full((N,N),1e9);HT=np.zeros((N,N));S=np.zeros((N,N));sd=np.zeros((N,N))
    P=catmull(poly); seg=np.linalg.norm(np.diff(P,axis=0),axis=1); L=np.r_[0,np.cumsum(seg)]
    ix=np.clip(((P+HALF)).round().astype(int),0,N-1); h=H[ix[:,1],ix[:,0]].copy()
    k=np.hanning(33);k/=k.sum(); h=np.convolve(np.pad(h,16,'edge'),k,'valid')
    for i in range(len(P)-1):
        a,b=P[i],P[i+1];d=b-a;l2=(d@d)
        x0,x1=min(a[0],b[0])-26,max(a[0],b[0])+26;z0,z1=min(a[1],b[1])-26,max(a[1],b[1])+26
        s=(slice(max(int(z0+HALF),0),max(int(z1+HALF)+2,0)),slice(max(int(x0+HALF),0),max(int(x1+HALF)+2,0)))
        px=X[s]-a[0];pz=Z[s]-a[1]
        if px.size==0: continue
        t=np.clip((px*d[0]+pz*d[1])/l2,0,1);ex=px-t*d[0];ez=pz-t*d[1];dd=np.hypot(ex,ez);m=dd<D[s]
        D[s]=np.where(m,dd,D[s]);HT[s]=np.where(m,h[i]+(h[i+1]-h[i])*t,HT[s]);S[s]=np.where(m,L[i]+t*seg[i],S[s])
        sd[s]=np.where(m,np.sign(px*d[1]-pz*d[0])*dd,sd[s])
    return D,HT,S,sd,P
road=np.zeros((N,N));clear=np.full((N,N),1e9);polys=[];ruts=np.zeros((N,N));tr=np.zeros((N,N))
for pts,hw,kind in ROADS:
    D,HT,S,sd,P=dist(pts);polys.append(P)
    w=1-sm(hw+.4,hw+7.5,D); H=H*(1-w)+(HT-.10)*w
    H-=np.exp(-((D-(hw+1.9))/.9)**2)*.22
    r=np.exp(-((D-.92)/.34)**2)*(.10 if kind=='track' else .07); H-=r; ruts=np.maximum(ruts,r*10)
    road=np.maximum(road,1-sm(hw-.9,hw+1.0,D+.9*noise(7,20)*.6)); clear=np.minimum(clear,D-hw)
# craters: shelling around the village, checkpoint and landing zone
CR=[(-96,86,3.2),(-31,58,2.6),(-40,8,2.4),(12,30,3.4),(24,-18,2.8),(-86,-120,3.0),(-128,-186,3.6),(-76,-196,2.7),(-140,-140,2.5),(70,-6,3.0),(-20,-60,3.1),(-118,130,2.6)]
crat=np.zeros((N,N))
for cx,cz,r in CR:
    d=np.hypot(X-cx,Z-cz)/r; H+=np.where(d<1,-.32*r*(1-d*d),0)+.13*r*np.exp(-((d-1.12)/.22)**2); crat=np.maximum(crat,1-sm(.9,1.9,d+.2*noise(5,30)))
# masks: R road/mud, G grass, B hardstanding gravel, A puddle
pad=lambda i,g=0:(1-sm(g,g+10,np.hypot(np.maximum(abs(X-PADS[i][0])-PADS[i][2],0),np.maximum(abs(Z-PADS[i][1])-PADS[i][3],0))))
open_=np.clip(np.maximum.reduce([pad(0,6),pad(2,14),pad(3),1-sm(4,16,clear)]),0,1)
meadow=sm(.25,.95,noise(95,40)+.35*noise(30,41)); 
grass=np.clip(np.maximum(open_*.95,meadow*.9)+.18*noise(9,42),0,1)*(1-road)
ind=1-sm(-2,2.5,np.maximum(abs(X-124)-58,abs(Z+90)-48)+1.8*noise(8,43)); gravel=np.clip(ind,0,1)
mud=np.clip(np.maximum.reduce([road,crat*.95,sm(.9,1.6,noise(16,44)+.4*noise(6,45))*open_*.8*(1-gravel)]),0,1)
pud=np.clip(sm(.35,.9,noise(11,46)+.35*noise(5,47))*np.maximum(road*.75,mud*.65)+ruts*sm(.0,.7,noise(14,48))*road+gravel*sm(1.05,1.5,noise(17,49)+.3*noise(6,50)),0,1)
grass*=(1-gravel)*(1-crat)
gy,gx=np.gradient(H); nrm=np.dstack([-gx,np.ones_like(gx),-gy]);nrm/=np.linalg.norm(nrm,axis=2,keepdims=True)
steep=np.hypot(gx,gy)
os.makedirs(OUT,exist_ok=True)
H.astype('<f4').tofile(f'{OUT}/heights.bin')
(np.dstack([mud,grass,gravel,pud])*255).clip(0,255).astype('u1').tofile(f'{OUT}/splat.bin')
((nrm[:,:,[0,2,1]]*.5+.5)*255).astype('u1').tofile(f'{OUT}/tnormal.bin')
# vegetation
def at(A,x,z): return A[np.clip((z+HALF).round().astype(int),0,N-1),np.clip((x+HALF).round().astype(int),0,N-1)]
def hgt(x,z):
    u=np.clip(x+HALF,0,N-1.001);v=np.clip(z+HALF,0,N-1.001);i=u.astype(int);j=v.astype(int);fx=u-i;fz=v-j
    return H[j,i]*(1-fx)*(1-fz)+H[j,i+1]*fx*(1-fz)+H[j+1,i]*(1-fx)*fz+H[j+1,i+1]*fx*fz
def grid(step,jit,lo=-HALF+2,hi=HALF-2):
    g=np.arange(lo,hi,step);a,b=np.meshgrid(g,g);a=a.ravel()+R.uniform(-jit,jit,a.size)*step;b=b.ravel()+R.uniform(-jit,jit,b.size)*step
    m=(abs(a)<HALF-1)&(abs(b)<HALF-1);return a[m],b[m]
dens=(1-sm(.15,.7,open_))*(1-.86*meadow)*(1-sm(-14,-2,-np.maximum(abs(X-124)-70,abs(Z+90)-60)))
dens=np.maximum(dens,sm(236,262,edge)*.95)
x,z=grid(6.4,.46);keep=R.random(x.size)<at(dens,x,z)*.86;keep&=at(clear,x,z)>4.5;x,z=x[keep],z[keep]
ty=(R.random(x.size)<.42).astype('f4');sc=R.uniform(.72,1.22,x.size)
# lone trees in the village and near the landing zone for cover
lx=np.array([-118,-101,-30,-22,-109,-48,-84,-128,-64,-142,-150,-70,18,52]);lz=np.array([62,12,72,40,78,-6,96,-150,-150,-196,-160,-206,18,-22]);
x=np.r_[x,lx];z=np.r_[z,lz];ty=np.r_[ty,np.zeros(lx.size)];sc=np.r_[sc,R.uniform(.8,1.05,lx.size)]
np.c_[x,hgt(x,z)-.12,z,R.uniform(0,6.283,x.size),sc,ty].astype('<f4').tofile(f'{OUT}/trees.bin');print('trees',x.size)
x,z=grid(.92,.5,-256,256);g=at(grass,x,z);k=(R.random(x.size)<np.clip(g*1.5,0,1)**1.2*.96)&(at(mud,x,z)<.45)&(at(clear,x,z)>.2);x,z=x[k],z[k]
np.c_[x,hgt(x,z)-.03,z,R.uniform(0,6.283,x.size),R.uniform(.55,1.25,x.size)*(.6+.6*at(sm(-.6,1.,noise(24,60)),x,z)),R.random(x.size)].astype('<f4').tofile(f'{OUT}/grass.bin');print('grass',x.size)
x,z=grid(3.6,.5,-262,262);f=at(dens,x,z);k=(R.random(x.size)<(.06+.34*f))&(at(mud,x,z)<.3)&(at(gravel,x,z)<.2)&(at(clear,x,z)>1.5);x,z=x[k],z[k]
kind=R.choice([0,1,2,3,4,5,6],x.size,p=[.42,.13,.12,.12,.08,.09,.04]).astype('f4')
np.c_[x,hgt(x,z)-.04,z,R.uniform(0,6.283,x.size),R.uniform(.7,1.3,x.size),kind].astype('<f4').tofile(f'{OUT}/under.bin');print('under',x.size)
print('height range',H.min(),H.max(),'village',H[361,250],'ind',H[230,444],'lz',H[148,216])
# preview
pv=np.dstack([mud*150+gravel*120+40,grass*120+40+dens*60,pud*200+30]).clip(0,255);pv*=(.6+.4*np.clip(1-gx*2-gy*2,0,1.5))[:,:,None];Image.fromarray(pv.clip(0,255).astype('u1')).save(os.path.join(OUT,'../../shots/map.png'))
