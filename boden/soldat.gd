extends "res://boden/modelle.gd"
## Soldaten mit echten Bewegungen. Jedes Panzerteil hängt an einem Knochen, der Shader liest die Haltung
## aus einer kleinen Datei. So laufen Hunderte Figuren mit je einem Zeichenaufruf pro Trupp.
## Bewegungen: Universal Animation Library 1 und 2 von Quaternius (CC0), Liegen und Waffenhaltung selbst gebaut.

enum {HIP,BELLY,CHEST,HEAD,ARM_L,ARM_R,FORE_L,FORE_R,THIGH_L,THIGH_R,SHIN_L,SHIN_R,FOOT_L,FOOT_R,GUN}
const PAINT={
	"union":{"plate":Color("dde3e3"),"dim":Color("a3afb5"),"suit":Color("2a3540"),"tint":Color("3a80f2"),"glow":Color("9cf2ff")},
	"dominat":{"plate":Color("a39a94"),"dim":Color("78706c"),"suit":Color("2c2527"),"tint":Color("f0482f"),"glow":Color("ffc08a")},
	"vael":{"plate":Color("dcdccf"),"dim":Color("9fa8a2"),"suit":Color("2a3436"),"tint":Color("2cc4a6"),"glow":Color("b8ffe6")},
}
var bone=0
var p_={}

static func prepare():
	# Die Textur hängt am Szenenbaum, damit sie beim Beenden rechtzeitig verschwindet.
	var tree=Engine.get_main_loop()
	var home=tree.root
	if home.has_meta("haltungen"): return home.get_meta("haltungen")
	var info=JSON.parse_string(FileAccess.get_file_as_string("res://boden/soldat_haltung.json"))
	home.set_meta("folgen",info.folgen)
	var image=Image.create_from_data(int(info.knochen)*3,int(info.zeilen),false,Image.FORMAT_RGBAF,FileAccess.get_file_as_bytes("res://boden/soldat_haltung.bin"))
	var texture=ImageTexture.create_from_image(image)
	home.set_meta("haltungen",texture)
	# Vom Handy kommt eine Textur mit Kommazahlen nicht unbeschadet zurück, darum bleibt das Bild hier liegen.
	home.set_meta("haltungsbild",image)
	return texture

static func material():
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/soldat.gdshader")
	mat.set_shader_parameter("poses",prepare())
	return mat

static func statue(mesh,clip,t=.3):
	# Festes Modell in einer Haltung, für Symbole, Vorschau und Aufstellungen.
	prepare()
	var image=Engine.get_main_loop().root.get_meta("haltungsbild")
	var bones=[]
	var line=roundi(row(clip,t))
	for b in 15:
		var x=image.get_pixel(b*3,line)
		var y=image.get_pixel(b*3+1,line)
		var z=image.get_pixel(b*3+2,line)
		bones.append(Transform3D(Basis(Vector3(x.r,y.r,z.r),Vector3(x.g,y.g,z.g),Vector3(x.b,y.b,z.b)),Vector3(x.a,y.a,z.a)))
	var a=mesh.surface_get_arrays(0)
	var points=a[Mesh.ARRAY_VERTEX]
	var normals=a[Mesh.ARRAY_NORMAL]
	for i in points.size():
		var bone_=bones[roundi(a[Mesh.ARRAY_TEX_UV][i].x)]
		points[i]=bone_*points[i]
		normals[i]=(bone_.basis*normals[i]).normalized()
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_NORMAL]=normals
	var solid=ArrayMesh.new()
	solid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var paint=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.roughness=.6
	solid.surface_set_material(0,paint)
	return solid

static func row(clip,t):
	# Zeile in der Haltungsdatei, t läuft von 0 bis 1.
	prepare()
	var c=Engine.get_main_loop().root.get_meta("folgen")[clip]
	return c[0]+clampf(t,0,1)*c[1]

func part(m,pos,col,angles=Vector3.ZERO):
	var a=preload("res://boden/formen.gd").of(m)
	var basis=Basis.from_euler(angles)
	var shade=col.srgb_to_linear()
	for i in a[Mesh.ARRAY_INDEX]:
		surface.set_color(shade)
		surface.set_uv(Vector2(bone,0))
		surface.set_normal(basis*a[Mesh.ARRAY_NORMAL][i])
		surface.add_vertex(pos+basis*a[Mesh.ARRAY_VERTEX][i])

