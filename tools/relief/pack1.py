# Einzelnes Schiff in zwei Testbilder: a = Farbe + Höhe, b = Normale xy + Licht + Team
import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/'); os.makedirs(WERK+'bk',exist_ok=True)
import numpy as np,sys
from scipy import ndimage as nd
from PIL import Image
def down(x,k=2):
    h,w=x.shape[:2]; h-=h%k; w-=w%k; x=x[:h,:w]; return x.reshape(h//k,k,w//k,k,*x.shape[2:]).mean((1,3))
def trim(h,k):   # Unterseite wegnehmen: Vom Rand abwärts wölbt sich der Rumpf nach innen, das sieht man von oben nicht
    o=h>.02; rim=o&~nd.binary_erosion(o,iterations=5); c=k*float(np.percentile(h[rim],45)); top=float(h.max()); f=.05*top
    return np.where(o,np.maximum(h-c,f+.10*np.minimum(h,c)),0)
def tex(n):
    d=np.load(WERK+'bk/%s.npz'%n); m=d['m']; h=d['h']; a=d['a'].astype('f4'); c=d['c'].astype('f4'); ao=d['ao'].astype('f4')
    r=9; y,x=np.ogrid[-r:r+1,-r:r+1]; fp=x*x+y*y<=r*r//4; op=nd.grey_opening(h,footprint=fp); h=np.where(h-op>.05,op+.035,h)   # Rohre und Masten nicht bis zum Boden ziehen
    h=trim(h,.92 if n[:2] in('r_',) else .55 if n[0]!='n' or n=='n_mine' else .30)
    c=np.where((m==5)[...,None]|(m==4)[...,None],.02,c); ao=np.clip(ao*1.15,0,1)
    col=np.clip(c,0,1)*(.30+.70*ao[...,None])
    w=(h>0).astype('f4'); cw=down(w); A=down(col*w[...,None])/np.maximum(cw,1e-3)[...,None]; H=down(h); N=d['n'].astype('f4')*w[...,None]; N=down(N); N/=np.maximum(np.linalg.norm(N,axis=-1,keepdims=True),1e-3)
    E=down(((m==5)|(m==4)).astype('f4')); T=down(((m==3)|(m==4)).astype('f4'))
    if n=='n_sat': T*=.30; A=A*.55
    top=float(H.max()); H=H/top; d=dict(d); d['zr']=float(d['zr'])*top; return A**(1/2.2),H,N,E,T,d
