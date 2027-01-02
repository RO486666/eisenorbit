extends RefCounted

var field
var emplacements=[]

func create(position, enemy=false):
	var base=Node3D.new()
	field.add_child(base)
	base.position=position
	var kit=field.kit
	kit.begin()
	kit.box(Vector3(0,.15,.25),Vector3(2.35,.27,2.7),Color("404751"))
	kit.tube(Vector3.UP*.38,.86,.48,Color("58636b"))
	for side in [-1,1]:
		kit.box(Vector3(side*.85,.35,.8),Vector3(.32,.43,1.9),Color("31363a"))
	base.add_child(field.body(kit.finish()))
	var pivot=Node3D.new()
	base.add_child(pivot)
	pivot.position.y=.6
	kit.begin()
	kit.box(Vector3(0,.17,-.41),Vector3(1.48,.67,.23),Color("737d87"))
	kit.box(Vector3(0,.17,.1),Vector3(.57,.55,.95),Color("3c4653"))
	kit.tube(Vector3(0,.52,-1.24),.135,2.22,Color("4b5864"),Vector3(1.29,0,0))
	pivot.add_child(field.body(kit.finish()))
	var marker=field.ring(1.35,field.GOLD)
	marker.position=position+Vector3.UP*.08
	var gun={"node":base,"pivot":pivot,"marker":marker,"position":position,"crew":[],"side":0,
		"enemy_start":enemy,"ammo":10,"reload":3.0,"impact":null,"time":0.0,"warning":null,"shots":0,"hp":100}
	emplacements.append(gun)
	return gun

func near(position):
	for gun in emplacements:
		if gun.hp>0 and gun.position.distance_to(position)<2.35 and gun.node.visible: return gun
	return {}

func order_at(position):
	var gun=near(position)
	if gun.is_empty(): return false
	if gun.side<0 and not gun.crew.is_empty():
		field.tell("Feindliche Geschützmannschaft")
		return true
	field.leave_vehicle_decks(field.groups.chosen)
	field.move_selected(gun.position+Vector3.BACK*2.15)
	gun.crew=field.groups.chosen.slice(0,2)
	gun.side=1
	field.tell("Mannschaft zum Geschütz")
	return true

func assign_enemy(gun,team):
	gun.crew=team.ids.duplicate()
	gun.side=-1

func active_crew(gun):
	var active=[]
	for id in gun.crew:
		var team=field.groups.find_unit(id)
		if team.is_empty() or field.is_vehicle_rider(team): continue
		var person=field.groups.people[id]
		var point=team.members[team.ids.find(id)]
		if point.distance_to(gun.position)<=3.9:
			active.append(id)

	return active

func show_contact(gun):
	gun.node.visible=field.reveal_map or not gun.enemy_start or gun.side==1 or field.vision.detected(gun.position,false,false,false,gun.get("disclosed",0.0)>field.battle.time)
	gun.marker.visible=gun.node.visible and gun.hp>0

