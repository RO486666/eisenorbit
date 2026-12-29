# Alle Modelle fürs Spiel. Bug zeigt nach +X. make(name) -> Objekt, Bildpunkte je Einheit, Zusatzangaben
import sys,os; HIER=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HIER); SPIEL=os.path.dirname(os.path.dirname(HIER))+'/'; WERK=os.environ.get('WERK','/tmp/relief/'); os.makedirs(WERK+'bk',exist_ok=True)
import sys; pass
import bpy, math, random
from mathutils import Vector
from kit import *
from mat5 import armor as a, emit, flat, rock
import kit, fleets, ships
from fleets import keil, klinge, gleiter, fighter
D=fleets.DIM; K=fleets.RANK
D.update(missile=(1.18,.50,.13),special=(2.0,.70,.19),dreadnought=(4.5,1.30,.35)); K.update(missile=1,special=3,dreadnought=5)
fleets.DIM=kit.DIM=D
import special   # Forschungsschiffe
import flotte    # Klassen mit eigenem Umriss
SIZE=dict(fighter=128,corvette=164,frigate=212,missile=216,destroyer=274,cruiser=326,special=430,carrier=424,battleship=500,dreadnought=700,drone=112,station=660)   # Bildpunkte in Längsrichtung

def mats(f):
    lamp=lambda n:emit(n,(1,1,1),1)
    H={'u':(.40,.41,.43),'d':(.235,.180,.150),'v':(.33,.40,.40),'n':(.30,.31,.32)}[f]; Q={'u':(.05,.055,.065),'d':(.050,.040,.034),'v':(.045,.060,.070),'n':(.06,.062,.068)}[f]; Z={'u':(.55,.56,.57),'d':(.44,.35,.27),'v':(.62,.68,.66),'n':(.5,.5,.5)}[f]
    seam,wear,dirt=(.35,.25,.35) if f=='v' else (.6,.5,.6)
    A=[a('h',H,0,.40,.16,5,seam,wear,0,dirt),a('d',Q,0,.5,.3,14),a('t',(.5,.5,.5),0,.34,.10,7,.4,.4),lamp('g'),lamp('w'),a('l',Z,0,.35),a('a',(.62,.30,.05),0,.5,.1,6,.5,.4)]
    for i,m in enumerate(A): m.pass_index=i+1
    return A
# ------------------------------------------------------------ Zusatzteile
def cells(b,x,y,z,nx,ny,s,mat=TEAM,h=.02):
    """Raketensilo: Rahmen mit vielen Deckeln."""
    b.box((x,y,z),(nx*s*1.12,ny*s*1.16,h),HULL,0,.96); b.box((x,y,z+h*.9),(nx*s*1.02,ny*s*1.04,h*.3),DARK)
    for i in range(nx):
        for j in range(ny): b.box((x+(i-(nx-1)/2)*s,y+(j-(ny-1)/2)*s,z+h*1.1),(s*.72,s*.72,h*.35),mat if (i+j)%2 else LITE,0,.8)
def deck(b,x0,x1,y,w,z,h,sg=1,n=9):
    """Flugdeck: dunkle Bahn mit Mittellinie, Randlichtern und Hangartor."""
    L=x1-x0; c=(x0+x1)/2; b.box((c,y,z-h),(L,w,h),HULL,0,.99); b.box((c,y,z),(L*.985,w*.86,h*.10),DARK)
    for i in range(n): b.box((x0+L*(i+.5)/n,y,z+h*.10),(L/n*.5,w*.035,h*.03),LITE)
    for i in range(n*2):
        for q in (1,-1): b.box((x0+L*(i+.5)/n/2,y+q*w*.43,z+h*.08),(L*.010,w*.03,h*.12),GLOW)
    b.box((x0+L*.04,y,z+h*.05),(L*.07,w*.72,h*1.0),HULL,0,.9); b.box((x0+L*.078,y,z+h*.10),(L*.004,w*.56,h*.55),WIN)
    for i in range(3): b.box((x0+L*(.22+.2*i),y+w*.24*(1 if i%2 else -1),z+h*.10),(L*.050,w*.10,h*.22),TEAM,.3)
def pods(b,x,y,z,l,r,mat=HULL,face=1):
    b.cyl((x-l/2,y,z),(x+l/2,y,z),r,r*.92,mat,16); b.cyl((x+l/2,y,z),(x+l*.62,y,z),r*.92,r*.5,DARK,16)
# ------------------------------------------------------------ Union: Speere
def union(kind):
    if kind=='fighter':
        b=fighter('keil'); b.plate([(.02,.012),(-.10,.026),(-.12,.012)],.012,.034,.004,LITE); return b
    if kind=='drone': return drone('u')
    if kind=='station': return yard_u()
    L,W,H=D[kind]; h=L/2; k=L**.45; b=keil(kind,3+K[kind]) if kind!='special' else bastion()
    if kind=='missile':
        for sg in (1,-1):
            b.loft([(-h*.62,W*.10,-H*.5,H*.45,sg*W*.66),(-h*.50,W*.17,-H*.6,H*.62,sg*W*.66),(h*.30,W*.17,-H*.6,H*.62,sg*W*.66),(h*.42,W*.12,-H*.4,H*.42,sg*W*.66)],HULL,0,False,.25); cells(b,-h*.10,sg*W*.66,H*.60,8,3,W*.105); b.box((-h*.1,sg*W*.50,-H*.2),(h*.5,W*.16,H*.4),DARK); b.engine(-h*.62,sg*W*.66,-H*.02,H*.30)
            b.box((h*.36,sg*W*.66,H*.30),(h*.05,W*.24,H*.3),TEAM,0,.8)
    if kind=='carrier':
        for sg in (1,-1):
            deck(b,-h*.90,h*.62,sg*W*.60,W*.30,H*.55,H*.42)
            for x in (-.7,-.1,.4): b.box((h*x,sg*W*.44,-H*.1),(h*.10,W*.20,H*.4),DARK)
            b.plate([(h*.62,sg*W*.46),(h*.80,sg*W*.54),(h*.80,sg*W*.60),(h*.62,sg*W*.74)],-H*.2,H*.50,.02*k,HULL,False); b.box((h*.69,sg*W*.58,H*.48),(h*.05,W*.12,H*.05),TEAM); b.engine(-h*.92,sg*W*.60,H*.12,H*.26)
    if kind=='dreadnought':
        for sg in (1,-1):
            y=sg*W*.72; b.loft([(-h*.86,W*.07,-H*.40,H*.30,y),(-h*.74,W*.13,-H*.55,H*.56,y),(-h*.10,W*.13,-H*.55,H*.52,y),(h*.24,W*.09,-H*.40,H*.36,y),(h*.40,W*.03,-H*.15,H*.10,y)],HULL,0,False,.3)
            b.plate([(-h*.66,y-W*.075),(-h*.16,y-W*.075),(-h*.16,y+W*.075),(-h*.66,y+W*.075)],H*.4,H*.72,.02*k,HULL,False); b.box((-h*.42,y,H*.70),(h*.10,W*.155,H*.05),TEAM)
            for x in (-.60,-.22): b.turret(h*x,y,H*.70,H*.62,1,3)
            b.turret(h*.10,y,H*.50,H*.50,1,2); b.engine(-h*.86,y,-H*.05,H*.30)
            for x in (-.62,-.30,.0): b.box((h*x,sg*W*.56,-H*.25),(h*.09,W*.22,H*.50),DARK); b.box((h*x,sg*W*.56,H*.22),(h*.05,W*.20,H*.10),LITE)
            b.rim([(-h*.80,abs(y)+W*.132),(h*.05,abs(y)+W*.125)],H*.10,.05,.018,.7,WIN,sg>0)
        b.torus((-h*.50,0,H*1.18),W*.10,W*.014,LITE,'z',36,8); b.ball((-h*.50,0,H*1.16),W*.05,GLOW,16,.6)
        cells(b,-h*.06,0,H*.34,6,3,W*.05)
    return b
