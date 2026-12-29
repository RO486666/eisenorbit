# Fünf Paare von Schiffsfamilien. Bug zeigt nach +X. Jede Funktion: (kind, seed) -> B2
from kit import *

def fighter(style,seed=1):
    b=B2(seed)
    if style in('keil','monolith'):
        b.plate([(.17,0),(-.02,.05),(-.12,.035),(-.12,0)],-.012,.020,.010); b.plate([(-.01,.045),(-.13,.13),(-.13,.10),(-.09,.04)],-.006,.008,.003,TEAM); b.box((.03,0,.018),(.05,.02,.012),WIN,0,.6); b.engine(-.11,.022,0,.013); b.engine(-.11,-.022,0,.013)
    elif style in('geruest','geruest2'):
        b.cyl((.10,0,0),(-.06,0,0),.022,.028,HULL,12); b.cyl((.16,0,0),(.10,0,0),.006,.022,LITE,12); b.box((-.02,0,-.004),(.05,.20,.006),TEAM); b.box((-.02,0,-.03),(.012,.012,.07),DARK); b.bell(-.06,0,0,.026)
    elif style in('gleiter','rochen'):
        b.loft([(-.10,.012,-.010,.012),(-.02,.030,-.014,.022),(.06,.022,-.010,.016),(.17,.003,-.002,.003)],HULL,0,False,.6); b.plate([(.02,.02),(-.05,.14),(-.13,.15),(-.08,.02)],-.004,.006,.003,TEAM); b.engine(-.09,0,0,.018)
    else:
        b.loft([(-.12,.022,-.018,.018),(-.03,.034,-.022,.028),(.08,.024,-.016,.020),(.13,.012,-.006,.008)],HULL,0,False,.2); b.box((-.03,0,-.004),(.07,.21,.010),TEAM); b.box((.03,0,.018),(.04,.022,.016),WIN,0,.6)
        for y in (.05,-.05): b.engine(-.09,y,0,.016)
    return b

# ---------------------------------------------------------------- 1 Kinofilm: Speere mit gespaltenem Bug, glatte Panzerplatten
def keil(kind,seed=3):
    if kind=='fighter': return fighter('keil')
    b=B2(seed); L,W,H=DIM[kind]; h=L/2; r=RANK[kind]; k=L**.45
    if kind=='carrier': W*=.92
    b.loft([(-h*.95,W*.30,-H*.6,H*.22),(-h*.3,W*.34,-H*.7,H*.30),(h*.45,W*.20,-H*.5,H*.20),(h*.80,W*.10,-H*.3,H*.08)],DARK)
    b.greeble(int(300*L),-h*.95,h*.8,0,W*.36,.028*k,.6,((DARK,4),(HULL,2),(LITE,1)))
    # Panzer in vier Schüssen je Seite, vorn zu zwei Zinken gezogen
    out=lambda x:W*(.50 if x<-.35 else .50-.13*(x+.35)/.75 if x<.4 else .37-.24*(x-.4)/.62)
    cuts=[-.93,-.52,-.12,.26,1.02] if r>=2 else [-.93,-.25,1.02]
    for i,(p,q) in enumerate(zip(cuts,cuts[1:])):
        p+=.012;q-=.012; last=i==len(cuts)-2; inn=W*(.115 if not last else .085); sk=.05
        o=[(h*p,inn),(h*(q-(.0 if last else sk*0)),inn if not last else W*.075),(h*(q-(.10 if last else sk)),out(q)),(h*(p+.02 if last else p-sk*.0),out(p))]
        if i==0: o=[(h*p,inn),(h*q,inn),(h*(q-sk),out(q)),(h*(p+.10),out(p)),(h*p,W*.36)]
        b.plate(o,-H*.30,H*(.46 if i<2 else .42 if i==2 else .34),.030*k,HULL,True,.10)
        # zweite Lage, kleiner und höher
        c=[(h*(p+.03),inn+W*.035),(h*(q-.06),inn+W*.035),(h*(q-.06-sk*.6),out(q)*.72),(h*(p+.05),out(p)*.74)]
        if r>=2 or i==0: b.plate(c,H*.2,H*(.62 if i<2 else .52 if i==2 else .40),.022*k,HULL,True,.10)
        if i in (0,2) or (r<2 and i==1):
            m=.5*(p+q); ww=.045; b.plate([(h*(m-ww),out(m)*.70),(h*(m+ww*1.6),out(m)*.70),(h*(m+ww*.6),out(m)*.985),(h*(m-ww*2),out(m)*.985)],H*.1,H*(.475 if i==0 else .435 if i==2 else .37),.02*k,TEAM,True,.10)
    b.plate([(-h*.90,0),(-h*.18,0),(-h*.26,W*.12),(-h*.80,W*.16),(-h*.90,W*.10)],H*.2,H*.84,.028*k)
    b.plate([(-h*.74,0),(-h*.34,0),(-h*.40,W*.07),(-h*.70,W*.09)],H*.7,H*1.10,.025*k)
    b.box((-h*.36,0,H*.90),(h*.05,W*.10,H*.07),WIN); b.box((-h*.40,0,H*1.08),(h*.10,W*.20,H*.10),HULL,0,.75); b.box((-h*.345,0,H*1.11),(h*.012,W*.13,H*.035),WIN)
    for y,q in ((W*.04,.5),(-W*.05,.36),(0,.72)): b.mast(-h*.55,y,H*1.05,H*q*1.6,.0035*k)
    # Spinalkanone zwischen den Zinken
    if r>=2: b.cyl((h*.30,0,H*.02),(h*.93,0,H*.02),W*.035,W*.028,LITE,14); b.torus((h*.93,0,H*.02),W*.034,W*.010,DARK); b.cyl((h*.94,0,H*.02),(h*.945,0,H*.02),W*.024,W*.024,GLOW,12); b.muzzles.append((h*.95,0,H*.02))
    for i in range({0:1,1:2,2:2,3:3,4:2,5:4}[r]): x=.10+(-.17*i if r>=3 else -.24*i)+(.10 if r==5 else 0); (b.turret(h*x,0,H*(.30 if x>-.15 else .84),H*.74,1,3 if r==5 else 2) if x>-.16 else [b.turret(h*(x+.05),sg*W*.30,H*.60,H*.5,1,2) for sg in (1,-1)])
    if r>=3:
        for x in (-.72,.18): 
            for sg in (1,-1): b.turret(h*x,sg*W*.34,H*.50,H*.42,1,2)
    # Gondeln
    if r>=2:
        for sg in (1,-1): b.loft([(-h*1.02,W*.050,-H*.34,H*.16,sg*W*.52),(-h*.90,W*.075,-H*.42,H*.26,sg*W*.53),(-h*.45,W*.060,-H*.36,H*.20,sg*W*.53),(-h*.30,W*.02,-H*.12,H*.04,sg*W*.52)],HULL,0,False,.4); b.engine(-h*.98,sg*W*.52,-H*.09,H*.24)
    m={0:1,1:2,2:2,3:3,4:3,5:4}[r]
    for i in range(m): b.engine(-h*.92,(i-(m-1)/2)*W*.50/max(1,m-1) if m>1 else 0,-H*.18,H*(.48 if m<3 else .36))
    if kind=='carrier':
        for i in range(7): b.box((-h*.1+i*h*.12,0,H*.31),(h*.012,W*.18,.006),GLOW)
    b.windows(-h*.80,-h*.24,H*.70,int(18*L),.0055*k,.7,2); b.windows(-h*.85,h*.5,-H*.02,int(24*L),.0055*k,.55,2)
    b.greeble(int(60*L),-h*.85,h*.7,W*.05,W*.48,.030*k,.16,((HULL,3),(LITE,1),(DARK,1)),.8,HULL)
    if r>=2: b.text({2:'214',3:'107',4:'032',5:'001'}[r],-h*.05,W*.255,H*(.62-.02)+.0045,H*.50,LITE)
    return b
