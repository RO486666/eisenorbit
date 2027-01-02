extends RefCounted

var hull: Node3D
var gun_node: Node3D
var deck=preload("res://boden/aufsitzen.gd").new()
var drive_route={}
var tracks=preload("res://boden/laufwerk.gd").new()
var goal=Vector3.ZERO
var fire_order=null
## Dauerfeuer auf diese Stelle, siehe dauerfeuer.gd
var barrage=null
var duel_time=0.0
var deployed_enemy=false
var personnel={}
const SEATS=["Fahrer","Bordschütze","Gunner","Kommandant","Top-MG"]
var atx=2
var charge=0.0
var reverse=false
var weapon="HE"
var pending="HE"
const LOAD_SECONDS=3.4
# Fahrgefühl an der Front: 40 Tonnen, kein Spielzeug.
const PACE=4.6
const PACE_REVERSE=2.4
const PUSH=1.35
const BRAKE=3.0
const TURN=.62
const TURN_PUSH=.85
const TURRET_TURN=.78
var velocity=0.0
var held=false
var embark=null
var idle_since=0.0
var mission=null
var kind="panzer"
var unload=null
var hunt=null
var burst_side=1
var duel_hits=0
var shots_left=3
var spec:
	get: return field.Units.VEHICLES[kind]
var spin=0.0
var barrel
var barrel_back=0.0
var sway=Vector3.ZERO
var sway_speed=Vector3.ZERO
var turret_spin=0.0
const SWITCH_SECONDS=4.5
var chamber=""
var coax_time=0.0

func load_round(round_kind):
	if round_kind=="Koax" or chamber==round_kind or not ready_weapon(round_kind): return
	duel_time=LOAD_SECONDS if chamber.is_empty() else SWITCH_SECONDS
	chamber=round_kind

func load_status():
	if kind!="panzer" and not gun and staffed(2): return "lädt %.1f s"%duel_time if kind=="art" and duel_time>0 else "feuerbereit"
	if gun or not staffed(2): return "Kanone ausgefallen"
	if chamber.is_empty(): return "Keine Granate geladen"
	if not ready_weapon(chamber): return chamber+" leer"
	if duel_time>0: return "%s laden · %.1f s"%[chamber,duel_time]
	return chamber+" bereit"

var smoke_delay=0.0
var critical=-1.0
var damage_fx=[]
var plates={"Front":100,"Seite":100,"Heck":100}
var aboard=[]
var entrants=[]
var overflow=[]
var boarding=false
var mechanic={}
var hatch:Button
var mg_hold_fire=false
var inventory={"cannon":20,"mg":600,"kits":2,"artillery":6}
var repair_source={}
var repair_person=-1
var one_out=false
var hp=100
var track=false
var engine=false
var gun=false
var owner=1
var repairing=false
var repair_time=0.0
var tools_ready=false
var repair_target=Vector3.ZERO
var repair_side=-1
var repair_part=""
var toolbox=null
var reload_time=6.0
var shell_time=-1.0
var aim=Vector3.ZERO
var warning
var timer_label: Label
var status: Label
var projectile
var holes=[]
var beast=false
var hit_at=-99.0
var knit=0.0
var haste=1.0
var hover=false
var field
var bar: HBoxContainer

func bind_vehicle(scene,body_node,turret_node,side):
	field=scene
	hull=body_node
	gun_node=turret_node
	owner=side
	goal=hull.position
	if scene.front.enabled:
		var skin=turret_node.get_child(0)
		scene.tank_mesh("barrel")
		if not hull.get_child(0).material_override is ShaderMaterial and hull.get_child(0) is MeshInstance3D:
			# Der erste Panzer steht schon vor dem Gefecht da und wird hier umgerüstet.
			hull.get_child(0).mesh=scene.tank_mesh("tank")
			for part_ in [hull.get_child(0),skin]: part_.material_override=scene.steel_paint()
		if not scene.tank_meshes.has("open"): scene.tank_meshes.open=scene.vehicle_kit().turret(false)
		if kind=="panzer":
			skin.mesh=scene.tank_meshes.open
			barrel=scene.body(scene.tank_meshes.barrel)
			barrel.material_override=skin.material_override
			turret_node.add_child(barrel)
		if kind in ["apc","flak"]: inventory={"cannon":0,"mg":900,"kits":1,"artillery":0}
		elif kind=="art": inventory={"cannon":24,"mg":0,"kits":1,"artillery":0}
		elif kind=="flame": inventory={"cannon":0,"mg":600,"kits":1,"artillery":0}
		if kind!="panzer": atx=0
	deck.field=scene
	deck.vehicle_ref=weakref(self)
	if scene.front.enabled and side!=0:
		var crew={"n":5,"title":"Besatzung","members":[],"enemy":side<0}
		for i in 5: crew.members.append(hull.position)
		scene.groups.register(crew)
		aboard=crew.ids

var final_yaw=null

func drive_to(position):
	# Befehl des Spielers: Liegt das Ziel nah hinter dem Heck, setzt der Fahrer zurück, statt zu wenden.
	if field.front.enabled:
		var way=position-hull.position
		way.y=0
		reverse=way.length()<24 and (-hull.basis.z).dot(way.normalized())<-.5
	set_goal(position)

func set_goal(position):
	final_yaw=null
	stalled=0
	goal=position
	if self==field.primary_armor: field.tank_goal=position

func setup(scene):
	bind_vehicle(scene,scene.tank,scene.turret,1)
	timer_label=Label.new()
	status=Label.new()
	bar=HBoxContainer.new()
	warning=field.ring(6,field.RED)
	warning.hide()
	projectile=field.body(SphereMesh.new())
	projectile.scale=Vector3(.34,.34,.8)
	projectile.material_override=field.color_mat(field.GOLD)
	field.add_child(projectile)
	projectile.hide()
	field.badge(timer_label,Vector2.ZERO,0)
	timer_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	timer_label.hide()
	field.badge(status,Vector2(20,133),315)
	status.mouse_filter=Control.MOUSE_FILTER_IGNORE
	field.hud.add_child(bar)
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.offset_left=-200
	bar.offset_right=-20
	bar.offset_top=90
	bar.offset_bottom=148
	bar.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	hatch=field.action(bar,"Aussteigen",func(): field.armor.hatch_click())

func toggle_mg():
	if field.paused or owner!=1 or hp<=0: return
	mg_hold_fire=not mg_hold_fire
	if not mg_hold_fire: reload_time=0
	field.tell("Panzer-MG hält Feuer" if mg_hold_fire else "Panzer-MG feuerbereit")

func can_drive():
	return hp>0 and owner!=0 and staffed(0) and not track and not engine and not repairing

