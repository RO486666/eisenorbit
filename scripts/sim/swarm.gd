class_name Swarm
extends RefCounted
## Der Mutanten-Schwarm in der Verteidigung: kommt in Wellen vom Rand des Systems, befällt Planeten und
## frisst sie leer. Er baut nicht, hat keine Heimat und verhandelt nicht. BattleSim ruft step() in jedem Schritt auf.
## Dem Spieler gehört anfangs das ganze System, und er hat ein paar Minuten zum Aufrüsten.
## Gewonnen: alle Wellen überstanden. Verloren: Werft weg oder LOST Planeten gefressen.

enum Kind { LARVA, BITER, SPIKER, SPITTER, RIPPER, EATER, BROOD, MOTHER, POD, HIVE, SPORE }
const TEAM := 1
const WAVES := [10, 20, 30, 0]     ## zur Auswahl, 0 heißt unendlich
const PREP := [180.0, 300.0, 600.0]   ## Sekunden bis zur ersten Welle, zur Auswahl
const CREST := 10            ## jede zehnte Welle führt eine Brutmutter an
const BONUS := 25                 ## so viel mehr Flotte nach jeder überstandenen Brutmutter
const WARN := 25.0           ## so viele Sekunden vorher weiß man, woher sie kommt
const AWAY := Vector2(-60000, -60000)   ## da liegt seine Werft, die es nicht gibt
const LOST := 6              ## so viele gefressene Planeten sind das Ende
const EAT := 210.0           ## Sekunden, bis ein befallener Planet leer ist
const JAWS := 3.0            ## mit einem Planetenfresser geht es so viel schneller
const HEAL := 260.0          ## Sekunden, bis sich ein befreiter Planet ganz erholt
const HATCH := 24.0          ## so oft schlüpft auf befallenen Planeten Nachwuchs
const GUARDS := 8            ## so viele bewachen einen befallenen Planeten höchstens
const MANY := 150            ## mehr Schiffe schickt er nicht aufs Feld
const FAT := 0.12            ## so viel stärker macht ihn jeder gefressene Planet
## Ab welcher Welle es die Arten gibt und wie oft sie vorkommen
const FROM: Array[int] = [1, 1, 2, 3, 4, 2, 6, 10, 3]
const SHARE: Array[float] = [2.2, 3.0, 2.4, 1.6, 1.8, 0.0, 0.7, 0.0, 0.0]

class Level:
	var title := ""
	var power := 1.0         ## Größe der Wellen
	var gap := 70.0          ## Sekunden zwischen zwei Wellen
	func _init(t: String, p: float, g: float) -> void:
		title = t
		power = p
		gap = g

static var LEVELS: Array[Level] = [Level.new("Leicht", 0.32, 80.0), Level.new("Mittel", 0.64, 72.0),
	Level.new("Schwer", 0.95, 66.0), Level.new("Brutal", 1.4, 60.0)]

var level := 1
var wave := 0                ## Wellen, die schon da sind
var waves := 10              ## so viele kommen, 0 heißt unendlich viele
var wait := 95.0             ## Sekunden bis zur nächsten
var armed := 1.0             ## Wer länger aufrüsten darf, bekommt größere Wellen.
var storm := false           ## Die nächste Welle steckt in Asteroiden.
var eggs := {}               ## Brutbrocken (Unit.id) -> [Ort, Ziel, Brut als Arten]
var gates := PackedVector2Array()   ## wo sie herauskommt
var eaten := 0
var packs := {}              ## Rudel (Unit.group) -> Ziel: Nummer des Planeten oder YARD, NONE
var hatch := {}              ## Planet -> Sekunden bis zum nächsten Schlüpfen
const NONE := -1
const YARD := -2
const EATERS := 1000         ## Rudel ab hier bestehen aus Planetenfressern

var _next := 1


