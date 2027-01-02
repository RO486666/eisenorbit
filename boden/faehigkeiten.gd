extends RefCounted

const ORDERS=["Kamerad heilen","MG-Nest","Schützenmine","Panzermine"]
const ROLES={"Kamerad heilen":"Sanitäter","MG-Nest":"MG","Schützenmine":"Pioniere","Panzermine":"Pioniere"}
var field
var treatments={}
var mines=[]
var bushes=[]
var bush_meshes={}

func has_role(role):
	return field.selected!=2 and field.groups.chosen.any(func(id): return field.groups.people[id].role==role)

func begin(order):
	if not has_role(ROLES[order]): return field.tell("Benötigt: "+ROLES[order])
	pinned=null
	angle=0
	wheel=0
	field.command(order)

func self_heal():
	if field.paused or field.selected==2: return
	var started=false
	for id in field.groups.chosen:
		if dress(id,id,6.0,35): started=true
	if started: field.tell("Verband wird angelegt")
	else: field.tell("Kein verletzter, verfügbarer Soldat mit Verband")

func dress(healer, patient, duration, amount):
	var actor=field.groups.people[healer]
	var unit=field.groups.people[patient]
	var team=field.groups.find_unit(healer)
	if treatments.has(healer) or actor.inventory.bandages<=0 or unit.hp>=100 or unit.hp<=0 or team.is_empty() or field.busy(team) or team.stress>.1: return false
	for job in treatments.values():
		if job.patient==patient: return false
	treatments[healer]={"started":field.battle.time,"patient":patient,"time":duration,"amount":amount,"origin":actor.pos,"patient_origin":unit.pos,"healer_hp":actor.hp,"patient_hp":unit.hp}
	return true

func target(position, pixel):
	if field.mode=="Kamerad heilen":
		var hit=field.soldier_at(pixel)
		if hit.is_empty(): return field.tell("Verletzten Kameraden anklicken")
		var patient=hit[0].ids[hit[1]]
		var medic=find_actor("Sanitäter","bandages",field.groups.people[patient].pos,3.8)
		if medic<0 or not dress(medic,patient,2.4,65): return field.tell("Heilung braucht einen Sanitäter mit Verband in der Nähe")
		field.mode=""
		return field.tell("Sanitäter versorgt den Kameraden")
	var nest=field.mode=="MG-Nest"
	if nest and field.sandbox.enabled:
		if pinned==null:
			if find_actor("MG","sandbags",position,10)<0: return field.tell("MG mit Sandsäcken näher heranbringen")
			pinned=position
			return field.tell("Maus oder Mausrad zum Drehen · Linksklick baut · Rechtsklick bricht ab")
		orient(position)
		position=pinned
	var mine_role="MG" if nest else "Pioniere"
	var item="sandbags" if nest else "mines"
	var id=find_actor(mine_role,item,position,10.0 if nest else 3.8)
	if id<0: return field.tell("Einheit mit Material näher heranbringen")
	var actor=field.groups.people[id]
	if nest:
		if not make_nest(actor,position): return
	else:
		if field.snap(position)>=0 or field.stockroom.store_at(position,pixel)!=null or mines.any(func(mine): return mine.position.distance_to(position)<1.4):
			return field.tell("Platz für Mine belegt")
		add_mine(position,false,field.mode=="Panzermine")
	actor.inventory[item]-=1
	field.mode=""

func find_actor(role,item,position,reach):
	if field.selected==2: return -1
	var closest=-1
	for id in field.groups.chosen:
		var actor=field.groups.people[id]
		var team=field.groups.find_unit(id)
		var distance=position.distance_to(actor.pos)
		if actor.role==role and actor.inventory[item]>0 and distance<reach and not field.busy(team):
			closest=id
			reach=distance
	return closest

var pinned=null
var angle=0.0
var wheel=0.0
var ghost

func arc(center,yaw):
	var path=PackedVector3Array()
	for i in 17:
		path.append(center+Vector3(0,0,-2).rotated(Vector3.UP,yaw+(8-i)*.27))
	return path