func spotted(p):
	if field.vision.sees_ground(p,false): return true
	for team in field.enemies:
		for i in field.vision.visible_members(team,false):
			if team.members[i].distance_to(p)<2.0: return true
	return false

func order(p):
	if field.mode=="Testtreffer":
		hit(p,85,"Testtreffer")
		field.mode=""
		return
	if shell_time>=0 or field.fire_time>=0 or field.fuse>=0:
		return field.tell("Feuerauftrag läuft")
	if inventory.artillery<=0: return field.tell("Artillerie leer   /   Schützen zum Lager")
	if not spotted(p): return field.tell("Kein Sichtkontakt   /   Trupp näher heranbringen")
	inventory.artillery-=1
	aim=p
	shell_time=2.8
	warning.position=p+Vector3.UP*.13
	warning.show()
	timer_label.show()
	projectile.show()
	field.mode=""

func exit_tank(single=false,forced=false):
	if owner==0 or hp<=0 or (not forced and owner<0) or not personnel.is_empty(): return
	var hostile=owner<0
	if aboard.is_empty():
		var initial={"n":3,"title":"Besatzung","members":[hull.position,hull.position,hull.position],"enemy":hostile}
		field.groups.register(initial)
		aboard=initial.ids
	deck.waiting.clear()
	deck.dismount(deck.riders.keys())
	one_out=single
	owner=0
	set_goal(hull.position)
	var spot=hull.position+hull.basis.x*3.4
	var count=1 if single else (3 if aboard.is_empty() else aboard.size())
	field.spawn("Mechaniker" if single else "Besatzung",spot,count,hostile,false)
	personnel=field.squads.back()
	if not aboard.is_empty():
		personnel.hp=0.0
		field.groups.next_group+=1
		for i in count:
			field.groups.people.erase(personnel.ids[i])
			var id=aboard.pop_front()
			personnel.ids[i]=id
			var person=field.groups.people[id]
			person.group=field.groups.next_group
			personnel.hp+=person.hp
	for i in personnel.n:
		personnel.members[i]=spot if single else spot+field.slot(i,count,false)
	field.advance_members(personnel,0)
	field.formation(personnel)
	if not hostile and field.armor==self: field.select(4)

func approach(team):
	team.follow.clear()
	team.posts.clear()
	team.line=-1
	team.cover=-1
	var side=1 if (team.pos-hull.position).dot(hull.basis.x)>=0 else -1
	team.goal=hull.position+hull.basis.x*3.4*side

func hatch_click():
	if field.paused or repairing or boarding or field.fire_time>=0: return
	if owner==1: exit_tank()
	elif owner==0 and field.selected!=2 and not field.groups.chosen.is_empty(): context_order()
	else: toggle_crew()

func pioneers_repair_on_click():
	return hp<100 and field.groups.chosen.any(func(id): return field.groups.people[id].role==field.engineer.title)

func context_order():
	if hp<=0 or owner<0 or repairing or boarding or field.fire_time>=0:
		return field.tell("Panzer nicht verfügbar")
	var g=field.groups
	for id in g.chosen:
		var team=g.find_unit(id)
		if team.is_empty() or (field.busy(team) and not deck.rides(team) and not deck.is_boarding(team)): return field.tell("Einheit beschäftigt")
	if pioneers_repair_on_click():
		deck.dismount(g.chosen)
		for id in g.chosen:
			if g.people[id].role!=field.engineer.title: continue
			var team=g.find_unit(id)
			if not g.whole(team) and team.ids.size()>1:
				field.detach(team,team.ids.find(id))
				team=field.solo
			field.choose_team(team)
			return repair()
	if owner==1 and (not field.front.enabled or aboard.size()>=5): return deck.order(field.sandbox.enabled)
	deck.dismount(g.chosen)
	var capacity=5 if field.front.enabled else 4 if field.sandbox.enabled else 3
	entrants=g.chosen.slice(0,capacity-aboard.size())
	overflow=g.chosen.slice(entrants.size(),entrants.size()+(8 if field.front.enabled else 4)) if field.sandbox.enabled else []
	if entrants.is_empty(): return
	if not personnel.is_empty() and g.whole(personnel) and entrants.size()==personnel.ids.size():
		approach(personnel)
	else:
		g.choose(entrants)
		for id in entrants:
			var team=g.find_unit(id)
			if team.ids.size()>1:
				field.detach(team,team.ids.find(id))
				team=field.solo
			approach(team)
			team.goal+=hull.basis.z*(entrants.find(id)-1)
		g.choose(entrants)
	boarding=true
	field.tell("%d steigen ein" % entrants.size())

func toggle_crew():
	if field.paused: return
	if hp<=0: return field.tell("Wrack")
	if owner<0: return field.tell("Feindlicher Panzer")
	if boarding or repairing or field.fire_time>=0: return field.tell("Auftrag läuft")
	if owner==1:
		if hp<100 and inventory.kits>0:
			exit_tank(true)
			repair()
		else: exit_tank()
		return
	if personnel.is_empty() or personnel.hp<=0: return field.tell("Keine Besatzung verfügbar")
	field.select(4)
	approach(personnel)
	entrants=personnel.ids.duplicate()
	boarding=true

func enter_tank():
	for id in entrants:
		var team=field.groups.find_unit(id)
		aboard.append(id)
		team.follow.erase(id)
		team.ids.erase(id)
		team.hp-=field.groups.people[id].hp
		if not team.ids.is_empty(): continue
		team.hp=0
		field.formation(team)
		if team==personnel or team.has("origin"):
			field.squads.erase(team)
			team.node.queue_free()
			team.label.queue_free()
			for mark in team.marks: mark.queue_free()
	if not personnel.is_empty() and not personnel.ids.is_empty():
		personnel.origin=4
	personnel={}
	entrants=[]
	one_out=false
	owner=1
	boarding=false
	if not overflow.is_empty():
		deck.board(overflow,field.front.enabled)
		overflow=[]
	if field.armor==self: field.select(2)
	field.tell("Besatzung an Bord")

