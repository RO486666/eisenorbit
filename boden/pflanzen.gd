extends "res://boden/modelle.gd"
## Bäume, Büsche und Felsen. Laub besteht aus kleinen Karten, deren Blätter der Shader ausschneidet (laub.gdshader).
## Farbe Alpha: 1 = Holz, .7 = Laub, .4 = Nadelzweig. UV2: x Zufall je Karte, y wie stark es im Wind schwankt.

var dice=RandomNumberGenerator.new()
var land=0 # 0 Grasland, 1 Wüste, 2 Eis

## Die Planetenart (welten.gd) bestimmt Arten und Farben, ohne sie gilt nur die Landschaft.
var world={}

func on(where):
	if where is Object:
		world=where.now
		land=world.land
	else: land=where
	return self

func leafy(n,usual): return Color(world.blatt[n%world.blatt.size()]) if world.has("blatt") else usual
func barky(usual): return Color(world.rinde) if world.has("rinde") else usual
func stony(usual): return Color(world.stein) if world.has("stein") else Color(world.fels) if world.has("fels") else usual

func wood(a,b,thick,col,thin=.6):
	var y=(b-a).normalized()
	var x=(Vector3.BACK if absf(y.z)<.9 else Vector3.RIGHT).cross(y).normalized()
	surface.set_uv(Vector2.ZERO)
	surface.set_uv2(Vector2(dice.randf() if col.a<.25 else 0.0,0))
	tube((a+b)*.5,thick,a.distance_to(b),col,Basis(x,y,x.cross(y)).get_euler(),thin,7)

func card(p,right,up,normal,col,kind,sway):
	var pick=dice.randf()
	var shade=Color(col.srgb_to_linear(),kind)
	for q in [[0,0],[1,0],[1,1],[0,0],[1,1],[0,1]]:
		surface.set_color(shade)
		surface.set_normal(normal)
		surface.set_uv(Vector2(q[0],q[1]))
		surface.set_uv2(Vector2(pick,sway))
		surface.add_vertex(p+right*(q[0]-.5)+up*(q[1]-.5))

func tuft(center,size,count,leaf,card_size,sway):
	# Ballen aus Blattkarten, innen und unten dunkler.
	for i in count:
		var y=1-2*(i+.5)/count
		var a=i*2.39996
		var d=Vector3(cos(a)*sqrt(1-y*y),y,sin(a)*sqrt(1-y*y))
		if d.y<-.75: continue
		var n=(d+Vector3(dice.randf_range(-.5,.5),dice.randf_range(-.2,.6),dice.randf_range(-.5,.5))).normalized()
		var right=n.cross(Vector3.UP if absf(n.y)<.9 else Vector3.RIGHT).normalized().rotated(n,dice.randf()*TAU)
		var s=card_size*dice.randf_range(.8,1.25)
		var tone=leaf.darkened(clampf(.34-.34*d.y,0,.5)).lerp(Color("8f9a3f"),dice.randf()*.16)
		card(center+d*size*dice.randf_range(.62,.95),right*s,n.cross(right)*s,(d+Vector3.UP*.45).normalized(),tone,.7,sway)

func ready():
	surface.index()
	var mesh=surface.commit()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/laub.gdshader")
	mesh.surface_set_material(0,mat)
	return mesh

func bush(n,color):
	if color==null: return rubble(n)
	color=Color(color)
	dice.seed=70+n
	begin()
	for i in 5:
		var a=i*TAU/5+n
		wood(Vector3(cos(a)*.2,0,sin(a)*.2),Vector3(cos(a)*.9,.8,sin(a)*.9),.05,Color("4a3a2c"))
		tuft(Vector3(cos(a)*1.05,.55+.12*(i%2),sin(a)*1.05),Vector3(.95,.72,.95),22,color.lightened(.03*i),.72,.5)
	tuft(Vector3(0,.95,0),Vector3(1.1,.75,1.1),26,color.lightened(.12),.75,.7)
	return ready()