func slab(p,bottom,top,height,c,rot=Vector3.ZERO,cut=.22):
	# Achteckige Panzerplatte: unten und oben eigene Breite und Tiefe, flache Kanten.
	var basis=Basis.from_euler(rot)
	var rings=[]
	for k in 2:
		var s=bottom if k==0 else top
		var x=s.x*.5
		var z=s.y*.5
		var e=minf(s.x,s.y)*cut
		var ring=[]
		for q in [[x,z-e],[x-e,z],[-x+e,z],[-x,z-e],[-x,-z+e],[-x+e,-z],[x-e,-z],[x,-z+e]]:
			ring.append(p+basis*Vector3(q[0],(k-.5)*height,q[1]))
		rings.append(ring)
	var shade=c.srgb_to_linear()
	var tri=func(a,b,d):
		var n=(d-a).cross(b-a).normalized()
		for v in [a,b,d]:
			surface.set_color(shade)
			surface.set_uv(Vector2(bone,0))
			surface.set_normal(n)
			surface.add_vertex(v)
	for i in 8:
		var j=(i+1)%8
		tri.call(rings[0][i],rings[0][j],rings[1][j])
		tri.call(rings[0][i],rings[1][j],rings[1][i])
	for i in range(1,7):
		tri.call(rings[1][0],rings[1][i],rings[1][i+1])
		tri.call(rings[0][0],rings[0][i+1],rings[0][i])

func limb(a,b,bottom,top,c,grow=Vector2.ONE):
	# Platte entlang eines Knochens von a nach b.
	var dir=b-a
	var y=dir.normalized()
	var x=Vector3.BACK.cross(y).normalized() if absf(y.z)<.9 else Vector3.RIGHT
	slab((a+b)*.5,bottom*grow,top*grow,dir.length(),c,Basis(x,y,x.cross(y)).get_euler())

