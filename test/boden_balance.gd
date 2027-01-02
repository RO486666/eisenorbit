extends Node
## Gefecht mit Boden, KI gegen KI: Gewinnt der Angreifer trotz weniger Planeten etwa jedes zweite Mal?
##   godot --headless --path . res://test/boden_balance.tscn -- <Lage 0 oder 1> <System 0 bis 5> [Stufe] [Startflotte] [Startwert] [Flotte du %] [Flotte Gegner %]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var role := int(a[0])
	var s := App.settings
	s.merge({"ground": true, "field": Catalog.GROUND[int(a[1])].id, "role": role, "foe": 0, "level": int(a[2]) if a.size() > 2 else 1, "fleet": int(a[3]) if a.size() > 3 else 2}, true)
	var say := ""
	for n in [int(a[4]) if a.size() > 4 else 0]:
		Menu.dice = 500 + n * 77 + int(a[1]) * 13
		var cfg := Menu.make_config()
		cfg.seed = 5 + n
		cfg.warp_in = false
		for t in 2:   # Andere Stärken ausprobieren, ohne das Menü zu ändern
			if a.size() > 5 + t:
				var ships := PackedInt32Array()
				for k: int in Menu.FLEETS[s.fleet][1]:
					ships.append(roundi(k * int(a[5 + t]) / 100.0))
				cfg.fleets[t] = ships
		var sim := BattleSim.new()
		sim.setup(cfg)
		var ai := [AiCommander.new(sim, 0, n % 3, 1, n), AiCommander.new(sim, 1, (n + 1) % 3, cfg.level, n + 40)]
		if sim.camp != null:   # Die Bauschiffe schickt sonst der Spieler.
			var free := sim.points.filter(func(p: ControlPoint) -> bool: return sim.camp.problem(sim, p) == "")
			free.sort_custom(func(x: ControlPoint, y: ControlPoint) -> bool: return x.pos.distance_to(sim.camp.mother.pos) < y.pos.distance_to(sim.camp.mother.pos))
			var crew: Array[Unit] = []
			crew.assign(sim.team_units[0].filter(func(u: Unit) -> bool: return u.def == sim.teams[0].fleet.builder))
			sim.order_move(crew, free[0].pos, Formation.Type.RANKS)
		while sim.winner < 0 and sim.time < 1500 and Time.get_ticks_msec() < 60000:
			for c: AiCommander in ai:
				c.step(BattleSim.STEP)
			sim.step()
			sim.events.clear()
		say += "  %s %.0f min, Planeten %d:%d" % ["offen" if sim.winner < 0 else ["DU", "FEIND"][sim.winner], sim.time / 60.0, sim.teams[0].held, sim.teams[1].held]
		sim.dispose()
	print("Lage %d, %s:%s" % [role, s.field, say])
	get_tree().quit()