func broadleaf(n):
	dice.seed=20+n
	begin()
	var bark=barky(Color("5a4a3b"))
	var leaf=leafy(n,[Color("56793c"),Color("6b8a3c"),Color("4b7342")][n%3])
	var lean=Vector3(dice.randf_range(-.25,.25),0,dice.randf_range(-.25,.25))
	var fork=Vector3(0,2.2,0)+lean
	wood(Vector3.ZERO,fork,.27,bark,.72)
	for i in 4: wood(Vector3.UP*.3,Vector3(cos(i*1.57)*.55,-.05,sin(i*1.57)*.55),.11,bark,.4)
	for i in 5:
		var a=i*TAU/5+n*.7
		var tip=fork+Vector3(cos(a)*dice.randf_range(1.0,1.5),dice.randf_range(.9,1.7),sin(a)*dice.randf_range(1.0,1.5))
		wood(fork,tip,.12,bark,.45)
		tuft(tip,Vector3(1.15,.9,1.15),26,leaf.lightened(.02*i),.92,.8)
	wood(fork,fork+Vector3.UP*2,.13,bark,.4)
	tuft(fork+Vector3.UP*2.3,Vector3(1.3,1.0,1.3),30,leaf.lightened(.1),.95,1.0)
	return ready()

func fir(n,sparse=1.0):
	# Tanne aus hängenden Zweigen
	dice.seed=40+n
	begin()
	var leaf=[Color("3d6242"),Color("345a44"),Color("4b6b40")][n%3]
	if land==1: return spire(n)
	var top=5.4+.5*(n%3)
	wood(Vector3.ZERO,Vector3.UP*top,.2,Color("57473a"),.15)
	var rings=int(10*sparse)
	for i in rings:
		var k=float(i)/rings
		var y=lerpf(.95,top-.25,k)
		var long=lerpf(1.95,.38,k)*dice.randf_range(.88,1.1)
		var arms=int(lerpf(9,5,k)*sparse)
		for j in arms:
			var a=j*TAU/arms+i*.8+dice.randf_range(-.2,.2)
			var out=Vector3(cos(a),lerpf(-.42,.25,k)+dice.randf_range(-.1,.1),sin(a)).normalized()
			var flat=out.cross(Vector3.UP).normalized().rotated(out,dice.randf_range(-.5,.5))
			var tone=leaf.lightened(.10*k+dice.randf()*.08)
			card(Vector3.UP*y+out*long*.5,out*long,flat*long*.62,(Vector3.UP*.8+out*.6).normalized(),tone,.4,.25+.5*k)
	card(Vector3.UP*(top+.1),Vector3.UP*.7,Vector3.RIGHT*.3,Vector3.UP,leaf.lightened(.2),.4,.9)
	return ready()

func tree(n):
	if world.has("wald"): return call(world.wald[n%world.wald.size()],n)
	if land==1: return [cactus,dead,acacia][n%3].call(n)
	if land==2: return dead(n) if n%3==2 or n==4 else fir(n)
	return broadleaf(n) if n%3==2 or n==4 else fir(n)

func cactus(n):
	# Säulenkaktus mit Rippen und Armen
	dice.seed=60+n
	begin()
	var skin=Color("6f7d4a").lightened(.05*(n%2))
	var high=dice.randf_range(3.2,4.4)
	wood(Vector3.ZERO,Vector3.UP*high,.34,skin,.82)
	wood(Vector3.UP*high,Vector3.UP*(high+.25),.28,skin.lightened(.08),.3)
	for i in 3+n%2:
		var a=i*2.2+n
		var out=Vector3(cos(a),0,sin(a))
		var y=dice.randf_range(1.1,2.1)
		var elbow=Vector3.UP*(y+.15)+out*.85
		wood(Vector3.UP*y,elbow,.19,skin,.95)
		wood(elbow,elbow+Vector3.UP*dice.randf_range(.8,1.5)+out*.08,.2,skin.lightened(.05),.6)
	for i in 9:
		# Rippen als helle Stachelreihen
		var a=i*TAU/9
		var out=Vector3(cos(a),0,sin(a))
		wood(out*.335+Vector3.UP*.1,out*.285+Vector3.UP*high,.03,skin.darkened(.35),.8)
	return ready()

