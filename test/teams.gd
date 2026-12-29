extends SceneTree
## Mehrere Mannschaften: Karten, Sitzordnung und Gefechte KI gegen KI ohne Grafik.
##   godot --headless --path . -s res://test/teams.gd                      prüft alle Karten
##   godot --headless --path . -s res://test/teams.gd -- <Seiten> [Wurf]    ein Gefecht, z. B. 0,0,1,1

var bad := 0


func ok(name: String, cond: bool) -> void:
	if not cond:
		print("  FEHLER ", name)
		bad += 1


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_battle(a[0].split(","), int(a[1]) if a.size() > 1 else 0)
	else:
		for m in Catalog.MAPS:
			for n in [3, 4]:
				for s in 3:
					_map(m, n, s * 31 + 5)
		_help()
		print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)


func _map(m: MapDef, n: int, layout: int) -> void:
	var sim := BattleSim.new()
	sim.setup({"map": m, "layout": layout, "factions": range(n).map(func(i: int) -> int: return i % 3), "sides": [0, 0, 1, 1].slice(0, n)})
	var name := "%s zu %d, Wurf %d" % [m.title, n, layout]
	var y := sim.system
	ok(name + ": %d Heimatwelten" % n, sim.home.size() == n and y.homes.size() == n)
	var deg := []
	var tight := INF
	for i in y.spots.size():
		ok(name + ": Platz %d liegt im Feld" % i, sim.bounds.grow(-250).has_point(y.spots[i]))
		for j in i:
			tight = minf(tight, y.spots[i].distance_to(y.spots[j]))
		for o in y.twins(i):
			ok(name + ": gleich viele Routen", y.lanes[o].size() == y.lanes[i].size())
	ok(name + ": Planeten zu eng (%d)" % tight, tight > 1150.0)
	for h in sim.home:
		deg.append(y.lanes[h].size())
	ok(name + ": Verbündete sitzen nebeneinander", sim.home.size() < 4 or absi(y.homes.find(sim.home[0]) - y.homes.find(sim.home[1])) in [1, 3])
	print("  %-26s %2d Welten %s  Abstand %4d  Routen der Heimat %s  Erz %d  Rang 5 ab %d" % [name, y.spots.size(), sim.size, tight, deg, sim.rocks.size(), sim.map.need(5)])
	sim.dispose()


## Greift jemand meine Werft an, kommt der Verbündete.
func _help() -> void:
	var sim := BattleSim.new()
	sim.setup({"map": Catalog.map("helion"), "layout": 5, "seed": 5, "sides": [0, 0, 1, 1], "factions": [0, 1, 2, 0], "fleets": [[], [2, 4, 8, 2, 4, 2], [], []]})
	var ai := AiCommander.new(sim, 1, 1, 1, 3)
	var home := sim.teams[0].station.pos
	for i in 60:
		ai.step(BattleSim.STEP)
		sim.step()
	var away := func() -> float:
		var d := 0.0
		var list := sim.warships(1).filter(func(u: Unit) -> bool: return u.group == 0)
		for u: Unit in list:
			d += u.pos.distance_to(home) / list.size()
		return d
	var before: float = away.call()
	sim.conjure(2, home + sim.teams[0].front * 700.0, PackedInt32Array([0, 0, 5, 0, 2]), 0.0)
	for i in 30 * 25:
		ai.step(BattleSim.STEP)
		sim.step()
		sim.events.clear()
	ok("Verbündeter kommt zu Hilfe", away.call() < before * 0.5 or sim.warships(2).is_empty())
	print("  Hilfe: Abstand der Verbündeten zu meiner Werft %d, vorher %d" % [away.call(), before])
	sim.dispose()


func _battle(sides: Array, g: int) -> void:
	var n := sides.size()
	var sim := BattleSim.new()
	var ally := sides.map(func(x: String) -> int: return int(x))
	var fleets := []
	var mods := []
	for t in n:   # derselbe Ausgleich wie im Menü
		fleets.append(BattleSim.reinforced(ally, t, [3, 4, 6, 2, 4, 2, 1, 1]))
		mods.append(BattleSim.helped(ally, t, {"ore": 900.0, "supply": 44}))
	sim.setup({"map": Catalog.MAPS[g % Catalog.MAPS.size()], "seed": 300 + g, "layout": 60 + g, "sides": ally, "mods": mods,
		"factions": range(n).map(func(i: int) -> int: return (i + g) % 3), "fleets": fleets, "domination": g % 4 == 3})
	var ai := range(n).map(func(t: int) -> AiCommander: return AiCommander.new(sim, t, g + t, 1, g + t * 7))
	var peak := 0
	var slow := 0.0
	var t0 := Time.get_ticks_usec()
	var log := ""
	var alive := n
	while sim.winner < 0 and sim.time < 2700:
		var s0 := Time.get_ticks_usec()
		for c: AiCommander in ai:
			c.step(BattleSim.STEP)
		sim.step()
		slow = maxf(slow, (Time.get_ticks_usec() - s0) / 1000.0)
		peak = maxi(peak, sim.units.size())
		sim.events.clear()
		var now := sim.teams.filter(func(ts: TeamState) -> bool: return ts.alive).size()
		if now < alive:
			alive = now
			log += "  %d übrig nach %.1f" % [now, sim.time / 60.0]
	print("%s %s  Sieger Seite %d  %.1f min  höchstens %d Einheiten  %.2f ms je Schritt (längster %.1f)%s  Planeten %s  verloren %s" % [",".join(sides), sim.map.title, sim.winner, sim.time / 60.0, peak,
		(Time.get_ticks_usec() - t0) / 1000.0 / sim.tick, slow, log, sim.teams.map(func(ts: TeamState) -> int: return ts.sectors), sim.teams.map(func(ts: TeamState) -> int: return ts.lost)])
	sim.dispose()