func valid(center,yaw):
	if not field.sandbox.valid_site(center): return false
	for point in arc(center,yaw):
		if field.snap(point)>=0 or point.length()>field.PLAY_RADIUS: return false
	for obj in field.sandbox.props:
		if obj.solid and obj.position.distance_to(center)<obj.radius+2.25: return false
	for vehicle in field.vehicles:
		if vehicle.hull.position.distance_to(center)<5: return false
	return true

func orient(p):
	if p==null or pinned==null: return
	var vector=p-pinned
	if vector.length()>.32: angle=atan2(-vector.x,-vector.z)+wheel

func show_nest(p):
	if field.mode!="MG-Nest" or not field.sandbox.enabled or field.paused:
		if is_instance_valid(ghost): ghost.hide()
		return
	if not is_instance_valid(ghost):
		ghost=field.body(field.kit.mg_nest())
		field.add_child(ghost)
		ghost.material_override=field.color_mat(Color(.1,.8,1,.58))
		ghost.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		field.kit.begin()
		for sign_side in [-1,1]:
			field.kit.box(Vector3(.29*sign_side,.12,-4),Vector3(.1,.08,.91),Color.WHITE,Vector3(0,.72*sign_side,0))
		var arrow=field.body(field.kit.finish())
		arrow.material_override=ghost.material_override
		ghost.add_child(arrow)
	orient(p)
	var center=pinned if pinned!=null else p
	ghost.visible=center!=null
	if center==null: return
	ghost.position=center
	ghost.rotation.y=angle
	var ok=valid(center,angle) and find_actor("MG","sandbags",center,10)>=0
	ghost.material_override.albedo_color=Color(.1,.8,1,.6) if ok else Color(1,.17,.12,.6)

func build_nest(center,yaw):
	field.build(arc(center,yaw),false)
	var line=field.lines.back()
	line.nest=true
	line.height=.84
	line.front=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	line.seat=center+line.front*.78
	for piece in line.pieces: piece.get_child(0).hide()
	var model=field.body(field.kit.mg_nest())
	line.pieces[8].add_child(model)
	model.global_transform=Transform3D(Basis(Vector3.UP,yaw),center)
	line.model=model

func make_nest(actor, toward):
	var front=(toward-actor.pos).normalized()
	var center=pinned if pinned!=null else actor.pos
	var yaw=angle if pinned!=null else atan2(-front.x,-front.z)
	if not valid(center,yaw):
		field.tell("Platz für MG-Nest belegt")
		return false
	build_nest(center,yaw)
	if field.sandbox.enabled:
		field.groups.choose([actor.id])
		field.move_selected(field.lines.back().seat)
	pinned=null
	field.tell("MG-Nest fertig")
	return true

func add_mine(position, enemy, tank_mine):
	var marker=field.ring(.32,field.RED if enemy else field.GOLD)
	marker.position=position+Vector3.UP*.07
	mines.append({"position":position,"enemy":enemy,"tank_mine":tank_mine,"marker":marker,"arming":.65})
	marker.visible=field.reveal_map or not enemy

func scout_near(position, enemy, reach):
	for squad in field.squads:
		if squad.enemy!=enemy or squad.hp<=0: continue
		for i in squad.ids.size():
			if field.groups.people[squad.ids[i]].role=="Aufklärer" and squad.members[i].distance_to(position)<=reach: return true
	return false

