# Zusatzwerkzeug für die Schiffsbaukästen: Platten mit beliebigem Umriss, Kugeln, Ringe, Gitterträger, Schrift.
import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/'); os.makedirs(WERK+'bk',exist_ok=True)
import bpy, bmesh, math, random
from mathutils import Vector
from ships import Build, HULL, DARK, TEAM, GLOW, WIN, LITE, ACC

def inset(p,d):
    """Verschiebt die Kanten eines Umrisses (gegen den Uhrzeigersinn) um d nach innen."""
    n=len(p); out=[]
    for i in range(n):
        a,b,c=Vector(p[i-1]),Vector(p[i]),Vector(p[(i+1)%n]); e1=(b-a).normalized(); e2=(c-b).normalized()
        n1=Vector((-e1.y,e1.x)); n2=Vector((-e2.y,e2.x)); m=(n1+n2); k=max(.35,m.length_squared/2); out.append(b+m*(d/k)*.5*2/2 if m.length>1e-6 else b+n1*d)
    return out
class B2(Build):
    def plate(s,pts,z0,z1,cut=.02,mat=HULL,mirror=True,tilt=0,low=None):
        """Panzerplatte: Umriss, unten gerade, oben abgeschrägt um cut. tilt: Neigung nach außen."""
        area=sum(pts[i-1][0]*pts[i][1]-pts[i][0]*pts[i-1][1] for i in range(len(pts)))
        p=[Vector(q) for q in (pts if area>0 else pts[::-1])]; q=inset(p,cut); n=len(p); zc=z1-min(cut*.9,(z1-z0)*.6); y0=min(v.y for v in p)
        for sg in ((1,-1) if mirror else (1,)):
            z=lambda v,h:h-(abs(v.y)-y0)*tilt
            vs=[(v.x,v.y*sg,low if low is not None else z(v,z0)) for v in p]+[(v.x,v.y*sg,z(v,zc)) for v in p]+[(v.x,v.y*sg,z(v,z1)) for v in q]
            s.poly(vs,[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]+[(n+i,n+(i+1)%n,2*n+(i+1)%n,2*n+i) for i in range(n)]+[tuple(range(2*n,3*n)),tuple(range(n-1,-1,-1))],mat)
    def ball(s,c,r,mat=HULL,n=20,sq=1.0):
        vs=[];fs=[];m=n//2
        for j in range(m+1):
            t=math.pi*j/m
            for i in range(n): a=i*math.tau/n; vs.append((c[0]+r*math.sin(t)*math.cos(a),c[1]+r*math.sin(t)*math.sin(a),c[2]+r*sq*math.cos(t)))
        for j in range(m):
            for i in range(n):
                k=(i+1)%n; f=(j*n+i,(j+1)*n+i,(j+1)*n+k,j*n+k); fs.append(f if 0<j<m-1 else (f[:3] if j==0 else (f[0],f[1],f[3])))
        s.poly(vs,fs,mat)
    def torus(s,c,R,r,mat=HULL,axis='x',n=40,k=10,sq=1.0):
        vs=[]
        for i in range(n):
            a=i*math.tau/n
            for j in range(k):
                q=j*math.tau/k; rr=R+r*math.cos(q); h=r*sq*math.sin(q); p=(h,rr*math.cos(a),rr*math.sin(a)) if axis=='x' else (rr*math.cos(a),rr*math.sin(a),h); vs.append((c[0]+p[0],c[1]+p[1],c[2]+p[2]))
        s.poly(vs,[(i*k+j,((i+1)%n)*k+j,((i+1)%n)*k+(j+1)%k,i*k+(j+1)%k) for i in range(n) for j in range(k)],mat)
    def truss(s,x0,x1,y,z,w,t=.006,n=8,mat=LITE):
        pts=[(y-w,z-w),(y+w,z-w),(y+w,z+w),(y-w,z+w)]
        for a,b in pts: s.cyl((x0,a,b),(x1,a,b),t,t,mat,6)
        for i in range(n):
            u=x0+(x1-x0)*i/n; v=x0+(x1-x0)*(i+1)/n
            for k in range(4):
                p,q=pts[k],pts[(k+1)%4]; s.cyl((u,*p),(v,*q),t*.7,t*.7,mat,5,False); s.cyl((u,*p),(u,*q),t*.7,t*.7,mat,5,False)
    def pipe(s,pts,r,mat=DARK,n=8):
        for a,b in zip(pts,pts[1:]): s.cyl(a,b,r,r,mat,n)
    def text(s,t,x,y,z,h,mat=LITE,rot=0):
        c=bpy.data.curves.new('t','FONT'); c.body=t; c.size=h; c.align_x='CENTER'; c.align_y='CENTER'
        try: c.font=bpy.data.fonts.load(FONT,check_existing=True)
        except Exception: pass
        o=bpy.data.objects.new('t',c); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        bm=bmesh.new(); bm.from_mesh(me); bpy.data.objects.remove(o)
        m={}; cs,sn=math.cos(rot),math.sin(rot)
        for v in bm.verts: m[v]=s.bm.verts.new((x+v.co.x*cs-v.co.y*sn,y+v.co.x*sn+v.co.y*cs,z))
        for f in bm.faces:
            try: q=s.bm.faces.new([m[v] for v in f.verts]); q.material_index=mat
            except ValueError: pass
        bm.free()
    def bell(s,x,y,z,r,l=None):
        """Raketendüse."""
        l=l or r*1.9; n=24; pr=[(0,.42),(.12,.50),(.35,.72),(.65,.90),(1,1.0)]
        for (a,p),(c,q) in zip(pr,pr[1:]): s.cyl((x-a*l,y,z),(x-c*l,y,z),p*r,q*r,DARK,n,False)
        s.cyl((x-l*.30,y,z),(x-l*.32,y,z),r*.64,r*.64,GLOW,n); s.torus((x-l*.99,y,z),r,r*.05,LITE,'x',24,6); s.engines.append((x-l*1.0,y,z,r*.9))
    def rim(s,pts,z,step,k,p=.8,mat=WIN,mirror=True,hz=.7):
        """Kleine Lichter entlang eines Umrisses, nicht auf der Mittellinie."""
        for a,c in zip(pts,pts[1:]):
            a,c=Vector(a),Vector(c); d=c-a; n=max(1,int(d.length/step)); an=math.atan2(d.y,d.x)
            for i in range(n):
                if s.r.random()>p: continue
                q=a+d*((i+.5)/n)
                for sg in ((1,-1) if mirror else (1,)): s.box((q.x,q.y*sg,z),(step*.72,k,k*hz),mat,an*sg)
    def lights(s,pts,k=.012,mat=GLOW):
        for p in pts: s.box((p[0],p[1],p[2]),(k,k,k*.6),mat)
FONT='' 
import glob,os
FONT=os.environ.get('SCHRIFT','')   # fette ttf-Schrift für die Nummern am Rumpf, ohne sie bleibt die eingebaute
DIM={'corvette':(.74,.28,.085),'frigate':(1.15,.36,.12),'destroyer':(1.62,.48,.15),'cruiser':(2.15,.66,.19),'carrier':(2.6,1.0,.21),'battleship':(3.3,1.0,.27)}
RANK={'corvette':0,'frigate':1,'destroyer':2,'cruiser':3,'carrier':4,'battleship':5}