func repair():
	if field.paused or boarding: return
	if repairing:
		repairing=false
		return
	if hp<=0: return field.tell("Wrack   /   Neu für einen neuen Panzer")
	if owner<0: return field.tell("Feindlicher Panzer")
	if hp==100: return field.tell("Panzer intakt")
	mechanic=field.active() if field.selected!=2 else field.engineer
	if mechanic.hp<=0 or deck.rides(mechanic) or deck.is_boarding(mechanic): return field.tell("Zum Reparieren zuerst absitzen")
	repair_source=inventory
	repair_person=-1
	var candidates=mechanic.ids if field.selected==2 else field.groups.chosen
	for id in ([] if one_out and mechanic==personnel else candidates):
		var personal=field.groups.people[id].inventory
		if personal.kits<=0: continue
		var team=field.groups.find_unit(id)
		if team.is_empty() or field.busy(team): continue
		repair_source=personal
		repair_person=id
		mechanic=team
		break
	if repair_source.kits<=0: return field.tell("Keine Reparatursets   /   Zum Lager")
	if mechanic==field.builder and not field.job.is_empty(): return field.tell("Pioniere beschäftigt")
	field.choose_team(mechanic)
	set_goal(hull.position)
	approach(mechanic)
	boarding=false
	repairing=true
	repair_time=0
	if field.front.enabled:
		if repair_person<0: repair_person=mechanic.ids[0]
		tools_ready=false
		repair_target=hull.to_global(Vector3(2.55,0,3.8))
		mechanic.goal=repair_target
		if toolbox==null:
			toolbox=field.body(BoxMesh.new())
			toolbox.scale=Vector3(.58,.34,.36)
			toolbox.material_override=field.color_mat(field.GOLD)
			field.add_child(toolbox)
		toolbox.position=hull.to_global(Vector3(1.7,1.9,2.7))
		toolbox.show()

func repair_label():
	if not tools_ready: return "Werkzeug holen"
	if repair_time<=0: return "Unterwegs · "+repair_part
	return "%s · %d%%" % [repair_part,int(repair_time*20)]

func service_point():
	if not field.front.enabled: return mechanic.pos.distance_to(hull.position)<4
	var person=field.groups.people[repair_person]
	if tools_ready: toolbox.position=person.pos+Vector3(.35,.8,0)
	if person.pos.distance_to(repair_target)>.85: return false
	if tools_ready: return true
	tools_ready=true
	var local=Vector3(0,0,-3.85)
	repair_part="Front"
	if track or gun or plates.Seite<100:
		local=Vector3(2.9*repair_side,0,0)
		repair_part="Kette" if track else "Kanone" if gun else "Seite"
	elif engine or plates.Heck<100:
		local=Vector3(0,0,3.85)
		repair_part="Motor"
	repair_target=hull.to_global(local)
	mechanic.goal=repair_target
	return false

func sparks(p,dir):
	# Abpraller: ein paar kurze Funken springen von der Panzerung weg.
	field.wucht.impact(p,true)
	for i in 6: field.wucht.bolt(p,p+(dir+field.wucht.spray(.9)).normalized()*field.wucht.rng.randf_range(1.2,2.6),field.GOLD,0,16,.35)

func streak(a,b,color):
	var mesh=BoxMesh.new()
	mesh.size=Vector3(.08,.08,a.distance_to(b))
	var bolt=field.body(mesh)
	bolt.material_override=field.color_mat(color)
	field.add_child(bolt)
	bolt.position=(a+b)*.5
	if a.distance_to(b)>.01: bolt.look_at(b)
	field.tracers.append([bolt,.18])

var disclosed_until=0.0
var hit_time=0.0
var hit_text=""
var hit_source=Vector3.ZERO
var stalled=0.0

func report_hit(source,weapon,result):
	hit_source=source
	hit_text=weapon+"  ·  "+result
	hit_time=5.0

func stop_reason():
	if hp<=0: return "Panzer zerstört"
	if repairing: return "Reparatur läuft"
	var faults=PackedStringArray()
	if track: faults.append("Kette gerissen")
	if engine: faults.append("Motorschaden")
	if boarding: faults.append("Einsteigen")
	if owner==0: faults.append("Keine Besatzung")
	if not faults.is_empty(): return "Halt  ·  "+" + ".join(faults)
	if not deck.waiting.is_empty(): return "Wartet auf Mitfahrer"
	if field.shot_vehicle==self and field.fire_time>=0: return "Feuerauftrag läuft"
	if stalled>.65: return "Weg blockiert · neues Ziel wählen"
	return ""

func hit(source,power,weapon="Panzerkanone"):
	if hp<=0: return
	if owner<0: field.front.defense.alarm(field,hull.position)
	var friendly=owner==1
	var tank=hull
	var dir=(source-tank.position).normalized()
	var facing=-tank.basis.z.dot(dir)
	var zone="Front" if facing>.6 else ("Heck" if facing<-.6 else "Seite")
	var armor=field.Units.VEHICLES[kind][zone]
	var center=tank.position+Vector3.UP*1.6
	if not field.front.enabled: streak(source+Vector3.UP,center,field.RED)
	if power<armor*plates[zone]/100.0:
		if field.front.enabled: sparks(center+dir*2.2,dir)
		else: streak(center,center+dir*4+Vector3.UP*3+Vector3.RIGHT,field.GOLD)
		if friendly: report_hit(source,weapon,"Abpraller")
		return
	var damage=42 if zone=="Heck" else 27
	if field.front.enabled:
		plates[zone]=maxi(0,plates[zone]-45)
		if weapon=="ATX": damage=90 if zone=="Front" else 115
		elif weapon=="Rakete": damage=34 if zone=="Front" else (46 if zone=="Seite" else 62)
		elif weapon in ["Flak","Flammen"]: damage=9
		elif weapon=="AT": damage=32 if zone=="Front" else (48 if zone=="Seite" else 68)
		if zone=="Seite": repair_side=1 if tank.basis.x.dot(dir)>0 else -1
		if kind!="panzer" and damage>9: damage=roundi(damage*1.35)
		if (zone=="Heck" or power>=160 or hp-damage<=25) and damage>12:
			if critical<0: critical=0
	hp=maxi(0,hp-damage)
	var evacuated=not deck.riders.is_empty()
	deck.dismount(deck.riders.keys())
	deck.waiting.clear()
	var part=""
	if hp==0:
		if field.front.enabled:
			for id in aboard:
				field.groups.people[id].hp=0
				field.life.dead(field.groups.people[id],hull.position+hull.basis.x*3)
			field.debris.throw(hull.position+Vector3.UP*1.8,Vector3.ZERO,Color("39424a"),16,.5,6)
			aboard.clear()
			field.fx.deploy(field,"fire",hull.position)
			field.wucht.explosion(hull.position+Vector3.UP,1.7)
			field.shock(hull.position,11,1.2)
			for i in 12:
				var ray=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/12)*3
				field.wucht.bolt(center,center+ray*2+Vector3.UP*(i%4),field.GOLD,0,22,.5)
			field.damage_walls(hull.position,100)
			field.sandbox.damage(hull.position,100,3)
			for team in field.squads.duplicate():
				if field.is_vehicle_rider(team): continue
				for i in range(team.ids.size()-1,-1,-1):
					if team.members[i].distance_to(hull.position)<3.5: field.groups.hurt(team,i,110)
			clear_damage()
		owner=0
		repairing=false
		set_goal(hull.position)
		var burnt=StandardMaterial3D.new()
		burnt.albedo_color=Color("302927")
		if field.front.enabled: burnt=field.steel_paint(1.0)
		for mesh in [tank.get_child(0),gun_node.get_child(0)]: mesh.material_override=burnt
		if barrel!=null: barrel.material_override=burnt
		settle()
		gun_node.rotation.z=.38
		gun_node.position.y-=.53
		part="Wrack"
	elif damage<=12: part="Streifschuss"
	elif zone=="Front":
		part="Frontpanzerung"
	elif zone=="Heck":
		engine=true
		part="Motor"
	elif tank.basis.x.dot(dir)>0 and (not field.front.enabled or power<105):
		gun=true
		part="Kanone"
	else:
		track=true
		part="Kette"
	hit_at=field.battle.time
	if hp>0 and hp<=50 and owner!=0 and not beast:
		exit_tank(false,true)
		part+="   /   Besatzung ausgestiegen"
	if not can_drive(): set_goal(hull.position)
	if friendly: report_hit(source,weapon,part+"  ·  "+str(hp)+" %")

