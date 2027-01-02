extends Node3D
const Kit = preload("res://boden/modelle.gd")
var terrain_plan
var kit = Kit.new()
var rng := RandomNumberGenerator.new()
var cam := Camera3D.new()
var focus := Vector3(0,1,0)
var yaw := -.5
var elevation := .57
var distance := 26.0
var units := MultiMeshInstance3D.new()
var count := 8
var tank := Node3D.new()
var turret := Node3D.new()
var player := Node3D.new()
var target := Vector3(4,0,-12)
var tank_goal := Vector3(4,0,3)
var walk_goal := Vector3(-4,0,0)
var picked := 0
var fire_time := -1.0
var shot_start := Vector3.ZERO
var shot_end := Vector3.ZERO
var tracer: MeshInstance3D
var flash := OmniLight3D.new()
var sparks := []
var fire := MeshInstance3D.new()
var march := ShaderMaterial.new()
var fx_time := 99.0
var hud := CanvasLayer.new()
var stats := Label.new()
var barriers := Node3D.new()
var info := Label.new()
var buttons := []
var sounds := []
var paused := false
var auto_shot := 2.1
var frames := 0
var elapsed := 0.0
var highlights := []
var contact = MultiMeshInstance3D.new()
var scorch := []
var elapsed_sim := 0.0
var previous_fire := false
const CYAN = Color("7edaff")
const GOLD = Color("ffb454")

var mobile = OS.has_feature("android") or "--touch-test" in OS.get_cmdline_user_args()
var aiming = false
var fingers = {}

func aim_mode():
	if paused: return
	aiming = not aiming
	update_info()
var origin_touch = Vector2.ZERO
var dragged = false

func _ready():
	if mobile:
		Input.emulate_mouse_from_touch = false
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		get_viewport().scaling_3d_scale = .8
	if not preload("res://boden/quelle.gd").embedded(self): Engine.max_fps = 144
	rng.seed = terrain_plan.number if terrain_plan else 803
	if not preload("res://boden/quelle.gd").embedded(self): DisplayServer.window_set_title("Eisenorbit   /   Bodenprobe   •   Korrun")
	landscape()
	add_child(player)
	player.position = walk_goal
	player.add_child(units)
	march.shader = preload("res://boden/trupp.gdshader")
	units.material_override = march
	units.multimesh = batch(kit.soldier(),1)
	add_child(tank)
	tank.position = tank_goal
	tank.add_child(body(kit.tank()))
	tank.add_child(turret)
	turret.position.y = 1.8
	turret.add_child(body(kit.turret()))
	setup_fx()
	var shadow = PlaneMesh.new()
	shadow.size = Vector2(1.48,1.22)
	var shade = ShaderMaterial.new()
	shade.shader = preload("res://boden/schatten.gdshader")
	shadow.material = shade
	player.add_child(contact)
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact.multimesh = batch(shadow,8)
	var underneath = body(shadow)
	underneath.scale = Vector3(4,1,7)
	underneath.position.y = .024
	underneath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tank.add_child(underneath)
	setup_hud()
	populate(8)
	add_child(cam)
	cam.fov = 43
	cam.far = 370
	cam.current = true
	update_camera()
	for key in ["boom_m","boom_l"]:
		var a = AudioStreamPlayer.new()
		a.stream = preload("res://boden/quelle.gd").clip(key)
		a.volume_db = -15
		add_child(a)
		sounds.append(a)

func body(mesh: Mesh) -> MeshInstance3D:
	var b = MeshInstance3D.new()
	b.mesh = mesh
	return b

func batch(mesh: Mesh, n: int, rig: bool=false) -> MultiMesh:
	var m = MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = rig
	m.mesh = mesh
	m.use_colors = rig
	m.instance_count = n
	if rig:
		for i in n: m.set_instance_color(i,Color.WHITE)
	return m

func height(x: float,z: float) -> float:
	if planet!=null: return planet.height(x,z)
	if terrain_plan and terrain_plan.number==486: return 12*smoothstep(140,160,Vector2(x,z).length())
	var outside = smoothstep(56,99,Vector2(x,z).length())
	return (terrain_plan.height_at(x,z) if terrain_plan else 0.0)+outside*(10+5*sin(x*.103+z*.04)+3*cos(z*.31+x*.17)+2*cos(x*.39-z*.2))

