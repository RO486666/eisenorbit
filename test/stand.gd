extends SceneTree
## Schiffe des Spielers stehen im Kampf still: Außer Jägern fliegt keines ohne Befehl los, und keines dreht den Rumpf zum Gegner.
##   godot --headless --path . -s res://test/stand.gd

var bad := 0

func _init() -> void:
	_case("knapp außer Reichweite", 1.12, false)
	_case("in Reichweite", 0.7, false)
	_case("unterwegs", 0.7, true)
	_attack()
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)


func _set(ship: int) -> BattleSim:
	var sim := BattleSim.new()
	var f := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	f[ship] = 1
	sim.setup({"map": Catalog.map("helion"), "seed": 3, "first_wave": 1.0, "fleets": [f, PackedInt32Array([0, 0, 0, 0, 0, 1, 0, 0, 0, 0])]})
	sim.teams[0].steady = true
	sim.teams[0].cheats = {"sicht": true, "schutz": true}
	sim.teams[1].cheats = {"schutz": true}
	return sim


func _tell(ok: bool, what: String) -> void:
	print("  ", "ok     " if ok else "FEHLER ", what)
	bad += 0 if ok else 1


func _case(name: String, far: float, moving: bool) -> void:
	for ship in [0, 1, 2, 3, 4, 5, 6, 8]:
		var sim := _set(ship)
		var u: Unit = sim.warships(0)[0]
		var foe: Unit = sim.warships(1)[0]
		var c := sim.size * 0.5 + Vector2(300, 1500)
		for o: Unit in sim.units:
			if o.def.role == ShipDef.Role.WARSHIP and o != u and o != foe:
				o.pos = Vector2(400, 400)
				o.goal = o.pos
		for o: Unit in [u, foe]:
			o.pos = c
			o.goal = c
			o.rot = 0.0
			o.goal_rot = 0.0
		foe.pos = c + Vector2(0, u.def.reach() * far + (foe.def.radius if far > 1.0 else 0.0))
		foe.goal = foe.pos
		sim.order_hold([foe] as Array[Unit])
		if moving:
			sim.order_move([u] as Array[Unit], c + Vector2(3000, 0), Formation.Type.RANKS, true)
		var fired := false
		for i in 30 * 8:
			sim.step()
			foe.pos = c + Vector2(0, u.def.reach() * far + (foe.def.radius if far > 1.0 else 0.0))
			for k in range(0, sim.events.size(), BattleSim.EV_STRIDE):
				fired = fired or int(sim.events[k]) in [BattleSim.Ev.SHOT, BattleSim.Ev.BEAM] and Vector2(sim.events[k + 1], sim.events[k + 2]).distance_to(u.pos) < u.def.length + 20.0
			sim.events.clear()
		var way := u.pos.distance_to(c)
		var turn := absf(angle_difference(u.rot, 0.0))
		var ok := false
		if u.def.row == 0:
			ok = way > 60.0
		elif moving:
			ok = turn < 0.5 and fired and absf(u.pos.y - c.y) < 60.0
		else:
			ok = way < 12.0 and turn < 0.06 and (fired or far > 1.0)
		_tell(ok, "%s, %s: %.0f weit, %.2f gedreht%s" % [name, u.def.title, way, turn, ", feuert" if fired else ""])
		sim.dispose()


func _attack() -> void:
	var sim := _set(4)
	var u: Unit = sim.warships(0)[0]
	var foe: Unit = sim.warships(1)[0]
	u.pos = sim.size * 0.5 + Vector2(300, 1500)
	u.goal = u.pos
	foe.pos = u.pos + Vector2(1500, 0)
	foe.goal = foe.pos
	sim.order_hold([foe] as Array[Unit])
	sim.order_attack([u] as Array[Unit], foe)
	for i in 30 * 25:
		sim.step()
	_tell(u.pos.distance_to(foe.pos) < u.def.reach() + foe.def.radius, "Angriffsbefehl: fliegt heran bis auf %.0f" % u.pos.distance_to(foe.pos))
	sim.dispose()
