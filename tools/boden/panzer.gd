extends RefCounted

var personnel={}
var crew_hp=300.0
var boarding=false
var mechanic={}
var hatch:Button
var kits=3
var one_out=false
var needs_kit=false
var hp=100
var track=false
var engine=false
var gun=false
var owner=1
var repairing=false
var repair_time=0.0
var reload_time=6.0
var shell_time=-1.0
var shells=6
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
	hatch=field.action(bar,"X  Aussteigen",toggle_crew)
	field.action(bar,"T  Artillerie",field.command.bind("Artillerie"))
	field.action(bar,"B  Reparatur",repair)
	field.action(bar,"H  Testtreffer",field.command.bind("Testtreffer"))

func can_drive():
	return hp>0 and owner==1 and not track and not engine and not repairing

func spotted(p):
	if owner==1 and field.tank.position.distance_to(p)<24: return true
	for s in field.squads:
		if not s.enemy and s.hp>0 and s.pos.distance_to(p)<26: return true
	return false

func order(p):
	if field.mode=="Testtreffer":
		hit(p,85)
		field.mode=""
		return
	if shell_time>=0 or field.fire_time>=0 or field.fuse>=0:
		return field.tell("Feuerauftrag läuft")
	if shells<=0: return field.tell("Artillerie leer   /   Schützen zum Lager")
	if not spotted(p): return field.tell("Kein Sichtkontakt   /   Trupp näher heranbringen")
	shells-=1
	aim=p
	shell_time=2.8
	warning.position=p+Vector3.UP*.13
	warning.show()
	timer_label.show()
	projectile.show()
	field.mode=""

func exit_tank(single=false):
	if owner!=1 or hp<=0 or not personnel.is_empty(): return
	one_out=single
	owner=0
	field.tank_goal=field.tank.position
	var spot=field.tank.position+field.tank.basis.x*3.4
	field.spawn("Mechaniker" if single else "Besatzung",spot,1 if single else 3,false,false)
	personnel=field.squads.back()
	personnel.hp=minf(100,crew_hp) if single else crew_hp
	for i in personnel.n:
		personnel.members[i]=spot if single else spot+field.slot(i,3,false)
	field.formation(personnel,0)
	field.select(4)

func approach(team):
	team.posts.clear()
	team.line=-1
	team.cover=-1
	var side=1 if (team.pos-field.tank.position).dot(field.tank.basis.x)>=0 else -1
	team.goal=field.tank.position+field.tank.basis.x*3.4*side

func toggle_crew():
	if field.paused: return
	if hp<=0: return field.tell("Wrack")
	if owner<0: return field.tell("Feindlicher Panzer")
	if repairing or field.fire_time>=0: return field.tell("Auftrag läuft")
	if owner==1:
		if hp<100 and kits>0:
			exit_tank(true)
			repair()
		else: exit_tank()
		return
	if personnel.is_empty() or personnel.hp<=0: return field.tell("Keine Besatzung verfügbar")
	field.select(4)
	approach(personnel)
	boarding=true

func enter_tank():
	if not one_out: crew_hp=personnel.hp
	one_out=false
	field.squads.erase(personnel)
	personnel.node.queue_free()
	personnel.label.queue_free()
	for mark in personnel.marks: mark.queue_free()
	personnel={}
	owner=1
	boarding=false
	field.select(2)
	field.tell("Besatzung an Bord")

func repair():
	if field.paused: return
	if repairing:
		repairing=false
		return
	if hp<=0: return field.tell("Wrack   /   Neu für einen neuen Panzer")
	if owner<0: return field.tell("Feindlicher Panzer")
	if hp==100: return field.tell("Panzer intakt")
	mechanic=field.active() if field.selected!=2 else field.engineer
	if mechanic.hp<=0: return field.tell("Keine Einheit verfügbar")
	needs_kit=mechanic!=field.engineer and mechanic.get("origin",-1)!=3
	if needs_kit and kits<=0: return field.tell("Keine Sets   /   Pioniere wählen")
	if mechanic==field.engineer and not field.job.is_empty(): return field.tell("Pioniere beschäftigt")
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
	field.tell("Treffer   •   "+part)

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
			if s.hp>0 and (s.enemy or personnel.is_empty()) and s.pos.distance_to(tank.position)<3.6:
				owner=-1 if s.enemy else 1
				field.tell("Panzer übernommen" if owner==1 else "Panzer an Gegner verloren")
				break
	if owner<0 and field.enemies.is_empty(): owner=0
	if boarding:
		if owner!=0 or hp<=0 or personnel.hp<=0: boarding=false
		elif personnel.pos.distance_to(tank.position)<3.7:
			var ready=true
			for i in personnel.ids.size():
				if personnel.members[i].distance_to(tank.position)>5.5: ready=false
			if ready: enter_tank()
	if repairing:
		var team=mechanic
		if team.hp<=0 or owner<0 or not field.squads.has(team): repairing=false
		elif team.pos.distance_to(tank.position)<4 and team.stress<.1:
			repair_time+=dt
			if repair_time>=5:
				if needs_kit: kits-=1
				hp=100
				track=false
				gun=false
				engine=false
				repairing=false
				if one_out and team==personnel:
					boarding=true
					field.tell("Reparatur fertig   /   Steigt ein")
				else: field.tell("Panzer repariert")
	reload_time-=dt
	if reload_time<=0 and hp>0:
		reload_time=7
		for s in field.squads:
			if s.hp<=0 or s.pos.distance_to(tank.position)>20: continue
			if owner==1 and s.enemy and not s.mg:
				hit(s.pos,85)
				break
			if owner==-1 and not gun and not s.enemy:
				streak(tank.position+Vector3.UP*2,s.pos+Vector3.UP,field.RED)
				field.groups.blast(s,120)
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
	hatch.text=("X  Reparieren" if hp<100 and kits>0 else "X  Aussteigen") if owner==1 else "X  Einsteigen"
	hatch.disabled=hp<=0 or owner<0 or boarding or repairing
	var details=""
	if track: details+=" Kette"
	if engine: details+=" Motor"
	if gun: details+=" Kanone"
	if boarding: details+="  Einsteigen"
	if repairing: details+="  Reparatur %d%%" % int(repair_time*20)
	var name="Panzer" if owner==1 else ("Feind" if owner==-1 else "Verlassen")
	if hp==0: name="Wrack"
	status.text="%s %d%%   •   Artillerie ×%d%s" % [name,hp,shells,details]
	if shell_time>=0:
		timer_label.visible=not field.cam.is_position_behind(aim)
		timer_label.text="Einschlag %.1f s" % shell_time
		timer_label.position=field.cam.unproject_position(aim)+Vector2(-70,-70)
		timer_label.modulate=field.RED