var scene_env
## Planetenart (welten.gd), nur in der echten Schlacht
var planet=null
var scene_sun

var soil

func landscape():
	var world = WorldEnvironment.new()
	var env = Environment.new()
	scene_env=env
	world.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky = ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("52799a")
	sky.sky_horizon_color = Color("f5dab3")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfdeff")
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_energy = .28
	env.fog_enabled = true
	env.fog_density = .004
	env.fog_light_color = Color("c9c4ad")
	add_child(world)
	var sun = DirectionalLight3D.new()
	scene_sun=sun
	sun.rotation_degrees = Vector3(-38,53,0)
	sun.light_color = Color("ffe7bf")
	sun.light_energy = .95
	sun.shadow_enabled = true
	var flat_map=terrain_plan!=null and terrain_plan.number==486
	if flat_map: sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 35 if mobile else 72
	sun.shadow_bias = .04
	add_child(sun)
	if planet!=null: return planet_ground()
	var plane = PlaneMesh.new()
	plane.size = Vector2(320,320)
	plane.subdivide_depth = 90 if flat_map else 220
	plane.subdivide_width = plane.subdivide_depth
	var arr = plane.get_mesh_arrays()
	var verts = arr[Mesh.ARRAY_VERTEX]
	var normals = arr[Mesh.ARRAY_NORMAL]
	for i in verts.size():
		var v = verts[i]
		verts[i].y = height(v.x,v.z)-.02
		normals[i] = Vector3(height(v.x-.5,v.z)-height(v.x+.5,v.z),1,height(v.x,v.z-.5)-height(v.x,v.z+.5)).normalized()
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var terrain = body(mesh)
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://boden/erde.gdshader")
	var noise = FastNoiseLite.new()
	noise.frequency = .011
	noise.fractal_octaves = 6
	var img = noise.get_seamless_image(768,768)
	img.generate_mipmaps()
	mat.set_shader_parameter("flecken",ImageTexture.create_from_image(img))
	soil=img
	if terrain_plan:
		env.fog_density=.0015
		mat.set_shader_parameter("biome",terrain_plan.climate)
		mat.set_shader_parameter("bend",terrain_plan.bend)
		mat.set_shader_parameter("offset",terrain_plan.phase)
		if terrain_plan.climate==1:
			env.fog_light_color=Color("dfac82")
			env.fog_density=.002
			sun.light_color=Color("ffd3a0")
		if terrain_plan.climate==2:
			env.fog_light_color=Color("e1ecfa")
			env.fog_density=.003
			sun.light_color=Color("e0edff")
	terrain.material_override = mat
	if flat_map: terrain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)
	add_child(barriers)
	var wall = kit.barricade()
	for i in 9:
		var b = body(wall)
		b.position = Vector3(-19+i*2.39,0,-3.3+pow(i-4,2)*.063)
		b.rotation.y = -atan((i-4)*.053)
		barriers.add_child(b)
	var wide=terrain_plan and terrain_plan.number==486 and get("front")!=null and get("front").enabled
	for k in 3:
		kit.begin()
		match k:
			0:
				kit.tube(Vector3.ZERO,1,.96,Color("69635a"),Vector3(.1,0,.2),.62,7)
			1:
				kit.tube(Vector3.UP*2,.24,4,Color("46362b"))
				for j in 4:
					kit.tube(Vector3.UP*(2.5+j*1.22),2-j*.34,3,Color("324e38").lightened(.025*j),Vector3.ZERO,.05,7)
			2:
				for j in 3:
					kit.box(Vector3(j*.08,.1,0),Vector3(.04,.24,.033),Color("536035"),Vector3(.3*j,0,j*.48-.5))
		if terrain_plan and ((k==2 and terrain_plan.climate!=0) or (k==1 and terrain_plan.climate==1 and not wide)) and not (wide and k==2): continue
		var group = MultiMeshInstance3D.new()
		var growth=kit.finish()
		if wide and k<2: growth=preload("res://boden/pflanzen.gd").new().on(terrain_plan.climate).call(["rock","fir"][k],1)
		group.multimesh = batch(growth,[680,510,12000][k])
		if k==2: group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
		for i in group.multimesh.instance_count:
			var p = Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))*[65,84,48][k]
			var scale_factor = rng.randf_range(.45,1.4)
			if k == 1 and p.length()<49: p = p.normalized()*rng.randf_range(50,74)
			if terrain_plan and terrain_plan.number==486 and get("front")!=null and get("front").enabled:
				if k==1: p=p.normalized()*rng.randf_range(138,155)
				elif k==0: scale_factor*=.085
				else: p*=2.8
			if k == 0 and p.length()<40: scale_factor *= .1
			if k == 2 and abs(p.x-3.8+1.6*sin(p.z*.13))<3: scale_factor *= .09
			p.y = height(p.x,p.z)
			group.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale_factor),p))
		if wide and k==2:
			# Auf der großen Karte wächst richtiges Gras, siehe gras.gd.
			group.queue_free()
			continue
		if flat_map:
			# Keep every instance, but cull vegetation by tile instead of drawing the entire map.
			var tiles={}
			for i in group.multimesh.instance_count:
				var transform3=group.multimesh.get_instance_transform(i)
				var tile=Vector2i(floori(transform3.origin.x/40),floori(transform3.origin.z/40))
				if not tiles.has(tile): tiles[tile]=[]
				tiles[tile].append(transform3)
			for instances in tiles.values():
				var chunk=MultiMeshInstance3D.new()
				chunk.cast_shadow=group.cast_shadow
				chunk.multimesh=batch(group.multimesh.mesh,instances.size())
				for i in instances.size(): chunk.multimesh.set_instance_transform(i,instances[i])
				add_child(chunk)
			group.queue_free()

