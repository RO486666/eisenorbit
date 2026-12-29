extends SceneTree
## Riesige Festung in der Heimatverteidigung: keine Obergrenze für Anlagen, und der Rechner hält mit.
##   godot --headless --path . -s test/fort.gd -- [Geschütze] [Minenfelder] [Sekunden]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var guns := int(a[0]) if a.size() > 0 else 600
	var mines := int(a[1]) if a.size() > 1 else 80
	var secs := float(a[2]) if a.size() > 2 else 60.0
	var sim := BattleSim.new()
	var cfg := Siege.setting(0, 2, 10, 5, false, 1)
	cfg.wide = true   # wie am PC
	sim.setup(cfg)
	var at := sim.teams[0].station.pos
	var built := [0, 0, 0]
	var t0 := Time.get_ticks_usec()
	for want: Array in [[ShipDef.Duty.GUN, guns, 112.0], [ShipDef.Duty.MINES, mines, 310.0], [ShipDef.Duty.OUTPOST, 7, 1510.0]]:
		var kinds := range(sim.teams[0].towers.size()).filter(func(i: int) -> bool: return sim.teams[0].towers[i].duty == want[0])
		var n := 0
		for i in 9000:   # Spirale um die Werft
			if n >= want[1]:
				break
			sim.teams[0].ore = 99999.0
			var p: Vector2 = at + Vector2.from_angle(i * 2.39996) * want[2] * 0.62 * sqrt(i + 8.0)
			if sim.build_tower(0, kinds[n % kinds.size()], p):
				n += 1
		built[0 if want[0] == ShipDef.Duty.GUN else 1 if want[0] == ShipDef.Duty.MINES else 2] = n
	print("Gebaut: %d Geschütze, %d Minenfelder, %d Vorposten in %d ms" % [built[0], built[1], built[2], (Time.get_ticks_usec() - t0) / 1000])
	for u: Unit in sim.team_units[0]:
		u.building = minf(u.building, 0.1)
	var steps := int(secs / BattleSim.STEP)
	var worst := 0
	t0 = Time.get_ticks_usec()
	for i in steps:
		var t := Time.get_ticks_usec()
		sim.step()
		worst = maxi(worst, Time.get_ticks_usec() - t)
		sim.events.clear()
	var mean := (Time.get_ticks_usec() - t0) / 1000.0 / steps
	print("Schritt im Mittel %.2f ms, längster %.1f ms, Tiere %d, Welle %d" % [mean, worst / 1000.0, sim.team_units[1].size(), sim.swarm.wave])
	var ok: bool = built[0] == guns and built[1] == mines and built[2] > 4
	print("Ende 0" if ok else "FEHLER: Es gibt noch eine Grenze")
	quit(0 if ok else 1)