func tick(dt):
	for gun in emplacements:
		show_contact(gun)
		if gun.impact!=null:
			gun.time-=dt
			if gun.time<=0: explode(gun)
		if gun.hp<=0: continue
		if gun.crew.is_empty():
			for team in field.squads:
				if not team.enemy or team.hp<=0 or team.pos.distance_to(gun.position)>2.35: continue
				assign_enemy(gun,team)
				break
		var crew=active_crew(gun)
		if crew.is_empty():
			if not gun.crew.any(func(id):
				var team=field.groups.find_unit(id)
				return not team.is_empty() and team.goal.distance_to(gun.position)<=4.4
			):
				gun.crew.clear()
				gun.side=0
			continue
		if not crew.any(func(id): return not field.groups.people[id].hold_fire): continue
		if gun.ammo<=0 or gun.impact!=null: continue
		gun.reload=maxf(0,gun.reload-dt)
		# Track at 8 Hz while reloading, recheck visibility before firing.
		if gun.reload<=0 or field.battle.time>=gun.get("track_next",0):
			gun.tracked=target(gun)
			gun.track_next=field.battle.time+.125
		var aim=gun.tracked
		var hand=field.pilot.gun!=null and is_same(field.pilot.gun,gun)
		if hand:
			aim=field.pilot.aim
			gun.reload=maxf(0,gun.reload-dt*.6)
		if aim==null: continue
		var offset=aim-gun.position
		var bearing=atan2(-offset.x,-offset.z)-gun.node.rotation.y
		gun.pivot.rotation.y=rotate_toward(gun.pivot.rotation.y,bearing,dt*2)
		if gun.reload>0 or absf(angle_difference(gun.pivot.rotation.y,bearing))>.08 or hand and (not field.pilot.fire or aim.distance_to(gun.position)<8): continue
		gun.ammo-=1
		gun.shots+=1
		gun.disclosed=field.battle.time+3
		gun.reload=9.0
		gun.impact=aim
		gun.time=2.0
		gun.warning=field.ring(4.0,field.RED)
		if field.front.enabled:
			var mouth=gun.pivot.to_global(Vector3(0,.9,-2.3))
			field.wucht.cannon(mouth,-gun.pivot.global_basis.z)
		gun.warning.position=aim+Vector3.UP*.1
		for id in crew: field.vision.reveal(id,field.groups.people[id].pos)
		if not field.front.enabled: field.primary_armor.streak(gun.pivot.to_global(Vector3(0,.9,-2.3)),gun.position+Vector3.UP*5,field.GOLD)
		field.tell("Feldgeschütz feuert")

func target(gun):
	var nearest=field.FIELD_GUN_RANGE+.001 if field.front.enabled else 50.0
	var point=null
	for team in field.squads:
		if team.hp<=0 or team.enemy==(gun.side<0): continue
		for i in field.vision.visible_members(team,gun.side<0):
			var position=team.members[i]
			var distance=gun.position.distance_to(position)
			if distance<10 or distance>=nearest or field.front.walled(gun.position,position): continue
			if not field.vision.clear(gun.position+Vector3.UP*1.35,position+Vector3.UP*1.18): continue
			nearest=distance
			point=position
	for vehicle in field.vehicles:
		if vehicle.owner==0 or vehicle.owner==gun.side or vehicle.hp<=0: continue
		var position=vehicle.hull.position
		var distance=gun.position.distance_to(position)
		if distance<10 or distance>=nearest or field.front.walled(gun.position,position): continue
		if not field.vision.clear(gun.position+Vector3.UP*1.35,position+Vector3.UP*1.18): continue
		if field.vision.sees_vehicle(vehicle,gun.side<0):
			nearest=distance
			point=position
	return point

func explode(gun):
	var point=gun.impact
	gun.impact=null
	gun.warning.queue_free()
	field.primary_armor.crater(point)
	if field.front.enabled:
		field.wucht.explosion(point,1.1)
		field.shock(point,10,1.5)
	field.damage_walls(point,95)
	field.abilities.destroy_bushes(point,4.0)
	field.sandbox.damage(point,115,3.8)
	if not field.front.enabled: field.primary_armor.streak(point+Vector3(.32,6,0),point,field.GOLD)
	for team in field.squads:
		var distance=team.pos.distance_to(point)
		if distance<4:
			field.groups.blast(team,180*(1.0-distance/4.0))
			team.stress=1.6
	for vehicle in field.vehicles:
		if vehicle.hull.position.distance_to(point)<3.8: vehicle.hit(gun.position,119,"Feldgeschütz")

func clear_enemy(preserve_loot=false):
	for gun in emplacements.duplicate():
		if not gun.enemy_start or gun.side==1 or (preserve_loot and gun.side==0): continue
		if is_instance_valid(gun.warning): gun.warning.queue_free()
		gun.marker.queue_free()
		gun.node.queue_free()
		emplacements.erase(gun)


func damage_at(position,amount):
	for emplacement in emplacements:
		if emplacement.hp<=0 or emplacement.position.distance_to(position)>3.4: continue
		if emplacement.side<0: field.front.defense.alarm(field,position)
		emplacement.hp=maxi(0,emplacement.hp-amount)
		if emplacement.hp==0:
			emplacement.side=0
			emplacement.crew.clear()
			emplacement.pivot.rotation.z=.31
			field.tell("Feldgeschütz ausgeschaltet")
