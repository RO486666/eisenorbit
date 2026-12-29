# Forschungsschiffe jeder Fraktion: Ionenkreuzer, Artillerieschiff und das Megaschiff. Bug zeigt nach +X.
import math
from kit import *
import kit, fleets
C,S=math.cos,math.sin
kit.DIM.update(ion=(2.0,.74,.19),siege=(3.0,.86,.24),titan=(7.4,2.35,.56)); fleets.RANK.update(ion=2,siege=4,titan=5)
SIZE=dict(ion=330,siege=450,titan=960)

def coil(b,x,y,z,R,r,n=8,core=True):
    """Ionenspule: Ringe um eine leuchtende Kugel."""
    b.cyl((x,y,z-R*.55),(x,y,z+R*.25),R*1.02,R*.80,HULL,28); b.torus((x,y,z+R*.28),R*.78,r,LITE,'z',40,8); b.torus((x,y,z+R*.50),R*.58,r*.9,DARK,'z',36,8); b.torus((x,y,z+R*.68),R*.38,r*.8,LITE,'z',30,8)
    for i in range(n):
        q=i*math.tau/n+.2; b.cyl((x+C(q)*R*.98,y+S(q)*R*.98,z),(x+C(q)*R*.42,y+S(q)*R*.42,z+R*.95),R*.075,R*.030,HULL if i%2 else TEAM,8)
    if core: b.ball((x,y,z+R*.62),R*.34,GLOW,22,.9)
def barrel(b,x0,x1,y,z,r,rings=6,mat=HULL,tip=True):
    """Riesiges Geschützrohr mit Spulen und glühender Mündung."""
    L=x1-x0; b.cyl((x0,y,z),(x0+L*.62,y,z),r*1.25,r*1.05,mat,24); b.cyl((x0+L*.60,y,z),(x1,y,z),r*.86,r*.78,DARK,24)
    for i in range(rings): x=x0+L*(.08+.86*i/max(1,rings-1)); b.torus((x,y,z),r*(1.24-.34*i/rings),r*.17,LITE if i%2 else TEAM,'x',30,8)
    if tip: b.torus((x1,y,z),r*.80,r*.20,HULL,'x',30,10); b.cyl((x1-.01,y,z),(x1+r*.12,y,z),r*.60,r*.60,GLOW,24)
    b.muzzles.append((x1+r*.2,y,z,r*3))
def body(b,x0,x1,w,z0,z1,y=0,mat=HULL,p=.75,mirror=False,ch=.5,bend=0,n=24,e=.72):
    q=lambda t:max(.015,S(math.pi*t**p)**e); b.loft([(x0+(x1-x0)*t,w*q(t),z0*q(t),z1*q(t),bend*S(math.pi*t)) for t in [i/n for i in range(n+1)]],mat,y,mirror,ch)

