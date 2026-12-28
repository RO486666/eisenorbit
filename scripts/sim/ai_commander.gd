class_name AiCommander
extends RefCounted
## Gegner-KI. Denkt in festen Abständen und benutzt nur die Befehle von BattleSim.
##
## Schleife pro Denkschritt:
##   1. Lage: eigene Stärke, gesichtete Feinde, Bedrohung eigener Anlagen
##   2. Wirtschaft: Ausbau oder Schiffe, je nach Sparziel
##   3. Stoßtrupp: kleine Schiffe nehmen Kontrollpunkte und jagen Drohnen
##   4. Hauptflotte: Sammeln -> Angriff -> Rückzug, dazwischen Verteidigung
##   5. Fähigkeiten, wenn sie sich lohnen

enum State { GATHER, ATTACK, DEFEND, RETREAT }

class Profile:
	var title := ""
	var aggression := 0.5   ## früher und mit weniger Übermacht angreifen
	var greed := 0.5        ## Ausbau vor Schiffen
	var likes := PackedFloat32Array([1, 1, 1, 1, 1, 1, 1, 1])
	func _init(t: String, a: float, g: float, l: Array) -> void:
		title = t
		aggression = a
		greed = g
		likes = PackedFloat32Array(l)

static func profiles() -> Array[Profile]:
	return [
		Profile.new("Schwarm", 0.85, 0.3, [2.4, 1.8, 1.4, 1.0, 0.7, 1.2, 0.5, 0.4]),
		Profile.new("Linie", 0.55, 0.5, [0.8, 1.0, 1.8, 1.1, 1.6, 0.7, 1.4, 1.0]),
		Profile.new("Belagerer", 0.4, 0.7, [0.8, 1.0, 1.2, 2.0, 1.0, 1.0, 1.3, 1.5]),
	]

## Schwierigkeit: Einkommen, Denkpause, darf Fähigkeiten nutzen.
const LEVELS := [
	{"title": "Leicht", "income": 0.65, "think": 2.6, "skills": false, "start": 60.0},
	{"title": "Normal", "income": 0.95, "think": 1.4, "skills": true, "start": 20.0},
	{"title": "Schwer", "income": 1.25, "think": 0.8, "skills": true, "start": 0.0},
	{"title": "Extrem", "income": 1.55, "think": 0.5, "skills": true, "start": 0.0},
]

var sim: BattleSim
var team := 1
var p: Profile
var level := 1
var state := State.GATHER
var think := 1.0
var rng := RandomNumberGenerator.new()
var want_ship := -1
var want_up := -1
var objective := Vector2.ZERO
var target_unit: Unit
var known_foe := 0.0          ## Schätzung der feindlichen Stärke
var foe_mix := PackedFloat32Array([1, 1, 1])
var order_t := 0.0
var raid_t := 0.0
var state_t := 0.0


func _init(s: BattleSim, t: int, profile: int, difficulty: int, seed_value := 1) -> void:
	sim = s
	team = t
	p = profiles()[profile % 3]
	level = clampi(difficulty, 0, LEVELS.size() - 1)
	rng.seed = seed_value * 31 + t
	sim.teams[t].income_factor = LEVELS[level].income


func step(dt: float) -> void:
	think -= dt
	if think > 0.0 or sim.winner >= 0:
		return
	var gap: float = LEVELS[level].think
	think = gap * rng.randf_range(0.8, 1.2)
	state_t += gap
	order_t -= gap
	raid_t -= gap
	_look()
	_spend()
	_raid()
	_command()
	if LEVELS[level].skills:
		_skills()


func _main() -> Array[Unit]:
	return sim.warships(team).filter(func(u: Unit) -> bool: return u.group == 0)


func _power(list: Array) -> float:
	var s := 0.0
	for u: Unit in list:
		s += u.strength()
	return s


func _foes_near(at: Vector2, r: float) -> Array[Unit]:
	var out: Array[Unit] = []
	for u: Unit in sim.team_units[1 - team]:
		if u.seen and u.def.role == ShipDef.Role.WARSHIP and u.pos.distance_squared_to(at) < r * r:
			out.append(u)
	return out


# ---------------------------------------------------------------- 1. Lage

