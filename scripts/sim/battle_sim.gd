class_name BattleSim
extends RefCounted
## Komplette Gefechtslogik in festen Schritten, ohne Grafik und Eingabe.
## Spieler und KI benutzen dieselben Befehle (Abschnitt "Befehle").

const STEP := 1.0 / 30.0
const MAX_SHOTS := 800
## Flottenlimit der ersten Welle, der Rest springt nach und nach ein.
const FIRST_WAVE := 24
## Sekunden je Limitpunkt, bis das nächste Schiff einspringt.
const WAVE_GAP := 2.4
## Ab dann halten Stationen jede Minute weniger aus, große Karten bekommen mehr Zeit.
const SIEGE_START := 420.0
const CELL := 240.0
## Getarnte Schiffe und Schiffe im Nebel sieht man erst aus dieser Nähe.
const HIDE_SIGHT := 300.0
const TOWERS_PER_SECTOR := 4
const TICKETS := 400.0
## Sekunden, die man die Quadranten für den nächsten Rang halten muss (Index = jetziger Rang).
const RANK_TIME: Array[float] = [0.0, 35.0, 70.0, 110.0, 150.0]
const AURA := 340.0
## Zuschlag auf das Tempo, wenn weit und breit kein Gegner ist.
const CRUISE := 1.3

enum Ev { SHOT, HIT, SHIELD_HIT, BOOM, BEAM, SPAWN, STRIKE_WARN, STRIKE, JUMP, ABILITY, UPGRADE, POINT, ALARM, BUILT, RANK, TOWER, CUT }
const EV_STRIDE := 6
## Ereignisse für Grafik und Ton: je 6 Zahlen (Art, x, y, a, b, c).
var events := PackedFloat32Array()

var size := Vector2(4600, 2400)
var bounds := Rect2()
var time := 0.0
var tick := 0
var winner := -1
var teams: Array[TeamState] = []
var units: Array[Unit] = []
var team_units: Array = [[], []]
var by_id := {}
var points: Array[ControlPoint] = []
var map: MapDef
var cells: Array = []        ## Relaisstation je Quadrant, null bei den Werften
var home := PackedInt32Array([0, 0])
var zones: Array[Zone] = []
var domination := false      ## Sieg auch über gehaltene Quadranten
var tickets := PackedFloat32Array([TICKETS, TICKETS])
var fallen: Array[Unit] = [] ## gerade zerstört, für Wracks in der Anzeige
var siege_start := SIEGE_START
var rocks: Array[OreField] = []
var next_id := 1
var rng := RandomNumberGenerator.new()

# Geschosse: feste Felder, werden nie neu angelegt (Pool).
var shot_n := 0
var shot_pos := PackedVector2Array()
var shot_vel := PackedVector2Array()
var shot_ttl := PackedFloat32Array()
var shot_dmg := PackedFloat32Array()
var shot_kind := PackedInt32Array()
var shot_team := PackedInt32Array()
var shot_weapon: Array[WeaponDef] = []
var shot_target: Array[Unit] = []

var strikes: Array = []   ## [Zeit, Position, Team]

var _grid := {}


func setup(cfg: Dictionary) -> void:
	map = cfg.map
	size = map.size()
	siege_start = SIEGE_START + map.cols * map.rows * 14.0
	domination = cfg.get("domination", false)
	bounds = Rect2(Vector2(90, 90), size - Vector2(180, 180))
	shot_pos.resize(MAX_SHOTS)
	shot_vel.resize(MAX_SHOTS)
	shot_ttl.resize(MAX_SHOTS)
	shot_dmg.resize(MAX_SHOTS)
	shot_kind.resize(MAX_SHOTS)
	shot_team.resize(MAX_SHOTS)
	shot_weapon.resize(MAX_SHOTS)
	shot_target.resize(MAX_SHOTS)
	# Das Feld hängt nur von der Karte ab, alles Weitere vom Gefecht.
	rng.seed = map.field_seed
	_build_field(map)
	rng.seed = cfg.get("seed", map.field_seed)
	for t in 2:
		var ts := TeamState.new()
		ts.fleet = Catalog.fleet(cfg.get("factions", [0, 1])[t])
		ts.ships = ts.fleet.ships
		var mods: Dictionary = cfg.get("mods", [{}, {}])[t]
		ts.ore = mods.get("ore", 900.0)
		ts.mod_damage = mods.get("damage", 1.0)
		ts.mod_hull = mods.get("hull", 1.0)
		ts.mod_income = mods.get("income", 1.0)
		ts.mod_supply = mods.get("supply", 0)
		var lv: PackedInt32Array = mods.get("levels", PackedInt32Array([1, 1, 1, 1, 1, 1]))
		for i in 6:
			ts.levels[i] = clampi(lv[i], 1, Catalog.UPGRADES[i].max_level())
		teams.append(ts)
		ts.station = _add(ts.fleet.station, t, center_of(home[t]), 0.0 if t == 0 else PI)
		ts.station.seen = true
		ts.rally = ts.station.pos + _forward(t) * 480.0
		for i in ts.drones_max():
			_spawn_drone(t)
	var fleets: Array = cfg.get("fleets", [[], []])
	for t in 2:
		var list: Array[Unit] = []
		var room: int = cfg.get("first_wave", FIRST_WAVE)
		# Reihum von jedem Typ eines, damit die erste Welle gemischt ist.
		for k in 60:
			for i in fleets[t].size():
				if k >= int(fleets[t][i]):
					continue
				var need := teams[t].ships[i].supply
				if room >= need or list.is_empty():
					room -= need
					list.append_array(_spawn_ship(i, t, teams[t].station.pos))
				else:
					teams[t].reserve.append(i)
		Formation.assign(list, teams[t].rally, _forward(t), Formation.Type.LINE, bounds)
		for u in list:
			u.pos = u.goal
			u.prev_pos = u.pos
		_count_supply(t)
	_link()
	_update_sight()


func _build_field(m: MapDef) -> void:
	var n := m.cols * m.rows
	home = PackedInt32Array([m.rows / 2 * m.cols, n - 1 - m.rows / 2 * m.cols])
	# Relaisstationen: immer paarweise, damit beide Seiten dasselbe vorfinden.
	cells.resize(n)
	var bag := []
	for c in n / 2:
		if c != home[0] and c != home[1]:
			bag.append([0, 1, 0, 3, 2, 0, 3, 1, 0, 2][bag.size() % 10])
	for i in range(bag.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var h: int = bag[i]
		bag[i] = bag[k]
		bag[k] = h
	for c in (n + 1) / 2:
		if c == home[0] or c == home[1]:
			continue
		var mirror := n - 1 - c
		var off := Vector2(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1)) * m.cell
		_add_point(c, m.center if c == mirror else bag.pop_back(), Vector2.ZERO if c == mirror else off)
		if c != mirror:
			_add_point(mirror, cells[c].kind, -off)
	var st := center_of(home[0])
	for off: Vector2 in [Vector2(-330, -330), Vector2(-410, 210), Vector2(150, 390), Vector2(300, -390)]:
		_mirror_rock((st + off).clamp(Vector2(110, 110), size - Vector2(110, 110)), m.ore_amount * 0.8)
	var pairs := m.ore_fields
	var tries := 0
	while pairs > 0 and tries < 900:
		tries += 1
		var cp: ControlPoint = points[rng.randi_range(0, points.size() - 1)]
		var p := cp.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(270, 470)
		if p.x > 130 and p.y > 130 and p.x < size.x - 130 and p.y < size.y - 130 and _free_spot(p, 260 if tries < 500 else 190):
			_mirror_rock(p, m.ore_amount * rng.randf_range(0.8, 1.4))
			pairs -= 1
	for kind: int in [Zone.Kind.NEBULA, Zone.Kind.BELT]:
		var left := m.nebulas if kind == Zone.Kind.NEBULA else m.belts
		tries = 0
		while left > 0 and tries < 400:
			tries += 1
			var r := rng.randf_range(340, 520)
			var p := Vector2(rng.randf_range(300, size.x - 300), rng.randf_range(200, size.y - 200))
			if p.distance_to(st) < r + 520 or p.distance_to(size - st) < r + 520 or p.distance_to(size - p) < r * 1.7:
				continue
			var free := true
			for z in zones:
				if z.pos.distance_to(p) < z.r + r * 0.9:
					free = false
			if free:
				zones.append(Zone.new(kind, p, r, zones.size()))
				zones.append(Zone.new(kind, size - p, r, zones.size()))
				left -= 1


