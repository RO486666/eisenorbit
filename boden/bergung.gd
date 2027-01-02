extends RefCounted

var fallen=[]
var jobs={}
var patient=null
var next_search=0.0

var turn=0

func casualty(f,person,p,amount):
	var skin=f.front.volk.look(person)
	var wounded=(not person.has("skin") or f.front.volk.kind=="vael") and (not person.enemy or f.front.enabled) and amount<115 and not person.body.fatal
	var node=f.body(skin if skin!=null else f.role_meshes.get(person.role,f.troop_mesh))
	f.add_child(node)
	node.rotation=Vector3(-PI*.5 if f.front.volk.kind!="schwarm" or not person.enemy else PI,person.id*1.72,0)
	node.position=p+Vector3.UP*.29
	# In einem Schwarmtier sitzt niemand, also fällt auch niemand heraus.
	var hollow=f.front.enabled and person.enemy and skin==null and f.front.volk.kind=="schwarm"
	if hollow:
		node.mesh=null
		wounded=false
	elif person.enemy and skin==null: node.material_override=f.color_mat(Color("813d34"))
	var record={"node":node,"point":p,"person":person,"wounded":wounded,"remaining":100.0,"medic":-1}
	if f.front.enabled and not (person.enemy and f.front.volk.kind=="schwarm"): fall(f,record)
	fallen.append(record)
	if wounded: f.life.wounded(person,p)
	else:
		f.life.dead(person,p)
		if hollow: return
		if amount>=150:
			if f.front.enabled: hurl(f,record)
			else: scatter(f,record)
		f.stockroom.drop(person,p)
		return
	var mark=f.ring(.72,f.RED)
	mark.position=p+Vector3.UP*.10
	mark.material_override.no_depth_test=true
	record.mark=mark
	if person.enemy:
		node.visible=f.reveal_map or f.vision.sees_ground(p,false)
		mark.visible=node.visible and not f.front.enabled
	if f.front.enabled:
		# Gefallene Gegner bekommen weder Kreis noch Kreuz, eigene Verwundete ein deutliches Zeichen.
		if person.enemy: return
		var sign_=Sprite3D.new()
		sign_.texture=f.cockpit.command_icon("wounded")
		sign_.pixel_size=.011
		sign_.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		sign_.no_depth_test=true
		mark.add_child(sign_)
		sign_.position.y=1.5
		return
	var label=Label3D.new()
	label.text="+"
	label.font_size=84
	label.pixel_size=.012
	label.modulate=Color("ff625c")
	label.outline_size=14
	label.no_depth_test=true
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	mark.add_child(label)
	label.position.y=1.1

func fall(f,record):
	# Der Mann bricht zusammen und bleibt liegen, wo er stand.
	var Figure=preload("res://boden/soldat.gd")
	var person=record.person
	var node=record.node
	record.lift=.02-f.trenches.depth(record.point)
	node.mesh=f.front.volk.figure(person.role,person.enemy)
	node.position=record.point+Vector3.UP*record.lift
	node.rotation=Vector3(0,person.get("turn",person.id*1.72),0)
	var skin=Figure.material()
	node.material_override=skin
	var low=person.prone or person.crouched
	var begin=.45 if low else .05
	skin.set_shader_parameter("fixed_row",Figure.row("sterben",begin))
	var drop=node.create_tween()
	drop.tween_method(func(t): skin.set_shader_parameter("fixed_row",Figure.row("sterben",t)),begin,1.0,1.0 if low else 1.7)

func hurl(f,record):
	# Ein Volltreffer schleudert den Mann als Ganzes fort, Erde und Splitter fliegen mit.
	var node=record.node
	var from=record.point
	var dir=Vector3.RIGHT.rotated(Vector3.UP,f.rng.randf()*TAU)
	var way=f.rng.randf_range(2.2,4.6)
	# Nicht durch Mauern und Häuser: dort bleibt er kurz davor liegen.
	while way>.5 and f.roads.grid.is_point_solid(f.roads.cell(from+dir*way)): way-=.7
	var land=from+dir*maxf(0,way)
	record.point=land
	var turn=atan2(-dir.x,-dir.z)
	var high=f.rng.randf_range(1.6,3.1)
	# Beißer bleiben auf dem Rücken liegen.
	var rest=node.rotation.x
	var lift=node.position.y
	var floor_=lift+f.trenches.depth(from)-f.trenches.depth(land)
	var tween=node.create_tween()
	tween.tween_method(func(t):
		node.position=from.lerp(land,t)+Vector3.UP*(lerpf(lift,floor_,t)+high*4*t*(1-t))
		node.rotation=Vector3(rest-TAU*t,turn,sin(t*PI)*.5),0.0,1.0,.62+high*.14)
	f.debris.throw(from+Vector3.UP*.3,dir,Color("5a4a3a"),4,.09,3.5)
	f.wucht.puff(from+Vector3.UP*.4,Vector3.UP*2,f.wucht.DUST,1.2,.5,2.2,1.0)