def bastion():
    b=B2(21); L,W,H=D['special']; h=L/2; k=L**.45
    b.loft([(-h*.96,W*.16,-H*.5,H*.3),(-h*.5,W*.26,-H*.7,H*.5),(h*.3,W*.22,-H*.6,H*.42),(h*.80,W*.10,-H*.3,H*.2),(h*.98,W*.04,-H*.1,H*.05)],DARK)
    b.greeble(420,-h*.9,h*.8,0,W*.26,.035,.6,((DARK,4),(HULL,2),(LITE,1)))
    b.plate([(-h*.92,0),(-h*.92,W*.14),(-h*.45,W*.30),(-h*.20,W*.26),(-h*.20,0)],-H*.4,H*.56,.035); b.plate([(h*.18,0),(h*.18,W*.24),(h*.55,W*.20),(h*.98,W*.05),(h*.98,0)],-H*.3,H*.48,.035); b.plate([(h*.30,W*.05),(h*.30,W*.17),(h*.62,W*.12),(h*.72,W*.05)],H*.3,H*.54,.02,TEAM)
    R=h*.60; b.torus((0,0,0),R,H*.34,HULL,'z',72,12,.8); b.torus((0,0,H*.22),R,H*.10,DARK,'z',72,8); 
    for i in range(24):
        q=i*math.tau/24; c,s=math.cos(q),math.sin(q)
        if i%4==2: b.box((c*R,s*R,H*.18),(H*.9,H*.62,H*.30),HULL,q,.8); b.ball((c*R,s*R,H*.50),H*.20,GLOW,14); b.torus((c*R,s*R,H*.48),H*.24,H*.05,LITE,'z',20,6)
        else: b.box((c*R,s*R,H*.20),(H*.16,H*.70,H*.12),TEAM if i%4==0 else LITE,q)
    for q in (.7,-.7,math.pi-.7,math.pi+.7): b.cyl((math.cos(q)*W*.2,math.sin(q)*W*.2,0),(math.cos(q)*R*.98,math.sin(q)*R*.98,0),H*.20,H*.16,HULL,12)
    b.cyl((0,0,H*.3),(0,0,H*.86),W*.24,W*.18,HULL,28); b.torus((0,0,H*.80),W*.17,W*.022,LITE,'z',36,8); b.ball((0,0,H*.86),W*.12,GLOW,24,.7)
    for x in (-.62,): b.turret(h*x,0,H*.55,H*.6,1,2)
    b.turret(h*.44,0,H*.46,H*.55,1,2)
    for y in (.09,-.09): b.engine(-h*.92,y*W,-H*.05,H*.40)
    for sg in (1,-1): b.engine(-R*.94,sg*W*.42,0,H*.26)
    b.windows(-h*.85,-h*.25,H*.3,40,.010,.7,2); return b
def yard_u():
    b=B2(11); r=b.r   # Werft: offener Ring mit zwei Andockarmen
    n=30
    for i in range(n):
        q0=math.radians(62+(236/n)*i); q1=math.radians(62+(236/n)*(i+.86)); P=lambda q,R:(math.cos(q)*R,math.sin(q)*R); w=.30 if i%5 else .37
        b.plate([P(q0,1.55-w),P(q0,1.55+w),P(q1,1.55+w),P(q1,1.55-w)],-.22,.20+(.06 if i%5==0 else 0),.03,HULL,False)
        if i%5==2: b.plate([P(q0+.02,1.50),P(q0+.02,1.66),P(q1-.02,1.66),P(q1-.02,1.50)],.18,.25,.012,TEAM,False)
        m=(q0+q1)/2; b.box((*P(m,1.26),.02),(.012,.10,.05),WIN,m); b.box((*P(m,1.85),.05),(.012,.12,.05),WIN,m)
    b.torus((0,0,.02),1.55,.16,DARK,'z',96,10)
    b.loft([(-2.10,.30,-.3,.30),(-1.9,.52,-.35,.45),(-.9,.52,-.35,.45),(-.55,.34,-.25,.28)],HULL,0,False,.25); b.plate([(-1.95,0),(-1.95,.34),(-1.05,.34),(-.85,0)],.4,.72,.05); b.plate([(-1.75,0),(-1.75,.20),(-1.25,.20),(-1.12,0)],.7,1.0,.05); b.box((-1.10,0,.80),(.03,.26,.07),WIN); b.box((-1.5,0,.98),(.12,.5,.06),HULL); b.mast(-1.6,.1,1.0,.6,.012)
    b.cyl((-1.45,0,1.0),(-1.45,0,1.12),.16,.13,DARK,24); b.ball((-1.45,0,1.13),.11,GLOW,20,.6)
    for sg in (1,-1):
        c=(.74*1.0,sg*1.38); b.loft([(.30,.22,-.28,.26,c[1]),(.45,.36,-.34,.42,c[1]),(1.10,.36,-.34,.42,c[1]),(1.30,.20,-.2,.22,c[1])],HULL,0,False,.25); b.cyl((.78,c[1],.4),(.78,c[1],.56),.24,.20,DARK,28); b.torus((.78,c[1],.55),.20,.03,LITE,'z',32,8); b.ball((.78,c[1],.55),.13,GLOW,20,.6); b.turret(1.05,c[1],.42,.26,1,2); b.box((.52,c[1],.41),(.10,.46,.05),TEAM)
        for q in (.0,.26): b.loft([(1.2,.055,-.10,.08,c[1]-sg*(.12+q)),(2.05,.030,-.06,.05,c[1]-sg*(.12+q))],HULL,0,False,.3); b.box((2.05,c[1]-sg*(.12+q),-.02),(.03,.07,.05),GLOW)
        b.truss(-.5,.6,sg*.62,0,.05,.010,9); b.box((.62,sg*.62,-.04),(.10,.16,.10),ACC)
        for i in range(6): b.box((-.45+i*.2,sg*.62,.06),(.04,.04,.03),WIN)
    b.greeble(420,-2,-.6,0,.5,.06,.4,((HULL,4),(LITE,1),(DARK,2)),.8); b.greeble(300,.3,1.25,1.0,1.75,.05,.4,((HULL,4),(LITE,1),(DARK,2)),.8); b.windows(-1.9,-.8,.1,36,.022,.7,3); return b
