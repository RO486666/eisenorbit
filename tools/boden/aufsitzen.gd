extends RefCounted

const SEATS=[Vector3(-1.12,1.8,1.93),Vector3(1.12,1.8,1.93),Vector3(-1.12,1.8,2.77),Vector3(1.12,1.8,2.77)]
var field
var vehicle_ref: WeakRef
var vehicle:
	get: return vehicle_ref.get_ref()
var waiting={}
var riders={}

func inside(id):
	return riders.get(id,-1)>=4

func count_inside():
	return riders.values().filter(func(slot): return slot>=4).size()

func order(interior=false):
	if field.paused: return
	if field.selected==2:
		if riders.is_empty():
			if waiting.is_empty(): return field.tell("Infanterie zum Aufsitzen auswählen")
			waiting.clear()
			return field.tell("Aufsitzen abgebrochen")
		var passengers=riders.keys()
		dismount(passengers)
		field.groups.choose(passengers)
		return
	var seated=field.groups.chosen.filter(func(id): return riders.has(id))
	if not seated.is_empty():
		dismount(seated)
		field.tell("%d abgesessen" % seated.size())
	else:
		var approaching=field.groups.chosen.filter(func(id): return waiting.has(id))
		if approaching.is_empty(): board(field.groups.chosen,interior)
		else:
			dismount(approaching)
			field.tell("Aufsitzen abgebrochen")

func board(selection,interior=false):
	if field.paused or vehicle.owner!=1 or vehicle.hp<=0 or vehicle.repairing or vehicle.boarding:
		return field.tell("Aufsitzen braucht einen besetzten eigenen Panzer")
	var remaining=[]
	for index in ([4,5,6,7,8,9,10,11] if vehicle.kind=="apc" else [4,5,6,7,0,1,2,3] if interior else [0,1,2,3]):
		if not riders.values().has(index) and not waiting.values().has(index): remaining.append(index)
	if remaining.is_empty(): return field.tell("Alle vier Plätze sind belegt")
	var requested=selection.duplicate()
	var queued=0
	for id in requested:
		if remaining.is_empty(): break
		if riders.has(id) or waiting.has(id): continue
		var team=field.groups.find_unit(id)
		if team.is_empty() or field.busy(team): continue
		if team.ids.size()>1:
			field.detach(team,team.ids.find(id))
			team=field.groups.find_unit(id)
		var index=remaining.pop_front()
		waiting[id]=index
		team.follow.clear()
		field.groups.people[id].sprint=false
		team.posts.clear()
		team.line=-1
		team.cover=-1
		team.goal=ground_position(index)
		queued+=1
	field.groups.choose(requested)
	if queued==0: return field.tell("Keine verfügbare Infanterie")
	vehicle.set_goal(vehicle.hull.position)
	field.tell("%d Soldaten sitzen auf" % queued)

func ground_position(index):
	var seat=SEATS[index%4]
	if index>=4: seat.z-=3.5
	if index>=8: seat.z+=1.7
	var x=signf(seat.x)*3.2
	var point=vehicle.hull.to_global(Vector3(x,0,seat.z))
	point.y=0
	if field.roads.grid.is_point_solid(field.roads.cell(point)):
		point=field.roads.world(field.roads.free_cell(point))
	return point

func passenger_position(id):
	if inside(id): return vehicle.hull.position+Vector3.UP
	return vehicle.hull.to_global(SEATS[riders[id]])

func sync_positions():
	for id in riders.keys():
		var team=field.groups.find_unit(id)
		if team.is_empty():
			riders.erase(id)
			vehicle.field.riding.erase(id)
			continue
		var point=passenger_position(id)
		team.pos=point
		team.goal=point
		team.members[0]=point
		field.groups.people[id].pos=point

func advance():
	if vehicle.owner!=1 or vehicle.hp<=0:
		waiting.clear()
		dismount(riders.keys())
		return
	for id in waiting.keys():
		var team=field.groups.find_unit(id)
		if team.is_empty():
			waiting.erase(id)
			continue
		var point=ground_position(waiting[id])
		team.goal=point
		if team.members[0].distance_to(point)>.4: continue
		riders[id]=waiting[id]
		vehicle.field.riding[id]=vehicle
		waiting.erase(id)
	sync_positions()

func dismount(selection):
	for id in selection:
		waiting.erase(id)
		if not riders.has(id): continue
		var point=ground_position(riders[id])
		riders.erase(id)
		vehicle.field.riding.erase(id)
		var team=field.groups.find_unit(id)
		if team.is_empty(): continue
		team.pos=point
		team.goal=point
		team.members[0]=point
		team.routes[0].clear()
		team.route.clear()
		team.yaw=vehicle.hull.rotation.y
		field.groups.people[id].pos=point

func forget(id):
	waiting.erase(id)
	riders.erase(id)
	vehicle.field.riding.erase(id)

func rides(team):
	return team.ids.size()==1 and riders.has(team.ids[0])

func is_boarding(team):
	return team.ids.size()==1 and waiting.has(team.ids[0])
