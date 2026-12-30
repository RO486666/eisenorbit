extends RefCounted

const REVEAL_SECONDS=3.0
const BUSH_RADIUS=2.6
var field
var time: float:
	get: return field.battle.time
var contacts=[{},{}]
var observers=[[],[]]

func in_bush(point):
	for center in field.abilities.bushes:
		if point.distance_squared_to(center)<BUSH_RADIUS*BUSH_RADIUS: return true
	return false

func detection_range(crouched,concealed,scout,disclosed,prone=false):
	if disclosed: return 45.0 if scout or field.sandbox.enabled else 30.0
	if prone:
		if concealed: return 8.0 if scout else 2.8
		return 24.0 if scout else 14.0
	if concealed:
		if crouched: return 12.0 if scout else 4.0
		return 18.0 if scout else 8.0
	if crouched: return 35.0 if scout else 20.0
	return 45.0 if scout else 30.0

func clear(a,b):
	if field.fx.obscured(a,b): return false
	for vehicle in field.vehicles:
		var box=AABB(Vector3(-2,0,-3),Vector3(4,1.85,6))
		var start=vehicle.hull.to_local(a)
		var end=vehicle.hull.to_local(b)
		if box.has_point(start) or box.has_point(end): continue
		if box.intersects_segment(start,end)!=null: return false
	return field.wall_intercept(a,b)==null

func detected(position,side,crouched,concealed,disclosed,prone=false):
	for observer in observers[int(side)]:
		var reach=detection_range(crouched,concealed,observer.scout,disclosed,prone)
		var offset=position-observer.pos
		if observer.get("watch",false) and offset.length_squared()<2025 and observer.forward.dot(offset.normalized())>.55:
			reach=45 if observer.silent else 32
		if offset.length_squared()>reach*reach: continue
		var height=.43 if prone else (.88 if crouched else 1.18)
		if clear(observer.pos+Vector3.UP*observer.get("height",1.35),position+Vector3.UP*height): return true
	return false

func update():
	for side in 2:
		contacts[side].clear()
		observers[side].clear()
	for squad in field.squads:
		if squad.hp<=0: continue
		var side=int(squad.enemy)
		for i in squad.ids.size():
			var person=field.groups.people[squad.ids[i]]
			if field.vehicles.any(func(v): return v.deck.inside(person.id)): continue
			var spot=field.member_plan(squad,i)
			var yaw=spot.get("face",squad.yaw) if squad.members[i].distance_to(spot.goal)<.3 else squad.yaw
			observers[side].append({"pos":squad.members[i],"scout":person.role=="Aufklärer","watch":in_bush(squad.members[i]),"silent":person.hold_fire,"forward":Vector3.FORWARD.rotated(Vector3.UP,yaw),"height":.5 if person.prone else (1.0 if person.crouched else 1.45)})
	for vehicle in field.vehicles:
		if vehicle.owner!=0 and vehicle.hp>0:
			observers[int(vehicle.owner<0)].append({"pos":vehicle.hull.position,"scout":false})

	for squad in field.squads:
		if squad.hp<=0: continue
		for i in squad.ids.size(): update_person(squad.ids[i],squad.members[i])

func update_person(id,position):
	var person=field.groups.people[id]
	var side=not person.enemy
	var disclosed=person.get("revealed_until",0.0)>time
	if field.vehicles.any(func(v): return v.deck.inside(id)): return
	var mounted=field.vehicles.any(func(vehicle): return vehicle.deck.riders.has(id))
	if detected(position,side,person.crouched and not mounted,not mounted and in_bush(position),disclosed,person.prone and not mounted):
		contacts[int(side)][id]=true

func reveal(id,position):
	field.groups.people[id].revealed_until=time+REVEAL_SECONDS
	update_person(id,position)

func sees(id,enemy):
	return contacts[int(enemy)].has(id)

func visible_members(squad,enemy):
	var result=[]
	for i in squad.ids.size():
		if sees(squad.ids[i],enemy): result.append(i)
	return result

func sees_ground(position,enemy):
	return detected(position,enemy,false,in_bush(position),false)
