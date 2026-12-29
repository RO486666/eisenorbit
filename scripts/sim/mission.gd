class_name Mission
extends RefCounted
## Dauerauftrag eines Verbands: Blockade, Sperrkreis, Begleitschutz oder Patrouille.
## In der Heimatverteidigung statt der ersten beiden: einen Planeten halten, mehrere Sektoren halten, überall eingreifen.
##
## plan() liefert die Aufstellung, einmal je Bild für die Geisterschiffe unter dem Finger und
## noch einmal für den Befehl selbst. step() hält den Auftrag danach am Laufen, bis die Schiffe
## etwas anderes befohlen bekommen.

enum Kind { BLOCK, RING, GUARD, PATROL, PLANET, SECTORS, REACT }
const TITLES: Array[String] = ["Blockade", "Sperrkreis", "Begleitschutz", "Patrouille", "Planet verteidigen", "Sektoren verteidigen", "Eingreifen"]
const SNAP := 800.0      ## so nah an einer Hyperraumroute rastet die Blockade auf ihr ein
const AIR := 36.0        ## Luft zwischen zwei Schiffen im Kreis
const CREW := 5.0        ## so viel Flottenlimit muss auf Posten sein, damit die Sperre steht
const POST := 340.0      ## so weit darf ein Schiff von seinem Platz weg sein
const NET := 620.0       ## so weit wirkt eine Sperre auf den Reiseantrieb des Gegners
const HOME_RING := 640.0
const SECTOR := 1150.0   ## Radius eines Sektors, den man auf die Karte tippt
const SECTORS := 6       ## mehr hält ein Verband nicht
const WATCH := 900.0     ## Beim Eingreifen zählt, was so nah an etwas Eigenes herankommt.

var kind := Kind.BLOCK
var team := 0
var side := 0
var crew: Array[Unit] = []
var ward: Array[Unit] = []        ## begleitete Schiffe
var spot := Vector2.ZERO
var rot := 0.0
var a := Vector2.ZERO             ## Enden der Sperrlinie oder der Patrouille
var b := Vector2.ZERO
var lane := Vector2i(-1, -1)      ## gesperrte Route
var cell := -1                    ## umstellter Planet
var firm := false                 ## Die Sperre steht und wirkt.
var age := 0.0
var form := Formation.Type.RANKS
var hurry := false                ## Die Begleiteten fliegen mit Reiseantrieb.
var areas: Array = []             ## Planet und Sektoren: je [Mitte, Radius]
var duty := -1                    ## Bereich, in dem gerade gekämpft wird. Beim Eingreifen 0 für irgendwo.
var mark := Vector2.ZERO          ## dorthin sind sie gerade unterwegs
var _sent := 0.0                  ## Sekunden seit dem letzten Aufbruch
var _calm := 0.0                  ## und seit dem letzten Gegner
var _back := false                ## Patrouille: gerade auf dem Rückweg
var _wait := 0.0


# ------------------------------------------------------------------ Aufstellung

## Alles, was zum Auftrag an diesem Ort gehört: why (Grund, warum es nicht geht), spots als Liste
## aus [Schiff, Ort, Blickrichtung], dazu spot, rot, a, b, lane, cell und weak (zu schwach zum Sperren).
static func plan(sim: BattleSim, k: Kind, list: Array[Unit], p: Vector2, face := NAN, guarded: Array[Unit] = [], type := Formation.Type.RANKS, held: Array = []) -> Dictionary:
	var out := {"why": "", "spots": [], "spot": p, "rot": 0.0, "a": p, "b": p, "lane": Vector2i(-1, -1), "cell": -1, "form": type, "areas": [],
		"weak": strength(list) < CREW}
	if list.is_empty():
		out.why = "Wähle erst Schiffe aus"
		return out
	p = sim.system.off_sun(p.clamp(sim.bounds.position, sim.bounds.end))
	out.spot = p
	match k:
		Kind.BLOCK:
			_plan_block(sim, list, p, face, out)
		Kind.RING:
			_plan_ring(sim, list, p, out)
		Kind.GUARD:
			_plan_guard(sim, list, guarded, out)
		Kind.PATROL:
			_plan_patrol(sim, list, p, out)
		Kind.PLANET, Kind.SECTORS, Kind.REACT:
			_plan_watch(sim, k, list, p, out, held)
	for s: Array in out.spots:
		s[1] = sim.system.off_sun(s[1].clamp(sim.bounds.position, sim.bounds.end), s[0].reach_own)
	return out


