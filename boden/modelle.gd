extends RefCounted
## Lokale Blickrichtung -Z. Die Bauteile werden einmal zu einem gemeinsamen Mesh verbunden.
const WHITE = Color("c2caca")
const EDGE = Color("77868d")
const DARK = Color("253240")
const BLACK = Color("121c26")
const BLUE = Color("145fcb")
const LIGHT = Color("84efff")
const TAN = Color("b39b74")
var surface := SurfaceTool.new()
var skin

func begin():
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func part(m: PrimitiveMesh, pos: Vector3, col: Color, angles := Vector3.ZERO):
	var a = preload("res://boden/formen.gd").of(m)
	var basis = Basis.from_euler(angles)
	for i in a[Mesh.ARRAY_INDEX]:
		surface.set_color(col.srgb_to_linear())
		surface.set_normal(basis * a[Mesh.ARRAY_NORMAL][i])
		surface.add_vertex(pos + basis * a[Mesh.ARRAY_VERTEX][i])

func box(p: Vector3, size: Vector3, c: Color, rot := Vector3.ZERO):
	var b = BoxMesh.new()
	b.size = size
	part(b,p,c,rot)

func tube(p: Vector3, r: float, h: float, c: Color, rot := Vector3.ZERO, taper := 1.0, sides := 8):
	var b = CylinderMesh.new()
	b.radial_segments = sides
	b.rings = 0
	b.top_radius = r * taper
	b.bottom_radius = r
	b.height = h
	part(b,p,c,rot)

func finish():
	surface.index()
	var mesh = surface.commit()
	if skin!=null:
		mesh.surface_set_material(0,skin)
		return mesh
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	mat.roughness = 0.62
	mesh.surface_set_material(0,mat)
	return mesh

func soldier(role=""):
	begin()
	for s in [-1,1]:
		var x = s*0.135
		box(Vector3(x,0.12,s*0.12-0.05),Vector3(.19,.21,.34),BLACK)
		box(Vector3(x,.36,s*.12),Vector3(.17,.34,.19),WHITE,Vector3(-s*.14,0,0))
		box(Vector3(x,.54,s*.08-.09),Vector3(.18,.15,.13),EDGE)
		box(Vector3(x,.71,s*.03),Vector3(.2,.37,.22),DARK,Vector3(-s*.2,0,0))
		box(Vector3(x+s*.045,.72,s*.03),Vector3(.15,.26,.23),WHITE)
		box(Vector3(s*.304,1.31,-.03),Vector3(.19,.3,.23),BLUE,Vector3(.2,0,s*.14))
		box(Vector3(s*.28,1.15,-.2),Vector3(.15,.16,.37),WHITE,Vector3(.33,-s*.25,0))
		box(Vector3(s*.2,1.22,-.38),Vector3(.14,.14,.17),DARK)
	tube(Vector3(0,1.12,0),.285,.56,DARK,Vector3.ZERO,1.08,6)
	box(Vector3(0,1.32,-.12),Vector3(.47,.25,.3),WHITE)
	box(Vector3(0,1.32,-.275),Vector3(.1,.24,.02),BLUE)
	box(Vector3(0,1.21,.29),Vector3(.4,.51,.22),EDGE)
	box(Vector3(0,1.23,.41),Vector3(.31,.36,.06),BLUE)
	box(Vector3(0,1.32,.45),Vector3(.23,.05,.024),LIGHT)
	tube(Vector3(0,1.66,0),.224,.29,WHITE,Vector3.ZERO,.94)
	tube(Vector3(0,1.83,0),.211,.08,WHITE,Vector3.ZERO,.66)
	box(Vector3(0,1.70,-.19),Vector3(.35,.116,.087),BLACK)
	box(Vector3(0,1.71,-.24),Vector3(.29,.048,.025),LIGHT)
	box(Vector3(0,1.87,0),Vector3(.084,.025,.27),BLUE)
	box(Vector3(.11,1.33,-.45),Vector3(.13,.14,.68),BLACK)
	box(Vector3(.11,1.43,-.42),Vector3(.085,.061,.16),EDGE)
	box(Vector3(.11,1.33,-.94),Vector3(.061,.067,.35),EDGE)
	match role:
		"MG":
			box(Vector3(.11,1.30,-.76),Vector3(.32,.23,.55),DARK)
			box(Vector3(.19,1.29,-1.02),Vector3(.17,.18,.39),EDGE)
		"Pioniere":
			box(Vector3(0,1.15,.42),Vector3(.44,.55,.31),Color("e19248"))
			box(Vector3(-.25,1.48,.47),Vector3(.10,.59,.09),EDGE,Vector3(0,0,.24))
		"Sanitäter":
			box(Vector3(0,1.20,.47),Vector3(.47,.47,.23),Color("e7e7dc"))
			box(Vector3(0,1.20,.594),Vector3(.28,.071,.02),Color("c14b45"))
			box(Vector3(0,1.20,.597),Vector3(.071,.29,.02),Color("c14b45"))
		"Panzerjäger":
			tube(Vector3(.31,1.60,-.12),.105,1.45,EDGE,Vector3(PI/2,0,0))
			tube(Vector3(.31,1.60,.66),.16,.25,DARK,Vector3(PI/2,0,0))
			tube(Vector3(.31,1.60,-.95),.085,.32,BLUE,Vector3(-PI/2,0,0),.1)
			for x in [-.12,.12]: tube(Vector3(x,1.45,.50),.065,.75,BLUE)
		"Scharfschütze":
			box(Vector3(.11,1.35,-1.18),Vector3(.045,.05,.95),EDGE)
			box(Vector3(.11,1.35,-1.66),Vector3(.075,.08,.16),WHITE)
			tube(Vector3(.11,1.50,-.42),.045,.34,BLACK,Vector3(PI/2,0,0))
			box(Vector3(0,1.25,.40),Vector3(.52,.72,.07),Color("55654c"))
		"Schildträger":
			box(Vector3(0,1.3,.46),Vector3(.52,.75,.34),WHITE)
			tube(Vector3(0,2.0,.46),.05,.7,DARK)
			for i in 3: tube(Vector3(0,1.8+i*.2,.46),.13,.05,LIGHT)
			tube(Vector3(0,2.42,.46),.13,.24,LIGHT,Vector3.ZERO,.5,10)
		"Aufklärer":
			box(Vector3(0,1.72,-.26),Vector3(.42,.14,.12),Color("55755b"))
			box(Vector3(-.23,1.79,.42),Vector3(.034,.65,.034),DARK)
			box(Vector3(-.23,2.095,.42),Vector3(.051,.052,.051),LIGHT)
	return finish()

