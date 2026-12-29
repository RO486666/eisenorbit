# Schiffsbaukasten für Blender: Rümpfe aus Querschnitten, Aufbauten, Türme, Triebwerke, Kleinteile.
import bpy, bmesh, math, random
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
HULL,DARK,TEAM,GLOW,WIN,LITE,ACC=range(7)

class Build:
    def __init__(s,seed=1):
        s.bm=bmesh.new(); s.r=random.Random(seed); s.engines=[]; s.muzzles=[]; s.turrets=[]; s.apart=True
    def poly(s,vs,fs,mat):
        v=[s.bm.verts.new(p) for p in vs]
        out=[]
        for f in fs:
            try:
                q=s.bm.faces.new([v[i] for i in f]); q.material_index=mat; out.append(q)
            except ValueError: pass
        return out
    def loft(s,secs,mat=HULL,y=0,mirror=False,ch=.35):
        """secs: (x, halbe Breite, z unten, z oben[, y-Versatz]). Achteckiger Querschnitt, ch = Fase."""
        for sg in ((1,-1) if mirror else (1,)):
            vs=[];fs=[]
            for q in secs:
                x,w,a,b=q[:4]; oy=(y+(q[4] if len(q)>4 else 0))*sg
                h=b-a; cw=w*(1-ch); ca=h*ch*.9
                for py,pz in ((-cw,a),(cw,a),(w,a+ca),(w,b-ca),(cw,b),(-cw,b),(-w,b-ca),(-w,a+ca)):
                    vs.append((x,py+oy,pz))
            n=len(secs)
            for i in range(n-1):
                for k in range(8):
                    a0=i*8+k;a1=i*8+(k+1)%8
                    fs.append((a0,a1,a1+8,a0+8))
            fs.append(tuple(range(7,-1,-1))); fs.append(tuple(range((n-1)*8,n*8)))
            s.poly(vs,fs,mat)
    def box(s,c,d,mat=HULL,rot=0,taper=1.0):
        x,y,z=c; a,b,h=d[0]/2,d[1]/2,d[2]
        vs=[]
        for pz,t in ((0,1),(h,taper)):
            for px,py in ((-a,-b),(a,-b),(a,b),(-a,b)):
                px*=t;py*=t
                vs.append((x+px*math.cos(rot)-py*math.sin(rot),y+px*math.sin(rot)+py*math.cos(rot),z+pz))
        s.poly(vs,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],mat)
    def cyl(s,p,q,r0,r1,mat=HULL,n=16,cap=True):
        if s.apart and mat==LITE and n==8 and r1<r0 and abs(q[0]-p[0])>r0*6 and abs(q[1]-p[1])<1e-6:   # Vael: Kugel mit schlankem Rohr
            s.turrets.append((p[0],p[1],p[2],r0*8,1 if q[0]>p[0] else -1,0)); s.muzzles.append((p[0],p[1],p[2],r0*8)); return
        p,q=Vector(p),Vector(q); d=(q-p).normalized(); u=d.orthogonal().normalized(); w=d.cross(u)
        vs=[]
        for c,r in ((p,r0),(q,r1)):
            for k in range(n):
                a=k*math.tau/n; vs.append(c+(u*math.cos(a)+w*math.sin(a))*r)
        fs=[(k,(k+1)%n,n+(k+1)%n,n+k) for k in range(n)]
        if cap: fs+= [tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
        s.poly(vs,fs,mat)
    def engine(s,x,y,z,r,l=None,n=20):
        l=l or r*1.6
        s.cyl((x+l*.2,y,z),(x-l*.55,y,z),r*.86,r,DARK,n)
        s.cyl((x-l*.55,y,z),(x-l*.75,y,z),r*1.08,r*1.0,HULL,n)
        s.cyl((x-l*.76,y,z),(x-l*.775,y,z),r*.80,r*.80,GLOW,n)
        s.engines.append((x-l*.78,y,z,r))
    def turret(s,x,y,z,k,face=1,barrels=2,mat=HULL):
        s.cyl((x,y,z-.02*k),(x,y,z+.10*k),k*.44,k*.40,DARK,14)
        if s.apart: s.turrets.append((x,y,z,k,face,barrels)); s.muzzles.append((x,y,z+.25*k,k)); return   # dreht sich im Spiel, darum ein eigenes Bild
        s.box((x-.05*k*face,y,z+.08*k),(k*.78,k*.62,k*.26),mat,0,.80)
        for i in range(barrels):
            o=(i-(barrels-1)/2)*k*.20
            s.cyl((x+.25*k*face,y+o,z+.22*k),(x+1.05*k*face,y+o,z+.25*k),k*.052,k*.042,DARK,8)
            s.cyl((x+.95*k*face,y+o,z+.245*k),(x+1.08*k*face,y+o,z+.252*k),k*.066,k*.066,HULL,8)
        s.muzzles.append((x+1.1*k*face,y,z+.25*k,k))
    def tree(s):
        s.bm.normal_update(); return BVHTree.FromBMesh(s.bm)
    def greeble(s,n,x0,x1,y0,y1,size,h=.35,mats=((HULL,6),(DARK,2),(LITE,1)),flat=.80,only=None):
        """Kleinteile auf allem, was von oben sichtbar ist. only: nur auf Flächen aus diesem Material."""
        t=s.tree(); fm=[f.material_index for f in s.bm.faces]; m=[a for a,k in mats for _ in range(k)]
        for _ in range(n):
            x=s.r.uniform(x0,x1);y=s.r.uniform(y0,y1)
            a=size*s.r.uniform(.35,1.5);b=size*s.r.uniform(.25,.8);q=size*h*s.r.uniform(.3,1.2);mm=s.r.choice(m)
            if s.r.random()<.35:a,b=b,a
            for sg in ((1,-1) if y>size*.4 else (1,)):
                loc,nor,i,d=t.ray_cast(Vector((x,y*sg,9)),Vector((0,0,-1)))
                if loc is None or nor.z<flat or (only is not None and fm[i]!=only): continue
                s.box((x,y*sg,loc.z-.004),(a,b,q),mm,0,.92)
    def windows(s,x0,x1,z,n,k=.010,p=.75,rows=1,gap=2.2):
        """Fensterreihen, von der Seite auf den Rumpf gesetzt."""
        t=s.tree()
        for r in range(rows):
            for i in range(n):
                if s.r.random()>p: continue
                x=x0+(x1-x0)*(i+.5)/n; zz=z+r*k*gap
                for sg in (1,-1):
                    loc,nor,_,_=t.ray_cast(Vector((x,9*sg,zz)),Vector((0,-sg,0)))
                    if loc is not None: s.box((x,loc.y,zz),(k*1.5,k*.6,k*.8),WIN)
    def mast(s,x,y,z,h,r=.008):
        s.cyl((x,y,z),(x,y,z+h),r,r*.4,DARK,6)
    def obj(s,name,mats,bevel=0,seg=1,smooth=False,sub=0):
        me=bpy.data.meshes.new(name); s.bm.normal_update(); bmesh.ops.recalc_face_normals(s.bm,faces=s.bm.faces[:]); s.bm.to_mesh(me); s.bm.free()
        for m in mats: me.materials.append(m)
        o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o)
        if bevel:
            b=o.modifiers.new('b','BEVEL'); b.width=bevel; b.segments=seg; b.limit_method='ANGLE'; b.angle_limit=math.radians(32)
            if seg>1:
                b.harden_normals=False
        if smooth:
            for p in me.polygons: p.use_smooth=True
        return o,s.engines,s.muzzles

