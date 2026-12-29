extends SceneTree
## Rechnet die Galaxis ohne Bild durch: godot --headless --path . -s test/galaxy.gd -- stufe,wurf,tage,können [mehr davon]
## können: 0 der Spieler tut nichts, 1 er spielt wie die KI, 2 er spart beim Angriff

func _init() -> void:
	var bad := 0
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = PackedStringArray(["1,3,700,1", "2,8,500,0"])
	for a in args:
		var p := a.split(",")
		bad += run(int(p[0]), int(p[1]), int(p[2]), int(p[3]) if p.size() > 3 else 1)
	print("Galaxis: ", "alles gut" if bad == 0 else "%d Fehler" % bad)
	quit(bad)


func run(level: int, seed_: int, days: int, skill: int) -> int:
	var bad := 0
	var g := Galaxy.make(seed_ % 3, level, seed_)
	print("--- %s, Wurf %d, Können %d" % [Galaxy.LEVELS[level].title, seed_, skill])
	# Alles muss zusammenhängen.
	var seen := {0: true}
	var open := [0]
	while not open.is_empty():
		for n in g.worlds[open.pop_back()].lanes:
			if not seen.has(n):
				seen[n] = true
				open.append(n)
	if seen.size() != Galaxy.WORLDS:
		bad += 1
		print("FEHLER nur %d Systeme verbunden" % seen.size())
	var lanes := 0
	for w in g.worlds:
		lanes += w.lanes.size()
	print("  Routen %d, je Besitzer %s" % [lanes / 2, range(4).map(g.number)])
	var fights := 0
	var t0 := Time.get_ticks_msec()
	var slow := 0
	var think := 0.0
	for tick in days * 5:
		var t1 := Time.get_ticks_usec()
		g.step(0.2)
		slow = maxi(slow, Time.get_ticks_usec() - t1)
		if skill > 0 and g.day > think and g.number(0) > 0:
			think = g.day + 3.0
			g._think(0)
		while not g.clash.is_empty():
			fights += 1
			g.auto()
		for o: Array in g.offers.duplicate():
			g.treat(0, o[0], o[1])
		if tick % (days * 5 / 8) == 0 or g.won != 0:
			print("  Tag %4d: Systeme %s, Einnahmen %s, Erz %s, Flotte %s, Technik %s, Verträge %s %s %s, Handel %d, Kämpfe %d" % [g.day, range(4).map(g.number), range(3).map(func(o: int) -> int: return int(g.net(o))),
				range(3).map(func(o: int) -> int: return int(g.ore[o])), range(4).map(func(o: int) -> int: return int(g.might(o))), range(3).map(func(o: int) -> int: return Array(g.techs[o]).reduce(func(a: int, b: int) -> int: return a + b, 0)),
				g.pact(0, 1), g.pact(0, 2), g.pact(1, 2), g.routes.size(), fights])
		if g.won != 0:
			print("  %s am Tag %d" % ["SIEG" if g.won > 0 else "VERLOREN", g.day])
			break
	print("  langsamster Schritt %.1f ms, zusammen %.1f s" % [slow / 1000.0, (Time.get_ticks_msec() - t0) / 1000.0])
	# Speichern und Laden muss dasselbe ergeben.
	var h := Galaxy.unpack(bytes_to_var(var_to_bytes(g.pack())))
	if h == null or var_to_str(h.pack()) != var_to_str(g.pack()):
		bad += 1
		print("FEHLER Spielstand kommt anders zurück")
	else:
		g.won = 0
		h.won = 0
		for i in 100:
			for x: Galaxy in [g, h]:
				x.step(0.2)
				while not x.clash.is_empty():
					x.auto()
		if var_to_str(h.pack()) != var_to_str(g.pack()):
			bad += 1
			print("FEHLER nach dem Laden geht es anders weiter")
	return bad
