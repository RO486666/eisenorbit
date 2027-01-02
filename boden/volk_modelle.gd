extends "res://boden/modelle.gd"
## Körper der Vael und des Schwarms. Blickrichtung ist -Z wie bei allen Modellen.

const BONE=Color("d8d0b8")
const SHELL=Color("2c7f75")
const DEEP=Color("1c3339")
const GLOW=Color("9dffdc")
const SOUL=Color("c9a2ff")
const HIDE=Color("6d3c52")
const MEAT=Color("a85a72")
const CLAW=Color("d9c3a0")
const ACID=Color("c4ff3d")

func ball(p,size,c,rot=Vector3.ZERO,sides=10):
	# Kugel mit eigener Länge, Breite und Höhe.
	var m=SphereMesh.new()
	m.radius=.5
	m.height=1
	m.radial_segments=sides
	m.rings=maxi(4,sides/2)
	var a=m.get_mesh_arrays()
	var basis=Basis.from_euler(rot)
	for i in a[Mesh.ARRAY_INDEX]:
		surface.set_color(c.srgb_to_linear())
		surface.set_normal((basis*(a[Mesh.ARRAY_NORMAL][i]/size)).normalized())
		surface.add_vertex(p+basis*(a[Mesh.ARRAY_VERTEX][i]*size))

# ---- Vael: schlank, gewachsen, mit schwebenden Blättern ----

func vael(tint):
	begin()
	for s in [-1,1]:
		ball(Vector3(s*.13,.70,-.02),Vector3(.19,.52,.24),BONE,Vector3(-.3,0,0),8)
		ball(Vector3(s*.13,.34,.10),Vector3(.13,.50,.15),DEEP,Vector3(.35,0,0),8)
		ball(Vector3(s*.13,.09,-.04),Vector3(.16,.16,.36),BONE,Vector3.ZERO,8)
		ball(Vector3(s*.30,1.34,-.02),Vector3(.15,.40,.18),DEEP,Vector3(.3,0,s*.25),8)
		ball(Vector3(s*.26,1.16,-.25),Vector3(.13,.14,.42),BONE,Vector3(.2,-s*.3,0),8)
		ball(Vector3(s*.40,1.60,.04),Vector3(.10,.44,.38),tint,Vector3(0,0,-s*.55),8)
	ball(Vector3(0,1.18,0),Vector3(.42,.66,.34),DEEP)
	ball(Vector3(0,1.34,-.07),Vector3(.48,.42,.34),BONE)
	ball(Vector3(0,1.33,-.24),Vector3(.13,.22,.06),GLOW,Vector3.ZERO,8)
	ball(Vector3(0,1.76,-.02),Vector3(.25,.34,.30),BONE)
	ball(Vector3(0,1.90,.20),Vector3(.20,.22,.58),tint,Vector3(.5,0,0),8)
	ball(Vector3(0,1.75,-.15),Vector3(.20,.07,.06),GLOW,Vector3.ZERO,8)

func rifle(length,thick,tip):
	ball(Vector3(.1,1.28,-.45),Vector3(.12*thick,.16*thick,.9*length),DEEP,Vector3.ZERO,8)
	ball(Vector3(.1,1.30,-.45-.45*length),Vector3(.09*thick,.09*thick,.26),tip,Vector3.ZERO,8)

func waechter():
	vael(SHELL)
	rifle(1.0,1.0,SOUL)
	return finish()

func strahler():
	vael(Color("7a4fb0"))
	rifle(1.25,1.9,SOUL)
	ball(Vector3(0,1.3,.34),Vector3(.44,.6,.3),SHELL)
	ball(Vector3(0,1.4,.48),Vector3(.2,.3,.1),SOUL,Vector3.ZERO,8)
	return finish()

func lanze():
	vael(Color("c47a35"))
	rifle(2.1,1.0,Color("ffe08a"))
	return finish()

func fernauge():
	vael(Color("3f5f8a"))
	rifle(1.9,.8,GLOW)
	ball(Vector3(0,2.05,-.05),Vector3(.12,.12,.12),GLOW,Vector3.ZERO,8)
	return finish()

