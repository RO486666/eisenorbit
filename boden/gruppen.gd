extends RefCounted

var f
var people={}
var next_id=0
var next_group=10
var chosen=[]
var drag=false
var start=Vector2.ZERO
var finish=Vector2.ZERO
var saved={}

func register(team):
	team.ids=[]
	next_group+=1
	for i in team.n:
		next_id+=1
		team.ids.append(next_id)
		people[next_id]={"body":preload("res://boden/koerper.gd").new(),"id":next_id,"role":team.title,"hp":100.0,"group":next_group,"home":next_group,"pos":team.members[i],"goal":team.members[i],"inventory":f.stockroom.loadout(team),"crouched":false,"prone":false,"hold_fire":false,"enemy":team.enemy}
		if f.front.enabled: f.life.enlist(people[next_id])
	if f.front.enabled and not team.enemy: f.life.pair(team.ids)

func ids():
	var result=[]
	for team in f.squads:
		if team.enemy: continue
		result.append_array(team.ids)
	return result

func teams():
	var groups={}
	for id in ids():
		var g=people[id].group
		if not groups.has(g): groups[g]=[]
		groups[g].append(id)
	return groups

func find_unit(id):
	for team in f.squads:
		if team.ids.has(id): return team
	return {}

func choose(items):
	chosen=items.duplicate()
	if chosen.is_empty(): return
	var first=find_unit(chosen[0])
	if first.is_empty(): return
	var carrier=f.riding_vehicle(first)
	if carrier!=null: f.armor=carrier
	if first.has("origin"): f.solo=first
	f.selected=f.unit_key(first)
	f.mode=""
	f.clear_draft()

func group(split=false):
	if chosen.is_empty() or f.paused: return
	next_group+=1
	for id in chosen:
		if split: next_group+=1
		people[id].group=next_group
	f.tell("Aufgeteilt" if split else "Gruppe gebildet")

func rectangle(rect,shift):
	var selection=chosen.duplicate() if shift else []
	for s in f.squads:
		if s.enemy: continue
		for i in s.ids.size():
			var p=s.members[i]+Vector3.UP*.85
			if f.cam.is_position_behind(p): continue
			if rect.has_point(f.cam.unproject_position(p)) and not selection.has(s.ids[i]):
				selection.append(s.ids[i])
	choose(selection)

func click(team,index,shift,dbl):
	var id=team.ids[index]
	if dbl:
		choose(teams()[people[id].group])
	elif shift:
		var result=chosen.duplicate()
		if result.has(id): result.erase(id)
		else: result.append(id)
		choose(result)
	else: choose([id])

func bullet(s,index,power):
	var person=people[s.ids[index]]
	var roll=f.rng.randf()
	var zone="Kopf" if roll<.055 else ("Bauch" if roll<.53 else ("Arm" if roll<.76 else "Bein"))
	var loss=person.body.strike(zone,power)
	hurt(s,index,loss)

func hurt(s,index,amount):
	if s.ids.is_empty(): return
	var person=people[s.ids[index]]
	if f.vehicles.any(func(v): return v.deck.inside(person.id)): return
	if s.enemy: f.front.defense.alarm(f,s.members[index])
	s.last_fire=f.battle.time
	if not s.enemy and f.front.enabled: amount*=f.front.volk.trait_(1)
	var loss=minf(person.hp,amount)
	person.hp-=loss
	person.hit_at=f.battle.time
	s.hp=maxf(0,s.hp-loss)
	if person.hp>0: return
	var carrier=f.riding_vehicle(s)
	var drop_position=s.members[index]
	if carrier!=null: drop_position=carrier.deck.ground_position(carrier.deck.riders[person.id])
	if f.sandbox.enabled: f.rescue.casualty(f,person,drop_position,amount)
	else: f.stockroom.drop(person,drop_position)
	for vehicle in f.vehicles: vehicle.deck.forget(person.id)
	remove_member(s,index,false)

func remove_member(s,index,adjust_health=true):
	var id=s.ids[index]
	if adjust_health: s.hp=maxf(0,s.hp-people[id].hp)
	chosen.erase(id)
	s.follow.erase(id)
	s.ids.remove_at(index)
	for j in range(index,s.ids.size()):
		s.members[j]=s.members[j+1]
		s.routes[j]=s.routes[j+1]
		if s.posts.has(j+1): s.posts[j]=s.posts[j+1]
		else: s.posts.erase(j)
	s.posts.erase(s.ids.size())
	if s.ids.is_empty(): s.hp=0

func blast(s,amount):
	if f.is_vehicle_rider(s) and f.riding_vehicle(s).deck.inside(s.ids[0]): return
	while amount>0 and s.ids.size()>0:
		var last=s.ids.size()-1
		var loss=minf(amount,people[s.ids[last]].hp)
		hurt(s,last,loss)
		amount-=loss

func plan(p):
	var idx=f.snap(p)
	var goals=[]
	var n=chosen.size()
	if n==0: return goals
	if idx<0:
		if f.front.enabled: return f.spread_points(p,chosen,false)
		var cols=ceili(sqrt(n*1.6))
		for i in n:
			var width=mini(cols,n-(i/cols)*cols)
			var pos=p+Vector3((i%cols-(width-1)*.5)*1.3,0,(i/cols)*1.3)
			if f.roads.grid.is_point_solid(f.roads.cell(pos)): pos=f.roads.world(f.roads.free_cell(pos))
			goals.append({"goal":pos,"idx":-1,"anchor":.5})
		return goals
	var c=f.lines[idx].curve
	var length=c.get_baked_length()
	var wanted=c.get_closest_offset(p)
	var reserved=[]
	for team in f.squads:
		if team.enemy: continue
		for i in team.ids.size():
			if chosen.has(team.ids[i]): continue
			var other=f.member_plan(team,i)
			if other.idx==idx: reserved.append(other.goal)
	var count=floori(length/.96)
	var points=[]
	for i in count:
		var anchor=(i+.5)/count
		var pos=f.post(idx,anchor)
		if reserved.any(func(at): return at.distance_to(pos)<.91): continue
		points.append({"goal":pos,"idx":idx,"anchor":anchor})
	points.sort_custom(func(a,b): return absf(a.anchor*length-wanted)<absf(b.anchor*length-wanted))
	if points.size()<n: return []
	points.resize(n)
	points.sort_custom(func(a,b): return a.anchor<b.anchor)
	return points

func whole(s):
	return chosen.size()==s.ids.size() and s.ids.all(func(id): return chosen.has(id))

func move(p):
	var goals=plan(p)
	if goals.is_empty():
		f.tell("Kein Platz für die Auswahl")
		return
	var keep=chosen.duplicate()
	for id in keep:
		var s=find_unit(id)
		if s.is_empty() or f.busy(s):
			f.tell("Auswahl im Einsatz")
			return
	for i in keep.size():
		var s=find_unit(keep[i])
		if s.ids.size()>1:
			f.detach(s,s.ids.find(keep[i]))
			s=f.solo
		s.follow.clear()
		s.posts.clear()
		s.goal=goals[i].goal
		s.line=goals[i].idx
		s.anchor=goals[i].anchor
		s.cover=-1
	choose(keep)
