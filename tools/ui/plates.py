# plates.py: malt die Platten der Oberfläche nach assets/ui.png, sechs Felder zu 160 x 160 Punkten.
# Aufruf: python plates.py  (braucht numpy, scipy, pillow). Ein Feld ist doppelt so groß wie im Spiel gezeichnet.
import os, numpy as np
from PIL import Image
from scipy import ndimage as nd
HIER=os.path.dirname(os.path.abspath(__file__)); N=160; PAD=16; S=4; CUT=22; R=5
rng=np.random.default_rng(4)
def sm(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def dist():
    """Abstand zum Rand in Bildpunkten: innen positiv, außen negativ. Ecke unten rechts abgeschnitten."""
    m=N*S; yy,xx=np.mgrid[0:m,0:m]/S+.5/S; a,b=PAD,N-PAD
    q=(xx>=a)&(xx<=b)&(yy>=a)&(yy<=b)&((b-xx)+(b-yy)>=CUT)
    for cx,cy,sx,sy in ((a+R,a+R,-1,-1),(b-R,a+R,1,-1),(a+R,b-R,-1,1)): q&=~(((xx-cx)*sx>0)&((yy-cy)*sy>0)&(np.hypot(xx-cx,yy-cy)>R))
    return (nd.distance_transform_edt(q)-nd.distance_transform_edt(~q))/S, yy
D,Y=dist(); T=np.clip((Y-PAD)/(N-2*PAD),0,1); GY,GX=np.gradient(nd.gaussian_filter(D,S*.6)); GX*=S; GY*=S
IN=sm(-.5,.5,D); LIGHT=np.clip(-GY*-.90-GX*-.42,-1,1)   # Kante zeigt nach oben links: hell
def line(at,w): return sm(at-w/2-.5,at-w/2+.5,D)*(1-sm(at+w/2-.5,at+w/2+.5,D))
def over(dst,rgb,a):
    a=np.clip(a,0,1)[...,None]; rgb=np.broadcast_to(np.asarray(rgb,float),dst[0].shape); ao=a+dst[1]*(1-a); dst[0][:]=(rgb*a+dst[0]*dst[1]*(1-a))/np.maximum(ao,1e-6); dst[1][:]=ao
def new(): return [np.zeros((N*S,N*S,3)),np.zeros((N*S,N*S,1))]
def shadow(p,k,w=13): over(p,(0,0,0),(1-IN)*np.exp(np.minimum(D,0)/w*2.4)*k*(.55+.45*T)*sm(-15.5,-9,D))
def grad(a,b,g=1.0): return np.asarray(a,float)+(np.asarray(b,float)-np.asarray(a,float))*(T**g)[...,None]
C=lambda h:[int(h[i:i+2],16)/255 for i in (0,2,4)]
brush=nd.gaussian_filter(rng.normal(0,1,(N*S,N*S)),(S*.45,S*26)); brush/=np.abs(brush).max(); grain=nd.gaussian_filter(rng.normal(0,1,(N*S,N*S)),S*.5); grain/=np.abs(grain).max()
def glass():
    p=new(); shadow(p,.42); over(p,grad(C('1a242e'),C('070b10'),.7),IN*(.76+.12*T)); over(p,(1,1,1),IN*sm(.55,0,T)*.045); over(p,C('b9d2e2'),line(1.0,2.0)*(.20+.55*np.clip(LIGHT,0,1)+.05)); over(p,(1,1,1),line(3.2,1.6)*np.clip(LIGHT,0,1)*.10); return p
def steel(down=False):
    p=new(); shadow(p,.60 if not down else .35); a,b=('3b4752','232b33') if not down else ('1c232a','2a333c'); over(p,grad(C(a),C(b)),IN)
    over(p,(1,1,1),IN*np.clip(brush,0,1)*.075); over(p,(0,0,0),IN*np.clip(-brush,0,1)*.16); L=LIGHT if not down else -LIGHT*.6; e=np.exp(-np.maximum(D-1,0)/2.1)*IN
    over(p,C('c3d3de'),e*np.clip(L,0,1)*.62); over(p,(0,0,0),e*np.clip(-L,0,1)*.60); over(p,(0,0,0),line(.6,1.2)*.55); return p
def lit():
    p=new(); shadow(p,.55); over(p,grad((1,1,1),(.70,.70,.70),1.15),IN); over(p,(0,0,0),IN*np.clip(-brush,0,1)*.13); over(p,(1,1,1),IN*np.clip(brush,0,1)*.25); e=np.exp(-np.maximum(D-1,0)/2.4)*IN; over(p,(1,1,1),e*np.clip(LIGHT,0,1)*.9); over(p,(0,0,0),e*np.clip(-LIGHT,0,1)*.42); over(p,(0,0,0),line(.4,1.0)*.35); return p
def rim():
    p=new(); over(p,(1,1,1),(1-IN)*np.exp(np.minimum(D,0)/4.6)*.55*sm(-15.5,-11,D)); over(p,(1,1,1),IN*(.10+.38*np.exp(-np.maximum(D,0)/9.0))); over(p,(1,1,1),line(1.4,2.8)); return p
def well():
    p=new(); over(p,C('04070a'),IN*.78); over(p,(0,0,0),IN*np.exp(-np.maximum(D,0)/5.0)*np.clip(LIGHT,0,1)*.75); over(p,C('b9d2e2'),line(1.0,2.0)*(.07+.30*np.clip(-LIGHT,0,1))); return p
def fold(p):
    a=p[1]; rgb=p[0]*a; f=lambda x:x.reshape(N,S,N,S,-1).mean((1,3)); a=f(a); rgb=f(rgb)/np.maximum(a,1e-6); g=grain[::S,::S][...,None]*.008; return (np.clip(np.concatenate([np.clip(rgb+g*(a>.02),0,1),a],-1),0,1)*255+.5).astype('u1')
out=np.zeros((N*2,N*3,4),'u1')
for i,p in enumerate((glass(),steel(),steel(True),lit(),rim(),well())): out[(i//3)*N:(i//3+1)*N,(i%3)*N:(i%3+1)*N]=fold(p)
Image.fromarray(out).save(os.path.join(HIER,'../../assets/ui.png'))