func transporter():
	begin()
	box(Vector3(0,1.55,.45),Vector3(3.3,1.15,5.0),WHITE)
	box(Vector3(0,1.0,.1),Vector3(2.7,.7,5.6),DARK)
	box(Vector3(0,1.42,-2.45),Vector3(3.2,.5,1.6),WHITE,Vector3(-.42,0,0))
	box(Vector3(0,1.02,-2.85),Vector3(3.0,.6,.9),EDGE,Vector3(.4,0,0))
	box(Vector3(0,2.16,.7),Vector3(2.8,.16,4.3),EDGE)
	box(Vector3(0,1.5,3.0),Vector3(2.3,1.0,.12),DARK)
	for s in [-1,1]:
		box(Vector3(s*1.67,1.62,1.3),Vector3(.08,.62,1.5),BLUE)
		for j in 3: box(Vector3(s*1.69,1.86,-.9+j*.75),Vector3(.06,.16,.48),LIGHT)
		box(Vector3(s*1.05,1.44,-3.02),Vector3(.5,.15,.1),LIGHT)
		for j in 4:
			var z=-2.15+j*1.45
			tube(Vector3(s*1.62,.56,z),.56,.5,BLACK,Vector3(0,0,PI/2),1.0,14)
			tube(Vector3(s*1.9,.56,z),.3,.06,EDGE,Vector3(0,0,PI/2),1.0,10)
			box(Vector3(s*1.7,1.15,z),Vector3(.7,.12,1.3),EDGE)
	return finish()

func turret_apc():
	begin()
	tube(Vector3(0,.62,0),.82,.5,WHITE,Vector3.ZERO,.74,8)
	box(Vector3(0,.66,-.62),Vector3(.5,.34,.6),BLUE)
	for s in [-1,1]: tube(Vector3(s*.13,.68,-1.45),.055,1.5,DARK,Vector3(PI/2,0,0))
	box(Vector3(.45,1.0,0),Vector3(.3,.22,.3),DARK)
	return finish()

