extends SceneTree
## Jeder Ortsplan: Orte mit Häusern und Wachen, und ein Panzer wie ein Trupp kommen überall hin.

func _initialize():
	call_deferred("run")

func run():
	for k in 3:
		set_meta("karte",k)
		var f=load("res://gefecht.tscn").instantiate()
		root.add_child(f)
		f.set_process(false)
		await process_frame
		if f.cinema!=null: f.cinema.finish()
		if not f.enemy_deployed: f.toggle_enemies()
		var front=f.front
		assert(f.sectors.size()==4 and front.towns==front.plan.towns)
		var start=f.headquarters_ramp()
		for i in 5:
			var town=(front.towns+[front.factory])[i]
			var houses=f.buildings.filter(func(b): return b.center.distance_to(town)<34).size()
			var guards=f.squads.filter(func(s): return s.enemy and s.pos.distance_to(town)<30).size()
			var nests=f.vehicles.filter(func(v): return v.owner<0 and v.hull.position.distance_to(town)<30).size()
			print(front.plan.name," ","ABCDF"[i]," Häuser ",houses," Trupps ",guards," Fahrzeuge ",nests)
			assert(houses>=3 and guards>=5 and nests>=1)
			var goal=f.roads.free_cell(town+Vector3(-5,0,3))
			assert(not f.roads.grid.get_id_path(f.roads.free_cell(start),goal).is_empty())
			var wide=f.drive_grid.closest_free(town+Vector3(-9,0,3))
			assert(not f.drive_grid.grid.get_id_path(f.drive_grid.closest_free(start),wide).is_empty())
		# Kein Haus steht auf einer Straße.
		assert(not f.buildings.any(func(b): return front.on_road(b.center,7)))
		for i in 20: f.fight(.05)
		f.queue_free()
		await process_frame
	print("ORTSPLAN OK")
	quit()