# ------------------------------------------------------------ Realistische Schiffe, Bug zeigt nach +X
def hull_blue(b,L,W,H,det):
    """Wuchtiger Rumpf in Lagen: Kiel, Panzergürtel, Oberdeck, Brücke."""
    h=L/2
    b.loft([(-h*.96,W*.30,-H*.55,H*.20),(-h*.80,W*.42,-H*.62,H*.30),(-h*.1,W*.42,-H*.66,H*.30),(h*.45,W*.33,-H*.52,H*.22),(h*.92,W*.16,-H*.30,H*.08),(h,W*.10,-H*.20,0)],DARK)
    # Panzerplatten an den Seiten, mit Lücken
    for x0,x1,w0,w1 in ((-.90,-.52,.44,.50),(-.48,-.06,.50,.50),(-.02,.36,.49,.41),(.40,.74,.39,.25)):
        b.loft([(h*x0,W*w0*.30,-H*.40,H*.30,W*w0*.72),(h*(x0+.03),W*w0*.36,-H*.46,H*.38,W*w0*.72),(h*(x1-.03),W*w1*.36,-H*.42,H*.36,W*w1*.72),(h*x1,W*w1*.30,-H*.36,H*.28,W*w1*.72)],HULL,0,True,.28)
    b.loft([(h*.60,W*.17,-H*.32,H*.22),(h*.95,W*.12,-H*.24,H*.10),(h*1.06,W*.07,-H*.14,H*.02)],HULL)
    # Oberdeck in zwei Stufen
    b.loft([(-h*.86,W*.20,H*.2,H*.55),(-h*.78,W*.25,H*.2,H*.62),(h*.12,W*.25,H*.2,H*.58),(h*.52,W*.14,H*.2,H*.40),(h*.60,W*.10,H*.2,H*.3)],HULL,0,False,.25)
    b.loft([(-h*.72,W*.13,H*.5,H*.86),(-h*.66,W*.17,H*.5,H*.95),(-h*.18,W*.17,H*.5,H*.90),(-h*.08,W*.11,H*.5,H*.72)],HULL,0,False,.25)