func crater(p):
	if field.front.enabled: return pit(p)
	var rim=field.ring(1.65,Color("58402c"))
	rim.position=p+Vector3.UP*.08
	rim.scale=Vector3(1,2.4,1)
	var dark_floor=CylinderMesh.new()
	dark_floor.top_radius=1.58
	dark_floor.bottom_radius=1.58
	dark_floor.height=.009
	dark_floor.radial_segments=15
	var soot=field.body(dark_floor)
	soot.material_override=field.color_mat(Color(.15,.105,.076,.82))
	rim.add_child(soot)
	soot.position.y=-.022
	holes.append(rim)
	if holes.size()>16: holes.pop_front().queue_free()

func pit(p):
	# Direkt an einer Hauswand bleibt kein Erdkrater, daneben nur ein kleinerer, der nicht unter die Wand reicht.
	field.update_obstacles()
	var ground=Vector3(p.x,0,p.z)
	var size=1.0
	for line in field.nearby_obstacles(field.wall_cells,ground-Vector3(3,0,3),ground+Vector3(3,0,3)):
		if line.get("house",false): size=minf(size,(line.curve.get_closest_point(ground).distance_to(ground)-.2)/2.7)
	if size<.3: return
	# Aufgeworfene Erde rings um ein dunkles Loch, jeder Krater etwas anders.
	var soil=field.planet.tint("erde").darkened(.12)
	var deep=soil.darkened(.72)
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rng=field.rng
	var n=14
	# Radius, Höhe und Farbe von innen nach außen.
	var rows=[[0.0,.02,deep],[.95,.03,deep],[1.5,.30,soil.darkened(.25)],[1.85,.27,soil],[2.7,.012,soil.darkened(.1)]]
	var points=[]
	for row in rows:
		var line=[]
		for i in n:
			var a=i*TAU/n+rng.randf_range(-.09,.09)
			var r=row[0]*rng.randf_range(.88,1.12)
			line.append([Vector3(cos(a)*r,row[1]*(rng.randf_range(.55,1.25) if row[1]>.05 else 1.0),sin(a)*r),row[2].lightened(rng.randf_range(0,.07))])
		points.append(line)
	for k in rows.size()-1:
		for i in n:
			var j=(i+1)%n
			for corner in [points[k][i],points[k][j],points[k+1][i],points[k][j],points[k+1][j],points[k+1][i]]:
				tool.set_color(corner[1])
				tool.add_vertex(corner[0])
	tool.generate_normals()
	var paint=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.roughness=1
	tool.set_material(paint)
	var hole=field.body(tool.commit())
	field.add_child(hole)
	# Knapp über der Fahrbahn, damit auch Krater auf der Straße zu sehen sind.
	hole.position=Vector3(p.x,.045,p.z)
	hole.scale=Vector3.ONE*size
	hole.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holes.append(hole)
	if holes.size()>28: holes.pop_front().queue_free()

func sheltered(p):
	for hole in holes:
		if hole.position.distance_to(p)<1.9: return true
	return false

func tick(dt):
	var tank=hull
	if hp>0 and owner==0:
		for s in field.squads:
			if s.hp>0 and s.enemy and s!=personnel and not field.is_vehicle_rider(s) and s.pos.distance_to(tank.position)<3.6:
				if s.ids.is_empty(): continue
				var member=s.ids[0]
				aboard.append(member)
				field.groups.remove_member(s,0)
				owner=-1
				personnel={}
				field.tell("Gegnerische Besatzung übernimmt Panzer")
				break
	if owner<0 and not deployed_enemy and field.enemies.is_empty(): owner=0
	if boarding:
		var ready=true
		for id in entrants:
			var team=field.groups.find_unit(id)
			if team.is_empty() or owner<0 or hp<=0:
				boarding=false
				break
			if team.members[team.ids.find(id)].distance_to(tank.position)>4.4: ready=false
		if boarding and ready and not entrants.is_empty(): enter_tank()
	if repairing:
		var team=mechanic
		if team.hp<=0 or owner<0 or not field.squads.has(team) or repair_source.kits<=0 or (repair_person>=0 and not team.ids.has(repair_person)): repairing=false
		elif service_point() and team.stress<.1:
			repair_time+=dt
			if repair_time>=5:
				repair_source.kits-=1
				hp=100
				clear_damage()
				for zone in plates: plates[zone]=100
				track=false
				gun=false
				engine=false
				repairing=false
				if one_out and team==personnel:
					entrants=team.ids.duplicate()
					boarding=true
					field.tell("Reparatur fertig   /   Steigt ein")
				else: field.tell("Panzer repariert")
	if toolbox!=null and not repairing: toolbox.hide()
	reload_time-=dt
	if field.front.enabled: systems(dt)
	elif reload_time<=0 and hp>0:
		reload_time=2.2 if owner==1 else 7
		for s in field.squads:
			var reach=(field.TANK_MG_RANGE if owner==1 else field.CANNON_RANGE) if field.front.enabled else 20.0
			if s.hp<=0 or s.enemy==(owner<0): continue
			var contacts=field.vision.visible_members(s,owner<0).filter(func(i): return s.members[i].distance_to(tank.position)<=reach)
			if contacts.is_empty(): continue
			var target=s.members[contacts[0]]
			if field.fx.obscured(tank.position,target): continue
			if not field.vision.clear(gun_node.to_global(Vector3(-.84,1.51,-.8)),target+Vector3.UP): continue
			if not field.vision.clear(gun_node.to_global(Vector3(.5,.63,-2.68)),target+Vector3.UP): continue
			if owner==1 and s.enemy:
				if inventory.mg>=6 and owner==1 and not mg_hold_fire:
					inventory.mg-=6
					if field.shot_vehicle!=self: point_turret(target,dt*8)
					for i in 6:
						var muzzle=Vector3(-.84,1.61,-1.46) if i%2==0 else Vector3(.50,.63,-2.68)
						field.fx.launch(field,gun_node.to_global(muzzle),target+Vector3.UP*(.8+.15*(i%3)),false,i*.075)
					field.groups.hurt(s,contacts[0],18)
				break
			if owner==-1 and not gun and not s.enemy and inventory.cannon>0:
				inventory.cannon-=1
				disclosed_until=field.battle.time+3
				field.fx.launch(field,gun_node.to_global(Vector3(0,.62,-5.84)),target+Vector3.UP,true,0,resolve_ground.bind(target))
				break
	if shell_time>=0:
		shell_time-=dt
		var t=clampf(1-shell_time/2.8,0,1)
		projectile.position=aim+Vector3(0,40*t*(1-t),42*(1-t))
		projectile.rotation.x=atan2(40*(1-2*t),42)
		if shell_time<=0:
			shell_time=-1
			projectile.hide()
			timer_label.hide()
			warning.hide()
			field.shot_end=aim+Vector3.UP*.15
			var saved=field.shot_vehicle
			field.shot_vehicle=null
			field.impact()
			field.shot_vehicle=saved