static func strength(list: Array) -> float:
	var s := 0.0
	for u: Unit in list:
		s += u.def.supply / float(u.def.count)
	return s


## Quer über die Route, Front zum Gegner.
static func _plan_block(sim: BattleSim, list: Array[Unit], p: Vector2, face: float, out: Dictionary) -> void:
	var t := list[0].team
	var way := lane_near(sim, p, sim.teams[t].side == sim.eye)
	var dir := (sim.rival(t, p).station.pos - p).normalized()
	if sim.teams[t].side == sim.eye and not sim.fog.off and not sim.rival(t, p).station.shown():
		dir = (p - sim.teams[t].station.pos).normalized()   # Wo der Gegner sitzt, weiß noch niemand.
	if way.x >= 0:
		var from := sim.system.spots[way.x]
		var to := sim.system.spots[way.y]
		var far := from.distance_to(to)
		var u := (to - from) / far
		var lo := _clear_of(sim, way.x)
		var hi := far - _clear_of(sim, way.y)
		p = from + u * (clampf((p - from).dot(u), lo, hi) if hi > lo else far * 0.5)
		dir = u if _danger(sim, t, way.y) < _danger(sim, t, way.x) else -u
		out.lane = way
	if not is_nan(face):
		dir = Vector2.from_angle(face)
	var across := dir.orthogonal()
	var half := 380.0
	for g: Array in Formation.plan(list, p, dir, Formation.Type.LINE):
		out.spots.append([g[0], g[1], dir.angle()])
		half = maxf(half, absf((g[1] - p).dot(across)) + g[0].def.radius + 90.0)
	out.spot = p
	out.rot = dir.angle()
	out.a = p - across * half
	out.b = p + across * half


## Rund um den nächsten Planeten. Um einen feindlichen schaut die Front nach innen, sonst nach außen.
static func _plan_ring(sim: BattleSim, list: Array[Unit], p: Vector2, out: Dictionary) -> void:
	var c := sim.cell_at(p)
	if sim.teams[list[0].team].side == sim.eye and not sim.fog.knows(sim, c):
		out.why = "Hier ist noch kein Planet entdeckt"
		return
	var mid := sim.center_of(c)
	var hostile := sim.hostile(list[0].team, sim.cell_owner(c))
	var r: float = HOME_RING if sim.cells[c] == null else sim.cells[c].ring * 0.84
	var left := list.duplicate()
	left.sort_custom(func(x: Unit, y: Unit) -> bool: return x.def.length > y.def.length)
	while not left.is_empty():
		var ring: Array[Unit] = []
		var used := 0.0
		while not left.is_empty():
			var need: float = left[0].def.radius * 2.0 + AIR
			if used + need > TAU * r and not ring.is_empty():
				break
			used += need
			ring.append(left.pop_front())
		ring.sort_custom(func(x: Unit, y: Unit) -> bool: return (x.pos - mid).angle() < (y.pos - mid).angle())
		# So gedreht, dass alle zusammen den kürzesten Weg haben.
		var at := PackedFloat32Array()
		var turn := Vector2.ZERO
		var x := 0.0
		for u in ring:
			var need := u.def.radius * 2.0 + AIR
			at.append((x + need * 0.5) / used * TAU)
			x += need
			turn += Vector2.from_angle((u.pos - mid).angle() - at[-1])
		for i in ring.size():
			var q := at[i] + turn.angle()
			out.spots.append([ring[i], mid + Vector2.from_angle(q) * r, q + (PI if hostile else 0.0)])
		r += 210.0
	out.spot = mid
	out.cell = c
	out.a = mid
	out.b = mid


