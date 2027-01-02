extends RefCounted

const REVEAL_SECONDS=3.0
const BUSH_RADIUS=2.6
var field
var time: float:
	get: return field.battle.time
var contacts=[{},{}]
var observers=[[],[]]:
	set(value):
		observers=value
		observer_cells=[{},{}]
		vehicle_sight.clear()
		ground_sight.clear()
var next_scan=0.0
var rays={}
var vehicle_sight={}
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
		var w=field.weather.sight
		if disclosed: return 40.0*maxf(w,.7)
		if not concealed:
			if prone: return (22.0 if scout else 14.0)*w
			if crouched: return (29.0 if scout else 20.0)*w
			return (36.0 if scout else 25.0)*w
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
	var box=AABB(Vector3(-2,0,-3),Vector3(4,1.85,6))
	var midpoint=(a+b)*.5
	var radius=a.distance_to(midpoint)+4.2
	for vehicle in field.vehicles:
		if vehicle.hull.position.distance_squared_to(midpoint)>radius*radius: continue
		var start=vehicle.hull.to_local(a)
		var end=vehicle.hull.to_local(b)
		if box.has_point(start) or box.has_point(end): continue
		if box.intersects_segment(start,end)!=null: return false
	return unobstructed(a,b)

const HALF_VIEW=PI/3

func horizon(observer):
	return field.weather.sight*65.0 if observer.scout or observer.get("optics",false) or (observer.get("watch",false) and observer.silent) else 45.0*field.weather.sight

func peripheral(observer):
	return 30.0 if observer.get("optics",false) else detection_range(false,false,observer.scout,false)

func detected(position,side,crouched,concealed,disclosed,prone=false):
	var candidates=observers[int(side)]
	if field.front.enabled and not observer_cells[int(side)].is_empty():
		candidates=observer_cells[int(side)].get(cell(position),[])
	for observer in candidates:
		var offset: Vector3=position-observer.pos
		if offset.length_squared()>65*65: continue
		var reach=detection_range(crouched,concealed,observer.scout,disclosed,prone)
		if observer.get("optics",false) and not concealed and not prone and not crouched: reach=maxf(reach,30)
		if observer.get("watch",false) and offset.length_squared()<(1296 if field.front.enabled else 2025) and observer.forward.dot(offset.normalized())>.55:
			reach=maxf(reach,(36 if observer.silent else 25) if field.front.enabled else (45 if observer.silent else 32))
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
	if not field.front.enabled: return detected(p,side,false,false,vehicle.disclosed_until>time)
	var key=vehicle.hull.get_instance_id()*2+int(side)
	var record=vehicle_sight.get(key)
	# Ein Blick hält eine Fünftelsekunde, solange sich nichts Wichtiges ändert.
	if record!=null and record.pos.distance_squared_to(p)<.6 and record.until==vehicle.disclosed_until and record.rev==field.roads.revision and absf(time-record.time)<.2 and record.clouds==field.fx.clouds.size():
		return record.result
	var result=vehicle_visible(vehicle,side,p)
	vehicle_sight[key]={"time":time,"until":vehicle.disclosed_until,"rev":field.roads.revision,"pos":p,"result":result,"clouds":field.fx.clouds.size()}
	return result

func vehicle_visible(vehicle,side,p):
	var exposed=vehicle.disclosed_until>time
	return detected(p+Vector3.UP*1.35,side,false,false,exposed) or detected(p,side,false,false,exposed)

var pending_sight=[]
var sight_cursor=0
var scan_revision=-1

func scan():
	if not field.front.enabled or scan_revision!=field.roads.path_revision:
		update()
		return
	if time>=next_scan and sight_cursor>=pending_sight.size():
		update(true)
	var deadline=Time.get_ticks_usec()+950
	while sight_cursor<pending_sight.size():
		var id=pending_sight[sight_cursor]
		sight_cursor+=1
		var person=field.groups.people.get(id)
		if person!=null and person.hp>0: update_person(id,person.pos)
		if Time.get_ticks_usec()>=deadline: break

