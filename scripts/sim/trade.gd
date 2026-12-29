class_name Trade
extends RefCounted
## Handelswege der Heimatverteidigung: Frachter springen weit draußen ein und bringen Erz zur Werft.
##
## Ein Weg führt von der ruhigen Seite des Systems hierher, jeder Vorposten eröffnet einen eigenen. Kommt ein
## Geleit vollzählig an, steigt der Weg eine Stufe: mehr Frachter, mehr Erz. Verluste werfen ihn zurück.

enum Ev { START, PAID, RISE, DROP, OPEN, CLOSED }

const GAP := 70.0            ## Sekunden zwischen zwei Geleiten auf einem Weg
const FIRST := 40.0
const TOP := 5               ## höchste Stufe
const POSTS := 4             ## mehr Vorposten gibt es nicht
const DOCK := 300.0          ## so nah an der Werft laden sie aus

var routes := {}             ## Nummer -> {way, level, wait, post, sent, out, lost}
var cargo := {}              ## Unit.id -> [Nummer des Wegs, nächster Punkt, Weg, Erz]
var gained := 0.0            ## bisher geliefertes Erz

var _next := 0


func setup(sim: BattleSim, from: float) -> void:
	var a := sim.system.center + Vector2.from_angle(from) * 100000.0
	var box := sim.bounds.grow(-260.0)
	var home := sim.teams[0].station.pos
	var hit := a.clamp(box.position, box.end)
	_open(sim, PackedVector2Array([hit, home]), -1, FIRST)


func _open(sim: BattleSim, way: PackedVector2Array, post: int, wait: float) -> void:
	routes[_next] = {"way": way, "level": 0, "wait": wait, "post": post, "sent": 0, "out": 0, "lost": 0}
	if post >= 0:
		sim.ev(BattleSim.Ev.TRADE, way[0], Ev.OPEN, _next)
	_next += 1


## Erz, das ein Frachter auf diesem Weg gerade bringt.
func worth(r: Dictionary) -> float:
	var way: PackedVector2Array = r.way
	var far := 0.0
	for i in way.size() - 1:
		far += way[i].distance_to(way[i + 1])
	return (60.0 + 0.045 * far) * (1.0 + 0.15 * r.level) * (1.4 if r.post >= 0 else 1.0)


func size(r: Dictionary) -> int:
	return 2 + int(r.level) / 2


## Alle zehn Schritte.
func step(sim: BattleSim, dt: float) -> void:
	_posts(sim)
	for id: int in cargo.keys():
		var u: Unit = sim.by_id.get(id)
		if u == null or not u.alive:
			var r: Variant = routes.get(cargo[id][0])
			cargo.erase(id)
			if r != null:
				r.out -= 1
				r.lost += 1
	for n: int in routes.keys():
		var r: Dictionary = routes[n]
		if r.sent > 0:
			if r.out <= 0:
				_settle(sim, n, r)
			continue
		r.wait -= dt
		if r.wait <= 0.0:
			_send(sim, n, r)


## Jeder fertige Vorposten hat seinen Weg. Fällt er, endet auch der.
func _posts(sim: BattleSim) -> void:
	var have := {}
	for u: Unit in sim.team_units[0]:
		if u.def.duty == ShipDef.Duty.OUTPOST and u.alive and u.building <= 0.0:
			have[u.id] = u
	for n: int in routes.keys():
		var post: int = routes[n].post
		if post >= 0:
			if have.has(post):
				have.erase(post)
			else:
				sim.ev(BattleSim.Ev.TRADE, routes[n].way[0], Ev.CLOSED, n)
				routes.erase(n)
	for id: int in have:
		var u: Unit = have[id]
		_open(sim, PackedVector2Array([u.pos, sim.teams[0].station.pos]), id, FIRST * 0.5)


func _send(sim: BattleSim, n: int, r: Dictionary) -> void:
	var way: PackedVector2Array = r.way
	var dir := (way[1] - way[0]).normalized()
	r.sent = size(r)
	r.out = r.sent
	r.lost = 0
	for i in int(r.sent):
		var p := way[0] + dir * (260.0 if r.post >= 0 else 0.0) + dir.orthogonal() * ((i % 2) * 2 - 1) * 70.0 - dir * (i / 2) * 150.0
		var u := sim._add(sim.teams[0].fleet.freighter, 0, p, dir.angle())
		sim._warp_to(u, sim.system.off_sun(p), dir.angle(), i * 0.35)
		u.goal = way[1]
		u.order = Unit.Order.MOVE
		cargo[u.id] = [n, 1, way, worth(r)]
	sim.ev(BattleSim.Ev.TRADE, way[0], Ev.START, n)


## Ein Geleit ist durch: Der Weg wächst oder schrumpft.
func _settle(sim: BattleSim, _n: int, r: Dictionary) -> void:
	var old: int = r.level
	if r.lost == 0:
		r.level = mini(TOP, old + 1)
	else:
		r.level = maxi(0, old - (2 if r.lost >= r.sent else 1))
	r.sent = 0
	r.wait = GAP
	if r.level != old:
		sim.ev(BattleSim.Ev.TRADE, r.way[0], Ev.RISE if r.level > old else Ev.DROP, r.level)


## Ein Frachter fliegt seinen Weg ab und lädt an der Werft aus. true: Er ist noch unterwegs zu goal.
func steer(sim: BattleSim, u: Unit) -> bool:
	var c: Variant = cargo.get(u.id)
	if c == null:
		u.alive = false
		return false
	var way: PackedVector2Array = c[2]
	var to := way[c[1]]
	var last: bool = c[1] == way.size() - 1
	if u.pos.distance_squared_to(to) < (DOCK * DOCK if last else 200.0 * 200.0):
		if last:
			_dock(sim, u, c)
			return false
		c[1] += 1
		to = way[c[1]]
	u.goal = to
	return true


func _dock(sim: BattleSim, u: Unit, c: Array) -> void:
	var ts := sim.teams[0]
	ts.ore += c[3]
	ts.mined += c[3]
	gained += c[3]
	cargo.erase(u.id)
	u.alive = false
	if routes.has(c[0]):
		routes[c[0]].out -= 1
	sim.ev(BattleSim.Ev.TRADE, u.pos, Ev.PAID, c[3])


## Der nächste Frachter von hier aus, auf den ein Rudel Jagd machen kann.
func prey(sim: BattleSim, p: Vector2) -> Unit:
	var best: Unit = null
	var bd := INF
	for id: int in cargo:
		var u: Unit = sim.by_id.get(id)
		if u != null and u.alive and u.warp <= 0.0 and u.pos.distance_squared_to(p) < bd:
			bd = u.pos.distance_squared_to(p)
			best = u
	return best
