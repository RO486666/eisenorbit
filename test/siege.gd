extends SceneTree
## Heimatverteidigung: Ein Ersatzspieler baut Bergwerke, Geschütze, Ionenwälle und die Dyson-Sphäre und hält seine Flotte dahinter.
##   godot --headless --path . -s test/siege.gd -- [Stufe] [Können] [Fraktion] [Startwert] [Wellen] [Sekunden bis zur ersten] [1 = von allen Seiten] [1 = ohne Wälle]
## Zeigt je Welle Zeit, Flotten und Heimatwelt. Schlägt fehl, wenn eine Regel nicht stimmt.

const Keeper := preload("res://test/keeper.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var arg := func(i: int, d: int) -> int: return int(a[i]) if a.size() > i else d
	var sim := BattleSim.new()
	sim.setup(Siege.setting(arg.call(2, 0), arg.call(0, 1), arg.call(4, 10), arg.call(5, 300), arg.call(6, 0) == 1, arg.call(3, 1)))
	var sg: Siege = sim.swarm
	var at := Siege.world(sim)
	var bad := PackedStringArray()
	if sim.points.size() > 2 or not Rect2(Vector2.ZERO, sim.size).grow(-Siege.PLANET).has_point(at):
		bad.append("System falsch gebaut: %d Planeten, Heimatwelt bei %s" % [sim.points.size() + 1, at])
	print("Größe %s, Heimat %s, Richtung %.2f, Sonne %s, Planeten %d, Erz %d" % [sim.size, at, sg.side, sim.system.suns[0][0], sim.points.size(), sim.rocks.size()])
	var ai := Keeper.new(sim, 0, 1, arg.call(1, 2), 5)
	sim.teams[0].income_factor = 1.0
	if OS.get_environment("REICH") != "":   # wie viele Schiffe hält der Rechner aus?
		sim.teams[0].income_factor = OS.get_environment("REICH").to_float()
		sim.teams[0].levels[Catalog.Up.COMMAND] = 19
		sim.teams[0].levels[Catalog.Up.YARD] = 4
	if OS.get_environment("DRUCK") != "":
		Siege.push = OS.get_environment("DRUCK").to_float()
	ai.bare = arg.call(7, 0) == 1
	ai.prepare()
	var last := -1
	var t0 := Time.get_ticks_msec()
	var worst := 0
	var zaps := 0
	var falls := 0
	var lances := 0
	var cap := OS.get_environment("SEK").to_float()
	while sim.winner < 0 and sim.time < (cap if cap > 0.0 else 3600.0):
		ai.step(BattleSim.STEP)
		var t := Time.get_ticks_usec()
		sim.step()
		worst = maxi(worst, Time.get_ticks_usec() - t)
		for i in range(0, sim.events.size(), BattleSim.EV_STRIDE):
			match int(sim.events[i]):
				BattleSim.Ev.ZAP: zaps += 1
				BattleSim.Ev.WALL: falls += 1 if sim.events[i + 4] == 0.0 else 0
				BattleSim.Ev.LANCE: lances += 1
		sim.events.clear()
		if sg.wave != last:
			last = sg.wave
			var worth := [0.0, 0.0]
			for t2 in 2:
				for u in sim.warships(t2):
					worth[t2] += u.strength()
			var n := [0, 0, 0, 0, 0, 0]
			for u: Unit in sim.team_units[0]:
				if u.def.role == ShipDef.Role.TOWER:
					n[u.def.duty] += 1
			print("Welle %2d bei %4d s: Flotte %5d gegen %5d (%d Tiere), Heimat %d %%, Rang %d, Erz %d +%d, Limit %d/%d, Geschütze %d, Minen %d, Bergwerke %d, Pfeiler %d (%d Wälle), Dyson %d, gegrillt %d, Pfeiler aus %d, Lanze %d" % [last, sim.time, worth[0], worth[1],
				sim.team_units[1].size(), sg.life * 100.0, sim.teams[0].rank, sim.teams[0].ore, sim.teams[0].income, sim.supply(0), sim.teams[0].supply_max, n[0], sim.fields.size(), n[3], n[4], sg.walls.size(), n[5], zaps, falls, lances])
	for u: Unit in sim.team_units[1]:
		if u.def.role != ShipDef.Role.STATION and (is_nan(u.pos.x) or not sim.bounds.grow(5.0).has_point(u.pos)):
			bad.append("Tier außerhalb der Karte")
			break
	print("%s nach %d s in Welle %d, Heimatwelt %d %%, Werft %d %%, langsamster Schritt %.1f ms, Mittel %.2f ms, %d Einheiten" % ["Gewonnen" if sim.winner == 0 else ("Verloren" if sim.winner == 1 else "Offen"), sim.time, sg.wave, sg.life * 100.0,
		sim.teams[0].station.hull / sim.teams[0].station.hull_max * 100.0, worst / 1000.0, (Time.get_ticks_msec() - t0) / float(sim.tick), sim.units.size()])
	for b in bad:
		print("FEHLER: ", b)
	quit(1 if not bad.is_empty() else 0)
