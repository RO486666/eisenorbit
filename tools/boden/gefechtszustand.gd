extends RefCounted

var time=0.0
var encounter_start=0.0
var rate=1.0
var supplies=120
var income=0.0

func frame_delta(real_delta):
	return minf(real_delta,.05)*rate

func advance(delta):
	time+=delta

func restart_encounter():
	encounter_start=time

func deposit(amount: int):
	supplies+=maxi(0,amount)

func spend(amount: int):
	if amount<0 or amount>supplies: return false
	supplies-=amount
	return true

func snapshot(field):
	var vehicle_indices={}
	for i in field.vehicles.size(): vehicle_indices[field.vehicles[i].hull]=i
	var teams=[]
	for team in field.squads:
		var record=pick(team,["title","ids","pos","members","goal","hp","n","enemy","mg","delay","stress","cool","yaw",
			"cover","line","anchor","gap","posts","follow","follow_edge","origin","flank"])
		record.follow_vehicle=vehicle_indices.get(team.get("follow_vehicle"),-1)
		teams.append(record)
	var vehicles=[]
	for vehicle in field.vehicles:
		var record=pick(vehicle,["goal","hp","owner","inventory","aboard","entrants","boarding","repairing",
			"repair_time","repair_person","one_out","track","engine","gun","mg_hold_fire","duel_time","reload_time","fire_order",
			"shell_time","aim","deployed_enemy"])
		record.position=vehicle.hull.position
		record.heading=vehicle.hull.rotation.y
		record.turret_heading=vehicle.gun_node.rotation.y
		record.personnel=field.squads.find(vehicle.personnel)
		record.mechanic=field.squads.find(vehicle.mechanic)
		record.riders=vehicle.deck.riders
		record.waiting=vehicle.deck.waiting
		vehicles.append(record)
	var stores=[]
	for store in field.stockroom.stores():
		stores.append({"position":store.position,"headquarters":store==field.headquarters,"inventory":field.stockroom.stock(store)})
	var walls=[]
	for line in field.lines:
		var points=PackedVector3Array()
		for i in line.curve.point_count: points.append(line.curve.get_point_position(i))
		var record=pick(line,["hp","broken","deep","nest","house","height"])
		record.points=points
		walls.append(record)
	var sectors=[]
	for point in field.sectors: sectors.append(pick(point,["title","pos","radius","owner","progress","battle"]))
	var guns=[]
	for gun in field.guns.emplacements: guns.append(pick(gun,["position","crew","side","ammo","reload","impact","time","shots","hp","enemy_start"]))
	var mines=[]
	for mine in field.abilities.mines: mines.append(pick(mine,["position","enemy","tank_mine","arming"]))
	var found=[]
	for marker in field.stockroom.drops: found.append({"position":marker.position,"inventory":field.stockroom.drops[marker],"enemy":marker.get_meta("enemy")})
	# Wounds are an object at runtime and plain data in the snapshot.
	var soldiers={}
	for id in field.groups.people:
		soldiers[id]=field.groups.people[id].duplicate()
		soldiers[id].body=pick(field.groups.people[id].body,["wounds","last","disabled","fatal"])
	var job=pick(field.job,["path","cost","progress","depot"])
	if field.job.has("depot"): job.position=field.job.pieces[0].position
	return {
		"version":1,"map_number":field.terrain_plan.number if field.terrain_plan else 0,
		"climate":field.terrain_plan.climate if field.terrain_plan else 0,
		"time":time,"encounter_start":encounter_start,"paused":field.paused,"rate":rate,
		"supplies":supplies,"income":income,"rng":field.rng.state,
		"soldiers":soldiers,"next_soldier":field.groups.next_id,"next_group":field.groups.next_group,
		"teams":teams,"vehicles":vehicles,"sectors":sectors,"stores":stores,"walls":walls,"houses":field.buildings.map(func(building): return pick(building,["center","heading"])),
		"props":field.sandbox.props.map(func(prop): return pick(prop,["kind","position","radius","heading","solid","hp"])),
		"guns":guns,"mines":mines,"bushes":field.abilities.bushes,"drops":found,
		"treatments":field.abilities.treatments,"build":job,"builder":field.squads.find(field.builder),
		"opposition_active":field.enemy_deployed,"enemy_faction":field.enemy_faction,
		"grenade":{"time":field.fuse,"start":field.launch,"impact":field.landing},
		"shot":{"time":field.fire_time,"start":field.shot_start,"impact":field.shot_end,
			"vehicle":field.vehicles.find(field.shot_vehicle),"cooldown":field.cooldown}
	}.duplicate(true)

func pick(data, keys):
	var result={}
	for key in keys:
		if data is Dictionary:
			if data.has(key): result[key]=data[key]
		else:
			result[key]=data.get(key)
	return result
