extends RefCounted
## Wetter mit Folgen und die Stimmung auf dem Schlachtfeld.
## sight: wie weit man sieht, aim: wie gut man trifft, pace: wie schnell Fahrzeuge vorankommen.

const KINDS={
	"Klar":{"sight":1.0,"aim":1.0,"pace":1.0,"fog":.0017,"haze":Color("aab6bd"),"top":Color("4677a3"),"low":Color("e6d3b8"),"sun":1.55,"tint":Color("ffe6c2"),"ambient":.42,"shade":Color("b4c8ee"),"drops":0,"wind":1.0,"hint":"Volle Sicht"},
	"Regen":{"sight":.78,"aim":.85,"pace":.85,"fog":.0048,"haze":Color("7d8a94"),"top":Color("45525f"),"low":Color("8b979f"),"sun":.50,"tint":Color("c9d6e4"),"ambient":.42,"shade":Color("a9bccd"),"drops":1400,"wind":1.7,"hint":"Kürzere Sicht, schlechtes Zielen, schwerer Boden"},
	"Nebel":{"sight":.55,"aim":.9,"pace":1.0,"fog":.0098,"haze":Color("a3adb0"),"top":Color("98a5aa"),"low":Color("c4cac7"),"sun":.48,"tint":Color("e6e8e2"),"ambient":.50,"shade":Color("c6d0d2"),"drops":0,"wind":.5,"hint":"Kaum Sicht, gut zum Anschleichen"},
	"Staubsturm":{"sight":.5,"aim":.7,"pace":.9,"fog":.0075,"haze":Color("a5835f"),"top":Color("85705a"),"low":Color("b0936f"),"sun":.70,"tint":Color("ffd0a0"),"ambient":.40,"shade":Color("c9b7a0"),"drops":1100,"wind":2.6,"hint":"Kaum Sicht, Schüsse gehen daneben"},
	"Schneesturm":{"sight":.5,"aim":.75,"pace":.8,"fog":.0090,"haze":Color("b9c6d2"),"top":Color("8496a8"),"low":Color("c3ced8"),"sun":.50,"tint":Color("dbe8f6"),"ambient":.46,"shade":Color("b6cae0"),"drops":1400,"wind":2.4,"hint":"Kaum Sicht, Fahrzeuge kommen schwer voran"},
	"Ascheregen":{"sight":.65,"aim":.85,"pace":.95,"fog":.0060,"haze":Color("6a5d57"),"top":Color("3d3836"),"low":Color("94705c"),"sun":.60,"tint":Color("ffc8a4"),"ambient":.48,"shade":Color("b8a8a0"),"drops":1000,"wind":1.1,"hint":"Asche nimmt die Sicht"},
	"Säureregen":{"sight":.7,"aim":.85,"pace":.9,"fog":.0062,"haze":Color("a8a45c"),"top":Color("6f7038"),"low":Color("c4bc70"),"sun":.60,"tint":Color("f0f0b0"),"ambient":.50,"shade":Color("c8cc98"),"drops":1400,"wind":1.5,"hint":"Kürzere Sicht, rutschiger Boden"},
	"Magnetsturm":{"sight":.7,"aim":.75,"pace":.95,"fog":.0048,"haze":Color("7c7490"),"top":Color("3b3a5c"),"low":Color("b08a9c"),"sun":.70,"tint":Color("e0d4ff"),"ambient":.48,"shade":Color("a8a4e0"),"drops":500,"wind":2.0,"hint":"Visiere flackern, Schüsse gehen daneben"},
	"Sonnensturm":{"sight":.75,"aim":.8,"pace":1.0,"fog":.0008,"haze":Color("6c5a4c"),"top":Color("0c0a10"),"low":Color("3a2a24"),"sun":2.1,"tint":Color("fff0d0"),"ambient":.36,"shade":Color("a8a0b0"),"drops":0,"wind":.6,"hint":"Grelles Licht stört die Visiere"},
	"Dämmerung":{"sight":.8,"aim":.95,"pace":1.0,"fog":.0026,"haze":Color("46506e"),"top":Color("1c2747"),"low":Color("d4714a"),"sun":.85,"tint":Color("ffb489"),"ambient":.58,"shade":Color("7f97d8"),"drops":0,"wind":.8,"hint":"Dunkler, Mündungsfeuer verrät jeden"},
}
# Jede Landschaft hat ihr eigenes Wetter und bei klarem Himmel ihr eigenes Licht.
const LIGHT=[{},
	{"fog":.0021,"haze":Color("d9b58e"),"top":Color("4d83a8"),"low":Color("f0d2a4"),"sun":1.62,"tint":Color("ffdca8"),"ambient":.44,"shade":Color("d8c3b4")},
	{"fog":.0024,"haze":Color("c3d2e0"),"top":Color("5d8fbd"),"low":Color("dfe9f2"),"sun":1.18,"tint":Color("fff0dc"),"ambient":.40,"shade":Color("a8c4ee")}]
