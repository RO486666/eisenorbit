# Flotte ab 1.0.0.20: jede Klasse mit eigenem Umriss, damit man sie auf den ersten Blick erkennt. Bug zeigt nach +X.
# Zerstörer und Dreadnought von Dominat und Vael behalten ihre Form aus fleets.py, sie prägen das Gesicht der Fraktion.
import math
from kit import *
import kit, fleets
from special import barrel, coil, body
C,S,PI,TAU=math.cos,math.sin,math.pi,math.tau
#            Länge, Breite, Höhe, Bildpunkte in Längsrichtung
MASS={'u_corvette':(.80,.50,.10,172),'u_frigate':(1.22,.52,.13,226),'u_cruiser':(2.25,1.00,.21,344),'u_battleship':(3.3,1.24,.30,510),'u_carrier':(3.0,1.36,.24,470),
      'u_dreadnought':(4.6,2.0,.36,704),'u_ion':(2.9,1.36,.26,420),'u_siege':(3.6,1.36,.30,540),'u_titan':(7.4,5.0,.72,980),
      'd_corvette':(.78,.62,.09,172),'d_frigate':(1.15,.64,.13,220),'d_cruiser':(2.2,1.14,.20,340),'d_battleship':(3.2,1.60,.30,500),'d_carrier':(2.9,1.50,.24,460),
      'd_ion':(2.8,1.50,.27,410),'d_siege':(3.5,1.40,.32,530),'d_titan':(6.8,5.2,.72,940),
      'v_corvette':(.80,.62,.08,172),'v_frigate':(1.25,.84,.11,232),'v_cruiser':(2.2,1.50,.19,344),'v_battleship':(3.2,1.44,.30,500),'v_carrier':(2.9,1.44,.24,460),
      'v_ion':(2.9,1.36,.28,420),'v_siege':(3.6,1.30,.30,540),'v_titan':(7.2,5.4,.62,980)}

def prof(p):
    """Kurve durch Stützpunkte (x, y), geradlinig verbunden."""
    def f(x):
        if x<=p[0][0]: return p[0][1]
        for (a,u),(b,v) in zip(p,p[1:]):
            if x<=b: return u+(v-u)*(x-a)/(b-a)
        return p[-1][1]
    return f
def kiel(b,m,fo,x0,x1,z0=-.6,z1=.22,k=.93,n=12,dens=1.0,y=0):
    """Dunkler Unterbau unter dem Panzer, in den Lücken sieht man Technik."""
    L,W,H,_=m; h=L/2; xs=[x0+(x1-x0)*i/n for i in range(n+1)]; b.loft([(h*x,max(.004,W*fo(x)*k),H*z0,H*z1,y) for x in xs],DARK,0,False,.25)
    if dens: b.greeble(int(260*L*dens*W),h*x0,h*x1,0,W*max(fo(x) for x in xs)*.95+abs(y),.032*L**.45,.6,((DARK,4),(HULL,2),(LITE,1)),.8,DARK)
def mail(b,m,fi,fo,cuts,z=.5,low=-.3,team=(),bands=((0,1),),lay=True,sk=.04,gap=.008,tilt=.10,mat=HULL,cut=.028,y=0,mirror=True):
    """Panzerplatten zwischen zwei Kurven: cuts teilt der Länge nach, bands quer."""
    L,W,H,_=m; h=L/2; k=L**.45; Z=z if callable(z) else (lambda x:z); g=gap*2.2/L
    for i,(p,q) in enumerate(zip(cuts,cuts[1:])):
        p+=g;q-=g; mid=(p+q)/2
        for j,(u,v) in enumerate(bands):
            Y=lambda x,t:W*(fi(x)+(fo(x)-fi(x))*t)+y; e=.006*k; X=lambda x,t:h*max(cuts[0],x-sk*t)
            o=[(X(p,u),Y(p,u)+e*(j>0)),(X(q,u),Y(q,u)+e*(j>0)),(X(q,v),Y(q,v)),(X(p,v),Y(p,v))]; top=H*(Z(mid)-.10*j)
            if min(abs(o[3][1]-o[0][1]),abs(o[2][1]-o[1][1]))<.012*k and max(abs(o[3][1]-o[0][1]),abs(o[2][1]-o[1][1]))<.03*k: continue
            c=min(cut*k,abs(o[3][1]-o[0][1])*.3+.004,abs(o[2][1]-o[1][1])*.3+.004); b.plate(o,H*low,top,c,mat,mirror,tilt)
            cx=sum(a for a,_ in o)/4; cy=sum(a for _,a in o)/4; S_=lambda f,dx=0:[(cx+(a-cx)*f+dx,cy+(d-cy)*f) for a,d in o]
            if lay and (i+j)%2==0: b.plate(S_(.66),top-H*.1,top+H*.12,c*.7,mat,mirror,tilt)
            if (i,j) in team: b.plate(S_(.50),top-H*.1,top+H*(.17 if lay and (i+j)%2==0 else .05),c*.4,TEAM,mirror,tilt)
def sichel(b,f,w,z,n,team=(),low=-.3,cut=.024,mat=HULL,ty=.35,gap=.006,k=1,tilt=.2):
    """Klinge aus Einzelplatten entlang einer Kurve f(t) -> (x, y), w(t) halbe Breite, z(t) Oberkante."""
    def frame(t):
        e=.01; a,c=f(max(0,t-e)),f(min(1,t+e)); d=Vector((c[0]-a[0],c[1]-a[1])).normalized(); return Vector(f(t)),Vector((-d.y,d.x))
    for i in range(n):
        t0,t1=i/n+gap,(i+1)/n-gap; (p,u),(q,v)=frame(t0),frame(t1); a,c=w(t0),w(t1); o=[p+u*a,q+v*c,q-v*c,p-u*a]
        if min(x.y for x in o)<.002: o=[Vector((x.x,max(.002,x.y))) for x in o]
        b.plate([tuple(x) for x in o],low,z(t0),min(cut*k,max(a,c)*.4),mat,True,tilt)
        if i in team: r=[p+u*a*.55+(q-p)*.12,q+v*c*.55-(q-p)*.12,q-v*c*.1-(q-p)*.12,p-u*a*.1+(q-p)*.12]; b.plate([tuple(x) for x in r],0,z(t0)+.014*k,.008*k,TEAM,True,tilt)
def rseg(b,c,r0,r1,q0,q1,z0,z1,cut,mat=HULL,n=3,sy=1.0,gap=0):
    """Ausschnitt eines Rings als Platte."""
    q0+=gap;q1-=gap; P=lambda q,r:(c[0]+C(q)*r,c[1]+S(q)*r*sy); a=[q0+(q1-q0)*i/n for i in range(n+1)]
    b.plate([P(q,r1) for q in a]+[P(q,r0) for q in a[::-1]],z0,z1,cut,mat,False)
def octo(b,x,y,R,z0,z1,cut,mat=HULL,n=8,a=None):
    a=PI/n if a is None else a; b.plate([(x+C(a+i*TAU/n)*R,y+S(a+i*TAU/n)*R) for i in range(n)],z0,z1,cut,mat,False)
def tower(b,x,y,z,s,H,w=1.0):
    """Kommandoturm aus drei Stufen mit Fenstern und Masten."""
    b.box((x,y,z),(s*2.0,s*1.5*w,H*.40),HULL,0,.88); b.box((x-s*.15,y,z+H*.36),(s*1.4,s*1.9*w,H*.18),DARK,0,.94); b.box((x-s*.1,y,z+H*.52),(s*1.2,s*1.2*w,H*.30),HULL,0,.80)
    b.box((x+s*.60,y,z+H*.42),(s*.10,s*1.6*w,H*.07),WIN); b.box((x+s*.44,y,z+H*.64),(s*.08,s*.85*w,H*.06),WIN)
    for dy,q in ((.5,.8),(-.42,.6),(.1,1.2)): b.mast(x-s*.5,y+s*dy*w,z+H*.75,H*q*1.1,.0035*max(1,s*8))
def jets(b,x,ys,z,r):
    for y in ys: b.engine(x,y,z,r)
def pair(f):
    for sg in (1,-1): f(sg)
# ------------------------------------------------------------ Union: kantige Panzerung, klare Zwecke
def u_corvette(m):
    """Kanonenboot: kurzer Rumpf zwischen zwei großen Triebwerksgondeln."""
    b=B2(101); L,W,H,_=m; h=L/2
    b.loft([(-h*.80,W*.10,-H*.5,H*.35),(-h*.5,W*.17,-H*.6,H*.5),(h*.1,W*.16,-H*.6,H*.5),(h*.70,W*.09,-H*.4,H*.25),(h*1.0,W*.04,-H*.15,H*.06)],HULL); b.plate([(h*.55,0),(h*.40,W*.10),(-h*.30,W*.12),(-h*.55,W*.07),(-h*.55,0)],H*.3,H*.80,.018)
    b.plate([(h*.18,W*.10),(-h*.10,W*.36),(-h*.55,W*.36),(-h*.45,W*.10)],-H*.2,H*.22,.014)
    for sg in (1,-1):
        b.loft([(-h*.92,W*.09,-H*.6,H*.5,sg*W*.40),(-h*.80,W*.12,-H*.7,H*.62,sg*W*.40),(-h*.05,W*.10,-H*.6,H*.5,sg*W*.40),(h*.30,W*.045,-H*.3,H*.15,sg*W*.39)],HULL,0,False,.4); b.box((-h*.40,sg*W*.40,H*.55),(h*.34,W*.10,H*.10),TEAM); b.engine(-h*.90,sg*W*.40,0,H*.58)
        b.cyl((h*.10,sg*W*.21,H*.05),(h*.80,sg*W*.21,H*.05),.012,.010,DARK,8); b.cyl((h*.74,sg*W*.21,H*.05),(h*.84,sg*W*.21,H*.05),.016,.016,LITE,8); b.muzzles.append((h*.85,sg*W*.21,0))
    b.box((h*.28,0,H*.72),(h*.10,W*.10,H*.18),WIN,0,.6); b.turret(-h*.22,0,H*.78,H*.8,1,2); b.engine(-h*.78,0,0,H*.45); b.greeble(70,-h*.8,h*.4,0,W*.45,.022,.4,((DARK,2),(LITE,1),(HULL,2))); return b