func dead(n):
	# Toter Baum: nur Äste, im Eis mit Schnee
	dice.seed=75+n
	begin()
	var bark=barky(Color("8a7560") if land==1 else Color("4e463f"))
	var fork=Vector3(dice.randf_range(-.4,.4),2.3,dice.randf_range(-.4,.4))
	wood(Vector3.ZERO,fork,.25,bark,.65)
	for i in 4: wood(Vector3.UP*.25,Vector3(cos(i*1.57)*.6,-.05,sin(i*1.57)*.6),.1,bark,.35)
	for i in 6:
		var a=i*TAU/6+n
		var elbow=fork+Vector3(cos(a)*dice.randf_range(.8,1.3),dice.randf_range(.5,1.3),sin(a)*dice.randf_range(.8,1.3))
		wood(fork-Vector3.UP*.5*(i%2),elbow,.11,bark,.55)
		for j in 3:
			var b=a+(j-1)*.8
			var tip=elbow+Vector3(cos(b)*.8,dice.randf_range(.3,1.0),sin(b)*.8)
			wood(elbow,tip,.055,bark.lightened(.06),.25)
	return ready()

func acacia(n):
	# Schirmakazie: schräger Stamm, flaches Dach
	dice.seed=85+n
	begin()
	var bark=Color("6d5743")
	var leaf=Color("8a8446")
	var fork=Vector3(.35,2.4,-.2)
	wood(Vector3.ZERO,fork,.2,bark,.7)
	for i in 6:
		var a=i*TAU/6+n
		var tip=fork+Vector3(cos(a)*1.5,1.0+.15*(i%2),sin(a)*1.5)
		wood(fork,tip,.09,bark,.4)
		tuft(tip,Vector3(1.05,.34,1.05),20,leaf.lightened(.03*i),.7,.6)
	tuft(fork+Vector3.UP*1.3,Vector3(1.2,.36,1.2),22,leaf.lightened(.1),.75,.7)
	return ready()

func spire(n):
	# Felsnadel am Rand der Wüste
	return boulder(n,[[Vector3(0,1.9,0),Vector3(1.0,2.5,.9)],[Vector3(.7,.9,-.3),Vector3(.8,1.3,.7)],[Vector3(-.7,.5,.4),Vector3(.9,.8,.8)]])

func rock(n): return boulder(n,[[Vector3(0,.38,0),Vector3(1.28,.78,1.1)],[Vector3(.62,.28,-.45),Vector3(.72,.58,.7)],[Vector3(-.75,.16,.55),Vector3(.5,.38,.45)]])

func boulder(n,lumps):
	# Gebrochener Fels mit Moos auf den flachen Seiten
	dice.seed=90+n
	begin()
	var noise=FastNoiseLite.new()
	noise.seed=n
	noise.frequency=.55
	for lump in lumps:
		var ball=SphereMesh.new()
		ball.radius=1
		ball.height=2
		ball.radial_segments=11
		ball.rings=6
		var a=preload("res://boden/formen.gd").of(ball)
		var points=a[Mesh.ARRAY_VERTEX]
		var spots=[]
		for v in points:
			var at=v*lump[1]
			at*=1+.55*noise.get_noise_3dv(v*2.1+lump[0]*4)
			at=at.snapped(Vector3(.17,.13,.17))
			spots.append(at+lump[0])
		var index=a[Mesh.ARRAY_INDEX]
		for i in range(0,index.size(),3):
			var p=spots[index[i]]
			var q=spots[index[i+1]]
			var r=spots[index[i+2]]
			var normal=(r-p).cross(q-p)
			if normal.length()<.0001: continue
			normal=normal.normalized()
			var tone=stony(Color(["7d7b75","a07c5c","7b828a"][land])).darkened(.16*absf(noise.get_noise_3dv(p*6)))
			if land==1: tone=tone.darkened(.12*absf(sin(p.y*7.0)))
			if normal.y>.62 and land==0: tone=tone.lerp(Color(world.decke[1]) if world.has("decke") else Color("5f6d3c"),.55)
			for v in [p,q,r]:
				surface.set_color(Color(tone.srgb_to_linear(),1))
				surface.set_normal(normal)
				surface.set_uv(Vector2.ZERO)
				surface.set_uv2(Vector2.ZERO)
				surface.add_vertex(v)
	return ready()

# ---- Gewächse und Gestein ferner Welten ----

func glow(a,b,thick,col,thin=.6):
	# Wie wood, leuchtet aber von innen (Alpha .15, siehe laub.gdshader).
	wood(a,b,thick,Color(col,.15),thin)