## Verteidigung gegen den Schwarm: ein festes System, die Wellen sind jedes Mal andere.
static func config(faction: int, level: int, from := -1, many := 10, prep := 300.0) -> Dictionary:
	return {"map": Catalog.DEFENSE, "layout": Catalog.DEFENSE.field_seed, "seed": from if from >= 0 else randi() % 99999, "warp_in": true, "fleets": [[2, 3, 3, 1, 1]],
		"mods": [{"ore": 1800.0, "supply": 20}], "swarm": level, "waves": many, "prep": prep, "level": level, "sides": [0, 1], "names": ["Du", "Schwarm"],
		"factions": [faction, Catalog.SWARM], "title": "Verteidigung, %s" % LEVELS[level].title}


func setup(sim: BattleSim, lv: int, many: int, prep: float) -> void:
	level = clampi(lv, 0, LEVELS.size() - 1)
	waves = many
	wait = prep
	armed = sqrt(prep / 300.0)
	sim.siege_start = INF
	sim.teams[TEAM].auto = false
	_unseat(sim)
	for cp in sim.points:
		cp.owner = 0
		cp.by = 0
		cp.progress = 1.0
	_plan(sim)


## Der Schwarm hat keine Heimatwelt: Wo seine Werft stünde, liegt ein gewöhnlicher Planet.
func _unseat(sim: BattleSim) -> void:
	var c := sim.home[TEAM]
	sim.home[TEAM] = -1
	sim.teams[TEAM].station.pos = AWAY
	sim.teams[TEAM].station.seen = 0
	sim._add_point(c, ControlPoint.Kind.DOCK, 0, "Kelva")
	sim.cells[c].presence.resize(sim.teams.size())


## Halbiert der Schwarm den Schaden an seinem Nest? Siehe BattleSim.ward().
func ward() -> float:
	return 0.0


## Diese Werft ist zerstört. Geht es für die Mannschaft trotzdem weiter?
func spared(_sim: BattleSim, _u: Unit) -> bool:
	return false


## So viele Tiere passen höchstens aufs Feld.
func field() -> int:
	return MANY


## Für die Wälle der Heimatverteidigung, siehe Siege.
func bar(_sim: BattleSim, _u: Unit, _from: Vector2) -> void:
	pass


func cover(_from: Vector2, t: Unit) -> Unit:
	return t


func power() -> float:
	return 0.0


func over() -> bool:
	return waves > 0 and wave >= waves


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
	if sim.tick % 6 == 3:
		_crack(sim)
	if sim.tick % 6 == 0:
		_eat(sim, BattleSim.STEP * 6.0)
	if sim.tick % 30 == 7:
		_think(sim)


# ------------------------------------------------------------------ Wellen

## Wie viel die nächste Welle wert ist, in Erz gerechnet.
func budget() -> float:
	var n := wave + 1.0
	var m := minf(n, CREST)
	return (4200.0 + 2300.0 * m + 130.0 * m * m + 1100.0 * (n - m)) * LEVELS[level].power * armed * (1.0 + FAT * eaten)


func _send_wave(sim: BattleSim) -> void:
	var left := budget()
	wave += 1
	wait = LEVELS[level].gap
	# Nach der zehnten Welle werden die Tiere selbst zäher, sonst passen sie nicht mehr aufs Feld.
	var deep := maxi(0, wave - CREST)
	sim.teams[TEAM].mod_hull = 1.0 + deep * 0.03
	sim.teams[TEAM].mod_damage = 1.0 + deep * 0.02
	var ships := sim.teams[TEAM].ships
	var room: int = field() - sim.team_units[TEAM].size()
	var list := PackedInt32Array()
	var many := 0
	for i in (wave / CREST if wave % CREST == 0 else 0):
		list.append(Kind.MOTHER)
	for i in clampi((wave + 3) / 4, 1, 4) if wave >= FROM[Kind.EATER] else 0:
		list.append(Kind.EATER)
		left -= ships[Kind.EATER].cost
	while left > 0.0 and many + list.size() < room:
		var k := _roll(sim.rng)
		list.append(k)
		many += ships[k].count - 1
		left -= ships[k].cost
	if storm:
		_hurl(sim, list)
	else:
		_pour(sim, list)
	sim.ev(BattleSim.Ev.WAVE, gates[0], wave, -gates.size() if storm else gates.size())
	gates.clear()
	if not over():
		_plan(sim)
	if wave % CREST == 1 and wave > 1:
		sim.teams[0].bonus_supply += BONUS
	_think(sim)