# ------------------------------------------------------------ Dominat: Klingen
def dominat(kind):
    if kind=='fighter':
        b=B2(4); b.plate([(.16,0),(.04,.028),(-.10,.030),(-.12,0)],-.014,.024,.010); b.plate([(.13,.075),(.05,.13),(-.09,.125),(-.12,.06),(-.04,.022),(.0,.05)],-.008,.012,.006); b.plate([(.06,.098),(.02,.118),(-.07,.112),(-.06,.080)],.006,.017,.003,TEAM); b.box((.03,0,.020),(.05,.018,.012),WIN,0,.6); b.engine(-.11,0,.003,.020); return b
    if kind=='drone': return drone('d')
    if kind=='station': return yard_d()
    if kind=='special': return ram()
    L,W,H=D[kind]; h=L/2; k=L**.45; b=klinge(kind,7+K[kind])
    if kind=='missile':
        for sg in (1,-1):
            for i in range(3):
                x=-h*.50+i*h*.30; y=sg*W*(.62-.03*i); b.box((x,y,-H*.1),(h*.24,W*.26,H*.62),HULL,sg*-.10,.95)
                for j in range(3): b.cyl((x+h*.10,y+(j-1)*W*.075,H*.30),(x+h*.15,y+(j-1)*W*.075,H*.30),W*.034,W*.034,TEAM,10); b.cyl((x-h*.10,y+(j-1)*W*.075,H*.52),(x+h*.10,y+(j-1)*W*.075,H*.52),W*.034,W*.034,LITE if j%2 else HULL,10)
    if kind=='carrier':
        for sg in (1,-1): deck(b,-h*.70,h*.40,sg*W*.24,W*.21,H*.52,H*.40)
        for x in (-.55,.05): b.box((h*x,0,H*.86),(h*.06,W*.34,H*.12),HULL,0,.9)
    if kind=='dreadnought':
        n=8   # zweite, äußere Klinge
        for i in range(n):
            t0,t1=i/n+.008,(i+1)/n-.008; f=lambda t:(h*(-.92+1.40*t),W*(.62+.34*math.sin(min(1,t*1.1)*math.pi*.60)-.10*t)); wd=lambda t:W*(.115*(1-t)**.5+.012); p,q=f(t0),f(t1)
            b.plate([(p[0],p[1]-wd(t0)),(q[0],q[1]-wd(t1)),(q[0]+h*.02,q[1]+wd(t1)*.4),(p[0]+h*.02,p[1]+wd(t0)*.4)],-H*.30,H*(.44*(1-t0)**.5+.06),.03,HULL,True,.2)
            if i in (1,4): b.plate([(p[0]+h*.02,p[1]-wd(t0)*.6),(q[0]-h*.02,q[1]-wd(t1)*.6),(q[0]-h*.02,q[1]-wd(t1)*.1),(p[0]+h*.02,p[1]-wd(t0)*.1)],0,H*(.44*(1-t0)**.5+.06)+.016,.012,TEAM,True,.2)
        for sg in (1,-1):
            for x in (-.55,-.15): b.box((h*x,sg*W*.55,-H*.2),(h*.08,W*.40,H*.36),DARK); b.turret(h*(x+.02),sg*W*.62,H*.44,H*.55,1,3)
            b.engine(-h*.90,sg*W*.60,0,H*.30)
        b.ball((-h*.45,0,H*1.16),W*.055,GLOW,18,.7); b.torus((-h*.45,0,H*1.12),W*.075,W*.014,LITE,'z',30,8)
    return b
def ram():
    b=B2(31); L,W,H=D['special']; W*=1.05; h=L/2
    b.loft([(-h*.95,W*.22,-H*.5,H*.35),(-h*.4,W*.30,-H*.7,H*.55),(h*.35,W*.26,-H*.7,H*.5),(h*.55,W*.2,-H*.5,H*.4)],DARK); b.greeble(420,-h*.9,h*.5,0,W*.3,.035,.6,((DARK,4),(HULL,2),(LITE,1)))
    b.plate([(h*1.02,0),(h*.90,W*.16),(h*.62,W*.40),(h*.34,W*.50),(h*.44,W*.24),(h*.36,0)],-H*.75,H*.80,.05); b.plate([(h*.92,0),(h*.84,W*.09),(h*.64,W*.24),(h*.58,W*.14),(h*.56,0)],H*.6,H*.98,.04,TEAM)
    for i in range(3): x=.18-.30*i; b.plate([(h*(x+.13),W*.16),(h*(x+.06),W*(.42-.03*i)),(h*(x-.15),W*(.50-.05*i)),(h*(x-.12),W*.16)],-H*.4,H*.52,.03,HULL,True,.15); b.plate([(h*(x+.05),W*.30),(h*(x+.02),W*.40),(h*(x-.07),W*.43),(h*(x-.05),W*.30)],H*.3,H*.55,.01,TEAM if i==1 else LITE,True,.15)
    b.plate([(-h*.80,0),(-h*.80,W*.10),(-h*.2,W*.14),(h*.12,W*.08),(h*.16,0)],H*.4,H*.92,.03); b.box((h*.06,0,H*.75),(h*.02,W*.12,H*.08),WIN); b.turret(-h*.40,0,H*.92,H*.6,1,2)
    for sg in (1,-1):
        b.cyl((-h*.95,sg*W*.40,0),(-h*.30,sg*W*.40,0),H*.42,H*.36,HULL,20); b.torus((-h*.6,sg*W*.40,0),H*.41,H*.06,TEAM,'x',28,8); b.engine(-h*.95,sg*W*.40,0,H*.50)
    b.engine(-h*.93,0,0,H*.55); b.windows(-h*.7,h*.1,H*.62,36,.010,.6,2); return b