def u_frigate(m):
    """Hammerkopf: breiter Bug mit Sensoren und Geschützen, dünnes Rückgrat, Maschinenhaus."""
    b=B2(102); L,W,H,_=m; h=L/2; k=L**.45
    heck=prof([(-1,.24),(-.90,.40),(-.55,.38),(-.40,.16)]); kopf=prof([(.30,.18),(.42,.46),(.78,.50),(1,.26)]); steg=lambda x:.13
    kiel(b,m,steg,-.6,.5,-.5,.30,1,8,1.4); kiel(b,m,heck,-.97,-.42); kiel(b,m,kopf,.33,.98)
    mail(b,m,lambda x:.03,heck,[-.97,-.70,-.42],.62,-.5,((0,0),)); mail(b,m,lambda x:.05,kopf,[.32,.62,1.0],.55,-.5,((0,0),),sk=.0); mail(b,m,lambda x:.05,steg,[-.36,-.14,.08,.28],.50,-.2,(),lay=False)
    tower(b,-h*.60,0,H*.62,h*.10,H*1.0); b.box((h*.99,0,-H*.2),(h*.03,W*.40,H*.35),DARK); b.box((h*1.005,0,-H*.05),(h*.01,W*.34,H*.10),GLOW)
    for sg in (1,-1): b.turret(h*.52,sg*W*.30,H*.60,H*.72,1,2); b.cyl((h*.70,sg*W*.42,0),(h*1.12,sg*W*.42,0),H*.10,H*.08,DARK,10); b.box((-h*.02,sg*W*.20,-H*.1),(h*.26,W*.10,H*.36),LITE,0,.9)
    b.turret(-h*.04,0,H*.48,H*.72,1,2); jets(b,-h*.95,(-W*.24,0,W*.24),-H*.05,H*.46); b.windows(-h*.9,-h*.45,H*.2,14,.008,.7,2); b.windows(h*.36,h*.9,H*.1,16,.008,.7,2); return b
def u_cruiser(m):
    """Raute mit Breitseite: die Geschütze sitzen in Erkern an den breitesten Stellen."""
    b=B2(103); L,W,H,_=m; h=L/2; k=L**.45; fo=prof([(-1,.20),(-.80,.30),(-.15,.46),(.12,.46),(.55,.24),(1,.05)])
    kiel(b,m,fo,-.98,.96); mail(b,m,lambda x:.09 if x<.5 else .02,fo,[-.97,-.62,-.28,.08,.44,1.0],lambda x:.60-.22*max(0,x),-.35,((0,0),(2,1),(3,0)),((0,.52),(.52,1)))
    b.plate([(-h*.92,0),(h*.40,0),(h*.28,W*.08),(-h*.30,W*.10),(-h*.86,W*.09)],H*.2,H*.86,.028*k); tower(b,-h*.48,0,H*.84,h*.075,H*.9)
    for x in (.24,.04): b.turret(h*x,0,H*.84,H*.86,1,3)
    for sg in (1,-1):
        for x in (-.40,-.14,.12):
            y=sg*W*(fo(x)+.015); b.cyl((h*x,y,-H*.35),(h*x,y,H*.44),W*.075,W*.065,HULL,10); b.torus((h*x,y,H*.42),W*.055,W*.008,TEAM,'z',22,6); b.turret(h*x,y,H*.45,H*.66,1,2)
        b.loft([(-h*1.0,W*.05,-H*.4,H*.30,sg*W*.36),(-h*.86,W*.075,-H*.5,H*.42,sg*W*.37),(-h*.52,W*.055,-H*.4,H*.30,sg*W*.39),(-h*.40,W*.02,-H*.1,H*.05,sg*W*.39)],HULL,0,False,.35); b.engine(-h*.98,sg*W*.36,-H*.03,H*.36)
    jets(b,-h*.95,(-W*.12,W*.12),-H*.08,H*.44); b.windows(-h*.8,h*.2,H*.66,44,.009,.7,2); b.windows(-h*.85,h*.7,-H*.02,50,.009,.55,2); return b
def u_battleship(m):
    """Schwimmende Festung: stumpfer Rammbug, Panzergürtel, vier Drillingstürme in der Mitte."""
    b=B2(104); L,W,H,_=m; h=L/2; k=L**.45; fo=prof([(-1,.30),(-.92,.40),(-.55,.44),(.40,.42),(.72,.33),(.92,.22),(1,.15)])
    kiel(b,m,fo,-.98,.98); mail(b,m,lambda x:.13 if x<.80 else .01,fo,[-.98,-.66,-.36,-.06,.24,.54,.80,1.02],lambda x:.56-.10*max(0,x),-.40,((1,1),(5,0),(3,1)),((0,.5),(.5,1)),sk=.0)
    for sg in (1,-1):   # Panzergürtel
        for x0,x1 in ((-.84,-.46),(-.42,-.04),(.0,.38)): b.loft([(h*x0,W*.035,-H*.5,H*.20,sg*W*.475),(h*(x0+.03),W*.055,-H*.6,H*.34,sg*W*.475),(h*(x1-.03),W*.055,-H*.6,H*.34,sg*W*.47),(h*x1,W*.035,-H*.5,H*.20,sg*W*.47)],HULL,0,False,.3); b.box((h*(x0+x1)/2,sg*W*.475,H*.33),(h*.16,W*.060,H*.03),TEAM)
        for x in (-.70,-.30,.06,.30): b.turret(h*x,sg*W*.355,H*.58,H*.42,1,2)
        for x in (-.52,-.12): b.cyl((h*x,sg*W*.24,H*.4),(h*x,sg*W*.24,H*.80),W*.040,W*.034,DARK,12); b.ball((h*x,sg*W*.24,H*.80),W*.030,GLOW,12,.6)
    b.plate([(-h*.90,0),(h*.74,0),(h*.62,W*.09),(-h*.80,W*.12),(-h*.90,W*.08)],H*.2,H*.60,.03*k)
    for x,z in ((.56,.60),(.30,.82)): b.cyl((h*x,0,H*.5),(h*x,0,H*z),W*.105,W*.098,HULL,18); b.turret(h*x,0,H*z,H*1.0,1,3)
    for x,z in ((-.80,.62),(-.56,.84)): b.cyl((h*x,0,H*.5),(h*x,0,H*z),W*.100,W*.092,HULL,18); b.turret(h*x,0,H*z,H*.9,-1,3)
    b.plate([(h*.14,0),(h*.04,W*.12),(-h*.30,W*.13),(-h*.38,W*.07),(-h*.38,0)],H*.5,H*1.04,.04*k); tower(b,-h*.06,0,H*1.0,h*.070,H*.9); b.cyl((-h*.27,0,H*1.0),(-h*.27,0,H*1.36),W*.055,W*.045,HULL,16); b.torus((-h*.27,0,H*1.34),W*.045,W*.010,LITE,'z',24,6)
    b.plate([(h*1.06,0),(h*1.00,W*.10),(h*.88,W*.15),(h*.86,0)],-H*.5,H*.44,.03*k); jets(b,-h*.96,(-W*.28,-W*.095,W*.095,W*.28),-H*.08,H*.42)
    b.windows(-h*.36,h*.10,H*.80,30,.010,.75,2); b.windows(-h*.85,h*.8,H*.05,80,.010,.6,2); b.text('016',h*.02,W*.30,H*.66,H*.42,LITE); return b
def u_carrier(m):
    """Flugzeugträger: zwei Bahnen auf einem breiten Deck, die Brücke steht an der Seite."""
    from models import deck
    b=B2(105); L,W,H,_=m; h=L/2; k=L**.45; fo=prof([(-1,.36),(-.90,.46),(.50,.46),(.82,.36),(1,.30)])
    kiel(b,m,fo,-.98,.98,-.7,.20); mail(b,m,lambda x:fo(x)*.72,fo,[-.98,-.74,-.50,-.26,-.02,.22,.46,.74,1.0],.34,-.55,((1,0),(5,0)),sk=.0,lay=False)
    b.box((0,0,H*.15),(L*.97,W*.62,H*.24),HULL)
    deck(b,-h*.96,h*1.02,-W*.02,W*.34,H*.56,H*.30,1,13); deck(b,-h*.72,h*.40,-W*.335,W*.22,H*.50,H*.30,1,8)
    for x in (-.66,-.30,.06): b.box((h*x,W*.225,H*.40),(h*.16,W*.12,H*.12),DARK); b.box((h*x,W*.225,H*.50),(h*.13,W*.10,H*.03),LITE)   # Aufzüge
    b.plate([(h*.30,W*.30),(h*.22,W*.46),(-h*.38,W*.46),(-h*.44,W*.30)],H*.2,H*.80,.03*k,HULL,False); tower(b,-h*.02,W*.38,H*.78,h*.075,H*1.0,.75); b.cyl((-h*.22,W*.38,H*.78),(-h*.22,W*.38,H*1.2),W*.045,W*.036,HULL,16); b.torus((-h*.22,W*.38,H*1.2),W*.055,W*.010,LITE,'z',28,6); b.turret(h*.17,W*.38,H*.80,H*.5,1,2); b.turret(-h*.34,W*.38,H*.80,H*.5,-1,2)
    R=random.Random(4)   # Jäger auf Deck
    for x,y in [(-.55+.14*i,.105) for i in range(6)]+[(-.60+.17*i,-.42) for i in range(5)]: q=.5 if y>0 else -.4; X=lambda a,c:(h*x+a*C(q)-c*S(q),W*y+a*S(q)+c*C(q)); b.plate([X(.055,0),X(-.03,.045),X(-.035,-.045)],H*.55,H*.70,.004,TEAM,False)
    for sg in (1,-1):
        for x in (.60,-.82): b.turret(h*x,sg*W*.41,H*.36,H*.5,1,2)
    b.rim([(-h*.95,W*.462),(h*.48,W*.462)],H*.05,.05,.014,.7); jets(b,-h*.96,(-W*.30,-W*.10,W*.10,W*.30),-H*.15,H*.42); return b