func display():
	var active_hatch=field.primary_armor.hatch
	active_hatch.text="Aussteigen" if owner==1 else "Einsteigen"
	active_hatch.disabled=hp<=0 or owner<0 or boarding or repairing
	var details=""
	if track: details+=" Kette"
	if engine: details+=" Motor"
	if gun: details+=" Kanone"
	if boarding: details+="  Einsteigen"
	if repairing: details+="  "+(repair_label() if field.front.enabled else "Reparatur %d%%" % int(repair_time*20))
	if not deck.waiting.is_empty(): details+="  Aufsitzen"
	if not deck.riders.is_empty(): details+="  Innen %d/4 · Außen %d/4" % [deck.count_inside(),deck.riders.size()-deck.count_inside()]
	var name="Panzer" if owner==1 else ("Feind" if owner==-1 else "Verlassen")
	if hp==0: name="Wrack"
	field.primary_armor.status.text="%s %d%%   •   Artillerie ×%d%s" % [name,hp,field.primary_armor.inventory.artillery,details]
	if field.front.enabled and owner==1 and details=="":
		field.primary_armor.status.text=("Rückwärtsgang   ·   " if reverse else "")+("Turm sucht selbst Ziele" if fire_order==null else "Ziel   ·   "+pending)+"   ·   "+load_status()
	if field.primary_armor.shell_time>=0:
		field.primary_armor.timer_label.visible=not field.cam.is_position_behind(field.primary_armor.aim)
		var label=field.primary_armor.timer_label
		label.text="Einschlag %.1f s" % field.primary_armor.shell_time
		label.position=field.cam.unproject_position(field.primary_armor.aim)+Vector2(-70,-70)
		label.modulate=field.RED

func blocks_fire(attacker, target):
	if hp<=0: return false
	var start=hull.to_local(attacker)
	var end=hull.to_local(target)
	var hull=AABB(Vector3(-1.5,-.4,-2.35),Vector3(3.0,.8,4.7))
	if hull.has_point(start) or hull.has_point(end): return false
	return hull.intersects_segment(start,end)!=null

func drive(dt):
	hit_time=maxf(0,hit_time-dt)
	if self==field.primary_armor: goal=field.tank_goal
	if unload!=null:
		field.ship.step_vehicle(self,dt)
		if hull.visible: field.wucht.wheel_dust(hull,velocity,0,dt)
		return
	if field.front.enabled: return roll(dt)
	if not can_drive() or boarding or not deck.waiting.is_empty() or field.shot_vehicle==self and field.fire_time>=0: return
	if hull.position.distance_to(goal)<=.1:
		align_front(dt)
		return
	var waypoint=field.drive_grid.next_waypoint(self) if field.sandbox.enabled else goal
	var delta=waypoint-hull.position
	if delta.length()<=.05:
		if not drive_route.get("blocked",false) and final_yaw!=null: align_front(dt)
		stalled+=dt
		return
	var sign_dir=-1 if reverse else 1
	hull.rotation.y=rotate_toward(hull.rotation.y,atan2(-delta.x*sign_dir,-delta.z*sign_dir),dt*(1.12 if field.front.enabled else 2.0))
	if -sign_dir*hull.basis.z.dot(delta.normalized())>.99999:
		var candidate=hull.position.move_toward(waypoint,dt*field.tank_travel_speed(self)*(.45 if reverse else .72 if field.front.enabled else 1.0))
		if field.sandbox.enabled and not field.drive_grid.can_move(self,candidate):
			stalled+=dt
			drive_route.blocked=true
			drive_route.retry=Time.get_ticks_msec()+150
			return
		stalled=0
		hull.position=candidate
		if field.sandbox.enabled: field.abilities.destroy_bushes(candidate,1.45)

