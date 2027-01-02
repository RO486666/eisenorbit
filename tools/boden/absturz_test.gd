extends SceneTree
## Ein Wrackteil fällt auf freies Feld, bleibt als Deckung liegen und sperrt nur seinen eigenen Platz.

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	if f.cinema!=null: f.cinema.finish()
	var sky=f.weather.wreckage
	sky.rng.seed=4
	var props=f.sandbox.props.size()
	for i in 3:
		var p=sky.spot()
		assert(p!=null and not f.front.on_road(p,5))
		assert(not f.squads.any(func(s): return s.hp>0 and s.pos.distance_to(p)<15))
		var clock=Time.get_ticks_usec()
		sky.begin(p)
		for k in 80: sky.tick(.05)
		assert(sky.fall==null and f.sandbox.props.size()==props+i+1)
		var wreck=f.sandbox.props.back()
		assert(wreck.kind=="wrack" and f.roads.grid.is_point_solid(f.roads.cell(p)))
		# Panzer fahren außen herum, Soldaten finden Deckung daran.
		f.drive_grid.sync()
		assert(f.drive_grid.grid.is_point_solid(f.drive_grid.cell(p)))
		assert(f.Search.nearby(f,wreck.node.to_global(Vector3(0,0,1.9)))!=null)
	# Wird es zerschossen, ist der Weg wieder frei.
	var last=f.sandbox.props.back()
	f.sandbox.damage(last.position,2000,1)
	assert(not last.solid and not f.roads.grid.is_point_solid(f.roads.cell(last.position)))
	for i in 20: f.fight(.05)
	print("ABSTURZ OK")
	quit()