def yard_d():
    b=B2(17); P=lambda q,R:(math.cos(q)*R,math.sin(q)*R)
    for sg in (1,-1):   # zwei Sicheln um einen Hochofen
        n=11
        for i in range(n):
            t0,t1=i/n+.008,(i+1)/n-.008; q=lambda t:math.pi-.12-2.35*t; w=lambda t:.42*(1-t)**.5+.05; R=lambda t:1.62+.10*math.sin(t*3)
            p=[P(q(t0),R(t0)-w(t0)),P(q(t0),R(t0)+w(t0)),P(q(t1),R(t1)+w(t1)),P(q(t1),R(t1)-w(t1))]; p=[(x,y*sg) for x,y in p]
            b.plate(p,-.25,.42*(1-t0)**.5+.10,.04,HULL,False)
            if i in (1,2,5,8): p=[P(q(t0)-.01,R(t0)-w(t0)*.4),P(q(t0)-.01,R(t0)+w(t0)*.35),P(q(t1)+.01,R(t1)+w(t1)*.35),P(q(t1)+.01,R(t1)-w(t1)*.4)]; b.plate([(x,y*sg) for x,y in p],0,.42*(1-t0)**.5+.13,.012,TEAM,False)
            m=q((t0+t1)/2); c=P(m,R(t0)-w(t0)*1.06); b.box((c[0],c[1]*sg,.02),(.02,.16,.05),WIN,m*sg)
            if i in (3,6,9): c=P(m,R(t0)); b.turret(c[0],c[1]*sg,.42*(1-t0)**.5+.08,.30,1,2)
        b.cyl((-.9,sg*.52,.3),(-1.0,sg*.55,1.0),.20,.15,HULL,20); b.torus((-.98,sg*.55,.86),.17,.03,TEAM,'z',26,8); b.cyl((-1.0,sg*.55,.99),(-1.0,sg*.55,1.01),.13,.13,GLOW,18)
        for x in (-.2,.45,1.1): b.box((x,sg*.95,-.12),(.10,1.0,.16),DARK); b.box((x,sg*.52,.02),(.14,.12,.12),ACC)
    b.loft([(-2.0,.36,-.3,.3),(-1.7,.62,-.35,.46),(-.7,.56,-.35,.46),(-.3,.30,-.25,.3)],HULL,0,False,.3); b.plate([(-1.8,0),(-1.8,.30),(-1.2,.36),(-.8,.22),(-.62,0)],.4,.80,.06); b.plate([(-1.6,0),(-1.6,.16),(-1.15,.18),(-.98,0)],.75,1.12,.05); b.box((-1.02,0,.86),(.03,.22,.07),WIN); b.ball((-1.35,0,1.12),.12,GLOW,18,.7); b.torus((-1.35,0,1.1),.16,.03,LITE,'z',28,8)
    b.greeble(500,-1.9,-.3,0,.55,.07,.5,((HULL,4),(LITE,1),(DARK,3)),.8); b.windows(-1.8,-.5,.1,36,.022,.7,3); b.loft([(-.3,.14,-.12,.08),(.5,.20,-.16,.12),(1.2,.10,-.1,.06)],DARK,0,False,.2); b.greeble(160,-.2,1.1,0,.2,.05,.7,((HULL,2),(LITE,2),(ACC,1)),.8); return b
# ------------------------------------------------------------ Vael: gewachsene Gleiter
def body(b,x0,x1,w,z0,z1,y=0,mat=HULL,p=.75,mirror=False,ch=.5,bend=0,n=22,e=.72):
    b.loft([(x0+(x1-x0)*t,w*max(.015,math.sin(math.pi*t**p)**e),z0*max(.015,math.sin(math.pi*t**p)**e),z1*max(.015,math.sin(math.pi*t**p)**e),bend*math.sin(math.pi*t)) for t in [i/n for i in range(n+1)]],mat,y,mirror,ch)
def vael(kind):
    if kind=='fighter':
        b=B2(5); body(b,-.13,.18,.026,-.014,.026); b.plate([(.05,.018),(.00,.075),(-.10,.150),(-.15,.150),(-.08,.075),(-.09,.018)],-.006,.010,.004,HULL,True,.1); b.plate([(-.02,.070),(-.10,.140),(-.135,.143),(-.075,.075)],.004,.013,.002,TEAM,True,.1); b.ball((.05,0,.020),.014,WIN,12,.6); b.engine(-.10,0,.004,.020); return b
    if kind=='drone': return drone('v')
    if kind=='station': return yard_v()
    if kind=='special': return phantom()
    L,W,H=D[kind]; h=L/2; k=L**.45; b=gleiter(kind,4+K[kind])
    if kind=='missile':
        for sg in (1,-1):
            for i in range(4): x=h*(.30-.27*i); y=sg*W*(.40+.05*i); body(b,x-h*.18,x+h*.18,W*.075,-H*.10,H*.55,y); b.ball((x+h*.10,y,H*.34),W*.045,TEAM,12,.8)
    if kind=='carrier':
        for sg in (1,-1):
            body(b,-h*.95,h*.70,W*.20,-H*.5,H*.60,sg*W*.58)
            for i in range(5): x=h*(.30-.24*i); b.ball((x,sg*W*.58,H*.40),W*.085*(1-.08*abs(i-1.5)),DARK,18,.7); b.torus((x,sg*W*.58,H*.52),W*.080*(1-.08*abs(i-1.5)),W*.014,LITE,'z',26,8); b.ball((x,sg*W*.58,H*.46),W*.045,GLOW,14,.7)
            b.engine(-h*.88,sg*W*.58,0,H*.34)
    if kind=='dreadnought':
        for sg in (1,-1):
            body(b,-h*.90,h*.44,W*.13,-H*.45,H*.62,sg*W*.70); body(b,-h*.70,h*.30,W*.05,0,H*.80,sg*W*.70,TEAM); b.engine(-h*.80,sg*W*.70,0,H*.30)
            b.plate([(h*.10,sg*W*.26),(-h*.12,sg*W*.66),(-h*.50,sg*W*.66),(-h*.40,sg*W*.26)],-H*.12,H*.26,.03,HULL,False)
            for x in (.05,-.25): b.ball((h*x,sg*W*.70,H*.58),H*.22,DARK,16,.8); b.cyl((h*x,sg*W*.70,H*.66),(h*x+H*.95,sg*W*.70,H*.70),H*.05,H*.03,LITE,8)
        b.ball((-h*.22,0,H*1.10),W*.075,GLOW,22,.6); b.torus((-h*.22,0,H*1.06),W*.10,W*.016,LITE,'z',36,8)
    return b
