extends SceneTree
## Module der Schiffe: Jedes tut, was es verspricht. godot --headless --path . -s res://test/modules.gd

var bad := 0


func ok(name: String, cond: bool) -> void:
	print("  ok   " if cond else "  FEHLER ", name)
	bad += 0 if cond else 1


func _initialize() -> void:
	for f in 3:
		for d: ShipDef in Catalog.fleet(f).ships:
			for m in d.modules:
				ok("%s hat %s" % [d.title, m.title], m != null and m.id != "" and m.title != "" and m.hint != "" and (m.cooldown > 0.0 or m.kind == ModuleDef.Kind.HANGAR))
	burner()
	probe()
	barrage()
	salvo()
	tractor()
	shield()
	cover()
	mend()
	hangar()
	strike()
	jump()
	switch_off()
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)


## Ein leeres System, in dem niemand von selbst etwas tut.
func field(faction := 0) -> BattleSim:
	var sim := BattleSim.new()
	sim.setup({"map": Catalog.map("helion"), "seed": 5, "layout": 5, "first_wave": 9.0, "factions": [faction, 0], "fleets": [[0], [0]]})
	for t in sim.teams:
		t.auto = false
		t.wit = 0.0   # keine Automatik
		t.ore = 0.0
	for i in 5:
		sim.step()
	return sim


## Freier Platz fern von allem.
func spot(sim: BattleSim) -> Vector2:
	for k in 4000:
		var p := sim.bounds.position + sim.bounds.size * Vector2(fposmod(k * 0.6180339, 1.0), fposmod(k * 0.3819, 1.0))
		if sim.zone_at(p) != 0 or not sim.bounds.grow(-900).has_point(p):
			continue
		var free := true
		for cp in sim.points:
			free = free and cp.pos.distance_to(p) > 1300.0
		for t in sim.teams:
			free = free and t.station.pos.distance_to(p) > 2200.0
		for s: Array in sim.system.suns:
			free = free and p.distance_to(s[0]) > s[1] + 900.0
		if free:
			return p
	return Vector2.ZERO


func ship(sim: BattleSim, id: String, team: int, p: Vector2, rot := 0.0) -> Unit:
	for d in sim.teams[team].ships:
		if d.id == id:
			var u := sim._add(d, team, p, rot)
			u.goal = p
			u.order = Unit.Order.HOLD
			return u
	push_error("Schiff fehlt: " + id)
	return null


func slot(u: Unit, id: String) -> int:
	for i in u.def.modules.size():
		if u.def.modules[i].id == id:
			return i
	return -1


func run(sim: BattleSim, s: float) -> void:
	for i in roundi(s / BattleSim.STEP):
		sim.step()


func burner() -> void:
	var way := []
	for on in 2:
		var sim := field()
		var p := spot(sim)
		var u := ship(sim, "fighter", 0, p)
		sim.order_move([u] as Array[Unit], p + Vector2(4500, 0), Formation.Type.LINE)
		if on == 1:
			ok("Nachbrenner zündet", Modules.fire(sim, u, slot(u, "burner")))
			ok("Nachbrenner lädt danach", Modules.problem(sim, u, 0) != "" and not Modules.fire(sim, u, 0))
		run(sim, 3.5)
		way.append(u.pos.distance_to(p))
	ok("Nachbrenner macht schneller (%d statt %d)" % [way[1], way[0]], way[1] > way[0] * 1.4)


func probe() -> void:
	var sim := field()
	var p := spot(sim)
	var u := ship(sim, "corvette", 0, p)
	var at := p + Vector2(0, -1900 if p.y > 0 else 1900)
	var foe := ship(sim, "frigate", 1, at)
	run(sim, 0.7)
	ok("Vor der Sonde ist der Gegner unsichtbar", not foe.seen_by(0) and not sim.lit(0, at))
	ok("Sonde fliegt nicht beliebig weit", not Modules.fire(sim, u, 0, p + Vector2(4000, 0)))
	ok("Sonde startet", Modules.fire(sim, u, 0, at))
	run(sim, 2.4)
	ok("Sonde deckt auf", foe.seen_by(0) and sim.lit(0, at))
	run(sim, 34.0)
	ok("Sonde erlischt", not foe.seen_by(0) and sim.probes.is_empty())