func _look() -> void:
	var now := 0.0
	for u: Unit in sim.team_units[1 - team]:
		if u.seen and u.def.role == ShipDef.Role.WARSHIP:
			var s := u.strength()
			now += s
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
		if want_up < 0 and want_ship < 0:
			_plan(ts)
		if want_up >= 0:
			if ts.up_left[want_up] > 0.0 or ts.upgrade_cost(want_up) == 0:
				want_up = -1
			elif sim.upgrade(team, want_up):
				want_up = -1
			else:
				break
		elif want_ship >= 0:
			if ts.supply_used + ts.supply_queued + Catalog.SHIPS[want_ship].supply > ts.supply_max or ts.queue.size() >= 4:
				want_ship = -1
				if ts.levels[Catalog.Up.COMMAND] < 6 and ts.queue.size() < 4 and ts.up_left[Catalog.Up.COMMAND] <= 0.0:
					want_up = Catalog.Up.COMMAND
				else:
					break
			elif sim.build(team, want_ship):
				want_ship = -1
			else:
				break
	# Not am Tor: Sparziel aufgeben und sofort Schiffe bauen.
	if state == State.DEFEND and want_up >= 0:
		want_up = -1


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
	}
	if not danger or minutes > 4.0:
		# Unter Druck nur das Nötigste nachholen.
		var best := -1
		var gap := 0.7 - p.greed * 0.3 + (0.9 if danger else 0.0)
		for i: int in due:
			if ts.levels[i] < Catalog.UPGRADES[i].max_level() and ts.up_left[i] <= 0.0 and due[i] - ts.levels[i] > gap:
				gap = due[i] - ts.levels[i]
				best = i
		if best >= 0 and (army > 250.0 + minutes * 130.0 or (danger and state != State.DEFEND)):
			want_up = best
			return
	# Schiffstyp: Vorliebe, Konter und Erschwinglichkeit
	var total := 0.0
	var w := PackedFloat32Array()
	var sum := foe_mix[0] + foe_mix[1] + foe_mix[2]
	for i in Catalog.SHIPS.size():
		var d := Catalog.SHIPS[i]
		var s := 0.0
		if ts.levels[U.YARD] >= d.yard_level:
			var fit := 0.0
			for k in 3:
				fit += d.weapons[0].versus[k] * foe_mix[k] / sum
			s = p.likes[i] * fit * fit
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
	var raid: Array[Unit] = all.filter(func(u: Unit) -> bool: return u.group == 1)
	var want := 4 if all.size() > 5 else 2
	if raid.size() < want:
		for u in all:
			if u.group == 0 and u.def.tier == ShipDef.Tier.SMALL and raid.size() < want + 1:
				u.group = 1
				raid.append(u)
	if raid.is_empty() or raid_t > 0.0 or sim.time < LEVELS[level].start:
		return
	raid_t = 5.0
	var c := Vector2.ZERO
	for u in raid:
		c += u.pos
	c /= raid.size()
	var danger := _power(_foes_near(c, 600.0))
	if danger > _power(raid) * 0.9:
		sim.order_retreat(raid, Formation.Type.LINE)
		raid_t = 9.0
		return
	var best := Vector2.ZERO
	var bs := INF
	for cp in sim.points:
		if cp.owner == team:
			continue
		var s := cp.pos.distance_to(c) + cp.pos.distance_to(sim.teams[team].station.pos) * 0.4
		s += _power(_foes_near(cp.pos, 600.0)) * 3.0
		if cp.owner >= 0:
			s += 500.0 if cp.kind == ControlPoint.Kind.TURRET else 150.0
		if s < bs:
			bs = s
			best = cp.pos
	if bs == INF:
		# Alles genommen: feindliche Drohnen jagen.
		for u: Unit in sim.team_units[1 - team]:
			if u.def.role == ShipDef.Role.DRONE and u.seen:
				sim.order_attack(raid, u)
				return
		return
	sim.order_move(raid, best, Formation.Type.LINE)


# ---------------------------------------------------------------- 4. Hauptflotte