def klinge(kind,seed=7):
    """Gegner 1: Halbmonde, nach vorn gezogene Hörner, Rückgrat."""
    if kind=='fighter': return fighter('monolith')
    b=B2(seed); L,W,H=DIM[kind]; W*=1.28; h=L/2; r=RANK[kind]; k=L**.45
    b.loft([(-h*.90,W*.10,-H*.5,H*.3),(-h*.5,W*.17,-H*.7,H*.5),(h*.1,W*.12,-H*.6,H*.42),(h*.62,W*.035,-H*.2,H*.1)],DARK,0,False,.4)
    b.greeble(int(200*L),-h*.9,h*.6,0,W*.18,.028*k,.6,((DARK,4),(HULL,2),(LITE,1)))
    n=9; pts=lambda t,o:(h*(-.86+1.92*t**.92),W*(.17+o+.33*math.sin(min(1,t*1.15)*math.pi*.62)**.8*(1-.42*max(0,t-.55)/.45)))
    for i in range(n):
        t0,t1=i/n+.006,(i+1)/n-.006; wd=lambda t:W*(.155*(1-t)**.55+.004); a,c=pts(t0,0),pts(t1,0)
        b.plate([(a[0],a[1]-wd(t0)),(c[0],c[1]-wd(t1)),(c[0]+h*.02,c[1]+wd(t1)*.35),(a[0]+h*.02,a[1]+wd(t0)*.35)],-H*.32*(1-t0*.7),H*(.50*(1-t0)**.5+.03),.024*k*(1-t0*.6),HULL,True,.25)
        if i in (1,2,5,6): b.plate([(a[0]+h*.02,a[1]-wd(t0)*.62),(c[0]-h*.02,c[1]-wd(t1)*.62),(c[0]-h*.02,c[1]-wd(t1)*.12),(a[0]+h*.02,a[1]-wd(t0)*.12)],0,H*(.50*(1-t0)**.5+.03)+.012*k,.010*k,TEAM,True,.25)
    b.plate([(-h*.84,0),(h*.30,0),(h*.20,W*.05),(-h*.30,W*.11),(-h*.70,W*.13),(-h*.84,W*.06)],H*.2,H*.80,.035*k)
    b.plate([(-h*.70,0),(-h*.20,0),(-h*.30,W*.055),(-h*.62,W*.075)],H*.6,H*1.18,.03*k); b.box((-h*.24,0,H*.98),(h*.03,W*.05,H*.05),WIN)
    for x in (-.50,-.18,.12):
        b.box((h*x,0,-H*.12),(h*.07,W*.62,H*.26),DARK,0,.9)
    for i in range({0:1,1:1,2:2,3:2,4:2,5:3}[r]): b.turret(h*(.16-.20*i),0,H*(.80 if i else .74),H*.70,1,2)
    if r>=3:
        for t in (.28,.50,.72):
            for sg in (1,-1): a=pts(t,0); b.turret(a[0],sg*(a[1]-W*.02),H*(.50*(1-t)**.5-.02),H*.42,1,2)
    b.muzzles+= [(h*1.02,W*.30,0),(h*1.02,-W*.30,0)]
    m=3 if r>=2 else 1
    for i in range(m): b.engine(-h*.84,(i-(m-1)/2)*W*.13,-H*.05,H*(.46 if m==3 else .6))
    if r>=1:
        for sg in (1,-1): b.engine(-h*.80,sg*W*.24,0,H*.30)
    b.windows(-h*.72,h*.1,H*.60,int(18*L),.0055*k,.7,2)
    return b