def u_dreadnought(m):
    """Dreizack: drei Speere wachsen aus einem breiten Heck, jeder mit eigener Spinalkanone."""
    b=B2(106); L,W,H,_=m; h=L/2; k=L**.45; heck=prof([(-1,.26),(-.92,.44),(-.35,.46),(-.12,.40)])
    kiel(b,m,heck,-.98,-.10,-.7,.3,1,10); mail(b,m,lambda x:.10,heck,[-.98,-.70,-.40,-.10],.66,-.45,((0,1),(2,0)),((0,.5),(.5,1)))
    arm=prof([(-.40,.10),(-.05,.115),(.50,.075),(1.0,.022)])
    kiel(b,m,arm,-.2,.96,-.6,.3,1,10); mail(b,m,lambda x:.026,arm,[-.10,.18,.46,1.02],lambda x:.62-.22*x,-.4,((1,0),),sk=.03)
    for sg in (1,-1):
        y=sg*W*.375; xs=[-.30,-.05,.25,.55,.78]; w=[.085,.095,.080,.045,.012]
        b.loft([(h*x,W*q*.9,-H*.55*(1-.5*i/4),H*.24*(1-.4*i/4),y) for i,(x,q) in enumerate(zip(xs,w))],DARK,0,False,.25)
        for (p,a),(q,c) in zip(list(zip(xs,w))[0:],list(zip(xs,w))[1:]):
            for s2 in (1,-1): b.plate([(h*(p+.008),y+s2*W*.022),(h*(q-.008),y+s2*W*min(.022,c*.5)),(h*(q-.03),y+s2*W*c),(h*(p-.01),y+s2*W*a)],-H*.4,H*(.62-.30*max(0,p)),.022*k,HULL,False,0)
        b.box((h*.10,y,H*.60),(h*.12,W*.13,H*.035),TEAM); barrel(b,h*.20,h*.86,y,H*.20,W*.016,4)
        for x in (-.18,.02): b.turret(h*x,y,H*.64,H*.66,1,3)
        for x in (-.02,.24): b.box((h*x,sg*W*.235,-H*.3),(h*.05,W*.22,H*.46),DARK); b.truss(h*(x-.02),h*(x+.02),sg*W*.24,H*.24,W*.05,.010,3)
        for x in (-.82,-.52,-.24): b.turret(h*x,sg*W*.32,H*.70,H*.62,1,3)
        b.engine(-h*.90,sg*W*.36,-H*.05,H*.50)
    b.plate([(-h*.93,0),(-h*.12,0),(-h*.20,W*.075),(-h*.80,W*.10),(-h*.93,W*.06)],H*.3,H*.98,.03*k); tower(b,-h*.46,0,H*.96,h*.075,H*.9); b.cyl((-h*.70,0,H*.9),(-h*.70,0,H*1.25),W*.060,W*.050,HULL,20); b.torus((-h*.70,0,H*1.24),W*.052,W*.010,LITE,'z',30,8); b.ball((-h*.70,0,H*1.22),W*.036,GLOW,18,.7)
    barrel(b,h*.10,h*1.03,0,H*.34,W*.022,6); b.turret(-h*.02,0,H*.62,H*.7,1,3)
    jets(b,-h*.96,(-W*.18,0,W*.18),-H*.08,H*.56); b.windows(-h*.9,-h*.2,H*.80,56,.012,.75,2); b.windows(-h*.9,h*.9,H*.02,110,.012,.6,2); b.text('001',-h*.55,W*.27,H*.80,H*.42,LITE); return b
def u_ion(m):
    """Ionenkreuzer: zwei lange Schienen halten eine riesige Ionenkugel vor dem Rumpf."""
    b=B2(107); L,W,H,_=m; h=L/2; k=L**.45; fo=prof([(-1,.20),(-.88,.34),(-.42,.40),(-.18,.26)])
    kiel(b,m,fo,-.98,-.18,-.7,.3); mail(b,m,lambda x:.09,fo,[-.98,-.70,-.44,-.17],.62,-.45,((0,0),(2,0)))
    for sg in (1,-1):
        P=[(-.50,.34),(-.20,.42),(.20,.45),(.62,.40),(1.0,.25)]; w=[.045,.065,.065,.050,.018]
        b.loft([(h*x,W*q,-H*.5,H*.40-H*.05*i,sg*W*y) for i,((x,y),q) in enumerate(zip(P,w))],DARK,0,False,.3)
        for i in range(4):
            (x0,y0),(x1,y1)=P[i],P[i+1]
            for j in range(2): a=j/2+.02;c=(j+1)/2-.02; xx=lambda t:h*(x0+(x1-x0)*t); yy=lambda t:sg*W*(y0+(y1-y0)*t); ww=lambda t:W*(w[i]+(w[i+1]-w[i])*t)*1.15; b.plate([(xx(a),yy(a)-ww(a)),(xx(c),yy(c)-ww(c)),(xx(c),yy(c)+ww(c)),(xx(a),yy(a)+ww(a))],-H*.3,H*(.60-.05*i),.018*k,TEAM if (i,j)==(1,0) else HULL,False)
        for x,y in ((.10,.38),(.34,.38),(.60,.34)): b.cyl((h*x,sg*W*y,H*.3),(h*(x*.5+.17),sg*W*.20,H*.62),H*.13,H*.06,LITE,10); b.ball((h*(x*.5+.17),sg*W*.20,H*.62),H*.10,GLOW,12)
        b.turret(-h*.62,sg*W*.24,H*.72,H*.55,1,2); b.engine(-h*.95,sg*W*.22,-H*.05,H*.46)
    R=W*.205; b.torus((h*.34,0,H*.10),R*1.12,W*.022,HULL,'z',56,10); b.torus((h*.34,0,H*.10),R*1.02,W*.012,TEAM,'z',56,8); b.ball((h*.34,0,H*.10),R*.86,GLOW,36,.8)
    for i in range(8): q=i*TAU/8+TAU/16; b.pipe([(h*.34+C(q)*R*1.1,S(q)*R*1.1,H*.10),(h*.34+C(q)*R*.86,S(q)*R*.86,H*.60),(h*.34+C(q)*R*.45,S(q)*R*.45,H*.86)],W*.013,HULL if i%2 else DARK,8)
    b.torus((h*.34,0,H*.88),R*.42,W*.014,LITE,'z',32,8); b.box((-h*.02,0,-H*.3),(h*.40,W*.12,H*.55),DARK); b.truss(-h*.18,h*.12,0,H*.30,W*.05,.010,6)
    b.plate([(-h*.92,0),(-h*.24,0),(-h*.32,W*.09),(-h*.86,W*.11)],H*.3,H*.90,.03*k); tower(b,-h*.52,0,H*.88,h*.075,H*.85); b.engine(-h*.95,0,-H*.05,H*.56); b.windows(-h*.9,-h*.3,H*.74,34,.010,.7,2); b.muzzles.append((h*.60,0,H*.2)); return b
def u_siege(m):
    """Artillerieschiff: ein Geschütz mit Triebwerken. Vier Stützen fangen den Rückstoß ab."""
    b=B2(108); L,W,H,_=m; h=L/2; k=L**.45; fo=prof([(-1,.22),(-.85,.32),(-.20,.30),(.10,.20)])
    kiel(b,m,fo,-.98,.10,-.7,.3); mail(b,m,lambda x:.17,fo,[-.98,-.70,-.42,-.14,.12],.72,-.45,((1,0),),sk=.03)
    b.cyl((-h*.62,0,H*.50),(-h*.20,0,H*.50),W*.165,W*.165,HULL,30); b.cyl((-h*.70,0,H*.50),(-h*.62,0,H*.50),W*.13,W*.165,DARK,30)
    for x in (-.60,-.48,-.36,-.24): b.torus((h*x,0,H*.50),W*.166,W*.013,TEAM if x in (-.48,) else LITE,'x',36,8)
    barrel(b,-h*.20,h*1.0,0,H*.50,W*.105,9)
    for x in (.70,.79,.88): b.box((h*x,0,H*.50-W*.03),(h*.030,W*.31,W*.06),DARK)   # Mündungsbremse
    for sg in (1,-1):
        b.box((h*.10,sg*W*.165,H*.10),(h*.62,W*.055,H*.60),HULL,0,.94); b.truss(h*.38,h*.70,sg*W*.145,H*.40,W*.030,.010,7)
        for x,q in ((-.60,-.18),(.02,.12)):   # Stützen
            X=lambda a,c:(h*x+a*S(q)+0*c,sg*(W*.22+a)); d=W*.27
            b.loft([(h*x-W*.055,W*.05,-H*.3,H*.22,sg*W*.30),(h*x+W*.055,W*.05,-H*.3,H*.22,sg*W*.30)],DARK); b.pipe([(h*x,sg*W*.24,H*.1),(h*(x+q*.5),sg*W*.40,H*.34),(h*(x+q),sg*W*.47,H*.0)],W*.034,HULL,10); b.ball((h*(x+q*.5),sg*W*.40,H*.34),W*.042,LITE,14)
            b.plate([(h*(x+q)+a,sg*W*.47+c) for a,c in ((W*.13,-W*.030),(W*.13,W*.030),(-W*.13,W*.030),(-W*.13,-W*.030))],-H*.35,H*.30,.014*k,HULL,False); b.box((h*(x+q),sg*W*.47,H*.29),(W*.14,W*.030,H*.04),TEAM); b.engine(h*(x+q)-W*.13,sg*W*.47,-H*.02,H*.20)
        b.turret(-h*.82,sg*W*.25,H*.78,H*.45,1,2); b.turret(-h*.05,sg*W*.24,H*.72,H*.42,1,2)
    b.plate([(-h*.94,0),(-h*.70,0),(-h*.72,W*.12),(-h*.92,W*.13)],H*.3,H*1.10,.03*k); tower(b,-h*.83,0,H*1.06,h*.055,H*.8); jets(b,-h*.95,(-W*.21,-W*.07,W*.07,W*.21),-H*.12,H*.40); b.windows(-h*.92,h*.0,H*.30,40,.010,.6,2); return b
