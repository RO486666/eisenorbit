extends RefCounted

var grid = AStarGrid2D.new()
var revision = 0

func _init():
	grid.region = Rect2i(-156,-156,313,313)
	grid.cell_size = Vector2(.5,.5)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()

func cell(p):
	return Vector2i(roundi(p.x*2),roundi(p.z*2))

func world(id):
	return Vector3(id.x*.5,0,id.y*.5)

func rebuild(lines):
	revision+=1
	grid.fill_solid_region(grid.region,false)
	for line in lines:
		if line.broken: continue
		var c=line.curve
		for i in ceili(c.get_baked_length()*8)+1:
			var p=c.sample_baked(minf(i*.125,c.get_baked_length()))
			var id=cell(p)
			for x in range(-1,2):
				for y in range(-1,2):
					var near=id+Vector2i(x,y)
					if world(near).distance_to(p)<.63: grid.set_point_solid(near)

func free_cell(p):
	var origin=cell(p)
	if not grid.is_point_solid(origin): return origin
	var best=INF
	var found=origin
	for x in range(-9,10):
		for z in range(-9,10):
			var id=origin+Vector2i(x,z)
			var d=world(id).distance_squared_to(p)
			if d<best and grid.is_in_boundsv(id) and not grid.is_point_solid(id):
				best=d
				found=id
	return found

func advance(state,p,goal,step,moving_goal=false):
	if step<=0 or p.is_equal_approx(goal): return p
	if moving_goal and state.get("rev",-1)==revision and cell(state.goal)==cell(goal):
		# Keep the current route as a moving destination shifts within its cell.
		state.goal=goal
		if not grid.is_point_solid(cell(goal)): state.end=goal
	if state.get("rev",-1)!=revision or state.goal!=goal:
		state.rev=revision
		state.goal=goal
		var end=free_cell(goal)
		state.path=grid.get_id_path(free_cell(p),end)
		state.index=0
		state.end=goal if end==cell(goal) else world(end)
	if state.path.is_empty(): return p
	while step>0 and state.index<state.path.size():
		var next=world(state.path[state.index])
		var length=p.distance_to(next)
		p=p.move_toward(next,step)
		if length>step: return p
		step-=length
		state.index+=1
	return p.move_toward(state.end,step)

func detour(state,p,goal,step,vehicles):
	var blocked=[]
	for vehicle in vehicles:
		var hull=vehicle.hull
		var center=cell(hull.position)
		for x in range(-9,10):
			for z in range(-9,10):
				var index=center+Vector2i(x,z)
				if not grid.is_in_boundsv(index) or grid.is_point_solid(index): continue
				var local=hull.to_local(world(index)).abs()
				if local.x<2.48 and local.z<3.53:
					grid.set_point_solid(index,true)
					blocked.append(index)
	state.clear()
	var moved=advance(state,p,goal,step)
	for index in blocked: grid.set_point_solid(index,false)
	return moved
