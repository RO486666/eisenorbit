extends RefCounted

const Debris=preload("res://boden/truemmer.gd")
var grid = AStarGrid2D.new()
var revision = 0
var path_revision=0
var occupancy={}
## Nur in der echten Schlacht: zugebaute Ziele erkennen, statt die ganze Karte abzusuchen.
var pockets=false
var known={}
var known_at=-1

func block(obstacle,id):
	if obstacle!=null:
		if obstacle.route_cells.has(id): return
		obstacle.route_cells[id]=true
	occupancy[id]=occupancy.get(id,0)+1
	grid.set_point_solid(id,true)

func unblock(obstacle):
	# A missing wall only opens paths. Existing valid paths remain traversable.
	for id in obstacle.get("route_cells",{}):
		if not occupancy.has(id): continue
		occupancy[id]-=1
		if occupancy[id]==0:
			occupancy.erase(id)
			grid.set_point_solid(id,false)
	obstacle.erase("route_cells")
	revision+=1

func _init():
	grid.region = Rect2i(-284,-284,569,569)
	grid.cell_size = Vector2(.5,.5)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	# Favor progress toward the goal on long open approaches. Diagonal cost stays octile.
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()

func widen(more):
	var half=284+int(more*2)
	grid.region=Rect2i(-half,-half,half*2+1,half*2+1)
	grid.update()

func cell(p):
	return Vector2i(roundi(p.x*2),roundi(p.z*2))

func world(id):
	return Vector3(id.x*.5,0,id.y*.5)

func rebuild(lines):
	revision+=1
	path_revision+=1
	occupancy.clear()
	grid.fill_solid_region(grid.region,false)
	for line in lines:
		if line.broken: continue
		cover(line)

func add(line):
	revision+=1
	cover(line)
	return line.route_cells

func cover(line):
	line.route_cells={}
	var torn=line.has("state") and line.state.any(func(v): return v<=0)
	var c=line.curve
	for i in ceili(c.get_baked_length()*8)+1:
		var p=c.sample_baked(minf(i*.125,c.get_baked_length()))
		var id=cell(p)
		for x in range(-1,2):
			for y in range(-1,2):
				var near=id+Vector2i(x,y)
				if world(near).distance_to(p)<.63 and not (torn and Debris.gone(line,Debris.index_at(line,world(near)))): block(line,near)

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

const POCKET=260
const NEAR=[Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]

func pocket(start):
	# Rundum eingeschlossene Zellen um einen Punkt, oder null, wenn es nach draußen geht.
	if known_at!=revision or known.size()>3000:
		known.clear()
		known_at=revision
	if known.has(start): return known[start]
	var seen={start:true}
	var open=[start]
	var at=0
	while at<open.size() and open.size()<POCKET:
		var id=open[at]
		at+=1
		for step in NEAR:
			var next=id+step
			if seen.has(next) or not grid.is_in_boundsv(next) or grid.is_point_solid(next): continue
			seen[next]=true
			open.append(next)
	var closed=seen if open.size()<POCKET else null
	# Alle Zellen derselben Tasche haben dieselbe Antwort, im Freien gilt sie für die nahe Umgebung.
	for id in (open if closed!=null else open.slice(0,90)): known[id]=closed
	return closed

func way_end(p,goal):
	# Das nächste Ziel, das von hier aus auch zu erreichen ist.
	var end=free_cell(goal)
	if not pockets: return end
	var closed=pocket(end)
	var start=free_cell(p)
	if closed==null or closed.has(start): return end
	var best=INF
	var found=end
	for x in range(-9,10):
		for z in range(-9,10):
			var id=cell(goal)+Vector2i(x,z)
			var d=world(id).distance_squared_to(goal)
			if d>=best or not grid.is_in_boundsv(id) or grid.is_point_solid(id) or closed.has(id): continue
			var other=pocket(id)
			if other!=null and not other.has(start): continue
			best=d
			found=id
	# Gar kein Platz daneben: stehen bleiben, statt alles abzusuchen.
	return found if best<INF else start

func advance(state,p,goal,step,moving_goal=false):
	if step<=0 or p.is_equal_approx(goal): return p
	if moving_goal and state.get("rev",-1)==path_revision and cell(state.goal)==cell(goal):
		# Keep the current route as a moving destination shifts within its cell.
		state.goal=goal
		if not grid.is_point_solid(cell(goal)): state.end=goal
	if state.get("rev",-1)!=path_revision or state.goal!=goal or (state.get("opened",-1)!=revision and (state.path.is_empty() or state.end!=goal)):
		state.rev=path_revision
		state.opened=revision
		state.goal=goal
		var end=way_end(p,goal)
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