## Schirm vor und neben den Begleiteten.
static func _plan_guard(sim: BattleSim, list: Array[Unit], guarded: Array[Unit], out: Dictionary) -> void:
	if guarded.is_empty():
		out.why = "Wähle nur die Begleiter aus, nicht die ganze Flotte" if list.size() >= sim.warships(list[0].team).size() \
			else "Auf ein eigenes Schiff oder einen Verband ziehen"
		return
	var mid := Vector2.ZERO
	var look := Vector2.ZERO
	for u in guarded:
		mid += u.pos / guarded.size()
		look += Vector2.from_angle(u.rot)
	var ext := 0.0
	for u in guarded:
		ext = maxf(ext, u.pos.distance_to(mid) + u.def.length * 0.5)
	var h := look.angle()
	var total := 0.0
	var big := 0.0
	for u in list:
		total += u.def.radius * 2.0 + AIR
		big = maxf(big, u.def.length)
	const ARC := 4.2
	var r := maxf(ext + 70.0 + big * 0.5, total / ARC)
	var span := minf(ARC, total / r * 1.5)   # wenige Schiffe stehen vorn, viele auch an den Seiten
	var order := list.duplicate()
	var across := Vector2.from_angle(h).orthogonal()
	order.sort_custom(func(x: Unit, y: Unit) -> bool: return x.pos.dot(across) < y.pos.dot(across))
	var x := 0.0
	for u: Unit in order:
		var need := u.def.radius * 2.0 + AIR
		var q := h + ((x + need * 0.5) / total - 0.5) * span
		out.spots.append([u, mid + Vector2.from_angle(q) * r, lerp_angle(h, q, 0.6)])
		x += need
	out.spot = mid
	out.rot = h
	out.a = Vector2(r, 0)


static func _plan_patrol(sim: BattleSim, list: Array[Unit], p: Vector2, out: Dictionary) -> void:
	var mid := Vector2.ZERO
	for u in list:
		mid += u.pos / list.size()
	out.a = sim.system.off_sun(mid)
	out.b = p
	out.rot = (p - mid).angle()
	if mid.distance_to(p) < 450.0:
		out.why = "Zieh den zweiten Punkt weiter weg"
		return
	for g: Array in Formation.plan(list, p, p - mid, out.form):
		out.spots.append([g[0], g[1], out.rot])


## Mitte und Radius des Planeten an diesem Ort, leer wenn dort keiner ist.
static func planet_at(sim: BattleSim, p: Vector2) -> Array:
	var best := []
	var bd := 900.0
	var home := Siege.world(sim)
	if home.distance_to(p) - Siege.PLANET < bd:
		bd = home.distance_to(p) - Siege.PLANET
		best = [home, Siege.PLANET + 1000.0]
	for cp in sim.points:
		if cp.pos.distance_to(p) - cp.r < bd:
			bd = cp.pos.distance_to(p) - cp.r
			best = [cp.pos, cp.ring + 750.0]
	return best