func weber():
	vael(Color("57b58a"))
	for i in 5:
		var a=i*TAU/5
		ball(Vector3(cos(a)*.55,2.15+sin(a*2)*.1,sin(a)*.55+.1),Vector3(.11,.26,.11),GLOW,Vector3(0,0,cos(a)*.5),6)
	return finish()

func schweber():
	begin()
	ball(Vector3(0,1.05,0),Vector3(3.3,1.0,6.2),BONE,Vector3.ZERO,16)
	ball(Vector3(0,.85,.1),Vector3(2.6,.8,5.2),DEEP,Vector3.ZERO,14)
	for s in [-1,1]:
		ball(Vector3(s*1.55,1.05,.3),Vector3(.7,.62,5.0),SHELL,Vector3(0,s*.07,0),12)
		ball(Vector3(s*1.72,1.25,-1.3),Vector3(.3,.5,2.2),BONE,Vector3(.15,s*.2,-s*.4),10)
		ball(Vector3(s*.95,.55,-1.5),Vector3(.8,.18,1.1),GLOW,Vector3.ZERO,10)
		ball(Vector3(s*.95,.55,1.6),Vector3(.8,.18,1.1),GLOW,Vector3.ZERO,10)
		ball(Vector3(s*.8,1.55,2.5),Vector3(.3,.8,1.4),SHELL,Vector3(-.6,0,-s*.3),10)
	ball(Vector3(0,1.3,-2.5),Vector3(.9,.24,.5),SOUL,Vector3.ZERO,10)
	return finish()

func schweber_turm():
	begin()
	ball(Vector3(0,.45,.1),Vector3(2.3,1.1,2.9),BONE,Vector3.ZERO,14)
	ball(Vector3(0,.85,.5),Vector3(1.0,.7,1.9),SHELL,Vector3(.15,0,0),12)
	ball(Vector3(0,.95,-.55),Vector3(.5,.3,.5),SOUL,Vector3.ZERO,8)
	return finish()

func schweber_rohr():
	begin()
	for s in [-1,1]: ball(Vector3(s*.22,.5,-2.4),Vector3(.2,.28,3.4),BONE,Vector3(0,s*.04,0),8)
	ball(Vector3(0,.5,-2.5),Vector3(.2,.2,2.6),SOUL,Vector3.ZERO,8)
	return finish()

func strahl():
	begin()
	tube(Vector3(0,20,0),.8,40,Color.WHITE,Vector3.ZERO,.5,10)
	return finish()

# ---- Schwarm: Panzer aus Chitin, sechs Beine, Säure ----

func legs(n,reach,height,thick):
	for i in n:
		for s in [-1,1]:
			var z=(i-(n-1)*.5)*reach*.62
			ball(Vector3(s*reach*.42,height*.72,z),Vector3(reach*.62,thick,thick),HIDE,Vector3(0,0,s*.55),6)
			ball(Vector3(s*reach*.78,height*.42,z),Vector3(thick*.8,height*1.0,thick*.8),CLAW,Vector3(0,0,s*.22),6)

func beisser():
	begin()
	legs(3,.62,.62,.11)
	ball(Vector3(0,.56,.34),Vector3(.58,.50,.95),HIDE,Vector3(.15,0,0))
	ball(Vector3(0,.66,.36),Vector3(.34,.40,.80),MEAT,Vector3(.15,0,0),8)
	ball(Vector3(0,.62,-.28),Vector3(.50,.44,.52),HIDE)
	for s in [-1,1]:
		ball(Vector3(s*.17,.50,-.68),Vector3(.09,.11,.52),CLAW,Vector3(0,-s*.35,0),6)
		ball(Vector3(s*.16,.74,-.46),Vector3(.10,.08,.08),ACID,Vector3.ZERO,6)
	for i in 3: ball(Vector3(0,.88+.04*i,.1+i*.24),Vector3(.07,.34,.14),CLAW,Vector3(.5,0,0),6)
	return finish()