func planet_ground():
	var noise = FastNoiseLite.new()
	noise.frequency = .011
	noise.fractal_octaves = 6
	soil = noise.get_seamless_image(768,768)
	soil.generate_mipmaps()
	var mat = ShaderMaterial.new()
	mat.shader = preload("res://boden/boden.gdshader")
	mat.set_shader_parameter("flecken",ImageTexture.create_from_image(soil))
	mat.set_shader_parameter("offset",terrain_plan.phase)
	planet.ground(mat)
	planet.skin=mat
	add_child(barriers)
	if DisplayServer.get_name()=="headless": return
	planet.terrain(self,mat)
	planet.border(self)

func populate(n: int):
	var changed = count!=n
	count = n
	barriers.visible = n==8
	stats.text = ""
	var m = units.multimesh
	m.instance_count = n
	contact.multimesh.instance_count = n
	if changed or player.position.length()>30:
		walk_goal = Vector3(-4,0,0)
		player.position = walk_goal
		player.rotation.y = 0
	var cols = 4 if n==8 else ceili(sqrt(n*1.55))
	for i in n:
		var p = Vector3((i%cols-(cols-1)*.5)*1.44,0,(floori(float(i)/cols)-.5)*1.54)
		if n>8:
			p.z += 1 - (float(n)/cols)*.74
			if p.x>5: p.x+=6
		m.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf_range(-.12,.12)),p))
		contact.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,p+Vector3.UP*.021))
	distance = 26 if n==8 else minf(110,36+cols*1.8)
	focus = Vector3(0,1,0) if n==8 else Vector3(0,0,0)
	if changed:
		yaw = -.5
		elevation = .57 if n==8 else .84
		tank_goal = Vector3(4,0,3)
		tank.position = tank_goal
		tank.rotation.y = 0
	for i in buttons.size():
		buttons[i].button_pressed = n==[8,100,300,600,1000][i]
	frames = 0
	elapsed = 0
	update_info()

func color_mat(c: Color):
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat

