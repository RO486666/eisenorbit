# Der Schwarm: gewachsene Körper. Fleisch wird aus Kugeln und Schläuchen verschmolzen (Remesh), Panzer, Dornen und Leuchtblasen liegen darauf.
import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER)
import bpy, math, random
from mathutils import Vector
from kit import *
from mats import _nt, emit
from mat5 import M, mr, ma, ramp
SIZE=dict(fighter=116,corvette=176,frigate=236,missile=236,destroyer=310,special=392,carrier=452,dreadnought=780,station=700,pod=330,spore=130)
S,C=math.sin,math.cos

def flesh(name,dark,mid,pale,sc=1.0,rough=.42,vein=.8):
    """Feuchte Haut: Flecken, Adern und schuppige Zellen."""
    m,nt,N,L=_nt(name); co=N.new('ShaderNodeTexCoord').outputs['Object']
    def noise(s,det=10,ro=.62,off=0,dist=0):
        mp=N.new('ShaderNodeMapping'); mp.inputs['Location'].default_value=(off,off*.7,off*.3); L.new(co,mp.inputs[0]); n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=s*sc; n.inputs['Detail'].default_value=det; n.inputs['Roughness'].default_value=ro; n.inputs['Distortion'].default_value=dist; L.new(mp.outputs[0],n.inputs['Vector']); return n.outputs[0]
    def cells(s,f='DISTANCE_TO_EDGE'):
        v=N.new('ShaderNodeTexVoronoi'); v.feature=f; v.inputs['Scale'].default_value=s*sc; L.new(co,v.inputs['Vector']); return v.outputs['Distance']
    c=ramp(N,L,noise(2.4,12,.66,0,.6),(.30,dark),(.50,mid),(.70,pale))
    ed=mr(N,L,cells(7.5),.0,.16); fine=mr(N,L,cells(19),.0,.20)
    c=M(N,L,'MIX',ma(N,L,'MULTIPLY',ma(N,L,'SUBTRACT',1.0,ed),vein),c,tuple(v*.35 for v in dark))
    c=M(N,L,'MIX',ma(N,L,'MULTIPLY',ma(N,L,'SUBTRACT',1.0,fine),.35),c,tuple(v*.5 for v in dark))
    ao=N.new('ShaderNodeAmbientOcclusion'); ao.samples=4; ao.inputs['Distance'].default_value=.12; c=M(N,L,'MIX',mr(N,L,ao.outputs['AO'],.30,.95,.75,0),c,tuple(v*.3 for v in dark))
    b=N.new('ShaderNodeBsdfPrincipled'); L.new(c,b.inputs['Base Color']); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=.12
    bm=N.new('ShaderNodeBump'); bm.inputs['Strength'].default_value=.75; bm.inputs['Distance'].default_value=.02; L.new(ma(N,L,'ADD',ma(N,L,'MULTIPLY',ed,.7),ma(N,L,'MULTIPLY',fine,.3)),bm.inputs['Height']); L.new(bm.outputs[0],b.inputs['Normal'])
    o=N.new('ShaderNodeOutputMaterial'); L.new(b.outputs[0],o.inputs[0]); return m
def mats():
    lamp=lambda n:emit(n,(1,1,1),1)
    A=[flesh('h',(.050,.018,.040),(.175,.050,.085),(.36,.145,.150)),        # Fleisch
       flesh('d',(.016,.010,.020),(.045,.022,.042),(.085,.045,.070),1.6,.30),   # Panzer
       flesh('t',(.30,.30,.30),(.50,.50,.50),(.62,.62,.62),2.0,.35,.4),lamp('g'),lamp('w'),
       flesh('l',(.22,.17,.12),(.46,.38,.28),(.66,.58,.45),2.2,.5,.3),      # Knochen
       flesh('a',(.10,.035,.02),(.30,.10,.04),(.46,.20,.08),1.5)]
    for i,m in enumerate(A): m.pass_index=i+1
    return A
