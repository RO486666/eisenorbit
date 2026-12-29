# nebula.py: kachelbarer Nebel als drei Schichten (R kühler Schleier, G warmer Schleier, B helle Fäden), Staubbahnen schon abgezogen; dazu Sterne
import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/'); os.makedirs(WERK+'bk',exist_ok=True)
import numpy as np
from scipy import fft as F, ndimage as nd
from PIL import Image
n=2048; G=SPIEL+'assets/'; f=np.fft.fftfreq(n)*n; fx,fy=np.meshgrid(f,f[:n//2+1] if 0 else f); r=np.hypot(fx,fy); r[0,0]=1
def N(seed,lo,p=1.75,hi=700):   # lo = größte Beulen je Kachel
    R=np.random.default_rng(seed); s=np.fft.fft2(R.standard_normal((n,n))); a=np.fft.ifft2(s*r**-p*(r>=lo*.6)*np.exp(-(r/hi)**2)).real; o=np.argsort(np.argsort(a,axis=None)).reshape(n,n)/n/n; return o.astype('f4')
sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
Y,X=np.mgrid[0:n,0:n].astype('f4')
def warp(a,k,s):
    u,v=N(s,3,2.2,60)-.5,N(s+1,3,2.2,60)-.5; return nd.map_coordinates(a,[Y+u*k,X+v*k],order=1,mode='grid-wrap')
cloud=warp(N(11,2,1.85),420,90); body=N(12,1,2.6,40); cool=sm(.40,.95,cloud)*sm(.30,.85,body); warmb=N(15,1,2.6,40); warm=sm(.42,.96,warp(N(14,2,1.9),420,92))*sm(.40,.92,warmb)
fil=N(21,4,1.7); fil=warp(fil,300,94); rid=1-np.abs(2*fil-1); fil=sm(.86,1,rid)*np.clip(cool+warm,0,1); fine=N(22,14,1.5); fil*=.5+fine
dust=warp(N(31,3,1.9),360,96); d=sm(.55,.86,dust)*(.35+.65*sm(.1,.5,cool+warm)); keep=(1-.88*d); det=.72+.56*N(23,20,1.35)
rim=np.clip(d-np.roll(d,(9,-7),(0,1)),0,1)*np.clip(cool+warm,0,1)   # Staubkanten fangen Licht
o=np.dstack([cool**1.25*keep*det,warm**1.25*keep*det,np.clip(fil*.8*keep+rim*1.1,0,1)]); o=np.clip(o,0,1)
print([round(float(o[...,i].mean()),3) for i in range(3)])
Image.fromarray((np.sqrt(o)*255+.5).astype('u1')).save(G+'nebula.webp',quality=84,method=6)
R=np.random.default_rng(5); m=1024
for i,(cnt,big) in enumerate(((900,0),(170,8))):
    im=np.zeros((m,m,3),'f4'); mag=R.random(cnt)**(5 if i==0 else 3)*1.6+.05; px=R.integers(0,m,(cnt,2)); warmth=R.random(cnt)[:,None]; col=np.array([1,.80,.60])*(1-warmth)+np.array([.68,.82,1])*warmth; col=.45*col+.55
    for q,k,c in zip(px,mag,col): im[q[0],q[1]]+=k*c
    im=nd.gaussian_filter(im,(.7,.7,0),mode='wrap')*3.6; fl=np.zeros_like(im)
    for _ in range(big):
        x,y=R.integers(0,m,2); k=R.uniform(.45,1); c=np.array([1,.86,.70]) if R.random()<.5 else np.array([.74,.87,1])
        for d in range(-22,23): g=k*(1-abs(d)/23)**4; fl[(y+d)%m,x]+=g*c*.8; fl[y,(x+d)%m]+=g*c
        fl[y,x]+=3*c
    im+=nd.gaussian_filter(fl,(.55,.55,0),mode='wrap')+nd.gaussian_filter(fl,(5,5,0),mode='wrap')*3.0
    im=np.clip(im,0,1); al=im.max(2,keepdims=True); Image.fromarray((np.dstack([im/np.maximum(al,1e-4),al])*255+.5).astype('u1')).save(G+'stars_%d.png'%i,optimize=True)