var land=0
var f
var kind="Klar"
var sight=1.0
var aim=1.0
var pace=1.0
var now={}
var goal={}
var next=0.0
var rain
var dome
var air={"cover":.42,"dark":0.0}
const COVER={"Klar":.42,"Regen":.95,"Nebel":.9,"Staubsturm":1.0,"Schneesturm":1.0,"Dämmerung":.38,"Ascheregen":1.0,"Säureregen":1.0,"Magnetsturm":.8,"Sonnensturm":0.0}
func cover(title): return f.planet.light().get("cover",.42) if title=="Klar" or not f.planet.breath() and title=="Dämmerung" else COVER[title]
func gloom(title): return 1.0 if title in ["Dämmerung","Sonnensturm"] else f.planet.light().get("dark",0.0)
var rain_mat
var wrecks=0.0
var thunder=6.0
var ember=0.0
var wreckage=preload("res://boden/absturz.gd").new()
var rng=RandomNumberGenerator.new()

func setup(field):
	f=field
	rng.randomize()
	next=rng.randf_range(210,330)
	wreckage.setup(f)
	land=f.terrain_plan.climate
	if f.planet.id!="terra": f.wucht.DUST=Color(f.planet.tint("staub").lightened(.12),.46)
	air={"cover":cover("Klar"),"dark":gloom("Klar")}
	goal=look("Klar")
	now=goal.duplicate()
	var mesh=QuadMesh.new()
	mesh.size=Vector2.ONE
	rain_mat=ShaderMaterial.new()
	rain_mat.shader=preload("res://boden/regen.gdshader")
	mesh.material=rain_mat
	var multi=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=mesh
	multi.instance_count=1400 if f.finger==null else 500
	multi.custom_aabb=AABB(Vector3(-200,-10,-200),Vector3(400,120,400))
	for i in multi.instance_count: multi.set_instance_transform(i,Transform3D(Basis(),Vector3(rng.randf()*90,rng.randf()*34,rng.randf()*90)))
	rain=MultiMeshInstance3D.new()
	rain.multimesh=multi
	rain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.hide()
	f.add_child(rain)
	var env=f.scene_env
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_white=1.6
	env.glow_enabled=f.finger==null
	env.adjustment_enabled=true
	env.adjustment_saturation=1.16
	env.adjustment_contrast=1.07
	env.adjustment_brightness=1.05
	env.glow_intensity=.45
	env.glow_bloom=.02
	env.glow_hdr_threshold=.95
	f.scene_sun.rotation_degrees=Vector3(-32,53,0)
	heaven()
	paint()
	float_dust()

func heaven():
	var ball=SphereMesh.new()
	ball.radius=352+f.front.more
	ball.height=ball.radius*2
	ball.radial_segments=32
	ball.rings=20
	dome=f.body(ball)
	dome.custom_aabb=AABB(Vector3.ONE*-4000,Vector3.ONE*8000)
	dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/himmel.gdshader")
	var image=f.soil.duplicate()
	mat.set_shader_parameter("noise",ImageTexture.create_from_image(image))
	mat.set_shader_parameter("sun",f.scene_sun.global_basis.z)
	mat.set_shader_parameter("berg",f.planet.tint("berg"))
	dome.material_override=mat
	f.add_child(dome)