func roll(dt):
	# Kette und Masse: anfahren, ausrollen, im Stand drehen, in der Kurve langsamer.
	var before=velocity
	var wanted=0.0
	var turn=0.0
	var moving=can_drive() and not boarding and deck.waiting.is_empty() and not (field.shot_vehicle==self and field.fire_time>=0)
	var sign_dir=-1 if reverse else 1
	var remaining=hull.position.distance_to(goal)
	var close=false
	var point=goal
	if moving and remaining>.1:
		point=field.drive_grid.next_waypoint(self)
		var delta=point-hull.position
		if stalled>3 and remaining<9 and field.pilot.vehicle!=self:
			# Der Platz ist besetzt: Hier ist er angekommen, statt ewig davor zu warten.
			goal=hull.position
			stalled=0
			if self==field.primary_armor: field.tank_goal=goal
		elif delta.length()<=.05:
			stalled+=dt
			if not drive_route.get("blocked",false) and final_yaw!=null: turn=front_turn(final_yaw)
		else:
			var error=angle_difference(hull.rotation.y,atan2(-delta.x*sign_dir,-delta.z*sign_dir))
			var limit=minf(field.tank_travel_speed(self),PACE_REVERSE if reverse else spec.pace)*field.weather.pace*haste
			# Die letzten Zentimeter gleitet die Kette ohne neue Lenkbewegung ins Ziel.
			close=delta.length()<.9 and absf(velocity)<1.5
			if close: error=0
			turn=clampf(error*2.6,-TURN,TURN)
			wanted=limit*clampf(1.15-absf(error)*1.9,0,1)
			var path=drive_route.get("path",[])
			var index=drive_route.get("index",0)
			var exit_speed=.12
			if index<path.size()-1:
				var corner=delta.angle_to(field.drive_grid.world(path[index+1])-point)
				exit_speed=lerpf(limit,.7,clampf(corner/1.1,0,1))
			wanted=minf(wanted,sqrt(2*BRAKE*.55*delta.length())+exit_speed)
			wanted*=sign_dir
	elif moving and final_yaw!=null and absf(velocity)<.3: turn=front_turn(final_yaw)
	if reverse and owner==1 and remaining<=.1 and final_yaw==null: reverse=false
	if field.pilot.vehicle==self:
		# Von Hand gelenkt: Gas und Lenkung kommen vom Spieler.
		moving=false
		set_goal(hull.position)
		if can_drive() and not boarding:
			wanted=field.pilot.throttle*(PACE_REVERSE if field.pilot.throttle<0 else spec.pace*1.15)*field.weather.pace
			turn=field.pilot.steer*TURN
		else: wanted=0.0
	var slowing=absf(wanted)<absf(velocity) or wanted*velocity<0
	velocity=move_toward(velocity,wanted,dt*(BRAKE if slowing else PUSH*spec.pace/PACE))
	spin=move_toward(spin,turn,dt*TURN_PUSH*(2.2 if absf(turn)<absf(spin) else 1.0))
	if absf(spin)>.0005: hull.rotation.y=wrapf(hull.rotation.y+spin*dt,-PI,PI)
	if final_yaw!=null and absf(velocity)<.05 and absf(angle_difference(hull.rotation.y,final_yaw))<.006:
		if remaining<=.1 or hull.position.distance_to(point)<=.05:
			hull.rotation.y=final_yaw
			final_yaw=null
			spin=0
	if absf(velocity)>.002:
		var step=-hull.basis.z*velocity*dt
		if close: step=(point-hull.position).limit_length(absf(velocity)*dt)
		var candidate=hull.position+Vector3(step.x,0,step.z)
		field.drive_grid.step=dt
		if field.drive_grid.can_move(self,candidate):
			stalled=0
			hull.position=candidate
			field.abilities.destroy_bushes(candidate,1.45)
		else:
			velocity=0
			stalled+=dt
			if moving:
				drive_route.blocked=true
				drive_route.retry=Time.get_ticks_msec()+150
	settle_suspension(dt,(velocity-before)/maxf(dt,.001))
	if hull.visible: field.wucht.wheel_dust(hull,velocity,spin,dt)

func front_turn(wanted_yaw):
	return clampf(angle_difference(hull.rotation.y,wanted_yaw)*2.6,-TURN,TURN)

func settle_suspension(dt,push):
	if hp<=0: return
	sway_speed.x+=clampf(push,-9,5)*.55*dt
	sway_speed.z+=spin*velocity*.45*dt
	if absf(velocity)>.4: sway_speed+=Vector3(randf_range(-1,1),0,randf_range(-1,1))*dt*absf(velocity)*.16
	# Gedämpfte Federung in kurzen Schritten, damit große Zeitschritte ruhig bleiben.
	var parts=ceili(dt/.02)
	var h=dt/parts
	for i in parts:
		sway_speed+=(-sway*38-sway_speed*6.2)*h
		sway+=sway_speed*h
	sway.x=clampf(sway.x,-.11,.11)
	sway.z=clampf(sway.z,-.11,.11)
	barrel_back=maxf(0,barrel_back-dt*1.15)
	pose()

func pose():
	var tilt=Basis.from_euler(Vector3(sway.x,0,sway.z))
	hull.get_child(0).basis=tilt
	gun_node.position=tilt*(Vector3.UP*1.8)
	var local=Vector3(sway.x,0,sway.z).rotated(Vector3.UP,-gun_node.rotation.y)
	gun_node.rotation.x=local.x
	gun_node.rotation.z=local.z
	if barrel!=null: barrel.position.z=barrel_back

func settle():
	if not field.front.enabled: return
	sway=Vector3.ZERO
	sway_speed=Vector3.ZERO
	barrel_back=0
	velocity=0
	spin=0
	pose()

func kick(direction):
	# Rückstoß: Rohr fährt zurück, die Wanne nickt gegen die Schussrichtung.
	var local=hull.basis.inverse()*direction
	sway_speed.x-=local.z*.50
	sway_speed.z+=local.x*.58
	barrel_back=.62

func align_front(dt):
	if final_yaw==null: return
	hull.rotation.y=rotate_toward(hull.rotation.y,final_yaw,dt*(1.12 if field.front.enabled else 2))
	if absf(angle_difference(hull.rotation.y,final_yaw))<.001: final_yaw=null

func attack_order(point,round_kind="HE"):
	if field.front.enabled and kind!="panzer":
		if owner!=1 or hp<=0 or gun or not staffed(2): return field.tell("Waffe nicht bereit")
		var d=point.distance_to(hull.position)
		if d>spec.reach: return field.tell("Außer Reichweite · %d m"%spec.reach)
		if kind=="art" and d<28: return field.tell("Ziel zu nah für die Haubitze")
		fire_order=point
		shots_left=3
		charge=0
		track_delay=0
		return field.tell("Ziel für %s"%spec.name)
	if field.front.enabled:
		if not ready_weapon(round_kind): return field.tell("Waffe nicht bereit")
		var reach=field.TANK_MG_RANGE if round_kind=="Koax" else field.CANNON_RANGE
		if point.distance_to(hull.position)>reach: return field.tell("Außer Reichweite")
		if point.distance_to(hull.position)<4: return field.tell("Ziel zu nah")
		load_round(round_kind)
		pending=round_kind
		fire_order=point
		return
	if owner!=1 or hp<=0 or gun or inventory.cannon<=0:
		return field.tell("Kanone nicht verfügbar")
	if field.front.enabled and point.distance_to(hull.position)>field.CANNON_RANGE: return field.tell("Außer Reichweite · Kanone %d m" % field.CANNON_RANGE)
	if point.distance_to(hull.position)<4.0: return field.tell("Ziel zu nah")
	fire_order=point
	set_goal(hull.position)
	field.tell("Feuerbefehl erteilt")

func point_turret(point,step):
	var delta=point-hull.position
	var desired=atan2(-delta.x,-delta.z)-hull.rotation.y
	gun_node.rotation.y=rotate_toward(gun_node.rotation.y,desired,step)
	return absf(angle_difference(gun_node.rotation.y,desired))<(.035 if field.front.enabled else .1)

func track_turret(point,dt):
	var delta=point-hull.position
	var error=absf(angle_difference(gun_node.rotation.y,atan2(-delta.x,-delta.z)-hull.rotation.y))
	turret_spin=move_toward(turret_spin,minf(TURRET_TURN,.06+error*2.4),dt*1.3)
	return point_turret(point,dt*turret_spin)

