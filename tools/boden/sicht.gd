extends RefCounted

const REVEAL_SECONDS=3.0
const BUSH_RADIUS=2.6
var field
var time: float:
	get: return field.battle.time
var contacts=[{},{}]
var observers=[[],[]]
var next_scan=0.0
var rays={}
var revision=-1

func unobstructed(a,b):
	if not field.front.enabled: return field.wall_intercept(a,b)==null
	if revision!=field.roads.revision or rays.size()>16000:
		rays.clear()
		revision=field.roads.revision
	var key=AABB(a,b-a)
	if not rays.has(key): rays[key]=field.wall_intercept(a,b)==null
	return rays[key]

func in_bush(point):
	for center in field.abilities.bushes:
		if point.distance_squared_to(center)<BUSH_RADIUS*BUSH_RADIUS: return true
	return false

func detection_range(crouched,concealed,scout,disclosed,prone=false):
	if field.front.enabled:
		if disclosed: return 85.0
		if not concealed:
			if prone: return 44.0 if scout else 28.0
			if crouched: return 64.0 if scout else 46.0
			return 80.0 if scout else 60.0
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
	return unobstructed(a,b)

const HALF_VIEW=PI/3

func horizon(observer):
	return 180.0 if observer.scout or observer.get("optics",false) or (observer.get("watch",false) and observer.silent) else 140.0

func peripheral(observer):
	return 70.0 if observer.get("optics",false) else detection_range(false,false,observer.scout,false)

func detected(position,side,crouched,concealed,disclosed,prone=false):
	for observer in observers[int(side)]:
		var offset=position-observer.pos
		if offset.length_squared()>180*180: continue
		var reach=detection_range(crouched,concealed,observer.scout,disclosed,prone)
		if observer.get("optics",false) and not concealed and not prone and not crouched: reach=maxf(reach,70)
		if observer.get("watch",false) and offset.length_squared()<(6400 if field.front.enabled else 2025) and observer.forward.dot(offset.normalized())>.55:
			reach=maxf(reach,(80 if observer.silent else 60) if field.front.enabled else (45 if observer.silent else 32))
		if field.front.enabled and offset.length_squared()>reach*reach and (disclosed or not concealed):
			var forward=observer.get("forward",Vector3.ZERO)
			if forward.dot(offset.normalized())>=cos(HALF_VIEW):
				var limit=horizon(observer)
				if not disclosed: limit*=.52 if prone else (.78 if crouched else 1.0)
				reach=maxf(reach,limit)
		if offset.length_squared()>reach*reach: continue
		var height=.43 if prone else (.88 if crouched else 1.18)
		if clear(observer.pos+Vector3.UP*observer.get("height",1.35),position+Vector3.UP*height): return true
	return false

func sees_vehicle(vehicle,side):
	var p=vehicle.hull.position
	var exposed=vehicle.disclosed_until>time
	if not field.front.enabled: return detected(p,side,false,false,exposed)
	return detected(p+Vector3.UP*1.35,side,false,false,exposed) or detected(p,side,false,false,exposed)

func scan():
	if field.front.enabled and time<next_scan and revision==field.roads.revision: return
	next_scan=time+.12
	update()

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
			observers[side].append({"id":person.id,"pos":squad.members[i],"scout":person.role=="Aufklärer","watch":in_bush(squad.members[i]),"silent":person.hold_fire,"forward":Vector3.FORWARD.rotated(Vector3.UP,yaw),"height":.5 if person.prone else (1.0 if person.crouched else 1.45)})
	for vehicle in field.vehicles:
		if vehicle.owner!=0 and vehicle.hp>0:
			observers[int(vehicle.owner<0)].append({"tank_id":vehicle.hull.get_instance_id(),"pos":vehicle.hull.position,"scout":false,"forward":-vehicle.hull.basis.z,"optics":field.front.enabled and vehicle.staffed(3),"height":2.65 if field.front.enabled else 1.35})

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
