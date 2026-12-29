# pack.py: fügt alle gebackenen Modelle zu zwei Atlanten zusammen und schreibt scripts/view/hulls.gd
import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/'); os.makedirs(WERK+'bk',exist_ok=True)
import sys,glob,os,numpy as np; pass
from pack1 import tex
from PIL import Image
G=SPIEL+''; W=int(sys.argv[1]) if len(sys.argv)>1 else 3072; GAP=4
names=sorted(os.path.basename(f)[:-4] for f in glob.glob(WERK+'bk/*.npz')); D={}
for n in names: D[n]=tex(n)
order=sorted(names,key=lambda n:(-D[n][0].shape[0],-D[n][0].shape[1])); shelves=[]; pos={}   # Regale: (y, Höhe, belegt)
for n in order:
    h,w=D[n][0].shape[:2]; h+=GAP; w+=GAP
    for s in shelves:
        if s[1]>=h and s[2]+w<=W: pos[n]=(s[2],s[0]); s[2]+=w; break
    else:
        y=shelves[-1][0]+shelves[-1][1] if shelves else GAP; shelves.append([y,h,GAP+w]); pos[n]=(GAP,y)
H=shelves[-1][0]+shelves[-1][1]; H=int(np.ceil(H/256)*256); a=np.zeros((H,W,4),'f4'); b=np.zeros((H,W,4),'f4'); b[...,:2]=.5; used=0
def bleed(c,h):   # Farbe über den Rand ziehen, damit beim Verkleinern nichts dunkel wird
    from scipy import ndimage as nd
    i=nd.distance_transform_edt(h<=.02,return_distances=False,return_indices=True); return c[tuple(i)]
for n in names:
    A,h,N,E,T,d=D[n]; x,y=pos[n]; hh,w=h.shape; used+=hh*w; a[y:y+hh,x:x+w,:3]=bleed(A,h); a[y:y+hh,x:x+w,3]=h; nn=bleed(N[...,:2]*.5+.5,h); b[y:y+hh,x:x+w,:2]=nn; b[y:y+hh,x:x+w,2]=E; b[y:y+hh,x:x+w,3]=T
q=lambda x:(np.clip(x,0,1)*255+.5).astype('u1')
Image.fromarray(q(a)).save(G+'assets/hull_a.png',optimize=True); Image.fromarray(q(b)).save(G+'assets/hull_b.png',optimize=True)
o=['class_name Hulls','## Erzeugt von tools/relief/pack.py. Nicht von Hand ändern.','## Jedes Modell liegt als Farbe mit Höhe (hull_a) und als Normale mit Lichtern und Teamfarbe (hull_b) vor.','','const COLOR := preload("res://assets/hull_a.png")','const SHAPE := preload("res://assets/hull_b.png")','const SIZE := Vector2(%d, %d)'%(W,H),'','const NAMES := {']
o+=['\t"%s": %d,'%(n,i) for i,n in enumerate(names)]+['}','','const RECTS: Array[Rect2] = [']+['\tRect2(%d, %d, %d, %d),'%(*pos[n],D[n][0].shape[1],D[n][0].shape[0]) for n in names]+[']','','## Höhe im Verhältnis zur Bildbreite','const TALL: Array[float] = [']
o+=['\t%.4f,'%(float(D[n][5]['zr']*D[n][5]['scale'])/D[n][0].shape[1]) for n in names]+[']','','## Düsen je Schiff: Ort und Halbmesser im Verhältnis zur Bildbreite','const JETS: Array[Array] = [']
for n in names:
    d=D[n][5]; s=float(d['scale'])/D[n][0].shape[1]; e=[(x*s,-y*s,r*s) for x,y,z,r in d['eng']] if len(d['eng']) else []
    e=sorted(e,key=lambda v:-v[2])[:6]; o.append('\t[%s],'%', '.join('Vector3(%.4f, %.4f, %.4f)'%v for v in e))
o+=[']','','## Drehtürme je Schiff, sechs Zahlen je Turm: Ort, Höhe über der Mitte und Größe im Verhältnis zur Bildbreite, Ruhelage (1 vorn, -1 hinten), Rohre (0 Vael).','static var TURRETS: Array[PackedFloat32Array] = [']
WEIT=[D['n_turm%d'%i][0].shape[1]/float(D['n_turm%d'%i][5]['scale']) for i in range(4)]   # so breit ist das Bild eines Turms der Größe 1
SITZ=[float(D['n_turm%d'%i][5]['zb'])+.30*float(D['n_turm%d'%i][5]['zr'])-.10 for i in range(4)]   # so hoch liegt die Bildmitte des Turms über seinem Drehkranz
def boden(n,x,y,k):   # Höhe des Rumpfs unter dem Turm im fertigen, gestauchten Bild, über der Schiffsmitte
    d,h=D[n][5],D[n][1]; s=float(d['scale']); H,W=h.shape; r=max(int(k*.3*s),1); i,j=int(H/2-y*s),int(W/2+x*s)
    return (float(np.median(h[max(i-r,0):i+r+1,max(j-r,0):j+r+1]))-.30)*float(d['zr'])
for n in names:
    d=D[n][5]; s=float(d['scale'])/D[n][0].shape[1]; t=d['tur'] if 'tur' in d else []
    o.append('\t[%s],'%', '.join('%.4f, %.4f, %.4f, %.4f, %d, %d'%(x*s,-y*s,(boden(n,x,y,k)+SITZ[int(r)]*k)*s,k*s*WEIT[int(r)],f,r) for x,y,z,k,f,r in t))
o+=[']','']; open(G+'scripts/view/hulls.gd','w').write('\n'.join(o)); print(len(names),W,H,'belegt %.0f %%'%(100*used/W/H),[os.path.getsize(G+'assets/hull_%s.png'%k)//1024 for k in 'ab'],'kB')
