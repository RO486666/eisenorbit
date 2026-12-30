extends RefCounted

var field
var grid=AStarGrid2D.new()
var revision=-1

func _init():
	grid.region=Rect2i(-43,-43,87,87)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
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
	if revision==field.roads.revision+field.sandbox.obstacle_revision: return
	revision=field.roads.revision+field.sandbox.obstacle_revision
	grid.fill_solid_region(grid.region,false)
	for line in field.lines:
		if line.broken: continue
		var curve=line.curve
		var length=curve.get_baked_length()
		for i in ceili(length)+1: mark(curve.sample_baked(minf(i,length)),2.35)
	for object in field.sandbox.props:
		if object.solid: mark(object.position,object.radius+2.25)
	for z in range(-5,6,2):
		mark(field.headquarters.to_global(Vector3(0,0,z)),4.6)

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

func next_waypoint(vehicle):
	sync()
	var goal=vehicle.goal
	var state=vehicle.drive_route
	var position=vehicle.hull.position
	var goal_cell=cell(goal)
	var replan=state.is_empty() or state.revision!=revision or state.goal!=goal_cell or state.blocked
	if replan:
		var temporary=[]
		for other in field.vehicles:
			if other!=vehicle: mark(other.hull.position,5.75,temporary)
		var start=closest_free(position)
		var end=closest_free(goal)
		var path=[]
		if grid.is_in_boundsv(start) and grid.is_in_boundsv(end) and not grid.is_point_solid(start) and not grid.is_point_solid(end):
			path=grid.get_id_path(start,end)
		var exact=end==goal_cell
		for near in temporary: grid.set_point_solid(near,false)
		vehicle.drive_route={"revision":revision,"goal":goal_cell,"path":path,"index":0,"end":end,
			"exact":exact,"blocked":false}
		state=vehicle.drive_route
	while state.index<state.path.size():
		var point=world(state.path[state.index])
		if position.distance_to(point)>.65: return point
		state.index+=1
	if state.path.is_empty(): return position
	return goal if state.exact else world(state.end)

func can_move(vehicle, candidate):
	var origin=vehicle.hull.position
	for other in field.vehicles:
		if other==vehicle: continue
		if candidate.distance_squared_to(other.hull.position)<31 and candidate.distance_squared_to(other.hull.position)<origin.distance_squared_to(other.hull.position):
			return false
	for line in field.lines:
		if line.broken: continue
		var curve=line.curve
		var clearance=candidate.distance_to(curve.get_closest_point(candidate))
		if clearance<2.1 and clearance<origin.distance_to(curve.get_closest_point(origin)): return false
	for object in field.sandbox.props:
		if not object.solid: continue
		var clearance=candidate.distance_to(object.position)
		if clearance<object.radius+2.2 and clearance<origin.distance_to(object.position): return false
	for team in field.squads:
		if team.hp<=0 or field.is_vehicle_rider(team): continue
		if team.pos.distance_squared_to(candidate)>64: continue
		for point in team.members.slice(0,team.ids.size()):
			if candidate.distance_squared_to(point)<3.65 and candidate.distance_squared_to(point)<origin.distance_squared_to(point): return false
	return true
