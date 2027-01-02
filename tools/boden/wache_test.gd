extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.supplies=184
	f.call_platoon()
	assert(f.groups.chosen.size()==12 and f.supplies==0)
	var roles={}
	for id in f.groups.chosen:
		var role=f.groups.people[id].role
		roles[role]=roles.get(role,0)+1
	assert(roles=={"Schützen":6,"MG":3,"Sanitäter":1,"Pioniere":2})
	f.supplies=20
	f.orbit(.1)
	assert(f.docked())
	f.ship.cancel()
	f.stockroom.stock(f.headquarters).ammo=0
	f.orbit(.1)
	assert(not f.docked())
	var ai=f.front.defense
	var town=f.front.towns[0]
	var teams=f.squads.filter(func(s): return s.get("station",null)==town)
	assert(teams.size()==5)
	var tank=f.vehicles[1]
	var goal=tank.goal
	f.battle.time=50
	ai.tick(f,.1)
	assert(tank.goal==goal and not ai.tank_moves.has(tank.hull.get_instance_id()))
	assert(teams[2].goal.distance_to(town)>12)
	assert(teams[3].goal.distance_to(teams[4].goal)>4)
	for team in teams.slice(0,2):
		team.stress=1.5
		ai.infantry(f,team)
	assert(f.fx.clouds.size()==1)
	var last=teams[2]
	while last.ids.size()>1: f.groups.remove_member(last,1)
	last.raid=true
	ai.infantry(f,last)
	assert(last.hidden_guard and not last.raid and f.groups.people[last.ids[0]].hold_fire)
	f.battle.time+=31
	ai.infantry(f,last)
	assert(not f.groups.people[last.ids[0]].hold_fire and not last.raid)
	print("WACHE OK")
	quit()