## Wo der Verband wartet, solange nichts los ist: vor dem gefährlichsten Bereich, dem Schwarm entgegen.
static func _plan_watch(sim: BattleSim, k: Kind, list: Array[Unit], p: Vector2, out: Dictionary, held: Array) -> void:
	var front := Vector2.from_angle(sim.system.front)
	var home := Siege.world(sim)
	match k:
		Kind.PLANET:
			var a := planet_at(sim, p)
			if a.is_empty():
				out.why = "Tippe auf einen Planeten"
				return
			out.areas = [a]
		Kind.SECTORS:
			out.areas = held.duplicate()
			if p != Vector2.INF:
				var again := out.areas.find_custom(func(a: Array) -> bool: return a[0].distance_to(p) < SECTOR * 0.7) as int
				if again >= 0 and out.areas.size() > 1:
					out.areas.remove_at(again)   # noch einmal angetippt: wieder weg
				elif again < 0:
					if out.areas.size() >= SECTORS:
						out.why = "Mehr als %d Sektoren schafft ein Verband nicht" % SECTORS
						return
					out.areas.append([p, SECTOR])
	var spot := home + front * (Siege.PLANET + 760.0)
	if not out.areas.is_empty():
		var a: Array = out.areas[0]
		for o: Array in out.areas:
			if (o[0] - home).dot(front) > (a[0] - home).dot(front):
				a = o
		spot = a[0] if k == Kind.SECTORS else a[0] + front * (a[1] - 300.0 if a[0] != home else Siege.PLANET + 760.0)
	out.spot = sim.system.off_sun(spot.clamp(sim.bounds.position, sim.bounds.end))
	out.rot = front.angle()
	out.a = out.spot
	out.b = out.spot
	for g: Array in Formation.plan(list, out.spot, front, out.form):
		out.spots.append([g[0], g[1], out.rot])


## Hyperraumroute, die hier entlangführt, sonst (-1, -1).
static func lane_near(sim: BattleSim, p: Vector2, foggy := false) -> Vector2i:
	var best := Vector2i(-1, -1)
	var bd := SNAP
	for c in sim.cells.size():
		for n in sim.neighbours(c):
			if n > c and not (foggy and not (sim.fog.knows(sim, c) and sim.fog.knows(sim, n))):
				var d := Geometry2D.get_closest_point_to_segment(p, sim.system.spots[c], sim.system.spots[n]).distance_to(p)
				if d < bd:
					bd = d
					best = Vector2i(c, n)
	return best


static func _clear_of(sim: BattleSim, c: int) -> float:
	return 980.0 if sim.cells[c] == null else sim.cells[c].ring + 150.0


## Kleiner heißt: Von dort kommt eher der Gegner.
static func _danger(sim: BattleSim, t: int, c: int) -> float:
	var p := sim.center_of(c)
	return p.distance_to(sim.rival(t, p).station.pos) - (20000.0 if sim.hostile(t, sim.cell_owner(c)) else 0.0)


# ------------------------------------------------------------------ Ablauf

func start(sim: BattleSim, k: Kind, p: Dictionary, guarded: Array[Unit]) -> void:
	kind = k
	spot = p.spot
	rot = p.rot
	a = p.a
	b = p.b
	lane = p.lane
	cell = p.cell
	form = p.form
	areas = p.areas
	mark = spot
	ward.assign(guarded)
	var slow := INF
	for g: Array in p.spots:
		slow = minf(slow, g[0].def.speed)
	for g: Array in p.spots:
		var u: Unit = g[0]
		team = u.team
		side = u.side
		u.mission = self
		crew.append(u)
		u.forced = null
		u.passing = false
		u.engage = true
		u.pace = slow * 1.12
		u.order = Unit.Order.MOVE
		u.goal = g[1]
		u.goal_rot = g[2]
		if kind == Kind.GUARD:
			u.order = Unit.Order.IDLE
			u.pace = INF
			u.slot = (g[1] - spot).rotated(-rot)
			u.slot_rot = g[2] - rot


## Verstärkung steigt in den laufenden Auftrag ein, die Plätze werden mit ihr neu verteilt.
func join(sim: BattleSim, fresh: Array[Unit]) -> bool:
	var all := crew.filter(func(u: Unit) -> bool: return u.alive and u.mission == self)
	all.append_array(fresh)
	if kind == Kind.PATROL:   # das Ziel ist das Ende, zu dem sie gerade unterwegs sind
		crew = all
		var slow := INF
		for u in crew:
			slow = minf(slow, u.def.speed)
		for u in crew:
			u.mission = self
			u.pace = slow * 1.12
		_send(sim)
		return true
	if kind >= Kind.PLANET:   # fliegt dorthin, wo die anderen gerade sind
		crew = all
		for u in crew:
			u.mission = self
		_go(sim, mark)
		return true
	var guarded := ward.filter(func(u: Unit) -> bool: return u.alive)
	var p := plan(sim, kind, all, spot, rot if kind == Kind.BLOCK else NAN, guarded, form)
	if p.why != "":
		return false
	crew = []
	start(sim, kind, p, guarded)
	return true


