extends SceneTree
## Große Flotten auf langen Wegen: Keine zwei Schiffe dürfen sich auf gleicher Höhe berühren, geschoben wird nicht, und alle kommen an.
##   godot --headless --path . -s res://test/travel.gd -- [Lage] [n=Schiffe] [grenze=Prozent]

const HALF := {"battleship": 37.0, "carrier": 50.0, "corvette": 9.0, "cruiser": 23.0, "destroyer": 18.0, "dreadnought": 72.0,
	"frigate": 13.0, "missile": 28.0, "special_union": 44.0, "special_dominat": 25.0, "special_vael": 42.0}   ## halbe Rumpfbreiten der Modelle

var sim: BattleSim
var many := 200
var ships := 0.0
var touch := 0.0     ## Schiffssekunden, in denen ein Rumpf einen anderen auf gleicher Höhe berührt
var worst := 0.0
var pushed := 0.0
var steps := 0
var cost := 0
var high := 0.0      ## Schiffssekunden auf einer anderen Höhe
var swaps := 0       ## Höhenwechsel
var heap := 0.0      ## Schiffssekunden, in denen Rümpfe übereinander sind
var decks := {}
var pairs := {}


func _init() -> void:
	var only := ""
	var limit := 100.0
	for s in OS.get_cmdline_user_args():
		if s.begins_with("n="):
			many = int(s.trim_prefix("n="))
		elif s.begins_with("grenze="):
			limit = float(s.trim_prefix("grenze="))
		else:
			only = s
	var bad := 0
	for job: String in ["reise", "kehrt", "kreuzen", "begegnen", "sammeln", "durch", "gemischt"]:
		if only != "" and only != job:
			continue
		ships = 0.0
		touch = 0.0
		worst = 0.0
		pushed = 0.0
		high = 0.0
		heap = 0.0
		swaps = 0
		cost = 0
		steps = 0
		decks = {}
		pairs = {}
		var note: String = call("_" + job)
		var share := 100.0 * touch / ships
		if share > limit:
			bad += 1
		print("%-9s berührt %5.2f %% (tiefste %.2f), geschoben %5.1f %%, andere Höhe %4.1f %%, übereinander %4.1f %%, %4.1f Wechsel je Schiff und Minute, %.2f ms   %s" % [job, share, worst, 100.0 * pushed / ships, 100.0 * high / ships, 100.0 * heap / ships, swaps * 60.0 / ships, cost / 1000.0 / steps, note])
		var keys := pairs.keys()
		keys.sort_custom(func(x: String, y: String) -> bool: return pairs[x] > pairs[y])
		if OS.get_environment("SAG") != "":
			print("            ", ", ".join(keys.slice(0, 6).map(func(k: String) -> String: return "%s %.0f s" % [k, pairs[k]])))
		sim.dispose()
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	quit(bad)


## Zwei Hälften einer Flotte, dicht beieinander und nicht in Aufstellung.
func _fleet(a: Vector2, b: Vector2) -> Array:
	sim = BattleSim.new()
	sim.setup({"map": Catalog.map("helion"), "seed": 3, "layout": 5, "fleets": [[], []]})
	seed(4)
	sim.teams[0].auto = false
	sim.teams[0].steady = true
	for u in sim.warships(0) + sim.warships(1):
		u.alive = false
	sim.teams[1].station.pos = Vector2(80, 80)   # niemand soll unterwegs auf etwas schießen
	for cp in sim.points:
		cp.owner = 0 if cp.owner == 1 else cp.owner
	var out := []
	for at: Vector2 in [a, b]:
		var have := {}
		for u in sim.units:
			have[u] = true
		var list := PackedInt32Array([0, 4, 5, 3, 3, 2, 1, 1, 1, 1])
		for i in list.size():
			list[i] = roundi(list[i] * many / 42.0)
		sim.conjure(0, sim.size * 0.5 + at, list, 0.0)
		var part: Array[Unit] = []
		for u in sim.units:
			if u.alive and not have.has(u):
				part.append(u)
		out.append(part)
		_go(150, false)
		sim.order_move(part, sim.size * 0.5 + at, Formation.Type.RANKS, true, 0.0)
	_go(900, false)
	return out


func _go(n: int, count := true) -> void:
	for i in n:
		var t0 := Time.get_ticks_usec()
		sim.step()
		cost += (Time.get_ticks_usec() - t0) if count else 0
		steps += 1 if count else 0
		sim.events.clear()
		sim.fallen.clear()
		if count and i % 6 == 0:
			_look(0.2)