func turret_flak():
	begin()
	tube(Vector3.ZERO,1.6,.3,DARK)
	box(Vector3(0,.55,.2),Vector3(2.2,.95,2.4),WHITE)
	box(Vector3(0,1.1,.5),Vector3(1.5,.2,1.5),EDGE)
	box(Vector3(0,1.7,1.0),Vector3(1.5,.7,.1),EDGE)
	for j in 5: box(Vector3(-.56+j*.28,1.7,.93),Vector3(.13,.52,.05),LIGHT)
	for s in [-1,1]:
		box(Vector3(s*1.45,.75,0),Vector3(.62,.8,1.4),BLUE)
		for x in [-.13,.13]:
			tube(Vector3(s*1.45+x,1.0,-1.9),.075,2.9,DARK,Vector3(PI/2-.12,0,0))
			for j in 3: tube(Vector3(s*1.45+x,.97+j*.07,-1.5-j*.55),.12,.1,LIGHT,Vector3(PI/2-.12,0,0))
	return finish()

func turret_art():
	begin()
	tube(Vector3.ZERO,1.7,.3,DARK)
	box(Vector3(0,.95,.75),Vector3(3.0,1.6,3.5),WHITE)
	box(Vector3(0,1.1,-1.05),Vector3(2.5,1.1,.5),WHITE,Vector3(-.35,0,0))
	for s in [-1,1]: box(Vector3(s*1.52,1.0,1.0),Vector3(.08,.8,2.0),BLUE)
	box(Vector3(0,1.8,1.0),Vector3(1.4,.14,1.5),EDGE)
	var axis=Vector3(0,.64,-.77)
	for seg in [[1.0,.34,1.6,EDGE],[3.0,.2,3.4,DARK],[5.0,.26,.7,EDGE]]:
		tube(Vector3(0,1.15,-1.0)+axis*seg[0],seg[1],seg[2],seg[3],Vector3(-.877,0,0))
	for j in 3: tube(Vector3(0,1.15,-1.0)+axis*(2.0+j*.9),.25,.14,LIGHT,Vector3(-.877,0,0))
	return finish()

func turret_flame():
	begin()
	tube(Vector3.ZERO,1.69,.29,DARK)
	tube(Vector3(0,.5,0),1.75,.8,WHITE,Vector3.ZERO,.82)
	for s in [-1,1]:
		tube(Vector3(s*.7,.75,1.5),.5,1.9,BLUE,Vector3(PI/2,0,0),1.0,10)
		tube(Vector3(s*.35,.55,-2.3),.14,1.8,DARK,Vector3(PI/2,0,0))
		tube(Vector3(s*.35,.55,-3.25),.2,.3,Color("ffb04a"),Vector3(PI/2,0,0))
	return finish()

func tank():
	begin()
	box(Vector3(-.92,1.35,-2.86),Vector3(.44,.38,.54),DARK)
	tube(Vector3(-.92,1.35,-3.38),.085,.89,EDGE,Vector3(PI/2,0,0))
	box(Vector3(0,1.04,0),Vector3(3.42,1.1,5.7),EDGE)
	box(Vector3(0,1.48,0),Vector3(3.7,.45,5.95),WHITE)
	box(Vector3(0,1.21,-3.04),Vector3(3.28,.6,.79),WHITE,Vector3(-.44,0,0))
	for s in [-1,1]:
		var x = s*1.72
		box(Vector3(x,.63,0),Vector3(.81,1.03,5.82),BLACK)
		for j in 9:
			tube(Vector3(x+s*.3,.59,j*.65-2.6),.42,.27,EDGE,Vector3(0,0,PI/2))
			tube(Vector3(x+s*.45,.59,j*.65-2.6),.21,.06,DARK,Vector3(0,0,PI/2))
		for j in 4:
			box(Vector3(x,1.4,j*1.47-2.21),Vector3(1,.7,1.42),BLUE if j in [1,2] else WHITE)
		box(Vector3(x,1.41,-2.945),Vector3(.42,.13,.06),LIGHT)
		box(Vector3(x,1.41,2.945),Vector3(.38,.09,.06),Color.ORANGE_RED)
		for j in 4:
			for u in [-.5,.5]:
				box(Vector3(x+s*.51,1.5,j*1.47-2.21+u),Vector3(.06,.085,.085),DARK)
			box(Vector3(x,1.78,j*1.47-2.21),Vector3(.55,.05,1.22),EDGE)
		for j in 9:
			box(Vector3(.81*s,1.73,1.6+j*.139),Vector3(1.02,.08,.08),DARK)
	return finish()