func duel(id: String, module: String, secs: float, foe_id := "cruiser", gap := 260.0, faction := 0) -> Array:
	var hurt := []
	for on in 2:
		var sim := field(faction)
		var p := spot(sim)
		var u := ship(sim, id, 0, p)
		var foe := ship(sim, foe_id, 1, p + Vector2(gap, 0), PI)
		foe.hull = 90000.0
		foe.hull_max = 90000.0
		run(sim, 1.0)
		sim.teams[0].damage = 0.0
		if on == 1:
			ok("%s: %s geht los" % [u.def.title, module], Modules.fire(sim, u, slot(u, module)))
		run(sim, secs)
		hurt.append(sim.teams[0].damage)
	return hurt


func barrage() -> void:
	for s: Array in [["frigate", "barrage"], ["battleship", "broadside"]]:
		var h := duel(s[0], s[1], 6.0)
		ok("%s macht mehr Schaden (%d statt %d)" % [s[1], h[1], h[0]], h[1] > h[0] * 1.3)


func salvo() -> void:
	var h := duel("missile", "salvo", 5.0, "cruiser", 420.0)
	ok("Raketensalve macht mehr Schaden (%d statt %d)" % [h[1], h[0]], h[1] > h[0] * 1.5)
	var sim := field()
	var u := ship(sim, "missile", 0, spot(sim))
	run(sim, 0.5)
	ok("Raketensalve braucht ein Ziel", Modules.problem(sim, u, 0) != "")


func tractor() -> void:
	var way := []
	for on in 2:
		var sim := field()
		var p := spot(sim)
		var u := ship(sim, "destroyer", 0, p)
		var foe := ship(sim, "frigate", 1, p + Vector2(300, 0))
		foe.hull = 90000.0
		run(sim, 0.7)
		sim.order_move([foe] as Array[Unit], p + Vector2(2500, 0), Formation.Type.LINE)
		if on == 1:
			ok("Traktorstrahl greift", Modules.fire(sim, u, 0) and u.grip == foe)
		run(sim, 4.5)
		way.append(foe.pos.x - p.x - 300.0)
	ok("Traktorstrahl hält fest (%d statt %d)" % [way[1], way[0]], way[1] < way[0] * 0.35)
	var sim := field()
	var p := spot(sim)
	var u := ship(sim, "destroyer", 0, p)
	ship(sim, "battleship", 1, p + Vector2(300, 0))
	run(sim, 0.7)
	ok("Traktorstrahl hält keine großen Schiffe", not Modules.fire(sim, u, 0))


func shield() -> void:
	var sim := field()
	var p := spot(sim)
	var u := ship(sim, "cruiser", 0, p)
	var o := ship(sim, "frigate", 0, p + Vector2(0, 200))
	var far := ship(sim, "frigate", 0, p + Vector2(0, 700))
	for x: Unit in [u, o, far]:
		x.shield = 0.0
		x.shield_wait = 9.0
	Modules.fire(sim, u, slot(u, "boost_shield"))
	ok("Schildschub lädt sich und Nachbarn", is_equal_approx(u.shield, u.shield_max * 0.4) and is_equal_approx(o.shield, o.shield_max * 0.4) and far.shield == 0.0)


func cover() -> void:
	var sim := field(0)
	var p := spot(sim)
	var u := ship(sim, "special", 0, p)
	var o := ship(sim, "frigate", 0, p + Vector2(0, 200))
	Modules.fire(sim, u, 0)
	run(sim, 0.5)
	var full := o.hull + o.shield
	sim._damage(o, 100.0, 1, Vector2.INF)
	ok("Schutzkuppel hält fast die Hälfte ab (%d)" % (full - o.hull - o.shield), full - o.hull - o.shield < 58.0)
	run(sim, 7.0)
	full = o.hull + o.shield
	o.rot = -PI * 0.25   # Treffer in die Flanke, der Bug hält mehr aus
	sim._damage(o, 100.0, 1, Vector2.INF)
	ok("Schutzkuppel endet (%d)" % (full - o.hull - o.shield), full - o.hull - o.shield > 95.0)


func mend() -> void:
	var sim := field()
	var p := spot(sim)
	var u := ship(sim, "carrier", 0, p)
	var o := ship(sim, "cruiser", 0, p + Vector2(0, 380))
	o.hull = o.hull_max * 0.3
	Modules.fire(sim, u, slot(u, "mend"))
	run(sim, 9.0)
	ok("Reparaturdrohnen flicken (%d %%)" % (o.hull / o.hull_max * 100), o.hull > o.hull_max * 0.48)


