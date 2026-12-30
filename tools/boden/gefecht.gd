extends "res://feld.gd"

const RED = Color("ff6953")
var armor=preload("res://panzer.gd").new()
var squads = []
var walls = []
var roads = preload("res://wege.gd").new()
var selected = 0
var zone = Vector3(0,0,-5)
var gauge = 0.0
var enemies = []
var enemy_button: Button
var orders = Label.new()
var objective = Label.new()
var elapsed_battle = 0.0
var mode = ""
var cooldown = 0.0
var fuse = -1.0
var bomb
var landing
var launch
var sectors=[]
var map_controls=HBoxContainer.new()
var number_field=LineEdit.new()
var climate_button:Button
var income=0.0
var held=0
var supplies = 120
var lines = []
var plans = []
var draft = PackedVector3Array()
var engineer
var work = Label.new()
var ghost
var drawing = false
var notice = ""
var notice_time = 0.0
const STEP = 2.4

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
	var path=PackedVector3Array()
	for i in 5: path.append(pos+Vector3.RIGHT*(i-2)*STEP)
	build(path,trench)

func segment(a,b,trench):
	var part=Node3D.new()
	add_child(part)
	part.position=(a+b)*.5
	part.rotation.y=atan2(a.z-b.z,b.x-a.x)
	part.add_child(body(kit.barricade()))
	if trench:
		kit.begin()
		kit.box(Vector3(0,.01,1),Vector3(2.44,.035,1.65),Color("392f27"))
		for i in 4:
			kit.box(Vector3(i*.59-.89,.04,1),Vector3(.53,.04,1.4),Color("574736"))
		kit.box(Vector3(0,.17,1.87),Vector3(2.44,.34,.15),Color("534638"))
		part.add_child(body(kit.finish()))

	return part

func build(path,trench):
	var pieces=[]
	var curve=Curve3D.new()
	for i in path.size():
		curve.add_point(path[i])
		if i: pieces.append(segment(path[i-1],path[i],trench))
	lines.append({"curve":curve,"deep":trench,"pieces":pieces,"broken":false,"hp":100})
	roads.rebuild(lines)
	walls.append(curve.sample_baked(curve.get_baked_length()*.5))

func post(idx,t,enemy=false):
	var c=lines[idx].curve
	var length=c.get_baked_length()
	var x=t*length
	var tangent=(c.sample_baked(minf(length,x+.25))-c.sample_baked(maxf(0,x-.25))).normalized()
	return c.sample_baked(x)+tangent.cross(Vector3.UP)*(-1 if enemy else 1)

func place(idx,i,n,enemy=false):
	var size=lines[idx].curve.get_baked_length()
	return post(idx,.5+(i-(n-1)*.5)*minf(1.15,size/n)/size,enemy)

func active():
	return engineer if selected==3 else squads[selected]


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
	team.route={}
	team.routes=[]
	for i in n: team.routes.append({})
	team.members=[]
	for i in n: team.members.append(p+slot(i,n,false))
	squads.append(team)

func _ready():
	var id=get_tree().get_meta("map_number",0)
	if id!=0: terrain_plan=preload("res://karte.gd").new(id,get_tree().get_meta("climate",0))
	super._ready()
	auto_shot = 0
	player.hide()
	barriers.hide()
	for h in highlights: h.hide()
	DisplayServer.window_set_title("Eisenorbit   /   Korrun   •   Brückenkopf")
	tank.position = Vector3(9,0,10)
	tank_goal = tank.position
	armor.setup(self)
	troop_mesh = kit.soldier()
	if terrain_plan:
		terrain_plan.decorate(self)
		zone=Vector3.ZERO
		tank.position=Vector3(10,0,26)
		tank_goal=tank.position
		spawn("Schützen",Vector3(-6,0,26),8,false,false)
		spawn("MG",Vector3(4,0,26),4,false,true)
		spawn("Pioniere",Vector3(0,0,29),4,false,false)
	else:
		wall(Vector3(-7,0,2),true)
		wall(Vector3(7,0,-1))
		wall(Vector3(-3,0,-12))
		wall(Vector3(11,0,-19))
		spawn("Schützen",Vector3(-6,0,9),8,false,false)
		spawn("MG",Vector3(3,0,6),4,false,true)
		spawn("Pioniere",Vector3(-13,0,13),4,false,false)
	engineer=squads.back()
	ghost=body(kit.barricade())
	ghost.material_override=color_mat(CYAN)
	ghost.hide()
	add_child(ghost)
	badge(work,Vector2.ZERO,0)
	work.mouse_filter=Control.MOUSE_FILTER_IGNORE
	work.hide()
	if terrain_plan:
		for i in 5: add_sector("ABCDE"[i],terrain_plan.sites[i],4.3)
	else: add_sector("C",zone,5.0)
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
	if terrain_plan:
		distance=94
		focus=Vector3(0,1,3)
		elevation=1.04
		yaw=0