var motes
func float_dust():
	# Sporen, Funken, Asche, Schnee oder Leuchtkäfer schweben immer ein wenig in der Luft.
	var look_=f.planet.PARTICLES.get("sporen" if f.front.hive!=null else f.planet.now.get("teilchen",""))
	if look_==null or DisplayServer.get_name()=="headless": return
	motes=CPUParticles3D.new()
	var quad=QuadMesh.new()
	quad.size=Vector2.ONE*look_[2]*2
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo=true
	quad.material=mat
	motes.mesh=quad
	motes.amount=170 if f.finger==null else 60
	motes.lifetime=7
	motes.preprocess=7
	motes.local_coords=false
	motes.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents=Vector3(34,look_[3]*.5,26)
	motes.direction=Vector3(.6,signf(look_[1]),.2)
	motes.spread=35
	motes.gravity=Vector3.ZERO
	motes.initial_velocity_min=absf(look_[1])*.5
	motes.initial_velocity_max=absf(look_[1])*1.4
	motes.scale_amount_min=.5
	motes.scale_amount_max=1.3
	motes.color=Color(look_[0])
	var fade=Gradient.new()
	fade.offsets=[0,.2,.75,1]
	fade.colors=[Color(1,1,1,0),Color(1,1,1,.85),Color(1,1,1,.7),Color(1,1,1,0)]
	motes.color_ramp=fade
	motes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(motes)
	motes.position=f.focus+Vector3.UP*look_[3]*.5

func look(title):
	var out=plain(title)
	if f.front.hive==null: return out
	# Über einer befallenen Welt hängt giftiger Dunst.
	out=out.duplicate()
	for pair in [["haze",Color("7f8a52"),.34],["low",Color("8a7a4c"),.30],["top",Color("4a3a56"),.34],["shade",Color("5c4a68"),.35]]: out[pair[0]]=out[pair[0]].lerp(pair[1],pair[2])
	return out

func plain(title):
	var own=f.planet.light()
	if title=="Klar": return KINDS[title].merged(LIGHT[land],true).merged(own,true)
	var out=KINDS[title].duplicate()
	if own.is_empty(): return out
	# Auch Nebel und Sturm tragen die Farben ihres Planeten.
	for pair in [["haze",.6],["top",.65],["low",.55],["shade",.5],["tint",.4]]: out[pair[0]]=out[pair[0]].lerp(own[pair[0]],pair[1])
	out.sun=minf(out.sun,own.sun*.9)
	return out

func change(title,silent=false):
	if kind==title: return
	kind=title
	goal=look(title)
	next=f.battle.time+rng.randf_range(200,340)
	sight=goal.sight
	aim=goal.aim
	pace=goal.pace
	if goal.drops>0:
		var dust=title=="Staubsturm"
		var snow=title=="Schneesturm"
		var ash=title=="Ascheregen"
		var spark=title=="Magnetsturm"
		rain_mat.set_shader_parameter("fall",Vector3(26,-1.4,7) if dust else Vector3(15,-7,5) if snow else Vector3(3,-2.6,1.5) if ash else Vector3(34,-3,16) if spark else Vector3(5,-32,2))
		rain_mat.set_shader_parameter("color",Color(f.planet.tint("staub").lightened(.2),.16) if dust else Color(.95,.97,1,.75) if snow else Color(.20,.18,.17,.8) if ash else Color(.75,.70,1,.45) if spark else Color(.82,.88,.45,.34) if title=="Säureregen" else Color(.72,.82,.95,.30))
		rain_mat.set_shader_parameter("stretch",Vector3(.10,1.5,.1) if dust else Vector3(.10,.20,.10) if snow else Vector3(.085,.13,.085) if ash else Vector3(.025,.6,.02) if spark else Vector3(.02,1.0,.02))
		rain.multimesh.visible_instance_count=mini(goal.drops,rain.multimesh.instance_count)
		rain.show()
	else: rain.hide()
	for p in f.front.flags.poles: p.cloth.material_override.set_shader_parameter("wind",goal.wind)
	if not silent: f.life.news("Wetter: %s · %s"%[title,goal.hint],Color("a9d8ff"))

func cycle():
	var names=KINDS.keys()
	change(names[(names.find(kind)+1)%names.size()])