func fire_at(point):
	if field.front.enabled and point.distance_to(hull.position)>field.CANNON_RANGE: return
	var obstruction=field.wall_intercept(gun_node.to_global(Vector3(0,.62,-2)),point+Vector3.UP*.8)
	if obstruction!=null: point=obstruction
	disclosed_until=field.battle.time+3
	inventory.cannon-=1
	duel_time=3.4
	if field.sounds[0].stream and not field.sounds[0].playing: field.sounds[0].play()
	field.fx.launch(field,gun_node.to_global(Vector3(0,.62,-5.84)),point+Vector3.UP*.8,true,0,resolve_ground.bind(point))

func resolve_ground(point):
	if field.front.enabled: field.shock(point,9,1.5)
	field.primary_armor.crater(point)
	field.abilities.destroy_bushes(point,4)
	field.damage_walls(point,110)
	field.sandbox.damage(point,140,4)
	for other in field.vehicles:
		if other!=self and other.hull.position.distance_to(point)<3.15:
			other.hit(hull.position,120)
	for squad in field.squads:
		if field.is_vehicle_rider(squad): continue
		for i in range(squad.ids.size()-1,-1,-1):
			var distance=squad.members[i].distance_to(point)
			if distance<3.6 and not (field.front.enabled and field.Specials.absorb(field,squad.members[i],point,60,not squad.enemy)): field.groups.hurt(squad,i,160 if distance<=1.2 else 115*(1-distance/3.6))

func duel(dt):
	if owner==0 or hp<=0: return
	if field.front.enabled:
		coax_time=maxf(0,coax_time-dt)
		if not chamber.is_empty() and ready_weapon(chamber) and not boarding:
			duel_time=maxf(0,duel_time-dt*pace())
		return field.pilot.gunner(self,dt) if field.pilot.vehicle==self else engage(dt)
	duel_time=maxf(0,duel_time-dt*pace())
	if fire_order!=null and owner==1:
		if gun or inventory.cannon<=0 or repairing: fire_order=null
		elif field.shot_vehicle!=self and point_turret(fire_order,dt*3.1) and duel_time<=0:
			fire_at(fire_order)
			fire_order=null
		return
	var enemy=null
	var nearest=field.CANNON_RANGE+.001 if field.front.enabled else 43.0
	for other in field.vehicles:
		if other.owner==0 or other.owner==owner or other.hp<=0: continue
		var distance=hull.position.distance_to(other.hull.position)
		if field.fx.obscured(hull.position,other.hull.position) or distance>=nearest or not field.vision.sees_vehicle(other,owner<0): continue
		nearest=distance
		enemy=other
	if owner<0 and not field.front.enabled:
		if enemy!=null and nearest>17.0: set_goal(enemy.hull.position+(hull.position-enemy.hull.position).normalized()*15.0)
		elif enemy!=null: set_goal(hull.position)
		elif hull.position.z<-8: set_goal(Vector3(11,0,-8))
	if enemy!=null and not field.vision.clear(gun_node.global_position+Vector3.UP*.62,enemy.hull.position+Vector3.UP*1.6): return
	if enemy==null or gun or inventory.cannon<=0 or repairing or field.shot_vehicle==self and field.fire_time>=0: return
	if nearest>(field.CANNON_RANGE if field.front.enabled else 32.0): return
	if not point_turret(enemy.hull.position,dt*3.1) or duel_time>0: return
	duel_time=3.4
	disclosed_until=field.battle.time+3
	inventory.cannon-=1
	var target=enemy.hull.position+Vector3.UP*1.6
	var obstruction=field.wall_intercept(gun_node.to_global(Vector3(0,.62,-2)),target)
	var end=target if obstruction==null else obstruction
	field.fx.launch(field,gun_node.to_global(Vector3(0,.62,-5.84)),end,true,0,resolve_duel.bind(hull.position,end,enemy,obstruction!=null))

func resolve_duel(source,end,enemy,blocked):
	if blocked or not field.vehicles.has(enemy) or enemy.hull.position.distance_to(end)>3.6:
		field.damage_walls(end,110)
		field.sandbox.damage(end,105,3.6)
		field.primary_armor.crater(end)
		return
	enemy.hit(source,114)
	field.sandbox.damage(enemy.hull.position,105,3.6)
	field.abilities.destroy_bushes(enemy.hull.position,3.6)

func staffed(index):
	return not field.front.enabled or (index<aboard.size() and field.groups.people[aboard[index]].hp>0)

func dry():
	# Nichts mehr zum Schießen, je nach Bewaffnung.
	if kind=="art": return inventory.cannon==0
	return inventory.mg<5 or kind=="panzer" and inventory.cannon==0

func ready_weapon(weapon_kind):
	if kind!="panzer": return false
	if owner==0 or hp<=0 or repairing or not staffed(2): return false
	if weapon_kind=="Koax": return inventory.mg>=3
	return not gun and (atx>0 if weapon_kind=="ATX" else inventory.cannon>0)

func screen_smoke():
	if field.paused or owner!=1 or hp<=0 or smoke_delay>0: return
	for x in [-5,0,5]: field.fx.deploy(field,"smoke",hull.to_global(Vector3(x,0,-6)))
	smoke_delay=35

func clear_damage():
	critical=-1
	for puff in damage_fx: puff.queue_free()
	damage_fx.clear()

func systems(dt):
	if hp<=0: return
	smoke_delay=maxf(0,smoke_delay-dt)
	if field.docked() and kind=="panzer" and atx<2 and owner==1 and hull.position.distance_to(field.headquarters.position)<=(24 if field.front.enabled else 14):
		charge+=dt
		if charge>=5:
			atx=2
			charge=0
	elif kind=="panzer": charge=0
	if critical<0: return
	critical+=dt
	if critical>=14:
		hp=1
		hit(hull.position+hull.basis.z*5,999,"Explosion")
		return
	if damage_fx.is_empty():
		for i in 10:
			var puff=field.body(SphereMesh.new())
			puff.material_override=field.color_mat(Color("383b40"))
			gun_node.add_child(puff)
			damage_fx.append(puff)
	for i in damage_fx.size():
		var puff=damage_fx[i]
		var phase=fmod(critical*.75+i*.1,1.0)
		puff.position=Vector3(.62 if i%2 else -.62,1.3+phase*3,.26+phase)
		puff.scale=Vector3.ONE*(.45+phase*.85)
		puff.material_override.albedo_color=Color("ff7321") if critical>=6 and phase<.4 else Color("383b40")

