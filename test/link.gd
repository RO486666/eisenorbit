extends Node
## Multiplayer ohne Netz: Zwei Gefechte im selben Programm, eins ist der Gastgeber, eins rechnet mit.
## Das zweite bekommt absichtlich kleine Fehler, so als käme es von einem anderen Prozessor.
##   godot --headless --path . res://test/link.tscn [-- sekunden=120 humans=2]

var bad := 0

func ok(what: String, yes: bool) -> void:
	print("%s  %s" % ["OK    " if yes else "FEHLER", what])
	bad += 0 if yes else 1


func _arg(key: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.get_slice("=", 1)
	return other


func _ready() -> void:
	for wrong: float in [0.0, 1.0] if _arg("fehler", "") == "" else [_arg("fehler", "").to_float()]:
		run(wrong, _arg("sekunden", "150").to_float())
	print("Ende %d" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func run(wrong: float, seconds: float) -> void:
	print("--- %s" % ("gleiche Geräte" if wrong == 0.0 else "verschiedene Prozessoren"))
	var cfg := {"map": Catalog.MAPS[1], "layout": 91, "seed": 7, "warp_in": true, "factions": [0, 1, 2, 0], "sides": [0, 1, 0, 1], "names": ["A", "B", "C", "D"], "humans": 2, "wide": false,
		"fleets": [PackedInt32Array([2, 3, 5, 1, 2, 1, 0, 0, 0, 0]), PackedInt32Array([2, 3, 5, 1, 2, 1, 0, 0, 0, 0]), PackedInt32Array([2, 3, 5, 1, 2, 1, 0, 0, 0, 0]), PackedInt32Array([2, 3, 5, 1, 2, 1, 0, 0, 0, 0])],
		"mods": [{"ore": 2500.0}, {"ore": 2500.0}, {"ore": 2500.0}, {"ore": 2500.0}]}
	var h := BattleSim.new()
	h.setup(cfg)
	var a := Link.new()
	a.sim = h
	h.link = a
	var wire: Array = []
	a.send = func(p: Array) -> void: wire.append(var_to_bytes(p))
	a.lag = func() -> int: return h.tick
	var pic := var_to_bytes(a.picture(cfg))
	var t0 := Time.get_ticks_usec()
	var b := Link.new()
	var got := b.build(bytes_to_var(pic), 1)
	print("Bild %d kB, Aufbau %d ms" % [pic.size() / 1024, (Time.get_ticks_usec() - t0) / 1000])
	var g := b.sim
	ok("Einstellungen kommen an", got.names == cfg.names and got.map != null and g.me == 1 and g.eye == 1)
	ok("Schiffe kommen an", g.units.size() == h.units.size() and g.points.size() == h.points.size())
	var back: Array = []
	b.send = func(c: Array) -> void: back.append(var_to_bytes(c))
	var ais := [AiCommander.new(h, 0, 0, 2, 1), AiCommander.new(h, 2, 1, 2, 2), AiCommander.new(h, 3, 2, 2, 3)]
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var bytes := 0
	var most := 0
	var cost := 0
	var pay := 0
	var apart := 0.0
	var lost := 0
	var far := 0.0
	var checks := 0
	while h.time < seconds and h.winner < 0:
		for x in ais:
			x.step(BattleSim.STEP)
		h.step()
		t0 = Time.get_ticks_usec()
		a.after()
		cost += Time.get_ticks_usec() - t0
		h.events.clear()
		h.fallen.clear()
		var raw: PackedByteArray = wire.pop_back()
		bytes += raw.size()
		most = maxi(most, raw.size())
		b.inbox.append(bytes_to_var(raw))
		b.before()
		g.step()
		t0 = Time.get_ticks_usec()
		b.after()
		pay += Time.get_ticks_usec() - t0
		g.events.clear()
		g.fallen.clear()
		if wrong > 0.0:
			for u in g.units:   # jeder Schritt ein bisschen daneben
				u.pos += Vector2(dice.randf_range(-0.02, 0.02), dice.randf_range(-0.02, 0.02))
			dice.randf()
			g.rng.randf()
		if h.tick % 30 == 0:
			checks += 1
			var there := {}
			for u in g.units:
				if u.alive:
					there[b.mirror.ids.get(u, -1)] = u
			for u in h.units:
				if not u.alive:
					continue
				var o: Unit = there.get(a.mirror.ids.get(u, -2))
				if o == null:
					lost += 1
					if lost < 6:
						print("fehlt bei %d: %s Mannschaft %d nr %s warp %.1f heim %s" % [h.tick, u.def.id, u.team, a.mirror.ids.get(u, -2), u.warp, u.home])
				else:
					var d := o.pos.distance_to(u.pos)
					apart = maxf(apart, d)
					far += 1.0 if d > 40.0 else 0.0
			lost += absi(there.size() - h.units.filter(func(u: Unit) -> bool: return u.alive).size())
		# Mannschaft 1 spielt am zweiten Gerät.
		if h.tick % 60 == 0:
			var mine := g.warships(1)
			if not mine.is_empty():
				var list: Array[Unit] = [mine[dice.randi() % mine.size()], mine[dice.randi() % mine.size()]]
				g.tell(&"order_move", [list, Vector2(dice.randf_range(500, g.size.x - 500), dice.randf_range(500, g.size.y - 500)), Formation.Type.RANKS])
			g.tell(&"build", [1, dice.randi() % 3])
			g.tell(&"build_tower", [1, 0, g.teams[1].station.pos + Vector2.from_angle(dice.randf() * TAU) * 620.0])
			for i in g.teams[1].pool.size():
				if g.teams[1].pool[i] > 0:
					g.tell(&"deploy", [1, PackedInt32Array([i]), g.teams[1].station.pos + Vector2.from_angle(dice.randf() * TAU) * 800.0])
			if h.tick % 600 == 0:
				var foe: Array = g.foes[1].filter(func(u: Unit) -> bool: return u.shown())
				if not foe.is_empty() and not mine.is_empty():
					g.tell(&"order_attack", [mine, foe[0]])
					g.tell(&"order_mission", [Mission.Kind.RING, Mission.plan(g, Mission.Kind.RING, mine, g.teams[1].station.pos)])
			g.tell(&"build", [0, 0])   # fremde Mannschaft: Das muss beim Gastgeber für Mannschaft 1 zählen.
		for c: PackedByteArray in back:
			a.order(1, bytes_to_var(c))
		back.clear()
	var n := h.tick
	print("%d Schritte, %d Schiffe, je Schritt %d Byte (größtes Paket %d kB), %.0f kB/s, packen %.2f ms, abgleichen %.2f ms" % [n, h.units.size(), bytes / n, most / 1024, bytes / float(n) * 30.0 / 1024.0, cost / 1000.0 / n, pay / 1000.0 / n])
	print("weiteste Abweichung %.2f, über 40: %d, falsche Schiffe: %d" % [apart, far, lost])
	ok("Mannschaft 1 hat gebaut", h.teams[1].built > 0 or h.team_units[1].any(func(u: Unit) -> bool: return u.def.role == ShipDef.Role.TOWER))
	ok("Keine falschen Schiffe", lost == 0)
	ok("Schiffe stehen am selben Ort", apart < 400.0 and far <= checks * 0.5)
	ok("Planeten und Erz stimmen", range(h.points.size()).all(func(i: int) -> bool: return h.points[i].owner == g.points[i].owner) and absf(h.teams[1].ore - g.teams[1].ore) < 60.0)
	h.dispose()
	g.dispose()
