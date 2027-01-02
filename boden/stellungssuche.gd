extends RefCounted

# Halbe Breite, Höhe und halbe Tiefe in lokalen Modellkoordinaten.
const SIZE={
	"floodlight":Vector3(.5,.4,.5),
	"blast":Vector3(1.9,1.35,.34),
	"bunker":Vector3(2.6,1.9,2.1),
	"dome_house":Vector3(3.1,2.6,3.1),
	"mast":Vector3(.7,2.2,.7),
	"lamp":Vector3(.16,2.4,.16),
	"car":Vector3(1.1,1.15,2.3),
	"crystal":Vector3(1.0,1.9,1.0),
	"hedge":Vector3(1.9,1.0,.45),
	"log":Vector3(2.1,.62,.42),
	"pipes":Vector3(3.0,1.25,.62),
	"silo":Vector3(1.9,5.5,1.9),
	"turbine":Vector3(.55,3.0,.55),
	"luftwerk":Vector3(1.5,2.2,1.5),"orbital":Vector3(2.1,2.4,2.1),"spore":Vector3(1.9,3.0,1.9),"ranke":Vector3(.55,2.0,.55),"beulen":Vector3(1.0,.9,1.0),
	"crate":Vector3(.68,.94,.59),"barrel":Vector3(.48,1.18,.48),
	"rock":Vector3(1.2,1.2,1.12),"container":Vector3(1.82,1.9,1),
	"fuel":Vector3(1.2,1.86,.82),"generator":Vector3(.84,1.22,.7),"werk":Vector3(3.2,4.2,2.3),"wrack":Vector3(2.8,2.0,1.3),
	"sandbags":Vector3(1.06,.78,.35),"beam":Vector3(1.42,.76,.36),
	"pallet":Vector3(.6,.65,.66),"rubble":Vector3(.93,.58,.93),
	"tires":Vector3(.65,.97,.6),"tree":Vector3(.23,2.7,.23),
	"barrier":Vector3(.48,.83,.48),"depot":Vector3(.68,.94,.59)
}

const ELBOW=1.15
static func nearby(f,p):
	var best=INF
	var found=null
	for obj in f.sandbox.props:
		if not obj.solid or not SIZE.has(obj.kind): continue
		var d=obj.node.to_local(p).abs()-SIZE[obj.kind]
		var distance=maxf(d.x,d.z)
		if distance<best and distance<.84:
			best=distance
			found=obj
	return found

static func available(f,q,reserved):
	if q.length()>f.PLAY_RADIUS or f.roads.grid.is_point_solid(f.roads.cell(q)): return false
	for other in reserved:
		if q.distance_squared_to(other)<(1.1 if f.front.enabled else .81): return false
	for vehicle in f.vehicles:
		var local=vehicle.hull.to_local(q).abs()
		if local.x<2.34 and local.z<3.36: return false
	if f.front.enabled: f.update_obstacles()
	var nearby_props=f.prop_cells.get(Vector2i(floori(q.x/f.WALL_CELL),floori(q.z/f.WALL_CELL)),{}).values() if f.front.enabled else f.sandbox.props
	for obj in nearby_props:
		if not obj.solid or not SIZE.has(obj.kind): continue
		var d=obj.node.to_local(q).abs()-SIZE[obj.kind]
		if maxf(d.x,d.z)<.32: return false
	return true

