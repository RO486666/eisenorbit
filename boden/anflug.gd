extends Node
## Vom Weltall auf den Boden in einem Zug: Orbit, Eintritt in die Lufthülle, Landung, Rampe auf, Truppen raus.
## Jede Taste überspringt. Beim Neustart beginnt es gleich mit der Landung.

const SPACE=Vector3(0,3000,0)
const ENTRY=5.6
const CLOUDS=7.4
const TOUCH=13.0
const OPEN=14.4
var f
var t=0.0
var stage=Node3D.new()
var craft
var planet
var eye=Camera3D.new()
var layer=CanvasLayer.new()
var veil=ColorRect.new()
var title=Label.new()
var hint=Label.new()
var bars=[]
var slope
var bolts=[]
var rng=RandomNumberGenerator.new()
var fog=0.0
var landed=false
var thump=false

const AIR={"terra":Color(.45,.72,1.0),"ocean":Color(.35,.8,1.0),"jungle":Color(.75,.55,1.0),"lava":Color(1.0,.45,.2),"ash":Color(.9,.5,.4),"rust":Color(1.0,.68,.45),"moon":Color(.35,.37,.42),"ice":Color(.75,.92,1.0),"city":Color(.6,.72,.95)}
const CLOUDY={"terra":1.0,"ocean":1.0,"jungle":.8,"city":.5,"rust":.2,"ice":.6,"ash":.5}

static func picture(name):
	return preload("res://boden/quelle.gd").picture(name)

func begin(field):
	f=field
	f.cinema=self
	f.add_child(self)
	rng.seed=486
	t=CLOUDS-.5 if f.get_tree().has_meta("gelandet") else 0.0
	f.get_tree().set_meta("gelandet",true)
	f.hud.visible=false
	for s in f.squads:
		if s.enemy: continue
		s.node.hide()
		s.label.hide()
		for mark in s.marks: mark.hide()
	for v in f.vehicles: if v.owner==1: v.hull.hide()
	slope=f.headquarters.get_node("Rampe")
	tilt(1)
	overlay()
	f.add_child(eye)
	eye.far=6000
	eye.fov=52
	eye.current=true
	f.headquarters.hide()
	craft=f.headquarters.duplicate()
	f.add_child(craft)
	craft.show()
	gear(0)
	if t<ENTRY: orbit_stage()
	else: f.add_child(stage)

func overlay():
	layer.layer=20
	add_child(layer)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	veil.color=Color(0,0,0,1)
	layer.add_child(veil)
	for side in 2:
		var bar=ColorRect.new()
		bar.color=Color.BLACK
		bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if side==0 else Control.PRESET_BOTTOM_WIDE)
		if side==0: bar.offset_bottom=74
		else: bar.offset_top=-74
		layer.add_child(bar)
		bars.append(bar)
	# Lange Aufträge brechen um, statt rechts aus dem Bild zu laufen.
	title.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	title.offset_left=60
	title.offset_right=-60
	title.offset_top=-260
	title.offset_bottom=-90
	title.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size",30)
	title.add_theme_constant_override("outline_size",8)
	title.add_theme_color_override("font_outline_color",Color(0,0,0,.7))
	layer.add_child(title)
	hint.text="Beliebige Taste überspringt" if f.finger==null else "Antippen überspringt"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left=-260
	hint.offset_top=-50
	hint.modulate=Color(1,1,1,.55)
	layer.add_child(hint)

func flat(color,texture=null,glow=1.0):
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=color*glow
	mat.albedo_texture=texture
	mat.disable_fog=true
	return mat