func clear_enemies():
	for team in enemies:
		squads.erase(team)
		team.node.queue_free()
		team.label.queue_free()
		for mark in team.marks: mark.queue_free()
	enemies.clear()
	for team in squads:
		team.stress=0
		team.flank=false
	for shot in tracers: shot[0].queue_free()
	tracers.clear()
	gauge=0
	enemy_button.text="Gegner spawnen"

func toggle_enemies():
	if not enemies.is_empty():
		clear_enemies()
		return
	elapsed_battle=0
	clock_ai=0
	gauge=0
	if terrain_plan:
		spawn("Dominat",Vector3(6,0,-26),8,true,false)
		spawn("Sturm",Vector3(-4,0,-26),8,true,false)
		spawn("Feind-MG",Vector3(0,0,-29),4,true,true)
	else:
		spawn("Dominat",Vector3(-3,0,-18),8,true,false)
		spawn("Sturm",Vector3(12,0,-24),8,true,false)
		spawn("Feind-MG",Vector3(-14,0,-23),4,true,true)
	enemies=squads.filter(func(team): return team.enemy)
	for team in enemies: formation(team,0)
	enemy_button.text="Gegner entfernen"

func setup_hud():
	hud.add_child(stats)
	stats.hide()
	hud.add_child(info)
	info.hide()
	add_child(hud)
	enemy_button=action(hud,"Gegner spawnen",toggle_enemies)
	enemy_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	enemy_button.set_offsets_preset(Control.PRESET_TOP_RIGHT,Control.PRESET_MODE_MINSIZE,20)
	enemy_button.add_theme_color_override("font_color",GOLD)
	hud.add_child(map_controls)
	map_controls.set_anchors_preset(Control.PRESET_CENTER_TOP)
	map_controls.grow_horizontal=Control.GROW_DIRECTION_BOTH
	map_controls.offset_left=0
	map_controls.offset_right=0
	map_controls.offset_top=18
	map_controls.offset_bottom=76
	climate_button=action(map_controls,terrain_plan.NAMES[terrain_plan.climate] if terrain_plan else "Korrun",change_climate)
	number_field.text=str(terrain_plan.number if terrain_plan else 0)
	number_field.custom_minimum_size.x=96
	number_field.max_length=6
	number_field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	number_field.select_all_on_focus=true
	number_field.text_submitted.connect(load_number)
	map_controls.add_child(number_field)
	action(map_controls,"Laden",load_number)
	action(map_controls,"Würfeln",roll_map)
	badge(objective,Vector2(20,18),420)
	badge(orders,Vector2(20,77),400)
	orders.modulate = CYAN
	var row = HBoxContainer.new()
	hud.add_child(row)
	row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_left=0
	row.offset_right=0
	row.offset_top=-82
	row.offset_bottom=-24
	row.name="Befehle"
	row.add_theme_constant_override("separation",7)
	for i in 4: action(row,["1  Schützen","2  MG","3  Panzer","4  Pioniere"][i],select.bind(i))
	action(row,"G  Granate",command.bind("Granate"))
	action(row,"E  Graben",dig)
	action(row,"F  Kanone",command.bind("Kanone"))
	action(row,"P  Pause",pause_game)
	action(row,"Neu",restart)
	action(row,"Ende",get_tree().quit)

