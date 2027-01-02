extends RefCounted

const HARD=["rock","container","barrier","depot","blast","bunker","dome_house","mast","crystal","pipes","silo","turbine","luftwerk","orbital","spore","werk","wrack"]
var field
var grid=AStarGrid2D.new()
var revision=-1

func _init():
	grid.region=Rect2i(-143,-143,287,287)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()

func widen(more):
	var half=143+int(more)
	grid.region=Rect2i(-half,-half,half*2+1,half*2+1)
	grid.update()

func cell(point):
	return Vector2i(roundi(point.x),roundi(point.z))

func world(index):
	return Vector3(index.x,0,index.y)

func mark(point,radius,temporary=null):
	var origin=cell(point)
	var size=ceili(radius)
	for x in range(-size,size+1):
		for z in range(-size,size+1):
			var index=origin+Vector2i(x,z)
			if not grid.is_in_boundsv(index) or world(index).distance_squared_to(point)>radius*radius: continue
			if grid.is_point_solid(index): continue
			grid.set_point_solid(index,true)
			if temporary!=null: temporary.append(index)

func sync():
	# An der Front sperrt nur Festes den Weg, zerbrochene Mauern ändern für Panzer nichts.
	var current=field.sandbox.hard_revision if field.front.enabled else field.roads.revision+field.sandbox.obstacle_revision
	if revision==current: return
	revision=current
	grid.fill_solid_region(grid.region,false)
	for object in field.sandbox.props:
		if object.solid and object.kind in HARD: mark(object.position,object.radius+2.85)
	if field.front.enabled:
		for pool in field.front.lakes.pools:
			for p in field.front.lakes.cells(pool,1.0,2.6):
				var id=cell(p)
				if grid.is_in_boundsv(id): grid.set_point_solid(id,true)
		for x in [-2.3,2.3]:
			for z in range(-33,18,3): mark(field.headquarters.to_global(Vector3(x,0,z)),7.2)
	else:
		for z in range(-5,6,2):
			mark(field.headquarters.to_global(Vector3(0,0,z)),5.25)

func closest_free(point):
	var origin=cell(point)
	if grid.is_in_boundsv(origin) and not grid.is_point_solid(origin): return origin
	var best=INF
	var found=origin
	for x in range(-9,10):
		for z in range(-9,10):
			var near=origin+Vector2i(x,z)
			if not grid.is_in_boundsv(near) or grid.is_point_solid(near): continue
			var distance=world(near).distance_squared_to(point)
			if distance<best:
				best=distance
				found=near
	return found

func clear_path(start,end):
	var steps=maxi(1,ceili(start.distance_to(end)*3))
	for i in range(1,steps+1):
		var index=cell(start.lerp(end,float(i)/steps))
		if not grid.is_in_boundsv(index) or grid.is_point_solid(index): return false
	return true

func next_waypoint(vehicle):
	sync()
	var goal=vehicle.goal
	var state=vehicle.drive_route
	var position=vehicle.hull.position
	var goal_cell=cell(goal)
	if state.get("blocked",false) and state.goal==goal_cell and state.get("retry",0)>Time.get_ticks_msec(): return position
	var replan=state.is_empty() or state.revision!=revision or state.goal!=goal_cell or state.blocked
	if replan:
		var temporary=[]
		for other in field.vehicles:
			if other!=vehicle: mark(other.hull.position,6.25,temporary)
		if not state.is_empty() and state.blocked:
			for team in field.squads:
				if team.hp<=0 or field.is_vehicle_rider(team): continue
				for point in team.members.slice(0,team.ids.size()): mark(point,2.65,temporary)
		var start=closest_free(position)
		var end=closest_free(goal)
		var path=[]
		if grid.is_in_boundsv(start) and grid.is_in_boundsv(end) and not grid.is_point_solid(start) and not grid.is_point_solid(end):
			# Zerstörbare Deckung kostet keine zusätzliche Fahrzeit.
			# Gerade Teilstrecken vermeiden unnötige Lenkbewegungen im Raster.
			var raw=grid.get_id_path(start,end)
			var anchor=position
			var i=0
			while i<raw.size():
				var last=raw.size()-1
				while last>i and not clear_path(anchor,world(raw[last])): last-=1
				path.append(raw[last])
				anchor=world(raw[last])
				i=last+1
		var exact=end==goal_cell
		for near in temporary: grid.set_point_solid(near,false)
		vehicle.drive_route={"revision":revision,"goal":goal_cell,"path":path,"index":0,"end":end,
			"exact":exact,"blocked":false}
		state=vehicle.drive_route
	while state.index<state.path.size():
		var point=world(state.path[state.index])
		if position.distance_to(point)>.65: return point
		state.index+=1
	if state.path.is_empty():
		state.blocked=true
		state.retry=Time.get_ticks_msec()+400
		return position
	return goal if state.exact else world(state.end)

var step=.016
func give_way(vehicle,team,i):
	# Eigene Leute treten zur Seite, bis der Panzer durch ist, und gehen dann auf ihren Platz zurück.
	var p=team.members[i]
	if p.y>.5: return
	var side=vehicle.hull.basis.x*(1 if vehicle.hull.to_local(p).x>0 else -1)
	for way in [side,-side]:
		var q=p+Vector3(way.x,0,way.z)*7*step
		if field.roads.grid.is_point_solid(field.roads.cell(q)): continue
		team.members[i]=q
		field.groups.people[team.ids[i]].pos=q
		team.routes[i].clear()
		return