func impact_round(round_kind,source,p):
	if round_kind!="Koax" and field.Specials.absorb(field,p,source,140,owner<0):
		field.wucht.explosion(p+Vector3.UP*2,.6)
		return
	if round_kind=="HE":
		field.wucht.explosion(p)
		resolve_ground(p)
		return
	if round_kind=="Koax":
		field.Beschuss.pressure(field,p,owner<0,.16)
		field.damage_walls(p,12)
		field.sandbox.damage(p,12,1)
		for team in field.squads:
			if team.hp<=0 or field.is_vehicle_rider(team): continue
			for i in team.ids.size():
				if team.members[i].distance_to(p)<1.1:
					field.groups.hurt(team,i,15)
					return
		return
	var laser=round_kind=="ATX"
	field.wucht.explosion(p+Vector3.UP,.7)
	field.shock(p,5,.7)
	field.damage_walls(p,450 if laser else 50)
	field.sandbox.damage(p,650 if laser else 50,3 if laser else 1)
	for other in field.vehicles:
		if other!=self and other.hp>0 and other.hull.position.distance_to(p)<3.15:
			other.hit(source,200 if laser else 130,round_kind)
			break

func discharge(round_kind,p):
	var start=gun_node.global_position+Vector3.UP*.62
	var end=p+Vector3.UP*(1.55 if round_kind=="AT" else .85)
	var wall=field.wall_intercept(start,end)
	if wall!=null: end=wall
	if field.pilot.vehicle==self: end=field.pilot.trim(start,end)
	elif not field.vision.clear(start,start.lerp(end,.995)):
		if owner==1: field.tell("Schussbahn blockiert")
		return
	disclosed_until=field.battle.time+3
	var target=Vector3(end.x,p.y,end.z)
	var muzzle=gun_node.to_global(Vector3(0,.62,-5.84))
	if muzzle.distance_to(start)>start.distance_to(end): muzzle=start
	if round_kind!="Koax":
		# Fahrt und Entfernung kosten Genauigkeit.
		var loose=start.distance_to(end)*.011+absf(velocity)*.42
		if wall==null:
			end+=Vector3(field.rng.randf_range(-1,1),0,field.rng.randf_range(-1,1))*loose
			target=Vector3(end.x,p.y,end.z)
		duel_time=LOAD_SECONDS
		var direction=muzzle.direction_to(end)
		field.wucht.cannon(muzzle,direction,round_kind=="ATX")
		kick(direction)
	if round_kind=="ATX":
		atx-=1
		streak(muzzle,end,Color("65efff"))
		impact_round(round_kind,hull.position,target)
	elif round_kind=="Koax":
		coax_time=.6
		burst(gun_node.to_global(Vector3(.5,.63,-2.68)),end,target)
	else:
		inventory.cannon-=1
		field.fx.launch(field,muzzle,end,true,0,impact_round.bind(round_kind,hull.position,target))
		if round_kind=="AT": field.fx.rounds.back().duration*=.6

func burst(muzzle,end,p):
	if inventory.mg<3 or not field.vision.clear(muzzle,muzzle.lerp(end,.995)): return
	inventory.mg-=3
	disclosed_until=field.battle.time+3
	for i in 3:
		field.fx.launch(field,muzzle,end,false,.06*i,impact_round.bind("Koax",hull.position,p) if i==0 else Callable())

var track_delay=0.0
var tracking=null

func engage(dt):
	if kind!="panzer": return field.Specials.engage(field,self,dt)
	if repairing or boarding or unload!=null: return
	if fire_order!=null:
		if not ready_weapon(pending) or hull.position.distance_to(fire_order)>(field.TANK_MG_RANGE if pending=="Koax" else field.CANNON_RANGE):
			fire_order=null
		elif track_turret(fire_order,dt) and (coax_time<=0 if pending=="Koax" else chamber==pending and duel_time<=0):
			discharge(pending,fire_order)
			fire_order=null
		return
	# Slew continuously between scans. Never fire using a stored point.
	track_delay-=dt
	if track_delay>0:
		if tracking!=null: track_turret(tracking,dt)
		return
	track_delay=.16 if field.front.enabled else .085
	var armor_target=null
	var nearest=field.CANNON_RANGE+.001
	var start=gun_node.global_position+Vector3.UP*.62
	for other in field.vehicles:
		if other.owner*owner>=0 or other.hp<=0 or field.front.walled(hull.position,other.hull.position): continue
		var distance=hull.position.distance_to(other.hull.position)
		if distance>=nearest or not field.vision.sees_vehicle(other,owner<0): continue
		if not field.vision.clear(start,other.hull.position+Vector3.UP*1.55): continue
		nearest=distance
		armor_target=other.hull.position
	var infantry=null
	nearest=field.CANNON_RANGE+.001
	for team in field.squads:
		if team.hp<=0 or team.enemy==(owner<0) or field.is_vehicle_rider(team): continue
		for i in field.vision.visible_members(team,owner<0):
			if i>=team.ids.size(): continue
			var p=team.members[i]
			var distance=hull.position.distance_to(p)
			if distance>=nearest or field.front.walled(hull.position,p) or not field.vision.clear(start,p+Vector3.UP*.85): continue
			nearest=distance
			infantry=p
	var target=armor_target if armor_target!=null else infantry
	if target==null and owner<0 and field.docked():
		var side=field.ship.nearest(hull.position)
		if side.distance_to(hull.position)<field.CANNON_RANGE*.9: target=side
	tracking=target
	# Ohne Ziel steckt immer schon etwas im Rohr.
	if target==null and chamber.is_empty() and owner==1 and field.front.enabled: load_round("HE" if ready_weapon("HE") else "ATX")
	if target==null: return
	var aligned=track_turret(target,dt)
	var shell="HE" if armor_target==null else "AT"
	var choosing=owner==1 and field.armor==self and field.mode=="Kanone" and weapon!="Koax"
	if not choosing: load_round(shell)
	if not choosing and aligned and chamber==shell and duel_time<=0 and ready_weapon(shell) and hull.position.distance_to(target)>=4:
		discharge(shell,target)
	if infantry==null or nearest>field.TANK_MG_RANGE or mg_hold_fire or reload_time>0: return
	var end=infantry+Vector3.UP*.85
	var direction=hull.position.direction_to(infantry)
	if staffed(1) and -hull.basis.z.dot(direction)>.91:
		burst(hull.to_global(Vector3(-.92,1.35,-3.82)),end,infantry)
	if -gun_node.global_basis.z.dot(direction)>.99:
		if staffed(2): burst(gun_node.to_global(Vector3(.5,.63,-2.68)),end,infantry)
		if staffed(4): burst(gun_node.to_global(Vector3(-.84,1.61,-1.46)),end,infantry)
	reload_time=1.5

func pace():
	# Gegner laden je nach Schwierigkeit langsamer oder schneller.
	return field.front.FOE_AIM[field.front.hard] if owner<0 and field.front.enabled else 1.0
