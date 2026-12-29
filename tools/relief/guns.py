# guns.py: sucht an jedem Schiffsmodell die Mündungen und schreibt scripts/model/guns.gd, damit Schüsse dort entstehen, wo man Geschütze sieht.
import sys,os,re; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/')
import bpy, numpy as np, ships, models
from ships import LITE
_cyl=ships.Build.cyl
def cyl(s,p,q,r0,r1,mat=0,n=16,cap=True):
    if mat==LITE and n==8 and r1<r0 and q[0]-p[0]>r0*6 and abs(q[1]-p[1])<1e-6: s.muzzles.append((q[0],q[1],q[2],r0*8))   # Vael: Kugel mit schlankem Rohr
    return _cyl(s,p,q,r0,r1,mat,n,cap)
ships.Build.cyl=cyl
KIND=['corvette','frigate','missile','destroyer','cruiser','carrier','battleship','dreadnought','special','ion','siege','titan']
def waffen(kind,f):
    p=SPIEL+'data/ships/%s.tres'%(kind if kind!='special' else 'special_'+{'u':'union','d':'dominat','v':'vael'}[f]); t=open(p).read()
    return [[tuple(map(float,q)) for q in re.findall(r'(-?[\d.]+), (-?[\d.]+)',m)] for m in re.findall(r'mounts = PackedVector2Array\((.*?)\)',t)]
at={}; beam={}
for f in 'udv':
    for k in KIND:
        if k=='missile' and not os.environ.get('ALLE'): continue   # Raketen starten aus den Silos, das steht in der Schiffsdatei
        name=f+'_'+k; bpy.ops.wm.read_factory_settings(use_empty=True); o,scale,info=models.make(name); d=np.load(WERK+'bk/%s.npz'%name); W,H=d['size']; s=1.12*scale/float(W)
        m=sorted(((round(x*s,3),round(-y*s,3),round(q*s,3)) for x,y,z,q in info['muz']),key=lambda v:(-v[2],-v[0],abs(v[1]),v[1])); frei=list(m); out=[]
        for w in waffen(kind=k,f=f):
            if not m: out.append([(q[0],q[1]) for q in w]); continue
            if len(w)==1 and w[0][0]>.3: g=max(m,key=lambda v:v[0]-abs(v[1])*.8); out.append([(g[0],g[1])]); frei=[v for v in frei if v!=g]; continue
            if not frei: frei=list(m)
            g=frei[:len(w)]
            if len(w)==2:   # ein Paar links und rechts, wenn es eines gibt
                g=next(([v,u] for v in frei for u in frei if v is not u and v[1] and abs(v[0]-u[0])<.004 and abs(v[1]+u[1])<.004),g)
            frei=[v for v in frei if v not in g]; out.append([(v[0],v[1]) for v in g])
        at[name]=out; beam[name]=round(min(.19 if k=='titan' else .27,float(H)/float(W)*.5*.92)*1.12,3); print(name,len(m),[len(o) for o in out],beam[name],flush=True)
L=['class_name Guns','## Erzeugt von tools/relief/guns.py. Nicht von Hand ändern.','## Mündungen je Waffe und halbe Rumpfbreite, beides in Schiffslängen.','','static var AT := {']
L+=['\t"%s": [%s],'%(n,', '.join('PackedVector2Array([%s])'%', '.join('Vector2(%g, %g)'%v for v in w) for w in o)) for n,o in at.items()]+['}','','const BEAM := {']+['\t"%s": %g,'%x for x in beam.items()]+['}','']
open(SPIEL+'scripts/model/guns.gd','w').write('\n'.join(L))