def small(b,L,W,H,det):
    """Technik in den Gräben, wenige flache Platten auf dem Panzer."""
    h=L/2
    if det<=0: return
    b.greeble(int(420*L*det),-h*.92,h*.92,0,W*.5,.030*L**.4,.55,((HULL,4),(DARK,3),(LITE,1)),.8,DARK)
    b.greeble(int(70*L*det),-h*.9,h*.9,0,W*.5,.075*L**.5,.07,((HULL,5),(LITE,1)),.8,HULL)
    b.greeble(int(60*L*det),-h*.9,h*.9,0,W*.5,.020*L**.4,.45,((DARK,2),(LITE,2)),.8,HULL)


def deck(b,x,L,W,z,k):
    """Brückenturm."""
    b.box((x,0,z),(L*.13*k,W*.24*k,L*.040*k),HULL,0,.88)
    b.box((x-L*.005,0,z+L*.038*k),(L*.085*k,W*.30*k,L*.028*k),DARK,0,.92)
    b.box((x+L*.004,0,z+L*.064*k),(L*.060*k,W*.19*k,L*.030*k),HULL,0,.80)
    b.box((x+L*.036*k,0,z+L*.046*k),(L*.012*k,W*.24*k,L*.008*k),WIN)
    b.box((x+L*.030*k,0,z+L*.074*k),(L*.012*k,W*.15*k,L*.006*k),WIN)
    for y,h in ((W*.06,.16),(-W*.05,.12),(0,.22)): b.mast(x-L*.03,y,z+L*.08*k,L*h*k*.6,L*.0022)