def u_titan(m):
    """Sternenfestung: eine Zitadelle in der Mitte, vier Bastionen an Armen, vorn das größte Geschütz der Flotte."""
    b=B2(109); L,W,H,_=m; h=L/2; k=L**.45; cx=-.35; r=b.r
    # Maschinenhaus
    fo=prof([(-1,.15),(-.93,.21),(-.45,.22),(-.2,.20)]); kiel(b,m,fo,-.98,-.25,-.7,.2,1,8,.5); mail(b,m,lambda x:.03,fo,[-.98,-.80,-.62,-.40],.42,-.5,((1,1),),((0,.5),(.5,1)),sk=.02,cut=.022); jets(b,-h*.965,(-W*.165,-W*.10,-W*.035,W*.035,W*.10,W*.165),-H*.08,H*.42)
    # Bastionen
    for x,y,R,t in ((1.55,1.62,.62,1),(-1.95,1.92,.66,0)):
        for sg in (1,-1):
            c=(x,sg*y); d=Vector((c[0]-cx,c[1])); q=math.atan2(d.y,d.x); n=Vector((-S(q),C(q))); A=Vector((cx,0))+d.normalized()*1.1; B=Vector(c)-d.normalized()*R*.8
            for o in (-.17,.17): u,v=A+n*o,B+n*o; b.cyl((u.x,u.y,0),(v.x,v.y,0),.115,.115,HULL,12)
            for i in range(6): u=A+(B-A)*(i+.5)/6; b.box((u.x,u.y,-.12),(.07,.56,.26),DARK if i%2 else HULL,q); b.box((u.x,u.y,.10),(.05,.30,.05),WIN if i%2 else LITE,q)
            octo(b,c[0],c[1],R,-H*.55,H*.30,.05,HULL); octo(b,c[0],c[1],R*.80,0,H*.44,.04,DARK)
            for i in range(8): a0=PI/8+i*TAU/8; rseg(b,c,R*.50,R*.84,a0,a0+TAU/8,H*.2,H*(.56 if i%2 else .50),.028,HULL if i%4!=1 else TEAM,2,1,.04)
            for i in range(16): a0=i*TAU/16; b.box((c[0]+C(a0)*R*.985,c[1]+S(a0)*R*.985,H*.02),(.02,.10,.035),WIN,a0)
            if t:
                b.cyl((*c,H*.3),(*c,H*.62),R*.46,R*.40,HULL,24); b.turret(c[0],c[1],H*.60,.70,1,3)
                for a0 in (PI/2,-PI/2,PI): b.turret(c[0]+C(a0)*R*.67,c[1]+S(a0)*R*.67,H*.55,.28,1,2)
            else:
                b.cyl((*c,H*.3),(*c,H*.50),R*.48,R*.44,DARK,32); b.ball((c[0],c[1],H*.42),R*.34,GLOW,28,.35)
                for i in range(6): a0=i*TAU/6+.3; b.cyl((c[0]+C(a0)*R*.50,c[1]+S(a0)*R*.50,H*.3),(c[0]+C(a0)*R*.26,c[1]+S(a0)*R*.26,H*.82),.045,.02,LITE,8)
                b.engine(c[0]-R*.95,c[1],-H*.05,H*.34)
    # Dockringe außen zwischen den Bastionen
    for sg in (1,-1):
        P=[(1.35-3.1*i/18,sg*(2.02+.34*S(PI*i/18))) for i in range(19)]; b.pipe([(x,y,0) for x,y in P],.075,HULL,10); b.pipe([(x,y-sg*.18,0) for x,y in P],.040,LITE,8)
        for i,(x,y) in enumerate(P[1:-1]): b.box((x,y-sg*.09,-.03),(.045,.26,.08),DARK); (i%3==1 and b.box((x,y+sg*.10,-.05),(.13,.16,.12),TEAM if i%2 else ACC,0,.9))
    # Zitadelle in Stufen
    b.cyl((cx,0,-H*.75),(cx,0,H*.30),1.34,1.34,DARK,48)
    for lay,(r0,r1,z,n) in enumerate(((.98,1.42,.46,16),(.66,1.02,.74,12),(.36,.68,1.02,10))):
        for i in range(n):
            a0=i*TAU/n+lay*.13; mm=TEAM if (lay==0 and i%4==2) or (lay==1 and i%6==3) else HULL; rseg(b,(cx,0),r0,r1,a0,a0+TAU/n,-H*.5 if lay==0 else 0,H*(z+(.04 if i%2 else 0)),.040,mm,3,1,.012)
        for i in range(n*4): a0=i*TAU/n/4; (r.random()<.8 and b.box((cx+C(a0)*(r1+.004),S(a0)*(r1+.004),H*(z-.20)),(.020,.055,.030),WIN,a0))
        for i in range(n*3): a0=i*TAU/n/3+.04; (r.random()<.6 and b.box((cx+C(a0)*(r1+.004),S(a0)*(r1+.004),H*(z-.30)),(.020,.040,.026),WIN,a0))
    b.greeble(380,cx-1.4,cx+1.4,0,1.4,.075,.5,((HULL,4),(DARK,2),(LITE,1)),.8,HULL)
    b.cyl((cx,0,H*.6),(cx,0,H*1.20),.38,.32,HULL,28); b.torus((cx,0,H*1.18),.30,.035,WIN,'z',44,8)
    for i in range(5): a0=i*TAU/5+.5; s=(.13,.10,.15,.09,.12)[i]; b.box((cx+C(a0)*.50,S(a0)*.50,H*.95),(s*1.5,s*1.2,H*(.34+.10*(i%3))),HULL,a0,.8); b.mast(cx+C(a0)*.50,S(a0)*.50,H*1.3,H*.5,.012)
    b.torus((cx,0,H*1.36),.20,.028,LITE,'z',36,8); b.ball((cx,0,H*1.30),.17,GLOW,24,.8)
    for i in range(6): a0=(i+.5)*TAU/6; b.turret(cx+C(a0)*1.20,S(a0)*1.20,H*.50,.34,1,3)
    # Geschütz zwischen zwei Panzerschienen
    barrel(b,.95,h*1.03,0,H*.28,.215,11)
    for sg in (1,-1):
        for i,(p,q,w0,w1) in enumerate(((.90,1.55,.72,.66),(1.60,2.25,.64,.54),(2.30,2.95,.52,.40),(3.0,3.52,.38,.27))): b.plate([(p,sg*.27),(q,sg*.27),(q-.10,sg*w1),(p-.05,sg*w0)],-H*.5,H*(.50-.05*i),.045,HULL,False); b.plate([(p+.10,sg*.32),(q-.16,sg*.32),(q-.22,sg*(w1-.07)),(p+.08,sg*(w0-.09))],H*.2,H*(.58-.05*i),.025,TEAM if i==1 else HULL,False)
        for x in (1.25,1.95,2.62): b.turret(x,sg*.50 if x<2 else sg*.42,H*.52,.26,1,2)
    b.windows(-h*.95,-h*.45,H*.1,60,.018,.7,3); return b
# ------------------------------------------------------------ Dominat: Klingen, Haken, Öfen
def d_corvette(m):
    """Haken: eine Sichel, die Spitzen zeigen nach vorn."""
    b=B2(121); L,W,H,_=m; h=L/2
    sichel(b,lambda t:(h*(-.62+1.60*t**1.35),W*(.10+.36*S(min(1,t*1.05)*PI*.60))),lambda t:W*(.135*(1-t)**.7+.004),lambda t:H*(.62*(1-t)**.6+.06),6,(1,3),-H*.4,.016)
    b.loft([(-h*.95,W*.09,-H*.5,H*.4),(-h*.55,W*.14,-H*.6,H*.62),(-h*.05,W*.10,-H*.5,H*.5),(h*.38,W*.03,-H*.2,H*.12)],HULL,0,False,.4); b.box((h*.02,0,H*.42),(h*.10,W*.07,H*.2),WIN,0,.6); b.turret(-h*.38,0,H*.62,H*.8,1,2)
    b.engine(-h*.93,0,0,H*.62); b.engine(-h*.68,W*.20,0,H*.36); b.engine(-h*.68,-W*.20,0,H*.36); b.greeble(50,-h*.9,h*.2,0,W*.3,.02,.4,((DARK,2),(HULL,2),(ACC,1))); return b
def d_frigate(m):
    """Käfer: gewölbter Panzer aus zwei Flügeldecken, vorn kurze Kiefer."""
    b=B2(122); L,W,H,_=m; h=L/2; k=L**.45; fo=prof([(-1,.12),(-.85,.26),(-.35,.42),(.10,.40),(.40,.24),(.55,.10)])
    kiel(b,m,fo,-.95,.52,-.6,.3); mail(b,m,lambda x:.022,fo,[-.95,-.60,-.25,.12,.46],lambda x:.78-.5*abs(x+.2),-.4,((1,1),(2,0)),((0,.55),(.55,1)),sk=.12,tilt=.55)
    sichel(b,lambda t:(h*(.20+.82*t),W*(.24+.14*S(t*PI*.75)-.14*t*t)),lambda t:W*(.070*(1-t)**.6+.004),lambda t:H*(.46*(1-t)**.5+.05),4,(1,),-H*.35,.016)
    for sg in (1,-1):
        for x in (-.55,-.12,.22): b.pipe([(h*x,sg*W*fo(x)*.9,0),(h*(x-.05),sg*W*(fo(x)+.07),H*.24),(h*(x-.16),sg*W*(fo(x)+.10),-H*.1)],W*.022,LITE,6)
        b.engine(-h*.90,sg*W*.16,0,H*.42)
    b.box((h*.46,0,H*.2),(h*.12,W*.16,H*.3),HULL,0,.75); b.box((h*.525,0,H*.35),(h*.012,W*.10,H*.08),WIN); b.turret(h*.16,0,H*.74,H*.8,1,2); b.turret(-h*.34,0,H*.86,H*.7,1,2); b.engine(-h*.94,0,0,H*.56); return b
