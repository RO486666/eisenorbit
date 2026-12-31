extends RefCounted

var hull: Node3D
var gun_node: Node3D
var deck=preload("res://aufsitzen.gd").new()
var drive_route={}
var tracks=preload("res://laufwerk.gd").new()
var goal=Vector3.ZERO
var fire_order=null
var duel_time=0.0
var deployed_enemy=false
var personnel={}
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
var reload_time=6.0
var shell_time=-1.0
var aim=Vector3.ZERO
var warning
var timer_label: Label
var status: Label
var projectile
var holes=[]
var field
var bar: HBoxContainer

func bind_vehicle(scene,body_node,turret_node,side):
	field=scene
	hull=body_node
	gun_node=turret_node
	owner=side
	goal=hull.position
	deck.field=scene
	deck.vehicle_ref=weakref(self)

var final_yaw=null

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
	return hp>0 and owner!=0 and not track and not engine and not repairing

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
		personnel.members[i]=spot if single else spot+field.slot(i,3,false)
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
	if owner==1: return deck.order(field.sandbox.enabled)
	deck.dismount(g.chosen)
	var capacity=4 if field.sandbox.enabled else 3
	entrants=g.chosen.slice(0,capacity-aboard.size())
	overflow=g.chosen.slice(entrants.size(),entrants.size()+4) if field.sandbox.enabled else []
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
		deck.board(overflow)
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
	if owner==0: faults.append("Keine Besatzung")
	if not faults.is_empty(): return "Halt  ·  "+" + ".join(faults)
	if not deck.waiting.is_empty(): return "Wartet auf Mitfahrer"
	if field.shot_vehicle==self and field.fire_time>=0: return "Feuerauftrag läuft"
	if stalled>.65: return "Weg blockiert · neues Ziel wählen"
	return ""

func hit(source,power,weapon="Panzerkanone"):
	if hp<=0: return
	var friendly=owner==1
	var tank=hull
	var dir=(source-tank.position).normalized()
	var facing=-tank.basis.z.dot(dir)
	var armor=105 if facing>.6 else (35 if facing<-.6 else 65)
	var center=tank.position+Vector3.UP*1.6
	streak(source+Vector3.UP,center,field.RED)
	if power<armor:
		streak(center,center+dir*4+Vector3.UP*3+Vector3.RIGHT,field.GOLD)
		if friendly: report_hit(source,weapon,"Abpraller")
		return
	var damage=42 if armor==35 else 27
	hp=maxi(0,hp-damage)
	var evacuated=not deck.riders.is_empty()
	deck.dismount(deck.riders.keys())
	deck.waiting.clear()
	var part=""
	if hp==0:
		owner=0
		repairing=false
		set_goal(hull.position)
		var burnt=StandardMaterial3D.new()
		burnt.albedo_color=Color("302927")
		for mesh in [tank.get_child(0),gun_node.get_child(0)]: mesh.material_override=burnt
		gun_node.rotation.z=.38
		gun_node.position.y-=.53
		part="Wrack"
	elif armor==105:
		part="Frontpanzerung"
	elif armor==35:
		engine=true
		part="Motor"
	elif tank.basis.x.dot(dir)>0:
		gun=true
		part="Kanone"
	else:
		track=true
		part="Kette"
	if hp>0 and hp<=50 and owner!=0:
		exit_tank(false,true)
		part+="   /   Besatzung ausgestiegen"
	if not can_drive(): set_goal(hull.position)
	if friendly: report_hit(source,weapon,part+"  ·  "+str(hp)+" %")

func crater(p):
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
			if team.is_empty() or owner!=0 or hp<=0:
				boarding=false
				break
			if team.members[team.ids.find(id)].distance_to(tank.position)>4.4: ready=false
		if boarding and ready and not entrants.is_empty(): enter_tank()
	if repairing:
		var team=mechanic
		if team.hp<=0 or owner<0 or not field.squads.has(team) or repair_source.kits<=0 or (repair_person>=0 and not team.ids.has(repair_person)): repairing=false
		elif team.pos.distance_to(tank.position)<4 and team.stress<.1:
			repair_time+=dt
			if repair_time>=5:
				repair_source.kits-=1
				hp=100
				track=false
				gun=false
				engine=false
				repairing=false
				if one_out and team==personnel:
					entrants=team.ids.duplicate()
					boarding=true
					field.tell("Reparatur fertig   /   Steigt ein")
				else: field.tell("Panzer repariert")
	reload_time-=dt
	if reload_time<=0 and hp>0:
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
	if repairing: details+="  Reparatur %d%%" % int(repair_time*20)
	if not deck.waiting.is_empty(): details+="  Aufsitzen"
	if not deck.riders.is_empty(): details+="  Innen %d/4 · Außen %d/4" % [deck.count_inside(),deck.riders.size()-deck.count_inside()]
	var name="Panzer" if owner==1 else ("Feind" if owner==-1 else "Verlassen")
	if hp==0: name="Wrack"
	field.primary_armor.status.text="%s %d%%   •   Artillerie ×%d%s" % [name,hp,field.primary_armor.inventory.artillery,details]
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
	if not can_drive() or not deck.waiting.is_empty() or field.shot_vehicle==self and field.fire_time>=0: return
	if hull.position.distance_to(goal)<=.1:
		align_front(dt)
		return
	var waypoint=field.drive_grid.next_waypoint(self) if field.sandbox.enabled else goal
	var delta=waypoint-hull.position
	if delta.length()<=.05:
		if not drive_route.get("blocked",false) and final_yaw!=null: align_front(dt)
		stalled+=dt
		return
	hull.rotation.y=rotate_toward(hull.rotation.y,atan2(-delta.x,-delta.z),dt*2.0)
	if -hull.basis.z.dot(delta.normalized())>.99999:
		var candidate=hull.position.move_toward(waypoint,dt*field.tank_travel_speed(self))
		if field.sandbox.enabled and not field.drive_grid.can_move(self,candidate):
			stalled+=dt
			drive_route.blocked=true
			drive_route.retry=Time.get_ticks_msec()+150
			return
		stalled=0
		hull.position=candidate
		if field.sandbox.enabled: field.abilities.destroy_bushes(candidate,1.45)

func align_front(dt):
	if final_yaw==null: return
	hull.rotation.y=rotate_toward(hull.rotation.y,final_yaw,dt*2)
	if absf(angle_difference(hull.rotation.y,final_yaw))<.001: final_yaw=null

func attack_order(point):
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
	return absf(angle_difference(gun_node.rotation.y,desired))<.1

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
			if distance<3.6: field.groups.hurt(squad,i,160 if distance<=1.2 else 115*(1-distance/3.6))

func duel(dt):
	duel_time=maxf(0,duel_time-dt)
	if owner==0 or hp<=0: return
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
