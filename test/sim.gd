extends SceneTree
## KI gegen KI ohne Grafik.
##   godot --headless --path . -s test/sim.gd -- [Partien] [Stufe Rot] [Stufe Blau] [erste Partie]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 6
	var l1 := int(a[1]) if a.size() > 1 else 1
	var l0 := int(a[2]) if a.size() > 2 else 1
	var wins := [0, 0, 0]
	var lens := []
	var worst := 0.0
	var first := int(a[3]) if a.size() > 3 else 0
	for g in range(first, first + n):
		var map := Catalog.MAPS[g % Catalog.MAPS.size()]
		var sim := BattleSim.new()
		var fa := [g % 3, (g + 1 + g / 3) % 3]
		sim.setup({"map": map, "seed": 500 + g, "layout": 40 + g, "fleets": [[2, 3, 4, 1, 1], [2, 3, 4, 1, 1]], "factions": fa, "domination": g % 4 == 3})
		var ai := [AiCommander.new(sim, 0, g / 2, l0, g), AiCommander.new(sim, 1, g / 2 + 1 + g % 2, l1, g + 9)]
		var peak := 0
		var shots := 0
		var t0 := Time.get_ticks_usec()
		var slow := 0.0
		var kinds := {}
		var towers := [0, 0]
		var ranks := [[], []]
		while sim.winner < 0 and sim.time < 2700:
			var s0 := Time.get_ticks_usec()
			for c: AiCommander in ai:
				c.step(BattleSim.STEP)
			sim.step()
			slow = maxf(slow, (Time.get_ticks_usec() - s0) / 1000.0)
			peak = maxi(peak, sim.units.size())
			shots = maxi(shots, sim.shot_n)
			for i in range(0, sim.events.size(), 6):
				if sim.events[i] == BattleSim.Ev.BUILT:
					var k := "%d%s" % [sim.events[i + 4], sim.teams[0].ships[int(sim.events[i + 3])].id.left(4)]
					kinds[k] = kinds.get(k, 0) + 1
				elif sim.events[i] == BattleSim.Ev.TOWER:
					towers[int(sim.events[i + 4])] += 1
			sim.events.clear()
			for t in 2:
				if ranks[t].size() < sim.teams[t].rank:
					ranks[t].append(snappedf(sim.time / 60.0, 0.1))
			for u in sim.units:
				assert(u.pos.is_finite() and u.hull <= u.hull_max + 0.1)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / sim.tick
		worst = maxf(worst, slow)
		wins[sim.winner if sim.winner >= 0 else 2] += 1
		lens.append(sim.time / 60.0)
		print("%-12s %s/%s gg %s/%s  Sieger %2d%s %5.1f min  max %3d Einheiten %3d Schüsse  %.2f ms (max %.1f)  gebaut %d/%d verloren %d/%d Türme %d/%d Planeten %d/%d Punkte %d/%d" % [map.title, ai[0].p.title, Catalog.FACTIONS[fa[0]].title, ai[1].p.title, Catalog.FACTIONS[fa[1]].title, sim.winner, " V" if sim.domination else "", sim.time / 60.0, peak, shots, ms, slow, sim.teams[0].built, sim.teams[1].built, sim.teams[0].lost, sim.teams[1].lost, towers[0], towers[1], sim.teams[0].sectors, sim.teams[1].sectors, sim.tickets[0], sim.tickets[1]])
		print("   Ränge ", ranks, " Erz %d/%d Stufen %s %s " % [sim.teams[0].mined, sim.teams[1].mined, sim.teams[0].levels, sim.teams[1].levels], kinds)
		sim.dispose()
	print("Blau/Rot/Zeit abgelaufen: ", wins, "  längster Schritt %.1f ms" % worst)
	quit()