def curve(p,n=22):
    """Weiche Linie durch alle Punkte (x,y,z,Dicke)."""
    P=[p[0]]+list(p)+[p[-1]]; o=[]
    for i in range(1,len(P)-2):
        for j in range(n):
            t=j/n; o.append(tuple(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3) for a,b,c,d in zip(*P[i-1:i+3])))
    return o+[tuple(p[-1])]
def tube(b,p,mat=HULL,n=7,both=False,k=12):
    for sg in ((1,-1) if both else (1,)):
        q=[(x,y*sg,z,max(r,.0015)) for x,y,z,r in curve(p,n)]
        for a,c in zip(q,q[1:]): b.cyl(a[:3],c[:3],a[3],c[3],mat,k)
        for a in q[::2]: b.ball(a[:3],a[3]*.995,mat,10)
def spine(b,x,y,z,l,r,q=math.pi,up=.5,mat=LITE,both=True):
    """Dorn: gebogen, nach hinten oder in Richtung q."""
    for sg in ((1,-1) if both and abs(y)>1e-4 else (1,)):
        d=Vector((C(q)*C(up),sg*S(q)*C(up),S(up))); a=Vector((x,y*sg,z)); pr=None
        for i in range(6):
            t=i/5; pt=a+d*l*t+Vector((-.18*l*t*t,0,.10*l*t*t)); rr=r*(1-t)**.8+.0012
            if pr: b.cyl(pr[0],pt,pr[1],rr,mat,8)
            pr=(pt,rr)
def blister(b,x,y,z,r,both=True,rim=True):
    """Leuchtblase in einem Wulst."""
    for sg in ((1,-1) if both and abs(y)>1e-4 else (1,)):
        b.ball((x,y*sg,z),r,TEAM,18,.85); b.ball((x+r*.10,y*sg,z+r*.46),r*.58,GLOW,14,.75)
        if rim: b.torus((x,y*sg,z-r*.05),r*1.08,r*.30,HULL,'z',22,8)
def shell(b,x,w,z,l,h,mat=DARK,n=9,back=.35):
    """Rückenschild: gewölbte Platte quer über den Körper, hinten gezackt."""
    vs=[];fs=[];m=6
    for j in range(m+1):
        u=j/m
        for i in range(n):
            v=i/(n-1)*2-1; y=w*v*(1-.25*u); zz=z+h*(1-abs(v)**2.2)*(.55+.45*S(math.pi*min(1,u*.8+.15)))-h*.25*abs(v)
            xx=x+l*(.5-u)-l*back*abs(v)**1.6+(l*.10*C(v*math.pi*4) if j==m else 0); vs.append((xx,y,zz))
    vs+=[(a,b_,c-h*.22) for a,b_,c in vs]; k=n*(m+1)
    for j in range(m):
        for i in range(n-1): q=j*n+i; fs.append((q,q+1,q+n+1,q+n)); fs.append((k+q+n,k+q+n+1,k+q+1,k+q))
    for i in range(n-1): fs+= [(i,k+i,k+i+1,i+1),(m*n+i+1,k+m*n+i+1,k+m*n+i,m*n+i)]
    for j in range(m): fs+=[(j*n,(j+1)*n,k+(j+1)*n,k+j*n),(j*n+n-1,k+j*n+n-1,k+(j+1)*n+n-1,(j+1)*n+n-1)]
    b.poly(vs,fs,mat)

# Jede Funktion füllt f (wird verschmolzen) und p (liegt scharf darauf)
def larva(f,p):
    for x,r in ((.07,.040),(.02,.046),(-.03,.042),(-.075,.032),(-.11,.020)): f.ball((x,0,0),r,HULL,16,.85)
    tube(f,[(.02,.03,0,.016),(.0,.10,.01,.013),(.09,.155,.01,.003)],both=True); tube(f,[(-.05,.03,0,.013),(-.09,.09,.01,.010),(-.17,.12,.0,.002)],both=True)
    for x,w,l in ((.05,.040,.055),(.0,.044,.055),(-.05,.036,.05)): shell(p,x,w,.020,l,.030)
    spine(p,.10,.018,.0,.055,.008,.25,-.05); blister(p,-.035,0,.040,.013,False,False); blister(p,.085,.020,.024,.007,True,False); f.engines.append((-.12,0,0,.020))