func paint():
	var sky=dome.material_override
	for key in ["top","low","haze"]: sky.set_shader_parameter(key,now[key])
	sky.set_shader_parameter("glow",now.tint*now.sun)
	sky.set_shader_parameter("cover",air.cover)
	sky.set_shader_parameter("dark",air.dark)
	sky.set_shader_parameter("wind",goal.wind)
	var env=f.scene_env
	env.fog_density=now.fog
	if f.planet.skin!=null: f.planet.skin.set_shader_parameter("dunst",now.haze)
	env.fog_light_color=now.haze
	env.fog_sky_affect=.6
	env.ambient_light_energy=now.ambient
	env.ambient_light_color=now.shade
	env.sky.sky_material.sky_top_color=now.top
	env.sky.sky_material.sky_horizon_color=now.low
	f.scene_sun.light_energy=now.sun
	f.scene_sun.light_color=now.tint

func tick(dt):
	if f.battle.time>next:
		# Meist klar, damit das Wetter etwas Besonderes bleibt.
		var names=f.front.gefahren.skies(f.planet.now.himmel,kind)
		change(names[rng.randi()%names.size()])
	if motes!=null: motes.position=Vector3(f.focus.x,motes.position.y,f.focus.z)
	if rain.visible: rain_mat.set_shader_parameter("center",Vector3(f.focus.x,0,f.focus.z))
	var moving=false
	for key in ["fog","sun","ambient"]:
		if not is_equal_approx(now[key],goal[key]):
			now[key]=move_toward(now[key],goal[key],dt*(.001 if key=="fog" else .09))
			moving=true
	for entry in [["cover",cover(kind)],["dark",gloom(kind)]]:
		if not is_equal_approx(air[entry[0]],entry[1]):
			air[entry[0]]=move_toward(air[entry[0]],entry[1],dt*.06)
			moving=true
	if moving:
		for key in ["haze","top","low","tint","shade"]: now[key]=now[key].lerp(goal[key],minf(1,dt*.5))
		paint()
	wreckage.tick(dt)
	wrecks-=dt
	if wrecks<=0:
		wrecks=.3
		for v in f.vehicles:
			if v.hp>0 or not v.hull.visible or v.hull.position.distance_to(f.focus)>75: continue
			smoke(v.hull.position+Vector3(0,1.9,0))
		if f.front.plant!=null:
			if f.front.hive!=null: pass
			elif f.front.plant.solid: preload("res://boden/fabrik.gd").smoke(f,f.front.plant)
			else: smoke(f.front.factory+Vector3(2,2,-6))
	ember-=dt
	if ember<=0:
		ember=.5
		# Ruhiger Dunst treibt mit dem Wind über das Feld.
		var at=f.focus+Vector3(rng.randf_range(-45,45),.6,rng.randf_range(-35,35))
		f.wucht.puff(at,Vector3(1.6*goal.wind,.1,.4),Color(now.haze,.07+.05*goal.wind),rng.randf_range(4,7),3.5,8,.05)
	thunder-=dt
	if thunder<=0:
		thunder=rng.randf_range(5,15)
		distant()

func smoke(p):
	f.wucht.puff(p+Vector3(rng.randf_range(-.6,.6),0,rng.randf_range(-.6,.6)),Vector3(1.1*goal.wind,rng.randf_range(2.1,3.2),.4),Color(.09,.085,.08,.62),rng.randf_range(3.4,5.0),.7,4.2,.15)
	if rng.randf()<.7: f.wucht.puff(p+Vector3(rng.randf_range(-.7,.7),-.3,rng.randf_range(-.7,.7)),Vector3(0,rng.randf_range(1.5,2.8),0),f.wucht.FLAME,rng.randf_range(.25,.5),.35,1.0,1)
	if rng.randf()<.5: f.wucht.puff(p,Vector3(rng.randf_range(-1,1.6),rng.randf_range(3,6),rng.randf_range(-1,1)),Color(1,.66,.25,1),rng.randf_range(.8,1.6),.05,.03,.3,1)

func distant():
	# Irgendwo hinter den Hügeln wird auch gekämpft.
	var a=rng.randf()*TAU
	var p=Vector3(cos(a),0,sin(a))*148
	f.wucht.puff(p+Vector3.UP*5,Vector3.UP,Color(1,.72,.4,.9),.35,7,16,1)
	for i in 3: f.wucht.puff(p+Vector3.UP*(5+i*3),Vector3(1,1.6,0),Color(.2,.18,.17,.5),6,6,15,.2)
	f.wucht.play("blast",f.focus+(p-f.focus).limit_length(95),-9)