func setup_fx():
	var shot = BoxMesh.new()
	shot.size = Vector3(.20,.20,1.35)
	tracer = body(shot)
	tracer.material_override = color_mat(Color("ceffff"))
	add_child(tracer)
	tracer.hide()
	add_child(flash)
	flash.light_color = Color("ffac51")
	flash.omni_range = 14
	flash.light_energy = 0
	var ball = SphereMesh.new()
	ball.radial_segments = 8
	ball.rings = 4
	var quad = QuadMesh.new()
	quad.size = Vector2(9,9)
	fire.mesh = quad
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flame = ShaderMaterial.new()
	flame.shader = preload("res://boden/feuer.gdshader")
	flame.set_shader_parameter("frames",preload("res://boden/quelle.gd").picture("fire.webp"))
	fire.material_override = flame
	add_child(fire)
	fire.hide()
	for i in 54:
		var b = body(ball)
		b.material_override = color_mat(Color.WHITE)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		b.hide()
		sparks.append(b)
	for i in 2:
		var ring = TorusMesh.new()
		ring.inner_radius = 1.94
		ring.outer_radius = 2.03
		var b = body(ring)
		b.material_override = color_mat(Color("5cefa5"))
		add_child(b)
		highlights.append(b)

func shoot():
	if fire_time >= 0 or paused: return
	if tank.position.distance_to(target)<7:
		info.text = "Ziel zu nah   /   mindestens 7 m Abstand"
		return
	shot_end = target+Vector3.UP*.15
	fire_time = 0
	previous_fire = false

func impact():
	fx_time = 0
	flash.position = shot_end + Vector3.UP*1.6
	if sounds[1].stream: sounds[1].play()
	for b in sparks:
		var v = Vector3(rng.randfn(),rng.randf_range(.12,1.8),rng.randfn()).normalized()
		b.set_meta("v",v*rng.randf_range(.4,1.6))
		b.show()
	var floor_mark = CylinderMesh.new()
	floor_mark.top_radius = 1.46
	floor_mark.bottom_radius = 1.46
	floor_mark.height = .02
	var mark = body(floor_mark)
	mark.material_override = color_mat(Color(.07,.04,.034,.69))
	mark.position = shot_end-Vector3.UP*.15
	add_child(mark)
	scorch.append(mark)
	if scorch.size()>16: scorch.pop_front().queue_free()

func effects(dt):
	if fire_time>=0:
		var d = shot_end-tank.position
		var wanted = atan2(-d.x,-d.z)-tank.rotation.y
		turret.rotation.y = rotate_toward(turret.rotation.y,wanted,dt*2.7)
		if absf(angle_difference(turret.rotation.y,wanted))<.01:
			if not previous_fire:
				previous_fire = true
				shot_start = turret.to_global(Vector3(0,.62,-5.84))
				tracer.position = shot_start
				tracer.look_at(shot_end)
				tracer.show()
				if sounds[0].stream: sounds[0].play()
			fire_time += dt
			var frac = fire_time*39/shot_start.distance_to(shot_end)
			tracer.position = shot_start.lerp(shot_end,clampf(frac,0,1))
			if frac>=1:
				tracer.hide()
				fire_time = -1
				impact()
	if fx_time>3: return
	fx_time += dt
	var t = fx_time
	fire.visible = t<1.6
	fire.position = shot_end+Vector3.UP*(2.25+t)
	fire.material_override.set_shader_parameter("time",t)
	flash.light_energy = 6*exp(-5*t)
	for i in sparks.size():
		var b = sparks[i]
		var v = b.get_meta("v")
		var speed = v*14-Vector3.UP*19*t
		b.position = shot_end+v*(14*t)-Vector3.UP*9.5*t*t
		b.look_at(b.position+speed)
		b.scale = Vector3(.052,.052,.59)
		var c = Color(1,.66,.14,1-smoothstep(.3,1.1,t))
		b.visible = c.a>.006 and b.position.y>=0
		b.material_override.albedo_color = c

func panel(bg,edge):
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.set_border_width_all(1)
	style.border_color = edge
	style.border_width_top = 3
	style.set_corner_radius_all(4)
	style.set_content_margin_all(12)
	return style