# ---------------------------------------------------------------- 2 Raumfahrt: Gerüst, Tanks, Radiatoren, Raketendüsen
def geruest(kind,seed=5):
    if kind=='fighter': return fighter('geruest')
    b=B2(seed); L,W,H=DIM[kind]; h=L/2; r=RANK[kind]; k=L**.45; R=H*.62
    b.cyl((-h*.55,0,0),(h*.30,0,0),R*.42,R*.42,DARK,16); b.truss(-h*.58,h*.32,0,0,R*.62,.0045*k,int(10+4*L))
    # Bugmodul: Panzerkappe, Zylinder, Ringe
    b.cyl((h*.28,0,0),(h*.74,0,0),R*1.02,R*1.02,HULL,28); b.cyl((h*.74,0,0),(h*.93,0,0),R*1.02,R*.62,HULL,28); b.cyl((h*.93,0,0),(h*.99,0,0),R*.62,R*.30,DARK,28)
    for x in (.30,.44,.58,.72): b.torus((h*x,0,0),R*1.03,R*.05,DARK,'x',32,8)
    for a in range(12): t=a*math.tau/12; b.box((h*.51,math.cos(t)*R*1.02,math.sin(t)*R*1.02-.01*k),(h*.10,R*.16,.02*k),LITE if a%3 else TEAM)
    b.box((h*.36,0,R*.98),(h*.10,R*.7,R*.30),HULL,0,.85); b.box((h*.415,0,R*1.12),(h*.008,R*.55,R*.10),WIN)
    # Tanks
    nt={0:1,1:2,2:2,3:3,4:3,5:4}[r]
    for i in range(nt):
        x=-h*.40+i*h*.62/max(1,nt-1)*.92 if nt>1 else -h*.15
        for sg in (1,-1):
            y=sg*R*1.42
            if i%2==0: b.ball((x,y,0),R*.78,HULL,24); b.torus((x,y,0),R*.79,R*.04,TEAM,'x',28,6)
            else: b.cyl((x-h*.09,y,0),(x+h*.09,y,0),R*.62,R*.62,HULL,20); b.ball((x-h*.09,y,0),R*.62,HULL,20); b.ball((x+h*.09,y,0),R*.62,HULL,20); b.torus((x,y,0),R*.63,R*.05,LITE,'x',24,6)
            b.box((x,sg*R*.72,-R*.1),(R*.3,R*.5,R*.2),DARK)
    # Radiatoren
    if r>=1:
        for sg in (1,-1):
            for j in range(2 if r<3 else 3):
                x=-h*(.62-.16*j*1.0); w0=R*.7; w1=W*(.62+.10*(j==0)); n=7
                for q in range(n): y0=w0+(w1-w0)*q/n; b.box((x,sg*(y0+(w1-w0)/n*.46),0),(h*.125,(w1-w0)/n*.86,.006*k),LITE if q%2==0 else HULL)
                b.cyl((x,sg*R*.5,0),(x,sg*w1,0),.006*k,.006*k,DARK,8)
    if r>=3:   # Drehring
        b.torus((h*.10,0,0),R*1.95,R*.24,HULL,'x',56,12); b.torus((h*.10,0,0),R*2.16,R*.06,WIN,'x',56,6)
        for a in range(6): t=a*math.tau/6; b.cyl((h*.10,0,0),(h*.10,math.cos(t)*R*1.9,math.sin(t)*R*1.9),R*.09,R*.07,DARK,8)
    # Heck
    b.cyl((-h*.58,0,0),(-h*.72,0,0),R*.8,R*1.1,HULL,28); b.cyl((-h*.72,0,0),(-h*.80,0,0),R*1.1,R*1.1,DARK,28)
    if r<2: b.bell(-h*.78,0,0,R*.80)
    else:
        m=4 if r<5 else 5
        for i in range(m): t=i*math.tau/m+math.pi/4; b.bell(-h*.78,math.cos(t)*R*.72,math.sin(t)*R*.72,R*.50)
    # Bewaffnung: lange Schienenkanonen, PDC-Kuppeln
    for sg in ((1,-1) if r>=2 else (1,)):
        y=sg*R*.42 if r>=2 else 0; b.box((h*.60,y,R*.98),(h*.16,R*.34,R*.34),DARK,0,.9); b.cyl((h*.64,y,R*1.20),(h*1.02,y,R*1.20),R*.07,R*.055,LITE,10); b.muzzles.append((h*1.03,y,R*1.2))
    for i in range(2+r):
        x=h*(.70-.22*i); 
        for sg in (1,-1): b.ball((x,sg*R*.80,R*(.76 if x>h*.28 else .7)),R*.20,DARK,12); b.cyl((x,sg*R*.8,R*.8),(x+R*.6,sg*R*1.0,R*.95),R*.04,R*.04,LITE,6)
    b.cyl((-h*.2,0,R*.6),(-h*.2,0,R*1.5),.006*k,.006*k,DARK,6); b.cyl((-h*.2,0,R*1.45),(-h*.17,0,R*1.62),R*.06,R*.46,LITE,20)
    b.greeble(int(90*L),-h*.7,h*.25,0,R*.6,.018*k,.6,((DARK,3),(HULL,1),(LITE,2)),.5); b.greeble(int(26*L),h*.3,h*.72,0,R*.7,.022*k,.25,((HULL,4),(DARK,1)),.75)
    if r>=2: b.text({2:'DD 14',3:'CA 07',4:'CV 02',5:'BB 01'}[r],h*.52,0,R*1.045,R*.42,DARK)
    return b
def geruest2(kind,seed=9):
    """Gegner 2: kantige Frachtriegel mit Panzerbug, Reaktorkugel und langen Auslegern."""
    if kind=='fighter': return fighter('geruest2')
    b=B2(seed); L,W,H=DIM[kind]; h=L/2; r=RANK[kind]; k=L**.45; R=H*.60
    b.plate([(h*1.0,0),(h*.94,W*.20),(h*.70,W*.30),(h*.62,W*.26),(h*.62,0)],-R*1.1,R*1.0,.04*k,TEAM); b.plate([(h*.90,0),(h*.84,W*.12),(h*.70,W*.18),(h*.66,0)],R*.8,R*1.25,.03*k,HULL)
    b.box((h*.12,0,-R*.5),(h*1.0,R*.9,R*.9),DARK); b.truss(-h*.42,h*.62,0,R*.25,R*.5,.0045*k,int(9+3*L))
    n={0:2,1:3,2:3,3:4,4:5,5:5}[r]
    for i in range(n):
        x=h*(.50-.90*i/n)
        for sg in (1,-1):
            for lv in range(1 if r<3 else 2): b.box((x,sg*R*(1.0+.0*lv),-R*.75+lv*R*.82),(h*.80/n,R*.95,R*.76),HULL if (i+lv)%3 else ACC,0,.97)
            if r>=3 and i%2==0: b.box((x,sg*R*1.95,-R*.55),(h*.62/n,R*.8,R*.72),HULL,0,.96)
    b.ball((-h*.50,0,R*.1),R*1.35,HULL,28); b.torus((-h*.50,0,R*.1),R*1.38,R*.08,DARK,'z',36,8); b.torus((-h*.50,0,R*.1),R*1.30,R*.07,TEAM,'x',36,8)
    b.cyl((-h*.60,0,0),(-h*.80,0,0),R*1.0,R*1.25,DARK,8); b.bell(-h*.78,0,0,R*(1.0 if r<3 else .8))
    if r>=2:
        for sg in (1,-1):
            b.box((-h*.62,sg*W*.24,-R*.12),(h*.10,W*.36,R*.24),DARK); b.cyl((-h*.52,sg*W*.42,0),(-h*.80,sg*W*.42,0),R*.45,R*.55,HULL,16); b.ball((-h*.52,sg*W*.42,0),R*.45,TEAM,16); b.bell(-h*.79,sg*W*.42,0,R*.44)
            for q in range(5): b.box((-h*.30-q*h*.055,sg*(R*1.5+W*.18),0),(h*.045,W*.36,.006*k),LITE)
    for i in range(1+r):
        x=h*(.44-.20*i); b.box((x,0,R*.70),(R*.7,R*.7,R*.3),DARK,0,.85); b.cyl((x,0,R*.95),(x+R*2.4,0,R*1.05),R*.08,R*.06,LITE,10); b.muzzles.append((x+R*2.4,0,R*1.05))
    b.box((-h*.24,0,R*.7),(h*.10,R*.6,R*1.0),HULL,0,.8); b.box((-h*.195,0,R*1.35),(h*.008,R*.42,R*.14),WIN); b.mast(-h*.27,0,R*1.6,R*2,.004*k)
    b.greeble(int(120*L),-h*.8,h*.62,0,W*.30,.018*k,.5,((DARK,2),(HULL,2),(LITE,1)),.6)
    b.windows(-h*.3,h*.5,-R*.2,int(14*L),.0055*k,.4,1)
    return b

