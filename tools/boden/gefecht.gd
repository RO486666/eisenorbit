extends "res://feld.gd"

const RED = Color("ff6953")
var squads = []
var walls = []
var selected = 0
var zone = Vector3(0,0,-5)
var gauge = 0.0
var result = ""
var orders = Label.new()
var objective = Label.new()
var elapsed_battle = 0.0
var mode = ""
var cooldown = 0.0
var fuse = -1.0
var bomb
var landing
var launch
var flag
var dug = 2
var dig_time = 0.0
var preview = []
var tracers = []
var troop_mesh
var clock_ai = 0.0

func ring(radius,color):
	var mesh = TorusMesh.new()
	mesh.outer_radius = radius+.055
	mesh.inner_radius = radius-.055
	var node = body(mesh)
	node.material_override = color_mat(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func wall(pos,trench=false):
	walls.append(pos)
	var mesh = kit.barricade()
	for i in 4:
		var b = body(mesh)
		b.position = pos+Vector3.RIGHT*(i-1.5)*2.4
		add_child(b)
	if trench:
		kit.begin()
		kit.box(Vector3(0,.01,0),Vector3(9.6,.035,1.65),Color("392f27"))
		for i in 16:
			kit.box(Vector3(i*.59-4.43,.04,0),Vector3(.53,.04,1.4),Color("574736"))
		var floorboard = body(kit.finish())
		floorboard.position = pos+Vector3.BACK
		add_child(floorboard)

func spawn(title,p,n,enemy,mg):
	var root = MultiMeshInstance3D.new()
	root.multimesh = batch(troop_mesh,n)
	var shader = ShaderMaterial.new()
	shader.shader = preload("res://trupp.gdshader")
	shader.set_shader_parameter("enemy",enemy)
	root.material_override = shader
	add_child(root)
	var label = Label.new()
	badge(label,Vector2.ZERO,0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",14)
	label.add_theme_stylebox_override("normal",panel(Color("101d2ad9"),RED if enemy else CYAN))
	var team = { "title":title,"pos":p,"goal":p,"hp":n*100.0,"n":n,"enemy":enemy,"mg":mg,"node":root,"label":label,"delay":.4,"stress":0.0,"cool":0.0,"yaw":PI if enemy else 0.0,"cover":-1,"line":-1,"marks":[],"kick":0.0,"flank":false }
	for i in n: team.marks.append(ring(.43,CYAN))
	squads.append(team)

func _ready():
	super._ready()
	auto_shot = 0
	player.hide()
	barriers.hide()
	for h in highlights: h.hide()
	DisplayServer.window_set_title("Eisenorbit   /   Korrun   •   Brückenkopf")
	tank.position = Vector3(9,0,10)
	tank_goal = tank.position
	troop_mesh = kit.soldier()
	wall(Vector3(-7,0,2),true)
	wall(Vector3(7,0,-1))
	wall(Vector3(-3,0,-12))
	wall(Vector3(11,0,-19))
	spawn("Schützen",Vector3(-6,0,9),8,false,false)
	spawn("MG",Vector3(3,0,6),4,false,true)
	spawn("Dominat",Vector3(-3,0,-18),8,true,false)
	spawn("Sturm",Vector3(12,0,-24),8,true,false)
	spawn("Feind-MG",Vector3(-14,0,-23),4,true,true)
	flag = ring(5,GOLD)
	flag.position = zone+Vector3.UP*.1
	bomb = body(SphereMesh.new())
	bomb.scale = Vector3.ONE*.45
	bomb.material_override = color_mat(GOLD)
	add_child(bomb)
	bomb.hide()
	for i in 8:
		var m = ring(.42,CYAN)
		m.hide()
		preview.append(m)
	reset_camera()
	update_camera()
	for s in squads: formation(s,0)
	refresh()

func reset_camera():
	focus = Vector3(0,1,-4)
	yaw = -.18
	elevation = .81
	distance = 48

func setup_hud():
	hud.add_child(stats)
	stats.hide()
	hud.add_child(info)
	info.hide()
	add_child(hud)
	badge(objective,Vector2(20,18),420)
	badge(orders,Vector2(20,77),400)
	orders.modulate = CYAN
	var row = HBoxContainer.new()
	hud.add_child(row)
	row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.position.y -= 24
	row.add_theme_constant_override("separation",7)
	for i in 3: action(row,["1  Schützen","2  MG","3  Panzer"][i],select.bind(i))
	action(row,"G  Granate",command.bind("Granate"))
	action(row,"E  Graben",dig)
	action(row,"F  Kanone",command.bind("Kanone"))
	action(row,"P  Pause",pause_game)
	action(row,"Neu",restart)
	action(row,"Ende",get_tree().quit)

func restart():
	get_tree().reload_current_scene()

func select(i):
	selected = i
	mode = ""

func command(kind):
	if paused or result!="": return
	mode = "" if mode==kind else kind
	if mode=="Granate": selected=0
	if mode=="Kanone": selected=2

func snap(p):
	var best = 3.8
	var idx = -1
	for i in walls.size():
		var d = p.distance_to(walls[i])
		if d<best:
			best=d
			idx=i
	return idx

func send(s,p):
	s.line = snap(p)
	s.goal = p if s.line<0 else walls[s.line]+Vector3.BACK*(-1 if s.enemy else 1)
	s.cover = -1

func dig():
	if selected==2 or dug<=0 or paused or result!="": return
	var s = squads[selected]
	if s.hp<=0 or s.cover>=0 or s.pos.distance_to(s.goal)>.2: return
	dig_time = 4
	mode = "Graben"

func target_order(p):
	if mode=="Granate":
		var s=squads[0]
		if s.hp>0 and s.cool<=0 and s.pos.distance_to(p)<=16 and fire_time<0:
			launch=s.pos+Vector3.UP
			landing=p
			fuse=1.6
			s.cool=14
			bomb.show()
			mode=""
	elif mode=="Kanone":
		if cooldown<=0 and fuse<0 and tank.position.distance_to(p)>=7:
			target=p
			shoot()
			cooldown=10
			mode=""

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: select(0)
			KEY_2: select(1)
			KEY_3: select(2)
			KEY_G: command("Granate")
			KEY_F,KEY_SPACE: command("Kanone")
			KEY_E: dig()
			KEY_ESCAPE: select(selected)
			KEY_N: restart()
			_: super._unhandled_input(e)
		return
	if e is InputEventMouseButton and e.pressed and e.button_index in [1,2]:
		if paused or result!="": return
		var p = ground(e.position)
		if p==null: return
		p=p.limit_length(36)
		if e.button_index==2:
			mode=""
			if selected==2: tank_goal=p
			else: send(squads[selected],p)
		elif mode in ["Granate","Kanone"]: target_order(p)
		elif p.distance_to(tank.position)<3.5: select(2)
		else:
			for i in 2:
				if squads[i].pos.distance_to(p)<4: select(i)
	elif not e is InputEventScreenTouch:
		super._unhandled_input(e)

func slot(i,n,line):
	if line: return Vector3.RIGHT*(i-(n-1)*.5)*1.12
	return Vector3((i%4-1.5)*1.2,0,floori(i/4.0)*1.25)

func formation(s,dt):
	var n = maxi(0,ceili(s.hp/100))
	s.node.multimesh.visible_instance_count=n
	var run = s.pos.distance_to(s.goal)>.1
	s.node.material_override.set_shader_parameter("run",1 if run else 0)
	s.node.material_override.set_shader_parameter("phase",elapsed_battle*11)
	s.kick = maxf(0,s.kick-dt)
	for i in s.n:
		var mark=s.marks[i]
		mark.visible = i<n and selected<2 and squads[selected]==s
		if i>=n: continue
		var point=s.pos+slot(i,n,s.cover>=0)
		mark.position=point+Vector3.UP*.1
		var basis=Basis(Vector3.UP,s.yaw)
		if s.cover>=0 or s.stress>=1: basis=basis.scaled(Vector3(1,.79,1))
		s.node.multimesh.set_instance_transform(i,Transform3D(basis,point+basis.z*s.kick))
	s.label.visible=n>0 and not cam.is_position_behind(s.pos)
	if s.label.visible:
		s.label.text="%s  %d   %d%%" % [s.title,n,ceili(s.hp/s.n)]
		if s.stress>=1: s.label.text+="  ↓ MG"
		elif s.cover>=0: s.label.text+="  / Flanke offen" if s.flank else "  / Deckung"
		s.label.reset_size()
		s.label.position=cam.unproject_position(s.pos+Vector3.UP*2.6)-Vector2(s.label.size.x*.5,s.label.size.y+9)

func protected_by_wall(s,attacker):
	if s.cover<0: return false
	var d=attacker-s.pos
	return d.z*(1 if s.enemy else -1)>absf(d.x)*.56

func volley(s,v):
	var mg=s.mg
	s.delay=.16 if mg else .64
	var protected_hit=protected_by_wall(v,s.pos)
	v.flank=not protected_hit
	var power=(6 if mg else 27)*ceili(s.hp/100)/float(s.n)
	if protected_hit: power*=.22
	if s.stress>=1: power*=.22
	if s.pos.distance_to(s.goal)>.15: power*=.45
	v.hp=maxf(0,v.hp-power)
	v.stress=minf(2,v.stress+(.33 if mg else .075))
	s.kick=.12
	var mesh=BoxMesh.new()
	var a=s.pos+Vector3.UP*1.22+slot(rng.randi_range(0,ceili(s.hp/100)-1),ceili(s.hp/100),s.cover>=0)
	var b=v.pos+Vector3.UP*1.1+Vector3.RIGHT*rng.randf_range(-1,1)
	mesh.size=Vector3(.048,.048,a.distance_to(b))
	var bolt=body(mesh)
	bolt.material_override=color_mat(RED if s.enemy else CYAN)
	add_child(bolt)
	bolt.position=(a+b)*.5
	if a.distance_to(b)>.2: bolt.look_at(b)
	tracers.append([bolt,.075])

func impact():
	super.impact()
	for s in squads:
		var d=s.pos.distance_to(shot_end)
		if d<6:
			s.hp=maxf(0,s.hp-420*(1-d/6))
			s.stress=2

func think():
	for i in range(2,5):
		var s=squads[i]
		if s.hp<=0: continue
		var p = [walls[2],Vector3(10,0,-6),Vector3(-11,0,-13)][i-2]
		if elapsed_battle>12 and i==3: p=zone+Vector3.RIGHT*2
		if elapsed_battle>24 and i==2: p=zone-Vector3.RIGHT*2
		if gauge>2 and i==4: p=zone
		if s.goal.distance_to(p)>1.2: send(s,p)

func fight(dt):
	elapsed_battle+=dt
	clock_ai-=dt
	if clock_ai<=0:
		think()
		clock_ai=.6
	for t in tracers.duplicate():
		t[1]-=dt
		if t[1]<=0:
			t[0].queue_free()
			tracers.erase(t)
	cooldown=maxf(0,cooldown-dt)
	if fuse>=0:
		fuse-=dt
		var f=1-fuse/1.6
		bomb.position=launch.lerp(landing,f)+Vector3.UP*sin(f*PI)*4
		if fuse<=0:
			fuse=-1
			bomb.hide()
			shot_end=landing+Vector3.UP*.15
			impact()
	if mode=="Graben":
		var builder=squads[selected]
		if builder.hp<=0: mode=""
		elif builder.stress<.4:
			dig_time-=dt
			if dig_time<=0:
				wall(builder.pos+Vector3.FORWARD,true)
				builder.line=walls.size()-1
				dug-=1
				mode=""
	var friendly=false
	var hostile=false
	for s in squads:
		if s.hp<=0: continue
		s.cool=maxf(0,s.cool-dt)
		s.stress=maxf(0,s.stress-dt*.42)
		s.delay-=dt
		var heading=s.goal-s.pos
		s.pos=s.pos.move_toward(s.goal,dt*(1.15 if s.stress>=1 else 3.3))
		if s.pos.distance_to(s.goal)<.1: s.cover=s.line
		var best=29 if s.mg else 22
		var victim=null
		for v in squads:
			if v.enemy==s.enemy or v.hp<=0: continue
			var d=s.pos.distance_to(v.pos)
			if d<best:
				best=d
				victim=v
		if victim!=null:
			heading=victim.pos-s.pos
			if s.delay<=0: volley(s,victim)
		if heading.length()>.05: s.yaw=rotate_toward(s.yaw,atan2(-heading.x,-heading.z),dt*6)
		if s.pos.distance_to(zone)<5:
			if s.enemy: hostile=true
			else: friendly=true
	gauge=clampf(gauge+dt*(int(friendly)-int(hostile)),-10,10)
	if gauge>=10: result="SIEG   /   Korrun gesichert"
	if gauge<=-10 or (squads[0].hp<=0 and squads[1].hp<=0): result="NIEDERLAGE   /   Brückenkopf verloren"

func refresh():
	var occupied = [objective.get_rect(),orders.get_rect()]
	for s in squads:
		if not s.label.visible: continue
		var rect=s.label.get_rect()
		for j in 6:
			if not occupied.any(func(other): return other.intersects(rect.grow(3))): break
			rect.position.y-=rect.size.y+4
		s.label.position=rect.position
		occupied.append(rect)
	var side="Union" if gauge>=0 else "Dominat"
	objective.text="C    /    10 s halten      %s  %d%%     •     %d FPS" % [side,abs(gauge)*10,Engine.get_frames_per_second()]
	orders.text=["Schützen","MG","Panzer"][selected]+"   •   Rechtsklick bewegt   /   G %ds   F %ds   E ×%d" % [ceili(squads[0].cool),ceili(cooldown),dug]
	if mode=="Graben": orders.text="Graben   %.1f s   /   Bau pausiert unter Beschuss" % dig_time
	elif mode!="": orders.text=mode+"   /   Ziel anklicken    •    Esc abbrechen"+("    /    max. 16 m" if mode=="Granate" else "    /    min. 7 m")
	if paused: orders.text="Pause   •   P zum Fortsetzen"
	if result!="": orders.text=result+"    •    N für Neustart"
	var p=ground(get_viewport().get_mouse_position())
	var idx=snap(p) if p!=null else -1
	for i in preview.size():
		var m=preview[i]
		m.visible=false
		if selected<2 and idx>=0 and mode=="":
			var n=ceili(squads[selected].hp/100)
			m.visible=i<n
			m.position=walls[idx]+Vector3.BACK+slot(i,n,true)+Vector3.UP*.12
	highlights[0].visible=selected==2
	highlights[0].position=tank.position+Vector3.UP*.07
	highlights[0].scale=Vector3.ONE*1.55
	highlights[1].visible=mode in ["Granate","Kanone"] and p!=null
	if highlights[1].visible: highlights[1].position=p+Vector3.UP*.07

func _process(dt):
	var move=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	focus=(focus+move.rotated(Vector3.UP,yaw)*distance*.65*dt).limit_length(42)
	update_camera()
	if not paused and result=="":
		dt=minf(dt,.05)
		var d=tank_goal-tank.position
		if d.length()>.1 and fire_time<0:
			tank.rotation.y=rotate_toward(tank.rotation.y,atan2(-d.x,-d.z),dt*2)
			if -tank.basis.z.dot(d.normalized())>.93: tank.position=tank.position.move_toward(tank_goal,dt*6)
		effects(dt)
		fight(dt)
	for s in squads: formation(s,0 if paused else dt)
	refresh()
