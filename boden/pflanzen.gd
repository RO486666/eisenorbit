extends "res://boden/modelle.gd"
## Bäume, Büsche und Felsen. Laub besteht aus kleinen Karten, deren Blätter der Shader ausschneidet (laub.gdshader).
## Farbe Alpha: 1 = Holz, .7 = Laub, .4 = Nadelzweig. UV2: x Zufall je Karte, y wie stark es im Wind schwankt.

var dice=RandomNumberGenerator.new()
var land=0 # 0 Grasland, 1 Wüste, 2 Eis

func on(where):
	land=where
	return self

func wood(a,b,thick,col,thin=.6):
	var y=(b-a).normalized()
	var x=(Vector3.BACK if absf(y.z)<.9 else Vector3.RIGHT).cross(y).normalized()
	surface.set_uv(Vector2.ZERO)
	surface.set_uv2(Vector2.ZERO)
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
	var bark=Color("5a4a3b")
	var leaf=[Color("56793c"),Color("6b8a3c"),Color("4b7342")][n%3]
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
	var bark=Color("8a7560") if land==1 else Color("4e463f")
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
		var a=ball.get_mesh_arrays()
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
			var tone=Color(["7d7b75","a07c5c","7b828a"][land]).darkened(.16*absf(noise.get_noise_3dv(p*6)))
			if land==1: tone=tone.darkened(.12*absf(sin(p.y*7.0)))
			if normal.y>.62 and land==0: tone=tone.lerp(Color("5f6d3c"),.55)
			for v in [p,q,r]:
				surface.set_color(Color(tone.srgb_to_linear(),1))
				surface.set_normal(normal)
				surface.set_uv(Vector2.ZERO)
				surface.set_uv2(Vector2.ZERO)
				surface.add_vertex(v)
	return ready()