func hangar() -> void:
	for s: Array in [["cruiser", 3], ["battleship", 6], ["carrier", 9], ["dreadnought", 6]]:
		var sim := field()
		var u := ship(sim, s[0], 0, spot(sim))
		var i := slot(u, "hangar")
		run(sim, 1.0)
		ok("%s: ohne Befehl bleiben die Jäger drin" % u.def.title, u.wing_n == 0 and u.bay == s[1])
		Modules.fire(sim, u, i)
		run(sim, 2.5)
		ok("%s: %d Jäger starten" % [u.def.title, s[1]], u.wing_n == s[1] and u.bay == 0)
		var lost := sim.teams[0].lost
		run(sim, 24.0)
		ok("%s: Jäger kommen heim (%d draußen, %d bereit)" % [u.def.title, u.wing_n, u.bay], u.wing_n == 0 and u.bay > 0 and sim.teams[0].lost == lost)
		run(sim, 14.0)
		ok("%s: alle wieder startklar" % u.def.title, u.bay == s[1])
		Modules.fire(sim, u, i)
		run(sim, 2.5)
		Modules.fire(sim, u, i)
		run(sim, 8.0)
		ok("%s: Zurückrufen klappt" % u.def.title, u.wing_n == 0)
	var sim := field()
	var p := spot(sim)
	var u := ship(sim, "cruiser", 0, p)
	Modules.fire(sim, u, 1)
	run(sim, 1.0)
	for o: Unit in sim.team_units[0].duplicate():
		if o.home == u:
			sim._kill(o, 1)
	run(sim, 0.2)
	ok("Verlorene Jäger fehlen im Hangar", u.wing_n == 0 and u.bay == 0 and sim.teams[0].lost == 0)
	run(sim, 11.0)
	ok("Verlorene Jäger werden nachgebaut", u.bay == 3)
	Modules.fire(sim, u, 1)
	run(sim, 1.0)
	var next := ship(sim, "carrier", 0, p + Vector2(0, 500))
	sim._kill(u, 1)
	run(sim, 0.2)
	ok("Verwaiste Jäger finden ein neues Mutterschiff", next.wing_n == 3)
	sim._kill(next, 1)
	run(sim, 0.2)
	ok("Ohne Mutterschiff gehören sie zur Flotte", sim.warships(0).filter(func(o: Unit) -> bool: return o.def.id == "fighter" and o.home == null and o.pos.distance_to(p) < 900.0).size() == 3)


func strike() -> void:
	var sim := field()
	var p := spot(sim)
	var u := ship(sim, "dreadnought", 0, p)
	var foe := ship(sim, "battleship", 1, p + Vector2(0, 1500 if p.y < 0 else -1500))
	run(sim, 0.5)
	var full := foe.hull + foe.shield
	ok("Orbitalschlag startet", Modules.fire(sim, u, 0, foe.pos))
	run(sim, 4.0)
	ok("Orbitalschlag trifft (%d von %d)" % [full - foe.hull - foe.shield, full], full - foe.hull - foe.shield > 900.0 and sim.strikes.is_empty())


func jump() -> void:
	for s: Array in [["dreadnought", "leap", 2000.0, 0], ["special", "blink", 1100.0, 2]]:
		var sim := field(s[3])
		var p := spot(sim)
		var u := ship(sim, s[0], 0, p)
		for d in 4:   # Sicht gibt es nur in der Nähe eigener Schiffe
			ship(sim, "corvette", 0, p + Vector2.from_angle(d * PI * 0.5) * s[2])
		run(sim, 0.5)
		var done := false
		for a in 24:
			var at: Vector2 = p + Vector2.from_angle(a * TAU / 24.0) * float(s[2])
			if Modules.fire(sim, u, slot(u, s[1]), at):
				run(sim, 3.0)
				ok("%s springt (%d daneben)" % [u.def.title, u.pos.distance_to(at)], u.warp <= 0.0 and u.pos.distance_to(at) < 150.0 and u.alive)
				done = true
				break
		ok("%s findet einen Platz" % u.def.title, done)


func switch_off() -> void:
	var n := []
	for off in 2:
		var sim := field()
		sim.teams[0].wit = 1.0
		var p := spot(sim)
		var u := ship(sim, "frigate", 0, p)
		if off == 1:
			sim.teams[0].manual["barrage"] = true
		var foe := ship(sim, "cruiser", 1, p + Vector2(260, 0))
		foe.hull = 90000.0
		run(sim, 3.0)
		n.append(u.mod_cd[0] > 0.0)
	ok("Automatik löst selbst aus und lässt sich abschalten", n[0] and not n[1])