# ---------------------------------------------------------------- 3 Nebelsturm: fließende Rümpfe
def gleiter(kind,seed=4):
    if kind=='fighter': return fighter('gleiter')
    b=B2(seed); L,W,H=DIM[kind]; h=L/2; r=RANK[kind]; k=L**.45; n=22
    def body(x0,x1,w,z0,z1,y=0,mat=HULL,p=.75,mirror=False,ch=.5,bend=0):
        s=[]
        for i in range(n+1):
            t=i/n; q=max(.015,math.sin(math.pi*t**p)**.72); s.append((h*(x0+(x1-x0)*t),W*w*q,H*z0*q,H*z1*q,W*bend*math.sin(math.pi*t)))
        b.loft(s,mat,W*y,mirror,ch)
    body(-1.0,1.06,.20,-.70,.80,p=.72); body(-.80,.55,.11,.40,1.12,p=.70)
    body(-1.02,.62,.13,-.44,.46,.27,p=.70,mirror=True,bend=.10); body(-.70,.92,.045,-.20,.30,.24,TEAM,p=.8,mirror=True,bend=.16)
    # Flügel
    b.plate([(h*.35,W*.12),(-h*.10,W*.34),(-h*.62,W*.62),(-h*.88,W*.66),(-h*.62,W*.42),(-h*.55,W*.12)],-H*.12,H*.14,.03*k,HULL,True,.18)
    b.plate([(-h*.02,W*.33),(-h*.60,W*.615),(-h*.80,W*.645),(-h*.60,W*.56),(-h*.10,W*.30)],0,H*.17,.012*k,TEAM,True,.18)
    if r>=3: b.plate([(-h*.35,W*.05),(-h*.78,W*.30),(-h*1.02,W*.34),(-h*.80,W*.05)],H*.45,H*.62,.03*k,HULL,True,-.35)
    # Leuchtadern
    for sg in (1,-1):
        p=[(h*(.86-1.6*t),sg*W*(.075+.115*math.sin(math.pi*t)),H*(.10+.50*math.sin(math.pi*min(1,t*1.05+.03)))) for t in [i/16 for i in range(17)]]; b.pipe(p,.0065*k,GLOW,6)
    b.ball((h*.16,0,H*.72),W*.075,WIN,20,.8); b.ball((h*.16,0,H*.68),W*.09,DARK,20,.7)
    for i in range({0:1,1:2,2:2,3:3,4:2,5:4}[r]):
        x=.42-.26*i
        for sg in (1,-1): b.ball((h*x,sg*W*.24,H*(.40 if x<.4 else .28)),H*.24,DARK,16,.8); b.cyl((h*x,sg*W*.24,H*.48),(h*x+H*1.0,sg*W*.24,H*.52),H*.05,H*.03,LITE,8); b.muzzles.append((h*x+H,sg*W*.24,H*.5))
    b.engine(-h*.92,0,0,H*.50)
    for sg in (1,-1): b.engine(-h*.93,sg*W*.28,0,H*.36)
    if r==5:
        for sg in (1,-1): b.engine(-h*.80,sg*W*.60,0,H*.2)
    b.windows(-h*.6,h*.4,H*.18,int(22*L),.0055*k,.6,2); b.windows(-h*.45,h*.2,H*.75,int(12*L),.005*k,.7,1)
    return b
def rochen(kind,seed=6):
    """Gegner 3: Rochen mit Rippen und Glutspalten."""
    if kind=='fighter': return fighter('rochen')
    b=B2(seed); L,W,H=DIM[kind]; W*=1.35; h=L/2; r=RANK[kind]; k=L**.45
    b.loft([(h*(-.95+1.9*t),W*max(.01,.14*math.sin(math.pi*t**.6)**.8),-H*.6*max(.03,math.sin(math.pi*t**.6)),H*.95*max(.03,math.sin(math.pi*t**.62))) for t in [i/20 for i in range(21)]],HULL,0,False,.55)
    n=8
    for i in range(n):   # Rippen, dazwischen Glut
        t=i/n; x0=h*(.52-1.25*t); sp=W*(.20+.36*math.sin(math.pi*(.18+.62*t))); sw=h*.30
        b.plate([(x0,W*.05),(x0-sw*.55,sp),(x0-sw*1.05,sp*1.06),(x0-h*.135,W*.05)],-H*.18,H*(.50-.12*abs(t-.4)),.024*k,HULL,True,.42)
    b.plate([(h*.40,W*.04),(-h*.10,W*.36),(-h*.80,W*.40),(-h*.80,W*.04)],-H*.16,H*.08,.01,GLOW,True,.30); b.plate([(h*.46,W*.04),(-h*.10,W*.42),(-h*.86,W*.46),(-h*.86,W*.04)],-H*.30,-H*.02,.01,DARK,True,.30)
    for sg in (1,-1):   # Fangzähne und Schwanz
        for j in range(8):
            t=j/8; u=(j+1)/8; f=lambda t:(h*(.45+.62*t),sg*W*(.12+.13*math.sin(math.pi*t*.85)),H*.05)
            b.cyl(f(t),f(u),H*.24*(1-t)+.004,H*.24*(1-u)+.003,TEAM if j<2 else HULL,12)
    for j in range(10): t=j/10; b.cyl((-h*(.85+.40*t),0,H*(.1+.2*t)),(-h*(.85+.40*(t+.1)),0,H*(.1+.2*(t+.1))),H*.26*(1-t),H*.26*(1-t-.09),HULL if j%3 else TEAM,12)
    for x in (.30,.05,-.20,-.45): b.box((h*x,0,H*.86),(h*.07,W*.05,H*.22),TEAM,0,.3)
    b.ball((h*.44,W*.055,H*.45),H*.10,WIN,12); b.ball((h*.44,-W*.055,H*.45),H*.10,WIN,12)
    for i in range({0:1,1:1,2:2,3:2,4:2,5:3}[r]):
        for sg in (1,-1): x=h*(.05-.25*i); b.ball((x,sg*W*.26,H*.34),H*.24,DARK,14,.8); b.cyl((x,sg*W*.26,H*.42),(x+H*1.0,sg*W*.26,H*.45),H*.06,H*.03,LITE,8); b.muzzles.append((x+H,sg*W*.26,H*.45))
    for y in (.09,-.09)+((.24,-.24) if r>=2 else ()): b.engine(-h*.84,y*W,0,H*(.36 if abs(y)<.2 else .26))
    return b

