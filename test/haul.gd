extends SceneTree
## Händler müssen ankommen, auch wenn eine riesige Flotte um die Werft steht oder kreuzt.
##   godot --headless --path . -s res://test/haul.gd -- [Schiffe]

var bad := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var many := int(a[0]) if a.size() > 0 else 150
	var free := _run(0, false)
	var still := _run(many, false)
	var moving := _run(many, true)
	print("Fahrzeit bis zur Werft: leer %.0f s (auf anderer Höhe %.0f s), durch %d liegende %.0f s (auf anderer Höhe %.0f s), durch kreuzende %.0f s (auf anderer Höhe %.0f s)" % [free[0], free[1], many, still[0], still[1], moving[0], moving[1]])
	_ok("ohne Flotte wechselt keiner die Höhe, höchstens im Geleit und über der Werft", free[1] < 60.0)
	_ok("durch die liegende Flotte", still[0] < free[0] * 1.35 + 5.0)
	_ok("durch die kreuzende Flotte", moving[0] < free[0] * 1.5 + 5.0)
	_ok("Liegende bleiben liegen (%.0f)" % still[2], still[2] < 30.0)
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)


func _ok(what: String, yes: bool) -> void:
	print("  %s  %s" % ["ok    " if yes else "FEHLER", what])
	bad += 0 if yes else 1


## Ein Geleit fliegt zur Werft. Ergebnis: Sekunden, bis der letzte ausgeladen hat, Sekunden unter der Flotte, wie weit Liegende verrutscht sind.
func _run(many: int, moving: bool) -> Array:
	var sim := BattleSim.new()
	sim.setup(Siege.setting(0, 1, 10, 900.0, false, 7))
	sim.teams[0].steady = true
	var home := sim.teams[0].station.pos
	for u in sim.warships(0):
		u.alive = false
	for i in 20:
		sim.step()
	var trade: Trade = sim.swarm.trade
	var r: Dictionary = trade.routes[0]
	var way: PackedVector2Array = r.way
	var dir := (way[0] - home).normalized()
	if many > 0:   # dichter Pulk auf dem Weg bis an die Werft
		var list := PackedInt32Array([2, 3, 4, 3, 3, 2, 1, 1, 1, 1])
		for i in list.size():
			list[i] = roundi(list[i] * many / 21.0)
		sim.conjure(0, home + dir * 900.0, list, dir.angle())
	for i in 240:
		sim.step()
		sim.events.clear()
	var fleet := sim.warships(0)
	var from := {}
	for u in fleet:
		from[u] = u.pos
	r.wait = 0.0
	r.level = 4
	var t := 0.0
	var under := 0.0
	var began := false
	while t < 150.0:
		if moving and roundi(t * 30.0) % 300 == 0:   # hin und her, quer zum Weg
			var side := dir.orthogonal() * (450.0 if roundi(t * 30.0) % 600 == 0 else -450.0)
			for u in fleet:
				if u.alive:
					u.goal = from[u] + side
					u.order = Unit.Order.MOVE
		sim.step()
		sim.events.clear()
		sim.fallen.clear()
		t += BattleSim.STEP
		began = began or trade.cargo.size() > 0
		for id: int in trade.cargo:
			var u: Unit = sim.by_id.get(id)
			if u != null and u.deck != 0:
				under += BattleSim.STEP
		if OS.get_environment("SAG") != "" and roundi(t * 30.0) % 300 == 0:
			for id: int in trade.cargo:
				var u: Unit = sim.by_id.get(id)
				print("%.0f s: %d noch %.0f, Tempo %.0f, Umweg %.2f, Höhe %d, gerade %.1f, Schub %.1f" % [t, id, u.pos.distance_to(home), u.vel.length(), u.lane, u.deck, u.lift, u.push.length()])
		if began and trade.cargo.is_empty():
			break
	var far := 0.0
	if not moving:
		for u in fleet:
			if u.def.row != 0 and u.pos.distance_to(from[u]) > far:
				far = u.pos.distance_to(from[u])
				if OS.get_environment("SAG") != "":
					print("verrutscht: %s %.0f, Werft %.0f, Ziel %.0f" % [u.def.id, far, u.pos.distance_to(home), u.pos.distance_to(u.goal)])
	sim.dispose()
	return [t, under, far]
