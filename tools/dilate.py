"""Fills RGB below alpha so mip levels do not darken card edges."""
import sys,numpy as np
from PIL import Image
for f in sys.argv[1:]:
    a=np.asarray(Image.open(f).convert('RGBA')).astype('f4')/255;rgb=a[...,:3].copy();al=a[...,3:];known=(al>.5).astype('f4');acc=rgb*known;w=known.copy();out=rgb.copy();have=known[...,0]>0
    H,W=al.shape[:2];p=acc;q=w
    for k in range(9):
        h,l=p.shape[0]//2,p.shape[1]//2
        if h<1 or l<1: break
        p=p[:h*2,:l*2].reshape(h,2,l,2,3).sum((1,3));q=q[:h*2,:l*2].reshape(h,2,l,2,1).sum((1,3));f_=2**(k+1)
        up=np.repeat(np.repeat(p/np.maximum(q,1e-6),f_,0),f_,1)[:H,:W];uq=np.repeat(np.repeat(q,f_,0),f_,1)[:H,:W,0]>0;m=uq&~have;out[m]=up[m];have|=m
    Image.fromarray((np.dstack([out,al])*255).clip(0,255).astype('u1'),'RGBA').save(f)