## Auf die Einfallstore verteilt, jedes Rudel sucht sich sein eigenes Ziel.
func _pour(sim: BattleSim, list: PackedInt32Array) -> void:
	var first := _next
	_next += gates.size()
	for i in list.size():
		var g := i % gates.size()
		var kind := list[i]
		for n in sim.teams[TEAM].ships[kind].count:
			var p := gates[g] + Vector2.from_angle(sim.rng.randf() * TAU) * sim.rng.randf_range(20.0, 330.0)
			var u := _born(sim, kind, p.clamp(sim.bounds.position, sim.bounds.end))
			u.group = first + g + (EATERS if kind == Kind.EATER else 0)
			packs[u.group] = NONE


## Asteroidensturm: Die Brut sitzt in Brocken, und jeder fliegt auf einen anderen Planeten zu.
func _hurl(sim: BattleSim, list: PackedInt32Array) -> void:
	var aims := _marks(sim)
	var n := gates.size()
	for i in n:
		var u := _born(sim, Kind.POD, gates[i])
		u.goal = sim.teams[0].station.pos if aims.is_empty() else aims[i % mini(aims.size(), 7)]
		u.rot = (u.goal - u.pos).angle()
		u.order = Unit.Order.MOVE
		u.engage = false
		var brood := PackedInt32Array()
		for k in range(i, list.size(), n):
			brood.append(list[k])
		eggs[u.id] = [u.pos, u.goal, brood]


## Ziele der Brocken, die nächsten zuerst.
func _marks(sim: BattleSim) -> PackedVector2Array:
	var aims := PackedVector2Array(sim.points.filter(func(cp: ControlPoint) -> bool: return not cp.dead).map(func(cp: ControlPoint) -> Vector2: return cp.pos))
	var list := Array(aims)
	list.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(gates[0]) < b.distance_squared_to(gates[0]))
	var far := list.filter(func(p: Vector2) -> bool: return p.distance_to(gates[0]) > 1900.0)
	return PackedVector2Array(list if far.is_empty() else far)   # Der Flug soll lang genug sein, um sie noch abzuschießen.


## Brocken platzen am Ziel auf und lassen alles heraus. Vorher abgeschossen, überlebt nur ein Drittel.
func _crack(sim: BattleSim) -> void:
	for id: int in eggs.keys():
		var e: Array = eggs[id]
		var u: Unit = sim.by_id.get(id)
		var here := false
		if u != null and u.alive:
			e[0] = u.pos
			u.order = Unit.Order.MOVE
			u.goal = e[1]
			here = u.pos.distance_to(e[1]) < 420.0
			if not here:
				continue
			sim._kill(u, TEAM)
		eggs.erase(id)
		var g := _next
		_next += 1
		var brood: PackedInt32Array = e[2]
		for k in brood.size():
			if (not here and k % 3 != 0 and brood[k] != Kind.MOTHER) or sim.team_units[TEAM].size() >= field():
				continue
			for n in sim.teams[TEAM].ships[brood[k]].count:
				var a := sim.rng.randf() * TAU
				var w := _born(sim, brood[k], (e[0] + Vector2.from_angle(a) * sim.rng.randf_range(10.0, 130.0)).clamp(sim.bounds.position, sim.bounds.end))
				w.rot = a
				w.group = g + (EATERS if brood[k] == Kind.EATER else 0)
				packs[w.group] = NONE
		sim.ev(BattleSim.Ev.HATCH, e[0], 190.0)


