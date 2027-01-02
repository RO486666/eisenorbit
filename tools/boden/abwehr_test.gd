extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var ui=f.cockpit
	var distant=f.vehicles.filter(func(v): return v.owner<0).back()
	f.fight(.1)
	assert(not distant.hull.visible)
	f.paused=true
	ui.toggle()
	ui.reveal_button.pressed.emit()
	assert(f.reveal_map and distant.hull.visible and not f.vision.sees_vehicle(distant,false))
	assert(f.squads.all(func(s): return not s.enemy or s.node.visible))
	assert(f.guns.emplacements.all(func(g): return g.node.visible))
	ui.toggle()
	ui.reveal_button.pressed.emit()
	assert(not f.reveal_map and not distant.hull.visible)
	f.paused=false
	var ai=f.front.defense
	var a=f.front.towns[0]
	var d=f.front.towns[3]
	var guard=f.squads.filter(func(s): return s.get("sandbox_guard",false) and s.pos.distance_to(a)<9)[0]
	f.groups.hurt(guard,0,10)
	assert(ai.alarms.has(a))
	var raid=f.squads.filter(func(s): return s.get("raid",false))
	assert(raid.size()==1 and raid[0].pos.distance_to(d)<10 and raid[0].goal.distance_to(f.headquarters_ramp())<2)
	guard.stress=1.5
	ai.infantry(f,guard)
	print("Wache ",guard.keys()); assert((guard.get("withdraw",0)>0 or guard.get("tank_after",0)>0 or guard.get("dodge_after",0)>0) and not f.fx.clouds.is_empty())
	var first=f.squads[0]
	var target=first.pos
	for id in first.ids: f.groups.people[id].inventory.ammo=0
	f.spawn("Reserve",f.front.factory+Vector3(-15,0,5),2,true,false)
	var other=f.squads.back()
	for id in other.ids: f.groups.people[id].inventory.ammo=0
	for i in 200:
		f.fight(.1)
		if f.groups.people[first.ids[0]].inventory.ammo>0 and f.groups.people[other.ids[0]].inventory.ammo>0: break
	for enemy in [false,true]:
		var team=f.logistics.helpers[enemy]
		print(f.battle.time,"Bote ",enemy," ",team.pos," ",team.goal," ",team.members)
	assert(f.groups.people[first.ids[0]].inventory.ammo>0)
	assert(f.groups.people[other.ids[0]].inventory.ammo>0)
	assert(f.vehicles.slice(1).any(func(v): return not f.front.on_road(v.goal,5)))
	assert(f.squads.any(func(s): return s.enemy and f.buildings.any(func(h): return h.center.distance_to(s.goal)<1)))
	var runners=f.logistics.runner_ids[false]
	var v=f.primary_armor
	f.groups.choose(runners)
	v.deck.board(runners,true)
	f.select(2)
	for i in 100:
		f.fight(.1)
		if v.deck.riders.size()==2: break
	assert(v.deck.riders.size()==2)
	v.inventory.cannon=0
	f.logistics.courier(f,false)
	assert(v.deck.riders.is_empty() and f.logistics.deliveries.has(false))
	print("ABWEHR OK")
	quit()
