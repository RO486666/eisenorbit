extends RefCounted

var personnel={}
var aboard=[]
var entrants=[]
var boarding=false
var mechanic={}
var hatch:Button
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
var timer_label=Label.new()
var status=Label.new()
var projectile
var holes=[]
var field
var bar=HBoxContainer.new()

func setup(scene):
	field=scene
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
	hatch=field.action(bar,"Aussteigen",hatch_click)
	field.action(bar,"T  Artillerie",field.command.bind("Artillerie"))
	field.action(bar,"B  Reparatur",repair)
	field.action(bar,"H  Testtreffer",field.command.bind("Testtreffer"))

func can_drive():
	return hp>0 and owner==1 and not track and not engine and not repairing

func spotted(p):
	if field.vision.sees_ground(p,false): return true
	for team in field.enemies:
		for i in field.vision.visible_members(team,false):
			if team.members[i].distance_to(p)<2.0: return true
	return false

func order(p):
	if field.mode=="Testtreffer":
		hit(p,85)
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

func exit_tank(single=false):
	if owner!=1 or hp<=0 or not personnel.is_empty(): return
	if aboard.is_empty():
		var initial={"n":3,"title":"Besatzung","members":[field.tank.position,field.tank.position,field.tank.position],"enemy":false}
		field.groups.register(initial)
		aboard=initial.ids
	field.deck.waiting.clear()
	field.deck.dismount(field.deck.riders.keys())
	one_out=single
	owner=0
	field.tank_goal=field.tank.position
	var spot=field.tank.position+field.tank.basis.x*3.4
	var count=1 if single else (3 if aboard.is_empty() else aboard.size())
	field.spawn("Mechaniker" if single else "Besatzung",spot,count,false,false)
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
	field.formation(personnel,0)
	field.select(4)

func approach(team):
	team.follow.clear()
	team.posts.clear()
	team.line=-1
	team.cover=-1
	var side=1 if (team.pos-field.tank.position).dot(field.tank.basis.x)>=0 else -1
	team.goal=field.tank.position+field.tank.basis.x*3.4*side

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
		if team.is_empty() or (field.busy(team) and not field.deck.rides(team) and not field.deck.is_boarding(team)): return field.tell("Einheit beschäftigt")
	if pioneers_repair_on_click():
		field.deck.dismount(g.chosen)
		for id in g.chosen:
			if g.people[id].role!=field.engineer.title: continue
			var team=g.find_unit(id)
			if not g.whole(team) and team.ids.size()>1:
				field.detach(team,team.ids.find(id))
				team=field.solo
			field.choose_team(team)
			return repair()
	if owner==1: return field.deck.order()
	field.deck.dismount(g.chosen)
	entrants=g.chosen.slice(0,3-aboard.size())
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
			team.goal+=field.tank.basis.z*(entrants.find(id)-1)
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
		field.formation(team,0)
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
	field.select(2)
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
	if mechanic.hp<=0 or field.deck.rides(mechanic) or field.deck.is_boarding(mechanic): return field.tell("Zum Reparieren zuerst absitzen")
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
	field.tank_goal=field.tank.position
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

func hit(source,power):
	if hp<=0: return
	var tank=field.tank
	var dir=(source-tank.position).normalized()
	var facing=-tank.basis.z.dot(dir)
	var armor=105 if facing>.6 else (35 if facing<-.6 else 65)
	var center=tank.position+Vector3.UP*1.6
	streak(source+Vector3.UP,center,field.RED)
	if power<armor:
		streak(center,center+dir*4+Vector3.UP*3+Vector3.RIGHT,field.GOLD)
		field.tell("Abpraller   /   Front hält")
		return
	var damage=42 if armor==35 else 27
	hp=maxi(0,hp-damage)
	var evacuated=not field.deck.riders.is_empty()
	field.deck.dismount(field.deck.riders.keys())
	field.deck.waiting.clear()
	var part=""
	if hp==0:
		owner=0
		repairing=false
		field.tank_goal=tank.position
		var burnt=StandardMaterial3D.new()
		burnt.albedo_color=Color("302927")
		for mesh in [tank.get_child(0),field.turret.get_child(0)]: mesh.material_override=burnt
		field.turret.rotation.z=.38
		field.turret.position.y-=.53
		part="Wrack"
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
		if owner==1: exit_tank()
		else: owner=0
		part+="   /   Besatzung ausgestiegen"
	if not can_drive(): field.tank_goal=tank.position
	field.tell("Treffer   •   "+part+("   /   Mitfahrer abgesprungen" if evacuated else ""))

