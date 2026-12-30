extends RefCounted

var fallen=[]
var jobs={}
var patient=null

func casualty(f,person,p,amount):
	var wounded=not person.enemy and amount<115 and not person.body.fatal
	var node=f.body(f.role_meshes.get(person.role,f.troop_mesh))
	f.add_child(node)
	node.rotation=Vector3(-PI*.5,person.id*1.72,0)
	node.position=p+Vector3.UP*.29
	if person.enemy: node.material_override=f.color_mat(Color("813d34"))
	var record={"node":node,"point":p,"person":person,"wounded":wounded,"remaining":100.0,"medic":-1}
	fallen.append(record)
	if not wounded:
		if amount>=150: scatter(f,record)
		f.stockroom.drop(person,p)
		return
	var mark=f.ring(.72,f.RED)
	mark.position=p+Vector3.UP*.10
	mark.material_override.no_depth_test=true
	record.mark=mark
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
		if not body.wounded or body.medic>=0 or f.cam.is_position_behind(body.point): continue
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
		var slots=preload("res://stellungssuche.gd").plan(f,p)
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

func tick(f,dt):
	for id in jobs.keys():
		var job=jobs[id]
		var body=job.body
		var s=f.groups.find_unit(id)
		var medic=f.groups.people[id]
		var goal=body.point if job.phase==0 else job.dest
		if s.is_empty() or s.goal.distance_to(goal)>.1 or f.is_vehicle_rider(s) or medic.inventory.bandages<1 or not body.wounded:
			body.medic=-1
			jobs.erase(id)
			continue
		var pos=medic.pos
		if job.phase==0:
			if pos.distance_to(body.point)<1.55:
				job.phase=1
				s.goal=job.dest
			continue
		if job.phase==1:
			body.point=body.point.move_toward(pos,maxf(0,body.point.distance_to(pos)-.69))
			body.node.position=body.point+Vector3.UP*.29
			body.mark.position=body.point+Vector3.UP*.1
			if pos.distance_to(job.dest)<.55: job.phase=2
			continue
		if s.stress>.1 or medic.hp<job.start_hp:
			job.start_hp=medic.hp
			job.time=2.5
			continue
		job.time-=dt
		if job.time>0: continue
		medic.inventory.bandages-=1
		var unit=body.person
		f.spawn(unit.role,body.point,1,false,unit.role=="MG")
		var revived=f.squads.back()
		revived.origin=0
		f.groups.people.erase(revived.ids[0])
		revived.ids[0]=unit.id
		unit.pos=body.point
		unit.goal=body.point
		unit.hp=55
		unit.body.recover()
		unit.prone=true
		unit.crouched=false
		unit.erase("auto_pose")
		unit.erase("level")
		revived.hp=55
		revived.members[0]=body.point
		body.mark.queue_free()
		body.node.queue_free()
		fallen.erase(body)
		jobs.erase(id)
		f.tell("Verwundeter stabilisiert · 55 LP")
	for body in fallen:
		if not body.wounded:
			body.node.visible=not body.person.enemy or f.vision.sees_ground(body.point,false)
			continue
		if body.medic>=0: continue
		body.remaining-=dt
		if body.remaining<=0:
			body.wounded=false
			body.mark.queue_free()
			f.stockroom.drop(body.person,body.point)
