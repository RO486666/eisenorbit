extends SceneTree
# Strg und Zahl, Zeitlimit und überrollte Infanterie.
func _initialize(): call_deferred("run")
func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	await process_frame
	f.set_process(false)
	f.groups.choose(f.squads[1].ids)
	var ids=f.groups.chosen.duplicate()
	assert(f.hotkey(5,true))
	f.select(0)
	assert(f.groups.chosen!=ids)
	f.hotkey(5,false)
	assert(f.groups.chosen==ids)
	f.select_vehicle(f.primary_armor)
	f.hotkey(6,true)
	f.groups.choose(ids)
	f.hotkey(6,false)
	assert(f.selected==2 and f.armor==f.primary_armor)
	assert(not f.hotkey(7,false))
	var v=f.primary_armor
	var foe=f.squads.filter(func(s): return s.enemy and s.hp>0)[0]
	var before=foe.ids.size()
	var free=f.drive_grid.world(f.drive_grid.closest_free(Vector3(-60,0,60)))
	v.hull.position=free
	v.hull.rotation.y=0
	for i in foe.ids.size(): foe.members[i]=free+Vector3(0,0,-3.0-i*6)
	foe.pos=foe.members[0]
	for id in foe.ids: f.groups.people[id].dodged=f.battle.time
	f.drive_grid.run_over(v,foe,0)
	assert(foe.ids.size()==before-1)
	f.battle.time=3601
	f.front.goal_tick(f,.05)
	assert(f.front.finished)
	print("GRUPPENTASTE OK")
	quit()