## Ein Schritt der Simulation. Liefert false, wenn der Auftrag zu Ende ist.
func step(sim: BattleSim) -> bool:
	age += BattleSim.STEP
	if sim.tick % 10 == 0:
		crew = crew.filter(func(u: Unit) -> bool: return u.alive and u.mission == self)
		if crew.is_empty():
			return false
	match kind:
		Kind.GUARD:
			return _step_guard(sim)
		Kind.PATROL:
			if sim.tick % 10 == 0:
				_step_patrol(sim)
		Kind.PLANET, Kind.SECTORS, Kind.REACT:
			if sim.tick % 15 == 0:
				_step_watch(sim, BattleSim.STEP * 15.0)
		_:
			if sim.tick % 10 == 0:
				_step_net(sim)
	return true


## Genug Schiffe auf ihren Plätzen: Die Sperre steht.
func _step_net(sim: BattleSim) -> void:
	var there := 0.0
	for u in crew:
		if u.warp <= 0.0 and u.pos.distance_squared_to(u.goal) < POST * POST:
			there += u.def.supply / float(u.def.count)
	var now := there >= (CREW if not firm else CREW * 0.7)
	if now != firm:
		firm = now
		sim.net_changed(self)


func _step_guard(sim: BattleSim) -> bool:
	var mid := Vector2.ZERO
	var v := Vector2.ZERO
	var n := 0
	hurry = false
	for u in ward:
		if u.alive and u.warp <= 0.0:
			mid += u.pos
			v += u.vel
			n += 1
			hurry = hurry or u.cruise > 0.15
	if n == 0:
		ward = ward.filter(func(u: Unit) -> bool: return u.alive)
		if ward.is_empty():
			sim.ev(BattleSim.Ev.WARD_LOST, spot, team)
			return false
		return true
	spot = mid / n
	v /= n
	if v.length_squared() > 400.0:
		rot = lerp_angle(rot, v.angle(), 1.4 * BattleSim.STEP)
	for u in crew:
		if u.alive and u.mission == self:
			u.goal = sim.system.off_sun((spot + v * 0.8 + u.slot.rotated(rot)).clamp(sim.bounds.position, sim.bounds.end), u.reach_own)
			u.goal_rot = rot + u.slot_rot
	return true


## Sind die meisten da und ist kein Gegner in der Nähe, geht es zum anderen Ende.
func _step_patrol(sim: BattleSim) -> void:
	var there := 0
	for u in crew:
		if u.target != null:
			_wait = 0.0
			return
		if u.order == Unit.Order.IDLE or u.pos.distance_squared_to(u.goal) < 160.0 * 160.0:
			there += 1
	if there < crew.size() * 0.6:
		return
	_wait += 10.0 * BattleSim.STEP
	if _wait < 2.0:
		return
	_wait = 0.0
	_back = not _back
	_send(sim)