func restart():
	get_tree().reload_current_scene.call_deferred()

func select(i):
	clear_draft()
	selected = i
	mode = ""

func command(kind):
	if paused: return
	clear_draft()
	mode = "" if mode==kind else kind
	if mode=="Granate": selected=0
	if mode=="Kanone": selected=2

func snap(p):
	var best = 2.6
	var idx = -1
	for i in walls.size():
		if lines[i].broken: continue
		var d = p.distance_to(lines[i].curve.get_closest_point(p))
		if d<best:
			best=d
			idx=i
	return idx

func send(s,p):
	var dest=snap(p)
	for site in sectors:
		if site.pos.distance_to(p)<1.0: dest=-1
	if dest>=0 and not s.enemy:
		for other in squads:
			if other==s or other.enemy or other.hp<=0 or other.line!=dest: continue
			if other!=engineer:
				tell("Stellung besetzt   /   Trupp zuerst abziehen")
				return
			other.line=-1
			other.cover=-1
			other.goal=walls[dest]+(post(dest,.5)-walls[dest])*5
	s.line = dest
	s.goal = p if s.line<0 else post(s.line,.5,s.enemy)
	s.cover = -1

func clear_draft():
	drawing=false
	draft.clear()
	if ghost: ghost.hide()
	for piece in plans: piece.queue_free()
	plans.clear()

func tell(msg):
	notice=msg
	notice_time=2.2

func dig():
	if armor.repairing: return tell("B beendet die Reparatur")
	if paused: return
	if job.size(): return tell("Pioniere arbeiten   /   Rechtsklick mit 4 bricht ab")
	if engineer.hp<=0: return tell("Keine Pioniere mehr")
	if supplies<32: return tell("Zu wenig Nachschub")
	select(3)
	mode="Graben"

func extend_line(p):
	if draft.is_empty(): return
	while draft[-1].distance_to(p)>=STEP and draft.size()<=mini(12,supplies/8):
		var dir=(p-draft[-1]).normalized()
		if draft.size()>1 and dir.dot((draft[-1]-draft[-2]).normalized())<.78: break
		var b=draft[-1]+dir*STEP
		if b.length()>36 or b.z<.5 or snap(b)>=0 or snap((b+draft[-1])*.5)>=0: break
		var near=false
		for i in maxi(0,draft.size()-2):
			if draft[i].distance_to(b)<3: near=true
		if near: break
		var piece=ghost.duplicate()
		add_child(piece)
		piece.position=(b+draft[-1])*.5
		piece.rotation.y=atan2(draft[-1].z-b.z,b.x-draft[-1].x)
		piece.show()
		plans.append(piece)
		draft.append(b)

var job = {}
func confirm_line():
	drawing=false
	if draft.size()<5:
		clear_draft()
		tell("Mindestens 9,6 m auf eigener Seite mit Abstand zu Mauern")
		return
	if draft[-1].x<draft[0].x: draft.reverse()
	var cost=plans.size()*8
	supplies-=cost
	job={"path":draft.duplicate(),"cost":cost,"progress":0.0}
	var mid=plans.size()/2
	engineer.line=-1
	engineer.cover=-1
	engineer.goal=(draft[mid]+draft[mid+1])*.5+(draft[mid+1]-draft[mid]).normalized().cross(Vector3.UP)
	for piece in plans: piece.position.y=-.79
	job.pieces=plans.duplicate()
	plans.clear()
	clear_draft()
	mode=""

func stop_work():
	for piece in job.pieces: piece.queue_free()
	job.clear()
	work.hide()