def phantom():
    b=B2(41); L,W,H=D['special']; W*=1.25; h=L/2
    b.plate([(h*1.0,0),(h*.55,W*.14),(h*.10,W*.36),(-h*.45,W*.62),(-h*.95,W*.70),(-h*.62,W*.44),(-h*.78,W*.26),(-h*.60,W*.12),(-h*.70,0)],-H*.35,H*.36,.06,HULL,True,.12); b.plate([(h*.80,0),(h*.40,W*.10),(-h*.10,W*.26),(-h*.50,W*.30),(-h*.42,W*.08),(-h*.52,0)],H*.2,H*.62,.06,HULL,True,.10)
    body(b,-h*.62,h*.70,W*.085,0,H*.98); b.plate([(h*.02,W*.36),(-h*.45,W*.585),(-h*.80,W*.655),(-h*.50,W*.50)],H*.1,H*.38,.015,TEAM,True,.12)
    for sg in (1,-1):
        b.pipe([(h*(.72-1.3*t),sg*W*(.05+.30*t**1.3),H*(.50-.06*t)) for t in [i/14 for i in range(15)]],.012,GLOW,6); b.engine(-h*.66,sg*W*.18,H*.02,H*.34); b.ball((h*.05,sg*W*.20,H*.58),H*.20,DARK,14,.8)
    b.ball((h*.26,0,H*.82),W*.05,WIN,16,.7); return b
def yard_v():
    b=B2(19)
    for lay,(n,r0,r1,w,z) in enumerate(((9,.55,2.1,.44,0),(9,.42,1.50,.35,.24),(6,.28,.95,.27,.46))):
        for i in range(n):
            q=i*math.tau/n+lay*.35
            if lay==0 and abs(((q+math.pi)%math.tau)-math.pi)<.30: continue
            c,s=math.cos(q),math.sin(q); prof=[(r0,.35),(r0+(r1-r0)*.35,1),(r0+(r1-r0)*.7,.75),(r1,.03)]; P=[(r,w*k) for r,k in prof]+[(r,-w*k) for r,k in prof[::-1]]; T=lambda p:(p[0]*c-p[1]*s,p[0]*s+p[1]*c)
            b.plate([T(p) for p in P],z-.12,z+.14,.06,HULL,False); I=[(r0+.12,w*.18),(r1-.25,.03),(r1-.25,-.03),(r0+.12,-w*.18)]; b.plate([T(p) for p in I],z+.08,z+.165,.004,TEAM if lay!=1 else GLOW,False)
            for j in range(4): u=r0+(r1-r0)*(.35+.13*j); b.box((*T((u,w*.62)),z+.10),(.05,.02,.05),WIN,q); b.box((*T((u,-w*.62)),z+.10),(.05,.02,.05),WIN,q)
    b.ball((0,0,.62),.36,DARK,32,.9); b.ball((0,0,.80),.25,GLOW,28,.8); b.torus((0,0,.70),.33,.05,LITE,'z',48,8); b.torus((0,0,-.02),1.05,.06,DARK,'z',72,8)
    for i in range(9): q=i*math.tau/9+.35; b.ball((1.62*math.cos(q),1.62*math.sin(q),.20),.10,LITE,14)
    return b
# ------------------------------------------------------------ Kleines und Anlagen
def drone(f):
    b=B2(3)
    if f=='v': body(b,-.12,.10,.05,-.03,.05); b.ball((-.02,0,.035),.032,TEAM,14,.7)
    else: b.box((-.03,0,-.03),(.13,.10,.07),HULL,0,.85); b.box((-.05,0,.035),(.06,.07,.02),TEAM if f=='u' else ACC)
    for sg in (1,-1): b.box((.075,sg*.045,-.01),(.12,.018,.022),ACC if f!='v' else LITE,sg*-.18); b.box((-.02,sg*.075,-.015),(.07,.045,.035),DARK,0,.8); b.engine(-.09,sg*.03,0,.020)
    b.box((.045,0,.02),(.02,.05,.018),WIN); return b
def tower(k):
    b=B2(51)
    if k=='base':   # Sechseckige Plattform mit Auslegern
        for i in range(6): q=i*math.tau/6; c,s=math.cos(q),math.sin(q); b.plate([(c*.35-s*.16,s*.35+c*.16),(c*.98-s*.12,s*.98+c*.12),(c*.98+s*.12,s*.98-c*.12),(c*.35+s*.16,s*.35-c*.16)],-.12,.10,.03,HULL,False); b.box((c*.86,s*.86,.09),(.10,.18,.03),TEAM,q); b.box((c*.99,s*.99,-.02),(.02,.08,.05),WIN,q); b.box((c*.60,s*.60,.09),(.16,.07,.04),DARK,q)
        b.torus((0,0,0),.70,.05,DARK,'z',60,8); b.plate([(math.cos(i*math.tau/12+.26)*.52,math.sin(i*math.tau/12+.26)*.52) for i in range(12)],-.2,.16,.05,HULL,False); b.torus((0,0,.15),.36,.03,LITE,'z',48,8); b.cyl((0,0,.14),(0,0,.17),.34,.33,DARK,40)
    elif k=='flak':
        b.cyl((0,0,0),(0,0,.12),.34,.30,DARK,24); b.box((-.06,0,.1),(.55,.50,.20),HULL,0,.82); b.box((-.14,0,.29),(.18,.24,.06),TEAM)
        for y in (-.17,-.06,.06,.17): b.cyl((.2,y,.20),(.82,y,.21),.030,.026,DARK,10); b.cyl((.72,y,.21),(.84,y,.21),.042,.042,LITE,10)
    elif k=='plasma':
        b.cyl((0,0,0),(0,0,.12),.36,.32,DARK,24); b.loft([(-.45,.16,.06,.26),(-.2,.27,.04,.34),(.18,.24,.05,.32),(.32,.14,.08,.27)],HULL); b.cyl((.25,0,.19),(.86,0,.19),.085,.065,HULL,18); b.cyl((.86,0,.19),(.87,0,.19),.045,.045,GLOW,14)
        for x in (.38,.52,.66): b.torus((x,0,.19),.095,.018,TEAM,'x',24,8)
        b.ball((-.12,0,.33),.10,GLOW,18,.6)
    elif k=='rocket':
        b.cyl((0,0,0),(0,0,.12),.34,.30,DARK,24)
        for sg in (1,-1):
            b.box((.02,sg*.23,.08),(.72,.30,.26),HULL,0,.94)
            for i in range(4):
                for j in range(2): b.cyl((-.22+i*.17,sg*.23+(j-.5)*.13,.33),(-.22+i*.17,sg*.23+(j-.5)*.13,.36),.050,.046,TEAM if (i+j)%2 else LITE,14)
        b.box((-.05,0,.08),(.34,.16,.30),DARK,0,.9); b.box((.10,0,.30),(.05,.10,.05),WIN)
    elif k=='shield':
        b.cyl((0,0,0),(0,0,.12),.42,.36,HULL,32); b.torus((0,0,.14),.36,.04,TEAM,'z',48,8)
        for i in range(3): q=i*math.tau/3+.5; c,s=math.cos(q),math.sin(q); b.cyl((c*.38,s*.38,.05),(c*.24,s*.24,.60),.06,.03,HULL,12); b.ball((c*.24,s*.24,.60),.05,LITE,12)
        b.ball((0,0,.38),.20,GLOW,28,.9); b.torus((0,0,.38),.24,.025,LITE,'z',40,8)
    elif k=='drill':
        b.box((-.35,0,-.05),(.42,.52,.30),HULL,0,.88); b.box((-.38,0,.24),(.20,.30,.05),TEAM); b.box((-.15,.18,.22),(.02,.08,.05),WIN); b.truss(-.15,.55,.0,.10,.10,.018,6,ACC); b.cyl((.50,0,.10),(.62,0,.10),.17,.17,DARK,20); b.cyl((.62,0,.10),(.98,0,.10),.16,.02,LITE,18)
        for i in range(5): b.torus((.64+i*.065,0,.10),.155-i*.03,.014,DARK,'x',20,6)
        for sg in (1,-1): b.cyl((-.3,sg*.32,.05),(.15,sg*.36,.0),.07,.06,DARK,12); b.box((.22,sg*.36,-.04),(.20,.12,.10),ACC,0,.8); b.cyl((-.55,sg*.18,.1),(-.56,sg*.18,.1),.05,.05,GLOW,10)
    return b