func turret(with_gun=true):
	begin()
	tube(Vector3.ZERO,1.69,.29,DARK)
	tube(Vector3(0,.56,0),1.85,.88,WHITE,Vector3.ZERO,.84)
	tube(Vector3(0,1,0),1.57,.14,EDGE)
	for j in 5:
		box(Vector3(.0,1.1,.24+j*.16),Vector3(.65,.08,.08),DARK)
	for s in [-1,1]:
		box(Vector3(s*1.56,.62,.03),Vector3(.22,.44,1.59),BLUE)
		box(Vector3(.95*s,.52,1.48),Vector3(.76,.49,.48),DARK)
		tube(Vector3(s*.87,1.69,.74),.027,1.53,BLACK)
		tube(Vector3(s*.62,1.1,.26),.42,.14,DARK)
		tube(Vector3(s*.62,1.2,.26),.39,.12,WHITE)
	box(Vector3(.84,1.31,-.6),Vector3(.55,.41,.61),DARK)
	box(Vector3(.84,1.32,-.914),Vector3(.42,.18,.04),LIGHT)
	box(Vector3(0,.55,-1.62),Vector3(.93,.8,.82),BLUE)
	if with_gun: gun_tube()
	# Bord-MG auf der Luke und koaxiales MG rechts neben dem Rohr.
	box(Vector3(-.84,1.32,-.32),Vector3(.32,.54,.41),DARK)
	tube(Vector3(-.84,1.61,-.87),.082,1.13,DARK,Vector3(PI/2,0,0))
	box(Vector3(-1.04,1.48,-.43),Vector3(.28,.28,.40),EDGE)
	box(Vector3(.5,.63,-1.89),Vector3(.20,.20,.53),DARK)
	tube(Vector3(.5,.63,-2.36),.065,.62,EDGE,Vector3(PI/2,0,0))
	return finish()

func gun_tube():
	for seg in [[-2.31,.27,1.17,WHITE],[-4.12,.15,2.6,DARK],[-5.47,.22,.73,EDGE],[-5.79,.23,.09,LIGHT]]:
		tube(Vector3(0,.62,seg[0]),seg[1],seg[2],seg[3],Vector3(PI/2,0,0))

func barrel():
	begin()
	gun_tube()
	return finish()

func barricade():
	begin()
	box(Vector3(0,.4,0),Vector3(2.42,.8,.46),EDGE)
	for s in [-1,1]:
		box(Vector3(s*1.1,.42,0),Vector3(.12,.84,.59),DARK)
	for j in 3:
		box(Vector3((j-1)*.81,.87,0),Vector3(.78,.22,.64),TAN,Vector3(0,j*.06,0))
	return finish()

func frigate_ramp():
	begin()
	box(Vector3(0,.63,6.12),Vector3(1.95,.13,2.4),EDGE,Vector3(.34,0,0))
	for side in [-1,1]:
		box(Vector3(side*.91,.72,6.12),Vector3(.085,.11,2.4),BLUE,Vector3(.34,0,0))
		box(Vector3(side*.82,.23,7.18),Vector3(.13,.07,.17),LIGHT)
	for i in 6:
		box(Vector3(0,1.0-i*.13,5.08+i*.39),Vector3(1.71,.045,.045),DARK)
	return finish()

func mg_nest():
	begin()
	var steel=Color("343e49")
	var dark=Color("1a232e")
	tube(Vector3.UP*.055,1.96,.11,steel,Vector3.ZERO,1,24)
	for row in 3:
		for i in 15:
			var angle=(i-7+(.24 if row==1 else 0.0))*.29
			var pos=Vector3(0,.15+row*.27,-2).rotated(Vector3.UP,angle)
			var cloth=Color("b19a70").darkened(.035*((row+i)%4))
			box(pos,Vector3(.56,.265,.48),cloth,Vector3(0,angle,0))
			for side in [-1,1]:
				tube(pos+Vector3(.245*side,0,0).rotated(Vector3.UP,angle),.13,.46,cloth,Vector3(PI/2,angle,0))
	tube(Vector3(0,.55,-1.62),.095,1.0,dark)
	tube(Vector3(0,1.0,-1.62),.21,.1,steel)
	box(Vector3(0,1.16,-1.62),Vector3(.32,.27,.87),steel)
	box(Vector3(0,1.16,-1.07),Vector3(.19,.16,.37),dark)
	box(Vector3(-.32,1.09,-1.65),Vector3(.33,.4,.52),Color("586041"))
	for i in 5: box(Vector3(-.20,1.25,-1.48-i*.065),Vector3(.22,.04,.05),Color("daa44b"))
	tube(Vector3(0,1.19,-2.62),.064,1.26,dark,Vector3(PI/2,0,0))
	for i in 6: tube(Vector3(0,1.19,-2.06-i*.095),.092,.05,steel,Vector3(PI/2,0,0))
	tube(Vector3(0,1.19,-3.22),.095,.24,steel,Vector3(PI/2,0,0))
	box(Vector3(0,1.38,-1.62),Vector3(.06,.17,.1),dark)
	return finish()