# ------------------------------------------------------------ Ionenkreuzer
def ion(f):
    L,W,H=DIM['ion']; h=L/2; k=L**.45
    if f=='u':
        b=fleets.keil('ion',61)
        for sg in (1,-1):
            b.loft([(-h*.55,W*.05,-H*.3,H*.2,sg*W*.62),(-h*.38,W*.11,-H*.5,H*.42,sg*W*.64),(h*.22,W*.11,-H*.5,H*.42,sg*W*.62),(h*.44,W*.03,-H*.2,H*.12,sg*W*.58)],HULL,0,False,.3)
            for x in (-.24,.06): coil(b,h*x,sg*W*.63,H*.42,W*.095,W*.014,6)
            b.box((-h*.1,sg*W*.48,-H*.2),(h*.34,W*.22,H*.36),DARK)
        coil(b,-h*.02,0,H*.62,W*.17,W*.022,8)
    elif f=='d':
        b=fleets.klinge('ion',62)
        for sg in (1,-1):   # Zangen, zwischen denen es knistert
            for i in range(4): x=h*(.30-.26*i); y=sg*W*(.26+.03*i); b.cyl((x,y,H*.2),(x+h*.03,sg*W*.12,H*1.15),H*.17,H*.07,HULL if i%2 else TEAM,10); b.ball((x+h*.03,sg*W*.12,H*1.18),H*.14,GLOW,14)
            b.box((-h*.1,sg*W*.24,H*.1),(h*.9,W*.05,H*.2),DARK)
        for i in range(5): b.torus((h*(.34-.18*i),0,H*.72),W*.07,W*.013,LITE if i%2 else DARK,'x',28,8)
    else:
        b=B2(63); body(b,-h,h*1.0,W*.17,-H*.6,H*.75,0,p=.7)
        for sg in (1,-1):
            for i in range(5):   # Schwingen wie bei einem Rochen
                t=i/5; x=h*(.36-.27*i); sp=W*(.34+.34*S(math.pi*(.25+.55*t))); b.plate([(x,W*.08),(x-h*.10,sp*.72),(x-h*.24,sp),(x-h*.26,sp*.86),(x-h*.21,W*.08)],-H*.14,H*(.34-.03*i),.025*k,HULL,False,.2) if sg>0 else b.plate([(x,-W*.08),(x-h*.10,-sp*.72),(x-h*.24,-sp),(x-h*.26,-sp*.86),(x-h*.21,-W*.08)],-H*.14,H*(.34-.03*i),.025*k,HULL,False,.2)
                b.plate([(x-h*.12,sg*sp*.40),(x-h*.17,sg*sp*.74),(x-h*.225,sg*sp*.74),(x-h*.20,sg*sp*.40)],H*.1,H*(.42-.03*i),.012*k,TEAM if i%2==0 else LITE,False,.2)
                b.pipe([(x-h*.05,sg*W*.12,H*.46),(x-h*.13,sg*sp*.62,H*.36),(x-h*.22,sg*sp*.92,H*.24)],.013*k,GLOW,6)
            b.engine(-h*.86,sg*W*.13,0,H*.32)
        for i in range(3): b.ball((h*(.30-.34*i),0,H*.72),W*(.10-.012*i),DARK,20,.7); b.ball((h*(.30-.34*i),0,H*.84),W*(.066-.008*i),GLOW,18,.8); b.torus((h*(.30-.34*i),0,H*.80),W*(.095-.012*i),W*.014,LITE,'z',30,8)
        b.engine(-h*.92,0,0,H*.42); b.windows(-h*.6,h*.5,H*.3,40,.010,.6,2)
    return b