func build(side,role="",tone=null):
	# tone färbt die Streifen um, wenn beide Seiten dieselbe Fraktion haben.
	p_=PAINT[side].duplicate()
	if tone!=null: p_.tint=tone
	var plate=p_.plate
	var dim=p_.dim
	var suit=p_.suit
	var tint=p_.tint
	var glow=p_.glow
	begin()
	bone=HIP
	slab(Vector3(0,.96,.03),Vector2(.30,.22),Vector2(.34,.24),.20,suit)
	slab(Vector3(0,.93,-.10),Vector2(.09,.05),Vector2(.14,.06),.20,plate)
	for s in [-1,1]: slab(Vector3(s*.18,.97,.02),Vector2(.08,.16),Vector2(.09,.18),.15,dim)
	slab(Vector3(0,1.01,.13),Vector2(.22,.08),Vector2(.24,.10),.10,dim)
	bone=BELLY
	slab(Vector3(0,1.14,.01),Vector2(.28,.20),Vector2(.32,.23),.20,suit)
	for i in 2: slab(Vector3(0,1.09+i*.085,-.10),Vector2(.21+.03*i,.07),Vector2(.23+.03*i,.08),.065,plate)
	bone=CHEST
	slab(Vector3(0,1.34,.02),Vector2(.34,.25),Vector2(.44,.27),.30,suit)
	slab(Vector3(0,1.36,-.11),Vector2(.28,.10),Vector2(.40,.11),.22,plate)
	slab(Vector3(0,1.37,-.17),Vector2(.07,.03),Vector2(.11,.03),.15,tint)
	slab(Vector3(0,1.385,-.188),Vector2(.04,.02),Vector2(.06,.02),.075,glow)
	slab(Vector3(0,1.36,.19),Vector2(.30,.14),Vector2(.34,.15),.34,dim)
	slab(Vector3(0,1.40,.27),Vector2(.18,.04),Vector2(.20,.04),.16,tint)
	slab(Vector3(0,1.50,.01),Vector2(.20,.18),Vector2(.14,.14),.08,suit)
	tube(Vector3(-.13,1.66,.22),.007,.42,suit,Vector3.ZERO,1.0,4)
	bone=HEAD
	slab(Vector3(0,1.64,.0),Vector2(.17,.20),Vector2(.23,.26),.14,plate)
	slab(Vector3(0,1.76,.01),Vector2(.24,.27),Vector2(.15,.18),.14,plate)
	slab(Vector3(0,1.69,-.125),Vector2(.20,.05),Vector2(.21,.05),.075,suit)
	slab(Vector3(0,1.70,-.15),Vector2(.18,.025),Vector2(.19,.025),.042,glow)
	slab(Vector3(0,1.60,-.12),Vector2(.07,.06),Vector2(.11,.07),.07,dim)
	slab(Vector3(0,1.845,.0),Vector2(.05,.22),Vector2(.03,.14),.045,tint)
	for s in [-1,1]: tube(Vector3(s*.13,1.66,.01),.045,.035,suit,Vector3(0,0,PI/2),1.0,8)
	for s in [-1,1]:
		var arm=ARM_L if s<0 else ARM_R
		bone=arm
		limb(Vector3(s*.19,1.441,.065),Vector3(s*.46,1.441,.07),Vector2(.11,.12),Vector2(.09,.10),suit)
		limb(Vector3(s*.27,1.441,.06),Vector3(s*.43,1.441,.065),Vector2(.14,.14),Vector2(.11,.12),plate if s>0 or side!="union" else dim)
		limb(Vector3(s*.13,1.465,.06),Vector3(s*.30,1.475,.06),Vector2(.20,.23),Vector2(.14,.17),tint if s<0 else plate)
		bone=arm+2
		limb(Vector3(s*.45,1.441,.07),Vector3(s*.74,1.441,.065),Vector2(.09,.10),Vector2(.07,.07),suit)
		limb(Vector3(s*.50,1.441,.07),Vector3(s*.68,1.441,.067),Vector2(.13,.13),Vector2(.10,.10),plate)
		slab(Vector3(s*.465,1.441,.12),Vector2(.10,.05),Vector2(.08,.04),.10,dim)
		slab(Vector3(s*.79,1.441,.06),Vector2(.10,.08),Vector2(.09,.07),.09,suit)
		bone=THIGH_L if s<0 else THIGH_R
		limb(Vector3(s*.09,.95,.0),Vector3(s*.09,.53,.0),Vector2(.17,.19),Vector2(.12,.14),suit)
		limb(Vector3(s*.105,.87,-.015),Vector3(s*.10,.60,-.01),Vector2(.17,.19),Vector2(.14,.16),plate)
		bone=SHIN_L if s<0 else SHIN_R
		limb(Vector3(s*.09,.54,.0),Vector3(s*.09,.10,.03),Vector2(.12,.13),Vector2(.09,.10),suit)
		limb(Vector3(s*.09,.45,-.01),Vector3(s*.09,.13,.02),Vector2(.15,.17),Vector2(.11,.13),plate)
		slab(Vector3(s*.09,.525,-.07),Vector2(.11,.06),Vector2(.12,.07),.14,tint if s<0 else dim)
		bone=FOOT_L if s<0 else FOOT_R
		slab(Vector3(s*.09,.055,-.035),Vector2(.12,.30),Vector2(.10,.20),.11,dim)
		slab(Vector3(s*.09,.012,-.035),Vector2(.125,.31),Vector2(.125,.31),.03,suit)
	match side:
		"dominat":
			bone=HEAD
			for s in [-1,1]:
				tube(Vector3(s*.15,1.82,.0),.034,.13,plate,Vector3(0,0,-s*.95),.75,6)
				tube(Vector3(s*.215,1.92,-.01),.026,.17,plate,Vector3(0,0,-s*.12),.05,6)
			slab(Vector3(0,1.60,-.155),Vector2(.05,.02),Vector2(.08,.02),.035,glow)
			for s in [-1,1]:
				bone=ARM_L if s<0 else ARM_R
				for i in 3: tube(Vector3(s*(.17+i*.055),1.62,.03+i*.035),.022,.19,dim.lightened(.25),Vector3(.3,0,-s*(.15+i*.25)),.05,5)
		"vael":
			bone=HEAD
			slab(Vector3(0,1.84,.06),Vector2(.09,.34),Vector2(.05,.22),.09,plate,Vector3(-.25,0,0))
			for s in [-1,1]:
				bone=ARM_L if s<0 else ARM_R
				tube(Vector3(s*.30,1.55,.09),.09,.30,tint,Vector3(.35,0,-s*1.1),.05,6)
	gear(side,role)
	return finish_rig()