# ---------------------------------------------------------------- 4 Stahl und Rost: Schlachtschiffe des Weltalls
def dampfer(kind,seed=8):
    if kind=='fighter': return fighter('dampfer')
    b=B2(seed); L,W,H=DIM[kind]; h=L/2; r=RANK[kind]; k=L**.45; H*=1.05
    b.loft([(-h*.98,W*.22,-H*.8,H*.28),(-h*.86,W*.36,-H*.9,H*.34),(-h*.3,W*.42,-H*.95,H*.34),(h*.30,W*.38,-H*.9,H*.34),(h*.72,W*.22,-H*.7,H*.38),(h*.98,W*.05,-H*.3,H*.42),(h*1.06,W*.012,H*.0,H*.40)],HULL,0,False,.12)
    b.loft([(-h*.80,W*.10,-H*.55,H*.12,W*.38),(-h*.60,W*.13,-H*.6,H*.20,W*.40),(h*.25,W*.12,-H*.58,H*.20,W*.38),(h*.45,W*.05,-H*.4,H*.06,W*.32)],HULL,0,True,.3)   # Wülste
    b.plate([(-h*.90,0),(h*.80,0),(h*.68,W*.17),(h*.28,W*.33),(-h*.30,W*.37),(-h*.84,W*.30),(-h*.90,W*.18)],H*.30,H*.36,.004,DARK)   # Deck
    # Aufbauten in der Mitte: Türme, Schornsteine
    b.plate([(-h*.46,0),(h*.16,0),(h*.12,W*.18),(-h*.40,W*.22)],H*.34,H*.62,.02*k); b.plate([(-h*.08,0),(h*.12,0),(h*.08,W*.12),(-h*.08,W*.13)],H*.6,H*.98,.02*k)
    b.box((h*.02,0,H*.95),(h*.13,W*.20,H*.34),HULL,0,.85); b.box((h*.025,0,H*1.28),(h*.10,W*.26,H*.16),DARK,0,.92); b.box((h*.076,0,H*1.32),(h*.008,W*.20,H*.06),WIN); b.box((h*.02,0,H*1.42),(h*.06,W*.12,H*.24),HULL,0,.8)
    b.cyl((h*.0,-W*.14,H*1.36),(h*.0,W*.14,H*1.36),H*.05,H*.05,LITE,8)
    for x,s in ((-.17,1),(-.32,.86))[: (1 if r<2 else 2)]: b.cyl((h*x,0,H*.6),(h*(x-.03),0,H*1.24*s),W*.085,W*.075,HULL,18); b.cyl((h*(x-.03),0,H*1.23*s),(h*(x-.032),0,H*1.27*s),W*.08,W*.08,DARK,18); b.cyl((h*(x-.031),0,H*1.28*s),(h*(x-.031),0,H*1.285*s),W*.055,W*.055,WIN,14)
    for y in (W*.05,-W*.05,0): b.mast(h*.0,y,H*1.6,H*(1.0 if y==0 else .6),.004*k)
    # Hauptgeschütze auf Barbetten
    size=H*(1.15 if r>=3 else 1.0)
    fr=[(.60,.36),(.36,.62)] if r>=2 else [(.48,.36)]; af=[(-.62,.36)] if r>=1 else []
    if r==5: af=[(-.56,.62),(-.78,.36)]
    if kind=='carrier': fr=[(.62,.36)]; af=[]
    for x,z in fr: b.cyl((h*x,0,H*.3),(h*x,0,H*z),size*.46,size*.46,DARK,20); b.turret(h*x,0,H*z,size,1,3 if r>=3 else 2)
    for x,z in af: b.cyl((h*x,0,H*.3),(h*x,0,H*z),size*.46,size*.46,DARK,20); b.turret(h*x,0,H*z,size,-1,3 if r>=3 else 2)
    if r>=2:
        for i in range(2+r):
            for sg in (1,-1): b.turret(h*(.14-.13*i),sg*W*.335,H*.36,H*.46,1,2)
    # Mannschaftsfarbe: breite Bänder
    for x,w in ((-.70,.07),(.50,.05)): b.plate([(h*(x-w),W*.02),(h*(x+w),W*.02),(h*(x+w),W*(.30 if x<0 else .24)),(h*(x-w),W*(.32 if x<0 else .27))],H*.3,H*.366,.003,TEAM)
    for sg in (1,-1): b.box((h*.62,sg*W*.245,-H*.1),(h*.16,.016*k,H*.36),TEAM,-sg*.32)
    m={0:1,1:2,2:2,3:3,4:3,5:4}[r]
    for i in range(m): b.engine(-h*.95,(i-(m-1)/2)*W*.46/max(1,m-1) if m>1 else 0,-H*.28,H*(.52 if m<3 else .42))
    b.windows(-h*.8,h*.7,H*.06,int(26*L),.0055*k,.6,1); b.windows(-h*.38,h*.1,H*.48,int(16*L),.0055*k,.7,1)
    b.greeble(int(240*L),-h*.85,h*.55,0,W*.36,.024*k,.7,((DARK,3),(HULL,3),(LITE,1)),.8,DARK)
    if kind=='carrier':
        b.plate([(-h*1.0,-W*.46),(h*.40,-W*.40),(h*.46,-W*.10),(h*.40,-W*.02),(-h*1.0,-W*.02)],H*.55,H*.66,.01*k,DARK,False)
        for i in range(8): b.box((-h*.9+i*h*.17,-W*.24,H*.66),(h*.08,.012*k,.004),LITE)
        b.box((-h*.3,-W*.42,H*.66),(h*1.2,.01*k,.004),TEAM)
    # Reling
    for sg in (1,-1):
        for i in range(int(14*L)): x=-h*.8+i*h*1.5/int(14*L); y=W*(.355 if x<h*.25 else .355-(x/h-.25)*.34); b.cyl((x,sg*y,H*.35),(x,sg*y,H*.47),.0018*k,.0018*k,LITE,4,False)
    return b
