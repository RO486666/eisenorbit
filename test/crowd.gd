extends SceneTree
## Misst, wie oft sich Rümpfe überdecken: beim Aufstellen, Wenden, Kreuzen, Begegnen und im Kampf.
##   godot --headless --path . -s res://test/crowd.gd -- [Lage] [grenze=N] [wurf=N]
## Mit grenze=N gilt der Test als gescheitert, wenn mehr als N Prozent der Schiffszeit überdeckt sind.

## Halbe Rumpfbreite, gemessen an den gebackenen Modellen.
const BEAM := {"battleship": 37.0, "carrier": 50.0, "corvette": 9.0, "cruiser": 23.0, "destroyer": 18.0, "dreadnought": 72.0,
	"frigate": 13.0, "missile": 28.0, "special_union": 44.0, "special_dominat": 25.0, "special_vael": 42.0}

var sim: BattleSim
var over := 0.0      ## Schiffssekunden überdeckt
var total := 0.0
var deep := 0.0      ## tiefste Überdeckung, gemessen an der halben Breite des kleineren
var pairs := {}
var shoved_far := 0.0   ## so weit wurde ein parkendes Schiff höchstens weggedrückt
var dice := 0        ## Wurf, siehe wurf=N
var shove := 0.0     ## Schiffssekunden, in denen ein Schiff spürbar geschoben wird
var wag := 0         ## so oft schlägt ein Ruder um
var rudder := {}
var yaw := 0.0       ## so weit zeigt der Bug am Ziel vorbei
var sails := 0.0
var steps := 0
var cost := 0.0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var only := a[0] if a.size() > 0 and not a[0].contains("=") else ""
	var limit := 100.0
	for s in a:
		if s.begins_with("grenze="):
			limit = float(s.trim_prefix("grenze="))
		if s.begins_with("wurf="):
			dice = int(s.trim_prefix("wurf="))
	var bad := 0
	for job: String in ["aufstellen", "wenden", "kreuzen", "begegnen", "kolonne", "parken", "kampf", "partie"]:
		if only != "" and job != only:
			continue
		over = 0.0
		total = 0.0
		deep = 0.0
		steps = 0
		cost = 0.0
		pairs = {}
		shove = 0.0
		wag = 0
		yaw = 0.0
		sails = 0.0
		rudder = {}
		var note: String = call("_" + job)
		var share := 100.0 * over / maxf(1.0, total)
		if share > limit or (limit < 100.0 and job == "parken" and shoved_far > 6.0):
			bad += 1
		print("%-11s überdeckt %5.2f %% der Schiffszeit, am tiefsten %.2f, geschoben %4.1f %%, Ruder %4.1f je Minute, Kurs %4.1f Grad daneben  %.2f ms je Schritt  %s" % [job, share, deep, 100.0 * shove / maxf(1.0, total), 60.0 * wag / maxf(1.0, total), rad_to_deg(yaw / maxf(1.0, sails)), cost / maxi(1, steps) / 1000.0, note])
		var keys := pairs.keys()
		keys.sort_custom(func(x: String, y: String) -> bool: return pairs[x] > pairs[y])
		print("            ", ", ".join(keys.slice(0, 5).map(func(k: String) -> String: return "%s %.0f s" % [k, pairs[k]])))
		sim.dispose()
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)


func _new(fleet: Array, foe := [0, 1], first := 500) -> Array[Unit]:
	sim = BattleSim.new()
	sim.setup({"map": Catalog.map("helion"), "seed": first + dice, "layout": 5, "fleets": [fleet, foe]})
	sim.teams[0].auto = false
	seed(4 + dice)
	for i in 70:
		sim.step()
	sim.events.clear()
	for u in sim.units:   # jeder Wurf fängt etwas anders an
		if u.def.speed > 0.0:
			u.pos += Vector2(randf_range(-40, 40), randf_range(-40, 40)) * signf(dice)
	return _mine()


func _mine() -> Array[Unit]:
	var out: Array[Unit] = []
	for u in sim.warships(0):
		if BEAM.has(u.def.id):
			out.append(u)
	return out


