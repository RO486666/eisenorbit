extends Node
## Einfrieren und Auftauen: Der Stand muss sich nach dem Laden nicht vom Original unterscheiden
## und danach ohne Fehler weiterlaufen.
##   godot --headless --path . res://test/freeze.tscn

var bad := 0

func ok(what: String, yes: bool) -> void:
	print("%s  %s" % ["OK    " if yes else "FEHLER", what])
	bad += 0 if yes else 1


func _ready() -> void:
	for m in [0, 3, 7, 8, 1, -1, -2, -3]:
		var cfg := {"map": Catalog.MAPS[m], "layout": 77 + m, "seed": 5 + m, "level": 2, "factions": [m % 3, (m + 1) % 3], "title": "Test", "warp_in": true,
			"fleets": [PackedInt32Array([2, 3, 5, 1, 2, 1, 0, 0, 0, 0]), PackedInt32Array([2, 3, 5, 1, 2, 1, 0, 0, 0, 0])], "mods": [{"ore": 2500.0}, {"ore": 2500.0}]}
		if m == 1:   # vier Mannschaften in zwei Bündnissen
			cfg.sides = [0, 0, 1, 1]
			cfg.factions = [0, 1, 2, 0]
			cfg.names = ["Du", "A", "B", "C"]
			cfg.fleets = cfg.fleets + cfg.fleets
			cfg.mods = cfg.mods + cfg.mods
		if m < 0:   # Verteidigung gegen den Schwarm, mitten in der dritten Welle
			cfg = Swarm.config(0, 1, 2, 20, 30.0) if m == -1 else (Purge.setting(0, 1, 1, 2) if m == -2 else Siege.setting(0, 1, 20, 150.0, false, 3))
		seed(m + 3)   # die Gegner würfeln, der Test soll immer gleich laufen
		var sim := BattleSim.new()
		sim.setup(cfg)
		var ais := [AiCommander.new(sim, 0, 0, 2, 1), AiCommander.new(sim, 1, 1, 2, 2)]
		if m < 0:
			ais.resize(1)
		for t in range(2, sim.teams.size()):
			ais.append(AiCommander.new(sim, t, t, 2, t + 1))
		if m == -3:   # Heimatverteidigung mit Wällen und einem Stück Dyson-Sphäre
			ais = [preload("res://test/keeper.gd").new(sim, 0, 1, 2, 1)]
			ais[0].prepare()
			sim.teams[0].foreman = Foreman.new()   # Auto-Bau und Handel laufen mit
			sim.teams[0].foreman.on = true
			sim.teams[0].foreman.skip["tower_mines"] = true
			sim.teams[0].ore = 9000.0
		while sim.time < 200.0 and sim.winner < 0:
			for a in ais:
				a.step(BattleSim.STEP)
			sim.step()
			sim.events.clear()
			sim.fallen.clear()
			if m == -3 and sim.time > 175.0:   # Der Ersatzspieler gehört nicht zum Spiel, ab hier führt die normale KI.
				ok("Wälle stehen, Handel läuft", sim.swarm.walls.size() > 1 and sim.swarm.trade.gained > 0.0)
				var far := sim.warships(0)
				sim.order_mission(Mission.Kind.SECTORS, Mission.plan(sim, Mission.Kind.SECTORS, far.slice(0, 4), Siege.world(sim)))
				ais = [AiCommander.new(sim, 0, 0, 2, 1)]
				break
			if m == -1 and sim.swarm.wave == 3 and sim.swarm.eggs.size() > 0:   # Asteroiden sind unterwegs
				break
		if m == -1:
			ok("Asteroiden fliegen noch", sim.swarm.eggs.size() > 0)
		# Daueraufträge gehören zum Stand: Sperrkreis um die eigene Werft und ein begleitetes Schiff.
		var list := sim.warships(0)
		list.sort_custom(func(a: Unit, b: Unit) -> bool: return a.def.cost / a.def.count > b.def.cost / b.def.count)   # vorn die Großen, die halten einen Sperrkreis
		if list.size() > 5:
			var half: Array[Unit] = list.slice(0, list.size() / 2)
			var rest: Array[Unit] = list.slice(list.size() / 2)
			sim.order_mission(Mission.Kind.RING, Mission.plan(sim, Mission.Kind.RING, half, sim.teams[0].station.pos))
			for u in half:
				sim._place(u, u.goal, u.goal_rot)
			sim.order_mission(Mission.Kind.GUARD, Mission.plan(sim, Mission.Kind.GUARD, rest, half[0].pos, NAN, [half[0]] as Array[Unit]), [half[0]] as Array[Unit])
			for k in 25:
				sim.step()
			sim.events.clear()
			sim.fallen.clear()
			ok("zwei Daueraufträge laufen", sim.missions.size() >= 2 and sim.missions.any(func(m2: Mission) -> bool: return m2.firm))
		var state := {"sim": sim, "ais": ais, "cfg": cfg}
		var t0 := Time.get_ticks_usec()
		ok("%s: gespeichert" % cfg.map.title, Snapshot.save(state, {"title": "Test", "time": sim.time}))
		var t1 := Time.get_ticks_usec()
		var size := FileAccess.open(Snapshot.FILE, FileAccess.READ).get_length()
		ok("Kopf lesbar", absf(Snapshot.peek().time - sim.time) < 0.01)
		var t2 := Time.get_ticks_usec()
		var back := Snapshot.take()
		var t3 := Time.get_ticks_usec()
		print("        %d Schiffe, %d Schüsse, %d kB, schreiben %.1f ms, lesen %.1f ms" % [sim.units.size(), sim.shot_n, size / 1024, (t1 - t0) / 1000.0, (t3 - t2) / 1000.0])
		ok("geladen", not back.is_empty())
		ok("Datei danach weg", Snapshot.peek().is_empty())
		if back.is_empty():
			continue
		var one := var_to_bytes(Snapshot.Freezer.new().run(state))
		var two := var_to_bytes(Snapshot.Freezer.new().run(back))
		ok("bitgleich zum Original", one == two)
		var s2: BattleSim = back.sim
		ok("Verweise zeigen ins neue Gefecht", s2 != sim and back.ais[0].sim == s2 and s2.teams[0].station == s2.team_units[0].filter(func(u: Unit) -> bool: return u.def.role == ShipDef.Role.STATION or (m == -2 and s2.swarm.base == null and u.def.mega))[0] and s2.units.all(func(u: Unit) -> bool: return s2.by_id.get(u.id) == u))
		ok("Baupläne sind dieselben", range(s2.units.size()).all(func(i: int) -> bool: return s2.units[i].def == sim.units[i].def))
		# Beide laufen mit gleichem Zufall weiter und müssen gleich ausgehen.
		var ends := []
		for run: Dictionary in [state, back]:
			var s: BattleSim = run.sim
			seed(1)
			var until := s.time + 40.0
			while s.time < until and s.winner < 0:
				for a in run.ais:
					a.step(BattleSim.STEP)
				s.step()
				s.events.clear()
				s.fallen.clear()
			ends.append([s.units.size(), s.teams[0].kills, s.teams[1].kills, s.teams[0].ore, s.teams[1].ore, s.points.map(func(c: ControlPoint) -> int: return c.owner)])
		ok("40 Sekunden später immer noch gleich", ends[0] == ends[1])
		if ends[0] != ends[1]:
			print(ends)
		sim.dispose()
		s2.dispose()
	var f := FileAccess.open(Snapshot.FILE, FileAccess.WRITE)
	f.store_string("kaputt")
	f.close()
	ok("kaputte Datei schadet nicht", Snapshot.peek().is_empty() and Snapshot.take().is_empty())
	print("Einfrieren: %s" % ("alles gut" if bad == 0 else "%d Fehler" % bad))
	get_tree().quit(1 if bad > 0 else 0)