static func plan(f,p):
	if not f.sandbox.enabled or f.groups.chosen.is_empty(): return []
	var idx=f.snap(p)
	var primary=nearby(f,p)
	var bush=f.vision.in_bush(p)
	if primary==null and idx<0 and not bush: return []
	var reserved=[]
	var threat=null
	var nearest=INF
	for team in f.squads:
		for i in team.ids.size():
			var id=team.ids[i]
			if team.enemy:
				var distance=p.distance_to(team.members[i])
				if distance<nearest and f.vision.sees(id,false):
					threat=team.members[i]
					nearest=distance
			elif not f.groups.chosen.has(id): reserved.append(f.member_plan(team,i).goal)
	var away=(p-threat).normalized() if threat!=null else Vector3.BACK
	var options=[]
	for obj in f.sandbox.props:
		if not obj.solid or not SIZE.has(obj.kind) or obj.position.distance_to(p)>(9.0 if f.front.enabled else 7.0): continue
		var size=SIZE[obj.kind]
		var normal=away
		if obj==primary and p.distance_to(obj.position)>.45: normal=(p-obj.position).normalized()
		var local=normal.rotated(Vector3.UP,-obj.heading)
		var side=absf(local.x)>absf(local.z)
		var axis=Vector3.RIGHT if side else Vector3.BACK
		var tangent=Vector3.BACK if side else Vector3.RIGHT
		var width=size.z if side else size.x
		var depth=size.x if side else size.z
		var count=clampi(roundi(width*2/.9),1,4)
		# An der Front eine gute Armlänge Platz, sonst stecken die Leute ineinander.
		var gap=ELBOW if f.front.enabled else .96
		if f.front.enabled: count=clampi(1+floori(width*2/gap),1,6)
		if obj.kind=="crate": count=2
		# Hinter hohen Dingen taugen nur die Ecken, von dort tritt man zum Schießen heraus.
		var tall=f.front.enabled and size.y>=1.3 and width>.6
		if tall: count=maxi(2,count)
		for j in count:
			var along=(j-(count-1)*.5)*gap
			if tall and j in [0,count-1]: along=signf(along)*(width-.12)
			var offset=axis*signf(local.dot(axis))*(depth+.55)+tangent*along
			var q=obj.node.to_global(offset)
			var penalty=0.0 if obj==primary else 2.0
			if tall and not j in [0,count-1]: penalty+=2.5
			if f.front.enabled and size.y<.7: penalty+=.8
			if threat!=null: penalty+=maxf(0,-away.dot((q-obj.position).normalized()))*3
			options.append({"goal":q,"idx":-1,"anchor":.5,"prop":obj.position,"score":q.distance_to(p)+penalty})
	var home=f.houses.at(p) if f.front.enabled else null
	for k in f.lines.size():
		var line=f.lines[k]
		if line.broken or line.curve.get_closest_point(p).distance_to(p)>(9.0 if f.front.enabled else 6.0): continue
		if line.get("nest",false):
			if f.groups.chosen.any(func(id): return f.groups.people[id].role=="MG"):
				options.append({"goal":line.seat,"idx":k,"anchor":.5,"gunner":true,"score":-1 if k==idx else 5})
			continue
		var length=line.curve.get_baked_length()
		var count=maxi(1,floori(length/(ELBOW if f.front.enabled else .96)))
		for j in count:
			var t=(j+.5)/count
			var q=f.post(k,t)
			var wall=line.curve.sample_baked(length*t)
			if not f.debris.standing(line,wall): continue
			if not line.deep:
				var side=(p-wall).dot(q-wall)
				if side<-.04 or (absf(side)<=.04 and away.dot(q-wall)<0): q=wall*2-q
			# Alle bleiben auf der Seite der Hauswand, auf die gezeigt wird.
			if f.front.enabled and line.get("house",false):
				if (f.houses.at(q)==null)!=(home==null): q=wall*2-q
				if (f.houses.at(q)==null)!=(home==null): continue
			var penalty=0 if k==idx and primary==null else 2
			if threat!=null and (q-wall).dot(away)<0: penalty+=3
			options.append({"goal":q,"idx":k,"anchor":t,"score":q.distance_to(p)+penalty})
	for center in f.abilities.bushes:
		if center.distance_to(p)>5: continue
		for x in [-.5,.5]:
			var q=center+Vector3.RIGHT*x
			options.append({"goal":q,"idx":-1,"anchor":.5,"bush":true,"score":q.distance_to(p)+(0 if bush else 3)})
	var tank=f.vehicle_behind(p)
	var edge=""
	if tank==null:
		for vehicle in f.vehicles:
			if vehicle.owner!=1 or vehicle.hp<=0: continue
			var local=vehicle.hull.to_local(p)
			if absf(local.x)>6 or absf(local.z)>5: continue
			tank=vehicle
			break
	if tank!=null:
		edge=f.cover_edge(tank,p)
		var local=tank.hull.to_local(p)
		if edge=="": edge="heck" if local.z>3 else ("links" if local.x<0 else "rechts")
		var slots=f.follow_slots(f.groups.chosen,tank,edge)
		for slot in slots.values():
			var q=f.follow_position(slot,tank,edge)
			options.append({"goal":q,"idx":-1,"anchor":.5,"tank":tank,"edge":edge,"slot":slot,"score":q.distance_to(p)+.35})
	options.sort_custom(func(a,b): return a.score<b.score)
	var result=[]
	for option in options:
		if not available(f,option.goal,reserved): continue
		reserved.append(option.goal)
		result.append(option)
		if result.size()==f.groups.chosen.size(): return result
	for row in 10:
		for x in [0,1,-1,2,-2,3,-3,4,-4]:
			# Wer keinen Platz mehr findet, liegt versetzt dahinter, nicht in Reih und Glied.
			var loose=Vector3(sin(row*5.1+x*2.3),0,cos(row*3.7+x*4.1))*.45 if f.front.enabled else Vector3.ZERO
			var q=p+away*(2.6+row*1.95)+away.cross(Vector3.UP)*x*(1.15 if loose==Vector3.ZERO else 1.9)+loose
			if not available(f,q,reserved): continue
			reserved.append(q)
			result.append({"goal":q,"idx":-1,"anchor":.5,"down":true})
			if result.size()==f.groups.chosen.size(): return result
	return []

static func facing(f,spot,p):
	var normal=spot.goal-spot.get("prop",p)
	if spot.idx>=0: normal=spot.goal-f.lines[spot.idx].curve.get_closest_point(spot.goal)
	if spot.has("tank"): return spot.tank.hull.rotation.y
	return atan2(normal.x,normal.z)

static func assign(f,p,plans):
	var ids=f.groups.chosen.duplicate()
	for id in ids:
		if f.busy(f.groups.find_unit(id)): return f.tell("Auswahl im Einsatz")
	if plans[0].get("gunner",false):
		ids.sort_custom(func(a,b): return f.groups.people[a].role=="MG" and f.groups.people[b].role!="MG")
	var done=[]
	for i in ids.size():
		var id=ids[i]
		var s=f.groups.find_unit(id)
		if not s.ids.all(func(other): return ids.has(other)):
			f.detach(s,s.ids.find(id))
			s=f.solo
		var spot=plans[i].duplicate()
		spot.face=f.buildings[spot.upper].heading if spot.has("upper") else spot.get("face",facing(f,spot,p))
		if not done.has(s):
			done.append(s)
			s.posts.clear()
			s.follow.clear()
			s.cover=-1
			s.line=spot.idx
			s.anchor=spot.anchor
			s.goal=f.buildings[spot.upper].ladder if spot.has("upper") else spot.goal
		if spot.has("tank"):
			s.follow_vehicle=spot.tank.hull
			s.follow_edge=spot.edge
			s.follow[id]=spot.slot
			spot.erase("tank")
		spot.auto_pose=spot.get("auto_pose",true)
		s.posts[s.ids.find(id)]=spot
	f.groups.choose(ids)
	var down=plans.filter(func(a): return a.get("down",false)).size()
	f.tell("%d in Stellung · %d liegend" % [ids.size()-down,down])