def biter(f,p):
    for x,r in ((.20,.095),(.10,.110),(-.02,.105),(-.13,.088),(-.23,.066),(-.31,.044)): f.ball((x,0,0),r,HULL,20,.75)
    tube(f,[(.22,.06,0,.045),(.33,.13,.01,.036),(.43,.09,.01,.018),(.47,.02,.0,.004)],both=True)   # Kiefer
    for i,(x,y,e) in enumerate(((.10,.21,.02),(-.03,.23,-.13),(-.16,.19,-.28))): tube(f,[(x,.07,0,.030),(x+.03,y*.8,.03,.024),(e,y+.05,.0,.016),(e-.10,y+.02,-.02,.003)],both=True)
    for x,w,l,h in ((.17,.092,.12,.075),(.07,.108,.13,.085),(-.04,.104,.13,.080),(-.15,.085,.12,.066),(-.24,.062,.10,.05)): shell(p,x,w,.028,l,h)
    for i in range(4): spine(p,.33+.035*i,.128-.022*i,.015,.045,.010,-1.2,.0)
    for x in (.10,-.02,-.14): spine(p,x,0,.095,.10,.012,math.pi,.7,LITE,False)
    blister(p,.25,.045,.062,.014,True); blister(p,-.09,.070,.055,.016); f.engines.append((-.33,0,0,.036))
def spiker(f,p):
    for i in range(12): t=i/11; f.ball((.42-.92*t,0,0),.105*S(math.pi*(.16+.78*t))**.8+.012,HULL,18,.72)
    tube(f,[(.24,.05,0,.055),(.10,.20,.0,.045),(-.14,.29,-.01,.028),(-.36,.27,-.02,.005)],both=True); tube(f,[(.05,.05,0,.045),(-.12,.16,0,.036),(-.34,.19,-.01,.020),(-.52,.14,-.02,.004)],both=True)
    f.plate([(.28,.02),(.10,.19),(-.14,.27),(-.30,.24),(-.22,.03)],-.018,.022,.01,HULL)
    tube(f,[(-.42,0,0,.05),(-.52,.03,.01,.034),(-.62,-.02,.01,.018),(-.70,.02,.0,.003)])
    for i in range(6): shell(p,.31-.13*i,.098*S(math.pi*(.24+.60*i/5)),.030,.15,.070)
    for i in range(7):
        t=i/6; spine(p,.27-.62*t,.030,.080,.17-.05*abs(t-.3),.014,math.pi-.42,.55); spine(p,.12-.42*t,.155+.09*S(math.pi*t),.020,.11,.011,math.pi-.75,.25)
    tube(f,[(.40,.03,0,.03),(.50,.055,.0,.018),(.57,.03,.0,.003)],both=True); blister(p,.36,.034,.050,.014); 
    for x in (.12,-.06,-.22): blister(p,x,.120,.028,.018)
    f.muzzles+= [(.52,0,0)]; f.engines.append((-.44,.05,0,.036)); f.engines.append((-.44,-.05,0,.036))
def spitter(f,p):
    f.ball((-.10,0,0),.200,HULL,24,.62); f.ball((.12,0,0),.135,HULL,20,.7); f.ball((-.30,.10,0),.12,HULL,18,.7); f.ball((-.30,-.10,0),.12,HULL,18,.7)
    tube(f,[(.16,0,.02,.095),(.34,0,.04,.070),(.48,0,.03,.075),(.55,0,.02,.092)])
    for x,y in ((-.02,.18),(-.20,.23)): tube(f,[(x,y*.6,0,.05),(x+.02,y+.10,.02,.030),(x-.16,y+.13,.0,.005)],both=True)
    p.torus((.565,0,.02),.070,.024,LITE,'x',28,8); p.ball((.55,0,.02),.055,GLOW,16)
    for i in range(9): q=i*math.tau/9; p.cyl((.565,C(q)*.072,.02+S(q)*.072),(.625,C(q)*.045,.02+S(q)*.045),.012,.001,LITE,6)
    for x,y,r in ((-.02,.075,.062),(-.15,.125,.070),(-.29,.105,.062),(-.17,0,.052),(-.32,0,.040),(-.40,.07,.030)): blister(p,x,y,.115 if y<.08 else .085,r)
    for x,w,l,h in ((.20,.105,.13,.085),(.09,.125,.12,.090)): shell(p,x,w,.030,l,h)
    for i in range(5): spine(p,.05-.10*i,.200+.015*S(i),.030,.10,.013,math.pi-.8,.35)
    blister(p,.27,.045,.085,.012); f.muzzles.append((.62,0,.02)); 
    for sg in (1,-1): f.engines.append((-.41,sg*.10,0,.042))