def sat():
    b=B2(61); b.cyl((-.16,0,0),(.16,0,0),.12,.12,HULL,16); b.cyl((.16,0,0),(.24,0,0),.12,.05,DARK,16); b.torus((0,0,0),.125,.02,TEAM,'x',24,8); b.ball((-.05,0,.12),.05,GLOW,12)
    for sg in (1,-1):
        b.cyl((0,sg*.1,0),(0,sg*.24,0),.02,.02,LITE,8)
        for i in range(3): b.box((0,sg*(.32+.17*i),-.008),(.34,.155,.016),TEAM); b.box((0,sg*(.32+.17*i),.008),(.012,.155,.004),LITE)
    return b
def builder():
    """Bauschiff: Fachwerk mit Containern, Kran und breitem Bug."""
    b=B2(67); b.box((-.05,0,-.05),(1.55,.16,.12),DARK)
    for sg in (1,-1): b.truss(-.78,.62,sg*.12,.06,.05,.016,12,LITE)
    b.loft([(.52,.20,-.10,.12),(.66,.30,-.13,.20),(.90,.27,-.11,.19),(1.02,.15,-.07,.11)],HULL); b.box((.80,0,.17),(.20,.30,.09),HULL,0,.80); b.box((.905,0,.205),(.012,.24,.04),WIN); b.box((.70,0,.21),(.10,.20,.03),TEAM)
    for i,x in enumerate((-.42,-.10,.22)):   # Container beiderseits
        for sg in (1,-1):
            m=TEAM if (i+(sg>0))%2 else ACC; b.box((x,sg*.275,-.08),(.29,.24,.20),m,0,.97); b.box((x,sg*.275,.125),(.25,.05,.012),LITE)
            for k in (-.11,0,.11): b.box((x+k,sg*.275,-.07),(.014,.25,.205),DARK)
    b.loft([(-1.02,.22,-.10,.12),(-.92,.32,-.14,.18),(-.66,.30,-.13,.17),(-.58,.18,-.08,.10)],HULL); b.box((-.80,0,.17),(.22,.34,.06),HULL,0,.85); b.box((-.80,0,.23),(.10,.20,.03),TEAM)
    for y in (-.20,0,.20): b.cyl((-.98,y,.02),(-1.10,y,.02),.085,.070,DARK,16); b.engine(-1.09,y,.02,.070)
    b.cyl((-.26,0,.05),(-.26,0,.24),.10,.09,ACC,20); b.torus((-.26,0,.24),.10,.018,DARK,'z',24,8)   # Drehkranz mit Kranarm
    b.pipe([(-.26,0,.28),(.10,.10,.40),(.42,.30,.36),(.60,.47,.22)],.034,ACC,8); b.pipe([(-.26,0,.28),(.06,-.12,.40),(.34,-.34,.36),(.50,-.50,.22)],.034,ACC,8)
    for x,y in ((.10,.10),(.06,-.12)): b.ball((x,y,.40),.052,DARK,14)
    for x,y in ((.42,.30),(.34,-.34)): b.ball((x,y,.36),.046,DARK,14)
    for x,y in ((.62,.49),(.52,-.52)): b.cyl((x,y,.23),(x,y,.10),.035,.055,LITE,12); b.ball((x,y,.09),.030,GLOW,10)
    for sg in (1,-1): b.ball((-.62,sg*.30,.12),.030,GLOW,10); b.ball((.52,sg*.20,.14),.026,GLOW,10)
    return b
def pylon():
    """Ionenpfeiler: achteckiger Fuß, vier Klauen halten einen leuchtenden Kern."""
    b=B2(71); b.cyl((0,0,-.10),(0,0,.04),.62,.54,HULL,8); b.torus((0,0,.05),.50,.045,DARK,'z',40,8); b.cyl((0,0,.04),(0,0,.16),.34,.30,DARK,24); b.torus((0,0,.17),.26,.05,GLOW,'z',36,8)
    for i in range(4):
        q=i*math.tau/4+math.tau/8; c,s=math.cos(q),math.sin(q)
        b.pipe([(c*.52,s*.52,.02),(c*.66,s*.66,.26),(c*.46,s*.46,.52),(c*.20,s*.20,.60)],.070,HULL,8); b.ball((c*.66,s*.66,.26),.095,TEAM,14); b.cyl((c*.20,s*.20,.60),(c*.12,s*.12,.56),.045,.02,LITE,8)
        b.box((c*.80,s*.80,-.04),(.22,.22,.08),TEAM if i%2 else ACC); b.cyl((c*.80,s*.80,0),(c*.80,s*.80,.05),.07,.05,GLOW,10)
    b.ball((0,0,.40),.19,GLOW,20); b.cyl((0,0,.16),(0,0,.30),.12,.06,LITE,12)
    return b