func speier():
	begin()
	legs(3,.78,.9,.15)
	ball(Vector3(0,.95,.1),Vector3(.72,.70,1.1),HIDE,Vector3(-.25,0,0))
	ball(Vector3(0,1.42,.46),Vector3(.74,.78,.80),MEAT)
	ball(Vector3(0,1.52,.52),Vector3(.56,.66,.60),ACID)
	ball(Vector3(0,1.38,-.42),Vector3(.34,.40,.85),HIDE,Vector3(.45,0,0))
	ball(Vector3(0,1.56,-.84),Vector3(.26,.24,.32),MEAT)
	ball(Vector3(0,1.55,-1.0),Vector3(.13,.13,.10),ACID,Vector3.ZERO,6)
	return finish()

func sprenger():
	begin()
	legs(3,.66,.7,.13)
	ball(Vector3(0,.82,.12),Vector3(1.02,.98,1.15),MEAT)
	for i in 7:
		var a=i*TAU/7
		ball(Vector3(cos(a)*.38,.98+sin(a*3)*.14,sin(a)*.42+.12),Vector3(.30,.34,.30),ACID,Vector3.ZERO,6)
	ball(Vector3(0,.66,-.58),Vector3(.42,.38,.44),HIDE)
	return finish()

func brecher():
	begin()
	legs(3,2.5,1.7,.5)
	ball(Vector3(0,1.55,.5),Vector3(3.0,1.9,5.0),HIDE,Vector3.ZERO,14)
	ball(Vector3(0,1.25,.3),Vector3(2.5,1.5,5.2),MEAT,Vector3.ZERO,12)
	for i in 5:
		ball(Vector3(0,2.3-.07*i*i*.3,-.8+i*.75),Vector3(2.5-.25*i,.55,.95),HIDE,Vector3(-.3,0,0),12)
		for s in [-1,1]: ball(Vector3(s*(1.1-.1*i),2.55,-.7+i*.75),Vector3(.2,1.0,.32),CLAW,Vector3(.5,0,-s*.4),6)
	for s in [-1,1]: ball(Vector3(s*1.2,1.5,1.7),Vector3(.5,.5,.9),ACID,Vector3.ZERO,8)
	return finish()

func brecher_kopf():
	begin()
	ball(Vector3(0,.25,-1.1),Vector3(1.9,1.3,2.2),HIDE,Vector3.ZERO,12)
	ball(Vector3(0,.60,-1.0),Vector3(1.5,.9,1.9),MEAT,Vector3.ZERO,10)
	for s in [-1,1]:
		for i in 2: ball(Vector3(s*(.5+.2*i),.62-.2*i,-1.85+.2*i),Vector3(.2,.16,.16),ACID,Vector3.ZERO,6)
	return finish()

func brecher_maul():
	begin()
	for s in [-1,1]: ball(Vector3(s*.72,-.1,-2.5),Vector3(.34,.42,2.3),CLAW,Vector3(0,-s*.28,0),8)
	ball(Vector3(0,.05,-2.1),Vector3(.6,.5,.7),ACID,Vector3.ZERO,8)
	return finish()

func nest():
	begin()
	ball(Vector3(0,1.5,0),Vector3(13,6,11),HIDE,Vector3.ZERO,16)
	for i in 9:
		var a=i*TAU/9
		var r=5.2+(i%3)*.9
		ball(Vector3(cos(a)*r,1.0,sin(a)*r*.85),Vector3(2.6,2.8,2.4),MEAT,Vector3.ZERO,10)
		ball(Vector3(cos(a)*r*1.05,1.9,sin(a)*r*.9),Vector3(1.1,1.3,1.1),ACID,Vector3.ZERO,8)
	for i in 5:
		var a=i*TAU/5+.3
		tube(Vector3(cos(a)*2.6,5.0,sin(a)*2.2),.95,5.5,MEAT,Vector3(sin(a)*.35,0,-cos(a)*.35),.35,8)
	return finish()
