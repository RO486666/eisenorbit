class_name Swarm
extends RefCounted
## Der Mutanten-Schwarm in der Verteidigung: kommt in Wellen vom Rand des Systems, befällt Planeten und
## frisst sie leer. Er baut nicht und verhandelt nicht. BattleSim ruft step() in jedem Schritt auf.
## Gewonnen: alle Wellen überstanden oder das Brutnest zerstört. Verloren: Werft weg oder LOST Planeten gefressen.

enum Kind { LARVA, BITER, SPIKER, SPITTER, RIPPER, EATER, BROOD, MOTHER }
const TEAM := 1
const WAVES := 10
const SHELL := 0.97          ## so viel wehrt der Panzer des Nests anfangs ab
const LOST := 6              ## so viele gefressene Planeten sind das Ende
const START := 4             ## Planeten, die dem Spieler anfangs gehören
const EAT := 210.0           ## Sekunden, bis ein befallener Planet leer ist
const JAWS := 3.0            ## mit einem Planetenfresser geht es so viel schneller
const HEAL := 260.0          ## Sekunden, bis sich ein befreiter Planet ganz erholt
const HATCH := 24.0          ## so oft schlüpft auf befallenen Planeten Nachwuchs
const GUARDS := 8            ## so viele bewachen einen befallenen Planeten höchstens
const MANY := 150            ## mehr Schiffe schickt er nicht aufs Feld
const FAT := 0.12            ## so viel stärker macht ihn jeder gefressene Planet
## Ab welcher Welle es die Arten gibt und wie oft sie vorkommen
const FROM: Array[int] = [1, 1, 2, 3, 4, 2, 6, 10]
const SHARE: Array[float] = [2.2, 3.0, 2.4, 1.6, 1.8, 0.0, 0.7, 0.0]

class Level:
	var title := ""
	var power := 1.0         ## Größe der Wellen
	var gap := 70.0          ## Sekunden zwischen zwei Wellen
	var first := 95.0        ## und bis zur ersten
	func _init(t: String, p: float, g: float, f: float) -> void:
		title = t
		power = p
		gap = g
		first = f

static var LEVELS: Array[Level] = [Level.new("Leicht", 0.55, 80.0, 110.0), Level.new("Mittel", 1.0, 72.0, 95.0),
	Level.new("Schwer", 1.25, 66.0, 85.0), Level.new("Brutal", 1.6, 60.0, 75.0)]

var level := 1
var wave := 0                ## Wellen, die schon da sind
var wait := 95.0             ## Sekunden bis zur nächsten
var gates := PackedVector2Array()   ## wo sie herauskommt
var eaten := 0
var packs := {}              ## Rudel (Unit.group) -> Ziel: Nummer des Planeten oder YARD, NONE
var hatch := {}              ## Planet -> Sekunden bis zum nächsten Schlüpfen
const NONE := -1
const YARD := -2
const EATERS := 1000         ## Rudel ab hier bestehen aus Planetenfressern

var _next := 1


## Verteidigung gegen den Schwarm: ein festes System, die Wellen sind jedes Mal andere.
static func config(faction: int, level: int, from := -1) -> Dictionary:
	return {"map": Catalog.DEFENSE, "layout": Catalog.DEFENSE.field_seed, "seed": from if from >= 0 else randi() % 99999, "warp_in": true, "fleets": [[2, 3, 3, 1, 1]],
		"mods": [{"ore": 1800.0, "supply": 20}], "swarm": level, "level": level, "sides": [0, 1], "names": ["Du", "Schwarm"],
		"factions": [faction, Catalog.SWARM], "title": "Verteidigung, %s" % LEVELS[level].title}


func setup(sim: BattleSim, lv: int) -> void:
	level = clampi(lv, 0, LEVELS.size() - 1)
	wait = LEVELS[level].first
	sim.siege_start = INF
	sim.teams[TEAM].auto = false
	# Ein paar Welten hält der Spieler schon, der Rest ist frei.
	var near := sim.points.duplicate()
	var yard := sim.teams[0].station.pos
	near.sort_custom(func(a: ControlPoint, b: ControlPoint) -> bool: return a.pos.distance_squared_to(yard) < b.pos.distance_squared_to(yard))
	for cp: ControlPoint in near.slice(0, START):
		cp.owner = 0
		cp.by = 0
		cp.progress = 1.0
	# Wachen am Nest
	var nest := sim.teams[TEAM].station
	for i in 10:
		var u := _born(sim, [Kind.SPIKER, Kind.RIPPER, Kind.SPITTER][i % 3], nest.pos + Vector2.from_angle(i * TAU / 10.0) * 420.0)
		u.goal = u.pos
		u.goal_rot = u.rot
	gates = _choose_gates(sim)


func over() -> bool:
	return wave >= WAVES


## Planeten, die gerade gefressen werden.
func infested(sim: BattleSim) -> int:
	var n := 0
	for cp in sim.points:
		n += 1 if cp.owner == TEAM else 0
	return n


