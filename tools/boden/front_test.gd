extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	assert(f.sectors.size()==4 and f.vehicles.filter(func(v): return v.owner>0).size()==3 and f.vehicles.filter(func(v): return v.owner<0).size()==12)
	var n=f.squads.size()
	f.front.recruit(f,"Schützen",2)
	assert(f.squads.size()==n+2)
	f.front.tick(f,46)
	var wave=f.squads.back()
	assert(wave.has("wave"))
	var pos=wave.pos
	for i in 30: f.fight(.05)
	assert(pos.distance_to(wave.pos)>1)
	assert(f.vehicles[1].hull.position.distance_to(f.front.towns[0])<24)
	var team=f.squads[0]
	var point=team.members[0]
	f.vehicles[1].resolve_ground(point)
	# Ein Volltreffer schleudert ihn bis zu 4,6 m weit.
	assert(f.rescue.fallen.any(func(b): return not b.wounded and b.point.distance_to(point)<4.7))
	f.focus=Vector3.ZERO
	f.distance=70
	f._process(.01)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://front.png")
	f.toggle_enemies()
	assert(not f.enemy_deployed)
	f.toggle_enemies()
	assert(f.enemy_deployed and f.sectors.size()==4)
	for guard in f.squads:
		if guard.enemy: guard.hp=0
	f.front.tick(f,50)
	assert(f.squads.back().has("wave"))
	var total=f.squads.size()
	# Der Schild hält, bis drei Flaggen genommen sind.
	f.sandbox.damage(f.front.plant.position,5000,1)
	assert(f.front.plant.solid and f.front.sealed())
	f.held=3
	f.front.shield_tick(f,.1)
	assert(not f.front.sealed())
	f.sandbox.damage(f.front.plant.position,5000,1)
	f.front.tick(f,90)
	assert(not f.front.plant.solid and total==f.squads.size())
	assert(not f.squads.any(func(s): return s.enemy and (s.title=="Schildträger" or s.has("dome"))),"Schutzkuppel an einer Flagge")
	print("FRONT OK")
	quit()