func excavate(dt):
	if job.is_empty(): return
	if engineer.hp<=0:
		stop_work()
		return
	var status="Anmarsch"
	if engineer.stress>.05: status="Unter Beschuss"
	elif engineer.pos.distance_to(engineer.goal)<.15:
		job.progress+=dt*ceil(engineer.hp/100)/(job.pieces.size()*3.6)
		status="Graben %d%%" % mini(100,int(job.progress*100))
		for piece in job.pieces: piece.position.y=-.79*(1-job.progress)
	work.text=status
	work.visible=not cam.is_position_behind(engineer.goal)
	work.position=cam.unproject_position(engineer.goal)+Vector2(-55,18)
	if job.progress>=1:
		build(job.path,true)
		engineer.goal=post(lines.size()-1,.5)
		engineer.line=lines.size()-1
		stop_work()


func target_order(p):
	if mode in ["Artillerie","Testtreffer"]:
		armor.order(p)
		return
	if armor.shell_time>=0: return tell("Artillerie im Anflug")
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
		if armor.gun or armor.owner!=1 or armor.repairing: return tell("Kanone nicht verfügbar")
		if cooldown<=0 and fuse<0 and tank.position.distance_to(p)>=7:
			target=p
			shoot()
			cooldown=10
			mode=""

func _input(e):
	if drawing and e is InputEventMouseButton and e.button_index==1 and not e.pressed:
		if paused: clear_draft()
		else: confirm_line()
		get_viewport().set_input_as_handled()

func _unhandled_input(e):
	if e is InputEventMouseButton and e.pressed: number_field.release_focus()
	if number_field.has_focus() and e is InputEventKey:
		if e.keycode==KEY_ESCAPE: number_field.release_focus()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: select(0)
			KEY_2: select(1)
			KEY_3: select(2)
			KEY_4: select(3)
			KEY_T: command("Artillerie")
			KEY_B: armor.repair()
			KEY_H: command("Testtreffer")
			KEY_G: command("Granate")
			KEY_F,KEY_SPACE: command("Kanone")
			KEY_E: dig()
			KEY_ESCAPE: select(selected)
			KEY_N: restart()
			_: super._unhandled_input(e)
		return
	if drawing and e is InputEventMouseButton and not e.pressed and e.button_index==1 and paused:
		clear_draft()
		return
	if mode=="Graben" and not paused:
		if e is InputEventMouseMotion and drawing:
			var spot=ground(e.position)
			if spot!=null: extend_line(spot)
			return
		if e is InputEventMouseButton and e.button_index==1:
			if e.pressed:
				clear_draft()
				var start=ground(e.position)
				if start!=null and start.length()<36 and start.z>=.5 and snap(start)<0:
					draft.append(start)
					drawing=true
				else: tell("Start im eigenen Hinterland mit Abstand zur Deckung")
			elif drawing: confirm_line()
			return
	if e is InputEventMouseButton and e.pressed and e.button_index in [1,2]:
		if paused: return
		var p = ground(e.position)
		if p==null: return
		p=p.limit_length(36)
		if e.button_index==2:
			mode=""
			if selected==2:
				if armor.can_drive(): tank_goal=p
				else: tell("Panzer nicht fahrbereit")
			elif selected==3 and armor.repairing:
				armor.repairing=false
				send(engineer,p)
			else:
				clear_draft()
				if selected==3 and job.size():
					supplies+=floori(job.cost*(1-job.progress))
					stop_work()
				send(active(),p)
		elif mode in ["Granate","Kanone","Artillerie","Testtreffer"]: target_order(p)
		elif p.distance_to(tank.position)<3.5: select(2)
		else:
			for i in [0,1,2]:
				if squads[i].hp<=0: continue
				for j in ceili(squads[i].hp/100):
					if squads[i].members[j].distance_to(p)<2:
						select(3 if i==2 else i)
						return
	elif not e is InputEventScreenTouch:
		super._unhandled_input(e)

func slot(i,n,line):
	if line: return Vector3.RIGHT*(i-(n-1)*.5)*1.12
	return Vector3((i%4-1.5)*1.2,0,floori(i/4.0)*1.25)