def blue(kind,det=1.0,seed=3):
    b=Build(seed)
    if kind=='fighter':
        b.loft([(-.13,.020,-.016,.016),(-.05,.030,-.02,.026),(.07,.020,-.014,.018),(.15,.005,-.004,.004)],HULL)
        b.loft([(-.10,.012,-.008,.008,.0),(.02,.012,-.008,.008,0)],TEAM,.085,True)
        b.box((-.045,0,-.004),(.07,.18,.008),HULL); b.box((.02,0,.018),(.04,.018,.012),WIN,0,.6)
        for y in (.045,-.045): b.engine(-.11,y,0,.014)
        return b
    if kind=='corvette':
        L,W,H=.72,.26,.085
    elif kind=='frigate': L,W,H=1.15,.34,.12
    elif kind=='destroyer': L,W,H=1.62,.46,.15
    elif kind=='cruiser': L,W,H=2.15,.66,.19
    elif kind=='carrier': L,W,H=2.6,.98,.20
    else: L,W,H=3.3,.98,.27
    h=L/2
    if kind=='carrier':
        # Zwei Rümpfe mit Hangarschlucht dazwischen
        for sg in (1,-1):
            b.loft([(-h*.95,W*.14,-H*.5,H*.3,sg*W*.32),(-h*.8,W*.18,-H*.6,H*.5,sg*W*.32),(h*.6,W*.17,-H*.6,H*.5,sg*W*.32),(h*.98,W*.08,-H*.3,H*.1,sg*W*.30)],HULL)
            b.loft([(-h*.7,W*.09,H*.3,H*.8,sg*W*.34),(h*.2,W*.09,H*.3,H*.75,sg*W*.34),(h*.4,W*.06,H*.3,H*.55,sg*W*.34)],HULL)
            b.box((h*.35,sg*W*.505,-H*.2),(h*.5,.012,H*.35),TEAM)
        b.loft([(-h*.9,W*.18,-H*.5,H*.1),(h*.5,W*.18,-H*.5,H*.1),(h*.62,W*.14,-H*.4,0)],DARK)
        for i in range(9): b.box((-h*.72+i*h*.13,0,H*.1),(h*.018,W*.30,.006),WIN if i%2 else LITE)
        b.box((-h*.55,0,H*.1),(h*.22,W*.40,H*.65),HULL,0,.85); deck(b,-h*.55,L*.8,W*.8,H*.7,.9)
        for y in (.33,-.33,.0): b.engine(-h*.95,W*y,-H*.05,H*.42)
        for x in (.45,-.1): 
            for sg in (1,-1): b.turret(h*x,sg*W*.32,H*.5 if x>.3 else H*.76,.14)
    else:
        hull_blue(b,L,W,H,det)
        small(b,L,W,H,det)
        k={'corvette':.85,'frigate':.9,'destroyer':1,'cruiser':1.05,'battleship':1.05}[kind]
        deck(b,-h*.42,L,W,H*.88,k)
        n={'corvette':1,'frigate':2,'destroyer':2,'cruiser':3,'battleship':4}[kind]
        size=H*.92
        for i in range(n):
            x=h*(.36-.24*i) if n<4 else h*(.50-.21*i)
            z=H*(.42 if x>h*.42 else .56)
            if x>-h*.14: b.turret(x,0,z,size*(1.0 if n<4 else .92),1,3 if kind=='battleship' else 2)
        if kind in ('cruiser','battleship','destroyer'):
            for x in ((-.62,-.26,.12) if kind!='destroyer' else (-.3,.1)):
                for sg in (1,-1): b.turret(h*x,sg*W*.36,H*.36,size*.55,1,2)
        # Streifen in Mannschaftsfarbe
        for x0,x1 in ((-.36,-.18),(.10,.22)):
            for sg in (1,-1): b.box((h*(x0+x1)/2,sg*W*.36,H*.345),(h*(x1-x0),W*.20,.012),TEAM)
        b.box((h*.80,0,H*.13),(h*.10,W*.16,.014),TEAM)
        m={'corvette':1,'frigate':2,'destroyer':3,'cruiser':3,'battleship':5}[kind]
        for i in range(m):
            y=(i-(m-1)/2)*W*.62/max(1,m-1) if m>1 else 0
            b.engine(-h*.93,y,-H*(.12 if i%2 else .05),H*(.62 if m<=2 else .44 if i%2==0 else .34))
        b.windows(-h*.78,h*.15,H*.40,int(22*L),.0075*L**.5,.7,2)
        b.windows(-h*.66,-h*.18,H*.70,int(14*L),.0075*L**.5,.7,2)
        b.windows(-h*.88,h*.62,-H*.02,int(26*L),.0075*L**.5,.5,2)
    if det>0 and kind=='carrier': small(b,L,W,H,det)
    return b