func badge(label: Label, pos: Vector2, width: float):
	label.position = pos
	label.custom_minimum_size.x = width
	label.add_theme_font_size_override("font_size",17)
	label.add_theme_stylebox_override("normal",panel(Color("101d2af0"),CYAN))
	hud.add_child(label)

func action(parent,title,callable):
	var b = Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(102,58)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_stylebox_override("normal",panel(Color("132438f5"),Color("598295")))
	b.add_theme_stylebox_override("hover",panel(Color("244a63"),CYAN))
	b.add_theme_stylebox_override("pressed",panel(Color("174861"),GOLD))
	b.pressed.connect(callable)
	if mobile:
		b.custom_minimum_size = Vector2(108,86)
		b.add_theme_font_size_override("font_size",23)
		b.text = title.split("[")[0].strip_edges()
	parent.add_child(b)
	return b

func setup_hud():
	add_child(hud)
	badge(stats,Vector2(22,20),490)
	badge(info,Vector2(22,78),440)
	info.modulate = CYAN
	var base = Control.new()
	hud.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row = HBoxContainer.new()
	base.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_bottom = -24
	row.offset_top = -110 if mobile else -82
	row.add_theme_constant_override("separation",7)
	for n in [8,100,300,600,1000]:
		var b = action(row,"8" if n==8 else str(n),populate.bind(n))
		b.toggle_mode = true
		buttons.append(b)
	action(row,"Trupp [1]",choose.bind(0))
	action(row,"Panzer  [2]",choose.bind(1))
	action(row,"Zielen" if mobile else "Feuer  [F]",aim_mode if mobile else shoot).add_theme_color_override("font_color",GOLD)
	action(row,"Kamera  [R]",reset_camera)
	action(row,"Pause  [P]",pause_game)
	action(row,"Ende",get_tree().quit)
	var hint = Label.new()
	hint.text = "WASD   Verschieben      •      Mausrad   Zoom      •      Mitteltaste ziehen   Drehen      •      Linksklick   Auswahl / Ziel      •      Rechtsklick   Bewegen"
	hint.add_theme_font_size_override("font_size",16)
	hint.add_theme_constant_override("outline_size",6)
	hint.add_theme_color_override("font_outline_color",Color("081321"))
	base.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_bottom = -91
	hint.offset_top = -117
	if mobile:
		hint.text = "Tippen zum Bewegen   •   Zielen + Tippen zum Feuern   •   Ziehen für Kamera   •   Zwei Finger zum Zoomen und Drehen"
		hint.add_theme_font_size_override("font_size",21)
		hint.offset_top = -155
		hint.offset_bottom = -119
		for label in [info,stats]:
			label.position.x = 80
			label.add_theme_font_size_override("font_size",22)

func update_info():
	info.text = ("PAUSE    •    " if paused else "")+("01   SCHÜTZEN" if picked==0 else "02   KAMPFPANZER")+("     /     Tippen zum Bewegen" if mobile else "     /     Ziel setzen und F drücken")

	if mobile and aiming: info.text = "PANZER   /   Ziel antippen   •   Zielen zum Abbrechen"

func choose(i):
	aiming = false
	picked = i
	update_info()

func pause_game():
	paused = not paused
	update_info()

func reset_camera():
	focus = Vector3(0,1,0)
	distance = 26
	yaw = -.5
	elevation = .57

func update_camera():
	var back = Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))
	cam.position = focus + back*distance
	cam.look_at(focus)

func ground(point):
	return Plane(Vector3.UP).intersects_ray(cam.project_ray_origin(point),cam.project_ray_normal(point))