func formation(s,dt):
	var n = maxi(0,ceili(s.hp/100))
	s.node.multimesh.visible_instance_count=n
	var run = s.pos.distance_to(s.goal)>.1
	s.node.material_override.set_shader_parameter("phase",elapsed_battle*11)
	s.kick = maxf(0,s.kick-dt)
	for i in s.n:
		var mark=s.marks[i]
		mark.visible = i<n and selected!=2 and active()==s
		if i>=n: continue
		var dest=s.goal+slot(i,n,false) if s.line<0 else place(s.line,i,n,s.enemy)
		var speed=1.15 if s.stress>=1 else 3.3
		var point=roads.advance(s.routes[i],s.members[i],dest,dt*speed*(1+.012*i))
		var delta_pos=point-s.members[i]
		s.members[i]=point
		if delta_pos.length()>.001: run=true
		mark.position=point+Vector3.UP*.1
		var basis=Basis(Vector3.UP,s.yaw)
		if s.cover>=0 or s.stress>=1: basis=basis.scaled(Vector3(1,.79,1))
		s.node.multimesh.set_instance_transform(i,Transform3D(basis,point+basis.z*s.kick))
	s.node.material_override.set_shader_parameter("run",1 if run else 0)
	s.label.visible=n>0 and not cam.is_position_behind(s.pos)
	if s.label.visible:
		s.label.text="%s  %d   %d%%" % [s.title,n,ceili(s.hp/s.n)]
		if s.stress>=1: s.label.text+="  ↓ Feuer"
		elif s.cover>=0: s.label.text+="  / Flanke offen" if s.flank else "  / Deckung"
		elif armor.sheltered(s.pos): s.label.text+="  / Krater"
		s.label.reset_size()
		s.label.position=cam.unproject_position(s.pos+Vector3.UP*2.6)-Vector2(s.label.size.x*.5,s.label.size.y+9)

func protected_by_wall(s,attacker):
	if s.cover<0: return false
	var d=attacker-s.pos
	var normal=(walls[s.cover]-post(s.cover,.5,s.enemy)).normalized()
	return d.length()>2 and normal.dot(d.normalized())>.49

func volley(s,v):
	var mg=s.mg
	s.delay=.16 if mg else .64
	var protected_hit=protected_by_wall(v,s.pos)
	v.flank=not protected_hit
	var power=(6 if mg else 27)*ceili(s.hp/100)/float(s.n)
	if protected_hit: power*=.07 if lines[v.cover].deep else .22
	elif armor.sheltered(v.pos): power*=.65
	if s.stress>=1: power*=.22
	if s.pos.distance_to(s.goal)>.15: power*=.45
	v.hp=maxf(0,v.hp-power)
	v.stress=minf(2,v.stress+(.33 if mg else .075))
	s.kick=.12
	var mesh=BoxMesh.new()
	var a=s.members[rng.randi_range(0,ceili(s.hp/100)-1)]+Vector3.UP*1.22
	var b=v.pos+Vector3.UP*1.1+Vector3.RIGHT*rng.randf_range(-1,1)
	mesh.size=Vector3(.048,.048,a.distance_to(b))
	var bolt=body(mesh)
	bolt.material_override=color_mat(RED if s.enemy else CYAN)
	add_child(bolt)
	bolt.position=(a+b)*.5
	if a.distance_to(b)>.2: bolt.look_at(b)
	tracers.append([bolt,.075])

func damage_walls(hit,damage):
	var changed=false
	for i in lines.size():
		var line=lines[i]
		if line.deep or line.broken: continue
		var d=line.curve.get_closest_point(hit).distance_to(hit)
		if d>3.5: continue
		line.hp-=damage
		if line.hp>0: continue
		line.broken=true
		changed=true
		for piece in line.pieces:
			piece.scale.y=.12
			piece.rotation.x=.09
		for s in squads:
			if s.line==i or s.cover==i:
				s.line=-1
				s.cover=-1
		tell("Mauer zerstört   /   Durchgang offen")
	if changed: roads.rebuild(lines)