func scatter(f,record):
	record.node.queue_free()
	var root=Node3D.new()
	f.add_child(root)
	record.node=root
	root.position=record.point
	for i in 6:
		var mesh=BoxMesh.new()
		mesh.size=[Vector3(.38,.38,.38),Vector3(.58,.68,.39),Vector3(.19,.62,.22),Vector3(.19,.62,.22),Vector3(.24,.75,.28),Vector3(.24,.75,.28)][i]
		var piece=f.body(mesh)
		root.add_child(piece)
		piece.material_override=f.color_mat(Color("923f35") if record.person.enemy else (Color("4256ad") if i==1 else Color("aebac4")))
		var offset=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*f.rng.randf_range(.8,3.8)
		var duration=f.rng.randf_range(.5,1.15)
		var tween=piece.create_tween().set_parallel()
		tween.tween_method(func(t): piece.position=offset*t+Vector3.UP*(.2+.65*(1-t)+7*t*(1-t)),0.0,1.0,duration)
		tween.tween_property(piece,"rotation",Vector3(PI*1.5,i*2,TAU),duration)

func choose(f,pixel):
	var best=55.0
	patient=null
	for body in fallen:
		if body.person.enemy or not body.wounded or body.medic>=0 or f.cam.is_position_behind(body.point): continue
		var d=minf(pixel.distance_to(f.cam.unproject_position(body.point)),pixel.distance_to(f.cam.unproject_position(body.mark.get_child(0).global_position)))
		if d<best:
			patient=body
			best=d
	if patient==null: return f.tell("Rotes Kreuz über einem Verwundeten anklicken")
	f.mode="Bergungsziel"
	f.tell("Ziel in Deckung anklicken · dort wird versorgt")

func rescue(f,p):
	if patient==null or not patient.wounded or patient.medic>=0:
		f.mode=""
		return f.tell("Verwundeter nicht verfügbar")
	for id in f.groups.chosen:
		var medic=f.groups.people[id]
		var team=f.groups.find_unit(id)
		if medic.role!="Sanitäter" or medic.inventory.bandages<=0 or jobs.has(id) or f.busy(team): continue
		if team.ids.size()>1:
			f.detach(team,team.ids.find(id))
			team=f.solo
		f.groups.choose([id])
		var slots=preload("res://boden/stellungssuche.gd").plan(f,p)
		var dest=slots[0].goal if not slots.is_empty() else f.roads.world(f.roads.free_cell(p))
		team.posts.clear()
		team.follow.clear()
		team.line=-1
		team.cover=-1
		team.goal=patient.point
		patient.medic=id
		jobs[id]={"body":patient,"dest":dest,"phase":0,"time":2.5,"start_hp":medic.hp}
		patient=null
		f.mode=""
		return f.tell("Sanitäter unterwegs")
	f.tell("Freien Sanitäter mit Verband auswählen")

func safe(f,p,enemy=false):
	for team in f.squads:
		if team.enemy==enemy or team.hp<=0: continue
		for i in f.vision.visible_members(team,enemy):
			if i<team.ids.size() and team.members[i].distance_to(p)<18 and f.vision.clear(team.members[i]+Vector3.UP,p+Vector3.UP): return false
	for v in f.vehicles:
		if v.owner!=0 and (v.owner<0)!=enemy and v.hp>0 and f.vision.sees_vehicle(v,enemy) and v.hull.position.distance_to(p)<26 and f.vision.clear(v.hull.position+Vector3.UP*2,p+Vector3.UP): return false
	return true

func retreat(f,p,enemy=false):
	var back=p.direction_to(f.front.factory if enemy else f.headquarters.position)
	var best=INF
	var dest=f.roads.world(f.roads.free_cell(p+back*6))
	for line in f.lines:
		if line.broken: continue
		var point=line.curve.get_closest_point(p)
		var d=point.distance_to(p)
		if d<2 or d>12 or d>=best: continue
		var q=point+back*1.25
		if not f.Search.available(f,q,[]) or not safe(f,q,enemy): continue
		if f.wall_intercept(q+Vector3.UP*.65,q+Vector3.UP*.65-back*3)==null: continue
		dest=q
		best=d
	return dest

