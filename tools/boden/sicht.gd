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
	if disclosed: return 45.0 if scout else 30.0
	if prone:
		if concealed: return 8.0 if scout else 2.8
		return 24.0 if scout else 14.0
	if concealed:
		if crouched: return 12.0 if scout else 4.0
		return 18.0 if scout else 8.0
	if crouched: return 35.0 if scout else 20.0
	return 45.0 if scout else 30.0

func detected(position,side,crouched,concealed,disclosed,prone=false):
	for observer in observers[int(side)]:
		var reach=detection_range(crouched,concealed,observer.scout,disclosed,prone)
		if observer.pos.distance_squared_to(position)<=reach*reach and not field.fx.obscured(observer.pos,position): return true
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
			observers[side].append({"pos":squad.members[i],"scout":person.role=="Aufklärer"})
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