def hammer(kind,seed=12):
    """Gegner 4: Rammsporn, Hammerkopf, verschweißte Platten."""
    if kind=='fighter': return fighter('hammer')
    b=B2(seed); L,W,H=DIM[kind]; W*=1.12; H*=1.05; h=L/2; r=RANK[kind]; k=L**.45; R=b.r
    b.loft([(-h*.92,W*.26,-H*.7,H*.4),(-h*.5,W*.30,-H*.8,H*.5),(h*.3,W*.18,-H*.7,H*.42),(h*.62,W*.16,-H*.6,H*.36)],DARK,0,False,.2)
    b.plate([(h*.52,0),(h*.55,W*.50),(h*.70,W*.52),(h*.84,W*.30),(h*.90,W*.10),(h*1.10,0)],-H*.62,H*.44,.05*k)
    b.plate([(h*.60,W*.10),(h*.62,W*.44),(h*.70,W*.44),(h*.80,W*.12)],H*.3,H*.56,.02*k,TEAM)
    for sg in (1,-1):
        for j in range(3): y=sg*W*(.16+.13*j); b.cyl((h*(.80-.07*j),y,-H*.05),(h*(1.02-.08*j),y,-H*.05),H*.16,.004,LITE,10)
    n=int(14+16*L)
    for i in range(n):   # Flickwerk
        x=R.uniform(-.86,.42); y=R.uniform(.02,.26); s1=R.uniform(.05,.11); s2=R.uniform(.05,.10); j=lambda:R.uniform(-.012,.012)
        b.plate([(h*(x-s1+j()),W*(y-s2)),(h*(x+s1+j()),W*(y-s2+j())),(h*(x+s1),W*(y+s2+j())),(h*(x-s1+j()),W*(y+s2))],H*.2,H*(.50+R.uniform(0,.14)),.010*k,HULL if R.random()<.86 else ACC,True,.2)
    for sg in (1,-1):   # Ausleger mit Triebwerken
        b.box((-h*.42,sg*W*.36,-H*.15),(h*.22,W*.24,H*.3),DARK); b.loft([(-h*1.0,W*.09,-H*.4,H*.4,sg*W*.47),(-h*.85,W*.12,-H*.5,H*.5,sg*W*.47),(-h*.15,W*.10,-H*.45,H*.42,sg*W*.47),(h*.08,W*.03,-H*.2,H*.12,sg*W*.47)],HULL,0,False,.25); b.box((-h*.5,sg*W*.47,H*.46),(h*.18,W*.13,H*.08),TEAM,0,.9); b.engine(-h*.98,sg*W*.47,0,H*.42)
        for j in range(3): b.cyl((h*(-.72+.22*j),sg*W*.50,H*.3),(h*(-.80+.22*j),sg*W*.62,H*.85),H*.07,.003,LITE,8)
    b.box((-h*.60,0,H*.45),(h*.30,W*.30,H*.50),HULL,0,.88); b.box((-h*.60,0,H*.92),(h*.20,W*.22,H*.34),HULL,0,.85); b.box((-h*.505,0,H*1.02),(h*.01,W*.16,H*.08),WIN); b.mast(-h*.62,W*.04,H*1.2,H*1.1,.005*k); b.mast(-h*.66,-W*.05,H*1.2,H*.7,.005*k)
    for i in range({0:1,1:1,2:2,3:2,4:2,5:3}[r]): x=h*(.36-.24*i); b.cyl((x,0,H*.4),(x,0,H*.62),H*.5,H*.5,DARK,18); b.turret(x,0,H*.62,H*1.02,1,2 if r<5 else 3)
    if r>=3:
        for x in (-.75,-.35,-.05):
            for sg in (1,-1): b.turret(h*x,sg*W*.47,H*.48,H*.5,1,2)
    for y in ((.12,-.12) if r>=1 else (0,)): b.engine(-h*.90,y*W,-H*.1,H*.5)
    b.greeble(int(110*L),-h*.9,h*.5,0,W*.55,.024*k,.5,((DARK,3),(HULL,3),(LITE,1)),.8)
    b.windows(-h*.8,h*.3,H*.06,int(16*L),.0055*k,.4,1); b.windows(-h*.72,-h*.48,H*.66,int(12*L),.0055*k,.7,2)
    return b