func step(sim: BattleSim) -> void:
	if not over():
		wait -= BattleSim.STEP
		if wait <= 0.0:
			_send_wave(sim)
	if sim.tick % 6 == 0:
		_eat(sim, BattleSim.STEP * 6.0)
	if sim.tick % 30 == 7:
		_think(sim)


# ------------------------------------------------------------------ Wellen

## Wie viel die nächste Welle wert ist, in Erz gerechnet.
func budget() -> float:
	var n := wave + 1
	return (900.0 + 900.0 * n + 80.0 * n * n) * LEVELS[level].power * (1.0 + FAT * eaten)


func _send_wave(sim: BattleSim) -> void:
	var left := budget()
	wave += 1
	wait = LEVELS[level].gap
	var ships := sim.teams[TEAM].ships
	var room: int = MANY - sim.team_units[TEAM].size()
	var list := PackedInt32Array()
	if wave == WAVES:
		list.append(Kind.MOTHER)
	for i in (1 if wave < 5 else (2 if wave < 9 else 3)) if wave >= FROM[Kind.EATER] else 0:
		list.append(Kind.EATER)
		left -= ships[Kind.EATER].cost
	while left > 0.0 and list.size() < room:
		var k := _roll(sim.rng)
		list.append(k)
		left -= ships[k].cost
	# Auf die Einfallstore verteilt, jedes Rudel sucht sich sein eigenes Ziel.
	var first := _next
	_next += gates.size()
	for i in list.size():
		var g := i % gates.size()
		var kind := list[i]
		for n in ships[kind].count:
			var p := gates[g] + Vector2.from_angle(sim.rng.randf() * TAU) * sim.rng.randf_range(20.0, 330.0)
			var u := _born(sim, kind, p.clamp(sim.bounds.position, sim.bounds.end))
			u.group = first + g + (EATERS if kind == Kind.EATER else 0)
			packs[u.group] = NONE
	sim.ev(BattleSim.Ev.WAVE, gates[0], wave, gates.size())
	if over():
		gates.clear()
	else:
		gates = _choose_gates(sim)
	_think(sim)


func _roll(rng: RandomNumberGenerator) -> int:
	var sum := 0.0
	for k in SHARE.size():
		sum += SHARE[k] if wave >= FROM[k] else 0.0
	var dice := rng.randf() * sum
	for k in SHARE.size():
		if wave >= FROM[k]:
			dice -= SHARE[k]
			if dice <= 0.0:
				return k
	return Kind.BITER


func _born(sim: BattleSim, kind: int, p: Vector2) -> Unit:
	var u := sim._add(sim.teams[TEAM].ships[kind], TEAM, p, (sim.system.center - p).angle())
	u.goal = p
	return u


## Stellen am Rand, an denen die nächste Welle auftaucht: erst nur beim Nest, später überall außer nahe der Werft.
func _choose_gates(sim: BattleSim) -> PackedVector2Array:
	var n := 1 if wave < 2 else (2 if wave < 6 else 3)
	var mid := sim.system.center
	var nest := sim.teams[TEAM].station.pos
	var spread := 0.5 if wave < 2 else (1.2 if wave < 5 else 2.0)
	var out := PackedVector2Array()
	for attempt in 200:
		var a := (nest - mid).angle() + sim.rng.randf_range(-spread, spread)
		var d := Vector2.from_angle(a)
		var half := sim.size * 0.5 - Vector2(130, 130)
		var p := mid + d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
		if p.distance_to(sim.teams[0].station.pos) < 2600.0:
			continue
		var apart := true
		for q in out:
			apart = apart and q.distance_to(p) > 1700.0
		if apart:
			out.append(p)
			if out.size() == n:
				break
	return out if not out.is_empty() else PackedVector2Array([nest])


# ------------------------------------------------------------------ Fressen

func _eat(sim: BattleSim, dt: float) -> void:
	for cp in sim.points:
		if cp.dead:
			continue
		if cp.owner != TEAM:
			cp.eaten = maxf(0.0, cp.eaten - dt / HEAL)
			continue
		var fast := false
		for u: Unit in sim.team_units[TEAM]:
			if u.def == sim.teams[TEAM].ships[Kind.EATER] and u.pos.distance_squared_to(cp.pos) < cp.ring * cp.ring:
				fast = true
				break
		cp.eaten += dt / EAT * (JAWS if fast else 1.0)
		if cp.eaten >= 1.0:
			_devoured(sim, cp)
			continue
		var t: float = hatch.get(cp.cell, HATCH * 0.5) - dt
		if t <= 0.0:
			t = HATCH
			if not over():
				_hatch(sim, cp)
		hatch[cp.cell] = t


## Leer gefressen: Der Planet ist für immer verloren.
func _devoured(sim: BattleSim, cp: ControlPoint) -> void:
	cp.eaten = 1.0
	cp.dead = true
	cp.owner = -1
	cp.by = -1
	cp.progress = 0.0
	cp.linked = false
	cp.contested = false
	eaten += 1
	sim._link()
	sim.ev(BattleSim.Ev.EATEN, cp.pos, cp.cell, eaten)
	if eaten >= LOST and sim.teams[0].alive:
		sim._fall(sim.teams[0])