func _add_point(c: int, kind: int, off: Vector2) -> void:
	var cp := ControlPoint.new()
	cp.cell = c
	cp.kind = kind as ControlPoint.Kind
	cp.pos = center_of(c) + off
	cells[c] = cp
	points.append(cp)


func center_of(c: int) -> Vector2:
	return Vector2((c % map.cols + 0.5) * map.cell.x, (c / map.cols + 0.5) * map.cell.y)


func cell_at(p: Vector2) -> int:
	return clampi(int(p.x / map.cell.x), 0, map.cols - 1) + clampi(int(p.y / map.cell.y), 0, map.rows - 1) * map.cols


func cell_name(c: int) -> String:
	return String.chr(65 + c % map.cols) + str(c / map.cols + 1)


func cell_owner(c: int) -> int:
	if cells[c] == null:
		return 0 if c == home[0] else 1
	return cells[c].owner


## Gehört der Quadrant dieser Seite und ist er mit ihrer Werft verbunden?
func holds(t: int, c: int) -> bool:
	return c == home[t] or (cells[c] != null and cells[c].owner == t and cells[c].linked)


func neighbours(c: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x := c % map.cols
	var y := c / map.cols
	if x > 0: out.append(c - 1)
	if x < map.cols - 1: out.append(c + 1)
	if y > 0: out.append(c - map.cols)
	if y < map.rows - 1: out.append(c + map.cols)
	return out


## Nur Quadranten mit Verbindung zur eigenen Werft bringen etwas ein.
func _link() -> void:
	for t in 2:
		var open := PackedInt32Array([home[t]])
		var done := {home[t]: true}
		var own := 1
		for cp in points:
			if cp.owner == t:
				own += 1
		while not open.is_empty():
			var c := open[-1]
			open.remove_at(open.size() - 1)
			for n in neighbours(c):
				if not done.has(n) and cell_owner(n) == t:
					done[n] = true
					open.append(n)
		for cp in points:
			if cp.owner == t:
				var now := done.has(cp.cell)
				if cp.linked and not now and not cp.fresh:
					ev(Ev.CUT, cp.pos, t)
				cp.linked = now
				cp.fresh = false
		var ts := teams[t]
		ts.sectors = done.size()
		ts.held = own


func _free_spot(p: Vector2, d: float) -> bool:
	for r in rocks:
		if r.pos.distance_to(p) < d or r.pos.distance_to(size - p) < d:
			return false
	for cp in points:
		if cp.pos.distance_to(p) < 230:
			return false
	for h in home:
		if center_of(h).distance_to(p) < 420:
			return false
	return p.distance_to(size - p) > d


func _mirror_rock(p: Vector2, ore: float) -> void:
	for q: Vector2 in [p, size - p]:
		var r := OreField.new()
		r.pos = q
		r.ore = ore
		r.ore_max = ore
		r.look = rocks.size() % 3
		r.size = clampf(ore / 2600.0, 0.7, 1.4)
		r.spin = rng.randf_range(-0.12, 0.12)
		rocks.append(r)


## Löst Verweise zwischen Schiffen, damit der Speicher frei wird.
func dispose() -> void:
	for u in units:
		u.target = null
		u.target2 = null
		u.forced = null
		u.home = null
		u.seer = null
		u.rock = null
	fallen.clear()
	units.clear()
	team_units = [[], []]
	by_id.clear()
	shot_target.fill(null)
	for cp in points:
		cp.target = null
	for ts in teams:
		ts.station = null


func _forward(t: int) -> Vector2:
	return Vector2.RIGHT if t == 0 else Vector2.LEFT


# ------------------------------------------------------------------ Einheiten

func _add(d: ShipDef, t: int, p: Vector2, r: float) -> Unit:
	var u := Unit.new()
	u.id = next_id
	next_id += 1
	u.setup(d, t, p, r)
	u.scan = rng.randf() * 0.35
	var ts: TeamState = teams[t] if t < teams.size() else null
	u.hull_max = d.hull * ts.mod_hull
	u.shield_max = d.shield * ts.shield_factor()
	if d.role == ShipDef.Role.STATION:
		u.hull_max *= _station_factor(t)
	u.hull = u.hull_max
	u.shield = u.shield_max
	units.append(u)
	team_units[t].append(u)
	by_id[u.id] = u
	return u


func _station_factor(t: int) -> float:
	var l := teams[t].levels
	return (1.0 + 0.3 * (l[Catalog.Up.YARD] - 1)) * (1.0 + 0.15 * (l[Catalog.Up.SHIELDS] - 1))


func _spawn_drone(t: int) -> void:
	var st := teams[t].station
	_add(teams[t].fleet.drone, t, st.pos + _forward(t) * 60.0 + Vector2(0, rng.randf_range(-40, 40)), st.rot)


func _spawn_ship(ship: int, t: int, from: Vector2) -> Array[Unit]:
	var d := teams[t].ships[ship]
	var out: Array[Unit] = []
	for k in d.count:
		var off := Vector2(rng.randf_range(-10, 10), (k - (d.count - 1) * 0.5) * d.radius * 2.6)
		out.append(_add(d, t, from + off, teams[t].station.rot))
	return out


func _count_supply(t: int) -> void:
	var ts := teams[t]
	var s := 0.0
	var dr := 0
	for u: Unit in team_units[t]:
		if u.def.role == ShipDef.Role.DRONE:
			dr += 1
		elif u.home == null and u.def.role == ShipDef.Role.WARSHIP:
			s += u.def.supply / float(u.def.count)
	ts.supply_used = ceili(s)
	ts.drones = dr
	var q := 0
	for j in ts.queue:
		q += ts.ships[j.ship].supply
	ts.supply_queued = q
	var m := 44 + 18 * ts.levels[Catalog.Up.COMMAND] + ts.mod_supply
	for cp in points:
		if cp.owner == t and cp.linked and cp.kind == ControlPoint.Kind.DOCK:
			m += 8
	ts.supply_max = mini(m, TeamState.SUPPLY_HARD_MAX)


func ev(kind: Ev, p: Vector2, a := 0.0, b := 0.0, c := 0.0) -> void:
	events.append(kind)
	events.append(p.x)
	events.append(p.y)
	events.append(a)
	events.append(b)
	events.append(c)


# ------------------------------------------------------------------ Befehle

func can_build(t: int, ship: int) -> bool:
	var ts := teams[t]
	var d := ts.ships[ship]
	return winner < 0 and ts.rank >= d.rank and ts.ore >= d.cost \
		and ts.queue.size() < TeamState.QUEUE_MAX and ts.supply_used + ts.supply_queued + d.supply <= ts.supply_max


func build(t: int, ship: int) -> bool:
	if not can_build(t, ship):
		return false
	var ts := teams[t]
	var j := TeamState.Job.new()
	j.ship = ship
	j.total = ts.ships[ship].build_time
	ts.queue.append(j)
	ts.ore -= ts.ships[ship].cost
	ts.supply_queued += ts.ships[ship].supply
	return true


## Nimmt den letzten Auftrag dieses Typs zurück und erstattet ihn ganz.
func cancel_build(t: int, ship: int) -> bool:
	var ts := teams[t]
	for i in range(ts.queue.size() - 1, -1, -1):
		if ts.queue[i].ship == ship:
			ts.ore += ts.ships[ship].cost
			ts.supply_queued -= ts.ships[ship].supply
			ts.queue.remove_at(i)
			return true
	return false


## Warum hier kein Turm stehen kann. Leer heißt: Platz ist frei.
func tower_problem(t: int, kind: int, p: Vector2) -> String:
	var ts := teams[t]
	if winner >= 0 or ts.ore < ts.fleet.towers[kind].cost:
		return "Zu wenig Erz für %s" % ts.fleet.towers[kind].title
	var c := cell_at(p)
	if not bounds.has_point(p) or not holds(t, c):
		return "Türme gehen nur in eigene, verbundene Quadranten"
	if towers_in(t, c) >= TOWERS_PER_SECTOR:
		return "In diesem Quadranten stehen schon %d Türme" % TOWERS_PER_SECTOR
	if p.distance_to(ts.station.pos) < 290.0:
		return "Zu nah an der Werft"
	if cells[c] != null and p.distance_to(cells[c].pos) < 130.0:
		return "Zu nah an der Relaisstation"
	for r in rocks:
		if r.pos.distance_to(p) < 85.0 * r.size + 45.0:
			return "Hier liegt ein Asteroid"
	for u: Unit in team_units[t]:
		if u.def.role == ShipDef.Role.TOWER and u.pos.distance_to(p) < 100.0:
			return "Zu nah an einem anderen Turm"
	for u: Unit in team_units[1 - t]:
		if u.seen and u.def.role != ShipDef.Role.DRONE and u.pos.distance_to(p) < 420.0:
			return "Der Gegner ist zu nah"
	return ""


func towers_in(t: int, c: int) -> int:
	var n := 0
	for u: Unit in team_units[t]:
		if u.def.role == ShipDef.Role.TOWER and cell_at(u.pos) == c:
			n += 1
	return n


func build_tower(t: int, kind: int, p: Vector2) -> bool:
	if tower_problem(t, kind, p) != "":
		return false
	var ts := teams[t]
	var d := ts.fleet.towers[kind]
	ts.ore -= d.cost
	var u := _add(d, t, p, _forward(t).angle())
	u.building = d.build_time
	u.hull = u.hull_max * 0.2
	u.shield = 0.0
	u.seen = false
	return true


## Neue Schiffe sammeln sich ab jetzt hier.
func set_rally(t: int, p: Vector2) -> void:
	teams[t].rally = p.clamp(bounds.position + Vector2(200, 200), bounds.end - Vector2(200, 200))


func can_upgrade(t: int, i: int) -> bool:
	var ts := teams[t]
	var c := ts.upgrade_cost(i)
	return winner < 0 and c > 0 and ts.up_left[i] <= 0.0 and ts.ore >= c


func upgrade(t: int, i: int) -> bool:
	if not can_upgrade(t, i):
		return false
	var ts := teams[t]
	ts.ore -= ts.upgrade_cost(i)
	ts.up_left[i] = Catalog.UPGRADES[i].times[ts.levels[i] - 1]
	return true


func order_move(list: Array[Unit], p: Vector2, type: Formation.Type, engage := true) -> void:
	if list.is_empty():
		return
	var c := Vector2.ZERO
	var slow := INF
	for u in list:
		c += u.pos
		slow = minf(slow, u.def.speed)
	c /= list.size()
	var dir := p - c
	if dir.length() < 260.0:
		dir = _forward(list[0].team)   # kurze Wege: Front zum Gegner beibehalten
	Formation.assign(list, p.clamp(bounds.position, bounds.end), dir, type, bounds)
	for u in list:
		u.order = Unit.Order.MOVE
		u.engage = engage
		u.forced = null
		u.pace = slow * 1.12
		u.passing = false
		if not engage:
			u.target = null


func order_attack(list: Array[Unit], target: Unit) -> void:
	for u in list:
		u.order = Unit.Order.ATTACK
		u.forced = target
		u.target = target
		u.engage = true
		u.pace = INF


func order_hold(list: Array[Unit]) -> void:
	for u in list:
		u.order = Unit.Order.HOLD
		u.goal = u.pos + u.vel * 0.4
		u.goal_rot = u.rot
		u.forced = null
		u.pace = INF


func order_retreat(list: Array[Unit], type: Formation.Type) -> void:
	if list.is_empty():
		return
	var t := list[0].team
	Formation.assign(list, teams[t].station.pos + _forward(t) * 330.0, _forward(t), type, bounds)
	for u in list:
		u.order = Unit.Order.RETREAT
		u.forced = null
		u.target = null
		u.pace = INF


func can_ability(t: int, i: int) -> bool:
	var ts := teams[t]
	var a := Catalog.ABILITIES[i]
	return winner < 0 and ts.levels[Catalog.Up.REACTOR] >= a.reactor_level and ts.ability_cd[i] <= 0.0 and ts.energy >= a.energy


func ability(t: int, i: int, p := Vector2.ZERO, list: Array[Unit] = []) -> bool:
	if not can_ability(t, i):
		return false
	var ts := teams[t]
	match i:
		Catalog.Ab.VOLLEY:
			ts.volley_t = 8.0
		Catalog.Ab.SURGE:
			for u: Unit in team_units[t]:
				if u.shield_max > 0.0:
					u.shield = minf(u.shield_max, u.shield + u.shield_max * 0.45)
					ev(Ev.SHIELD_HIT, u.pos, u.def.radius * 1.5, -1.0, t)
		Catalog.Ab.STRIKE:
			strikes.append([1.6, p, t])
			ev(Ev.STRIKE_WARN, p, t)
		Catalog.Ab.JUMP:
			if list.is_empty():
				return false
			for u in list:
				ev(Ev.JUMP, u.pos, u.def.length, t)
			var dir := (p - list[0].pos).normalized()
			Formation.assign(list, p.clamp(bounds.position, bounds.end), dir, Formation.Type.LINE, bounds)
			for u in list:
				u.pos = u.goal
				u.prev_pos = u.goal
				u.rot = u.goal_rot
				u.prev_rot = u.rot
				u.vel = Vector2.ZERO
				u.order = Unit.Order.IDLE
				u.target = null
				u.forced = null
				ev(Ev.JUMP, u.pos, u.def.length, t)
	ts.energy -= Catalog.ABILITIES[i].energy
	ts.ability_cd[i] = Catalog.ABILITIES[i].cooldown
	ev(Ev.ABILITY, p, i, t)
	return true


## Alle kämpfenden Schiffe einer Seite (ohne Drohnen, Station, Trägerjäger).
func warships(t: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for u: Unit in team_units[t]:
		if u.def.role == ShipDef.Role.WARSHIP and u.home == null:
			out.append(u)
	return out


# ------------------------------------------------------------------ Schritt

func step() -> void:
	tick += 1
	time += STEP
	if fallen.size() > 64:
		fallen.clear()   # läuft ohne Anzeige
	for t in 2:
		_economy(t)
	if tick % 6 == 0:
		_points(STEP * 6.0)
	if tick % 30 == 0:
		for r in rocks:
			r.ore = minf(r.ore_max, r.ore + r.ore_max * 0.0035)
	_update_sight(tick % 7)
	_separate()
	for u in units:
		if u.alive:
			_step_unit(u)
	_step_shots()
	_step_strikes()
	_sweep()


func _economy(t: int) -> void:
	var ts := teams[t]
	var f := ts.income_factor * ts.mod_income
	ts.ore += 6.0 * f * STEP
	ts.energy = minf(ts.energy_max(), ts.energy + (0.9 + 0.45 * ts.levels[Catalog.Up.REACTOR]) * STEP)
	ts.volley_t = maxf(0.0, ts.volley_t - STEP)
	ts.alarm_t = maxf(0.0, ts.alarm_t - STEP)
	for i in 4:
		ts.ability_cd[i] = maxf(0.0, ts.ability_cd[i] - STEP)
	for cp in points:
		if cp.owner == t and cp.linked:
			var got := (ControlPoint.ORE_REFINERY if cp.kind == ControlPoint.Kind.REFINERY else ControlPoint.ORE) * f * STEP
			ts.ore += got
			ts.mined += got
			if cp.kind == ControlPoint.Kind.REACTOR:
				ts.energy = minf(ts.energy_max(), ts.energy + 0.8 * STEP)
	for i in 6:
		if ts.up_left[i] > 0.0:
			ts.up_left[i] -= STEP
			if ts.up_left[i] <= 0.0:
				_finish_upgrade(t, i)
	if tick % 10 == t:
		_count_supply(t)
	if ts.drones < ts.drones_max():
		ts.drone_t += STEP
		if ts.drone_t >= ts.fleet.drone.build_time:
			ts.drone_t = 0.0
			ts.drones += 1
			_spawn_drone(t)
	if not ts.reserve.is_empty():
		ts.reserve_t += STEP
		if ts.reserve_t >= reserve_time(t) and ts.supply_used + ts.supply_queued + ts.ships[ts.reserve[0]].supply <= ts.supply_max:
			ts.reserve_t = 0.0
			_reinforce(t, ts.reserve.pop_front())
	if ts.queue.is_empty():
		return
	# Ab Werftstufe 3 laufen zwei Aufträge gleichzeitig.
	var yard := ts.levels[Catalog.Up.YARD]
	var slots := 2 if yard >= 3 else 1
	var speed := 1.0 + 0.18 * (yard - 1)
	var i := 0
	while i < mini(slots, ts.queue.size()):
		var j := ts.queue[i]
		j.t += STEP * speed
		if j.t >= j.total:
			ts.queue.remove_at(i)
			_finish_ship(t, j.ship)
		else:
			i += 1


func _finish_upgrade(t: int, i: int) -> void:
	var ts := teams[t]
	var before := _station_factor(t)
	var sh := ts.shield_factor()
	ts.up_left[i] = 0.0
	ts.levels[i] += 1
	var st := ts.station
	var k := _station_factor(t) / before
	st.hull *= k
	st.hull_max *= k
	if i == Catalog.Up.SHIELDS:
		for u: Unit in team_units[t]:
			u.shield_max *= ts.shield_factor() / sh
	ev(Ev.UPGRADE, st.pos, i, t, ts.levels[i])


func reserve_time(t: int) -> float:
	return WAVE_GAP * teams[t].ships[teams[t].reserve[0]].supply


func _reinforce(t: int, ship: int) -> void:
	for u in _spawn_ship(ship, t, teams[t].rally):
		u.goal = _rally_spot(u)
		u.pos = u.goal
		u.prev_pos = u.pos
		u.goal_rot = teams[t].station.rot
		if t == 0:
			ev(Ev.JUMP, u.pos, u.def.length, t)
	_count_supply(t)


func _finish_ship(t: int, ship: int) -> void:
	var ts := teams[t]
	ts.built += 1
	for u in _spawn_ship(ship, t, ts.station.pos + _forward(t) * 90.0):
		u.goal = _rally_spot(u)
		u.goal_rot = ts.station.rot
		u.order = Unit.Order.MOVE
		u.engage = true
	_count_supply(t)
	ev(Ev.BUILT, ts.station.pos, ship, t)


## Erster freier Platz in den Reihen vor der Werft.
func _rally_spot(u: Unit) -> Vector2:
	var ts := teams[u.team]
	var f := _forward(u.team)
	var need := u.def.radius
	for col in 14:
		for k in 15:
			var lane := (k + 1) / 2 * (1 if k % 2 == 0 else -1)
			var p := ts.rally + Vector2(0, lane * 62.0) + f * (3 - u.def.row - col * 1.1) * 95.0
			if not bounds.has_point(p):
				continue
			var free := true
			for o: Unit in team_units[u.team]:
				if o != u and o.def.role == ShipDef.Role.WARSHIP and o.home == null:
					if o.goal.distance_squared_to(p) < pow(need + o.def.radius + 6.0, 2):
						free = false
						break
			if free:
				return p
	return ts.rally


func _points(dt: float) -> void:
	var changed := false
	for cp in points:
		cp.presence[0] = 0.0
		cp.presence[1] = 0.0
	# Jeder Ring liegt ganz in seinem Quadranten, darum genügt ein Blick je Schiff.
	for u in units:
		if u.alive and u.def.role == ShipDef.Role.WARSHIP:
			var cp: ControlPoint = cells[cell_at(u.pos)]
			if cp != null and u.pos.distance_squared_to(cp.pos) < ControlPoint.RADIUS * ControlPoint.RADIUS:
				cp.presence[u.team] += u.def.supply / float(u.def.count)
	for cp in points:
		var w0 := cp.presence[0]
		var w1 := cp.presence[1]
		cp.contested = w0 > 0.0 and w1 > 0.0
		if not cp.contested:
			if w0 + w1 > 0.0:
				var s := minf(0.085, 0.024 + 0.003 * (w0 + w1)) * dt
				if cp.progress * (w0 - w1) < 0.0:
					s *= 2.0   # fremde Relais fallen schneller, als man eigene aufbaut
				cp.progress = clampf(cp.progress + (s if w0 > 0.0 else -s), -1.0, 1.0)
			elif cp.owner >= 0:
				cp.progress = move_toward(cp.progress, 1.0 if cp.owner == 0 else -1.0, 0.03 * dt)
			else:
				cp.progress = move_toward(cp.progress, 0.0, 0.03 * dt)
		var old := cp.owner
		if cp.progress >= 0.999:
			cp.owner = 0
		elif cp.progress <= -0.999:
			cp.owner = 1
		elif (cp.owner == 0 and cp.progress <= 0.0) or (cp.owner == 1 and cp.progress >= 0.0):
			cp.owner = -1
		if old != cp.owner:
			changed = true
			cp.linked = false
			cp.fresh = true
			ev(Ev.POINT, cp.pos, cp.kind, cp.owner, old)
		if cp.owner >= 0:
			_point_guard(cp, dt)
	if changed:
		_link()
	# Rang: genug Quadranten halten, bis die Forschung fertig ist. Mehr Quadranten, schneller fertig.
	for t in 2:
		var ts := teams[t]
		if ts.rank < 5:
			var extra := ts.sectors - map.need(ts.rank + 1)
			if extra >= 0:
				ts.rank_t += dt * (1.0 + 0.12 * extra)
				if ts.rank_t >= RANK_TIME[ts.rank]:
					ts.rank_t = 0.0
					ts.rank += 1
					ev(Ev.RANK, ts.station.pos, t, ts.rank)
	if domination and winner < 0:
		var lead := (teams[0].sectors - teams[1].sectors) / float(map.cols * map.rows)
		var loser := 1 if lead > 0.0 else 0
		tickets[loser] = maxf(0.0, tickets[loser] - absf(lead) * 4.0 * dt)
		if tickets[loser] <= 0.0:
			winner = 1 - loser


const _GUN_LIGHT: WeaponDef = preload("res://data/guard_light.tres")
const _GUN_HEAVY: WeaponDef = preload("res://data/guard_heavy.tres")

func _point_guard(cp: ControlPoint, dt: float) -> void:
	var gun := _GUN_HEAVY if cp.kind == ControlPoint.Kind.TURRET else _GUN_LIGHT
	if cp.kind == ControlPoint.Kind.DOCK:
		for u: Unit in team_units[cp.owner]:
			if u.pos.distance_squared_to(cp.pos) < 320.0 * 320.0:
				u.hull = minf(u.hull_max, u.hull + u.hull_max * 0.02 * dt)
	cp.cd -= dt
	if cp.cd > 0.0:
		return
	var best: Unit = null
	var bd := gun.reach * gun.reach
	for u: Unit in team_units[1 - cp.owner]:
		var d := u.pos.distance_squared_to(cp.pos)
		if d < bd and u.alive and u.seen:
			bd = d
			best = u
	if best == null:
		cp.cd = 0.4   # niemand da, später wieder nachsehen
		return
	_shoot(cp.pos, best, gun, cp.owner, 1.0)
	cp.burst += 1
	cp.cd = gun.burst_gap
	if cp.burst >= gun.burst:
		cp.burst = 0
		cp.cd = gun.cooldown


## Jeder Schritt prüft nur einen Teil der Schiffe (phase 0..6), -1 prüft alle.
func _update_sight(phase := -1) -> void:
	for u in units:
		if (phase >= 0 and u.id % 7 != phase) or u.def.role == ShipDef.Role.STATION:
			continue
		var p := u.pos
		var ship := u.def.role == ShipDef.Role.WARSHIP
		if ship:
			u.zone = zone_at(p)
		u.hidden = ship and u.reveal <= 0.0 and (u.def.stealth or u.zone == Zone.Kind.NEBULA)
		# Wer zuletzt hingesehen hat, sieht es meist immer noch.
		var s := u.seer
		if s != null:
			if s.alive and s.pos.distance_squared_to(p) < (HIDE_SIGHT * HIDE_SIGHT if u.hidden else s.sight2):
				continue
			u.seer = null
		var t := 1 - u.team
		var vis := false
		for m: Unit in team_units[t]:
			if m.pos.distance_squared_to(p) < (HIDE_SIGHT * HIDE_SIGHT if u.hidden else m.sight2):
				vis = true
				u.seer = m
				break
		if not vis and not u.hidden:
			for cp in points:
				if cp.owner == t and cp.pos.distance_squared_to(p) < 640000.0:
					vis = true
					break
		u.seen = vis


## Nebel oder Asteroidenfeld an dieser Stelle, sonst -1.
func zone_at(p: Vector2) -> int:
	for z in zones:
		if z.pos.distance_squared_to(p) < z.r2:
			return z.kind
	return -1


# ------------------------------------------------------------------ Bewegung

## Hält Schiffe auseinander. Kleine fliegen über und unter großen hindurch.
func _separate() -> void:
	if tick % 3 != 0:
		return
	_grid.clear()
	for u in units:
		if u.def.role == ShipDef.Role.DRONE:
			continue
		var small := u.def.tier == 0
		var cell := 70.0 if small else CELL
		var k := int(u.pos.x / cell) + int(u.pos.y / cell) * 128 + (0 if small else 65536)
		if _grid.has(k):
			_grid[k].append(u)
		else:
			_grid[k] = [u]
	for k: int in _grid:
		var a: Array = _grid[k]
		var n := a.size()
		for i in n:
			var u: Unit = a[i]
			for j in range(i + 1, n):
				_push_pair(u, a[j])
		for off: int in [1, 127, 128, 129]:
			var b: Variant = _grid.get(k + off)
			if b != null:
				for u: Unit in a:
					for o: Unit in b:
						_push_pair(u, o)


func _push_pair(a: Unit, b: Unit) -> void:
	var d := a.pos - b.pos
	var room := a.reach_own + b.reach_own
	if d.length_squared() >= room * room:
		return
	var r := a.radius + b.radius
	# Lange Schiffe brauchen nach vorn und hinten mehr Platz als zur Seite.
	var e := d.rotated(-a.rot)
	e.x *= r / maxf(r, room)
	var l2 := e.length_squared()
	if l2 >= r * r:
		return
	var l := sqrt(l2)
	var n := d.normalized() if l > 0.5 else Vector2.from_angle(a.id * 2.4)
	var f := (r - l) * 3.0
	var ma := a.def.radius * a.def.radius
	var mb := b.def.radius * b.def.radius
	if a.def.speed <= 0.0:
		if b.def.speed > 0.0:
			b.push -= n * f
	elif b.def.speed <= 0.0:
		a.push += n * f
	else:
		a.push += n * f * mb / (ma + mb)
		b.push -= n * f * ma / (ma + mb)


func _step_unit(u: Unit) -> void:
	u.prev_pos = u.pos
	u.prev_rot = u.rot
	u.flash = maxf(0.0, u.flash - STEP * 5.0)
	u.reveal = maxf(0.0, u.reveal - STEP)
	if u.def.regen > 0.0 and u.hull < u.hull_max and u.building <= 0.0:
		u.hull = minf(u.hull_max, u.hull + u.hull_max * u.def.regen * STEP)
	if u.shield_max > 0.0:
		if u.shield_wait > 0.0:
			u.shield_wait -= STEP
		elif u.shield < u.shield_max:
			u.shield = minf(u.shield_max, u.shield + u.shield_max * 0.05 * STEP)
	match u.def.role:
		ShipDef.Role.DRONE:
			_step_drone(u)
		ShipDef.Role.STATION:
			_step_station(u)
		ShipDef.Role.TOWER:
			_step_tower(u)
		_:
			_step_ship(u)


func _step_station(u: Unit) -> void:
	_acquire(u)
	_weapons(u)
	if u.shield_wait <= 0.0 and u.hull < u.hull_max:
		u.hull = minf(u.hull_max, u.hull + u.hull_max * 0.002 * STEP)
	if tick % 15 == u.team:
		for o: Unit in team_units[u.team]:
			if o != u and o.hull < o.hull_max and o.building <= 0.0 and o.pos.distance_squared_to(u.pos) < 480.0 * 480.0:
				o.hull = minf(o.hull_max, o.hull + o.hull_max * 0.03 * 0.5)


func _step_tower(u: Unit) -> void:
	if u.building > 0.0:
		u.building -= STEP
		u.hull = minf(u.hull_max, u.hull + u.hull_max * 0.8 * STEP / u.def.build_time)
		if u.building <= 0.0:
			ev(Ev.TOWER, u.pos, Catalog.TOWERS.find_custom(func(d: ShipDef) -> bool: return d.id == u.def.id), u.team)
		return
	_acquire(u)
	if u.target != null:
		u.rot += clampf(wrapf((u.target.pos - u.pos).angle() - u.rot, -PI, PI), -u.def.turn * STEP, u.def.turn * STEP)
	_weapons(u)
	if u.shield_wait <= 0.0 and u.hull < u.hull_max:
		u.hull = minf(u.hull_max, u.hull + u.hull_max * 0.006 * STEP)


func _step_ship(u: Unit) -> void:
	if u.home != null and not u.home.alive:
		u.home = null   # verwaiste Jäger gehören ab jetzt zur Flotte
	if u.def.wing != null:
		_hangar(u)
	if u.def.aura > 0.0 and tick % 30 == u.id % 30:
		for o: Unit in team_units[u.team]:
			if o.shield < o.shield_max and o.def.role == ShipDef.Role.WARSHIP and o.pos.distance_squared_to(u.pos) < AURA * AURA:
				o.shield = minf(o.shield_max, o.shield + o.shield_max * u.def.aura)
	if u.order != Unit.Order.RETREAT:
		_acquire(u)
	else:
		_acquire_near(u)

	var dest := u.goal
	var face := u.goal_rot
	var cap := u.def.speed
	var fighting := false
	if u.escaping():
		cap *= 1.3 if u.def.tier == ShipDef.Tier.SMALL else 1.12
	if u.zone == Zone.Kind.BELT and u.def.tier != ShipDef.Tier.SMALL:
		cap *= 0.65
	if u.home != null and u.target == null:
		dest = u.home.pos + Vector2.from_angle(u.id * 1.7 + time * 0.5) * (u.home.def.radius + 60.0)
		face = u.home.rot
	elif u.target != null and u.order != Unit.Order.RETREAT and u.order != Unit.Order.HOLD and u.engage \
			and (u.order != Unit.Order.IDLE or u.home != null or u.target == u.forced or _near_post(u)):
		fighting = true
	elif u.order == Unit.Order.MOVE and not u.escaping():
		cap = minf(cap, u.pace)
	elif u.order == Unit.Order.HOLD and u.target != null:
		face = (u.target.pos - u.pos).angle()

	if fighting:
		var d := u.target.pos - u.pos
		var dist := d.length()
		if u.def.tier == ShipDef.Tier.SMALL and u.def.row == 0:
			# Jäger: anfliegen, durchziehen, wenden.
			if u.passing:
				dest = u.pos + Vector2.from_angle(u.rot) * 200.0
				if dist > 210.0 + u.target.def.radius:
					u.passing = false
			else:
				dest = u.target.pos
				if dist < 60.0 + u.target.def.radius * 0.6:
					u.passing = true
			_fly(u, dest, cap, INF, false)
		else:
			var want := u.def.fight_distance() + u.target.def.radius * 0.7
			if dist > want:
				_fly(u, u.target.pos, minf(cap, u.pace * 1.15), INF, false)
			elif u.def.tier == ShipDef.Tier.MID and u.def.weapons[0].kind != WeaponDef.Kind.BEAM and u.target.def.speed > 0.0:
				# Mittlere Schiffe umkreisen ihr Ziel und zeigen ihm die Breitseite.
				var side := 1.0 if u.id % 2 == 0 else -1.0
				_fly(u, u.pos + d.rotated(side * (PI * 0.5 + (0.6 if dist < want * 0.6 else -0.12))), cap * 0.42, INF, false)
			else:
				_brake(u, d.angle())
	else:
		var d := dest - u.pos
		var dist := d.length()
		if dist < 7.0 + u.def.radius * 0.12:
			_brake(u, face)
			if u.order == Unit.Order.MOVE or u.order == Unit.Order.RETREAT:
				u.order = Unit.Order.IDLE
				u.engage = true
				u.pace = INF
		else:
			# Freie Strecke: Reiseantrieb, bis Gegner oder Ziel nahe sind.
			var calm := dist > 420.0 and u.target == null and u.shield_wait <= 0.0 and u.home == null \
				and not (u.zone == Zone.Kind.BELT and u.def.tier != ShipDef.Tier.SMALL)
			u.cruise = move_toward(u.cruise, 1.0 if calm else 0.0, STEP * (0.6 if calm else 2.0))
			_fly(u, dest, cap * (1.0 + CRUISE * u.cruise), dist, true)
	if fighting:
		u.cruise = 0.0
	_weapons(u)


## Ohne Angriffsbefehl bleibt ein Schiff bei seinem Posten und jagt niemandem hinterher.
func _near_post(u: Unit) -> bool:
	var leash := u.def.reach() + 170.0
	return u.target.pos.distance_squared_to(u.goal) < leash * leash


## Fliegt vorwärts auf ein Ziel zu. arrive bremst rechtzeitig ab.
func _fly(u: Unit, dest: Vector2, cap: float, dist: float, arrive: bool) -> void:
	var d := dest - u.pos
	var diff := wrapf(d.angle() - u.rot, -PI, PI)
	u.rot += clampf(diff, -u.def.turn * STEP, u.def.turn * STEP)
	var v := cap * clampf(1.15 - absf(diff) * 0.75, 0.0 if u.def.tier > 0 else 0.55, 1.0)
	if arrive:
		v = minf(v, dist * 1.3 + 4.0)
		if dist < u.def.length * 1.2 and absf(diff) > 0.5:
			# Kurze Korrekturen seitlich treiben statt Kreise fliegen.
			u.vel = u.vel.lerp(d / dist * minf(cap * 0.45, dist * 1.5), 4.0 * STEP)
			_advance(u)
			return
	u.vel = u.vel.lerp(Vector2.from_angle(u.rot) * v, clampf((2.6 if u.def.tier == 0 else 1.5) * STEP, 0, 1))
	_advance(u)


func _brake(u: Unit, face: float) -> void:
	var diff := wrapf(face - u.rot, -PI, PI)
	u.rot += clampf(diff, -u.def.turn * STEP, u.def.turn * STEP)
	u.vel *= 1.0 - 2.2 * STEP
	_advance(u)


func _advance(u: Unit) -> void:
	u.pos += (u.vel + u.push * 3.0) * STEP
	u.push *= 0.72
	u.pos = u.pos.clamp(bounds.position, bounds.end)


func _hangar(u: Unit) -> void:
	u.wing_t += STEP
	if u.wing_t >= u.def.wing_interval:
		u.wing_t = 0.0
		if u.wing_n < u.def.wing_max:
			for k in 3:
				var f := _add(u.def.wing, u.team, u.pos + Vector2.from_angle(u.rot + PI * 0.5) * (k - 1) * 40.0, u.rot)
				f.home = u
				f.vel = Vector2.from_angle(u.rot) * 120.0
				u.wing_n += 1
			ev(Ev.SPAWN, u.pos, u.team)
	if tick % 30 == u.id % 30:
		for o: Unit in team_units[u.team]:
			if o != u and o.pos.distance_squared_to(u.pos) < 260.0 * 260.0:
				o.hull = minf(o.hull_max, o.hull + o.hull_max * 0.012)


func _step_drone(u: Unit) -> void:
	var ts := teams[u.team]
	match u.drone_state:
		Unit.DroneState.TO_ROCK:
			if u.rock == null or u.rock.ore <= 0.0:
				_pick_rock(u)
				if u.rock == null:
					_brake(u, u.rot)
					return
			var d := u.rock.pos - u.pos
			var stop := 52.0 * u.rock.size + 22.0
			if d.length() < stop + 14.0:
				u.drone_state = Unit.DroneState.MINING
				u.drone_t = 0.0
			else:
				var side := Vector2.from_angle(u.id * 2.1) * stop
				_fly(u, u.rock.pos + side * 0.8, u.def.speed, INF, false)
		Unit.DroneState.MINING:
			_brake(u, (u.rock.pos - u.pos).angle())
			u.drone_t += STEP
			if u.drone_t >= 3.0 or u.rock.ore <= 0.0:
				var take := minf(36.0 * (1.0 + 0.12 * (ts.levels[Catalog.Up.MINING] - 1)), u.rock.ore)
				u.rock.ore -= take
				u.cargo = take
				u.drone_state = Unit.DroneState.RETURN
				if u.rock.ore <= 0.0:
					_leave_rock(u)
		Unit.DroneState.RETURN:
			var st := ts.station
			if u.pos.distance_to(st.pos) < 120.0:
				var got := u.cargo * ts.income_factor * ts.mod_income
				ts.ore += got
				ts.mined += got
				u.cargo = 0.0
				u.drone_state = Unit.DroneState.TO_ROCK
				_leave_rock(u)
				_pick_rock(u)
			else:
				_fly(u, st.pos, u.def.speed, INF, false)


func _leave_rock(u: Unit) -> void:
	if u.rock != null:
		u.rock.miners[u.team] -= 1
		u.rock = null


func _pick_rock(u: Unit) -> void:
	var st := teams[u.team].station.pos
	var best: OreField = null
	var bs := INF
	for r in rocks:
		if r.ore < 20.0:
			continue
		var s := r.pos.distance_to(st) + r.miners[u.team] * 170.0 + r.miners[1 - u.team] * 260.0
		if s < bs:
			bs = s
			best = r
	u.rock = best
	if best != null:
		best.miners[u.team] += 1


# ------------------------------------------------------------------ Kampf

func _valid(u: Unit, t: Unit) -> bool:
	return t != null and t.alive and t.seen and t.team != u.team


## Hauptziel und Nebenziel suchen, zeitlich über die Schiffe verteilt.
func _acquire(u: Unit) -> void:
	if u.target != null and not _valid(u, u.target):
		u.target = null
	if u.target2 != null and not u.target2.alive:
		u.target2 = null
	if u.forced != null:
		if u.forced.alive and (u.forced.seen or u.order == Unit.Order.ATTACK):
			u.target = u.forced if u.forced.seen else null
			if u.target == null:
				u.goal = u.forced.pos
		else:
			u.forced = null
			if u.order == Unit.Order.ATTACK:
				u.order = Unit.Order.IDLE
				u.goal = u.pos
				u.goal_rot = u.rot
	u.scan -= STEP
	if u.scan > 0.0:
		return
	u.scan = 0.35
	var look := u.def.reach() + 170.0
	if u.def.speed <= 0.0:
		look = u.def.reach() + 60.0
	elif u.home != null:
		look = 620.0
	_find(u, look)


## Auf dem Rückzug nur schießen, was ohnehin in Reichweite ist.
func _acquire_near(u: Unit) -> void:
	if u.target != null and not _valid(u, u.target):
		u.target = null
	if u.target2 != null and not u.target2.alive:
		u.target2 = null
	u.scan -= STEP
	if u.scan <= 0.0:
		u.scan = 0.5
		_find(u, u.def.reach())


func _find(u: Unit, look: float) -> void:
	var best: Unit = null
	var bs := INF
	var best2: Unit = null
	var bs2 := 340.0 * 340.0
	var main := u.def.weapons[0]
	var p := u.pos
	var look2 := look + 100.0
	look2 *= look2
	var small := main.versus[0]
	var mid := main.versus[1]
	var large := main.versus[2]
	for o: Unit in team_units[1 - u.team]:
		if not o.seen or not o.alive:
			continue
		var d2 := p.distance_squared_to(o.pos)
		if d2 > look2:
			continue
		var tier := o.def.tier
		if tier == 0 and d2 < bs2:
			bs2 = d2
			best2 = o
		var fit := small if tier == 0 else (mid if tier == 1 else large)
		# Nah und passend zur Waffe schlägt weit und unpassend.
		var s := d2 / (fit * fit)
		if o == u.target:
			s *= 0.6
		if o.def.role == ShipDef.Role.DRONE:
			s *= 3.0
		elif o.def.speed <= 0.0:
			s *= 1.6 if o.def.role == ShipDef.Role.STATION else 1.2
		if s < bs and sqrt(d2) - o.def.radius < look:
			bs = s
			best = o
	u.target2 = best2 if best2 != null else best
	if u.forced == null:
		u.target = best


func _weapons(u: Unit) -> void:
	var ws := u.def.weapons
	var ts := teams[u.team]
	var rate := STEP * (1.6 if ts.volley_t > 0.0 else 1.0)
	for i in ws.size():
		if u.cds[i] > 0.0:
			u.cds[i] -= rate
			continue
		var w := ws[i]
		var t := u.target2 if w.secondary else u.target
		if t == null or not t.alive or not t.seen:
			continue
		var d := t.pos - u.pos
		var reach := w.reach + t.def.radius * 0.8
		if d.length_squared() > reach * reach:
			# Hauptziel zu weit weg: solange auf das Nächste schießen.
			t = u.target2
			if t == null or w.secondary:
				continue
			d = t.pos - u.pos
			if d.length_squared() > w.reach * w.reach:
				continue
		if u.def.row == 0 and absf(wrapf(d.angle() - u.rot, -PI, PI)) > 0.5:
			continue   # Jäger schießen nur nach vorn
		if u.def.role == ShipDef.Role.TOWER and absf(wrapf(d.angle() - u.rot, -PI, PI)) > 0.3:
			continue
		if w.kind == WeaponDef.Kind.BEAM and absf(wrapf(d.angle() - u.rot, -PI, PI)) > 0.2:
			continue
		var m := w.mounts[u.mount % w.mounts.size()] * u.def.length
		u.mount += 1
		var factor := ts.damage_factor()
		if u.def.role == ShipDef.Role.STATION:
			factor *= 1.0 + 0.25 * (ts.levels[Catalog.Up.YARD] - 1)
		_shoot(u.pos + m.rotated(u.rot), t, w, u.team, factor)
		u.reveal = 2.5
		u.bursts[i] += 1
		u.cds[i] = w.burst_gap
		if u.bursts[i] >= w.burst:
			u.bursts[i] = 0
			u.cds[i] = w.cooldown * rng.randf_range(0.92, 1.08)


func _shoot(from: Vector2, t: Unit, w: WeaponDef, team: int, factor: float) -> void:
	var dmg := w.damage * factor * w.versus[t.def.tier]
	if w.kind == WeaponDef.Kind.BEAM:
		ev(Ev.BEAM, from, t.pos.x, t.pos.y, team)
		_damage(t, dmg, team, from)
		return
	if shot_n >= MAX_SHOTS:
		_damage(t, dmg, team, from)   # Pool voll: Treffer ohne sichtbares Geschoss
		return
	var i := shot_n
	shot_n += 1
	var aim := t.pos + t.vel * (from.distance_to(t.pos) / w.shot_speed)
	var dir := (aim - from).normalized()
	var dodge := t.def.evasion + (0.2 if t.escaping() and t.def.tier == ShipDef.Tier.SMALL else 0.0)
	if w.kind == WeaponDef.Kind.FLAK or w.kind == WeaponDef.Kind.ROCKET:
		dodge = 0.35 if t.escaping() and t.def.tier == ShipDef.Tier.SMALL else 0.0
	if t.zone == Zone.Kind.BELT and t.def.tier == ShipDef.Tier.SMALL:
		dodge += 0.18
	var miss := rng.randf() < dodge
	if miss:
		dir = dir.rotated(rng.randf_range(0.05, 0.13) * (1.0 if rng.randf() < 0.5 else -1.0))
	if w.kind == WeaponDef.Kind.ROCKET:
		dir = dir.rotated(rng.randf_range(-0.9, 0.9))
	shot_pos[i] = from
	shot_vel[i] = dir * w.shot_speed
	shot_ttl[i] = w.reach * (1.15 if miss else 1.8) / w.shot_speed
	shot_dmg[i] = dmg
	shot_kind[i] = w.kind
	shot_team[i] = team
	shot_weapon[i] = w
	shot_target[i] = null if miss else t
	ev(Ev.SHOT, from, w.kind, team, dir.angle())


func _step_shots() -> void:
	var i := 0
	while i < shot_n:
		var p := shot_pos[i]
		var v := shot_vel[i]
		var t := shot_target[i]
		var gone := false
		shot_ttl[i] -= STEP
		if t != null:
			if not t.alive:
				shot_target[i] = null
				shot_ttl[i] = minf(shot_ttl[i], 0.25)
			else:
				var d := t.pos - p
				var l := d.length()
				var sp := v.length()
				if l < t.def.radius * 0.55 + sp * STEP:
					_damage(t, shot_dmg[i], shot_team[i], p)
					gone = true
				elif shot_kind[i] == WeaponDef.Kind.ROCKET:
					v = v.rotated(clampf(v.angle_to(d), -4.2 * STEP, 4.2 * STEP))
				else:
					v = d * (sp / l)
		if gone or shot_ttl[i] <= 0.0:
			shot_n -= 1
			var n := shot_n
			shot_pos[i] = shot_pos[n]
			shot_vel[i] = shot_vel[n]
			shot_ttl[i] = shot_ttl[n]
			shot_dmg[i] = shot_dmg[n]
			shot_kind[i] = shot_kind[n]
			shot_team[i] = shot_team[n]
			shot_weapon[i] = shot_weapon[n]
			shot_target[i] = shot_target[n]
			shot_target[n] = null
			continue
		shot_pos[i] = p + v * STEP
		shot_vel[i] = v
		i += 1


func _damage(t: Unit, dmg: float, by: int, from: Vector2) -> void:
	if not t.alive or winner >= 0:
		return
	if t.def.role == ShipDef.Role.STATION and time > siege_start:
		dmg *= 1.0 + (time - siege_start) / 60.0 * 0.25   # lange Belagerungen enden
	teams[by].damage += dmg
	t.shield_wait = 4.0
	t.hit_dir = (from - t.pos).angle()
	if t.shield > 0.0:
		var s := minf(t.shield, dmg)
		t.shield -= s
		dmg -= s
		ev(Ev.SHIELD_HIT, t.pos, t.def.radius * 1.35, t.hit_dir, t.team)
	if dmg > 0.0:
		t.hull -= dmg
		t.flash = 1.0
		ev(Ev.HIT, t.pos + Vector2.from_angle(t.hit_dir) * t.def.radius * 0.5, dmg, t.team, t.def.tier)
	if t.def.role != ShipDef.Role.WARSHIP and teams[t.team].alarm_t <= 0.0:
		teams[t.team].alarm_t = 14.0
		ev(Ev.ALARM, t.pos, t.team, t.def.role)
	if t.hull <= 0.0:
		_kill(t, by)


func _kill(t: Unit, by: int) -> void:
	t.alive = false
	teams[by].kills += 1
	fallen.append(t)
	ev(Ev.BOOM, t.pos, t.def.length, t.team, t.def.tier)
	if t.def.role == ShipDef.Role.WARSHIP and t.home == null:
		teams[t.team].lost += 1
	if t.home != null:
		t.home.wing_n -= 1
	_leave_rock(t)
	if t.def.role == ShipDef.Role.STATION:
		winner = by


func _step_strikes() -> void:
	for i in range(strikes.size() - 1, -1, -1):
		var s: Array = strikes[i]
		s[0] -= STEP
		if s[0] <= 0.0:
			var p: Vector2 = s[1]
			ev(Ev.STRIKE, p, s[2])
			for u: Unit in team_units[1 - s[2]].duplicate():
				var d := maxf(0.0, u.pos.distance_to(p) - u.def.radius * 0.6)
				if d < 210.0:
					_damage(u, 620.0 * (1.0 - 0.55 * d / 210.0), s[2], p)
			strikes.remove_at(i)


## Entfernt zerstörte Schiffe, nachdem alle fertig gerechnet haben.
func _sweep() -> void:
	var dirty := false
	for u in units:
		if not u.alive:
			dirty = true
			break
	if not dirty:
		return
	units = units.filter(func(u: Unit) -> bool: return u.alive)
	for u in fallen:
		u.rock = null
	for t in 2:
		for u: Unit in team_units[t]:
			if not u.alive:
				by_id.erase(u.id)
				u.target = null
				u.target2 = null
				u.forced = null
				u.seer = null
		team_units[t] = team_units[t].filter(func(u: Unit) -> bool: return u.alive)
	for u in units:
		if u.target != null and not u.target.alive:
			u.target = null
		if u.target2 != null and not u.target2.alive:
			u.target2 = null
