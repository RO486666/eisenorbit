extends SceneTree
## Trefferzonen und Wracks: gezielter Beschuss, Ausfälle, Reparatur, Bergung.
##   godot --headless --path . -s res://test/zones.gd

var bad := 0

func _init() -> void:
	_aim()
	_fail()
	_salvage()
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)


func _say(ok: bool, what: String) -> void:
	print("  ", "ok     " if ok else "FEHLER ", what)
	if not ok:
		bad += 1


func _sim(mine: Array, foe: Array) -> BattleSim:
	seed(5)
	var sim := BattleSim.new()
	sim.setup({"map": Catalog.map("helion"), "seed": 2, "first_wave": 1.0, "fleets": [PackedInt32Array(mine), PackedInt32Array(foe)], "wide": false})
	for t in 2:
		sim.teams[t].cheats = {"sicht": true}
	for u in sim.units:
		u.warp = 0.0
	return sim


func _run(sim: BattleSim, secs: float) -> void:
	for i in int(secs * 30.0):
		sim.step()
		sim.events.clear()


func _big(sim: BattleSim, t: int) -> Unit:
	for u in sim.warships(t):
		if not u.parts.is_empty():
			return u
	return null


## Zehn Raketenfregatten nehmen ein Schlachtschiff aufs Korn, einmal gezielt auf jede Zone, einmal ohne.
func _aim() -> void:
	for z in [-1, Unit.Part.ENGINE, Unit.Part.GUNS, Unit.Part.SHIELD, Unit.Part.HANGAR]:
		var sim := _sim([0, 0, 0, 10, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0, 1, 0])
		var mine := sim.warships(0)
		var t := _big(sim, 1)
		var c := sim.size * 0.5 + Vector2(300, 1500)
		t.pos = c
		t.goal = c
		for i in mine.size():
			mine[i].pos = c + Vector2(-330, (i - 5) * 50)
			mine[i].hull = 1e6
			mine[i].hull_max = 1e6
		sim.order_attack(mine, t, z)
		var first := -1
		var at := 0.0
		var hull := 1.0
		var secs := 0.0
		while t.alive and secs < 120.0:
			_run(sim, 1.0 / 30.0)
			secs += 1.0 / 30.0
			if first < 0 and t.lost != 0:
				for k in 4:
					if t.lost >> k & 1:
						first = k
				at = secs
				hull = t.hull / t.hull_max
		print("       Ziel %d: zuerst fiel %d nach %.1f s aus (Hülle %d %%), Schiff zerstört nach %.1f s" % [z, first, at, hull * 100, secs])
		if z >= 0:
			_say(first == z and hull > 0.5, "gezielter Beschuss trifft die gewählte Zone")
		_say(not t.alive, "das Schiff geht am Ende unter")
		sim.dispose()


## Was ohne die Teile nicht mehr geht, und dass die Mannschaft sie wieder flickt.
func _fail() -> void:
	var sim := _sim([0, 0, 0, 0, 0, 0, 0, 0, 1, 0], [1, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	var u := _big(sim, 0)
	_say(u != null and u.parts.size() == 4, "Großschiffe haben Trefferzonen (%s)" % u.def.title)
	u.pos = sim.size * 0.5 + Vector2(300, 1500)
	for z in 4:
		if u.parts[z] > 0.0:
			u.parts[z] = 0.0
			u.lost |= 1 << z
	u.shield = 0.0
	u.mend_t = 30.0
	var bay := u.bay + u.wing_n
	var from := u.pos
	sim.order_move([u] as Array[Unit], u.pos + Vector2(3000, 0), Formation.Type.RANKS, true)
	_run(sim, 10.0)
	_say(u.pos.distance_to(from) < u.def.speed * 2.0, "ohne Antrieb treibt es nur (%d weit)" % u.pos.distance_to(from))
	_say(u.shield <= 0.0, "ohne Generator lädt der Schild nicht")
	_say(u.bay + u.wing_n <= bay, "ohne Hangar keine neuen Jäger")
	_run(sim, 25.0)
	_say(u.lost & 1 == 0, "nach einer Weile ist der Antrieb geflickt")
	_run(sim, 125.0)
	_say(u.lost == 0, "später alles andere")
	sim.dispose()


## Ein Dreadnought geht unter. Die Drohnen holen Erz aus dem Wrack, danach ist es weg.
func _salvage() -> void:
	var sim := _sim([2, 0, 0, 2, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0, 0, 1])
	var t := _big(sim, 1)
	var n := sim.rocks.size()
	t.pos = sim.teams[0].station.pos + Vector2(900, 0)
	t.vel = Vector2(80, 0)
	var light: Array[Unit] = sim.warships(0).filter(func(u: Unit) -> bool: return u.def.row == 0)
	var heavy: Unit = sim.warships(0).filter(func(u: Unit) -> bool: return u.def.row > 0)[0]
	var jet := light[0] if not light.is_empty() else null
	heavy.pos = t.pos + Vector2(0, 220)
	if jet != null:
		jet.pos = t.pos + Vector2(0, 160)
	sim._kill(t, 0)
	_say(heavy.push == Vector2.ZERO and (jet == null or jet.push.y > 40.0), "die Druckwelle wirft nur Jäger aus der Bahn")
	_say(sim.rocks[-1].slide.x > 60.0 and sim.rocks[-1].pos.x > t.pos.x + 60.0, "das Wrack treibt in Fahrtrichtung aus")
	_say(sim.rocks.size() == n + 1 and sim.rocks[-1].hulk == t.def, "das Wrack bleibt liegen, %d Erz darin" % sim.rocks[-1].ore)
	_say(sim.free_rocks(0).all(func(r: OreField) -> bool: return r.hulk == null), "auf Wracks baut niemand ein Bergwerk")
	var r := sim.rocks[-1]
	var full := r.ore
	_run(sim, 90.0)
	_say(r.ore < full * 0.6, "nach 90 s sind noch %d Erz darin" % r.ore)
	_run(sim, 230.0)
	_say(not sim.rocks.has(r), "am Ende ist es verschwunden")
	sim.dispose()