def dyson():
    """Segment der Dyson-Sphäre: gewölbter Träger mit Waben aus Sammlern, die Innenseite zeigt nach +X zur Sonne."""
    b=B2(72); R=3.1; n=9
    def at(q,r): return (math.cos(q)*r-R+.35,math.sin(q)*r)
    span=.62; qs=[(-span+2*span*i/n) for i in range(n+1)]
    for r,h,m in ((R-.42,.05,LITE),(R+.02,.09,HULL),(R+.44,.05,LITE)):
        for a0,a1 in zip(qs,qs[1:]): p,q=at(a0,r),at(a1,r); b.pipe([(p[0],p[1],0),(q[0],q[1],0)],h,m,8)
    for i,(a0,a1) in enumerate(zip(qs,qs[1:])):
        for j,(r0,r1) in enumerate(((R-.38,R-.05),(R+.10,R+.40))):
            am=(a0+a1)/2; rm=(r0+r1)/2; x,y=at(am,rm); w=(r1-r0); l=(a1-a0)*rm
            for k in (-.25,.25):
                xx,yy=at(am+k*(a1-a0),rm); b.cyl((xx,yy,-.03),(xx,yy,.05),min(w,l*.5)*.50,min(w,l*.5)*.46,TEAM if (i+j)%3 else ACC,6); b.cyl((xx,yy,.05),(xx,yy,.065),min(w,l*.5)*.30,min(w,l*.5)*.26,GLOW if (i+j)%2 else LITE,6)
        p,q=at(a0,R-.46),at(a0,R+.48); b.pipe([(p[0],p[1],.03),(q[0],q[1],.03)],.032,DARK,6)
    p,q=at(qs[-1],R-.46),at(qs[-1],R+.48); b.pipe([(p[0],p[1],.03),(q[0],q[1],.03)],.032,DARK,6)
    x,y=at(0,R+.02); b.cyl((x,y,-.05),(x,y,.24),.26,.20,HULL,16); b.torus((x,y,.25),.16,.03,GLOW,'z',26,8); b.cyl((x,y,.24),(x,y,.38),.05,.03,LITE,8)
    for sg in (1,-1):
        x,y=at(sg*span,R); b.box((x,y,.02),(.30,.24,.20),HULL,0,.85); b.ball((x,y,.14),.06,GLOW,12)
    return b
def outpost():
    """Vorposten: drei Andockarme um eine Kuppel mit Funkschüssel."""
    b=B2(73); b.cyl((0,0,-.12),(0,0,.10),.46,.42,HULL,12); b.torus((0,0,.10),.40,.05,DARK,'z',40,8); b.ball((0,0,.10),.27,TEAM,24); b.torus((0,0,.13),.29,.022,GLOW,'z',36,8)
    for i in range(3):
        q=i*math.tau/3; c,s=math.cos(q),math.sin(q); X=lambda r,o,z:(c*r-s*o,s*r+c*o,z)
        for o in (-.09,.09): b.pipe([X(.38,o,.0),X(.98,o,.0)],.045,LITE,8)
        for r in (.55,.72,.88): b.pipe([X(r,-.09,.0),X(r,.09,.0)],.028,DARK,6)
        b.cyl(X(1.02,0,-.12),X(1.02,0,.12),.22,.18,HULL,8); b.cyl(X(1.02,0,.12),X(1.02,0,.20),.12,.10,ACC,14); b.cyl(X(1.02,0,.19),X(1.30,0,.19),.032,.026,DARK,8); b.ball(X(1.02,.17,.10),.032,GLOW,10)
        q+=math.tau/6; c,s=math.cos(q),math.sin(q); b.box((c*.62,s*.62,.0),(.24,.24,.12),TEAM if i%2 else ACC,0,.85); b.pipe([(c*.40,s*.40,0),(c*.60,s*.60,0)],.05,DARK,8); b.ball((c*.62,s*.62,.08),.04,GLOW,10)
    b.cyl((.05,.05,.34),(.05,.05,.46),.03,.02,LITE,8); b.cyl((.05,.05,.44),(.09,.07,.52),.05,.17,LITE,20)
    return b
def freighter():
    """Frachter: lange Reihe Container unter einem Rückgrat, hohe Brücke am Heck."""
    b=B2(74); b.box((0,0,.10),(1.9,.10,.10),DARK); R=random.Random(9)
    for i in range(6):
        x=-.52+i*.255
        for sg in (1,-1):
            for j in (0,1):
                m=[TEAM,ACC,HULL,LITE][R.randrange(4)]; y=sg*(.155+j*.17); b.box((x,y,-.02+(.07 if (i+j)%3==0 else 0)),(.235,.155,.20),m,0,.97)
                for k in (-.07,0,.07): b.box((x+k,y,-.02+(.07 if (i+j)%3==0 else 0)),(.010,.160,.205),DARK)
        b.box((x+.127,0,.12),(.022,.72,.05),LITE)
    b.loft([(-1.06,.20,-.14,.16),(-.94,.34,-.18,.24),(-.74,.32,-.17,.22),(-.66,.22,-.12,.14)],HULL); b.box((-.84,0,.28),(.16,.44,.09),HULL,0,.80); b.box((-.755,0,.29),(.012,.34,.035),WIN); b.box((-.88,0,.34),(.07,.16,.03),TEAM)
    b.loft([(1.02,.20,-.10,.10),(1.14,.26,-.12,.14),(1.30,.16,-.08,.10),(1.38,.07,-.04,.05)],HULL); b.box((1.15,0,.15),(.10,.16,.03),TEAM)
    for y in (-.20,0,.20): b.cyl((-1.02,y,.02),(-1.15,y,.02),.090,.075,DARK,16); b.engine(-1.14,y,.02,.075)
    for sg in (1,-1): b.ball((1.10,sg*.21,.06),.028,GLOW,10); b.ball((-.72,sg*.30,.16),.028,GLOW,10)
    return b
def mine():
    b=B2(63); b.ball((0,0,0),.30,DARK,20); b.torus((0,0,0),.30,.03,TEAM,'z',30,8); b.ball((0,0,.24),.09,GLOW,12)
    for i in range(8): q=i*math.tau/8; b.cyl((math.cos(q)*.28,math.sin(q)*.28,0),(math.cos(q)*.48,math.sin(q)*.48,0),.05,.02,LITE,8)
    return b