func _command() -> void:
	var main := _main()
	if main.is_empty():
		_enter(State.GATHER)
		return
	var ts := sim.teams[team]
	var own := _power(main)
	var c := Vector2.ZERO
	for u in main:
		c += u.pos
	c /= main.size()

	# Bedrohung eigener Anlagen
	var threat := Vector2.ZERO
	var tp := 0.0
	var at_home := _foes_near(ts.station.pos, 1050.0)
	if not at_home.is_empty():
		tp = _power(at_home)
		threat = at_home[0].pos
	else:
		for cp in sim.points:
			if cp.owner == team:
				var near := _foes_near(cp.pos, 450.0)
				if _power(near) > tp:
					tp = _power(near)
					threat = cp.pos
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
			var need := maxf(500.0 + sim.time * 2.2 * (1.2 - p.aggression), known_foe * (1.45 - p.aggression * 0.6))
			var full := ts.supply_used > ts.supply_max * 0.86
			if sim.time > LEVELS[level].start + 45.0 and (own > need or full or state_t > 170.0 - p.aggression * 70.0):
				if own > 350.0 and (own > known_foe * 0.75 or sim.time > 900.0):
					_enter(State.ATTACK)
					_pick_objective(c)
					_go(main, objective, 6.0)
					return
			var stage := ts.station.pos.lerp(sim.size * 0.5, 0.3)
			if c.distance_to(stage) > 420.0 and order_t <= 0.0:
				_go(main, stage, 9.0)
		State.ATTACK:
			var foes := _foes_near(c, 900.0)
			var fp := _power(foes)
			var st := sim.teams[1 - team].station
			if c.distance_to(st.pos) < 900.0:
				fp += 900.0 * (st.hull / st.hull_max)
			if fp > own * (1.5 + p.aggression * 0.6) and own < fp:
				_enter(State.RETREAT)
				sim.order_retreat(main, Formation.Type.LINE)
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
				elif c.distance_to(st.pos) < 950.0 and foes.size() < 3:
					sim.order_attack(main, st)
					order_t = 8.0
				else:
					_go(main, objective, 7.0)
		State.RETREAT:
			var hurt := 0.0
			for u in main:
				hurt += 1.0 - (u.hull + u.shield) / (u.hull_max + u.shield_max)
			if state_t > 12.0 and hurt / main.size() < 0.25 or state_t > 45.0:
				_enter(State.GATHER)


func _enter(s: State) -> void:
	if state != s:
		state = s
		state_t = 0.0
		order_t = 0.0


func _go(list: Array[Unit], at: Vector2, wait: float) -> void:
	sim.order_move(list, at, Formation.Type.LINE if p.aggression < 0.8 else Formation.Type.WEDGE)
	order_t = wait


func _pick_objective(c: Vector2) -> void:
	var st := sim.teams[1 - team].station
	objective = st.pos
	var bs := c.distance_to(st.pos) * (0.75 - p.aggression * 0.2)
	for cp in sim.points:
		if cp.owner != team:
			var s := cp.pos.distance_to(c)
			if s < bs:
				bs = s
				objective = cp.pos


# ---------------------------------------------------------------- 5. Fähigkeiten

func _skills() -> void:
	var fighting := 0
	var worn := 0.0
	var n := 0
	for u in sim.warships(team):
		if u.target != null:
			fighting += 1
		if u.shield_max > 0.0:
			worn += 1.0 - u.shield / u.shield_max
			n += 1
	if fighting >= 5 and sim.can_ability(team, Catalog.Ab.VOLLEY):
		sim.ability(team, Catalog.Ab.VOLLEY)
	if fighting >= 4 and n > 0 and worn / n > 0.6 and sim.can_ability(team, Catalog.Ab.SURGE):
		sim.ability(team, Catalog.Ab.SURGE)
	if sim.can_ability(team, Catalog.Ab.STRIKE):
		var best: Unit = null
		var bv := 1100.0
		for u: Unit in sim.team_units[1 - team]:
			if not u.seen or u.def.role == ShipDef.Role.DRONE:
				continue
			var v := 0.0
			for o: Unit in sim.team_units[1 - team]:
				if o.seen and o.pos.distance_squared_to(u.pos) < 200.0 * 200.0:
					v += minf(o.def.cost / float(o.def.count), 900.0)
			if v > bv:
				bv = v
				best = u
		if best != null:
			sim.ability(team, Catalog.Ab.STRIKE, best.pos + best.vel * 1.2)
