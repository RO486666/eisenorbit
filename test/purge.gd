extends SceneTree
## Säuberung: Ein Ersatzspieler erkundet, baut die Werft auf und räumt dann Planet für Planet ab.
##   godot --headless --path . -s test/purge.gd -- [Stufe] [Größe] [Können] [Fraktion] [Startwert]
## Zeigt je Minute den Stand. Schlägt fehl, wenn eine Regel nicht stimmt.

const Cleaner := preload("res://test/cleaner.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var arg := func(i: int, d: int) -> int: return int(a[i]) if a.size() > i else d
	var bad := 0
	var sim := BattleSim.new()
	sim.setup(Purge.setting(arg.call(3, 0), arg.call(0, 1), arg.call(1, 0), arg.call(4, 1)))
	var p := sim.swarm as Purge
	var known := sim.points.filter(func(cp: ControlPoint) -> bool: return sim.fog.knows(sim, cp.cell)).size()
	print("%s: %d Welten, %d befallen, %d Tiere, %d Lauernde, %d Funde, Stationen %s, nächste Welt %d weit" % [sim.map.title, sim.points.size() + 1, sim.points.filter(func(cp: ControlPoint) -> bool: return cp.owner == 1).size() + 1, sim.team_units[1].size(), p.lurks.size(), p.finds.size(),
		sim.points.filter(func(cp: ControlPoint) -> bool: return cp.site).map(func(cp: ControlPoint) -> int: return int(cp.pos.distance_to(p.start))), sim.points.map(func(cp: ControlPoint) -> int: return int(cp.pos.distance_to(p.start))).min()])
	if known > 0 or sim.home[0] >= 0 or sim.teams[0].station != p.mother:
		print("FEHLER: Am Anfang darf nichts bekannt sein und keine Werft stehen (%d)" % known)
		bad += 1
	var ai := Cleaner.new(sim, 0, 0, arg.call(2, 1), 5)
	var minute := -1
	var t0 := Time.get_ticks_msec()
	var worst := 0
	var low := 1.0   # schlechtester Stand des Mutterschiffs
	while sim.winner < 0 and sim.time < 4800.0:
		ai.step(BattleSim.STEP)
		var t := Time.get_ticks_usec()
		sim.step()
		worst = maxi(worst, Time.get_ticks_usec() - t)
		for i in range(0, sim.events.size(), BattleSim.EV_STRIDE):
			var k := int(sim.events[i])
			var e := sim.events.slice(i, i + BattleSim.EV_STRIDE)
			if k == BattleSim.Ev.BASE:
				print("      Werft %s bei %d s" % ["steht" if e[3] > 0 else "VERLOREN", sim.time])
			elif k == BattleSim.Ev.AMBUSH:
				print("      Hinterhalt von %d bei %d s" % [e[3], sim.time])
			elif k == BattleSim.Ev.FIND and e[3] >= 0:
				print("      Fund: %s (%d) bei %d s" % [Purge.Find.keys()[int(e[3])], e[4], sim.time])
		if p.mother.alive:
			low = minf(low, p.mother.hull / p.mother.hull_max)
		sim.events.clear()
		sim.fallen.clear()
		if int(sim.time / 60.0) != minute:
			minute = int(sim.time / 60.0)
			if minute % 2 == 0:
				var worth := [0.0, 0.0]
				for k in 2:
					for u in sim.warships(k):
						worth[k] += u.strength()
				print("%2d min: Flotte %5d gegen %5d (%d Tiere, %d Sporen), eigene Welten %d, befallen %d (bekannt %d), Mutterschiff %s, Rang %d, Erz %d +%d | %s" % [minute, worth[0], worth[1], sim.team_units[1].size(), p.spores.size(),
					sim.points.filter(func(cp: ControlPoint) -> bool: return cp.owner == 0).size(), p.sick, sim.points.filter(func(cp: ControlPoint) -> bool: return sim.fog.owner(sim, cp.cell) == 1).size(),
					"%d %%" % (100.0 * p.mother.hull / p.mother.hull_max) if p.mother.alive else "weg", sim.teams[0].rank, sim.teams[0].ore, sim.teams[0].income, p.task(sim)])
	print("%s nach %d s, Mutterschiff mindestens %d %%, abgeschossen %d, verloren %d, langsamster Schritt %.1f ms, Rechenzeit %.0f s" % [["SIEG", "NIEDERLAGE"][sim.winner] if sim.winner >= 0 else "KEIN ENDE", sim.time, low * 100.0, sim.teams[0].kills, sim.teams[0].lost, worst / 1000.0, (Time.get_ticks_msec() - t0) / 1000.0])
	sim.dispose()
	quit(1 if bad > 0 else 0)