func orbit_stage():
	f.add_child(stage)
	stage.position=SPACE
	fog=f.scene_env.fog_density
	f.scene_env.fog_enabled=false
	f.weather.dome.hide()
	# Himmel aus dem Hauptspiel
	var dome=SphereMesh.new()
	dome.radius=2600
	dome.height=5200
	dome.flip_faces=true
	var sky=f.body(dome)
	var haze=ShaderMaterial.new()
	haze.shader=preload("res://boden/orbithimmel.gdshader")
	haze.set_shader_parameter("layers",picture("nebula.webp"))
	sky.material_override=haze
	sky.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(sky)
	var dot=QuadMesh.new()
	dot.size=Vector2(3.4,3.4)
	var shine=flat(Color.WHITE)
	shine.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	dot.material=shine
	var stars=MultiMeshInstance3D.new()
	stars.multimesh=f.batch(dot,700)
	for i in 700:
		var d=Vector3(rng.randfn(),rng.randfn(),rng.randfn()).normalized()*2300
		stars.multimesh.set_instance_transform(i,Transform3D(Basis().scaled(Vector3.ONE*rng.randf_range(.3,1.5)),d))
	stage.add_child(stars)
	var ball=SphereMesh.new()
	ball.radius=900
	ball.height=1800
	ball.radial_segments=256
	ball.rings=128
	planet=f.body(ball)
	var ground=ShaderMaterial.new()
	ground.shader=preload("res://boden/orbitplanet.gdshader")
	var globe=[f.planet.id,Color.WHITE]
	if f.planet.BALL.has(globe[0]): globe=[f.planet.BALL[globe[0]][0],Color(f.planet.BALL[globe[0]][1])]
	ground.set_shader_parameter("surface",picture("world_%s.webp"%globe[0]))
	ground.set_shader_parameter("tone",globe[1])
	ground.set_shader_parameter("air",AIR.get(globe[0],Color("73b8ff")))
	ground.set_shader_parameter("clouds",CLOUDY.get(globe[0],0.0))
	planet.material_override=ground
	stage.add_child(planet)
	planet.position=Vector3(120,-1010,-950)
	planet.rotation=Vector3(0,.5+f.front.plan.get("wurf",0)%7,PI*.42)   # Die Pole liegen seitlich, unter dem Schiff zieht der Äquator vorbei.
	# Rest der Flotte, und solange oben noch gekämpft wird, Schüsse in der Ferne
	for i in 4:
		var other=f.body(f.ship.hull_mesh(f.ship.kind))
		stage.add_child(other)
		other.position=Vector3(-130+i*95,18+i*17-(i%2)*40,-190-i*48)
		other.rotation.y=PI+.2*i
		other.scale=Vector3.ONE*2.4
	if f.get_tree().get_meta("einsatz",{}).get("ruhig",false): return
	var beam=BoxMesh.new()
	beam.size=Vector3(.5,.5,15)
	for i in 14:
		var ray=f.body(beam)
		ray.material_override=flat(Color("7fdcff") if i%2 else Color("ff7a4c"),null,1.6)
		stage.add_child(ray)
		ray.position=Vector3(rng.randf_range(-240,240),rng.randf_range(-20,110),rng.randf_range(-420,-180))
		ray.rotation.y=(PI*.5+rng.randf_range(-.4,.4))*(1 if i%2 else -1)
		bolts.append(ray)

func tilt(amount):
	# 1 = Rampe hochgeklappt, 0 = offen
	var hinge=Vector3(0,f.ship.DECK,f.ship.DOOR)
	var turn=Basis(Vector3.RIGHT,-amount*1.72)
	for node in [slope,craft.get_node("Rampe") if craft!=null else null]:
		if node!=null: node.transform=Transform3D(turn,hinge-turn*hinge)

func gear(out):
	# Die Landebeine fahren erst über dem Boden aus.
	var feet=craft.get_node("Beine")
	feet.visible=out>.02
	feet.position.y=(1-out)*3.4

func step(dt):
	t+=dt
	var home=f.headquarters.global_position
	if t<CLOUDS:
		space(dt)
	elif t<OPEN+1.6:
		close_space()
		ground(dt,home)
	else: finish()

func space(dt):
	var away=t/ENTRY
	var drop=clampf((t-ENTRY)/(CLOUDS-ENTRY),0,1)
	craft.global_position=SPACE+Vector3(0,-22*away*away-60*drop*drop,-150*away-220*drop)
	craft.rotation=Vector3(.05+.28*away,PI+.16*sin(t*.5),.10*sin(t*.8))
	var behind=Vector3(lerpf(34,15,away),lerpf(9,16,away),lerpf(52,44,away))*f.ship.G
	var shake=drop*drop*.9
	eye.global_position=craft.global_position+behind+Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),0)*shake
	eye.look_at(craft.global_position+Vector3(0,-1,-24))
	if planet!=null: planet.rotate_object_local(Vector3.UP,dt*.008)
	if t>ENTRY-.3: glow(drop)
	for ray in bolts: ray.position-=ray.basis.z*dt*130
	var fade=clampf(1-t*.8,0,1)
	var fire=smoothstep(0,.55,drop)
	veil.color=Color(0,0,0,fade) if t<ENTRY else Color(1,.48,.17,fire*.28).lerp(Color(.93,.95,.97,1),smoothstep(.5,1.0,drop))
	title.text="%s\n%s"%[f.company.place().to_upper(),f.front.plan.name] if t<3.1 else "Gegner: %s\n%s"%[f.front.volk.NAMES[f.front.volk.kind],f.front.volk.ABOUT[f.front.volk.kind]]
	title.modulate.a=clampf(minf((t-.6)*1.6,minf(absf(t-3.1)*3,(ENTRY+.9-t)*1.6)),0,1)

var flames=[]

func glow(drop):
	# Glühende Luft schlägt am Bug zurück.
	if flames.is_empty():
		var ball=SphereMesh.new()
		ball.radial_segments=12
		ball.rings=6
		for i in 26:
			var node=f.body(ball)
			var mat=flat(Color(1,.5,.16,.5))
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
			node.material_override=mat
			craft.add_child(node)
			flames.append(node)
	for i in flames.size():
		var p=fmod(t*2.6+i*.0385,1.0)
		var a=i*2.4
		var wide=2.2+p*5.5
		flames[i].position=Vector3(cos(a)*wide,2.5+sin(a)*wide*.7,13-p*34)*f.ship.G
		flames[i].scale=Vector3(1.6+p*2,1.2+p*2,4+p*5)
		flames[i].material_override.albedo_color=Color(1,.55-.3*p,.2-.15*p,(1-p)*.5*smoothstep(0,.3,drop))