func dispatch(f):
	for body in fallen:
		if not body.wounded or body.medic>=0 or body==patient or body.remaining>96 or body.point.y>.5: continue
		var best=16.0
		var helper=-1
		for s in f.squads:
			if s.hp<=0 or s.enemy!=body.person.enemy or s.pos.distance_squared_to(body.point)>600 or s.stress>.1 or f.battle.time-s.get("last_fire",-10)<5 or f.busy(s): continue
			for id in s.ids:
				var person=f.groups.people[id]
				if jobs.has(id) or f.logistics.carrying(id) or person.inventory.bandages<1 or person.has("level") or person.get("sprint",false): continue
				if person.pos.distance_to(person.goal)>1 or person.pos.distance_to(body.point)>15: continue
				var score=person.pos.distance_to(body.point)-(3 if person.role=="Sanitäter" else 0)
				if score<best:
					best=score
					helper=id
		if helper<0 or not safe(f,body.point,body.person.enemy): continue
		var team=f.groups.find_unit(helper)
		body.medic=helper
		jobs[helper]={"body":body,"dest":retreat(f,body.point,body.person.enemy),"phase":0,"time":2.5,"start_hp":f.groups.people[helper].hp,"auto":true,"order":team.goal,"until":f.battle.time+26}

func tick(f,dt):
	if f.front.enabled and f.battle.time>=next_search:
		next_search=f.battle.time+1
		dispatch(f)
	for id in jobs.keys():
		var job=jobs[id]
		var body=job.body
		var s=f.groups.find_unit(id)
		var medic=f.groups.people[id]
		var goal=body.point if job.phase==0 else job.dest
		var automatic=job.get("auto",false)
		var cancel=s.is_empty() or not body.wounded or medic.inventory.get("bandages",0)<1
		if not cancel:
			if automatic:
				cancel=s.goal!=job.order or f.busy(s) or s.stress>.1 or f.battle.time>job.until or s.get("last_fire",-10)>f.battle.time-1
			else: cancel=s.goal.distance_to(goal)>.1 or f.is_vehicle_rider(s)
		if cancel:
			body.node.position=body.point+Vector3.UP*body.get("lift",.29)
			body.medic=-1
			jobs.erase(id)
			continue
		var pos=medic.pos
		if job.phase==0:
			if pos.distance_to(body.point)<1.55:
				job.phase=1
				if not automatic: s.goal=job.dest
			continue
		if job.phase==1:
			body.point=body.point.move_toward(pos,maxf(0,body.point.distance_to(pos)-.69))
			body.node.position=pos+Vector3.UP*1.46 if automatic else body.point+Vector3.UP*body.get("lift",.29)
			body.mark.position=body.point+Vector3.UP*.1
			if pos.distance_to(job.dest)<.55:
				job.phase=2
				body.node.position=body.point+Vector3.UP*body.get("lift",.29)
			continue
		if s.stress>.1 or medic.hp<job.start_hp:
			job.start_hp=medic.hp
			job.time=2.5
			continue
		job.time-=dt
		if job.time>0: continue
		medic.inventory.bandages-=1
		var unit=body.person
		f.spawn(unit.role,body.point,1,unit.enemy,unit.role in ["MG","Feind-MG"])
		var revived=f.squads.back()
		revived.origin=0
		revived.sandbox_guard=unit.enemy
		f.groups.people.erase(revived.ids[0])
		revived.ids[0]=unit.id
		unit.pos=body.point
		unit.goal=body.point
		unit.hp=55
		unit.body.recover()
		unit.prone=false
		unit.hold_fire=false
		unit.sprint=false
		unit.crouched=false
		unit.erase("auto_pose")
		unit.erase("level")
		revived.hp=55
		revived.members[0]=body.point
		body.mark.queue_free()
		body.node.queue_free()
		fallen.erase(body)
		jobs.erase(id)
		if not unit.enemy:
			f.life.saved+=1
			f.life.learn(medic,10)
			f.life.say("saved",body.point,"",false,true)
			f.tell("%s gerettet · 55 LP"%f.life.title(unit))
	turn=(turn+1)%6
	var slot=0
	for body in fallen:
		slot+=1
		# Sichtbarkeit reihum prüfen, das Auge merkt die Zehntelsekunde nicht.
		if f.front.enabled and slot%6!=turn:
			if not body.wounded: continue
		elif body.wounded and body.person.enemy:
			body.node.visible=f.reveal_map or f.vision.watched(body.point)
			body.mark.visible=body.node.visible and not f.front.enabled
		if not body.wounded:
			body.node.visible=f.reveal_map or not body.person.enemy or f.vision.watched(body.point)
			continue
		if body.medic>=0 and jobs.has(body.medic) and jobs[body.medic].phase>0: continue
		body.remaining-=dt
		if body.remaining<=0:
			if body.medic>=0: jobs.erase(body.medic)
			body.wounded=false
			body.mark.queue_free()
			f.life.dead(body.person,body.point)
			f.stockroom.drop(body.person,body.point)
