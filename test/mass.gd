extends SceneTree
## Misst große Flotten: Millisekunden je Schritt beim Liegen, Fliegen und Kämpfen.
##   godot --headless --path . -s res://test/mass.gd -- [Flottenpunkte je Seite] [grenze=ms]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var want := int(a[0]) if a.size() > 0 else 2500
	var limit := 1e9
	for s in a:
		if s.begins_with("grenze="):
			limit = float(s.trim_prefix("grenze="))
	var sim := BattleSim.new()
	sim.setup({"map": Catalog.MAPS[-1], "seed": 3, "layout": 5, "fleets": [[], []], "factions": [0, 1]})
	print(sim.map.title, " ", sim.size)
	seed(4)
	for t in 2:
		sim.teams[t].auto = false
		sim.teams[t].cheats = {"sicht": true}
		var list := PackedInt32Array()
		list.resize(sim.teams[t].ships.size())
		var sum := 0
		while sum < want:
			for i in list.size():
				var d := sim.teams[t].ships[i]
				var n: int = [6, 4, 2, 1, 1][mini(d.tier, 4)] if not d.mega else 0
				list[i] += n
				sum += sim.teams[t].room(d) * n
		var f := sim._forward(t)
		sim.conjure(t, sim.teams[t].station.pos + f * 1500.0, list, f.angle())
	print("%d Schiffe gegen %d" % [sim.warships(0).size(), sim.warships(1).size()])
	var bad := 0
	for job: String in ["ankommen", "liegen", "fliegen", "kampf"]:
		if job == "fliegen":
			for t in 2:
				sim.order_move(sim.warships(t), sim.size * 0.5 - sim._forward(t) * 1500.0, Formation.Type.RANKS)
		if job == "kampf":
			for t in 2:
				sim.order_move(sim.warships(t), sim.size * 0.5 + sim._forward(t) * 1200.0, Formation.Type.RANKS)
		var sum := 0
		var top := 0
		var n := 150 if job != "kampf" else 900
		var shots := 0
		for i in n:
			var t0 := Time.get_ticks_usec()
			sim.step()
			var dt := Time.get_ticks_usec() - t0
			sum += dt
			top = maxi(top, dt)
			shots = maxi(shots, sim.shot_n)
			sim.events.clear()
			if job == "kampf" and i % 150 == 149:
				print("   %d s: %d gegen %d" % [(i + 1) / 30, sim.warships(0).size(), sim.warships(1).size()])
		var ms := sum / 1000.0 / n
		print("%-9s %6.2f ms je Schritt, höchstens %6.2f, Schüsse %d" % [job, ms, top / 1000.0, shots])
		bad += int(ms > limit)
	sim.dispose()
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)