func impact():
	super.impact()
	armor.crater(shot_end-Vector3.UP*.15)
	damage_walls(shot_end,50 if bomb.visible else 100)
	for s in squads:
		var d=s.pos.distance_to(shot_end)
		if d<6:
			s.hp=maxf(0,s.hp-420*(1-d/6))
			s.stress=2

func think():
	for i in enemies.size():
		var s=enemies[i]
		if s.hp<=0: continue
		if terrain_plan:
			var goal=sectors[[2,3,4][i]]
			if goal.owner==-1: goal=sectors[[0,1,2][i]]
			if s.goal.distance_to(goal.pos)>1: send(s,goal.pos)
			continue
		var p = [walls[2],Vector3(10,0,-6),Vector3(-11,0,-13)][i]
		if elapsed_battle>12 and i==1: p=zone+Vector3.RIGHT*2
		if elapsed_battle>24 and i==0: p=zone-Vector3.RIGHT*2
		if gauge>2 and i==2: p=zone
		if s.goal.distance_to(p)>1.2: send(s,p)

func fight(dt):
	armor.tick(dt)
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
			shot_end=landing+Vector3.UP*.15
			impact()
			bomb.hide()
	notice_time-=dt
	excavate(dt)

	for s in squads:
		if s.hp<=0: continue
		s.cool=maxf(0,s.cool-dt)
		s.stress=maxf(0,s.stress-dt*.42)
		s.delay-=dt
		var heading=s.goal-s.pos
		var old=s.pos
		s.pos=roads.advance(s.route,s.pos,s.goal,dt*(1.15 if s.stress>=1 else 3.3))
		if s.pos!=old: heading=s.pos-old
		if s.pos.distance_to(s.goal)<.1: s.cover=s.line
		var best=29 if s.mg else 22
		var victim=null
		for v in squads:
			if v.enemy==s.enemy or v.hp<=0: continue
			var d=s.pos.distance_to(v.pos)
			if d<best:
				best=d
				victim=v
		if victim!=null and (s!=engineer or job.is_empty()):
			heading=victim.pos-s.pos
			if s.delay<=0: volley(s,victim)
		if heading.length()>.05: s.yaw=rotate_toward(s.yaw,atan2(-heading.x,-heading.z),dt*6)
	capture(dt)
	if not enemies.is_empty() and enemies.all(func(team): return team.hp<=0): clear_enemies()

func refresh():
	armor.display()
	var occupied = [hud.get_node("Befehle").get_rect(),armor.status.get_rect(),armor.bar.get_rect(),objective.get_rect(),orders.get_rect(),enemy_button.get_rect(),map_controls.get_rect()]
	for s in squads:
		if not s.label.visible: continue
		var rect=s.label.get_rect()
		for j in 6:
			if not occupied.any(func(other): return other.intersects(rect.grow(3))): break
			rect.position.y-=rect.size.y+4
		s.label.position=rect.position
		occupied.append(rect)
	show_sectors(occupied)
	objective.text="TEST    •    %d/%d Sektoren    +%d/s    •    %d FPS" % [held,sectors.size(),held,Engine.get_frames_per_second()]
	orders.text=["Schützen","MG","Panzer","Pioniere"][selected]+"   •   Rechtsklick bewegt   /   G %ds   F %ds   Vorrat %d" % [ceili(squads[0].cool),ceili(cooldown),supplies]
	if mode=="Graben": orders.text="Linke Taste ziehen   •   %.1f m   /   %d von %d Nachschub" % [plans.size()*STEP,plans.size()*8,supplies]
	elif mode=="Testtreffer": orders.text="H   •   Herkunft des Schusses anklicken"
	elif mode=="Artillerie": orders.text="T   •   Ziel innerhalb von 26 m eines Trupps anklicken"
	elif mode!="": orders.text=mode+"   /   Ziel anklicken    •    Esc abbrechen"+("    /    max. 16 m" if mode=="Granate" else "    /    min. 7 m")
	if notice_time>0: orders.text=notice
	if paused: orders.text="Pause   •   P zum Fortsetzen"
	var p=ground(get_viewport().get_mouse_position())
	var idx=snap(p) if p!=null else -1
	for i in preview.size():
		var m=preview[i]
		m.visible=false
		if selected!=2 and idx>=0 and mode=="":
			var n=ceili(active().hp/100)
			m.visible=i<n
			m.position=place(idx,i,maxi(1,n))+Vector3.UP*.12
	highlights[0].visible=selected==2
	highlights[0].position=tank.position+Vector3.UP*.07
	highlights[0].scale=Vector3.ONE*1.55
	highlights[1].visible=mode in ["Granate","Kanone","Artillerie","Testtreffer"] and p!=null
	if highlights[1].visible: highlights[1].position=p+Vector3.UP*.07