def d_cruiser(m):
    """Streitaxt: langer Schaft, vorn zwei mächtige Klingen."""
    b=B2(123); L,W,H,_=m; h=L/2; k=L**.45; st=prof([(-1,.10),(-.80,.17),(-.30,.13),(.50,.12),(1.0,.03)])
    kiel(b,m,st,-.98,.96,-.65,.36,1,14,2.2); mail(b,m,lambda x:.012,st,[-.98,-.74,-.50,-.26,-.02],.70,-.4,((1,0),),lay=False,sk=.05); b.plate([(h*1.04,0),(h*.90,W*.055),(h*.62,W*.10),(h*.05,W*.09),(h*.0,0)],H*.1,H*.74,.03*k)
    a=[(.70,.10),(.86,.30),(.66,.44),(.36,.505),(.04,.50),(-.20,.42),(.08,.30),(.14,.10)]   # Umriss einer Klinge
    b.plate([(h*x,W*y) for x,y in a],-H*.38,H*.40,.035*k,DARK)
    for q,mm in (([(.68,.11),(.83,.29),(.64,.425),(.50,.30),(.48,.11)],HULL),([(.46,.11),(.48,.30),(.27,.30),(.28,.11)],HULL),([(.48,.31),(.61,.435),(.36,.49),(.26,.485),(.27,.31)],HULL),([(.26,.11),(.25,.30),(.11,.29),(.15,.11)],HULL),([(.25,.31),(.24,.485),(.05,.485),(-.17,.415),(.10,.305)],HULL)): b.plate([(h*x,W*y) for x,y in q],H*.1,H*.58,.024*k,mm,True,.15)
    b.plate([(h*.58,W*.20),(h*.70,W*.29),(h*.60,W*.36),(h*.50,W*.25)],H*.3,H*.63,.012*k,TEAM,True,.15); b.plate([(h*.40,W*.18),(h*.40,W*.40),(h*.31,W*.40),(h*.32,W*.18)],H*.3,H*.63,.012*k,TEAM,True,.15)
    sichel(b,lambda t:(h*(-.55-.42*t),W*(.16+.24*t**.8)),lambda t:W*(.080*(1-t)**.6+.005),lambda t:H*(.50*(1-t)**.5+.06),4,(1,),-H*.35,.02,k=k)
    for x in (.46,.22): b.turret(h*x,0,H*.74,H*.86,1,2)
    b.turret(-h*.14,0,H*.74,H*.8,1,2); tower(b,-h*.56,0,H*.70,h*.070,H*.95,.8)
    for sg in (1,-1): b.turret(h*.34,sg*W*.24,H*.60,H*.60,1,2); b.turret(h*.10,sg*W*.36,H*.60,H*.50,1,2); b.engine(-h*.93,sg*W*.13,0,H*.40)
    b.engine(-h*.95,0,-H*.05,H*.52); b.windows(-h*.9,h*.0,H*.45,40,.009,.7,2); return b
def d_battleship(m):
    """Skarabäus: breite Schultern, Rammhörner, vier Schornsteine über den Öfen."""
    b=B2(124); L,W,H,_=m; h=L/2; k=L**.45; fo=prof([(-1,.13),(-.86,.24),(-.45,.33),(-.05,.44),(.28,.42),(.55,.26),(.72,.14)])
    kiel(b,m,fo,-.98,.70,-.7,.34); mail(b,m,lambda x:.12,fo,[-.98,-.72,-.44,-.16,.14,.42,.70],lambda x:.70-.30*abs(x-.1),-.45,((1,1),(3,0),(4,1)),((0,.5),(.5,1)),sk=.10,tilt=.20)
    sichel(b,lambda t:(h*(.0+1.06*t),W*(.43+.06*S(t*PI)-.24*t**1.8)),lambda t:W*(.080*(1-t)**.6+.005),lambda t:H*(.80*(1-t)**.5+.08),6,(1,3),-H*.45,.03,k=k)   # Hörner
    for x0,y0 in ((-.30,.40),(-.62,.33)): sichel(b,lambda t,x0=x0,y0=y0:(h*(x0-.30*t),W*(y0+.10*t**.7)),lambda t:W*(.055*(1-t)**.7+.004),lambda t:H*(.50*(1-t)**.5+.05),3,(),-H*.35,.02,k=k)
    b.plate([(h*.92,0),(h*.80,W*.10),(h*.56,W*.15),(h*.50,0)],-H*.6,H*.52,.035*k); b.plate([(h*.86,0),(h*.77,W*.06),(h*.62,W*.09),(h*.60,0)],H*.4,H*.62,.02*k,TEAM)
    b.plate([(-h*.94,0),(h*.52,0),(h*.40,W*.09),(-h*.50,W*.11),(-h*.88,W*.08)],H*.3,H*.90,.032*k); tower(b,-h*.26,0,H*.88,h*.070,H*.9)
    for x in (.34,.10): b.cyl((h*x,0,H*.6),(h*x,0,H*(.90+.12*(x<.2))),W*.075,W*.068,HULL,16); b.turret(h*x,0,H*(.90+.12*(x<.2)),H*.95,1,3)
    b.turret(-h*.76,0,H*.90,H*.8,-1,2)
    for sg in (1,-1):
        for x in (-.44,-.58): b.cyl((h*x,sg*W*.115,H*.6),(h*(x-.02),sg*W*.115,H*1.40),W*.040,W*.032,HULL,16); b.cyl((h*(x-.02),sg*W*.115,H*1.39),(h*(x-.02),sg*W*.115,H*1.42),W*.027,W*.027,GLOW,14); b.torus((h*(x-.012),sg*W*.115,H*1.1),W*.037,W*.007,ACC,'z',20,6)
        for x,y in ((.26,.27),(.0,.30),(-.26,.26)): b.turret(h*x,sg*W*y,H*.72,H*.58,1,2)
        b.engine(-h*.93,sg*W*.17,0,H*.44)
    b.engine(-h*.96,0,-H*.05,H*.60); b.windows(-h*.9,h*.3,H*.55,70,.010,.7,2); return b
def d_carrier(m):
    """Brustkorb: ein Rückgrat mit Rippen, dazwischen hängen die Jäger."""
    b=B2(125); L,W,H,_=m; h=L/2; k=L**.45; st=prof([(-1,.12),(-.82,.17),(.30,.13),(.70,.10),(1.0,.02)])
    kiel(b,m,st,-.98,.96,-.65,.36,1,14,1.6); mail(b,m,lambda x:.012,st,[-.98,-.72,-.46,-.20,.06,.32,.58,.98],lambda x:.80-.3*max(0,x),-.4,((1,0),(4,0)),sk=.05,lay=False)
    n=6
    for i in range(n):
        x0=.62-.27*i; sp=.485-.10*abs(i-2.2)/2.2*(1.2 if i<2 else .8)
        sichel(b,lambda t,x0=x0,sp=sp:(h*(x0-.20*t**2.2),W*(.10+(sp-.10)*S(t*PI/2)**.9)),lambda t:h*(.036*(1-t)**.4+.004),lambda t:H*(.74*(1-t)**.35+.05),5,(3,) if i%2==0 else (),-H*.4,.014,k=k)
        if i<n-1:
            for sg in (1,-1):   # Hangar zwischen zwei Rippen
                b.box((h*(x0-.155),sg*W*.215,-H*.35),(h*.155,W*.21,H*.30),DARK); b.box((h*(x0-.155),sg*W*.125,-H*.08),(h*.12,W*.012,H*.14),GLOW)
                for j in range(2): xx,yy=h*(x0-.175),sg*W*(.19+.075*j); b.plate([(xx+.075,yy),(xx-.02,yy+.050),(xx-.05,yy+.050),(xx-.03,yy),(xx-.05,yy-.050),(xx-.02,yy-.050)],-H*.05,H*.16,.004,TEAM if j else LITE,False)
    tower(b,-h*.56,0,H*.78,h*.070,H*.95,.8); b.turret(h*.44,0,H*.62,H*.6,1,2); b.turret(h*.08,0,H*.74,H*.6,1,2)
    sichel(b,lambda t:(h*(.60+.46*t),W*(.09+.09*S(t*PI*.8))),lambda t:W*(.04*(1-t)**.6+.004),lambda t:H*(.5*(1-t)**.5+.06),3,(),-H*.3,.016,k=k)
    for sg in (1,-1): b.engine(-h*.94,sg*W*.14,0,H*.46)
    b.engine(-h*.96,0,-H*.05,H*.56); b.windows(-h*.9,h*.5,H*.50,60,.010,.7,2); return b
def d_ion(m):
    """Krabbe: zwei große Scheren schließen sich um eine Kugel aus Blitzen."""
    b=B2(126); L,W,H,_=m; h=L/2; k=L**.45; fo=prof([(-1,.12),(-.82,.28),(-.50,.36),(-.20,.30),(-.02,.14)])
    kiel(b,m,fo,-.96,-.04,-.7,.34); mail(b,m,lambda x:.12,fo,[-.96,-.72,-.46,-.20,-.02],lambda x:.68,-.45,((1,0),),((0,.55),(.55,1)),sk=.10,tilt=.25)
    sichel(b,lambda t:(h*(-.42+1.42*t**.95),W*(.26+.26*S(min(1,t*1.08)*PI*.92)**.8-.20*t**3)),lambda t:W*(.085*(1-t)**.35+.012),lambda t:H*(.86*(1-t)**.4+.10),9,(2,4,6),-H*.5,.028,k=k)
    c=(h*.42,0,H*.16); R=W*.195; b.ball(c,R*.90,GLOW,36,.8); b.torus((c[0],0,H*.14),R*1.08,W*.020,DARK,'z',54,10)
    for sg in (1,-1):
        for i in range(5): t=.30+.14*i; x=h*(-.42+1.42*t**.95); y=W*(.26+.26*S(min(1,t*1.08)*PI*.92)**.8-.20*t**3)-W*.05; q=math.atan2(y,x-c[0]); e=(c[0]+C(q)*R*.92,sg*S(q)*R*.92); b.cyl((x,sg*y,H*.2),(e[0],e[1],H*.50),H*.14,H*.05,TEAM if i%2 else LITE,10); b.ball((e[0],e[1],H*.50),H*.09,GLOW,12)
        b.engine(-h*.90,sg*W*.22,0,H*.44); b.turret(-h*.52,sg*W*.27,H*.76,H*.55,1,2)
        b.cyl((-h*.66,sg*W*.12,H*.6),(-h*.68,sg*W*.12,H*1.25),W*.038,W*.030,HULL,14); b.cyl((-h*.68,sg*W*.12,H*1.24),(-h*.68,sg*W*.12,H*1.27),W*.025,W*.025,GLOW,12)
    b.plate([(-h*.92,0),(h*.06,0),(-h*.04,W*.07),(-h*.60,W*.10),(-h*.88,W*.07)],H*.3,H*.92,.03*k); tower(b,-h*.36,0,H*.90,h*.070,H*.85,.8); b.engine(-h*.95,0,-H*.05,H*.58); b.windows(-h*.85,-h*.1,H*.5,34,.010,.7,2); b.muzzles.append((h*.70,0,H*.2)); return b
