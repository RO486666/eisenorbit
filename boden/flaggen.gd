extends RefCounted
## Flaggenstellungen: Mast, Tuch und Sandsackring statt bloßer Kreise am Boden.

const OWN=Color("3fa9ff")
const FOE=Color("e0452f")
const NEUTRAL=Color("d9d2bd")
const TOP=7.2
var poles=[]
var pole_mesh
var lamp_mesh

func nests(f,center):
	# Zwei kurze Bögen nach Westen und Osten, die Straßen bleiben frei.
	for side in [-1,1]:
		for turn in [-.62,.62]:
			var mid=center+Vector3(side*7.2,0,0).rotated(Vector3.UP,turn)
			if f.front.on_road(mid,4.6): continue
			var path=PackedVector3Array()
			for i in 3: path.append(mid+Vector3(0,0,(i-1)*2.4).rotated(Vector3.UP,turn))
			f.build(path,false)

func raise(f,point):
	if pole_mesh==null:
		var kit=f.kit
		kit.begin()
		kit.tube(Vector3(0,.16,0),1.15,.32,kit.DARK,Vector3.ZERO,.86,8)
		kit.tube(Vector3(0,.38,0),.62,.3,kit.WHITE,Vector3.ZERO,.8,8)
		for i in 4:
			var a=i*PI/2+PI/4
			kit.box(Vector3(cos(a)*.95,.2,sin(a)*.95),Vector3(.5,.34,.5),kit.EDGE,Vector3(0,-a,0))
		kit.tube(Vector3(0,TOP*.5+.3,0),.085,TOP,kit.WHITE,Vector3.ZERO,.75,8)
		kit.tube(Vector3(0,TOP+.4,0),.16,.22,kit.EDGE,Vector3.ZERO,.6,8)
		kit.box(Vector3(.1,2.1,0),Vector3(.3,.5,.34),kit.DARK)
		pole_mesh=kit.finish()
		lamp_mesh=TorusMesh.new()
		lamp_mesh.inner_radius=.78
		lamp_mesh.outer_radius=.9
		lamp_mesh.rings=24
		lamp_mesh.ring_segments=6
	var root=Node3D.new()
	f.add_child(root)
	root.position=point.pos
	root.add_child(f.body(pole_mesh))
	var lamp=f.body(lamp_mesh)
	lamp.material_override=f.color_mat(NEUTRAL)
	lamp.position.y=.36
	lamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lamp)
	var plane=PlaneMesh.new()
	plane.orientation=PlaneMesh.FACE_Z
	plane.size=Vector2(3.1,1.75)
	plane.subdivide_width=14
	plane.subdivide_depth=5
	var cloth=f.body(plane)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/tuch.gdshader")
	mat.set_shader_parameter("seed",point.pos.x)
	cloth.material_override=mat
	root.add_child(cloth)
	point.marker.hide()
	poles.append({"point":point,"cloth":cloth,"lamp":lamp,"owner":-9})

func tick(f):
	for p in poles:
		var point=p.point
		# Das Tuch sinkt beim Umkämpfen und steigt in der neuen Farbe wieder auf.
		var share=absf(point.progress)/10.0
		p.cloth.position=Vector3(1.62,lerpf(2.2,TOP-.55,share),0)
		var owner=1 if point.progress>0 else -1 if point.progress<0 else 0
		if owner==p.owner: continue
		p.owner=owner
		var volk=f.front.volk
		# Jede Fraktion hisst ihr eigenes Tuch. Nur wenn beide gleich aussähen, nimmt der Gegner Rot.
		const CLOTH={"union":OWN,"dominat":Color("c8402a"),"vael":Color("2fb89b"),"schwarm":Color("9ccb3a")}
		var color=CLOTH[volk.own] if owner>0 else CLOTH[volk.kind] if volk.kind!=volk.own else Color("e8a02c") if volk.own=="dominat" else FOE
		if owner==0: color=NEUTRAL
		p.cloth.material_override.set_shader_parameter("color",color)
		p.cloth.material_override.set_shader_parameter("folk",["dominat","vael","schwarm","union"].find(volk.own if owner>0 else volk.kind))
		# Der Ring am Boden sagt immer gleich, wem die Flagge gehört.
		p.lamp.material_override.albedo_color=OWN if owner>0 else FOE if owner<0 else NEUTRAL
