class_name AiCommander
extends RefCounted
## Gegner-KI. Denkt in festen Abständen und benutzt nur die Befehle von BattleSim.
##
## Schleife pro Denkschritt:
##   1. Lage: eigene Stärke, gesichtete Feinde, Bedrohung eigener Anlagen
##   2. Wirtschaft: Ausbau, Schiffe oder Türme, je nach Sparziel
##   3. Stoßtrupps: kleine Schiffe nehmen Planeten, sperren Routen und jagen Drohnen
##   4. Hauptflotte: Sammeln an der Front -> Angriff -> Rückzug, dazwischen Verteidigung
##   5. Module mit Ziel: Sonden, Orbitalschläge, Notsprünge. Alles andere macht die Mannschaft selbst.

enum State { GATHER, ATTACK, DEFEND, RETREAT }

class Profile:
	var title := ""
	var aggression := 0.5   ## früher und mit weniger Übermacht angreifen
	var greed := 0.5        ## Ausbau vor Schiffen
	var likes := PackedFloat32Array([1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
	func _init(t := "", a := 0.5, g := 0.5, l := []) -> void:
		title = t
		aggression = a
		greed = g
		likes = PackedFloat32Array(l)

static func profiles() -> Array[Profile]:
	return [
		Profile.new("Schwarm", 0.85, 0.3, [2.4, 1.8, 1.4, 1.0, 1.4, 0.7, 1.0, 1.2, 0.5, 0.4]),
		Profile.new("Linie", 0.55, 0.5, [0.8, 1.0, 1.8, 1.1, 1.5, 1.6, 1.2, 0.7, 1.4, 1.0]),
		Profile.new("Belagerer", 0.4, 0.7, [0.8, 1.0, 1.2, 2.0, 0.9, 1.0, 1.3, 1.0, 1.3, 1.5]),
	]

## Schwierigkeit: Einkommen, Denkpause, Lust auf Blockaden, Schonfrist, Geschick mit Modulen.
const LEVELS := [
	{"title": "Leicht", "income": 0.65, "think": 2.6, "net": 0.0, "start": 60.0, "wit": 0.03},
	{"title": "Normal", "income": 0.95, "think": 1.4, "net": 0.35, "start": 20.0, "wit": 0.2},
	{"title": "Schwer", "income": 1.25, "think": 0.8, "net": 0.6, "start": 0.0, "wit": 1.0},
	{"title": "Extrem", "income": 1.55, "think": 0.5, "net": 0.8, "start": 0.0, "wit": 1.0},
]

const FOE := -2   ## für _borders(): irgendein Gegner

var sim: BattleSim
var team := 1
var side := 1
var prey := 0                 ## Mannschaft, gegen die es gerade geht
var prey_t := 150.0           ## so lange noch, dann wird neu überlegt
var p: Profile
var level := 1
var state := State.GATHER
var think := 1.0
var rng := RandomNumberGenerator.new()
var want_ship := -1
var want_up := -1
var want_tower := -1
var squads := 1
var objective := Vector2.ZERO
var target_unit: Unit
var known_foe := 0.0          ## Schätzung der feindlichen Stärke
var foe_mix := PackedFloat32Array([1, 1, 1])
var order_t := 0.0
var raid_t := PackedFloat32Array([0, 0, 0, 0])
var raid_cell := PackedInt32Array([-1, -1, -1, -1])
var net_t := 200.0            ## frühestens dann wieder eine Blockade
var state_t := 0.0
var first_power := 0.0         ## Stärke der Startflotte
var hold_t := 0.0             ## so lange wartet Verstärkung schon im Hyperraum


func _init(s: BattleSim = null, t := 1, profile := 0, difficulty := 1, seed_value := 1) -> void:
	if s == null:   # wird gerade aufgetaut
		return
	sim = s
	team = t
	side = sim.teams[t].side
	prey = sim.teams.find(sim.rival(t, sim.teams[t].station.pos))
	p = profiles()[profile % 3]
	level = clampi(difficulty, 0, LEVELS.size() - 1)
	rng.seed = seed_value * 31 + t
	sim.teams[t].income_factor = LEVELS[level].income
	sim.teams[t].auto = false   # setzt ihre Schiffe selbst ein
	sim.teams[t].wit = LEVELS[level].wit
	first_power = _power(sim.warships(t))
	for i in sim.teams[t].pool.size():
		first_power += sim.teams[t].pool[i] * sim.teams[t].ships[i].cost
	squads = clampi(int(sim.cells.size() * 2.0 / sim.teams.size()) / 6, 1, 3)


func step(dt: float) -> void:
	think -= dt
	if think > 0.0 or sim.winner >= 0:
		return
	var gap: float = LEVELS[level].think
	think = gap * rng.randf_range(0.8, 1.2)
	state_t += gap
	order_t -= gap
	net_t -= gap
	for i in 4:
		raid_t[i] -= gap
	if not sim.teams[team].alive:
		return
	prey_t -= gap
	if not sim.teams[prey].alive or (prey_t <= 0.0 and state != State.ATTACK):
		_choose()
	_look()
	_spend()
	_raid()
	_command()
	_tricks()
	_deploy()


## Gegen wen es als Nächstes geht: gern nah und gern schwach. Wechselt nicht bei jeder Kleinigkeit.
func _choose() -> void:
	prey_t = rng.randf_range(100.0, 170.0)
	if level >= 2:   # Gute Gegner schießen gezielt: mal auf den Schild, mal auf Geschütze oder Antrieb.
		sim.teams[team].focus = [-1, Unit.Part.SHIELD, Unit.Part.GUNS, Unit.Part.ENGINE][rng.randi() % 4 if level == 2 else 1 + rng.randi() % 3]
	var bs := INF
	var old := prey
	for t in sim.teams.size():
		var ts := sim.teams[t]
		if ts.side == side or not ts.alive:
			continue
		var s := ts.station.pos.distance_to(sim.teams[team].station.pos) / sim.size.length()
		s += 0.35 * ts.sectors / sim.share() + rng.randf() * 0.15 - (0.12 if t == old else 0.0)
		if s < bs:
			bs = s
			prey = t


func _main() -> Array[Unit]:
	return sim.warships(team).filter(func(u: Unit) -> bool: return u.group == 0)


func _power(list: Array) -> float:
	var s := 0.0
	for u: Unit in list:
		s += u.strength()
	return s


## Wert der Schiffe, die im Hyperraum warten.
func _reserve() -> float:
	var ts := sim.teams[team]
	var s := 0.0
	for i in ts.pool.size():
		s += ts.pool[i] * ts.ships[i].cost
	return s


## Klar unterlegen: nichts einzeln verheizen, an der Werft sammeln.
func _weak() -> bool:
	return sim.time > 60.0 and _power(sim.warships(team)) < known_foe * 0.6


func _foes_near(at: Vector2, r: float) -> Array[Unit]:
	var out: Array[Unit] = []
	for u: Unit in sim.against(team):
		if u.seen_by(side) and (u.def.role == ShipDef.Role.WARSHIP or u.def.role == ShipDef.Role.TOWER) and u.pos.distance_squared_to(at) < r * r:
			out.append(u)
	return out


## Vorderster eigener Planet, sonst der Platz vor der Werft.
func _front() -> Vector2:
	var st := sim.teams[team].station.pos
	var foe := sim.teams[prey].station.pos
	var best := st + (foe - st).normalized() * 700.0
	var bd := INF
	if _weak():
		return best
	for cp in sim.points:
		if cp.owner == team and cp.linked:
			var d := cp.pos.distance_to(foe) + cp.pos.distance_to(st) * 0.45
			if d < bd:
				bd = d
				best = cp.pos + (st - cp.pos).normalized() * (cp.r + 90.0)
	return best


func _borders(c: int, who: int) -> int:
	var n := 0
	for o in sim.neighbours(c):
		if (sim.holds(team, o) if who == team else (sim.hostile(team, sim.cell_owner(o)) if who == FOE else sim.cell_owner(o) == who)):
			n += 1
	return n


# ---------------------------------------------------------------- 1. Lage

func _look() -> void:
	var now := 0.0
	for u: Unit in sim.against(team):
		if u.seen_by(side) and u.def.role == ShipDef.Role.WARSHIP:
			var s := u.strength()
			now += s if u.team == prey else s * 0.25   # Die anderen haben auch noch andere Sorgen.
			foe_mix[u.def.tier] += s * 0.02
	for i in 3:
		foe_mix[i] = maxf(1.0, foe_mix[i] * 0.97)
	known_foe = maxf(now, known_foe * 0.992)


# ---------------------------------------------------------------- 2. Wirtschaft

func _spend() -> void:
	var ts := sim.teams[team]
	if sim.time < LEVELS[level].start * 0.5:
		return
	for guard in 4:
		if want_up < 0 and want_ship < 0 and want_tower < 0:
			_plan(ts)
		if want_tower >= 0:
			if ts.ore < ts.towers[want_tower].cost:
				break
			_place_tower(want_tower)
			want_tower = -1
		elif want_up >= 0:
			if ts.up_left[want_up] > 0.0 or ts.upgrade_cost(want_up) == 0:
				want_up = -1
			elif sim.tell(&"upgrade", [team, want_up]):
				want_up = -1
			else:
				break
		elif want_ship >= 0:
			if sim.supply(team) + ts.ships[want_ship].supply > ts.supply_max or ts.queue.size() >= 5:
				want_ship = -1
				if ts.levels[Catalog.Up.COMMAND] < 6 and ts.queue.size() < 5 and ts.up_left[Catalog.Up.COMMAND] <= 0.0:
					want_up = Catalog.Up.COMMAND
				else:
					break
			elif sim.tell(&"build", [team, want_ship]):
				want_ship = -1
			else:
				break
	# Not am Tor: Sparziel aufgeben und sofort Schiffe bauen.
	if state == State.DEFEND and want_up >= 0:
		want_up = -1
	if state == State.DEFEND and want_ship >= 0 and ts.ships[want_ship].mega:
		want_ship = -1


## Anlagen: Geschütze und Schilde an die Grenze, Bergwerke ins Hinterland, Minen auf den Weg des Gegners.
func _place_tower(kind: int) -> void:
	var foe := sim.teams[prey].station.pos
	var duty := sim.teams[team].towers[kind].duty
	if duty == ShipDef.Duty.DIG:
		var free := sim.free_rocks(team)
		var safe: OreField = null
		var far := -INF
		for f in free:   # möglichst weit weg vom Gegner
			var d := f.pos.distance_to(foe) + rng.randf() * 600.0
			if d > far and sim.tower_problem(team, kind, f.pos) == "":
				far = d
				safe = f
		if safe != null:
			sim.tell(&"build_tower", [team, kind, safe.pos])
		return
	var best := -1
	var bs := 0.4
	for cp in sim.points:
		if cp.owner != team or not cp.linked:
			continue
		var edge := _borders(cp.cell, FOE) * 1.5 + _borders(cp.cell, -1) * 0.4
		var s := edge + (1.0 if cp.kind != ControlPoint.Kind.REACTOR else 0.3)
		match duty:
			ShipDef.Duty.SHIELD:
				if sim.towers_in(team, cp.cell, duty) > 0:
					continue
				s += sim.towers_in(team, cp.cell) * 0.6
			_:
				s -= sim.towers_in(team, cp.cell) * 0.9
		s += rng.randf() * 0.8
		if s > bs:
			bs = s
			best = cp.cell
	if best < 0 and duty == ShipDef.Duty.SHIELD:
		return
	var home := sim.teams[team].station.pos
	var at: Vector2 = sim.cells[best].pos if best >= 0 else home
	for i in 12:
		var dir := (foe - at).normalized().rotated(rng.randf_range(-1.3, 1.3))
		var far: float = rng.randf_range(420, 560) if best < 0 else sim.cells[best].r + rng.randf_range(70, 200)
		if duty == ShipDef.Duty.MINES:
			far = rng.randf_range(560, 900)
		if sim.tell(&"build_tower", [team, kind, at + dir * far]):
			return


func _tower_count() -> int:
	var n := 0
	for u: Unit in sim.team_units[team]:
		if u.def.role == ShipDef.Role.TOWER:
			n += 1
	return n


func _plan(ts: TeamState) -> void:
	var minutes := sim.time / 60.0
	var army := _power(sim.warships(team))
	var danger := known_foe > army * 1.3 or state == State.DEFEND
	var U := Catalog.Up
	var due := {
		U.MINING: 1.0 + minutes * (0.7 + p.greed * 0.6),
		U.YARD: 1.0 + minutes * (0.30 + p.greed * 0.12),
		U.REACTOR: 1.0 + minutes * 0.24,
		U.WEAPONS: 1.0 + minutes * 0.32,
		U.SHIELDS: 1.0 + minutes * 0.30,
		U.ARMOR: 1.0 + minutes * 0.26,
		U.ENGINES: 1.0 + minutes * 0.14,
		U.LAB: 1.0 + (minutes - 2.5) * 0.42,
		U.MEGA: 1.0 + (minutes - 5.5) * 0.6 if level >= 1 else 0.0,
	}
	if not danger or minutes > 4.0:
		# Unter Druck nur das Nötigste nachholen.
		var best := -1
		var gap := 0.7 - p.greed * 0.3 + (0.9 if danger else 0.0)
		for i: int in due:
			if ts.upgrade_lock(i) == "" and ts.levels[i] < Catalog.UPGRADES[i].max_level() and ts.up_left[i] <= 0.0 and due[i] - ts.levels[i] > gap:
				gap = due[i] - ts.levels[i]
				best = i
		if best >= 0 and (army > 500.0 + minutes * 260.0 or (danger and state != State.DEFEND and not _weak())):
			want_up = best
			return
	# Megaschiff: spart darauf, solange die Flotte allein zurechtkommt.
	if not danger and ts.levels[U.MEGA] > 1 and sim.megas(team) == 0 and army > known_foe * 0.9 and rng.randf() < 0.6:
		for i in ts.ships.size():
			if ts.ships[i].mega and sim.supply(team) + ts.ships[i].supply <= ts.supply_max:
				want_ship = i
				return
			elif ts.ships[i].mega and ts.supply_max >= 90 and ts.ore > ts.ships[i].cost:
				return   # das Geld ist da, nur der Platz fehlt noch: nichts Kleines mehr nachbauen
	var want := minf(4.0 + sim.share() * 0.75, (minutes - 1.0) * (0.5 + p.greed * 1.1) * (0.4 if level == 0 else 1.0))
	if _tower_count() < want and army > 400.0 + minutes * 130.0 and rng.randf() < 0.5:
		var x := rng.randf()
		var digs := 1.0 + mini(ts.sectors - 1, 6) * 0.9
		if x < 0.30 and ts.digs < digs:
			want_tower = 5
		elif x < 0.48 and minutes > 3.0 and ts.sectors > 2:
			want_tower = 3
		elif x < 0.62 and minutes > 2.0 and sim.fields.filter(func(f: MineField) -> bool: return f.team == team).size() < 5:
			want_tower = 4
		else:
			var a := foe_mix[0] * 1.3
			var b := foe_mix[1]
			var c := foe_mix[2] * 1.2
			x = rng.randf() * (a + b + c)
			want_tower = 0 if x < a else (1 if x < a + b else 2)
		return
	# Schiffstyp: Vorliebe, Konter und Erschwinglichkeit
	var total := 0.0
	var w := PackedFloat32Array()
	var sum := foe_mix[0] + foe_mix[1] + foe_mix[2]
	for i in ts.ships.size():
		var d := ts.ships[i]
		var s := 0.0
		if ts.ship_lock(d) == "" and not d.mega:
			var fit := 0.0
			for k in 3:
				fit += d.weapons[0].versus[k] * foe_mix[k] / sum
			s = (p.likes[i] if i < p.likes.size() else 1.4) * fit * fit
			if d.tier == ShipDef.Tier.LARGE:
				s *= 0.5 + minutes * 0.12
			elif d.tier == ShipDef.Tier.SMALL:
				s *= maxf(0.2, 1.15 - minutes * 0.13)
			if danger and d.cost > ts.ore * 1.5 + 650.0:
				s *= 0.1
		w.append(s)
		total += s
	var r := rng.randf() * total
	for i in w.size():
		r -= w[i]
		if r <= 0.0:
			want_ship = i
			return
	want_ship = 0


# ---------------------------------------------------------------- 3. Stoßtrupp

func _raid() -> void:
	var all := sim.warships(team)
	for g in range(1, (1 if _weak() else squads) + 1):
		_squad(g, all)


func _squad(g: int, all: Array[Unit]) -> void:
	var raid: Array[Unit] = all.filter(func(u: Unit) -> bool: return u.group == g)
	var want := 4 if all.size() > 7 + g * 2 else 2
	if raid.size() < want and all.size() >= g * 4 - 2:
		for tier in 2:   # erst kleine, sonst Fregatten
			for u in all:
				if u.group == 0 and u.def.tier == tier and u.def.supply <= 4 and u.def.row > 0 and raid.size() < want:
					u.group = g
					raid.append(u)
	if raid.is_empty() or raid_t[g] > 0.0 or sim.time < LEVELS[level].start:
		return
	raid_t[g] = 4.0
	var c := Vector2.ZERO
	for u in raid:
		c += u.pos
	c /= raid.size()
	if _power(_foes_near(c, 750.0)) > _power(raid) * 0.9:
		sim.tell(&"order_move", [raid, _front(), Formation.Type.RANKS, false])
		raid_cell[g] = -1
		raid_t[g] = 9.0
		return
	var m := raid[0].mission
	if m != null and m.age < 100.0:   # sperrt gerade eine Route
		return
	if net_t <= 0.0 and rng.randf() < LEVELS[level].net * 0.3 and _blockade(raid, c):
		net_t = rng.randf_range(90.0, 180.0)
		raid_cell[g] = -1
		return
	var best: ControlPoint = null
	var bs := INF
	for cp in sim.points:
		if sim.friendly(team, cp.owner) or raid_cell.find(cp.cell) not in [-1, g]:
			continue
		var s := cp.pos.distance_to(c) + cp.pos.distance_to(sim.teams[team].station.pos) * 0.35
		s += _power(_foes_near(cp.pos, 850.0)) * 3.0
		if _borders(cp.cell, team) == 0:
			s += 2100.0   # ohne Verbindung bringt er nichts
		if cp.owner >= 0:
			s += 900.0 if cp.kind == ControlPoint.Kind.TURRET else 350.0
		if cp.cell == raid_cell[g]:
			s -= 800.0
		if s < bs:
			bs = s
			best = cp
	if best == null:
		raid_cell[g] = -1
		# Alles genommen: feindliche Drohnen jagen.
		for u: Unit in sim.against(team):
			if u.def.role == ShipDef.Role.DRONE and u.seen_by(side):
				sim.tell(&"order_attack", [raid, u])
				return
		return
	if best.cell == raid_cell[g] and c.distance_to(best.pos) < best.ring:
		return   # nimmt gerade ein
	raid_cell[g] = best.cell
	sim.tell(&"order_move", [raid, best.pos, Formation.Type.RANKS])


## Sperrt die Route, die dem Gegner am meisten Planeten abschneidet.
func _blockade(raid: Array[Unit], from: Vector2) -> bool:
	if Mission.strength(raid) < Mission.CREW:
		return false
	var best := Vector2.INF
	var bs := 0.0
	for a in sim.cells.size():
		if sim.cell_owner(a) != prey:
			continue
		for b in sim.neighbours(a):
			if b < a or sim.cell_owner(b) != prey or not sim.lane_open(prey, a, b):
				continue
			var mid := (sim.center_of(a) + sim.center_of(b)) * 0.5
			var s := _behind(a, b) * 1500.0 - mid.distance_to(from) * 0.3
			if s > bs and _power(_foes_near(mid, 1000.0)) < _power(raid) * 0.6:
				bs = s
				best = mid
	return best != Vector2.INF and sim.tell(&"order_mission", [Mission.Kind.BLOCK, Mission.plan(sim, Mission.Kind.BLOCK, raid, best)]) != null


## Wie viele Planeten dem Gegner ohne die Route zwischen a und b fehlen würden.
func _behind(a: int, b: int) -> int:
	if sim.home[prey] < 0:   # Er ist eben erst angekommen und hat noch keine Werft.
		return 0
	var done := {sim.home[prey]: true}
	var open := PackedInt32Array([sim.home[prey]])
	while not open.is_empty():
		var c := open[-1]
		open.remove_at(open.size() - 1)
		for n in sim.neighbours(c):
			if not done.has(n) and sim.cell_owner(n) == prey and BattleSim.lane_key(c, n) != BattleSim.lane_key(a, b):
				done[n] = true
				open.append(n)
	return sim.teams[prey].sectors - done.size()


## Feindliche Sperre, die eigene Planeten abschneidet, sonst Vector2.INF.
func _snare() -> Vector2:
	for m in sim.missions:
		if not m.firm or m.side == side:
			continue
		for cp in sim.points:
			if cp.owner == team and not cp.linked and (m.cell == cp.cell or m.lane.x == cp.cell or m.lane.y == cp.cell):
				return m.spot
	return Vector2.INF


# ---------------------------------------------------------------- 4. Hauptflotte

func _command() -> void:
	var main := _main()
	if main.is_empty():
		_enter(State.GATHER)
		return
	var ts := sim.teams[team]
	var gate := _front()
	if gate.distance_squared_to(ts.rally) > 90000.0:
		sim.tell(&"set_rally", [team, gate])   # Verstärkung springt an der Front ein
	var own := _power(main)
	var c := Vector2.ZERO
	for u in main:
		c += u.pos
	c /= main.size()

	# Bedrohung eigener Anlagen
	var threat := Vector2.ZERO
	var tp := 0.0
	var at_home := _foes_near(ts.station.pos, 1300.0)
	if not at_home.is_empty():
		tp = _power(at_home)
		threat = at_home[0].pos
	else:
		for cp in sim.points:
			if cp.owner == team and cp.pos.distance_to(c) < 4600.0:
				var near := _foes_near(cp.pos, 800.0)
				if _power(near) > tp:
					tp = _power(near)
					threat = cp.pos
		if tp < 80.0 and _snare() != Vector2.INF:   # erst die Blockade sprengen
			threat = _snare()
			tp = maxf(100.0, _power(_foes_near(threat, 900.0)))
		if tp < 80.0:   # Bei mir ist Ruhe: Braucht ein Verbündeter Hilfe?
			for o in sim.teams:
				if o.side == side and o != ts and o.alive and o.station.pos.distance_to(c) < 7000.0:
					var near := _power(_foes_near(o.station.pos, 1300.0))
					if near > maxf(tp, 300.0) and near < own * 1.6:
						tp = near
						threat = o.station.pos
	if tp > 80.0 and (state != State.ATTACK or (not at_home.is_empty() and tp > 900.0)):
		if own > tp * 0.55 or not at_home.is_empty():
			if state != State.DEFEND or order_t <= 0.0:
				_enter(State.DEFEND)
				_go(main, threat, 4.0)
			return
	elif state == State.DEFEND:
		_enter(State.GATHER)

	match state:
		State.GATHER:
			var need := maxf(600.0 + first_power * 1.25 + sim.time * 4.0 * (1.2 - p.aggression), known_foe * (1.45 - p.aggression * 0.6))
			var full := ts.supply_used > ts.supply_plan * 0.86
			# Wer gerade erst ankommt, soll seine Werft bauen können, bevor die ganze Flotte vor der Tür steht.
			var calm := sim.camp != null and sim.camp.team != team and sim.camp.base == null and sim.time < 270.0
			if not calm and sim.time > LEVELS[level].start + 45.0 and (own > need or full or state_t > 170.0 - p.aggression * 70.0):
				if own > 700.0 and (own > known_foe * 0.75 or sim.time > 900.0):
					_enter(State.ATTACK)
					_pick_objective(c)
					_go(main, objective, 6.0)
					return
			var stage := _front()
			if not calm and own > 350.0 and own > known_foe * 0.6 and sim.time > LEVELS[level].start:
				stage = _next_free(c, stage)
			if c.distance_to(stage) > 300.0 and order_t <= 0.0:
				_go(main, stage, 9.0)
		State.ATTACK:
			var foes := _foes_near(c, 900.0)
			var fp := _power(foes)
			var st := sim.teams[prey].station
			if c.distance_to(st.pos) < 900.0:
				fp += 900.0 * (st.hull / st.hull_max)
			if fp > own * (1.25 + p.aggression * 0.5):
				_enter(State.RETREAT)
				sim.tell(&"order_retreat", [main, Formation.Type.RANKS])
				return
			if order_t <= 0.0:
				_pick_objective(c)
				# Nachzügler sammeln, bevor es ernst wird.
				var spread := 0.0
				for u in main:
					spread += u.pos.distance_to(c)
				spread /= main.size()
				if spread > 520.0 and foes.is_empty():
					_go(main, c, 5.0)
				elif c.distance_to(st.pos) < 950.0 and foes.filter(func(u: Unit) -> bool: return u.def.speed > 0.0).size() < 3:
					sim.tell(&"order_attack", [main, st])
					order_t = 8.0
				else:
					_go(main, objective, 7.0)
		State.RETREAT:
			var hurt := 0.0
			for u in main:
				hurt += 1.0 - (u.hull + u.shield) / (u.hull_max + u.shield_max)
			if state_t > 12.0 and hurt / main.size() < 0.25 or state_t > 45.0:
				_enter(State.GATHER)


## Module, für die jemand ein Ziel aussuchen muss.
func _tricks() -> void:
	for u: Unit in sim.team_units[team].duplicate():
		if u.warp > 0.0 or u.mod_cd.size() != u.def.modules.size():
			continue
		for i in u.mod_cd.size():
			var m := u.def.modules[i]
			if not m.aimed() or u.mod_cd[i] > 0.0 or rng.randf() > maxf(0.15, sim.teams[team].wit):
				continue
			match m.kind:
				ModuleDef.Kind.PROBE:
					var at := objective if state == State.ATTACK else (sim.center_of(raid_cell[u.group - 1]) if u.group > 0 and raid_cell[u.group - 1] >= 0 else Vector2.INF)
					if at != Vector2.INF and at.distance_to(u.pos) > 700.0 and not sim.lit(team, at):
						sim.tell(&"fire_module", [u, i, at])
						return   # eine Sonde reicht
				ModuleDef.Kind.STRIKE:
					var spot := _crowd(u.pos, m.reach)
					if spot != Vector2.INF:
						sim.tell(&"fire_module", [u, i, spot])
				ModuleDef.Kind.LANCE:
					var line := _alley(u, m)
					if line != Vector2.INF:
						sim.tell(&"fire_module", [u, i, line])
				ModuleDef.Kind.JUMP:
					if u.hull < u.hull_max * 0.4 and not _foes_near(u.pos, 900.0).is_empty():
						var away := (sim.teams[team].station.pos - u.pos).limit_length(m.reach * 0.9)
						for k in 4:
							if sim.tell(&"fire_module", [u, i, u.pos + away.rotated([0.0, 0.3, -0.3, 0.6][k]) * (1.0 - k * 0.12)]):
								break


## Wo auf einem Fleck am meisten Feinde stehen, die nicht schnell weg können.
func _crowd(from: Vector2, reach: float) -> Vector2:
	var near := _foes_near(from, reach).filter(func(u: Unit) -> bool: return u.def.tier > ShipDef.Tier.SMALL and u.vel.length() < 60.0)
	var out := Vector2.INF
	var bs := 520.0
	for u: Unit in near:
		var s := 0.0
		for o: Unit in near:
			if o.pos.distance_squared_to(u.pos) < 240.0 * 240.0:
				s += o.strength()
		if s > bs:
			bs = s
			out = u.pos
	return out


## Wohin eine Lanze zielen muss, um am meisten zu treffen.
func _alley(u: Unit, m: ModuleDef) -> Vector2:
	var near := _foes_near(u.pos, m.reach * 0.9).filter(func(o: Unit) -> bool: return o.def.tier > ShipDef.Tier.SMALL)
	var out := Vector2.INF
	var bs := 750.0
	for t: Unit in near:
		var dir := (t.pos - u.pos).normalized()
		if absf(wrapf(dir.angle() - u.rot, -PI, PI)) > 1.4:
			continue
		var s := 0.0
		for o: Unit in near:
			var q := o.pos - u.pos
			if q.dot(dir) > 0.0 and absf(q.cross(dir)) < m.width + o.reach_own * 0.5:
				s += o.strength() * (0.6 if o.vel.length() > 60.0 else 1.0)
		if s > bs:
			bs = s
			out = t.pos
	if out == Vector2.INF:   # sonst die Werft, wenn sie in der Bahn liegt
		for ts in sim.teams:
			if ts.side != sim.teams[team].side and ts.alive and ts.station.seen_by(sim.teams[team].side) and ts.station.pos.distance_to(u.pos) < m.reach * 0.9:
				return ts.station.pos
	return out


## Verstärkung springt beim Angriff gleich hinter der Flotte ein, sonst an der Front.
func _deploy() -> void:
	var ts := sim.teams[team]
	if ts.waiting() == 0:
		return
	var main := _main()
	# Unterlegen: im Hyperraum sammeln und dann alles auf einmal bringen.
	if _weak() and hold_t < 75.0 and ts.supply_used < ts.supply_plan * 0.9:
		hold_t += LEVELS[level].think
		var all := _power(main) + _reserve()
		var near := _power(_foes_near(ts.station.pos, 1500.0))
		if all < known_foe * 0.75 and (near < 80.0 or all < near * 0.8):
			return
	hold_t = 0.0 if ts.waiting() <= 2 else hold_t
	var c := Vector2.ZERO
	for u in main:
		c += u.pos
	c /= maxi(1, main.size())
	var push := state == State.ATTACK and main.size() > 2 and c.distance_to(ts.rally) > 1300.0
	var dir := (objective - c).normalized()
	var left := 8
	for i in range(ts.pool.size() - 1, -1, -1):
		while ts.pool[i] > 0 and left > 0:
			left -= 1
			var done := false
			for k in 5 if push else 0:
				var at := c - dir * rng.randf_range(120, 460) + dir.orthogonal() * rng.randf_range(-420, 420)
				if sim.tell(&"deploy", [team, PackedInt32Array([i]), at]):
					done = true
					break
			if not done:
				sim.arrive(team, i)


func _enter(s: State) -> void:
	if state != s:
		state = s
		state_t = 0.0
		order_t = 0.0


func _go(list: Array[Unit], at: Vector2, wait: float) -> void:
	sim.tell(&"order_move", [list, at, Formation.Type.RANKS if p.aggression < 0.8 else Formation.Type.WEDGE])
	order_t = wait


## Freier Planet an der eigenen Grenze, den kein Stoßtrupp nimmt.
func _next_free(c: Vector2, otherwise: Vector2) -> Vector2:
	var bs := 4600.0
	var out := otherwise
	for cp in sim.points:
		if cp.owner == -1 and raid_cell.find(cp.cell) < 0 and _borders(cp.cell, team) > 0:
			var s := cp.pos.distance_to(c)
			if s < bs:
				bs = s
				out = cp.pos
	return out


## Erst das Vorfeld nehmen, mit klarer Übermacht direkt zur Werft.
func _pick_objective(c: Vector2) -> void:
	var ts := sim.teams[team]
	var st := sim.teams[prey].station
	var own := _power(_main())
	var share := ts.sectors / (sim.cells.size() * 2.0 / sim.teams.size())
	objective = st.pos
	if own > known_foe * (1.75 - p.aggression * 0.4) + 600.0 and (share > 0.42 or sim.time > sim.siege_start):
		return
	if sim.time > sim.siege_start and ts.supply_used > ts.supply_plan * 0.8:
		return
	var bs := c.distance_to(st.pos) * (0.9 - p.aggression * 0.15)
	for cp in sim.points:
		if not sim.friendly(team, cp.owner):
			var s := cp.pos.distance_to(c) + cp.pos.distance_to(ts.station.pos) * 0.15
			if _borders(cp.cell, team) == 0:
				s += 1100.0
			if cp.pos == objective:
				s -= 500.0
			if cp.cell == sim.contest:   # Unten kämpfen schon fremde Truppen: ihnen den Nachschub abschneiden
				s -= 1500.0
			if s < bs:
				bs = s
				objective = cp.pos