func rubble(n):
	# Geröll statt Busch: genug, um sich dahinter zu ducken.
	return boulder(n+5,[[Vector3(0,.3,0),Vector3(1.0,.62,.9)],[Vector3(1.0,.2,.5),Vector3(.62,.45,.55)],[Vector3(-.9,.22,.55),Vector3(.7,.5,.6)],[Vector3(.25,.18,-1.0),Vector3(.66,.42,.5)],[Vector3(-.75,.14,-.8),Vector3(.45,.34,.42)]])

func needle(n):
	# Schlanke Felsnadeln in einer Gruppe
	return boulder(n+9,[[Vector3(0,1.6,0),Vector3(.62,2.9,.58)],[Vector3(.62,.8,.35),Vector3(.46,1.7,.42)],[Vector3(-.5,.6,.45),Vector3(.5,1.2,.45)],[Vector3(.1,.2,-.6),Vector3(.8,.5,.6)]])

func palm(n):
	dice.seed=110+n
	begin()
	var bark=barky(Color("7a674e"))
	var leaf=leafy(n,Color("5f8f46"))
	var p=Vector3.ZERO
	var lean=Vector3(dice.randf_range(-.35,.35),0,dice.randf_range(-.35,.35))
	for i in 6:
		var q=p+Vector3(0,.82,0)+lean*(.25+.16*i)
		wood(p,q,.2-.018*i,bark.lightened(.05*(i%2)),.9)
		p=q
	for i in 9:
		var a=i*TAU/9+n
		var out=Vector3(cos(a),0,sin(a))
		var from=p
		for j in 3:
			var to=from+(out*.82+Vector3.UP*(.34-.42*j)).normalized()*.85
			var mid=(from+to)*.5
			var flat=out.cross(Vector3.UP)
			card(mid,(to-from)*1.15,flat*(.85-.14*j),(Vector3.UP+out*.3).normalized(),leaf.lightened(.05*j+.06*dice.randf()),.4,.5+.25*j)
			from=to
	return ready()

func jungle(n):
	# Hoher Baum mit Brettwurzeln, breitem Dach und Lianen
	dice.seed=130+n
	begin()
	var bark=barky(Color("5d4c3a"))
	var leaf=leafy(n,Color("3d7a2e"))
	var fork=Vector3(dice.randf_range(-.3,.3),4.3,dice.randf_range(-.3,.3))
	wood(Vector3.ZERO,fork,.34,bark,.62)
	for i in 5: wood(Vector3.UP*1.1,Vector3(cos(i*1.26)*.95,-.05,sin(i*1.26)*.95),.16,bark,.5)
	for i in 6:
		var a=i*TAU/6+n*.7
		var tip=fork+Vector3(cos(a)*1.9,.6+.5*(i%2),sin(a)*1.9)
		wood(fork-Vector3.UP*.3,tip,.13,bark,.4)
		tuft(tip,Vector3(1.35,.62,1.35),24,leaf.lightened(.03*i),.98,.8)
		if i%2==0: wood(tip-Vector3.UP*.2,tip-Vector3.UP*dice.randf_range(1.5,2.6),.03,leaf.darkened(.3),.8)
	tuft(fork+Vector3.UP*1.3,Vector3(1.6,.75,1.6),30,leaf.lightened(.1),1.0,1.0)
	return ready()

func charred(n):
	# Verkohlter Stamm, in den Rissen glimmt es noch.
	dice.seed=150+n
	begin()
	var bark=barky(Color("2a2220"))
	var top=Vector3(dice.randf_range(-.4,.4),dice.randf_range(2.4,3.6),dice.randf_range(-.4,.4))
	wood(Vector3.ZERO,top,.27,bark,.45)
	for i in 4: wood(Vector3.UP*.3,Vector3(cos(i*1.57)*.6,-.05,sin(i*1.57)*.6),.12,bark,.35)
	for i in 5:
		var a=i*TAU/5+n
		var from=top*dice.randf_range(.45,.95)
		wood(from,from+Vector3(cos(a)*dice.randf_range(.5,1.2),dice.randf_range(.3,1.0),sin(a)*dice.randf_range(.5,1.2)),.085,bark.lightened(.04),.2)
	if world.get("hitze",0.0)>.5:
		for i in 5:
			var a=i*2.4+n
			var y=.25+.3*i
			var out=Vector3(cos(a),0,sin(a))*(.262-.018*i)+top*(y/top.y)
			glow(Vector3(out.x,y,out.z),Vector3(out.x,y+.3,out.z),.035,Color(world.glut),.5)
	return ready()