## Würfelt eine Art aus. Je später die Welle, desto seltener das Kleinvieh.
func _roll(rng: RandomNumberGenerator) -> int:
	var w := PackedFloat32Array()
	var sum := 0.0
	for k in SHARE.size():
		var x := SHARE[k] if wave >= FROM[k] else 0.0
		if k <= Kind.BITER:
			x *= 5.0 / (4.0 + wave)
		elif k == Kind.RIPPER or k == Kind.BROOD:
			x *= 1.0 + wave * 0.06
		w.append(x)
		sum += x
	var dice := rng.randf() * sum
	for k in w.size():
		dice -= w[k]
		if dice <= 0.0 and w[k] > 0.0:
			return k
	return Kind.BITER


func _born(sim: BattleSim, kind: int, p: Vector2) -> Unit:
	var u := sim._add(sim.teams[TEAM].ships[kind], TEAM, p, (sim.system.center - p).angle())
	u.goal = p
	return u


## Wo die nächste Welle auftaucht: irgendwo am Rand, nur nicht gleich bei der Werft. Jede dritte ist ein Asteroidensturm von einer Seite.
func _plan(sim: BattleSim) -> void:
	var next := wave + 1
	storm = next % 3 == 0 and next % CREST != 0
	var n := 1 if next < 3 else (2 if next < 6 else (3 if next < 12 else 4))
	if storm:
		n = clampi(2 + next / 3, 3, 8)
	gates = PackedVector2Array()
	var side := sim.rng.randf() * TAU
	for attempt in 300:
		var a := side + sim.rng.randf_range(-0.6, 0.6) if storm else sim.rng.randf() * TAU
		var p := _rim(sim, a)
		if p.distance_to(sim.teams[0].station.pos) < 2600.0:
			if storm:
				side = sim.rng.randf() * TAU
			continue
		var apart := true
		for q in gates:
			apart = apart and q.distance_to(p) > (330.0 if storm else 2200.0)
		if apart:
			gates.append(p)
			if gates.size() == n:
				break
	if gates.is_empty():
		gates.append(_rim(sim, sim.teams[0].front.angle()))


## Der Rand des Systems in dieser Richtung.
func _rim(sim: BattleSim, a: float) -> Vector2:
	var d := Vector2.from_angle(a)
	var half := sim.size * 0.5 - Vector2(130, 130)
	return sim.system.center + d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))


## Weiß der Spieler schon, woher es kommt?
func warned() -> bool:
	return not over() and wait < WARN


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
	if here >= GUARDS or sim.team_units[TEAM].size() >= field():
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
	if over() and crews.is_empty() and eggs.is_empty():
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
	var bold := g < EATERS and (wave % CREST == 0 or (wave >= 6 and g % 3 == 0))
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


## Wohin es bei diesem Ziel geht: [Ort, Abstand von, bis, Schildgenerator, der vorher weg muss]
func _aim(sim: BattleSim, goal: int) -> Array:
	if goal < 0:
		return [sim.teams[0].station.pos, 240.0, 430.0, null]
	var cp: ControlPoint = sim.cells[goal]
	return [cp.pos, cp.r * 0.55, cp.ring - 30.0, sim.domes[goal] if cp.owner == 0 else null]


## Kein Verband in Reih und Glied: Jedes Tier sucht sich seinen Platz im Gewimmel.
func _march(sim: BattleSim, goal: int, crew: Array[Unit], fresh: bool) -> void:
	var way := _aim(sim, goal)
	var at: Vector2 = way[0]
	var r0: float = way[1]
	var r1: float = way[2]
	var wall: Unit = way[3]
	var slow := INF
	for u in crew:
		if u.def.tier > 0:
			slow = minf(slow, u.def.speed)
	for u in crew:
		if u.forced != null and u.forced.def.duty == ShipDef.Duty.WALL:   # Hier versperrt ein Ionenwall den Weg.
			continue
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