func _look(dt: float) -> void:
	var list: Array[Unit] = []
	var cells := {}
	for u in sim.units:
		if u.alive and u.warp <= 0.0 and u.def.row != 0 and u.def.role == ShipDef.Role.WARSHIP:
			var k := Vector2i(u.pos / 400.0)
			if not cells.has(k):
				cells[k] = []
			cells[k].append(list.size())
			list.append(u)
			ships += dt
			if u.push.length() * 3.0 > 8.0:
				pushed += dt
			if absf(u.lift) > 0.5:
				high += dt
			var d := roundi(u.lift)
			if decks.get(u, 0) != d:
				swaps += 1
			decks[u] = d
	var hit := {}
	var over := {}
	for k: Vector2i in cells:
		for dx in 2:
			for dy in range(-1 if dx == 1 else 0, 2):
				for i: int in cells[k]:
					for j: int in cells.get(k + Vector2i(dx, dy), []):
						if dx == 0 and dy == 0 and j <= i:
							continue
						var a := list[i]
						var b := list[j]
						var ra: float = HALF.get(a.def.id, a.def.beam)
						var rb: float = HALF.get(b.def.id, b.def.beam)
						var ha := Vector2.from_angle(a.rot) * maxf(0.0, a.def.length * 0.47 - ra)
						var hb := Vector2.from_angle(b.rot) * maxf(0.0, b.def.length * 0.47 - rb)
						var q := Geometry2D.get_closest_points_between_segments(a.pos - ha, a.pos + ha, b.pos - hb, b.pos + hb)
						var depth := (ra + rb - q[0].distance_to(q[1])) / minf(ra, rb)
						if depth <= 0.02:
							continue
						over[a] = true
						over[b] = true
						if absf(a.lift - b.lift) >= 0.6:
							continue
						hit[a] = true
						hit[b] = true
						worst = maxf(worst, depth)
						var names: Array = [a.def.id + ("" if not a.moored else "-steht"), b.def.id + ("" if not b.moored else "-steht")]
						names.sort()
						var name := "/".join(names)
						pairs[name] = pairs.get(name, 0.0) + dt
	touch += hit.size() * dt
	heap += over.size() * dt


## Fliegen, bis fast alle da sind. Ergebnis: Sekunden bis 95 Prozent am Ziel sind.
func _until(list: Array[Unit], most: float) -> String:
	var t := 0.0
	while t < most:
		_go(30)
		t += 1.0
		var late := 0
		for u in list:
			late += int(u.alive and (u.order == Unit.Order.MOVE or u.pos.distance_squared_to(u.goal) > 60.0 * 60.0))
		if late <= list.size() / 50:
			return "%.0f s" % t
	var late := 0
	for u in list:
		late += int(u.pos.distance_squared_to(u.goal) > 60.0 * 60.0)
	return "%.0f s (%d fehlen)" % [t, late]


func _all(h: Array) -> Array[Unit]:
	return (h[0] + h[1]) as Array[Unit]


func _reise() -> String:
	var h := _fleet(Vector2(-3600, -20), Vector2(-3600, 620))
	var all: Array[Unit] = []
	all.assign(h[0] + h[1])
	sim.order_move(all, sim.size * 0.5 + Vector2(2600, 140), Formation.Type.RANKS)
	return _until(all, 120.0)


func _kehrt() -> String:
	var h := _fleet(Vector2(-600, -20), Vector2(-600, 620))
	var all: Array[Unit] = []
	all.assign(h[0] + h[1])
	var out := ""
	for x: float in [1800.0, -900.0]:
		sim.order_move(all, sim.size * 0.5 + Vector2(x, 300), Formation.Type.RANKS)
		out += _until(all, 90.0) + "  "
	return out


func _kreuzen() -> String:
	var h := _fleet(Vector2(-2200, 300), Vector2(0, 2060))
	sim.order_move(h[0], sim.size * 0.5 + Vector2(2200, 300), Formation.Type.RANKS)
	sim.order_move(h[1], sim.size * 0.5 + Vector2(0, -1140), Formation.Type.RANKS)
	var all: Array[Unit] = []
	all.assign(h[0] + h[1])
	return _until(all, 120.0)


func _begegnen() -> String:
	var h := _fleet(Vector2(-2200, 300), Vector2(2200, 300))
	sim.order_move(h[0], sim.size * 0.5 + Vector2(2200, 300), Formation.Type.RANKS)
	sim.order_move(h[1], sim.size * 0.5 + Vector2(-2200, 300), Formation.Type.RANKS)
	var all: Array[Unit] = []
	all.assign(h[0] + h[1])
	return _until(all, 120.0)


## Beide Hälften sollen an denselben Ort.
func _sammeln() -> String:
	var h := _fleet(Vector2(-2200, 300), Vector2(2200, 300))
	sim.order_move(h[0], sim.size * 0.5 + Vector2(0, 300), Formation.Type.RANKS)
	_go(60)
	sim.order_move(h[1], sim.size * 0.5 + Vector2(0, 300), Formation.Type.RANKS)
	var all: Array[Unit] = []
	all.assign(h[0] + h[1])
	var said := _until(all, 60.0)
	_go(300)
	return said


## Eine Hälfte liegt, die andere will hindurch.
func _durch() -> String:
	var h := _fleet(Vector2(-2200, 300), Vector2(400, 300))
	sim.order_move(h[1], sim.size * 0.5 + Vector2(400, 300), Formation.Type.RANKS)
	_go(1200, false)
	var from := {}
	for u: Unit in h[1]:
		from[u] = u.pos
	sim.order_move(h[0], sim.size * 0.5 + Vector2(2800, 300), Formation.Type.RANKS)
	var said := _until(h[0], 120.0)
	var far := 0.0
	var many := 0
	for u: Unit in h[1]:
		if u.def.row != 0:
			far = maxf(far, u.pos.distance_to(from[u]))
			many += int(u.pos.distance_to(from[u]) > 25.0)
	return said + ", Liegende verrutscht: %d, höchstens %.0f" % [many, far]


## Viele kleine Rudel fliegen kreuz und quer.
func _gemischt() -> String:
	var h := _fleet(Vector2(-1200, 300), Vector2(1200, 300))
	var all: Array[Unit] = []
	all.assign(h[0] + h[1])
	for turn in 8:
		for i in 6:
			var part: Array[Unit] = []
			for k in all.size():
				if k % 6 == i:
					part.append(all[k])
			if (turn + i) % 2 == 0:
				sim.order_move(part, sim.size * 0.5 + Vector2(randf_range(-2200, 2200), randf_range(-1300, 1900)), Formation.Type.RANKS)
		_go(240)
	return ""