def ripper(f,p):
    for i in range(16): t=i/15; f.ball((.52-1.20*t,0,0),.165*S(math.pi*(.12+.80*t))**.75+.015,HULL,20,.70)
    tube(f,[(.22,.08,.0,.095),(.26,.30,.02,.080),(.52,.40,.03,.060),(.80,.30,.03,.034),(.98,.12,.02,.004)],both=True)      # Sicheln
    tube(f,[(-.05,.08,.0,.075),(-.16,.30,.0,.055),(-.40,.40,-.01,.034),(-.62,.34,-.02,.005)],both=True); tube(f,[(-.32,.06,.0,.06),(-.48,.20,.0,.040),(-.72,.22,-.01,.022),(-.90,.14,-.02,.004)],both=True)
    tube(f,[(-.55,0,0,.08),(-.72,.05,.01,.055),(-.88,-.03,.01,.030),(-1.0,.03,.0,.004)])
    for i in range(8): shell(p,.42-.135*i,.170*S(math.pi*(.20+.66*i/7)),.045,.17,.115)
    for i in range(9): t=i/8; x=.40+.52*t; y=.405-.33*t**1.9; spine(p,x,y,.03,.10*(1-.5*t),.016,-1.75,.0)      # Zähne innen an der Sichel
    for i in range(6): spine(p,.24-.15*i,.045,.135,.20-.015*i,.018,math.pi-.25,.62)
    tube(p,[(.30,.33,.085,.020),(.52,.405,.090,.018),(.78,.31,.070,.010),(.90,.20,.045,.004)],DARK,6,True)
    for x,y,r in ((.40,.065,.022),(.33,.105,.016),(.02,.150,.028),(-.16,.150,.026),(-.32,.120,.022)): blister(p,x,y,.075,r)
    tube(f,[(.50,.04,0,.04),(.62,.075,.0,.026),(.70,.035,.0,.004)],both=True); f.muzzles+= [(.70,0,0)]
    for y in (0,.09,-.09): f.engines.append((-.60,y,0,.050))
def eater(f,p):   # Fresser: Maul voran, Fangarme rundum
    f.ball((-.12,0,0),.42,HULL,28,.55); f.ball((-.42,0,0),.32,HULL,24,.60); f.torus((.24,0,.03),.30,.13,HULL,'z',36,12,.9)
    R=random.Random(4)
    for i in range(7):   # Fangarme nach vorn
        q=(-1+2*i/6)*1.15; a=(.26+C(q)*.32,S(q)*.34); l=.62-.10*abs(q); w=.12*(1 if i%2 else -1)
        tube(f,[(a[0]-.08,a[1]*.8,.0,.080),(a[0]+C(q)*l*.35,a[1]+S(q)*l*.40+w*.4,.05,.058),(a[0]+C(q*.8)*l*.75,a[1]+S(q)*l*.55-w*.5,.03,.036),(a[0]+C(q*.6)*l*1.15,a[1]+S(q)*l*.60+w*.5,.0,.005)])
    for i in range(5): y=(.16+.085*i); tube(f,[(-.40-.05*i,y*.8,0,.060),(-.66,y*1.25,.0,.040),(-.92+.05*i,y*1.05,-.01,.022),(-1.10+.08*i,y*1.3,-.02,.004)],both=True)
    p.torus((.24,0,.13),.235,.05,DARK,'z',40,8); p.ball((.24,0,.03),.22,DARK,28,.45); p.ball((.24,0,.075),.115,GLOW,24,.45)
    for ring,(n,r0,r1,z) in enumerate(((22,.235,.12,.15),(15,.165,.07,.13))):
        for i in range(n): q=i*math.tau/n+ring*.2; p.cyl((.24+C(q)*r0,S(q)*r0,z),(.24+C(q)*r1,S(q)*r1,z+.035),.020-.004*ring,.002,LITE,7)
    for x,w,l,h in ((-.10,.38,.24,.20),(-.28,.38,.24,.21),(-.46,.32,.22,.18),(-.62,.23,.20,.13)): shell(p,x,w,.09,l,h,DARK,13)
    for i in range(6): spine(p,-.06-.11*i,.10+.05*S(i*2),.26-.02*i,.20,.024,math.pi-.3,.7)
    for x,y,r in ((-.02,.30,.040),(-.20,.36,.046),(-.38,.34,.042),(-.55,.25,.034),(.02,.17,.026)): blister(p,x,y,.15,r)
    for sg in (1,-1): f.engines.append((-.72,sg*.16,0,.07))