func touch_event(e):
	if e is InputEventScreenTouch:
		if e.pressed:
			fingers[e.index] = e.position
			origin_touch = e.position
			dragged = fingers.size()>1
		elif fingers.has(e.index):
			fingers.erase(e.index)
			if not dragged and not e.canceled and not paused and fingers.is_empty():
				var p = ground(e.position)
				if p == null: return
				p = p.limit_length(46)
				if aiming:
					target = p
					aiming = false
					shoot()
					update_info()
				elif p.distance_to(tank.position)<3.6: choose(1)
				elif p.distance_to(player.position)<3.7: choose(0)
				elif picked==1: tank_goal = p
				else: walk_goal = p.limit_length(12 if count>8 else 45)
	elif e is InputEventScreenDrag and fingers.has(e.index):
		var old = fingers[e.index]
		fingers[e.index] = e.position
		if fingers.size()==2:
			var other = Vector2.ZERO
			for index in fingers:
				if index != e.index: other = fingers[index]
			var a = old-other
			var b = e.position-other
			if minf(a.length(),b.length())>18:
				distance = clampf(distance*a.length()/b.length(),4,118)
				yaw += a.angle_to(b)
		elif fingers.size()==1 and (dragged or origin_touch.distance_to(e.position)>14):
			dragged = true
			var before = ground(old)
			var after = ground(e.position)
			if before!=null and after!=null: focus += before-after

func _input(e):
	if mobile and (e is InputEventScreenDrag or e is InputEventScreenTouch) and fingers.has(e.index):
		touch_event(e)
		get_viewport().set_input_as_handled()

func _unhandled_input(e):
	if mobile and e is InputEventScreenTouch:
		touch_event(e)
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: choose(0)
			KEY_2: choose(1)
			KEY_R: reset_camera()
			KEY_F,KEY_SPACE: shoot()
			KEY_P,KEY_ESCAPE: pause_game()
			KEY_F11:
				get_window().mode = Window.MODE_WINDOWED if get_window().mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		yaw -= e.relative.x*.006
		elevation = clampf(elevation+e.relative.y*.005,.13,1.45)
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			distance = clampf(distance*(.85 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.17647),4,118)
			return
		var p = Plane(Vector3.UP).intersects_ray(cam.project_ray_origin(e.position),cam.project_ray_normal(e.position))
		if p==null: return
		p = p.limit_length(46)
		if e.button_index==MOUSE_BUTTON_LEFT:
			if p.distance_to(tank.position)<3.6: choose(1)
			elif p.distance_to(player.position)<3.7: choose(0)
			else:
				target = p
				update_info()
		elif e.button_index==MOUSE_BUTTON_RIGHT:
			if picked==1: tank_goal = p
			else: walk_goal = p.limit_length(12 if count>8 else 45)

func _process(dt):
	frames += 1
	elapsed += dt
	if elapsed>=.55 or stats.text=="":
		stats.text = "KORRUN    /    BODENPROBE     •     %d Soldaten     •     %s FPS" % [count,str(roundi(frames/maxf(elapsed,.001))) if elapsed>.4 else "…"]
		elapsed = 0
		frames = 0
	var move = Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	focus = (focus+move.rotated(Vector3.UP,yaw)*maxf(5,distance*.68)*dt).clamp(Vector3(-48,.8,-48),Vector3(48,3,48))
	update_camera()
	if not paused:
		elapsed_sim += dt
		var path = walk_goal-player.position
		march.set_shader_parameter("phase",elapsed_sim*11)
		march.set_shader_parameter("run",minf(1,path.length()*3))
		if path.length()>.02 and count==8:
			player.rotation.y = rotate_toward(player.rotation.y,atan2(-path.x,-path.z),dt*6)
		player.position = player.position.move_toward(walk_goal,dt*4.3)
		if fire_time<0 and tank.position.distance_to(tank_goal)>.01:
			var d = tank_goal-tank.position
			tank.rotation.y = rotate_toward(tank.rotation.y,atan2(-d.x,-d.z),dt*2)
			if Vector3.FORWARD.rotated(Vector3.UP,tank.rotation.y).dot(d.normalized())>.93:
				tank.position = tank.position.move_toward(tank_goal,dt*6)
		if auto_shot>0:
			auto_shot -= dt
			if auto_shot<=0: shoot()
		effects(dt)
	highlights[0].position = (player.position if picked==0 else tank.position)+Vector3.UP*.06
	highlights[0].scale = Vector3(1.59,.48,1.59)
	highlights[1].position = target+Vector3.UP*.07
	highlights[1].scale = Vector3.ONE*(.7+.05*sin(elapsed_sim*4))
	highlights[1].material_override.albedo_color = GOLD