func _run(seconds: float, before := Callable(), stop := Callable()) -> float:
	for i in int(seconds / BattleSim.STEP):
		var t0 := Time.get_ticks_usec()
		if before.is_valid():
			before.call()
		sim.step()
		cost += Time.get_ticks_usec() - t0
		steps += 1
		for u in sim.units:
			if BEAM.has(u.def.id) and u.warp <= 0.0:
				var w := wrapf(u.rot - u.prev_rot, -PI, PI) / BattleSim.STEP / u.def.turn
				if absf(w) > 0.3:
					if rudder.get(u.id, 0.0) * w < 0.0:
						wag += 1
					rudder[u.id] = signf(w)
		sim.events.clear()
		if i % 6 == 0:
			_look(6.0 * BattleSim.STEP)
			if stop.is_valid() and stop.call():
				return i * BattleSim.STEP
	return seconds


func _look(dt: float) -> void:
	var list: Array[Unit] = []
	for u in sim.units:
		if u.alive and u.warp <= 0.0 and BEAM.has(u.def.id):
			list.append(u)
	total += list.size() * dt
	for u in list:
		if u.push.length() * 3.0 > 10.0:
			shove += dt
		if u.order == Unit.Order.MOVE and u.target == null and u.pos.distance_squared_to(u.goal) > 250.0 * 250.0:
			yaw += absf(wrapf((u.goal - u.pos).angle() - u.rot, -PI, PI)) * dt
			sails += dt
	var hit := {}
	for i in list.size():
		var a := list[i]
		for j in range(i + 1, list.size()):
			var b := list[j]
			var far := (a.def.length + b.def.length) * 0.5
			if a.slip > 0.0 != (b.slip > 0.0):   # einer taucht unter dem anderen durch
				continue
			if a.pos.distance_squared_to(b.pos) > far * far:
				continue
			var ra: float = BEAM[a.def.id]
			var rb: float = BEAM[b.def.id]
			var ha := Vector2.from_angle(a.rot) * maxf(0.0, a.def.length * 0.47 - ra)
			var hb := Vector2.from_angle(b.rot) * maxf(0.0, b.def.length * 0.47 - rb)
			var q := Geometry2D.get_closest_points_between_segments(a.pos - ha, a.pos + ha, b.pos - hb, b.pos + hb)
			var depth := (ra + rb - q[0].distance_to(q[1])) / minf(ra, rb)
			if depth > 0.25:
				hit[a] = true
				hit[b] = true
				deep = maxf(deep, depth)
				var k: Array = [a.def.id, b.def.id]
				k.sort()
				var name := "/".join(k)
				pairs[name] = pairs.get(name, 0.0) + dt
	over += hit.size() * dt


func _there(list: Array[Unit]) -> bool:
	for u in list:
		if u.alive and (u.order == Unit.Order.MOVE or u.pos.distance_squared_to(u.goal) > 40.0 * 40.0):
			return false
	return true


## Größter Abstand zum eigenen Platz.
func _off(list: Array[Unit]) -> float:
	var out := 0.0
	for u in list:
		out = maxf(out, u.pos.distance_to(u.goal))
	return out


func _aufstellen() -> String:
	var list := _new([0, 6, 7, 2, 4, 3, 2, 1, 1, 1])
	var c := _mid(list)
	var said := ""
	for f in [Formation.Type.LINE, Formation.Type.WEDGE, Formation.Type.BLOCK, Formation.Type.RANKS]:
		sim.order_move(list, c + Vector2(500 + 200 * f, 300 - 150 * f), f)
		var t := _run(40.0, Callable(), _there.bind(list))
		said += "%s %.0f s (%.0f daneben)  " % [Formation.TITLES[f], t, _off(list)]
	return said


func _wenden() -> String:
	var list := _new([0, 6, 7, 2, 4, 3, 2, 1, 1, 1])
	var c := _mid(list)
	var said := ""
	for i in 3:
		sim.order_move(list, c + Vector2(700 if i % 2 == 0 else -200, 0), Formation.Type.RANKS)
		var t := _run(40.0, Callable(), _there.bind(list))
		said += "%.0f s (%.0f daneben)  " % [t, _off(list)]
	return said


func _halves(list: Array[Unit]) -> Array:
	var a: Array[Unit] = []
	var b: Array[Unit] = []
	for i in list.size():
		(a if i % 2 == 0 else b).append(list[i])
	return [a, b]


func _pass(d1: Vector2, d2: Vector2) -> String:
	var list := _new([0, 6, 8, 2, 4, 4, 2, 2, 2])
	var c := _mid(list) + Vector2(900, 0)
	var h := _halves(list)
	_put(h[0], c - d1, d1)
	_put(h[1], c - d2, d2)
	sim.order_move(h[0], c + d1, Formation.Type.RANKS)
	sim.order_move(h[1], c + d2, Formation.Type.RANKS)
	var t := _run(60.0, Callable(), _there.bind(list))
	return "%.0f s (%.0f daneben)" % [t, _off(list)]