def brood(f,p):   # Brutträger: breiter Rumpf voller Eier
    for i in range(18): t=i/17; f.ball((.95-2.0*t,0,0),.30*S(math.pi*(.14+.78*t))**.7+.02,HULL,22,.62)
    for i in range(12): t=i/11; f.ball((.46-1.30*t,.40+.06*S(math.pi*t),-.01),.185*S(math.pi*(.14+.74*t))**.7+.015,HULL,20,.75); f.ball((.46-1.30*t,-.40-.06*S(math.pi*t),-.01),.185*S(math.pi*(.14+.74*t))**.7+.015,HULL,20,.75)
    for x in (.25,-.10,-.45): f.cyl((x,-.42,0),(x,.42,0),.12,.12,HULL,14)
    tube(f,[(.70,.12,0,.12),(.95,.30,.02,.085),(1.18,.27,.02,.045),(1.32,.10,.0,.006)],both=True)
    for i,(x,y) in enumerate(((.42,.60),(.05,.66),(-.35,.66),(-.72,.58))): tube(f,[(x,.46,0,.080),(x-.02,y+.08,.02,.055),(x-.24,y+.17,.0,.030),(x-.44,y+.08,-.02,.005)],both=True)
    for i in range(3): tube(f,[(-.85,-.16+.16*i,0,.09),(-1.08,-.22+.22*i,.0,.055),(-1.28,-.16+.16*i,.0,.030),(-1.46,-.24+.24*i,-.01,.005)])
    R=random.Random(8)
    for i in range(9):   # Eier in den Flanken
        for j in range(2): x=.36-.125*i+.05*j; y=.355+.115*j; blister(p,x,y+.02*S(i),.125+.02*S(math.pi*i/8),.050+.008*R.random())
    for i in range(9): shell(p,.76-.20*i,.30*S(math.pi*(.22+.62*i/8)),.075,.26,.185,DARK,13)
    for i in range(8): spine(p,.62-.20*i,.07,.215,.27-.02*abs(i-3),.026,math.pi-.22,.65)
    for i in range(6): spine(p,.36-.20*i,.575,.05,.17,.020,math.pi-.9,.3)
    for x,y,r in ((.80,.10,.030),(.70,.16,.024),(.88,.045,.018)): blister(p,x,y,.115,r)
    for sg in (1,-1): f.engines.append((-.90,sg*.40,0,.10))
    f.engines.append((-1.02,0,0,.10)); f.muzzles.append((1.0,0,.05))