func run_over(vehicle,team,i):
	# Vierzig Tonnen halten nicht an: Wer schnell genug ist, springt zur Seite, die anderen nicht.
	var man=field.groups.people[team.ids[i]]
	var p=team.members[i]
	var hull=vehicle.hull
	var now=field.battle.time
	if man.get("dodged",-9.0)<now-5 and not man.prone and field.rng.randf()<.6:
		man.dodged=now
		var side=hull.basis.x*(1 if hull.to_local(p).x>0 else -1)
		for way in [side,-side]:
			var q=p+Vector3(way.x,0,way.z)*2.9
			if field.roads.grid.is_point_solid(field.roads.cell(q)): continue
			team.members[i]=q
			man.pos=q
			team.routes[i].clear()
			team.stress=maxf(team.stress,1.2)
			field.wucht.puff(q,Vector3(0,.7,0),field.wucht.DUST,.5,.2,.7,2,4)
			return
	field.wucht.puff(p+Vector3.UP*.3,Vector3(0,1.1,0),field.wucht.DUST,.7,.2,.9,2,4)
	field.groups.hurt(team,i,200)

const NOSE=3.5
const FLANK=2.1
func ram(vehicle,candidate):
	# Mauern brechen, sobald Bug oder Heck sie berührt, nicht erst wenn der halbe Panzer darin steckt.
	var hull=vehicle.hull
	var way=candidate-hull.position
	if way.length_squared()<.0000001: return
	var ahead=Vector3(-hull.global_basis.z.x,0,-hull.global_basis.z.z).normalized()
	var side=Vector3(-ahead.z,0,ahead.x)
	var sense=signf(ahead.dot(way))
	var size=Vector3(NOSE+1.3,0,NOSE+1.3)
	for line in field.nearby_obstacles(field.wall_cells,candidate-size,candidate+size):
		if line.broken or line.deep: continue
		for i in line.pieces.size():
			if line.broken: break
			if line.has("state") and line.state[i]<=0: continue
			var piece=line.pieces[i]
			if piece.position.distance_squared_to(candidate)>30: continue
			for x in [-.9,0.0,.9]:
				var p=piece.to_global(Vector3(x,0,0))-candidate
				var front=p.dot(ahead)*sense
				if front<0 or front>NOSE or absf(p.dot(side))>FLANK: continue
				field.damage_walls(Vector3(piece.position.x,0,piece.position.z),line.hp,line)
				if line.get("house",false):
					# Die Wand bremst spürbar.
					vehicle.velocity*=.72
					field.wucht.shake(piece.position,.25)
				break
	# Wer unter dem Zwischenboden durchfährt, reißt die Stützen weg.
	var house=field.houses.at(candidate+ahead*sense*NOSE*.6)
	if house!=null and house.upper.visible:
		var q=house.floor.to_local(candidate+ahead*sense*NOSE*.6)
		if q.z<-.2:
			house.crushed=true
			field.Ruin.collapse(field)

func can_move(vehicle, candidate):
	var origin=vehicle.hull.position
	for other in field.vehicles:
		if other==vehicle: continue
		if candidate.distance_squared_to(other.hull.position)<31 and candidate.distance_squared_to(other.hull.position)<origin.distance_squared_to(other.hull.position):
			return false
	for z in ([] if field.front.enabled and candidate.distance_squared_to(field.headquarters.position)>1100 else range(-22,13,2) if field.front.enabled else range(-5,6,2)):
		for x in ([-2.3,2.3] if field.front.enabled else [0]):
			var point=field.headquarters.to_global(Vector3(x,0,z))
			if candidate.distance_to(point)<4.6 and candidate.distance_to(point)<origin.distance_to(point): return false
	var impacts=[]
	var victim=[]
	if field.front.enabled: field.update_obstacles()
	for object in (field.nearby_obstacles(field.prop_cells,candidate-Vector3(3,0,3),candidate+Vector3(3,0,3)) if field.front.enabled else field.sandbox.props):
		if not object.solid: continue
		var distance=candidate.distance_to(object.position)
		if distance>=object.radius+2.2 or distance>=origin.distance_to(object.position): continue
		if object.kind in HARD: return false
		impacts.append(object)
	for team in field.squads:
		if team.hp<=0 or field.is_vehicle_rider(team): continue
		if team.pos.distance_squared_to(candidate)>64: continue
		var hostile=field.front.enabled and team.enemy!=(vehicle.owner<0) and vehicle.owner!=0
		for i in team.ids.size():
			var point=team.members[i]
			if candidate.distance_squared_to(point)<3.65 and candidate.distance_squared_to(point)<origin.distance_squared_to(point):
				if not hostile:
					if field.front.enabled: give_way(vehicle,team,i)
					return false
				victim=[team,i]
	# Erst nach Prüfung aller festen Hindernisse Kontakt auslösen.
	if not victim.is_empty(): run_over(vehicle,victim[0],victim[1])
	for object in impacts:
		field.sandbox.damage(object.position,object.hp,0,object)
	if field.front.enabled:
		ram(vehicle,candidate)
		return true
	for line in field.lines:
		if line.broken or line.deep: continue
		var curve=line.curve
		var hit=curve.get_closest_point(candidate)
		if candidate.distance_to(hit)<2.1 and candidate.distance_to(hit)<origin.distance_to(curve.get_closest_point(origin)):
			field.damage_walls(hit,line.hp,line)
	return true