def d_siege(m):
    """Mörser: ein kurzes, riesiges Rohr in vier Krallen, dahinter eine Trommel mit Granaten."""
    b=B2(127); L,W,H,_=m; h=L/2; k=L**.45; fo=prof([(-1,.18),(-.80,.32),(-.30,.30),(.05,.20)]); z=H*.52
    kiel(b,m,fo,-.97,.10,-.7,.3); mail(b,m,lambda x:.20,fo,[-.97,-.72,-.48,-.22,.05],.66,-.45,((2,0),),sk=.10,tilt=.2)
    R=W*.165; b.cyl((-h*.10,0,z),(h*.30,0,z),R*1.12,R*1.12,HULL,36); b.cyl((h*.28,0,z),(h*.90,0,z),R*.90,R*.82,DARK,36); b.torus((h*.92,0,z),R*.86,R*.20,HULL,'x',40,10); b.cyl((h*.90,0,z),(h*.93,0,z),R*.66,R*.66,GLOW,28); b.muzzles.append((h*.98,0,z))
    for i,x in enumerate((-.08,.04,.16,.28)): b.torus((h*x,0,z),R*1.13,R*.10,TEAM if i%2 else LITE,'x',40,8)
    for i in range(5): b.torus((h*(.40+.11*i),0,z),R*(.92-.02*i),R*.07,LITE if i%2 else ACC,'x',36,8)
    for i in range(7): q=i*TAU/7+.2; y,zz=C(q)*R*.72,S(q)*R*.72; b.cyl((-h*.50,y,z+zz),(-h*.16,y,z+zz),R*.36,R*.36,HULL if i%2 else DARK,18); b.torus((-h*.33,y,z+zz),R*.36,R*.04,TEAM,'x',20,6); b.cyl((-h*.16,y,z+zz),(-h*.11,y,z+zz),R*.34,R*.12,ACC,18)   # Trommel
    for x0,l,s2 in ((-.20,.62,1),(.02,.62,1)):   # Krallen um das Rohr
        sichel(b,lambda t:(h*(x0+l*t**.9),W*(.24+.19*S(min(1,t*1.1)*PI*.66)-.20*t**2.4)),lambda t:W*(.060*(1-t)**.5+.006),lambda t:H*(.72*(1-t)**.4+.14),5,(1,),-H*.45,.022,k=k)
    sichel(b,lambda t:(h*(-.40-.55*t),W*(.32+.16*t**.7)),lambda t:W*(.070*(1-t)**.6+.005),lambda t:H*(.52*(1-t)**.5+.06),4,(1,),-H*.4,.022,k=k)
    b.plate([(-h*.94,0),(-h*.52,0),(-h*.56,W*.13),(-h*.88,W*.13)],H*.3,H*1.05,.035*k); tower(b,-h*.70,0,H*1.02,h*.060,H*.8,.8)
    for sg in (1,-1): b.turret(-h*.60,sg*W*.26,H*.72,H*.5,1,2); b.engine(-h*.92,sg*W*.22,-H*.05,H*.50); b.box((-h*.02,sg*W*.20,-H*.1),(h*.5,W*.05,H*.5),DARK)
    b.engine(-h*.95,0,-H*.1,H*.60); b.windows(-h*.9,-h*.2,H*.4,34,.010,.6,2); return b
def d_titan(m):
    """Weltenbrecher: ein gezahntes Rad mit offenem Maul, in der Nabe brennt ein Hochofen."""
    b=B2(128); L,W,H,_=m; h=L/2; k=L**.45; r=b.r; c=(-.30,0); sy=.86; R=2.62; n=26; q0=.46
    P=lambda q,rr:(c[0]+C(q)*rr,c[1]+S(q)*rr*sy)
    for i in range(n):   # Radkranz mit Zähnen
        a0=q0+(TAU-2*q0)*i/n; a1=q0+(TAU-2*q0)*(i+1)/n; g=.010; z=H*(.60+.05*(i%2)); rseg(b,c,R-.52,R,a0,a1,-H*.55,z,.045,HULL,2,sy,g)
        rseg(b,c,R-.40,R-.12,a0+.03,a1-.03,z-.1,z+.035,.02,TEAM if i%4==1 else HULL if i%2 else DARK,2,sy,g)
        x=a0+(a1-a0)*.12; b.plate([P(a0+.01,R-.03),P(a1-.01,R-.03),P(a0-.03 if S(a0)>0 else a1+.03,R+.42)],-H*.30,H*.34,.03,HULL,False)   # Zähne, nach vorn geneigt
        am=(a0+a1)/2; b.box((*P(am,R-.535),H*.05),(.02,.17,.05),WIN,am); b.box((*P(am,R-.535),-H*.15),(.02,.13,.05),WIN,am)
        if i%4==3: b.turret(*P(am,R-.27),z+.02,.40,1,3)
    for sg in (1,-1):   # Kieferspitzen am Maul
        q=q0*sg; b.plate([P(q,R-.62),P(q,R+.12),(h*1.02,sg*.80),(h*.62,sg*.62)],-H*.45,H*.62,.05,HULL,False); b.plate([P(q,R-.40),P(q,R-.08),(h*.80,sg*.82),(h*.66,sg*.72)],0,H*.67,.02,TEAM,False)
    b.torus((c[0],0,0),1.62,.10,DARK,'z',90,10,1.0)
    for i in range(7):   # Speichen
        q=PI+(i-3)*.66; a,d=Vector(P(q,.80)),Vector(P(q,R-.45)); u=(d-a).normalized(); v=Vector((-u.y,u.x))
        for o in (-.13,.13): b.cyl((*(a+v*o),0),(*(d+v*o),0),.10,.10,HULL,10)
        for j in range(5): p=a+(d-a)*(j+.5)/5; an=math.atan2(u.y,u.x); b.box((p.x,p.y,-.12),(.09,.46,.25),DARK if j%2 else HULL,an); b.box((p.x,p.y,.11),(.05,.18,.05),WIN if j%2 else ACC,an)
    b.greeble(260,c[0]-R,c[0]+R,0,R,.09,.35,((HULL,3),(DARK,2),(ACC,1)),.8,HULL)
    # Nabe
    b.cyl((c[0],0,-H*.7),(c[0],0,H*.40),1.02,1.00,DARK,44)
    for i in range(12): a0=i*TAU/12; rseg(b,c,.60,1.06,a0,a0+TAU/12,-H*.5,H*(.80+.07*(i%2)),.045,HULL if i%3 else TEAM,2,1,.02)
    b.cyl((c[0],0,H*.4),(c[0],0,H*.95),.58,.52,HULL,40); b.torus((c[0],0,H*.96),.50,.06,ACC,'z',54,10); b.ball((c[0],0,H*.88),.46,GLOW,36,.35)
    for i in range(6): q=i*TAU/6+.26; b.cyl((c[0]+C(q)*.78,S(q)*.78,H*.6),(c[0]+C(q)*.42,S(q)*.42,H*1.55),.095,.045,HULL if i%2 else ACC,12); b.ball((c[0]+C(q)*.42,S(q)*.42,H*1.55),.055,GLOW,12)
    # Zwei Rohre aus der Nabe durch das Maul
    b.loft([(.40,.55,-H*.5,H*.42),(1.3,.46,-H*.5,H*.40),(1.9,.30,-H*.4,H*.30)],DARK)
    for sg in (1,-1): barrel(b,.45,h*1.05,sg*.21,H*.42,.125,9); b.plate([(.70,sg*.40),(1.75,sg*.36),(1.65,sg*.54),(.75,sg*.70)],-H*.4,H*.56,.04,HULL,False); b.turret(1.2,sg*.52,H*.56,.32,1,2)
    # Maschinen am Heck
    for q,s in ((PI,.62),(PI-.34,.50),(PI+.34,.50),(PI-.66,.40),(PI+.66,.40)): p=P(q,R-.05); b.loft([(p[0]-.42,.20*s*1.6,-H*.4,H*.36,p[1]),(p[0]-.10,.26*s*1.6,-H*.5,H*.62,p[1]),(p[0]+.5,.22*s*1.6,-H*.4,H*.5,p[1])],HULL,0,False,.35); b.engine(p[0]-.40,p[1],0,H*.46*s*1.5)
    b.plate([(-h*.80,0),(-h*.80,.34),(-h*.48,.42),(-h*.42,0)],H*.3,H*1.0,.05); tower(b,-h*.62,0,H*.98,.20,H*.8); return b
# ------------------------------------------------------------ Vael: gewachsen, nicht gebaut
def leaf(b,p,q,w,z0,z1,mat=HULL,cut=.03,vein=None,bend=0):
    """Blatt von p nach q mit halber Breite w, auf Wunsch mit leuchtender Ader."""
    p,q=Vector(p),Vector(q); d=q-p; n=Vector((-d.y,d.x)).normalized(); o=[p+d*t+n*(w*s+bend*S(PI*t)) for t,s in ((0,.30),(.18,.78),(.42,1),(.68,.78),(.88,.36),(1,.02))]; u=[p+d*t+n*(-w*s+bend*S(PI*t)) for t,s in ((1,.02),(.88,.36),(.68,.78),(.42,1),(.18,.78),(0,.30))]
    b.plate([tuple(x) for x in o+u],z0,z1,min(cut,w*.4),mat,False)
    if vein is not None: b.pipe([(*(p+d*t+n*bend*S(PI*t)),z1+.004) for t in (.08,.3,.52,.74,.92)],max(.004,w*.075),vein,6)