def mother(f,p):   # Brutmutter
    for i in range(22): t=i/21; f.ball((1.35-2.5*t,0,0),.50*S(math.pi*(.15+.76*t))**.65+.03,HULL,24,.58)
    f.ball((-.55,0,0),.62,HULL,28,.52); f.ball((-1.0,.24,0),.40,HULL,24,.55); f.ball((-1.0,-.24,0),.40,HULL,24,.55)
    tube(f,[(.80,.25,0,.22),(1.05,.68,.04,.18),(1.65,.88,.05,.125),(2.20,.62,.04,.070),(2.48,.22,.02,.008)],both=True)      # große Zangen
    tube(f,[(.45,.30,0,.18),(.55,.86,.03,.14),(.95,1.18,.03,.085),(1.42,1.10,.02,.045),(1.68,.88,.0,.006)],both=True)
    for i,(x,y,e) in enumerate(((.10,1.02,-.40),(-.25,1.10,-.90),(-.60,1.02,-1.35),(-.95,.80,-1.75))): tube(f,[(x,.36,0,.16),(x-.05,y*.85,.02,.12),(e,y+.18,.0,.070),(e-.38,y+.06,-.02,.035),(e-.62,y-.12,-.03,.005)],both=True)
    for i in range(5): y=-.40+.20*i; tube(f,[(-1.25,y,0,.13),(-1.62,y*1.5+.08*(-1)**i,.0,.085),(-2.0,y*1.25,.0,.050),(-2.35-.08*(i%2),y*1.6,-.01,.006)])
    p.torus((1.18,0,.10),.27,.075,DARK,'z',44,10); p.ball((1.18,0,.0),.26,DARK,30,.5); p.ball((1.18,0,.08),.13,GLOW,24,.5)
    for ring,(n,r0,r1,z) in enumerate(((26,.27,.13,.17),(18,.19,.08,.15))):
        for i in range(n): q=i*math.tau/n+ring*.2; p.cyl((1.18+C(q)*r0,S(q)*r0,z),(1.18+C(q)*r1,S(q)*r1,z+.05),.026-.005*ring,.002,LITE,7)
    for i in range(12): t=i/11; shell(p,.86-.185*i,.56*S(math.pi*(.24+.60*t))**.8,.13,.27,.30,DARK,17)
    for i in range(12): spine(p,.80-.18*i,.12+.03*S(i*1.7),.36,.46-.03*abs(i-5),.040,math.pi-.25,.70)
    for i in range(9): spine(p,.62-.21*i,.44+.10*S(math.pi*i/8),.18,.30,.030,math.pi-.75,.42)
    for i in range(10): t=i/9; x=1.42+.98*t; y=.90-.62*t**1.8; spine(p,x,y,.05,.20*(1-.55*t),.030,-1.75,.0)
    R=random.Random(12)
    for i in range(11):
        for j in range(2): blister(p,.40-.165*i+.07*j,.42+.13*j+.05*S(math.pi*i/10),.225-.055*j,.062+.014*R.random())
    for x,y,r in ((.92,.22,.045),(.80,.30,.036),(.98,.34,.030),(.72,.20,.026)): blister(p,x,y,.23,r)
    tube(p,[(1.05,.72,.20,.040),(1.62,.90,.19,.034),(2.10,.68,.12,.020),(2.30,.46,.06,.005)],DARK,7,True)
    for sg in (1,-1): f.engines.append((-1.35,sg*.30,0,.17)); f.engines.append((-1.15,sg*.62,0,.12))
    f.engines.append((-1.45,0,0,.17)); f.muzzles.append((1.45,0,.1))
