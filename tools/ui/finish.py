# finish.py <u|d|v|s>: legt Triebwerksglut und Lichtschein auf das Bild von poster.py, spiegelt es (Bug nach links),
# blendet angeschnittene Schiffe am Rand aus und schreibt assets/fleet_<f>.webp
import os,sys,json,numpy as np
from PIL import Image
from scipy import ndimage as nd
HIER=os.path.dirname(os.path.abspath(__file__)); OUT=os.path.join(os.environ.get('WERK','/tmp/relief/'),'ui'); f=sys.argv[1]; a=np.asarray(Image.open(os.path.join(OUT,f+'.png')).convert('RGBA')).astype(float)/255; h,w,_=a.shape; rgb,al=a[...,:3]*a[...,3:],a[...,3:].copy()
col=np.array({'u':(.35,.70,1.0),'d':(1.0,.45,.16),'v':(.40,.92,1.0),'s':(.55,1.0,.10)}[f]); yy,xx=np.mgrid[0:h,0:w].astype(float); L=np.zeros((h,w,3))
for x,y,x2,y2,r in json.load(open(os.path.join(OUT,f+'.json'))):
    r=max(r,1.2); d=np.array([x2-x,y2-y]); ln=np.hypot(*d)+1e-6; d/=ln; ln=min(ln,r*16); u=(xx-x)*d[0]+(yy-y)*d[1]; v=np.abs(-(xx-x)*d[1]+(yy-y)*d[0]); t=np.clip(u/ln,0,1)
    b=np.exp(-(v/(r*(.95-.55*t)))**2)*(u>-r*.3)*(1-t)**1.6*np.clip(1-(u-ln)/r,0,1); L+=b[...,None]*(col*.75+.5*np.exp(-(v/(r*.45))**2)[...,None]*(1-t)[...,None]**2*np.array([1,1,1])); L+=np.exp(-((xx-x)**2+(yy-y)**2)/(r*2.6)**2)[...,None]*col*.35
hi=np.maximum(a[...,:3]*a[...,3:]-.72,0)*np.array([1.0,1.0,1.0]); g=sum(nd.gaussian_filter(hi,(s,s,0))*k for s,k in ((2.5,.7),(8,.7),(26,.6)))
back=(1-al)      # Glut liegt hinter dem Rumpf, der Schein darüber
rgb=rgb+L*(.12+.88*back)+g*.9; al=np.clip(al+(L.max(-1,keepdims=True)*back+g.max(-1,keepdims=True)*.8*back),0,1); out=np.clip(rgb/np.maximum(al,1e-4),0,1)
a=np.asarray(Image.fromarray((np.concatenate([out,al],-1)*255+.5).astype('u1')).transpose(Image.FLIP_LEFT_RIGHT)).astype(float)
sm=lambda p,q,v:(lambda t:t*t*(3-2*t))(np.clip((v-p)/(q-p),0,1)); y,x=np.mgrid[0:h,0:w]
a[...,3]*=(1-(1-sm(150,360,x))*(1-sm(332,352,y)))*np.where((y>470)&(y<620),1-sm(1405,1450,x),1)*sm(0,24,x)*sm(0,20,w-1-x)*sm(90,150,y)
Image.fromarray(a.astype('u1')).crop((60,90,1500,900)).save(os.path.join(HIER,'../../assets/fleet_%s.webp'%f),quality=88,method=6)