# ------------------------------------------------------------ Artillerieschiff: um ein Rohr herum gebaut
def siege(f):
    L,W,H=DIM['siege']; h=L/2; k=L**.45; b=B2(70+ord(f)%7)
    if f=='u':
        b.loft([(-h*.96,W*.22,-H*.6,H*.3),(-h*.6,W*.34,-H*.8,H*.42),(-h*.05,W*.28,-H*.7,H*.36),(h*.28,W*.14,-H*.4,H*.2)],DARK); b.greeble(460,-h*.95,h*.2,0,W*.34,.035,.6,((DARK,4),(HULL,2),(LITE,1)))
        for p,q,w0,w1 in ((-.94,-.56,.40,.50),(-.53,-.16,.50,.42),(-.13,.24,.42,.26)):
            b.plate([(h*p,W*.13),(h*q,W*.13),(h*(q-.04),W*w1),(h*p,W*w0)],-H*.4,H*.62,.045,HULL,True,.10); b.plate([(h*(p+.10),W*(w0*.62)),(h*(q-.12),W*(w1*.62)),(h*(q-.14),W*w1*.96),(h*(p+.08),W*w0*.97)],H*.2,H*.66,.02,TEAM,True,.10)
        barrel(b,-h*.42,h*1.0,0,H*.55,W*.105,8)
        for sg in (1,-1): b.box((h*.16,sg*W*.15,H*.20),(h*.62,W*.07,H*.55),HULL,0,.92); b.truss(h*.25,h*.80,sg*W*.13,H*.38,W*.035,.010,8); b.turret(-h*.62,sg*W*.32,H*.60,H*.50,1,2); b.turret(-h*.02,sg*W*.27,H*.56,H*.42,1,2)
        b.box((-h*.68,0,H*.5),(h*.26,W*.26,H*.62),HULL,0,.82); b.box((-h*.545,0,H*.95),(h*.012,W*.17,H*.08),WIN); b.mast(-h*.72,W*.04,H*1.1,H*1.0,.006); b.cyl((-h*.50,0,H*.55),(-h*.36,0,H*.55),W*.17,W*.15,HULL,26)
        for y in (-.24,-.08,.08,.24): b.engine(-h*.92,y*W,-H*.12,H*.36)
    elif f=='d':
        b.loft([(-h*.95,W*.24,-H*.6,H*.4),(-h*.4,W*.30,-H*.8,H*.5),(h*.1,W*.20,-H*.6,H*.36)],DARK); b.greeble(460,-h*.9,h*.1,0,W*.34,.035,.6,((DARK,4),(HULL,2),(LITE,1)))
        for sg in (1,-1):   # zwei Rohre, dazwischen der Ofen
            barrel(b,-h*.50,h*.96,sg*W*.15,H*.42,W*.082,7)
            for i in range(4):
                x=h*(-.72+.26*i); b.plate([(x-h*.10,sg*W*.24),(x+h*.15,sg*W*.24),(x+h*.09,sg*W*(.52-.05*i)),(x-h*.15,sg*W*(.58-.05*i))],-H*.4,H*(.72-.08*i),.04,HULL,False,.12); b.plate([(x-h*.05,sg*W*.36),(x+h*.08,sg*W*.36),(x+h*.05,sg*W*(.48-.05*i)),(x-h*.08,sg*W*(.50-.05*i))],H*.2,H*(.77-.08*i),.015,TEAM if i%2==0 else LITE,False,.12)
            b.engine(-h*.92,sg*W*.34,0,H*.44); b.turret(-h*.30,sg*W*.40,H*.62,H*.46,1,2)
        b.plate([(-h*.90,0),(-h*.90,W*.14),(-h*.30,W*.10),(-h*.12,0)],H*.4,H*1.0,.05); b.box((-h*.34,0,H*.95),(h*.02,W*.12,H*.08),WIN)
        for i in range(4): b.cyl((-h*(.80-.12*i),0,H*.9),(-h*(.82-.12*i),0,H*1.35),W*.045,W*.036,HULL,14); b.cyl((-h*(.82-.12*i),0,H*1.34),(-h*(.82-.12*i),0,H*1.37),W*.03,W*.03,GLOW,12)
        b.engine(-h*.92,0,-H*.1,H*.5)
    else:
        for sg in (1,-1):   # offene Stimmgabel, der Strahl entsteht dazwischen
            body(b,-h*.75,h*1.0,W*.13,-H*.5,H*.62,sg*W*.24,p=.62,bend=0); body(b,-h*.40,h*.80,W*.045,0,H*.82,sg*W*.25,TEAM,p=.6)
            b.pipe([(h*(-.35+1.25*t),sg*W*(.12+.02*S(math.pi*t)),H*.12) for t in [i/12 for i in range(13)]],.016,GLOW,6)
            b.plate([(-h*.10,sg*W*.30),(-h*.50,sg*W*.60),(-h*.95,sg*W*.62),(-h*.70,sg*W*.34),(-h*.60,sg*W*.22)],-H*.2,H*.28,.05,HULL,False,.15); b.engine(-h*.70,sg*W*.24,0,H*.42)
            for x in (.42,.05): b.ball((h*x,sg*W*.36,H*.35),H*.24,DARK,16,.8); b.cyl((h*x,sg*W*.36,H*.44),(h*x+H*1.2,sg*W*.36,H*.48),H*.06,H*.035,LITE,8)
        for i in range(6): x=h*(-.30+.20*i); b.torus((x,0,H*.12),W*(.150-.010*i),W*.018,LITE if i%2 else DARK,'x',30,8)
        body(b,-h*.95,-h*.10,W*.16,-H*.6,H*.95,0,p=.8); b.ball((-h*.30,0,H*.55),W*.105,GLOW,24,.8); b.torus((-h*.30,0,H*.60),W*.13,W*.02,LITE,'z',36,8); b.engine(-h*.88,0,0,H*.5); b.windows(-h*.7,h*.6,H*.3,46,.011,.6,2); b.muzzles.append((h*.98,0,H*.12))
    return b