def nest(f,p):   # Brutnest: Knolle mit Wurzelarmen und Eierkränzen
    R=random.Random(21); f.ball((0,0,0),.82,HULL,36,.62)
    for i in range(9): q=i*math.tau/9+.2; f.ball((C(q)*.72,S(q)*.72,-.02),.36+.06*(i%2),HULL,24,.66)
    for i in range(14):
        q=i*math.tau/14+R.uniform(-.08,.08); l=R.uniform(1.75,2.12); w=R.choice((-1,1))*.22; P=lambda r,o:(C(q)*r-S(q)*o,S(q)*r+C(q)*o)
        tube(f,[(*P(.70,0),0,.21),(*P(1.10,w*.6),.05,.155),(*P(1.50,-w*.5),.02,.095),(*P(l,w),-.03,.008)])
        for j in range(4): r=.95+.25*j; spine(p,*P(r,w*(.5-.35*j)),.16-.03*j,.18,.028,q,.75,LITE,False)
        blister(p,*P(1.22,w*.35),.19,.055,False)
    p.torus((0,0,.44),.36,.11,DARK,'z',48,10); p.ball((0,0,.36),.35,DARK,32,.45); p.ball((0,0,.46),.17,GLOW,28,.5)
    for i in range(24): q=i*math.tau/24; p.cyl((C(q)*.36,S(q)*.36,.52),(C(q)*.17,S(q)*.17,.60),.036,.003,LITE,7)
    for n,r,z,s in ((14,.62,.40,.075),(20,.86,.27,.080)):
        for i in range(n): q=i*math.tau/n+r; blister(p,C(q)*r,S(q)*r,z,s*R.uniform(.8,1.15),False)
    for i in range(18): q=i*math.tau/18+.1; spine(p,C(q)*1.02,S(q)*1.02,.18,.34,.045,q,.55,LITE,False)
def pod(f,p):   # Brutbrocken: ein Asteroid, in dem sich der Schwarm eingenistet hat
    R=random.Random(9); f.ball((0,0,0),.62,HULL,30,.72)
    for i in range(15): q=i*math.tau/15; r=R.uniform(.42,.66); f.ball((C(q)*r*1.12,S(q)*r*.92,R.uniform(-.10,.12)),R.uniform(.16,.34),HULL,14,.75)
    for i in range(9): q=R.uniform(0,math.tau); r=R.uniform(.0,.40); f.ball((C(q)*r,S(q)*r,R.uniform(.28,.40)),R.uniform(.12,.22),HULL,12,.7)
    for a,b_,w in ((.3,2.2,.16),(2.5,4.4,-.18),(4.7,6.6,.15),(1.4,5.6,.10)):   # Fleisch kriecht aus den Spalten
        tube(p,[(C(a)*.80,S(a)*.70,.10,.030),(C(a)*.45,S(a)*.42,.43,.062),(w,-w,.52,.070),(C(b_)*.45,S(b_)*.42,.43,.056),(C(b_)*.82,S(b_)*.70,.08,.022)],ACC,8)
    for x,y,r in ((.10,.12,.095),(-.12,.05,.080),(.02,-.14,.085),(.24,-.04,.060),(-.26,-.12,.055),(-.20,.26,.060),(.34,.24,.055),(.30,-.32,.060),(-.42,.10,.050),(-.36,-.34,.050)): blister(p,x,y,.60-.42*(x*x+y*y)**.5,r,False)
    for i in range(9): q=i*math.tau/9+.3; spine(p,C(q)*.62,S(q)*.55,.24,.20,.026,q,.6,LITE,False)
def spore(f,p):   # Spore: treibt im All und reift
    f.ball((0,0,0),.30,HULL,26,.9)
    for i in range(7):
        q=i*math.tau/7; w=.10*(1 if i%2 else -1); tube(f,[(C(q)*.22,S(q)*.22,0,.055),(C(q)*.46-S(q)*w,S(q)*.46+C(q)*w,.02,.034),(C(q)*.72+S(q)*w,S(q)*.72-C(q)*w,.0,.018),(C(q)*.95,S(q)*.95,-.01,.003)])
    p.ball((0,0,.13),.21,TEAM,24,.8); p.ball((0,0,.21),.14,GLOW,20,.7)
    for i in range(7): q=i*math.tau/7+.45; spine(p,C(q)*.25,S(q)*.25,.16,.20,.022,q,.7,LITE,False)
KIND=dict(pod=pod,spore=spore,fighter=larva,corvette=biter,frigate=spiker,missile=spitter,destroyer=ripper,special=eater,carrier=brood,dreadnought=mother,station=nest)