def make(name):
    f,k=name.split('_',1)
    if f=='r': return stone(int(k))
    if f=='s': import swarm; return swarm.make(k)
    if f in 'udv':
        if flotte.has(name): b,px=flotte.make(name)
        elif k in special.SIZE: b=special.build(f,k); px=special.SIZE[k]
        else: b={'u':union,'d':dominat,'v':vael}[f](k); px=SIZE[k]
    else:
        b={'builder':builder,'pylon':pylon,'dyson':dyson,'outpost':outpost,'freighter':freighter}[k]() if k in ('builder','pylon','dyson','outpost','freighter') else sat() if k=='sat' else mine() if k=='mine' else tower(k); px={'sat':150,'builder':300,'pylon':170,'dyson':230,'outpost':250,'freighter':330,'mine':84,'rocketshot':72,'base':230}.get(k,180)
    b.bm.verts.ensure_lookup_table(); xs=[v.co.x for v in b.bm.verts]; ys=[v.co.y for v in b.bm.verts]; L=max(xs)-min(xs); c=(max(xs)+min(xs))/2
    if (f in 'udv' and k!='station') or k in ('builder','freighter'):
        for v in b.bm.verts: v.co.x-=c
        b.engines=[(x-c,y,z,r) for x,y,z,r in b.engines]; b.turrets=[(t[0]-c,)+tuple(t[1:]) for t in b.turrets]
    eng=[list(e) for e in b.engines]; muz=[[m[0]-(c if f in 'udv' and k!='station' else 0),m[1],m[2],m[3] if len(m)>3 else .02*L] for m in b.muzzles]; o,_,_=b.obj(name,mats(f if f in 'udv' else 'n'),bevel=.004*L**.6)
    return o,(px-8)/L,{'eng':eng,'muz':muz,'tur':[list(t) for t in b.turrets]}
def stone(i):
    """0 bis 2 mit Erz, 3 bis 5 blanker Fels."""
    import bmesh; from mathutils import noise as mn
    R=random.Random(70+i); off=Vector((i*7.3,i*3.1,2)); bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=7,radius=1); s=Vector((1,R.uniform(.68,.9),R.uniform(.55,.7))); cr=[(Vector((R.gauss(0,1),R.gauss(0,1),abs(R.gauss(0,1))+.2)).normalized(),R.uniform(.12,.34)) for _ in range(16)]
    for v in bm.verts:
        d=v.co.normalized(); h=1+.26*mn.noise(d*1.4+off)+.13*mn.noise(d*3.2+off)+.05*mn.noise(d*8+off)+.022*mn.noise(d*20+off)
        for c,r in cr:
            q=(d-c).length/r
            if q<1.25: h-=.10*r/.3*(1-q*q)*(1 if q<1 else .0)-.02*max(0,1-abs(q-1.08)*7)
        v.co=Vector((d.x*s.x,d.y*s.y,d.z*s.z))*h
    me=bpy.data.meshes.new('r'); bm.to_mesh(me); bm.free(); m=a('fels',(.17,.135,.11),0,.9,.02,.4,.0,.35,0,.8,.0); m.pass_index=1; me.materials.append(m)
    for p in me.polygons: p.use_smooth=True
    o=bpy.data.objects.new('r',me); bpy.context.scene.collection.objects.link(o)
    if i<3:   # Erzkristalle
        b=B2(80+i)
        from mathutils.bvhtree import BVHTree
        t=BVHTree.FromPolygons([v.co for v in me.vertices],[p.vertices for p in me.polygons]); rr=R
        for _ in range(5):
            x,y=rr.uniform(-.55,.55),rr.uniform(-.4,.4)
            for _ in range(7):
                p=Vector((x+rr.gauss(0,.10),y+rr.gauss(0,.10),5)); l,n,_,_=t.ray_cast(p,Vector((0,0,-1)))
                if l is None: continue
                d=(n+Vector((rr.gauss(0,.45),rr.gauss(0,.45),.3))).normalized(); q=rr.uniform(.07,.20); w=q*.30; b.cyl(l-d*.05,l+d*q*.7,w,w*.9,ACC,6); b.cyl(l+d*q*.7,l+d*q*1.1,w*.9,w*.1,GLOW,6)
        e=emit('g',(1,1,1),1); e.pass_index=4; ac=a('a',(.75,.30,.04),0,.4,.05,6,.2,.2); ac.pass_index=7; M=[ac]*3+[e]+[ac]*3; oo,_,_=b.obj('erz',M)
        for x in bpy.context.selected_objects: x.select_set(False)
        o.select_set(True); oo.select_set(True); bpy.context.view_layer.objects.active=o; bpy.ops.object.join()
    return o,(240 if i<3 else 180)/2.4,{}
def turm(n):
    """Drehbarer Geschützturm, Drehpunkt im Ursprung, Größe 1. n Rohre, 0: Kugel mit schlankem Rohr (Vael)."""
    b=B2(70+n); b.apart=False
    if n==0:
        b.ball((0,0,.06),.52,HULL,28,.62); b.torus((0,0,.10),.46,.05,TEAM,'z',36,8); b.ball((.16,0,.30),.15,GLOW,16,.6)
        b.cyl((.30,0,.18),(1.35,0,.22),.135,.095,LITE,14); b.cyl((1.25,0,.215),(2.45,0,.25),.085,.055,DARK,12); b.torus((1.30,0,.22),.12,.035,HULL,'x',20,8); b.cyl((2.40,0,.25),(2.55,0,.25),.085,.070,LITE,12)
        for sg in (1,-1): b.plate([(-.52,sg*.10),(-.86,sg*.30),(-.62,sg*.44),(-.20,sg*.40)],-.05,.22,.03,HULL,False)
        return b
    b.cyl((0,0,-.02),(0,0,.12),.47,.44,DARK,24); w=.30+.05*n
    b.plate([(.40,0),(.40,w*.55),(.16,w),(-.36,w),(-.52,w*.62),(-.52,0)],.06,.36,.055,HULL); b.plate([(.14,0),(.10,w*.52),(-.34,w*.58),(-.40,0)],.30,.44,.03,HULL)
    b.box((-.24,0,.44),(.16,w*.80,.04),TEAM); b.box((.06,-w*.42,.40),(.14,.09,.09),DARK); b.cyl((-.10,w*.44,.36),(-.10,w*.44,.50),.05,.04,LITE,10)
    for i in range(n):
        o=(i-(n-1)/2)*.21; b.box((.40,o,.21),(.20,.13,.15),DARK,0,.9); b.cyl((.36,o,.22),(1.02,o,.25),.062,.050,LITE,12); b.cyl((.62,o,.23),(.74,o,.236),.074,.074,DARK,12); b.cyl((.98,o,.247),(1.12,o,.252),.072,.068,HULL,12)
    return b
_t=tower
def tower(k):
    if k[:4]=='turm': return turm(int(k[4:]))
    if k!='rocketshot': return _t(k)
    b=B2(9); b.cyl((-.40,0,0),(.28,0,0),.075,.075,HULL,14); b.cyl((.28,0,0),(.45,0,0),.075,.01,TEAM,14); b.cyl((-.05,0,0),(.05,0,0),.082,.082,TEAM,14)
    for q in range(4): c,s=math.cos(q*math.pi/2+.785),math.sin(q*math.pi/2+.785); b.box((-.33,c*.11,s*.11-.01),(.14,.10,.02),DARK,0,.8)
    b.cyl((-.41,0,0),(-.42,0,0),.05,.05,GLOW,10); return b
