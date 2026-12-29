extends SceneTree
## Verstärkung im Verband: Jeder Befehl wird übernommen. godot --headless --path . -s res://test/join.gd

var bad := 0


func ok(name: String, cond: bool) -> void:
	print("  ok   " if cond else "  FEHLER ", name)
	bad += 0 if cond else 1


func _initialize() -> void:
	for job in ["idle", "hold", "move", "attack", "retreat", "block", "ring", "guard", "patrol"]:
		_one(job)
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)


func _one(job: String) -> void:
	var sim := BattleSim.new()
	sim.setup({"map": Catalog.map("helion"), "seed": 5, "layout": 5, "first_wave": 9.0, "fleets": [[0, 0, 7], [0, 0, 2]]})
	var t := sim.teams[0]
	t.auto = false
	for i in 60:
		sim.step()
	var home := t.station.pos
	var all := sim.warships(0)
	var gang: Array[Unit] = []
	for u in all.slice(0, 4):
		u.group = 2
		gang.append(u)
	var rest: Array[Unit] = []
	rest.assign(all.slice(4))
	var far := home + Vector2(2600, 300)
	var m: Mission = null
	match job:
		"hold": sim.order_hold(gang)
		"move": sim.order_move(gang, far, Formation.Type.LINE)
		"attack": sim.order_attack(gang, sim.teams[1].station)
		"retreat": sim.order_retreat(gang, Formation.Type.LINE)
		"block": m = sim.order_mission(Mission.Kind.BLOCK, Mission.plan(sim, Mission.Kind.BLOCK, gang, far))
		"ring": m = sim.order_mission(Mission.Kind.RING, Mission.plan(sim, Mission.Kind.RING, gang, home))
		"guard": m = sim.order_mission(Mission.Kind.GUARD, Mission.plan(sim, Mission.Kind.GUARD, gang, home, NAN, rest), rest)
		"patrol": m = sim.order_mission(Mission.Kind.PATROL, Mission.plan(sim, Mission.Kind.PATROL, gang, far))
	for i in 20:
		sim.step()
	var mid := func() -> Vector2:
		var s := Vector2.ZERO
		for u in gang:
			s += u.goal / gang.size()
		return s
	var before: Vector2 = mid.call()
	var spot := Vector2.INF
	for k in 400:   # freier Platz, etwas abseits
		var p := home + Vector2.from_angle(k * 0.7) * (500.0 + k * 3.0)
		if sim.warp_problem(0, p, 60.0) == "":
			spot = p
			break
	var n0 := sim.warships(0).size()
	t.pool[2] += 6
	for i in 6:   # einzeln nacheinander, die Aufstellung darf dabei nicht wegwandern
		if not sim.deploy(0, PackedInt32Array([2]), spot, Formation.Type.LINE, NAN, 2):
			ok("%s: eingesprungen" % job, false)
	var fresh := sim.warships(0).slice(n0)
	ok("%s: alle im Verband" % job, fresh.size() == 6 and fresh.all(func(u: Unit) -> bool: return u.group == 2))
	if m != null:
		ok("%s: alle im Auftrag" % job, m.crew.size() == 10 and fresh.all(func(u: Unit) -> bool: return u.mission == m) and sim.missions.size() == 1)
	else:
		var o := gang[0].order
		ok("%s: gleicher Befehl" % job, fresh.all(func(u: Unit) -> bool: return u.order == o and u.forced == gang[0].forced))
	var spots := {}
	for u: Unit in gang + fresh:
		if job != "attack":
			spots[Vector2i(u.goal / 20.0)] = 1
	ok("%s: jeder hat seinen Platz" % job, job == "attack" or spots.size() == 10)
	if job in ["idle", "hold", "move", "block"]:
		gang.assign(gang + fresh)
		var d := before.distance_to(mid.call())
		ok("%s: Mitte bleibt (%d)" % [job, d], d < 200.0)
	for i in 900:
		sim.step()
	ok("%s: Neue sind dabei" % job, fresh.any(func(u: Unit) -> bool: return u.alive and u.warp <= 0.0))
	# Ohne Verband gehören sie zu keinem.
	t.pool[2] += 1
	if job == "idle":
		sim.deploy(0, PackedInt32Array([2]), spot)
		ok("ohne Verband: in keinem", (sim.warships(0).back() as Unit).group == 0)