func _process(dt):
	var move=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if number_field.has_focus(): move=Vector3.ZERO
	focus=(focus+move.rotated(Vector3.UP,yaw)*distance*.65*dt).limit_length(42)
	update_camera()
	if not paused:
		dt=minf(dt,.05)
		var d=tank_goal-tank.position
		if armor.can_drive() and d.length()>.1 and fire_time<0:
			tank.rotation.y=rotate_toward(tank.rotation.y,atan2(-d.x,-d.z),dt*2)
			if -tank.basis.z.dot(d.normalized())>.93: tank.position=tank.position.move_toward(tank_goal,dt*6)
		effects(dt)
		fight(dt)
	for s in squads: formation(s,0 if paused else dt)
	refresh()

func open_map(id,climate):
	get_tree().set_meta("map_number",id)
	get_tree().set_meta("climate",climate)
	restart()

func load_number(input=number_field.text):
	number_field.release_focus()
	if not input.is_valid_int() or int(input)<0:
		tell("Kartennummer 0 bis 999999")
		return
	open_map(int(input),terrain_plan.climate if terrain_plan else 0)

func roll_map():
	open_map(randi_range(1,999999),terrain_plan.climate if terrain_plan else 0)

func change_climate():
	if terrain_plan:
		open_map(terrain_plan.number,(terrain_plan.climate+1)%3)
	else: roll_map()

func add_sector(title,pos,radius):
	var marker=ring(radius,GOLD)
	marker.position=pos+Vector3.UP*.1
	var tag=Label.new()
	badge(tag,Vector2.ZERO,0)
	tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sectors.append({"title":title,"pos":pos,"radius":radius,"marker":marker,"tag":tag,"owner":0,"progress":0.0,"battle":false})

func capture(dt):
	held=0
	for point in sectors:
		var blue=false
		var red=false
		for team in squads:
			if team.hp<=0 or team==engineer or team.pos.distance_to(point.pos)>point.radius: continue
			if team.enemy: red=true
			else: blue=true
		point.battle=blue and red
		var dir=int(blue)-int(red)
		point.progress=clampf(point.progress+dt*dir,-10,10)
		if point.progress*point.owner<=0: point.owner=0
		if absf(point.progress)>=10: point.owner=signi(int(point.progress))
		if point.owner==1: held+=1
		if point.title=="C": gauge=point.progress
	income+=held*dt
	supplies+=floori(income)
	income-=floori(income)

func show_sectors(occupied):
	for point in sectors:
		var col=CYAN if point.owner==1 else (RED if point.owner==-1 else GOLD)
		point.marker.material_override.albedo_color=col
		var label=point.tag
		label.visible=not cam.is_position_behind(point.pos)
		if not label.visible: continue
		var suffix=""
		if point.battle: suffix=" • Kampf"
		elif absf(point.progress)>0 and absf(point.progress)<10:
			suffix=" %s %d%%" % ["+" if point.progress>0 else "−",absf(point.progress)*10]
		label.text=point.title+suffix
		label.modulate=col
		label.reset_size()
		var rect=label.get_rect()
		rect.position=cam.unproject_position(point.pos+Vector3.FORWARD*point.radius)-rect.size*.5
		for j in 5:
			if not occupied.any(func(other): return other.intersects(rect.grow(2))): break
			rect.position.y-=rect.size.y+3
		label.position=rect.position
		occupied.append(rect)