def red(kind,det=1.0,seed=7):
    """Klingenförmig: nach vorn gezogene Zangen, Stacheln, tiefer Mittelrumpf."""
    b=Build(seed)
    if kind=='fighter':
        b.loft([(-.09,.016,-.012,.016),(.03,.022,-.012,.02),(.10,.006,-.004,.006)],HULL)
        b.loft([(-.10,.004,-.004,.004,.10),(-.02,.022,-.006,.008,.055),(.13,.003,-.003,.003,.085)],TEAM,0,True)
        b.engine(-.085,0,0,.018); return b
    dims={'corvette':(.70,.34,.08),'frigate':(1.1,.46,.11),'destroyer':(1.6,.62,.14),'cruiser':(2.1,.86,.17),'carrier':(2.5,1.1,.2),'battleship':(3.2,1.22,.25)}[kind]
    L,W,H=dims; h=L/2
    b.loft([(-h*.92,W*.12,-H*.5,H*.25),(-h*.7,W*.20,-H*.7,H*.45),(-h*.1,W*.19,-H*.7,H*.50),(h*.45,W*.10,-H*.45,H*.25),(h*.80,W*.03,-H*.15,H*.05)],DARK)
    b.loft([(-h*.80,W*.09,H*.3,H*.7),(-h*.55,W*.14,H*.3,H*.95),(-h*.05,W*.12,H*.3,H*.80),(h*.5,W*.05,H*.1,H*.38),(h*.72,W*.02,H*.0,H*.16)],HULL,0,False,.45)
    # Zangen: außen am breitesten, vorn spitz
    b.loft([(-h*.98,W*.03,-H*.1,H*.12,W*.44),(-h*.62,W*.10,-H*.35,H*.36,W*.36),(-h*.1,W*.115,-H*.42,H*.42,W*.34),(h*.40,W*.085,-H*.32,H*.32,W*.36),(h*.86,W*.045,-H*.16,H*.16,W*.30),(h*1.06,W*.008,-H*.03,H*.03,W*.24)],HULL,0,True,.42)
    b.loft([(-h*.55,W*.035,H*.28,H*.50,W*.37),(h*.0,W*.05,H*.32,H*.58,W*.35),(h*.55,W*.02,H*.2,H*.34,W*.345)],TEAM,0,True,.4)
    small(b,L,W,H,det)
    # Verstrebungen und Stacheln
    for x in (-.55,-.22,.10): b.box((h*x,0,-H*.1),(h*.09,W*.62,H*.30),DARK,0,.9)
    for x,o,l in ((-.7,.44,.26),(-.35,.46,.22),(.05,.45,.18)):
        for sg in (1,-1): b.poly([(h*x,sg*W*(o-.04),0),(h*(x+.16),sg*W*(o-.04),0),(h*(x-l),sg*W*(o+.13),0),(h*(x+.05),sg*W*(o-.05),H*.22),(h*(x+.05),sg*W*(o-.05),-H*.2)],[(0,2,3),(2,1,3),(0,4,2),(2,4,1),(0,3,4),(1,4,3)],HULL)
    deck(b,-h*.50,L*.75,W*.55,H*.88,1.0)
    n={'corvette':1,'frigate':1,'destroyer':2,'cruiser':2,'carrier':2,'battleship':3}[kind]
    for i in range(n): b.turret(h*(.22-.26*i),0,H*(.62+.10*i),H*.85,1,2)
    if L>1.4:
        for x in (-.35,.05,.35):
            for sg in (1,-1): b.turret(h*x,sg*W*.35,H*.45,H*.5,1,2)
    m=3 if L>1.4 else 2
    for i in range(m): b.engine(-h*.86,(i-(m-1)/2)*W*.14,-H*.08,H*(.5 if m==3 else .42))
    for sg in (1,-1): b.engine(-h*.80,sg*W*.37,0,H*.36)
    b.windows(-h*.68,h*.2,H*.58,int(20*L),.0075*L**.5,.7,2)
    b.windows(-h*.6,h*.6,H*.02,int(22*L),.0075*L**.5,.5,2)
    return b