# ---------------------------------------------------------------- 5 Nachtseite: Türme und Lichterbänder
def stadt(kind,seed=10):
    if kind=='fighter': return fighter('keil')
    b=B2(seed); L,W,H=DIM[kind]; h=L/2; r=RANK[kind]; k=L**.45; R=b.r
    lv=[(1.0,.50,-.55,.10),(.90,.44,.05,.34),(.76,.35,.30,.56),(.58,.25,.52,.80),(.38,.16,.76,1.06)]
    for i,(sx,w,z0,z1) in enumerate(lv[:3+min(2,(r+1)//2)]):
        o=[(h*sx*1.02,0),(h*(sx*.98),W*w*.16),(h*sx*.45,W*w*.80),(h*sx*.05,W*w),(-h*sx*.70,W*w),(-h*(sx*.92),W*w*.72),(-h*sx*.92,0)]
        b.plate(o,H*z0,H*z1,.022*k,HULL if i!=1 else HULL,True,0)
        q=o[1:-1]+[o[-1]]; z=H*z1-.030*k
        b.rim(o[:-1],z,.018*k,.0045*k,.62,WIN); b.rim([(-h*sx*.92,W*w*.72),(-h*sx*.92,0)],z,.018*k,.0045*k,.5,WIN)
        if i==0: b.rim(o[:-1],-H*.32,.016*k,.0045*k,.55,WIN); b.rim(o[:-1],-H*.18,.016*k,.0045*k,.4,WIN)
        if i in (1,3): b.plate([tuple(p) for p in inset([Vector(p) for p in o],.030*k)][1:-1],H*z1-.004*k,H*z1+.003*k,.001,TEAM,True,0); b.plate([tuple(p) for p in inset([Vector(p) for p in o],.040*k)][1:-1],H*z1-.004*k,H*z1+.0045*k,.001,HULL,True,0)
    zt=lv[2+min(2,(r+1)//2)][3]
    n=int(20+26*L)
    for i in range(n):   # Hochhäuser
        x=R.uniform(-.62,.30); y=R.uniform(0,.16*(1-abs(x+.2)*.7)); t=b.tree() if i%12==0 else t; loc,nor,_,_=t.ray_cast(Vector((h*x,W*y,9)),Vector((0,0,-1)))
        if loc is None: continue
        g=H*R.uniform(.10,.42)*(1.3-abs(x+.2)); s=.022*k*R.uniform(.6,1.4)
        for sg in ((1,-1) if y>.02 else (1,)):
            b.box((h*x,sg*W*y,loc.z-.01),(s,s*R.uniform(.6,1.3),g),HULL,0,.94)
            for f in range(int(g/(.011*k))):
                if R.random()<.55: b.box((h*x,sg*W*y,loc.z+f*.011*k),(s*1.05,s*.5*R.uniform(.4,1),.003*k),WIN); 
    b.box((-h*.28,0,H*zt),(h*.12,W*.13,H*.44),HULL,0,.8); b.box((-h*.225,0,H*(zt+.26)),(h*.012,W*.11,H*.06),WIN)
    for y,q in ((0,1.2),(W*.03,.7),(-W*.03,.8)): b.mast(-h*.3,y,H*(zt+.4),H*q,.0035*k); b.box((-h*.3,y,H*(zt+.4+q)),(.008*k,)*3,GLOW)
    for i in range({0:1,1:1,2:2,3:3,4:2,5:4}[r]): b.turret(h*(.62-.13*i),0,H*(.10 if .62-.13*i>.70 else .34 if .62-.13*i>.5 else .56),H*.62,1,2)
    if r>=2:
        for i in range(2+r):
            for sg in (1,-1): b.turret(h*(.02-.14*i),sg*W*.40,H*.10 if i%2 else H*.34,H*.38,1,2)
    m={0:2,1:2,2:3,3:3,4:4,5:5}[r]
    for i in range(m): b.engine(-h*.90,(i-(m-1)/2)*W*.62/(m-1),-H*.20,H*(.34 if m>2 else .4))
    b.greeble(int(110*L),-h*.9,h*.9,0,W*.5,.026*k,.3,((HULL,4),(DARK,1),(LITE,1)),.8)
    b.windows(-h*.8,h*.7,-H*.16,int(44*L),.004*k,.75,2,2.4)
    return b
def monolith(kind,seed=13):
    """Gegner 5: schwarze Keile mit roten Lichtfugen."""
    if kind=='fighter': return fighter('monolith')
    b=B2(seed); L,W,H=DIM[kind]; W*=1.22; h=L/2; r=RANK[kind]; k=L**.45
    wd=lambda x:.60*max(0,(1.04-x)/1.9)**1.55+.012; X=[1.04,.8,.55,.3,.05,-.2,-.45,-.7,-.86]
    b.plate([(h*1.06,0)]+[(h*x,W*wd(x)) for x in X]+[(-h*1.0,W*.50),(-h*.80,W*.14),(-h*.80,0)],-H*.42,H*.12,.025*k,HULL,True,.05)
    for a,c in ((.0,.30),(.34,.62),(.66,.94)):   # Panzer in Bahnen, Fugen glühen
        xs=[.88-.25*a,.55,.3,.05,-.2,-.45,-.72]; xs=[x for x in xs if x<=.88-.25*a]
        b.plate([(h*x,W*wd(x)*c) for x in xs]+[(h*x,W*wd(x)*(a+.03)) for x in xs[::-1]],0,H*(.62-.34*a),.018*k,HULL,True,.10)
    b.plate([(h*.80,0)]+[(h*x,W*wd(x)*.90) for x in (.75,.5,.25,0,-.25,-.5,-.74)]+[(-h*.74,0)],0,H*.17,.004,GLOW,True,.05)
    b.plate([(h*.10,0),(-h*.30,W*.10),(-h*.76,W*.16),(-h*.76,0)],H*.4,H*.92,.04*k); b.plate([(-h*.30,0),(-h*.42,W*.05),(-h*.70,W*.07),(-h*.70,0)],H*.8,H*1.30,.03*k); b.plate([(-h*.36,0),(-h*.43,W*.040),(-h*.60,W*.055),(-h*.60,0)],H*1.02,H*1.12,.001,WIN)
    for x,y in ((.30,.09),(-.1,.18),(-.45,.28)): b.plate([(h*(x+.10),W*y),(h*(x+.02),W*(y+.035)),(h*(x-.13),W*(y+.075)),(h*(x-.10),W*(y+.02))],H*.2,H*.60,.012*k,TEAM,True,.10)
    for i in range({0:1,1:1,2:2,3:2,4:2,5:3}[r]): b.turret(h*(.44-.20*i),0,H*(.52 if i==0 else .60),H*.62,1,2)
    if r>=2:
        for i in range(1+r//2):
            for sg in (1,-1): b.turret(h*(-.10-.24*i),sg*W*(.27+.05*i),H*.38,H*.46,1,2)
    m={0:1,1:2,2:3,3:3,4:4,5:4}[r]
    for i in range(m): b.engine(-h*.78,(i-(m-1)/2)*W*.52/max(1,m-1) if m>1 else 0,-H*.12,H*(.34 if m>1 else .42))
    b.greeble(int(70*L),-h*.75,h*.7,0,W*.42,.028*k,.2,((HULL,3),(DARK,2)),.8,HULL); b.windows(-h*.7,-h*.1,H*.66,int(14*L),.0045*k,.6,2)
    return b
PAIR={1:(keil,klinge),2:(geruest,geruest2),3:(gleiter,rochen),4:(dampfer,hammer),5:(stadt,monolith)}

# ---------------------------------------------------------------- Werften, Mitte im Ursprung, etwa 2.1 Halbmesser
def yard(v,seed=11):
    if v==1 or v==5:
        import ships; return ships.station(1 if v==5 else .7)
    b=B2(seed); R=b.r
    if v==2:   # Drehrad mit Nabe und Sonnenflügeln
        b.torus((0,0,0),1.55,.20,HULL,'z',96,14,.9); b.torus((0,0,.02),1.78,.05,WIN,'z',120,6); b.torus((0,0,.19),1.55,.05,TEAM,'z',96,6); b.torus((0,0,0),1.30,.035,DARK,'z',96,6)
        for i in range(24):
            a=i*math.tau/24; b.box((1.55*math.cos(a),1.55*math.sin(a),.15),(.30,.05,.07),LITE,a)
            if i%3==0: b.box((1.55*math.cos(a+.06),1.55*math.sin(a+.06),.16),(.14,.18,.09),DARK,a)
        for i in range(6): a=i*math.tau/6+.2; b.cyl((0,0,0),(1.4*math.cos(a),1.4*math.sin(a),0),.055,.045,HULL,12); b.torus((.7*math.cos(a),.7*math.sin(a),0),.06,.014,DARK)
        b.cyl((0,0,-.5),(0,0,.45),.34,.34,HULL,32); b.cyl((0,0,.45),(0,0,.62),.34,.20,HULL,32); b.torus((0,0,.30),.35,.03,TEAM,'z',40,8); b.cyl((0,0,.62),(0,0,1.0),.09,.09,DARK,16); b.box((0,0,1.0),(.9,.05,.05),LITE); b.box((0,0,1.0),(.05,.9,.05),LITE); b.ball((0,0,1.05),.10,GLOW,12)
        for sg in (1,-1):
            b.truss(-.9,.9,sg*2.35,.1,.05,.008,14); b.cyl((0,sg*1.75,.05),(0,sg*2.4,.1),.03,.03,LITE,8)
            for i in range(6): b.box((-1.05+i*.42,sg*2.62,.1),(.38,.42,.012),TEAM); b.box((-1.05+i*.42,sg*2.62,.113),(.005,.42,.003),LITE); b.box((-1.05+i*.42,sg*2.62,.113),(.38,.005,.003),LITE)
        b.truss(1.8,2.9,0,.0,.09,.012,10)
        for y in (.45,-.45): b.truss(2.0,3.2,y,0,.05,.009,12)
        b.box((2.35,0,-.05),(.10,1.0,.10),HULL)
    elif v==3:   # Blüte aus Panzerblättern um einen leuchtenden Kern
        for lay,(n,r0,r1,w,z) in enumerate(((9,.55,2.1,.42,0),(9,.40,1.45,.34,.26),(6,.25,.9,.26,.5))):
            for i in range(n):
                a=i*math.tau/n+lay*.35
                if lay==0 and abs(((a+math.pi)%math.tau)-math.pi)<.30: continue
                c,q=math.cos(a),math.sin(a); prof=[(r0,.35),(r0+(r1-r0)*.35,1),(r0+(r1-r0)*.7,.75),(r1,.03)]
                P=[(r,w*k) for r,k in prof]+[(r,-w*k) for r,k in prof[::-1]]; T=lambda p:(p[0]*c-p[1]*q,p[0]*q+p[1]*c)
                b.plate([T(p) for p in P],z-.10,z+.12,.05,HULL,False); I=[(r0+.12,w*.16),(r1-.25,.02),(r1-.25,-.02),(r0+.12,-w*.16)]; b.plate([T(p) for p in I],z+.05,z+.135,.004,GLOW if lay!=1 else TEAM,False)
        b.ball((0,0,.62),.34,GLOW,32,.9); b.torus((0,0,.62),.42,.05,DARK,'z',48,8); b.torus((0,0,0),1.05,.05,DARK,'z',72,8)
        for i in range(9): a=i*math.tau/9+.35; b.cyl((1.4*math.cos(a),1.4*math.sin(a),.3),(1.75*math.cos(a),1.75*math.sin(a),.8),.03,.004,LITE,8)
    else:   # Schwerindustrie: Trockendock mit Kränen und Öfen
        for sg in (1,-1):
            b.box((.2,sg*1.05,-.25),(3.6,.42,.50),HULL,0,.95); b.box((.2,sg*1.05,.24),(3.2,.22,.12),DARK); b.box((.2,sg*.83,.0),(3.4,.03,.10),TEAM)
            for i in range(9): b.box((-1.4+i*.40,sg*1.28,-.2),(.10,.10,.52),DARK); 
            for i in range(12): b.box((-1.5+i*.30,sg*1.265,.05),(.05,.02,.03),WIN)
            for i in range(3): b.cyl((-.9+i*1.1,sg*1.05,.3),(-.9+i*1.1,sg*1.05,.40),.15,.15,DARK,16); b.turret(-.9+i*1.1,sg*1.05,.40,.24,1,2)
        for x in (-.7,.5,1.6): b.truss(-.0,.001,0,0,.001,.001,1); b.box((x,0,.50),(.12,2.4,.12),ACC); b.box((x,0,.40),(.06,2.4,.08),DARK); b.box((x,R.uniform(-.5,.5),.36),(.24,.22,.16),HULL); [b.box((x,sg*1.05,.2),(.14,.16,.36),ACC) for sg in (1,-1)]
        b.box((-1.75,0,-.3),(.95,2.5,.75),HULL,0,.93); b.box((-1.75,0,.44),(.7,1.7,.32),HULL,0,.9); b.box((-1.35,0,.62),(.02,.9,.08),WIN)
        for y in (-.75,-.25,.25,.75): b.cyl((-1.95,y,.4),(-2.0,y,1.35),.15,.12,HULL,18); b.torus((-1.99,y,1.2),.135,.02,TEAM,'z',20,6); b.cyl((-2.0,y,1.34),(-2.0,y,1.36),.10,.10,GLOW,14)
        b.greeble(900,-2.2,2.0,0,1.3,.05,.6,((HULL,3),(DARK,3),(ACC,1),(LITE,1)),.8); b.windows(-2.1,-1.4,.55,12,.03,.7,1)
        k,_=None,None
        b.loft([(-.55,.30,-.18,.10),(.3,.34,-.2,.12),(.9,.16,-.14,.10)],DARK,0,False,.2); b.greeble(260,-.5,.9,0,.3,.06,.8,((HULL,2),(LITE,2),(ACC,1)),.8)   # Schiff im Bau
        for x,y in ((-.2,.25),(.4,-.2),(.75,.1)): b.box((x,y,.16),(.03,.03,.03),GLOW)
    return b