var medical_clock=0.0
func tick(dt):
	medical_clock-=dt
	if field.sandbox.enabled and medical_clock<=0:
		medical_clock=.5
		for team in field.squads:
			if team.hp<=0 or team.stress>.1 or field.battle.time-team.get("last_fire",-10)<5: continue
			for id in team.ids:
				var p=field.groups.people[id]
				if p.hp<100 and p.pos.distance_to(p.goal)<.25 and not field.rescue.jobs.has(id):
					dress(id,id,4,35)
	for id in treatments.keys():
		var job=treatments[id]
		var healer=field.groups.people[id]
		var patient=field.groups.people[job.patient]
		var team=field.groups.find_unit(id)
		var receiver=field.groups.find_unit(job.patient)
		if team.get("last_fire",-10)>job.started or receiver.get("last_fire",-10)>job.started or team.is_empty() or receiver.is_empty() or healer.inventory.bandages<=0 or healer.hp<job.healer_hp or patient.hp<job.patient_hp or team.stress>.1 or receiver.stress>.1 or healer.pos.distance_to(job.origin)>.4 or patient.pos.distance_to(job.patient_origin)>.4:
			treatments.erase(id)
			field.tell("Behandlung unterbrochen")
			continue
		job.time-=dt
		if job.time>0: continue
		var amount=minf(100-patient.hp,job.amount)
		if amount>0:
			healer.inventory.bandages-=1
			patient.hp+=amount
			patient.body.recover()
			receiver.hp+=amount
			field.tell("Soldat versorgt")
		treatments.erase(id)
	for mine in mines.duplicate():
		mine.marker.visible=field.reveal_map or not mine.enemy or scout_near(mine.position,false,12)
		mine.arming-=dt
		if mine.arming>0: continue
		if mine.tank_mine:
			for vehicle in field.vehicles:
				if vehicle.hp<=0: continue
				var owner=vehicle.owner
				if (owner==1 and mine.enemy or owner==-1 and not mine.enemy) and vehicle.hull.position.distance_to(mine.position)<2.2:
					vehicle.track=true
					if owner==1: vehicle.report_hit(mine.position,"Panzermine","Kette gerissen")
					vehicle.set_goal(vehicle.hull.position)
					explode(mine)
					break
		else:
			for squad in field.squads:
				if squad.enemy==mine.enemy or squad.hp<=0: continue
				for i in squad.ids.size():
					if squad.members[i].distance_to(mine.position)>.95: continue
					field.groups.hurt(squad,i,75)
					squad.stress=1.5
					explode(mine)
					break
				if not mines.has(mine): break

func explode(mine):
	mine.marker.queue_free()
	mines.erase(mine)
	field.tell("Kettentreffer durch Mine" if mine.tank_mine else "Schützenmine ausgelöst")
	var marker=field.ring(.85,field.GOLD)
	marker.position=mine.position+Vector3.UP*.1
	field.tracers.append([marker,.48])

func plant_bush(position):
	if field.front.enabled: return grow(position)
	var kit=field.kit
	kit.begin()
	var color=Color("415638")
	if field.terrain_plan and field.terrain_plan.climate==1: color=Color("6d6440")
	if field.terrain_plan and field.terrain_plan.climate==2: color=Color("566761")
	for i in 7:
		var angle=i*TAU/7.0
		var radius=1.03 if i%2 else 1.31
		kit.tube(Vector3(cos(angle)*radius,.54,sin(angle)*radius),.95,1.08,color.lightened(i*.023),Vector3.ZERO,.43,7)
	kit.tube(Vector3.UP*.56,1.12,1.12,color.lightened(.11),Vector3.ZERO,.56,7)
	var node=field.body(kit.finish())
	field.add_child(node)
	node.position=position
	bushes.append(position)
	bush_meshes[position]=node

var shrubs=[]
func grow(position):
	# Vier Buschformen werden geteilt, jede Stelle dreht ihre anders.
	if shrubs.is_empty():
		for i in 4: shrubs.append(preload("res://boden/pflanzen.gd").new().on(field.planet).bush(i,null if field.planet.barren() else field.planet.now.busch[i] if field.planet.now.has("busch") else [["56703a","4a6a3e","667a3c","506b45"],["8c7a45","7d6c3e","96824a","74693f"],["566761","5d6f66","4f625e","64756c"]][field.terrain_plan.climate][i]))
	var node=field.body(shrubs[bushes.size()%4])
	field.add_child(node)
	node.position=position
	node.rotation.y=bushes.size()*1.9
	bushes.append(position)
	bush_meshes[position]=node

func destroy_bushes(point,radius):
	for center in bushes.duplicate():
		if center.distance_to(point)>radius: continue
		bushes.erase(center)
		bush_meshes[center].queue_free()
		bush_meshes.erase(center)
