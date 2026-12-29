extends SceneTree
## Verteidigung gegen den Schwarm: Ein Ersatzspieler baut wie die KI und zieht seine Flotte immer dorthin, wo es brennt.
##   godot --headless --path . -s test/swarm.gd -- [Stufe] [Können des Spielers] [Fraktion] [Startwert] [Wellen] [Sekunden bis zur ersten]
## Zeigt je Welle Zeit, Flotten und Planeten. Schlägt fehl, wenn eine Regel nicht stimmt.

class Guard extends AiCommander:
	func _command() -> void:
		if order_t > 0.0:
			return
		order_t = 4.0
		var all := _main()
		if all.is_empty():
			return
		var mid := Vector2.ZERO
		for u in all:
			mid += u.pos / all.size()
		# Wo Tiere an einem Planeten sind, brennt es. Zwei Brände: Die Flotte teilt sich, wenn sie groß genug ist.
		var fires := []
		for cp in sim.points:
			if cp.dead:
				continue
			var n := 0.0
			for u in sim.warships(1):
				if u.pos.distance_to(cp.pos) < 1100.0 and u.seen_by(0):
					n += u.strength()
			if n > 0.0 or cp.owner == 1:
				fires.append([cp.pos.distance_to(mid) - n * 0.1, cp.pos + (mid - cp.pos).limit_length(cp.r + 60.0)])
		for u in sim.warships(1):
			if u.pos.distance_to(sim.teams[0].station.pos) < 1500.0:
				fires.append([-500.0, sim.teams[0].station.pos + sim.teams[0].front * 400.0])
				break
		fires.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		if fires.is_empty():
			sim.order_move(all, sim.system.off_sun(sim.teams[0].station.pos.lerp(sim.system.center, 0.75)), Formation.Type.RANKS)
		elif fires.size() == 1 or all.size() < 14:
			sim.order_move(all, fires[0][1], Formation.Type.RANKS)
		else:
			var one := all.filter(func(u: Unit) -> bool: return u.id % 5 > 1)
			var two := all.filter(func(u: Unit) -> bool: return u.id % 5 <= 1)
			for g: Array in [[one, 0], [two, 1]]:
				if not g[0].is_empty():
					sim.order_move(g[0], fires[g[1]][1], Formation.Type.RANKS)

	func _tricks() -> void:
		pass


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var arg := func(i: int, d: int) -> int: return int(a[i]) if a.size() > i else d
	var sim := BattleSim.new()
	sim.setup(Swarm.config(arg.call(2, 0), arg.call(0, 1), arg.call(3, 1), arg.call(4, 10), arg.call(5, 300)))
	var free := sim.points.filter(func(cp: ControlPoint) -> bool: return cp.owner != 0).size()
	if free > 0 or sim.points.size() != sim.cells.size() - 1:
		print("FEHLER: Am Anfang gehören nicht alle Planeten dem Spieler")
		quit(1)
		return
	var ai := Guard.new(sim, 0, 0, arg.call(1, 1), 5)
	var last := -1
	var lost := 0
	var t0 := Time.get_ticks_msec()
	var worst := 0
	while sim.winner < 0 and sim.time < 3600.0:
		ai.step(BattleSim.STEP)
		var t := Time.get_ticks_usec()
		sim.step()
		worst = maxi(worst, Time.get_ticks_usec() - t)
		for i in range(0, sim.events.size(), BattleSim.EV_STRIDE):
			if int(sim.events[i]) == BattleSim.Ev.EATEN:
				lost += 1
				print("      %s gefressen bei %d s" % [sim.cell_name(int(sim.events[i + 3])), sim.time])
		sim.events.clear()
		if sim.swarm.wave != last:
			last = sim.swarm.wave
			var worth := [0.0, 0.0]
			for t2 in 2:
				for u in sim.warships(t2):
					worth[t2] += u.strength()
			print("Welle %2d bei %4d s: Flotte %5d gegen %5d (%d Tiere), Planeten %d, befallen %d, gefressen %d, Rang %d, Erz %d +%d, Türme %d" % [last, sim.time, worth[0], worth[1], sim.team_units[1].size(),
				sim.teams[0].held - 1, sim.swarm.infested(sim), sim.swarm.eaten, sim.teams[0].rank, sim.teams[0].ore, sim.teams[0].income, sim.team_units[0].filter(func(u: Unit) -> bool: return u.def.role == ShipDef.Role.TOWER).size()])
	print("%s nach %d s, gefressen %d, abgeschossen %d, verloren %d, langsamster Schritt %.1f ms, Rechenzeit %.0f s" % ["SIEG" if sim.winner == 0 else ("NIEDERLAGE" if sim.winner == 1 else "OFFEN"), sim.time, sim.swarm.eaten, sim.teams[0].kills, sim.teams[0].lost, worst / 1000.0, (Time.get_ticks_msec() - t0) / 1000.0])
	var bad := lost != sim.swarm.eaten or sim.points.any(func(cp: ControlPoint) -> bool: return cp.dead and cp.owner >= 0) or sim.winner < 0
	sim.dispose()
	quit(1 if bad else 0)