func pilz(n):
	# Riesenpilze: blasser Stiel, leuchtender Hut mit Lamellen
	dice.seed=170+n
	begin()
	var stem=barky(Color("b8ad96"))
	for k in 3:
		var at=[Vector3.ZERO,Vector3(1.15,0,.5),Vector3(-.75,0,.95)][k]
		var high=[3.5,1.9,1.25][k]*dice.randf_range(.85,1.2)
		var wide=[1.55,.95,.66][k]
		var cap=leafy(n+k,Color("a8487c"))
		var top=at+Vector3(dice.randf_range(-.3,.3),high,dice.randf_range(-.3,.3))
		wood(at,top,.17+.05*(2-k),stem,.7)
		surface.set_uv(Vector2.ZERO)
		surface.set_uv2(Vector2(dice.randf(),0))
		tube(top+Vector3.UP*.02,wide,.12,Color(cap.lightened(.2),.15),Vector3.ZERO,1.02,14)
		tube(top+Vector3.UP*.24,wide*1.03,.34,cap,Vector3.ZERO,.74,14)
		tube(top+Vector3.UP*.54,wide*.76,.28,cap.lightened(.06),Vector3.ZERO,.35,14)
		for i in 6:
			var a=i*TAU/6+n
			glow(top+Vector3(cos(a)*wide*.7,.42,sin(a)*wide*.7),top+Vector3(cos(a)*wide*.66,.5,sin(a)*wide*.66),.1,cap.lightened(.45),.6)
	return ready()

func coral(n):
	# Verzweigte Kalksäulen mit leuchtenden Spitzen
	dice.seed=190+n
	begin()
	var col=leafy(n,Color("c87a3c"))
	for i in 7:
		var a=i*TAU/7+n
		var out=Vector3(cos(a),0,sin(a))
		var p=out*.25
		for j in 3:
			var q=p+Vector3.UP*dice.randf_range(.6,1.1)+out.rotated(Vector3.UP,dice.randf_range(-.8,.8))*dice.randf_range(.1,.45)
			wood(p,q,.19-.045*j,col.darkened(.35-.1*j),.72)
			p=q
		glow(p,p+Vector3.UP*.16,.1,col.lightened(.35),.5)
	return ready()

func crystal_tree(n):
	# Kristallgruppe, an der Wurzel Stein
	dice.seed=210+n
	begin()
	var stone=stony(Color("6f6698"))
	for i in 6:
		var a=i*2.4+n
		var h=[4.2,2.8,2.1,1.7,1.2,.9][i]*dice.randf_range(.85,1.15)
		var out=Vector3(cos(a),0,sin(a))*(0.0 if i==0 else .28+.09*i)
		var tip=out*(1.6+.2*i)+Vector3.UP*h
		var thick=.34-.04*i
		var col=leafy(n+i,Color("8fe4ff"))
		surface.set_uv(Vector2.ZERO)
		surface.set_uv2(Vector2(dice.randf(),0))
		var way=(tip-out).normalized()
		glow(out-way*.2,out+way*h*.8,thick,col.darkened(.25),.92)
		glow(out+way*h*.8,out+way*h,thick*.92,col.lightened(.1),.06)
	for i in 5: wood(Vector3(cos(i*1.26)*.3,-.1,sin(i*1.26)*.3),Vector3(cos(i*1.26)*.75,.22,sin(i*1.26)*.75),.24,stone,.5)
	return ready()

func pylon(n):
	# Magneteisen: gestapelte Platten, die schief aus dem Boden ragen
	dice.seed=230+n
	begin()
	surface.set_uv(Vector2.ZERO)
	surface.set_uv2(Vector2.ZERO)
	var y=.2
	var at=Vector3.ZERO
	for i in 6:
		var h=dice.randf_range(.45,.8)
		var w=1.3-.17*i
		box(at+Vector3.UP*(y+h*.5),Vector3(w,h,w*.8),stony(Color("6c5650")).darkened(.06*(i%3)),Vector3(dice.randf_range(-.07,.07),i*.5+n,dice.randf_range(-.07,.07)))
		y+=h
		at+=Vector3(dice.randf_range(-.1,.1),0,dice.randf_range(-.1,.1))
	return ready()
