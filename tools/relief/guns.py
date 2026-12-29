# guns.py: verteilt die Waffen jedes Schiffs auf seine Drehtürme und schreibt scripts/model/guns.gd, damit Schüsse dort entstehen, wo man Geschütze sieht.
# Läuft nach bake.py. Schiffe ohne Drehtürme schießen aus ihren festen Mündungen.
import sys,os,re,numpy as np; HIER=os.path.dirname(os.path.abspath(__file__)); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/')
KIND=['corvette','frigate','missile','destroyer','cruiser','carrier','battleship','dreadnought','special','ion','siege','titan']
BEAM,ROCKET=4,3
def waffen(kind,f):
    """Je Waffe: Art, Nebenwaffe?, Mündungen aus der Schiffsdatei."""
    t=open(SPIEL+'data/ships/%s.tres'%(kind if kind!='special' else 'special_'+{'u':'union','d':'dominat','v':'vael'}[f])).read(); out=[]
    for b in t.split('[sub_resource')[1:]:
        b=b.split('\n[')[0]; g=lambda n,d:(re.findall(r'^%s = (.*)$'%n,b,re.M) or [d])[0]
        z=[float(v) for v in re.findall(r'-?[\d.]+',g('mounts','PackedVector2Array(0, 0)').split('(',1)[1])]
        out.append((int(g('kind','0')),g('secondary','false')=='true',list(zip(z[::2],z[1::2]))))
    return out
at={}; tube={}; beam={}
for f in 'udv':
    for k in KIND:
        name=f+'_'+k; d=np.load(WERK+'bk/%s.npz'%name); W,H=(float(v) for v in d['size']); s=1.12*float(d['scale'])/W
        tur=sorted([(round(x*s,3),round(-y*s,3),q*s) for x,y,z,q,_,_ in d['tur']],key=lambda v:(-round(v[2],3),-v[0],abs(v[1]),v[1])) if len(d['tur']) else []
        muz=[(round(x*s,3),round(-y*s,3)) for x,y,z,q in d['muz']]; out=[]; rohr=[]
        big=[t for t in tur if t[2]>=.75*tur[0][2]]; rest=[t for t in tur if t not in big] or big
        for i,(art,neben,vorn) in enumerate(waffen(k,f)):
            if art==ROCKET or not (tur or muz): out.append(vorn); rohr.append(0); continue   # Raketen starten aus den Silos, das steht in der Schiffsdatei
            if not tur: out.append(muz[:len(vorn)]); rohr.append(0); continue
            g=big[:1] if art==BEAM else rest if neben else big
            if art==BEAM and len(big)>1 and big[0][1]: g=big[:2]
            out.append([(x,y) for x,y,_ in g]); rohr.append(round(float(g[0][2])*1.1,3))
        at[name]=out; tube[name]=rohr; beam[name]=round(min(.19 if k=='titan' else .27,H/W*.5*.92)*1.12,3); print(name,len(tur),[len(o) for o in out],rohr,beam[name],flush=True)
L=['class_name Guns','## Erzeugt von tools/relief/guns.py. Nicht von Hand ändern.','## Türme oder Mündungen je Waffe, Rohrlänge je Waffe und halbe Rumpfbreite, alles in Schiffslängen.','','static var AT := {']
L+=['\t"%s": [%s],'%(n,', '.join('PackedVector2Array([%s])'%', '.join('Vector2(%g, %g)'%v for v in w) for w in o)) for n,o in at.items()]+['}','','const TUBE := {']+['\t"%s": %s,'%x for x in tube.items()]+['}','','const BEAM := {']+['\t"%s": %g,'%x for x in beam.items()]+['}','']
open(SPIEL+'scripts/model/guns.gd','w').write('\n'.join(L))