func close_space():
	if stage==null: return
	stage.queue_free()
	stage=null
	planet=null
	bolts.clear()
	for node in flames: node.queue_free()
	flames.clear()
	f.scene_env.fog_enabled=true
	f.weather.dome.show()

func ground(dt,home):
	var k=clampf((t-CLOUDS)/(TOUCH-CLOUDS),0,1)
	var high=95*pow(1-k,2.3)
	var out=f.ship.outward()
	var here=home+Vector3.UP*high-out*high*.55
	if craft!=null:
		craft.global_position=here
		gear(smoothstep(.35,.7,k))
		craft.rotation=Vector3(-.16*(1-k)*sin(k*PI),f.headquarters.rotation.y,.05*sin(t*1.7)*(1-k))
		if t<TOUCH+.3:
			f.ship.jets(craft,dt)
			for x in [-4.2,4.2]:
				for z in [-19.0,2.0]: f.wucht.puff(craft.to_global(Vector3(x,1.0,z)*f.ship.G),Vector3.DOWN*16,Color(.6,.9,1,.9),.22,1.5,.5,1)
	var side=out.cross(Vector3.UP)
	var from=home+out*56+side*24+Vector3.UP*6.5
	var close=home+out*47+side*15+Vector3.UP*8
	eye.global_position=from.lerp(close,smoothstep(0,1,k))+Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),0)*.13*smoothstep(.55,.95,k)*(1.0 if t<TOUCH else 0.0)
	eye.look_at(here+Vector3.UP*4.6+out*5)
	veil.color=Color(.93,.95,.97,clampf(1-(t-CLOUDS)*1.1,0,1))
	title.text=briefing()
	title.modulate.a=clampf(minf((t-CLOUDS-.5)*1.6,(OPEN+.6-t)*1.6),0,1)
	if t>=TOUCH and not thump:
		thump=true
		f.wucht.shake(home+out*20,1.1)
		f.wucht.play("blast",home,-2)
		for i in 40:
			var ray=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/40)
			f.wucht.puff(home+ray*7+Vector3.UP*.4,ray*rng.randf_range(6,13),f.wucht.DUST,rng.randf_range(1.5,3),1.2,4.5,1.7)
	var open=smoothstep(TOUCH+.2,OPEN,t)
	tilt(1-open)
	if t>=OPEN and not landed: unload()
	if landed:
		# Die Kamera gleitet in die Spielansicht.
		var blend=smoothstep(OPEN,OPEN+1.6,t)
		f.update_camera()
		eye.global_transform=eye.global_transform.interpolate_with(f.cam.global_transform,blend)
		eye.fov=lerpf(52,f.cam.fov,blend)
		for s in f.squads: if not s.enemy and s.hp>0: f.formation(s)
	f.wucht.advance(dt)
	f.debris.tick(dt)

func briefing():
	# Während der Landung steht da, worum es geht.
	if f.front.stand!=null: return "Auftrag: Flagge B halten, bis die Flotte zurück ist.\nGrabt euch ein, der Gegner kommt in Wellen."
	if f.front.job!=null:
		var order=preload("res://boden/missionen.gd").ORDERS[f.get_tree().get_meta("auftrag")]
		return "Auftrag: %s\n%s"%[order[0],order[1]]
	if f.front.hive!=null: return "Auftrag: Tötet die Brutmutter.\nJede lebende Spore heilt sie, jedes Ei wird zur Meute."
	return "Auftrag: Drei Flaggen nehmen, dann fällt der Schild.\n%s zerstören oder erobern."%f.front.volk.goal_name()

func unload():
	landed=true
	tilt(0)
	f.headquarters.show()
	craft.queue_free()
	craft=null
	var row=0
	for s in f.squads:
		if s.enemy or s.hp<=0 or f.is_vehicle_rider(s) or f.vehicles.any(func(v): return is_same(v.personnel,s)): continue
		s.node.show()
		f.ship.put_team(s,row)
		row+=ceili(s.ids.size()/4.0)
	for v in f.vehicles:
		if v.owner!=1 or v.hp<=0: continue
		f.ship.parked.append([v,v.hull.position])
		v.unload=-.5
		v.velocity=0
		v.held=true
		f.ship.place_vehicle(v)
	f.focus=f.headquarters_ramp()+Vector3(9,1,4)

func finish():
	if not landed: unload()
	close_space()
	f.hud.visible=true
	f.cam.current=true
	eye.queue_free()
	f.cinema=null
	f.update_camera()
	f.company.greet()
	f.life.news("Brückenkopf steht · "+("Befestigt Flagge B! E zieht Gräben, B Sandsäcke" if f.front.stand!=null else "Brennt Spore %s aus! Jede Spore heilt die Brutmutter"%f.front.plan.first if f.front.hive!=null else briefing().get_slice("\n",1) if f.front.job!=null else "Nehmt Flagge %s! %s"%[f.front.plan.first,f.front.plan.hint]),Color("a9d8ff"))
	queue_free()

func _input(e):
	if (e is InputEventKey or e is InputEventMouseButton) and e.pressed and t>.3:
		get_viewport().set_input_as_handled()
		if t<OPEN: finish()