var observer_cells=[{},{}]

func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/32),floori(p.z/32))

func update(incremental=false):
	scan_revision=field.roads.path_revision
	next_scan=time+.15
	pending_sight.clear()
	sight_cursor=0
	if not incremental: vehicle_sight.clear()
	for side in 2:
		if not incremental: contacts[side].clear()
		observers[side].clear()
		observer_cells[side].clear()
	for squad in field.squads:
		if squad.hp<=0: continue
		var side=int(squad.enemy)
		for i in squad.ids.size():
			var person=field.groups.people[squad.ids[i]]
			if field.vehicles.any(func(v): return v.deck.inside(person.id)): continue
			var spot=field.member_plan(squad,i)
			var yaw=spot.get("face",squad.yaw) if squad.members[i].distance_to(spot.goal)<.3 else squad.yaw
			observers[side].append({"id":person.id,"pos":squad.members[i],"scout":person.role in ["Aufklärer","Scharfschütze"],"watch":in_bush(squad.members[i]),"silent":person.hold_fire,"forward":Vector3.FORWARD.rotated(Vector3.UP,yaw),"height":.5 if person.prone else (1.0 if person.crouched else 1.45)})
	for vehicle in field.vehicles:
		if vehicle.owner!=0 and vehicle.hp>0:
			observers[int(vehicle.owner<0)].append({"tank_id":vehicle.hull.get_instance_id(),"pos":vehicle.hull.position,"scout":false,"forward":-vehicle.hull.basis.z,"optics":field.front.enabled and vehicle.staffed(3),"height":2.65 if field.front.enabled else 1.35})

	if field.front.enabled:
		for side in 2:
			var cells=observer_cells[side]
			for eye in observers[side]:
				var radius=Vector3.ONE*horizon(eye)
				var lo=cell(eye.pos-radius)
				var hi=cell(eye.pos+radius)
				for x in range(lo.x,hi.x+1):
					for z in range(lo.y,hi.y+1):
						var key=Vector2i(x,z)
						if not cells.has(key): cells[key]=[]
						cells[key].append(eye)
	for squad in field.squads:
		if squad.hp<=0: continue
		for i in squad.ids.size():
			if incremental: pending_sight.append(squad.ids[i])
			else: update_person(squad.ids[i],squad.members[i])

func update_person(id,position):
	var person=field.groups.people[id]
	var side=not person.enemy
	contacts[int(side)].erase(id)
	var disclosed=person.get("revealed_until",0.0)>time
	if field.vehicles.any(func(v): return v.deck.inside(id)): return
	var mounted=field.vehicles.any(func(vehicle): return vehicle.deck.riders.has(id))
	if detected(position,side,person.crouched and not mounted,not mounted and in_bush(position),disclosed,person.prone and not mounted):
		contacts[int(side)][id]=true

func reveal(id,position):
	var person=field.groups.people[id]
	person.revealed_until=time+REVEAL_SECONDS
	if not contacts[int(not person.enemy)].has(id):
		update_person(id,position)

func sees(id,enemy):
	return contacts[int(enemy)].has(id)

func visible_members(squad,enemy):
	var result=[]
	for i in squad.ids.size():
		if sees(squad.ids[i],enemy): result.append(i)
	return result

var ground_sight={}

func watched(position):
	# Für Gefallene und Fundstücke reicht ein Blick alle halbe Sekunde, versetzt verteilt.
	var record=ground_sight.get(position)
	if record!=null and time<record[0]: return record[1]
	if ground_sight.size()>600: ground_sight.clear()
	var seen=sees_ground(position,false)
	ground_sight[position]=[time+.45+ground_sight.size()%7*.04,seen]
	return seen

func sees_ground(position,enemy):
	return detected(position,enemy,false,in_bush(position),false)