def v_corvette(m):
    """Pfeilfisch: schlanker Leib, Schwingen nach vorn gezogen."""
    b=B2(141); L,W,H,_=m; h=L/2; body(b,-h*.95,h,W*.12,-H*.5,H*.85,0,p=.8)
    for sg in (1,-1):
        b.plate([(-h*.50,sg*W*.06),(h*.02,sg*W*.09),(h*.30,sg*W*.40),(h*.62,sg*W*.49),(h*.16,sg*W*.47),(-h*.30,sg*W*.30)],-H*.12,H*.24,.014,HULL,False,.1); b.plate([(-h*.12,sg*W*.20),(h*.12,sg*W*.28),(h*.40,sg*W*.455),(h*.12,sg*W*.43)],H*.1,H*.30,.006,TEAM,False,.1)
        b.plate([(-h*.55,sg*W*.05),(-h*.72,sg*W*.20),(-h*1.0,sg*W*.24),(-h*.85,sg*W*.05)],-H*.1,H*.22,.010,HULL,False,.1); b.pipe([(h*.55,sg*W*.05,H*.36),(h*.0,sg*W*.09,H*.55),(-h*.5,sg*W*.07,H*.45)],.007,GLOW,6); b.engine(-h*.72,sg*W*.10,0,H*.34); b.muzzles.append((h*.64,sg*W*.48,0))
    b.ball((h*.30,0,H*.66),W*.050,WIN,14,.7); b.engine(-h*.88,0,0,H*.50); return b
def v_frigate(m):
    """Libelle: langer Leib, vier schmale Flügel mit leuchtenden Adern."""
    b=B2(142); L,W,H,_=m; h=L/2; k=L**.45; body(b,-h,h*.55,W*.060,-H*.5,H*.70,0,p=.55); body(b,h*.05,h*.92,W*.115,-H*.6,H*.92,0,p=.8)
    for sg in (1,-1):
        for a,q in (((h*.46,sg*W*.06),(h*.20,sg*W*.50)),((h*.22,sg*W*.07),(-h*.24,sg*W*.47))): leaf(b,a,q,W*.075,-H*.10,H*.30,HULL,.018*k,GLOW,-sg*W*.03); leaf(b,Vector(a).lerp(Vector(q),.40),Vector(a).lerp(Vector(q),.92),W*.040,H*.2,H*.34,TEAM,.008,None,-sg*W*.015)
        b.ball((h*.74,sg*W*.075,H*.40),W*.050,DARK,16,.9); b.cyl((h*.78,sg*W*.075,H*.40),(h*1.02,sg*W*.075,H*.34),.010,.006,LITE,8); b.engine(h*.06,sg*W*.10,0,H*.34); b.plate([(-h*.72,sg*W*.03),(-h*.90,sg*W*.16),(-h*1.04,sg*W*.17),(-h*.95,sg*W*.02)],-H*.1,H*.2,.010,HULL,False)
    for i in range(6): b.torus((-h*(.82-.14*i),0,H*.05),W*.050+.004*i,W*.008,TEAM if i%2 else LITE,'x',22,6)
    b.ball((h*.58,0,H*.80),W*.052,WIN,16,.7); b.engine(-h*.96,0,0,H*.36); return b
def v_cruiser(m):
    """Mondsichel: ein einziger geschwungener Flügel mit dem Leib in der Mitte."""
    b=B2(143); L,W,H,_=m; h=L/2; k=L**.45
    sichel(b,lambda t:(h*(.34-1.22*t**1.9),W*(.05+.44*t**.85)),lambda t:h*(.27*(1-t)**.75+.012),lambda t:H*(.60*(1-t)**.5+.10),8,(2,4,6),-H*.30,.030,k=k,tilt=.08,gap=.003)
    body(b,-h*.95,h*1.04,W*.115,-H*.6,H*.92,0,p=.72); body(b,-h*.60,h*.60,W*.045,0,H*1.12,0,TEAM,p=.7)
    for sg in (1,-1):
        f=lambda t:(h*(.34-1.22*t**1.9),sg*W*(.05+.44*t**.85)); b.pipe([(f(t)[0]+h*.12*(1-t),f(t)[1],H*(.64*(1-t)**.5+.06)) for t in [.10+.09*i for i in range(10)]],.012*k,GLOW,6)
        for t in (.26,.44,.62): x,y=f(t); b.ball((x+h*.02,y,H*(.60*(1-t)**.5+.10)),H*.24,DARK,16,.8); b.cyl((x+h*.02,y,H*(.60*(1-t)**.5+.22)),(x+h*.02+H*1.3,y,H*(.60*(1-t)**.5+.24)),H*.055,H*.03,LITE,8)
        b.engine(h*.0,sg*W*.19,0,H*.38); x,y=f(1.0); b.ball((x,y,H*.10),H*.16,GLOW,12)
    b.ball((h*.44,0,H*.84),W*.045,WIN,18,.7); b.torus((h*.44,0,H*.80),W*.052,W*.008,DARK,'z',26,6); b.engine(-h*.90,0,0,H*.56); b.windows(-h*.7,h*.7,H*.3,40,.009,.6,2); return b
def v_battleship(m):
    """Muschelpanzer: Schuppen liegen dachziegelartig über einem breiten Leib."""
    b=B2(144); L,W,H,_=m; h=L/2; k=L**.45; g=lambda x:.46*max(.0,1-((x+.12)/.92)**2 if x>-.12 else 1-((x+.12)/.92)**2)**.62
    body(b,-h*.98,h*1.0,W*.40,-H*.7,H*.42,0,DARK,p=.85)
    for i in range(8):   # Schuppen von hinten nach vorn, die vorderen liegen oben
        x=-.72+.205*i; w=max(.10,g(x))
        for sg in (1,-1):
            for j,(y,q) in enumerate(((.78,-.42),(.36,-.18))): a=(h*(x+.17),sg*W*w*y*.62); e=(h*(x-.20-.04*j),sg*W*w*y*1.16); leaf(b,a,e,W*(.115-.018*j)*(.6+w),-H*.35,H*(.40+.16*j+.030*i),HULL if (i+j)%3 else TEAM,.026*k,None if (i+j)%2 else LITE,0)
    body(b,-h*.92,h*1.04,W*.085,0,H*1.16,0,p=.68); 
    for i in range(6): x=.52-.22*i; b.ball((h*x,0,H*(1.10-.04*abs(i-2))),W*(.030+.012*S(PI*i/5)),GLOW if i%2==0 else DARK,18,.8)
    for sg in (1,-1):
        for x in (.44,.18,-.08,-.34): y=sg*W*(g(x)*.86+.02); b.ball((h*x,y,H*.46),H*.24,DARK,18,.85); b.cyl((h*x,y,H*.54),(h*x+H*1.4,y,H*.58),H*.065,H*.035,LITE,8); b.torus((h*x,y,H*.50),H*.25,H*.035,TEAM,'z',22,6)
        b.pipe([(h*(.92-1.75*t),sg*W*(.06+(g(.92-1.75*t)-.02)*min(1,t*4)),H*.24) for t in [i/16 for i in range(17)]],.012*k,GLOW,6); b.engine(-h*.86,sg*W*.15,0,H*.44); b.plate([(-h*.62,sg*W*.28),(-h*.78,sg*W*.47),(-h*1.04,sg*W*.49),(-h*.86,sg*W*.24)],-H*.2,H*.26,.03*k,HULL,False)
    b.ball((h*.70,0,H*.70),W*.036,WIN,16,.7); b.engine(-h*.95,0,0,H*.60); b.windows(-h*.7,h*.6,H*.1,60,.010,.6,2); return b
def v_carrier(m):
    """Seerosenblatt: ein breites Blatt, an den Adern öffnen sich die Hangarkelche."""
    b=B2(145); L,W,H,_=m; h=L/2; k=L**.45; g=prof([(-1,.10),(-.86,.30),(-.50,.45),(-.05,.48),(.35,.40),(.70,.22),(1.0,.02)])
    body(b,-h*.96,h*.96,W*.42,-H*.65,H*.20,0,DARK,p=.80); mail(b,m,lambda x:.09 if x<.7 else .02,g,[-.96,-.68,-.40,-.12,.16,.44,.72,1.02],lambda x:.44,-.30,((1,1),(3,1),(5,1)),((0,.5),(.5,1)),lay=False,sk=.16,tilt=.25,cut=.035)
    body(b,-h*.95,h*1.04,W*.090,0,H*.95,0,p=.70)
    for sg in (1,-1):
        for i in range(5):
            x=.42-.27*i; y=g(x)*.60; b.pipe([(h*(x+.16),sg*W*.06,H*.62),(h*(x+.06),sg*W*y*.6,H*.54),(h*(x-.06),sg*W*y*1.0,H*.46),(h*(x-.16),sg*W*y*1.55,H*.36)],.012*k,GLOW,6)
            r=W*(.072-.007*abs(i-1.6)); q=(h*(x-.02),sg*W*y); b.cyl((*q,H*.2),(*q,H*.62),r*.8,r*1.15,HULL,20); b.torus((*q,H*.62),r*1.08,r*.16,LITE if i%2 else TEAM,'z',30,8); b.cyl((*q,H*.60),(*q,H*.635),r*.92,r*.92,DARK,24); b.plate([(q[0]+r*.7,q[1]),(q[0]-r*.35,q[1]+r*.5),(q[0]-r*.15,q[1]),(q[0]-r*.35,q[1]-r*.5)],H*.6,H*.74,.004,TEAM if i%2 else LITE,False)
        for x in (.62,-.80): b.ball((h*x,sg*W*g(x)*.8,H*.40),H*.22,DARK,16,.8); b.cyl((h*x,sg*W*g(x)*.8,H*.5),(h*x+H*1.1,sg*W*g(x)*.8,H*.52),H*.05,H*.03,LITE,8)
        b.engine(-h*.86,sg*W*.20,0,H*.42)
    b.ball((h*.30,0,H*.90),W*.050,WIN,18,.7); b.ball((-h*.30,0,H*.94),W*.060,GLOW,20,.7); b.torus((-h*.30,0,H*.92),W*.072,W*.011,LITE,'z',30,8); b.engine(-h*.94,0,0,H*.56); return b