func _hatch(sim: BattleSim, cp: ControlPoint) -> void:
	var here := 0
	for u: Unit in sim.team_units[TEAM]:
		if u.group == 0 and u.pos.distance_squared_to(cp.pos) < 600.0 * 600.0:
			here += 1
	if here >= GUARDS or sim.team_units[TEAM].size() >= MANY:
		return
	for k in 3:
		var a := sim.rng.randf() * TAU
		var u := _born(sim, Kind.LARVA if k < 2 else Kind.BITER, cp.pos + Vector2.from_angle(a) * cp.r * 0.8)
		u.rot = a
		u.goal = cp.pos + Vector2.from_angle(a) * (cp.r + 90.0)
		u.goal_rot = a
		u.order = Unit.Order.MOVE
	sim.ev(BattleSim.Ev.HATCH, cp.pos, cp.r)


# ------------------------------------------------------------------ Verhalten

func _think(sim: BattleSim) -> void:
	var crews := {}
	for u: Unit in sim.team_units[TEAM]:
		if u.group > 0 and u.home == null and u.alive:
			if not crews.has(u.group):
				crews[u.group] = [] as Array[Unit]
			crews[u.group].append(u)
	for g: int in packs.keys():
		if not crews.has(g):
			packs.erase(g)
	if over() and crews.is_empty():
		sim._fall(sim.teams[TEAM])   # Die letzte Welle ist tot, der Rest vergeht.
		return
	for g: int in crews:
		_lead(sim, g, crews[g])


func _lead(sim: BattleSim, g: int, crew: Array[Unit]) -> void:
	var mid := Vector2.ZERO
	for u in crew:
		mid += u.pos / crew.size()
	var goal: int = packs.get(g, NONE)
	if goal >= 0:
		var cp: ControlPoint = sim.cells[goal]
		# Fresser bleiben, bis der Planet leer ist. Die anderen ziehen weiter, sobald er befallen ist.
		if cp.dead or (cp.owner == TEAM and g < EATERS):
			goal = NONE
	if goal == NONE:
		goal = _prey(sim, g, mid)
		packs[g] = goal
		_march(sim, goal, crew, true)
	else:
		_march(sim, goal, crew, false)


## Nächstes Ziel eines Rudels: der nächste Planet, den noch keines anfliegt, oder die Werft.
func _prey(sim: BattleSim, g: int, mid: Vector2) -> int:
	var bold := g < EATERS and (wave >= WAVES or (wave >= 6 and g % 3 == 0))
	var best := YARD
	var bd := INF
	for cp in sim.points:
		if cp.dead or (cp.owner == TEAM and (g < EATERS or cp.eaten > 0.8)):
			continue
		var d := cp.pos.distance_to(mid) * (0.75 if cp.owner == 0 else 1.0) + (1200.0 if cp.dome else 0.0)
		for o: int in packs:
			if o != g and packs[o] == cp.cell and (o < EATERS) == (g < EATERS):
				d += 1500.0
		if g >= EATERS and cp.owner == TEAM:
			d *= 0.6
		if d < bd:
			bd = d
			best = cp.cell
	if bold and sim.teams[0].station.pos.distance_to(mid) < bd + 2500.0:
		return YARD
	return best


## Kein Verband in Reih und Glied: Jedes Tier sucht sich seinen Platz im Gewimmel.
func _march(sim: BattleSim, goal: int, crew: Array[Unit], fresh: bool) -> void:
	var at := sim.teams[0].station.pos
	var r0 := 240.0
	var r1 := 430.0
	var wall: Unit = null
	if goal >= 0:
		var cp: ControlPoint = sim.cells[goal]
		at = cp.pos
		r0 = cp.r * 0.55
		r1 = cp.ring - 30.0
		wall = sim.domes[goal] if cp.owner == 0 else null
	var slow := INF
	for u in crew:
		if u.def.tier > 0:
			slow = minf(slow, u.def.speed)
	for u in crew:
		if wall != null and wall.seen_by(u.side):   # Erst muss der Schild weg.
			if u.forced != wall:
				u.order = Unit.Order.ATTACK
				u.forced = wall
				u.target = wall
			continue
		if not fresh and (u.order != Unit.Order.IDLE or u.target != null or u.goal.distance_squared_to(at) < r1 * r1):
			continue
		var from := (u.pos - at).angle()
		u.goal = sim.system.off_sun(at + Vector2.from_angle(from + sim.rng.randf_range(-1.3, 1.3)) * sim.rng.randf_range(r0, r1)).clamp(sim.bounds.position, sim.bounds.end)
		u.goal_rot = (at - u.goal).angle()
		u.order = Unit.Order.MOVE
		u.engage = true
		u.pace = maxf(slow * 1.5, 90.0) if slow < INF else INF