func gear(side,role):
	var plate=p_.plate
	var dim=p_.dim
	var suit=p_.suit
	var tint=p_.tint
	var glow=p_.glow
	var rings=func(from,step,n,r):
		for i in n: tube(Vector3(0,.03,from-step*i),r,.022,glow,Vector3(PI/2,0,0),1.0,8)
	bone=GUN
	match role:
		"MG","Feind-MG":
			slab(Vector3(0,.02,-.08),Vector2(.11,.40),Vector2(.10,.42),.15,plate)
			tube(Vector3(0,.03,-.52),.062,.50,suit,Vector3(PI/2,0,0),1.0,6)
			for i in 3: tube(Vector3(0,.03,-.36-i*.17),.082,.035,dim,Vector3(PI/2,0,0),1.0,8)
			slab(Vector3(0,-.14,-.14),Vector2(.17,.20),Vector2(.17,.20),.17,tint)
			slab(Vector3(0,.0,.20),Vector2(.06,.18),Vector2(.06,.20),.12,suit)
		"Panzerjäger":
			tube(Vector3(.03,.10,-.02),.088,1.05,plate,Vector3(PI/2,0,0),1.0,8)
			tube(Vector3(.03,.10,.56),.13,.20,suit,Vector3(PI/2,0,0),.65,8)
			tube(Vector3(.03,.10,-.44),.094,.10,tint,Vector3(PI/2,0,0),1.0,8)
			tube(Vector3(.03,.10,-.66),.072,.26,tint,Vector3(-PI/2,0,0),.04,8)
			slab(Vector3(-.08,.14,-.12),Vector2(.05,.14),Vector2(.05,.12),.08,suit)
			slab(Vector3(-.08,.145,-.195),Vector2(.035,.01),Vector2(.035,.01),.035,glow)
			bone=CHEST
			for s in [-1,1]: tube(Vector3(s*.09,1.58,.27),.045,.50,tint,Vector3.ZERO,.1,6)
		"Scharfschütze":
			slab(Vector3(0,.0,-.06),Vector2(.06,.46),Vector2(.06,.48),.11,suit)
			tube(Vector3(0,.03,-.68),.018,.86,dim,Vector3(PI/2,0,0),1.0,6)
			rings.call(-.46,.17,3,.042)
			slab(Vector3(0,.03,-1.13),Vector2(.05,.13),Vector2(.05,.13),.05,plate)
			tube(Vector3(0,.12,-.10),.032,.28,dim,Vector3(PI/2,0,0),1.0,8)
			slab(Vector3(0,.12,-.245),Vector2(.045,.01),Vector2(.045,.01),.045,glow)
			bone=CHEST
			slab(Vector3(0,1.20,.24),Vector2(.44,.05),Vector2(.40,.06),.66,Color("4c5a45") if side=="union" else dim)
		_:
			slab(Vector3(0,.0,-.06),Vector2(.07,.36),Vector2(.06,.38),.12,plate)
			slab(Vector3(0,-.02,.18),Vector2(.05,.17),Vector2(.05,.20),.11,suit)
			slab(Vector3(0,.01,-.34),Vector2(.06,.24),Vector2(.05,.24),.085,suit)
			tube(Vector3(0,.02,-.56),.02,.24,dim,Vector3(PI/2,0,0),1.0,6)
			slab(Vector3(0,.02,-.68),Vector2(.045,.06),Vector2(.045,.06),.045,plate)
			slab(Vector3(0,-.11,-.13),Vector2(.045,.08),Vector2(.05,.09),.14,dim,Vector3(.15,0,0))
			slab(Vector3(0,.085,-.08),Vector2(.035,.12),Vector2(.035,.10),.05,suit)
			slab(Vector3(-.036,.02,-.10),Vector2(.008,.14),Vector2(.008,.14),.022,glow)
	bone=CHEST
	match role:
		"Pioniere":
			slab(Vector3(0,1.38,.33),Vector2(.34,.18),Vector2(.30,.16),.42,Color("d98d3a"))
			tube(Vector3(.14,1.70,.33),.03,.34,dim,Vector3.ZERO,1.0,6)
			tube(Vector3(.14,1.88,.22),.028,.24,dim,Vector3(PI/2-.3,0,0),.8,6)
			slab(Vector3(.14,1.84,.10),Vector2(.05,.03),Vector2(.05,.03),.05,glow)
		"Sanitäter":
			slab(Vector3(0,1.38,.33),Vector2(.36,.17),Vector2(.34,.16),.38,Color("eceee6"))
			slab(Vector3(0,1.38,.42),Vector2(.24,.012),Vector2(.24,.012),.07,Color("d8382f"))
			slab(Vector3(0,1.38,.422),Vector2(.07,.012),Vector2(.07,.012),.24,Color("d8382f"))
			bone=HEAD
			for s in [-1,1]: slab(Vector3(s*.128,1.76,.0),Vector2(.012,.09),Vector2(.012,.07),.09,Color("d8382f"))
			bone=ARM_R
			limb(Vector3(.315,1.441,.065),Vector3(.365,1.441,.065),Vector2(.155,.155),Vector2(.15,.15),Color("d8382f"))
		"Aufklärer":
			tube(Vector3(.12,1.78,.27),.012,.72,suit,Vector3.ZERO,1.0,4)
			slab(Vector3(.12,2.15,.27),Vector2(.05,.05),Vector2(.05,.05),.05,glow)
			bone=HEAD
			for s in [-1,1]: tube(Vector3(s*.055,1.72,-.19),.036,.12,suit,Vector3(PI/2,0,0),1.0,8)
			slab(Vector3(0,1.79,.02),Vector2(.30,.32),Vector2(.20,.24),.07,Color("52664c"))
		"Schildträger":
			slab(Vector3(0,1.42,.36),Vector2(.40,.24),Vector2(.36,.22),.56,plate)
			tube(Vector3(0,1.92,.36),.045,.48,suit,Vector3.ZERO,1.0,6)
			for i in 3: tube(Vector3(0,1.80+i*.13,.36),.10,.035,glow,Vector3.ZERO,1.0,10)
			tube(Vector3(0,2.20,.36),.085,.16,glow,Vector3.ZERO,.5,8)
		"Weber":
			for i in 5:
				var a=i*TAU/5
				tube(Vector3(cos(a)*.34,1.95+sin(a*2)*.07,.18+sin(a)*.30),.05,.22,glow,Vector3(0,0,cos(a)*.5),.1,6)

