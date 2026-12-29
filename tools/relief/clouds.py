# clouds.py: Wolkenkarte für alle Planeten, mit Wirbeln, waagerecht kachelbar
import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/'); os.makedirs(WERK+'bk',exist_ok=True)
import numpy as np
from scipy import ndimage as nd
from PIL import Image
w,h=2048,1024; R=np.random.default_rng(3); fx=np.fft.fftfreq(w)*w; fy=np.fft.fftfreq(h)*h*2; r=np.hypot(*np.meshgrid(fx,fy)); r[0,0]=1
def N(lo,p,hi=600): a=np.fft.ifft2(np.fft.fft2(R.standard_normal((h,w)))*r**-p*(r>=lo)*np.exp(-(r/hi)**2)).real; return a/a.std()
Y,X=np.mgrid[0:h,0:w].astype('f4'); lat=(Y/h-.5)*np.pi
psi=N(5,2.7,60)*26+N(14,2.4,120)*7; zon=np.sin(lat*6)*2.2   # Stromfunktion: Wirbel und Windbänder
for _ in range(9):   # Tiefdruckgebiete
    cx,cy=R.uniform(0,w),h*(.5+R.choice([-1,1])*R.uniform(.12,.33)); s=R.uniform(34,85); dx=(X-cx+w/2)%w-w/2; psi+=R.choice([1,1,.7])*70*np.exp(-(dx**2+(Y-cy)**2)/2/s**2)*np.sign(cy-h/2)
u=nd.sobel(psi,0,mode='wrap')/8+zon; v=-nd.sobel(psi,1,mode='wrap')/8; c=N(7,1.55)*.8+N(3,2.2,40)*.7+.5*np.cos(lat*5.2)
x,y=X.copy(),Y.copy()
for i in range(70): x,y=x-nd.map_coordinates(u,[y,x],order=1,mode='grid-wrap')*.9,y-nd.map_coordinates(v,[y,x],order=1,mode='grid-wrap')*.9
c=nd.map_coordinates(c,[y,x],order=1,mode='grid-wrap'); c=c+.22*N(60,1.3); c=(c-np.percentile(c,42))/(np.percentile(c,98)-np.percentile(c,42)); c=np.clip(c,0,1)**.85
im=Image.fromarray((c*255).astype('u1')).resize((1024,512),Image.LANCZOS); im.convert('RGB').save(SPIEL+'assets/clouds.webp',quality=86,method=6)