func crater(p):
	var rim=field.ring(1.65,Color("58402c"))
	rim.position=p+Vector3.UP*.08
	rim.scale=Vector3(1,2.4,1)
	holes.append(rim)
	if holes.size()>16: holes.pop_front().queue_free()

func sheltered(p):
	for hole in holes:
		if hole.position.distance_to(p)<1.9: return true
	return false

func tick(dt):
	var tank=field.tank
	if hp>0 and owner==0:
		for s in field.squads:
			if s.hp>0 and s.enemy and s.pos.distance_to(tank.position)<3.6:
				owner=-1 if s.enemy else 1
				field.tell("Panzer übernommen" if owner==1 else "Panzer an Gegner verloren")
				break
	if owner<0 and field.enemies.is_empty(): owner=0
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
		reload_time=7
		for s in field.squads:
			if s.hp<=0 or s.pos.distance_to(tank.position)>20: continue
			var contacts=field.vision.visible_members(s,owner<0)
			if contacts.is_empty(): continue
			var target=s.members[contacts[0]]
			if owner==1 and s.enemy:
				if not s.mg: hit(target,85)
				if inventory.mg>=6 and owner==1:
					inventory.mg-=6
					streak(tank.position+Vector3.UP*2,target+Vector3.UP,field.CYAN)
					field.groups.hurt(s,contacts[0],18)
				break
			if owner==-1 and not gun and not s.enemy and inventory.cannon>0:
				inventory.cannon-=1
				streak(tank.position+Vector3.UP*2,target+Vector3.UP,field.RED)
				field.groups.hurt(s,contacts[0],120)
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
			field.impact()
			if aim.distance_to(tank.position)<5: hit(aim,130)

func display():
	hatch.text="Aussteigen" if owner==1 else "Einsteigen"
	hatch.disabled=hp<=0 or owner<0 or boarding or repairing
	var details=""
	if track: details+=" Kette"
	if engine: details+=" Motor"
	if gun: details+=" Kanone"
	if boarding: details+="  Einsteigen"
	if repairing: details+="  Reparatur %d%%" % int(repair_time*20)
	if not field.deck.waiting.is_empty(): details+="  Aufsitzen"
	if not field.deck.riders.is_empty(): details+="  Außen %d/4" % field.deck.riders.size()
	var name="Panzer" if owner==1 else ("Feind" if owner==-1 else "Verlassen")
	if hp==0: name="Wrack"
	status.text="%s %d%%   •   Artillerie ×%d%s" % [name,hp,inventory.artillery,details]
	if shell_time>=0:
		timer_label.visible=not field.cam.is_position_behind(aim)
		timer_label.text="Einschlag %.1f s" % shell_time
		timer_label.position=field.cam.unproject_position(aim)+Vector2(-70,-70)
		timer_label.modulate=field.RED

func blocks_fire(attacker, target):
	if hp<=0: return false
	var start=field.tank.to_local(attacker)
	var end=field.tank.to_local(target)
	var delta=end-start
	var hull=AABB(Vector3(-1.5,-.4,-2.35),Vector3(3.0,.8,4.7))
	if hull.has_point(start) or hull.has_point(end): return false
	return hull.intersects_segment(start,end)!=null