func finish_rig():
	surface.index()
	var mesh=surface.commit()
	# Weil der Shader die Figur bewegt, braucht das Netz einen großzügigen Rahmen.
	mesh.custom_aabb=AABB(Vector3(-1.6,-.3,-1.9),Vector3(3.2,3.0,3.8))
	return mesh

# ---- Bewegung ----

const STRIDE={"lauf":2.9,"sprint":4.0,"gang":1.9,"schleichen":1.9,"kriechen":1.15}

const ONCE={"treffer":1,"wurf":1}

static func frame(f,s,i,person,point,dt,walking,seated,at_cover,aiming):
	# Wählt die Haltung und gibt die Werte für den Shader zurück: Zeile, alte Zeile, Überblendung, Eigenart.
	var clip
	var now=f.battle.time
	var step=point.distance_to(person.get("seen",point))
	person.seen=point
	if walking: person.still=0.0
	else: person.still=person.get("still",1.0)+dt
	var moving=person.still<.10 and not seated
	var rise=-1.0
	var step_out=false
	var low=person.crouched or at_cover or s.stress>=1
	if seated: clip="sitzen"
	elif person.prone: clip="kriechen" if moving else "liegen"
	elif moving:
		clip="sprint" if person.get("sprint",false) else "schleichen" if person.crouched or s.stress>=1 else "lauf"
	elif f.rescue.jobs.has(person.id) or s.has("building") and s.pos.distance_to(s.goal)<1.3: clip="arbeit"
	elif person.get("throw_at",-9.0)>now-1.1: clip="wurf"
	elif person.get("hit_at",-9.0)>now-.33 and not low: clip="treffer"
	elif low:
		# Wie weit er sich aufrichtet, bestimmt die Höhe der Deckung vor ihm.
		var post=s.posts.get(i,f.EMPTY_POST) if s.line<0 else f.member_plan(s,i)
		var tall=f.ducken.shelter(person,post,point)
		var up=f.ducken.exposed(person,s.stress,aiming)
		rise=f.ducken.stance(tall,up)
		step_out=up and tall>0
		clip="knien" if rise<0 else "hocke"
	else: clip="zielen" if aiming else "ruhe"
	var c=f.front.volk.clips[clip]
	if clip!=person.get("clip",""):
		person.old_row=person.get("row",float(c[0]))
		person.mix=1.0 if person.has("clip") else 0.0
		person.clip=clip
		person.beat=fposmod(person.id*.371,1.0) if not ONCE.has(clip) else 0.0
		if clip=="hocke": person.beat=0.0 if person.get("rise",1.0)<0 else 1.0
	person.rise=rise if low and not moving else 1.0
	var out=person.get("peek",Vector3.ZERO)*.72 if step_out else Vector3.ZERO
	person.lean=person.get("lean",Vector3.ZERO).lerp(Vector3(out.x,0,out.z),minf(1,dt*7))
	if clip=="hocke": person.beat=move_toward(person.beat,rise,dt*3.4)
	elif STRIDE.has(clip): person.beat=fposmod(person.beat+step/STRIDE[clip],1.0)
	else: person.beat=minf(1,person.beat+dt/c[2]) if ONCE.has(clip) else fposmod(person.beat+dt/c[2],1.0)
	person.mix=maxf(0,person.mix-dt*5.5)
	person.row=c[0]+person.beat*c[1]
	return Color(person.row,person.get("old_row",person.row),person.mix,fposmod(person.id*.618,1.0))