def settle(body,o,deep):
    """Schiebt Zähne und Dornen, die neben dem Körper schweben, bis sie in ihm stecken."""
    from mathutils.bvhtree import BVHTree
    tree=BVHTree.FromPolygons([v.co for v in body.data.vertices],[q.vertices for q in body.data.polygons]); up=list(range(len(o.data.vertices)))
    def root(i):
        while up[i]!=i: up[i]=up[up[i]]; i=up[i]
        return i
    for e in o.data.edges: up[root(e.vertices[0])]=root(e.vertices[1])
    parts={}
    for i in range(len(up)): parts.setdefault(root(i),[]).append(i)
    # Dornen bestehen aus mehreren Kegeln hintereinander: Was sich berührt, wandert gemeinsam.
    V=o.data.vertices; mid={k:sum((V[i].co for i in g),Vector())/len(g) for k,g in parts.items()}; keys=list(parts); link={k:k for k in keys}
    def top(k):
        while link[k]!=k: k=link[k]
        return k
    small=[k for k in keys if len(parts[k])<=32]
    for a_,k in enumerate(small):
        for m in small[a_+1:a_+2]:
            if min((V[i].co-V[j].co).length for i in parts[k] for j in parts[m])<deep*.5: link[top(m)]=top(k)
    groups={}
    for k in small: groups.setdefault(top(k),[]).extend(parts[k])
    n=0
    for g in groups.values():
        best=None
        for i in g:
            hit=tree.find_nearest(V[i].co)
            if hit[0] is not None and (best is None or hit[3]<best[1]): best=(i,hit[3],hit[0])
        inside=any((V[i].co-tree.find_nearest(V[i].co)[0]).dot(tree.find_nearest(V[i].co)[1])<0 for i in g)
        if best and not inside:
            d=best[2]-V[best[0]].co; d+=d.normalized()*deep
            for i in g: V[i].co+=d
            n+=1
    print('## angelegt:',n,'von',len(groups))

def make(kind):
    f,p=B2(3),B2(5); KIND[kind](f,p); xs=[v.co.x for v in f.bm.verts]+[v.co.x for v in p.bm.verts]; L=max(xs)-min(xs); c=0 if kind=='station' else (max(xs)+min(xs))/2
    for b in (f,p):
        for v in b.bm.verts: v.co.x-=c
    eng=[[x-c,y,z,r] for x,y,z,r in f.engines]; muz=[[x-c,y,z] for x,y,z in f.muzzles]; A=mats()
    if kind=='pod': A[0]=flesh('fels',(.045,.040,.038),(.13,.115,.105),(.27,.245,.22),1.3,.9,.35); A[0].pass_index=1
    if kind=='pod': A[6]=flesh('fleisch',(.050,.018,.040),(.175,.050,.085),(.36,.145,.150)); A[6].pass_index=7
    def mesh(b,n):
        me=bpy.data.meshes.new(n); b.bm.normal_update(); b.bm.to_mesh(me); b.bm.free(); o=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(o)
        for m in A: me.materials.append(m)
        return o
    a,o=mesh(f,'leib'),mesh(p,'panzer'); px=SIZE[kind]; vox=L/px*1.15
    r=a.modifiers.new('r','REMESH'); r.mode='VOXEL'; r.voxel_size=vox; r.use_smooth_shade=True
    s=a.modifiers.new('s','SMOOTH'); s.factor=.6; s.iterations=7
    for i,(sz,st) in enumerate(((.11*L**.5,.030*L**.6),(.035*L**.5,.012*L**.6))):
        t=bpy.data.textures.new('t%d'%i,'CLOUDS'); t.noise_scale=sz; t.noise_depth=3; d=a.modifiers.new('d%d'%i,'DISPLACE'); d.texture=t; d.strength=st; d.mid_level=.5
    for q in o.data.polygons: q.use_smooth=True
    dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(a.evaluated_get(dg)); a.modifiers.clear(); a.data=me; me.materials.clear()
    for m in A: me.materials.append(m)
    for q in me.polygons: q.use_smooth=True; q.material_index=0
    settle(a,o,.012*L**.5)
    for x in bpy.context.selected_objects: x.select_set(False)
    a.select_set(True); o.select_set(True); bpy.context.view_layer.objects.active=a; bpy.ops.object.join(); return a,(px-8)/L,{'eng':eng,'muz':muz}