func _put(list: Array[Unit], at: Vector2, dir: Vector2) -> void:
	Formation.assign(list, at, dir, Formation.Type.RANKS, sim.bounds)
	for u in list:
		u.pos = u.goal
		u.prev_pos = u.pos
		u.rot = u.goal_rot
		u.order = Unit.Order.IDLE


func _kreuzen() -> String:
	return _pass(Vector2(700, 0), Vector2(0, 700))


func _begegnen() -> String:
	return _pass(Vector2(800, 0), Vector2(-800, 0))


func _kolonne() -> String:
	var list := _new([0, 4, 6, 1, 3, 2, 1, 1])
	var c := _mid(list)
	var said := ""
	for p: Vector2 in [Vector2(800, 0), Vector2(1200, 700), Vector2(200, 900)]:
		sim.order_move(list, c + p, Formation.Type.COLUMN)
		var t := _run(40.0, Callable(), _there.bind(list))
		said += "%.0f s (%.0f daneben)  " % [t, _off(list)]
	return said


## Ein Dreadnought fliegt quer durch parkende Große. Die dürfen sich dabei nicht vom Fleck rühren.
func _parken() -> String:
	var said := ""
	var worst := 0.0
	for way: Array in [[Vector2(-700, 0), Vector2(700, 0)], [Vector2(0, -700), Vector2(0, 700)], [Vector2(700, 60), Vector2(-700, -60)], [Vector2(-600, 500), Vector2(600, -400)], [Vector2(-700, 0), Vector2(-60, 20)]]:
		var list := _new([0, 2, 2, 0, 2, 0, 0, 4, 2, 3])
		var c := _mid(list) + Vector2(900, 0)
		var lone: Unit = list.filter(func(u: Unit) -> bool: return u.def.id == "dreadnought")[0]
		var rest: Array[Unit] = []
		rest.assign(list.filter(func(u: Unit) -> bool: return u != lone))
		_put(rest, c, Vector2.RIGHT)
		_put([lone] as Array[Unit], c + way[0], way[1] - way[0])
		_run(3.0)
		var at := {}
		for u in rest:
			at[u] = [u.pos, u.rot]
		sim.order_move([lone] as Array[Unit], c + way[1], Formation.Type.RANKS)
		var far := [0.0, 0.0]
		var t := _run(60.0, Callable(), func() -> bool:
			for u in rest:
				far[0] = maxf(far[0], u.pos.distance_to(at[u][0]))
				far[1] = maxf(far[1], absf(angle_difference(u.rot, at[u][1])))
			return _there([lone] as Array[Unit]))
		worst = maxf(worst, far[0])
		said += "%.0f s, geschubst %.0f, gedreht %.0f Grad | " % [t, far[0], rad_to_deg(far[1])]
	shoved_far = worst
	return said


func _kampf() -> String:
	var list := _new([4, 6, 7, 2, 4, 3, 1, 1, 2, 1], [4, 6, 7, 2, 4, 3, 1, 1, 2, 1])
	var foes := sim.warships(1)
	var c := _mid(list) + Vector2(700, 0)
	_put(list, c, Vector2.RIGHT)
	_put(foes, c + Vector2(1300, 0), Vector2.LEFT)
	sim.order_move(list, c + Vector2(650, 0), Formation.Type.RANKS)
	sim.order_move(foes, c + Vector2(650, 0), Formation.Type.RANKS)
	_run(70.0)
	return "übrig %d gegen %d" % [sim.warships(0).size(), sim.warships(1).size()]


func _partie() -> String:
	sim = BattleSim.new()
	sim.setup({"map": Catalog.MAPS[1], "seed": 503 + dice, "layout": 43, "fleets": [[2, 3, 4, 1, 1], [2, 3, 4, 1, 1]], "factions": [0, 1]})
	var ai := [AiCommander.new(sim, 0, 1, 1, 3), AiCommander.new(sim, 1, 2, 1, 12)]
	_run(480.0, func() -> void:
		for c: AiCommander in ai:
			c.step(BattleSim.STEP), func() -> bool: return sim.winner >= 0)
	return "%.1f min, Sieger %d, verloren %d/%d" % [sim.time / 60.0, sim.winner, sim.teams[0].lost, sim.teams[1].lost]


func _mid(list: Array[Unit]) -> Vector2:
	var s := Vector2.ZERO
	for u in list:
		s += u.pos / list.size()
	return s