# ------------------------------------------------------------ Megaschiff
def titan(f):
    L,W,H=DIM['titan']; h=L/2; k=L**.45
    if f=='u':
        b=fleets.keil('titan',81)
        barrel(b,-h*.02,h*1.05,0,H*.34,W*.060,9)
        for sg in (1,-1):
            y=sg*W*.80   # Seitenrümpfe, jeder so groß wie ein Schlachtschiff
            b.loft([(-h*.90,W*.07,-H*.40,H*.30,y),(-h*.78,W*.15,-H*.60,H*.62,y),(-h*.10,W*.16,-H*.60,H*.60,y),(h*.22,W*.12,-H*.45,H*.44,y),(h*.44,W*.035,-H*.15,H*.10,y)],HULL,0,False,.3)
            for x0,x1,z in ((-.76,-.50,.80),(-.46,-.18,.78),(-.14,.12,.72)): b.plate([(h*x0,y-W*.10),(h*x1,y-W*.10),(h*(x1-.02),y+W*.10),(h*(x0+.02),y+W*.10)],H*.4,H*z,.05,HULL,False); b.box((h*(x0+x1)/2,y+sg*W*.055,H*z-.01),(h*.13,W*.06,H*.05),TEAM)
            for x,z in ((-.68,.80),(-.40,.78),(-.24,.78),(.02,.72)): b.turret(h*x,y,H*z,H*.60,1,3)
            for x in (-.70,-.42,-.12): b.box((h*x,sg*W*.62,-H*.30),(h*.11,W*.26,H*.60),DARK); b.box((h*x,sg*W*.62,H*.28),(h*.07,W*.24,H*.10),LITE); b.truss(h*(x-.05),h*(x+.05),sg*W*.62,H*.44,W*.03,.012,5)
            for q in (-.05,.05): b.engine(-h*.90,y+W*q,-H*.05,H*.28)
            b.rim([(-h*.80,abs(y)+W*.152),(h*.10,abs(y)+W*.145)],H*.12,.055,.020,.75,WIN,sg>0); b.rim([(-h*.80,abs(y)+W*.152),(h*.10,abs(y)+W*.145)],-H*.12,.055,.020,.6,WIN,sg>0)
            for j in range(6): b.box((-h*(.36-.075*j),sg*W*.40,H*.50),(h*.05,W*.13,H*.10),DARK); b.box((-h*(.36-.075*j)+h*.024,sg*W*.40,H*.56),(h*.006,W*.11,H*.05),GLOW)   # Hangartore
        for i,(R,z) in enumerate(((.17,.80),(.13,1.05),(.09,1.30))): b.cyl((-h*.56,0,H*z),(-h*.56,0,H*(z+.26)),W*R,W*R*.86,HULL,30); b.torus((-h*.56,0,H*(z+.16)),W*R*.95,W*.012,WIN if i!=1 else TEAM,'z',48,6)
        b.ball((-h*.56,0,H*1.62),W*.055,GLOW,22,.8)
        for q in (.6,2.5,3.8,5.6): b.mast(-h*.56+C(q)*W*.07,S(q)*W*.07,H*1.5,H*.7,.010)
        for x in (.18,.34,.50): 
            for sg in (1,-1): b.turret(h*x,sg*W*.17,H*.48,H*.46,1,2)
        b.greeble(500,-h*.85,h*.30,W*.12,W*.46,.06,.35,((HULL,4),(LITE,1),(DARK,2)),.8,HULL)
    elif f=='d':
        b=fleets.klinge('titan',82)
        for lay,(x0,wx,sc,zz) in enumerate(((-.94,.66,1.0,.62),(-.98,1.02,.82,.50))):   # zwei weitere Klingenpaare
            n=9
            for i in range(n):
                t0,t1=i/n+.007,(i+1)/n-.007; g=lambda t:(h*(x0+1.62*sc*t),W*(wx+.26*S(min(1,t*1.1)*math.pi*.62)-(.16+.2*lay)*t)); wd=lambda t:W*(.105*(1-t)**.5+.008); p,q=g(t0),g(t1); z=H*(zz*(1-t0)**.5+.08)
                b.plate([(p[0],p[1]-wd(t0)),(q[0],q[1]-wd(t1)),(q[0]+h*.02,q[1]+wd(t1)*.4),(p[0]+h*.02,p[1]+wd(t0)*.4)],-H*.34,z,.045,HULL,True,.2)
                if i in (1,3,6): b.plate([(p[0]+h*.02,p[1]-wd(t0)*.6),(q[0]-h*.02,q[1]-wd(t1)*.6),(q[0]-h*.02,q[1]-wd(t1)*.1),(p[0]+h*.02,p[1]-wd(t0)*.1)],0,z+.03,.02,TEAM,True,.2)
                if i in (2,4,5) :
                    for sg in (1,-1): b.turret(p[0]+h*.04,sg*p[1],z-.02,H*.50,1,3 if lay==0 else 2)
            for x in (-.62,-.24,.10):
                for sg in (1,-1): b.box((h*(x-.04*lay),sg*W*(.50+.36*lay),-H*.26),(h*.07,W*.40,H*.40),DARK,sg*.12)
            for sg in (1,-1): b.engine(h*(x0+.03),sg*W*(wx+.01),0,H*(.36-.06*lay))
        b.cyl((-h*.42,0,H*.5),(-h*.42,0,H*1.10),W*.20,W*.15,HULL,32); b.torus((-h*.42,0,H*1.10),W*.145,W*.022,TEAM,'z',44,8); b.ball((-h*.42,0,H*1.10),W*.115,GLOW,28,.7)   # Hochofen
        for i in range(6): q=i*math.tau/6+.3; b.cyl((-h*.42+C(q)*W*.21,S(q)*W*.21,H*.4),(-h*.42+C(q)*W*.13,S(q)*W*.13,H*1.45),W*.030,W*.014,HULL if i%2 else ACC,10)
        for sg in (1,-1): barrel(b,-h*.18,h*.98,sg*W*.075,H*.46,W*.042,8)
        b.plate([(-h*.90,0),(-h*.90,W*.12),(-h*.62,W*.13),(-h*.58,0)],H*.5,H*1.25,.06); b.box((-h*.64,0,H*1.18),(h*.012,W*.13,H*.07),WIN); b.greeble(420,-h*.9,h*.2,0,W*.30,.06,.4,((HULL,4),(DARK,2),(ACC,1)),.8)
    else:
        b=fleets.gleiter('titan',83)
        for sg in (1,-1):
            body(b,-h*.92,h*.52,W*.15,-H*.5,H*.70,sg*W*.70,p=.68); body(b,-h*.62,h*.40,W*.055,0,H*.90,sg*W*.70,TEAM,p=.62); b.engine(-h*.84,sg*W*.70,0,H*.36)
            body(b,-h*.98,h*.10,W*.09,-H*.35,H*.46,sg*W*1.02,p=.7); b.engine(-h*.92,sg*W*1.02,0,H*.24)
            b.plate([(h*.16,sg*W*.24),(-h*.06,sg*W*.64),(-h*.52,sg*W*.64),(-h*.42,sg*W*.24)],-H*.14,H*.30,.05,HULL,False); b.plate([(-h*.24,sg*W*.76),(-h*.44,sg*W*.98),(-h*.78,sg*W*.98),(-h*.64,sg*W*.76)],-H*.12,H*.24,.05,HULL,False)
            for x in (.22,.02,-.20,-.42): b.ball((h*x,sg*W*.70,H*.62),H*.24,DARK,18,.8); b.cyl((h*x,sg*W*.70,H*.72),(h*x+H*1.1,sg*W*.70,H*.76),H*.055,H*.035,LITE,8)
            b.pipe([(h*(.46-1.25*t),sg*W*(.70+.10*S(math.pi*t)),H*(.10+.42*S(math.pi*t))) for t in [i/16 for i in range(17)]],.022,GLOW,6)
        R=W*.30   # Kern im Blütenkranz
        for lay,(n,r0,r1,w,z) in enumerate(((10,.10,.42,.11,.72),(8,.08,.28,.085,1.0))):
            for i in range(n):
                q=i*math.tau/n+lay*.3; c,s=C(q),S(q); T=lambda p:(-h*.16+p[0]*c-p[1]*s,p[0]*s+p[1]*c); P=[(W*(r0+(r1-r0)*u),W*w*v) for u,v in ((0,.4),(.35,1),(.7,.75),(1,.04))]; P=P+[(x,-y) for x,y in P[::-1]]; b.plate([T(p) for p in P],H*(z-.4),H*z,.03,HULL if i%2 or lay else TEAM,False)
        b.ball((-h*.16,0,H*1.06),W*.090,GLOW,28,.9); b.torus((-h*.16,0,H*1.02),W*.12,W*.020,LITE,'z',44,8)
        for i in range(5): b.torus((h*(.42+.12*i),0,H*.10),W*(.135-.018*i),W*.016,LITE if i%2 else DARK,'x',34,8)
        b.windows(-h*.7,h*.5,H*.35,120,.014,.6,3)
    return b
def build(f,kind): return {'ion':ion,'siege':siege,'titan':titan}[kind](f)
