extends SceneTree
## Gewürfelte Karten: viele Zahlen ergeben gültige Pläne, und gebaute Karten sind überall begehbar und befahrbar.

func _initialize(): call_deferred("run")

func arg(key,fallback):
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="): return int(a.get_slice("=",1))
	return fallback

func run():
	var Dice=load("res://wuerfel.gd")
	var kinds={}
	var looks={}
	for n in range(1,401):
		var plan=Dice.roll(n)
		assert(not plan.is_empty())
		assert(str(plan)==str(Dice.roll(n)))
		assert(plan.towns.size()==4 and plan.roads.size()>=6)
		kinds[plan.art]=kinds.get(plan.art,0)+1
		looks[str(plan.towns)]=true
	print(kinds," verschiedene Karten ",looks.size())
	assert(kinds.size()==5 and looks.size()==400)
	var from=arg("von",1)
	for n in range(from,from+arg("zahl",4)):
		set_meta("wurf",n)
		set_meta("einsatz",{"aussehen":load("res://welten.gd").WORLDS.keys()[n%16],"gefahren":["minen","truemmer","sturm"],"staerke":1.3 if n%2 else .7})
		var f=load("res://gefecht.tscn").instantiate()
		root.add_child(f)
		f.set_process(false)
		await process_frame
		if not f.enemy_deployed: f.toggle_enemies()
		var front=f.front
		assert(front.plan.wurf==n)
		var start=f.headquarters_ramp()
		var houses=0
		for i in 5:
			var town=(front.towns+[front.factory])[i]
			houses+=f.buildings.filter(func(b): return b.center.distance_to(town)<34).size()
			var guards=f.squads.filter(func(s): return s.enemy and s.pos.distance_to(town)<30).size()
			assert(guards>=5)
			assert(not f.roads.grid.get_id_path(f.roads.free_cell(start),f.roads.free_cell(town+Vector3(-5,0,3))).is_empty())
			assert(not f.drive_grid.grid.get_id_path(f.drive_grid.closest_free(start),f.drive_grid.closest_free(town+Vector3(-9,0,3))).is_empty())
		var cover=f.sandbox.props.size()
		var men=0
		for s in f.squads: if s.enemy: men+=s.ids.size()
		print(n," ",front.plan.name," ",front.plan.art," Häuser ",houses," Dinge ",cover," Gegner ",men," Minen ",f.abilities.mines.size()," erste ",front.plan.first)
		assert(houses>=5 and cover>120)
		assert(not f.buildings.any(func(b): return front.on_road(b.center,7)))
		for pool in front.lakes.pools:
			assert(f.roads.grid.is_point_solid(f.roads.cell(pool.at)) and f.drive_grid.grid.is_point_solid(f.drive_grid.cell(pool.at)))
			assert(not f.squads.any(func(s): return s.members.any(func(p): return front.lakes.blocked(p))))
		print("   ",f.planet.now.name," Gewässer ",front.lakes.pools.size())
		for i in 20: f.fight(.05)
		f.queue_free()
		await process_frame
	print("WUERFEL OK")
	quit()