def station(det=1.0,R=2.1,seed=11):
    """Werft als offener Ring mit Dockarmen, Öffnung nach +X."""
    b=Build(seed); n=26; a0,a1=math.radians(58),math.radians(302)
    def ring(r,w,z0,z1,mat,i0=0,i1=n,gap=.0):
        for i in range(i0,i1):
            p=a0+(a1-a0)*(i+gap)/n; q=a0+(a1-a0)*(i+1-gap)/n
            vs=[]
            for a in (p,q):
                for rr,z in ((r-w,z0),(r+w,z0),(r+w*1.12,(z0+z1)/2),(r+w,z1),(r-w,z1),(r-w*1.12,(z0+z1)/2)): vs.append((rr*math.cos(a),rr*math.sin(a),z))
            b.poly(vs,[(0,1,7,6),(1,2,8,7),(2,3,9,8),(3,4,10,9),(4,5,11,10),(5,0,6,11),(5,4,3,2,1,0),(6,7,8,9,10,11)],mat)
    ring(R,.36,-.16,.14,DARK); ring(R+.02,.42,-.10,.20,HULL,0,n,.07); ring(R,.20,.18,.34,HULL,0,n,.12); ring(R+.30,.05,.16,.26,TEAM,2,n-2,.2)
    ring(R,.06,.32,.44,LITE,0,n,.3)
    for a,k in ((a0,1.15),(a1,1.15),(math.pi,1.7)):
        c=Vector((R*math.cos(a),R*math.sin(a),0))
        b.box((c.x,c.y,-.22),(.95*k,1.0*k,.55),HULL,a,.86); b.box((c.x,c.y,.30),(.6*k,.62*k,.28),HULL,a,.8); b.box((c.x,c.y,.55),(.34*k,.36*k,.26),DARK,a,.85)
        b.box((c.x+.1,c.y,.78),(.2*k,.3*k,.12),WIN,a,.8)
        for i in range(4): b.mast(c.x+b.r.uniform(-.2,.2),c.y+b.r.uniform(-.2,.2),.7,b.r.uniform(.5,1.1)*k,.012)
        if k<1.5:   # Dockarm nach vorn
            for o in (-.22,.22): b.loft([(c.x+.3,.09,-.10,.10),(c.x+1.5,.07,-.08,.08),(c.x+1.9,.03,-.03,.04)],HULL,c.y+o)
            b.box((c.x+.75,c.y,-.06),(.14,.6,.12),DARK); b.box((c.x+1.25,c.y,-.06),(.12,.55,.12),DARK)
        for i in range(3): b.turret(c.x-.1,c.y+(i-1)*.36*k,.30,.26,1,2)
    b.loft([(-R*.95,.30,-.2,.2),(-R*.3,.34,-.24,.26),(R*.15,.26,-.18,.2),(R*.35,.12,-.08,.1)],HULL)   # Kern mit Hauptantrieb der Station
    b.loft([(-R*.8,.16,.2,.42),(-R*.2,.18,.2,.46),(R*.05,.1,.15,.3)],HULL); deck(b,-R*.45,1.6,.9,.42,1.4)
    b.cyl((R*.35,0,0),(R*.42,0,0),.10,.10,GLOW,20)
    for i in range(120):
        a=a0+(a1-a0)*(i+.5)/120
        if b.r.random()<.75: b.box(((R-.44)*math.cos(a),(R-.44)*math.sin(a),.03),(.02,.045,.022),WIN,a)
        if b.r.random()<.6: b.box(((R+.47)*math.cos(a),(R+.47)*math.sin(a),.03),(.02,.045,.022),WIN,a)
    if det>0:
        b.greeble(int(2600*det),-R*1.3,R*1.6,0,R*1.3,.05,.5,((HULL,4),(DARK,3),(LITE,1)),.8,DARK)
        b.greeble(int(420*det),-R*1.3,R*1.6,0,R*1.3,.15,.08,((HULL,5),(LITE,1)),.8,HULL)
        b.greeble(int(500*det),-R*1.3,R*1.6,0,R*1.3,.04,.6,((DARK,2),(LITE,2)),.8,HULL)
    return b