## Wo ist es gerade am schlimmsten? Dorthin geht der Verband, danach zurück auf seinen Posten.
func _step_watch(sim: BattleSim, dt: float) -> void:
	_sent += dt
	var mid := Vector2.ZERO
	for u in crew:
		mid += u.pos / crew.size()
	var spots := {}   # Bereich oder Feld -> [Stärke, Summe der Orte mal Stärke]
	var near := _around(sim) if kind == Kind.REACT else {}
	for o: Unit in sim.foes[side]:
		if not o.alive or not o.seen_by(side) or o.def.role == ShipDef.Role.DRONE or o.def.role == ShipDef.Role.STATION:
			continue
		var key: Variant = null
		if kind == Kind.REACT:
			var c := Vector2i((o.pos / WATCH).floor())
			if near.has(c):
				key = c
		else:
			for i in areas.size():
				if o.pos.distance_squared_to(areas[i][0]) < areas[i][1] * areas[i][1]:
					key = i
					break
		if key == null:
			continue
		var w := o.strength()
		var e: Array = spots.get(key, [0.0, Vector2.ZERO])
		e[0] += w
		e[1] += o.pos * w
		spots[key] = e
	var best := Vector2.INF
	var bs := 0.0
	var which := -1
	for key: Variant in spots:
		var at: Vector2 = spots[key][1] / spots[key][0]
		var s: float = spots[key][0] / (1.0 + at.distance_to(mid) / 1800.0)
		if at.distance_to(mark) < 700.0:   # nicht hin und her
			s *= 1.6
		if s > bs:
			bs = s
			best = at
			which = key if key is int else 0
	if best == Vector2.INF:
		_calm += dt
		if duty >= 0 and _calm > 3.0:
			duty = -1
			_go(sim, spot)
		return
	_calm = 0.0
	var fresh := duty != which
	duty = which
	if fresh or (best.distance_to(mark) > 420.0 and _sent > 2.0):
		_go(sim, best)


## Felder rund um alles, was einem gehört: Planeten, Werft, Anlagen und Frachter.
func _around(sim: BattleSim) -> Dictionary:
	var out := {}
	var spots := PackedVector2Array([Siege.world(sim)])
	for cp in sim.points:
		if not cp.dead:
			spots.append(cp.pos)
	for u: Unit in sim.team_units[team]:
		if u.def.role >= ShipDef.Role.STATION and u.warp <= 0.0:
			spots.append(u.pos)
	for p in spots:
		var c := Vector2i((p / WATCH).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				out[c + Vector2i(x, y)] = true
	return out


func _go(sim: BattleSim, to: Vector2) -> void:
	mark = sim.system.off_sun(to)
	_sent = 0.0
	var mid := Vector2.ZERO
	var slow := INF
	for u in crew:
		mid += u.pos / crew.size()
		slow = minf(slow, u.def.speed)
	var dir := Vector2.from_angle(rot) if duty < 0 or mid.distance_to(mark) < 60.0 else mark - mid
	Formation.assign(crew, mark, dir, form, sim.bounds)
	for u in crew:
		u.goal = sim.system.off_sun(u.goal, u.reach_own)
		u.order = Unit.Order.MOVE
		u.engage = true
		u.pace = slow * 1.25


## Patrouille: alle in Formation zum nächsten Ende.
func _send(sim: BattleSim) -> void:
	var to := a if _back else b
	var dir := to - (b if _back else a)
	Formation.assign(crew, to, dir, form, sim.bounds)
	for u in crew:
		u.goal = sim.system.off_sun(u.goal, u.reach_own)
		u.order = Unit.Order.MOVE
		u.engage = true


## In einer Sperre bleibt jeder auf seinem Platz und schießt, was in Reichweite kommt. Erst wenn
## der Gegner von weiter weg feuert, geht es ihm ein Stück entgegen.
func stands(u: Unit) -> bool:
	if kind > Kind.RING or u.def.row == 0:
		return false
	var d := u.target.pos.distance_to(u.pos) - u.target.def.radius * 0.6
	return d < u.def.fight_distance() * 1.08 or u.pos.distance_squared_to(u.goal) > POST * POST


## Zu Ende: Wer noch lebt, bleibt, wo er gerade ist.
func finish(sim: BattleSim) -> void:
	for u in crew:
		if u.mission == self:
			u.mission = null
			if u.alive and kind == Kind.GUARD:
				u.goal = u.pos + u.vel * 0.4
				u.goal_rot = u.rot
	crew.clear()
	ward.clear()
	if firm:
		firm = false
		sim.net_changed(self)