def v_ion(m):
    """Qualle: unter einer gläsernen Glocke sammelt sich die Ladung, dahinter treiben Tentakel."""
    b=B2(146); L,W,H,_=m; h=L/2; k=L**.45; c=(h*.42,0); R=W*.46
    b.ball((c[0],0,H*.02),R*.96,DARK,40,.34)
    for i in range(14):
        q=i*TAU/14; a=(c[0]+C(q)*R*.34,S(q)*R*.34); e=(c[0]+C(q)*R*(1.20 if abs(C(q))<.95 or C(q)<0 else 1.34),S(q)*R*1.06); leaf(b,a,e,R*.215,-H*.25,H*(.56 if i%2 else .50),HULL if i%2 else TEAM if i%4==0 else HULL,.028*k,GLOW if i%2 else None)
    b.torus((c[0],0,H*.52),R*.50,W*.022,LITE,'z',54,10); b.torus((c[0],0,H*.60),R*.40,W*.014,DARK,'z',48,8); b.ball((c[0],0,H*.52),R*.36,GLOW,36,.75)
    for i in range(5): q=i*TAU/5+.3; b.pipe([(c[0]+C(q)*R*.48,S(q)*R*.48,H*.56),(c[0]+C(q)*R*.30,S(q)*R*.30,H*.95),(c[0]+C(q)*R*.06,S(q)*R*.06,H*1.04)],W*.013,HULL,8)
    b.ball((c[0],0,H*1.04),W*.030,LITE,14)
    body(b,-h*.72,h*.30,W*.10,-H*.5,H*.72,0,p=.9); b.engine(-h*.64,0,0,H*.52); b.ball((-h*.04,0,H*.62),W*.042,WIN,16,.7)
    for sg in (1,-1):   # Tentakel
        for j,(y0,y1,x1,r) in enumerate(((.10,.17,-.98,.034),(.22,.30,-.86,.032),(.34,.44,-.62,.028))):
            P=[(h*(.20-(.20-x1)*t),sg*W*(y0+(y1-y0)*t+.030*S(t*PI*2.4+j*1.3)),H*(.16+.10*S(t*5+j))) for t in [i/16 for i in range(17)]]
            for i,(p,q) in enumerate(zip(P,P[1:])): rr=W*r*(1-.80*i/16); b.cyl(p,q,rr,rr*.95,TEAM if i in (4,9) else HULL,10); (i%3==2 and b.torus(p,rr*1.05,rr*.28,LITE,'x',16,6))
            b.ball(P[-1],W*.020,GLOW,12); (j<2 and b.ball(P[8],W*r*.8,GLOW,12,1.3))
        b.engine(-h*.34,sg*W*.11,0,H*.34)
    b.windows(-h*.5,h*.1,H*.2,20,.010,.7,2); b.muzzles.append((h*.98,0,H*.2)); return b
def v_siege(m):
    """Stimmgabel: zwei lange Zinken, zwischen denen ein Kristall den Strahl bündelt."""
    b=B2(147); L,W,H,_=m; h=L/2; k=L**.45
    for sg in (1,-1):
        body(b,-h*.60,h*1.0,W*.125,-H*.5,H*.66,sg*W*.255,p=.60); body(b,-h*.20,h*.82,W*.045,0,H*.86,sg*W*.265,TEAM,p=.6)
        b.pipe([(h*(-.18+1.10*t),sg*W*(.135+.03*S(PI*t)),H*.16) for t in [i/12 for i in range(13)]],.018*k,GLOW,6)
        for a,q,w in (((-h*.20,sg*W*.30),(-h*.62,sg*W*.50),.085),((-h*.48,sg*W*.26),(-h*.99,sg*W*.44),.080),((h*.14,sg*W*.33),(-h*.20,sg*W*.50),.060)): leaf(b,a,q,W*w,-H*.2,H*.32,HULL,.03*k,LITE)
        b.engine(-h*.54,sg*W*.25,0,H*.44)
        for x in (.46,.10): b.ball((h*x,sg*W*.37,H*.35),H*.22,DARK,16,.8); b.cyl((h*x,sg*W*.37,H*.44),(h*x+H*1.2,sg*W*.37,H*.48),H*.055,H*.035,LITE,8)
    for i in range(7): x=h*(.02+.13*i); b.torus((x,0,H*.14),W*(.165-.010*i),W*.018,LITE if i%2 else DARK,'x',36,8)
    # Kristall
    V=[(h*.20,0,H*.2),(-h*.02,W*.105,H*.2),(-h*.02,0,H*.95),(-h*.02,-W*.105,H*.2),(-h*.02,0,-H*.4),(-h*.22,0,H*.2)]; b.poly(V,[(0,1,2),(0,2,3),(0,3,4),(0,4,1),(5,2,1),(5,3,2),(5,4,3),(5,1,4)],GLOW)
    for i in range(6): q=i*TAU/6+.5; b.cyl((-h*.24,C(q)*W*.15,H*.2+S(q)*H*.5),(-h*.06,C(q)*W*.13,H*.2+S(q)*H*.7),W*.013,W*.007,LITE,8)
    body(b,-h*.97,-h*.12,W*.165,-H*.6,H*1.0,0,p=.8); b.ball((-h*.50,0,H*.94),W*.055,WIN,18,.6); b.torus((-h*.50,0,H*.92),W*.066,W*.011,DARK,'z',28,6); b.engine(-h*.92,0,0,H*.62); b.windows(-h*.8,h*.7,H*.3,54,.011,.6,2); b.muzzles.append((h*.98,0,H*.14)); return b
def v_titan(m):
    """Leviathan: ein Riesenrochen, auf dem Rücken blüht der Kern, die Jungschiffe reisen im Schwanz mit."""
    b=B2(148); L,W,H,_=m; h=L/2; k=L**.45
    le=lambda y:.42-1.02*y**1.7+.10*S(PI*min(1,y*3.2))*(y<.31); te=lambda y:-.50-.40*y**2.6+.26*S(PI*y)   # Vorder- und Hinterkante über der Spannweite
    ys=[.03,.155,.29,.43,.57,.71,.85,1.0]; n=5
    for j,(a,c) in enumerate(zip(ys,ys[1:])):
        for i in range(n):
            u0,u1=i/n+.012,(i+1)/n-.012; P=lambda y,u:(h*(le(y)+(te(y)-le(y))*u),W*.5*y); A,Cc=a+.004,c-.004; z=H*(.72*(1-(a+c)/2)**.8*S(PI*(.16+.70*(i+.5)/n))+.10)
            b.plate([P(A,u1),P(A,u0),P(Cc,u0),P(Cc,u1)],-H*.28*(1-a*.7),z,min(.045,.10*(1-a)+.012),HULL,True,.10)
            if (i+j)%4==1 and j<6: X=lambda s,t:P(A+(Cc-A)*s,u0+(u1-u0)*t); b.plate([X(.2,.8),X(.2,.25),X(.8,.25),X(.8,.8)],0,z+.03,.014,TEAM,True,.10)
        for sg in (1,-1):
            if j<6: y=(a+c)/2; x=le(y)+(te(y)-le(y))*.30; b.ball((h*x,sg*W*.5*y,H*(.62*(1-y)+.16)),.13-.010*j,DARK,20,.8); b.cyl((h*x,sg*W*.5*y,H*(.62*(1-y)+.24)),(h*x+.52,sg*W*.5*y,H*(.62*(1-y)+.26)),.034,.018,LITE,8)
    for sg in (1,-1):   # Adern, Hörner, Triebwerke in der Hinterkante
        for u in (.12,.50,.86): b.pipe([(h*(le(y)+(te(y)-le(y))*u),sg*W*.5*y,H*(.72*(1-y)**.8*S(PI*(.16+.70*u))+.13)) for y in [.10+.085*i for i in range(11)]],.026,GLOW,6)
        body(b,h*.18,h*.80,.23,-H*.4,H*.46,sg*.56,p=.62,bend=0); body(b,h*.30,h*.72,.09,0,H*.60,sg*.56,TEAM,p=.62); b.ball((h*.66,sg*.56,H*.30),.075,GLOW,14)
        for y in (.22,.36,.50): b.engine(h*(te(y)-.01),sg*W*.5*y,0,H*(.34-.10*y))
        for i in range(4): q=(h*(-.56-.085*i),sg*(.40+.06*i)); body(b,q[0]-.28,q[0]+.24,.095,-.06,.12,q[1],LITE if i%2 else TEAM,p=.7)   # Jungschiffe
    body(b,-h*.72,h*.98,.62,-H*.65,H*.92,0,p=.62); b.ball((h*.62,0,H*.62),.17,WIN,24,.6); b.torus((h*.62,0,H*.58),.20,.030,DARK,'z',36,8)
    for i in range(12): x=-h*(.62+.031*i); r0=.21*(1-i/13); b.ball((x,0,H*.06),r0+.02,HULL if i%3 else TEAM,18,.8)   # Schwanz
    for sg in (1,-1): leaf(b,(-h*.92,sg*.02),(-h*1.03,sg*.46),.13,-H*.1,H*.16,HULL,.03,GLOW)
    c=-.25   # Blüte
    for lay,(nn,r0,r1,w,z) in enumerate(((13,.34,1.06,.17,.96),(10,.26,.80,.15,1.16),(8,.18,.54,.12,1.34))):
        for i in range(nn): q=i*TAU/nn+lay*.22; leaf(b,(c+C(q)*r0,S(q)*r0),(c+C(q)*r1,S(q)*r1),w,H*(z-.5),H*z,TEAM if lay==0 and i%3==0 or lay==2 and i%2==0 else HULL,.03,GLOW if lay==1 else None)
    b.torus((c,0,H*1.40),.27,.045,LITE,'z',48,8); b.ball((c,0,H*1.38),.23,GLOW,32,.8); b.engine(-h*.60,.30,0,H*.42); b.engine(-h*.60,-.30,0,H*.42); b.windows(-h*.5,h*.8,H*.30,90,.018,.6,3); return b

def has(name): return name in MASS
def make(name): return globals()[name](MASS[name]),MASS[name][3]
