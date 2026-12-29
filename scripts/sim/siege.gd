class_name Siege
extends Swarm
## Heimatverteidigung: Eine Heimatwelt, höchstens zwei weitere Planeten, drumherum leerer Raum, in dem überall gebaut
## werden darf. Der Schwarm kommt aus einer Richtung, wo weit draußen seine Welt liegt, auf Wunsch von allen Seiten.
## Ionenpfeiler spannen Wälle, durch die kein Tier kommt. Um die Sonne lässt sich eine Dyson-Sphäre bauen, sie versorgt alles.
## Gewonnen: alle Wellen überstanden. Verloren: Die Heimatwelt ist leer gefressen oder die Werft zerstört.

const PLANET := 520.0        ## Radius der Heimatwelt
const BEHIND := 430.0        ## so weit liegt sie hinter der Werft
const BITE := 0.00016        ## so viel frisst ein kleines Tier in der Sekunde
const JAW: Array[float] = [1.0, 3.0, 7.0, 7.0]   ## je Größe
const MEND := 300.0          ## Sekunden, bis sie sich ganz erholt
const CROWD := 230           ## mehr Tiere schickt er nicht aufs Feld
const LINK := 560.0          ## so weit dürfen zwei Ionenpfeiler auseinander stehen
const STEP_WALL := 480.0     ## so weit setzt sie der Finger auseinander
const SNAP := 150.0          ## Hier beginnt ein Wall am alten Pfeiler.
const BURN := 0.05           ## Anteil der Hülle, den ein kleines Tier je Sekunde am Wall verliert
const PHONE_SITES := 400     ## Am PC gibt es keine Obergrenze für Anlagen. Handys rechnen langsamer.
const PHONE_FIELDS := 100
const PANELS := 5            ## Segmente der Dyson-Sphäre
const PANEL_ORE := 9.0       ## Erz je Sekunde und Segment
const LANCE := 38.0          ## Sekunden zwischen zwei Schlägen der fertigen Sonnenlanze
const POWER: Array[float] = [0.6, 1.5, 2.15, 2.6]   ## Größe der Wellen je Schwierigkeit
const CARGO := -5            ## Ziel eines Rudels: der nächste Frachter
const SIGHT := 1900.0        ## so weit sieht die Werft, auch hinter ihren Planeten
const HOME := -4             ## Ziel eines Rudels: die Heimatwelt
const NOTHING: Array = []

var life := 1.0              ## was von der Heimatwelt übrig ist
var gnawed := false          ## Gerade frisst jemand an ihr.
var warnings := 0            ## schon gemeldete Schäden
var side := 0.0              ## aus dieser Richtung kommt er
var around := false          ## von allen Seiten
var far := 4.2               ## Lichtjahre bis zu seiner Welt
var walls: Array = []        ## stehende Wälle: [Pfeiler, Pfeiler, Ort, Ort]
var beside := {}             ## Unit.id -> Wall in der Nähe
var panels := 0              ## fertige Segmente der Dyson-Sphäre
var lance := LANCE
var _hunter := Vector2.ZERO  ## Rudel, das gerade sein Ziel sucht
var trade: Trade             ## Handelswege, null in Ständen von 1.0.0.17


static var push := 1.0        ## nur zum Eichen in test/siege.gd

static func setting(faction: int, lv: int, many: int, prep: float, all_sides: bool, from := -1) -> Dictionary:
	var dice := from if from >= 0 else randi() % 99999
	return {"map": Catalog.HOMELAND[1 if all_sides else 0], "layout": dice, "seed": dice, "warp_in": true, "fleets": [[3, 4, 5, 1, 1]], "first_wave": 1.0,
		"mods": [{"ore": 3000.0, "income": 1.5}], "swarm": lv, "siege": 1 if all_sides else 0, "waves": many, "prep": prep, "level": lv, "sides": [0, 1], "names": ["Du", "Schwarm"],
		"factions": [faction, Catalog.SWARM], "title": "Verteidigung, %s" % LEVELS[lv].title}


func setup(sim: BattleSim, lv: int, many: int, prep: float) -> void:
	level = clampi(lv, 0, LEVELS.size() - 1)
	waves = many
	wait = prep
	armed = sqrt(prep / 300.0)
	side = sim.system.front
	around = sim.map.lone == 2
	far = sim.rng.randf_range(2.6, 9.8)
	sim.siege_start = INF
	sim.teams[TEAM].auto = false
	sim.home[TEAM] = -1
	sim.teams[TEAM].station.pos = AWAY
	sim.teams[TEAM].station.seen = 0
	for cp in sim.points:
		cp.owner = 0
		cp.by = 0
		cp.progress = 1.0
	_plan(sim)


## Mitte der Heimatwelt. Die Werft schwebt davor, dem Schwarm entgegen.
static func world(sim: BattleSim) -> Vector2:
	return sim.system.spots[0] - Vector2.from_angle(sim.system.front) * BEHIND


func field() -> int:
	return CROWD


func step(sim: BattleSim) -> void:
	super.step(sim)
	if trade == null:
		trade = Trade.new()
		trade.setup(sim, sim.rng.randf() * TAU if around else side + PI + sim.rng.randf_range(-0.5, 0.5))
	if sim.tick % 10 == 9:
		trade.step(sim, BattleSim.STEP * 10.0)
	if sim.tick % 8 == 6:
		sim.teams[0].station.sight2 = SIGHT * SIGHT
		sim.fog._mark(sim.teams[0].station.pos, SIGHT)
	if sim.tick % 6 == 2:
		_gnaw(sim, BattleSim.STEP * 6.0)
	if sim.tick % 10 == 4:
		_span(sim)
	if not walls.is_empty() or not beside.is_empty():
		_near(sim)
	if panels >= PANELS:
		lance -= BattleSim.STEP
		if lance <= 0.0:
			_flare(sim)


# ------------------------------------------------------------------ Heimatwelt

func _gnaw(sim: BattleSim, dt: float) -> void:
	var at := world(sim)
	var r := PLANET + 240.0
	var bite := 0.0
	if sim.domes[0] == null:
		for u: Unit in sim.team_units[TEAM]:
			if u.alive and u.pos.distance_squared_to(at) < r * r:
				bite += JAW[u.def.tier] * (JAWS if u.def == sim.teams[TEAM].ships[Kind.EATER] else 1.0)
	gnawed = bite > 0.0
	if gnawed:
		life -= bite * BITE * dt
	else:
		life = minf(1.0, life + dt / MEND)
		if life > 0.95:
			warnings = 0
	var due := 0 if life > 0.985 else (1 if life > 0.75 else (2 if life > 0.5 else (3 if life > 0.25 else 4)))
	if due > warnings:
		warnings = due
		sim.ev(BattleSim.Ev.GNAW, at, life)
	if life <= 0.0 and sim.teams[0].alive:
		life = 0.0
		sim._fall(sim.teams[0])


# ------------------------------------------------------------------ Bauen

## Warum hier keine Anlage stehen kann. Leer heißt: Platz ist frei. Anders als im Gefecht zählen keine Gebiete.
func site_problem(sim: BattleSim, kind: int, p: Vector2) -> String:
	var ts := sim.teams[0]
	var d := ts.towers[kind]
	if not sim.bounds.has_point(p):
		return "Das liegt außerhalb des Systems"
	if not ts.wide:
		if d.duty == ShipDef.Duty.MINES:
			if sim.fields.size() >= PHONE_FIELDS:
				return "Mehr als %d Minenfelder schafft das Handy nicht" % PHONE_FIELDS
		elif sim.team_units[0].size() >= PHONE_SITES and sim.team_units[0].filter(func(u: Unit) -> bool: return u.def.role == ShipDef.Role.TOWER).size() >= PHONE_SITES:
			return "Mehr als %d Anlagen schafft das Handy nicht" % PHONE_SITES
	match d.duty:
		ShipDef.Duty.MINES:
			for f in sim.fields:
				if f.team == 0 and f.pos.distance_to(p) < MineField.R * 1.8:
					return "Hier liegen schon Minen"
		ShipDef.Duty.DIG:
			var rock := sim.rock_near(p)
			if rock == null:
				return "Bergwerke stehen nur auf Erzbrocken. Tippe auf einen, der grün leuchtet"
			return "Auf diesem Erzbrocken steht schon ein Bergwerk" if rock.drill != null else sim._foe_close(0, rock.pos)
		ShipDef.Duty.DYSON:
			if p.distance_to(sim.system.suns[0][0]) > sim.system.suns[0][1] + 900.0:
				return "Die Dyson-Sphäre entsteht um die Sonne. Tippe auf die Sonne"
			return "Die Dyson-Sphäre ist fertig" if _slot(sim) < 0 else ""
		ShipDef.Duty.OUTPOST:
			for u: Unit in sim.team_units[0]:
				if u.def.duty == ShipDef.Duty.OUTPOST and u.pos.distance_to(p) < 1500.0:
					return "Zu nah am anderen Vorposten"
			if p.distance_to(world(sim)) < 1900.0:
				return "Ein Vorposten gehört weiter hinaus"
		ShipDef.Duty.SHIELD:
			var c := sim.cell_at(p)
			if sim.domes[c] != null or sim.towers_in(0, c, ShipDef.Duty.SHIELD) > 0:
				return "%s hat schon einen Schildgenerator" % sim.cell_name(c)
			if p.distance_to(sim.dome_center(c)) > sim.dome_radius(c) - 40.0:
				return "Der Generator muss nah an einen Planeten"
	if sim.system.off_sun(p) != p:
		return "Zu nah an der Sonne"
	if p.distance_to(ts.station.pos) < 290.0:
		return "Zu nah an der Werft"
	if p.distance_to(world(sim)) < PLANET + 50.0:
		return "Anlagen brauchen Platz neben dem Planeten"
	for cp in sim.points:
		if p.distance_to(cp.pos) < cp.r + 40.0:
			return "Anlagen brauchen Platz neben dem Planeten"
	if d.duty == ShipDef.Duty.MINES:
		return sim._foe_close(0, p)
	for r in sim.rocks:
		if r.pos.distance_to(p) < 85.0 * r.size + 45.0:
			return "Hier liegt ein %s" % ("Asteroid" if r.hulk == null else "Wrack")
	for u: Unit in sim.team_units[0]:
		if u.def.role == ShipDef.Role.TOWER and u.pos.distance_to(p) < 100.0:
			return "Zu nah an einer anderen Anlage"
	return sim._foe_close(0, p)


## Nächster freier Platz der Dyson-Sphäre, -1 wenn alle stehen.
func _slot(sim: BattleSim) -> int:
	var taken := {}
	for u: Unit in sim.team_units[0]:
		if u.def.duty == ShipDef.Duty.DYSON and u.alive:
			taken[u.seat] = true
	for i in PANELS:
		if not taken.has(i):
			return i
	return -1


## Ort und Drehung eines Segments. Der schräge Blick staucht den Ring.
static func panel_at(sim: BattleSim, i: int) -> Vector2:
	return sim.system.suns[0][0] + (Vector2.from_angle(panel_rot(sim, i)) * ring(sim) * 0.887) * Vector2(1.0, HullBatch.FLAT)


static func panel_rot(sim: BattleSim, i: int) -> float:
	return sim.system.front + i * TAU / PANELS


static func ring(sim: BattleSim) -> float:
	return sim.system.suns[0][1] + 330.0


## Wo die Pfeiler für einen Wall von a nach b stehen. Der erste kann ein alter sein, dann fehlt er hier.
func wall_spots(sim: BattleSim, a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var old := _post(sim, a)
	if old != null:
		a = old.pos
	else:
		out.append(a)
	var end := _post(sim, b)
	if end != null and end != old:
		b = end.pos
	var n := ceili(a.distance_to(b) / STEP_WALL - 0.12)
	if a.distance_to(b) < 170.0:
		return out
	for i in range(1, n + 1):
		if i < n or end == null or end == old:
			out.append(a.lerp(b, i / float(n)))
	return out


func _post(sim: BattleSim, p: Vector2) -> Unit:
	var best: Unit = null
	var bd := SNAP
	for u: Unit in sim.team_units[0]:
		if u.def.duty == ShipDef.Duty.WALL and u.alive and u.pos.distance_to(p) < bd:
			bd = u.pos.distance_to(p)
			best = u
	return best


## Baut so viele Pfeiler des Walls, wie Platz und Erz da sind. Liefert ihre Zahl.
func build_wall(sim: BattleSim, a: Vector2, b: Vector2) -> int:
	var kind := sim.teams[0].towers.find_custom(func(d: ShipDef) -> bool: return d.duty == ShipDef.Duty.WALL)
	var n := 0
	for p in wall_spots(sim, a, b):
		n += 1 if sim.build_tower(0, kind, p) else 0
	return n


# ------------------------------------------------------------------ Wälle

## Zwischen zwei nahen Pfeilern steht ein Wall, solange beide Energie haben.
func _span(sim: BattleSim) -> void:
	var posts: Array[Unit] = []
	panels = 0
	for u: Unit in sim.team_units[0]:
		if not u.alive or u.building > 0.0:
			continue
		if u.def.duty == ShipDef.Duty.WALL and not u.down:
			posts.append(u)
		elif u.def.duty == ShipDef.Duty.DYSON:
			panels += 1
	walls.clear()
	for i in posts.size():
		for j in range(i + 1, posts.size()):
			if posts[i].pos.distance_squared_to(posts[j].pos) < LINK * LINK:
				walls.append([posts[i], posts[j], posts[i].pos, posts[j].pos])


## Merkt sich reihum für jedes Tier, welcher Wall in seiner Nähe ist.
func _near(sim: BattleSim) -> void:
	var phase := sim.tick % 6
	for u: Unit in sim.team_units[TEAM]:
		if u.id % 6 != phase:
			continue
		var best := NOTHING
		var bd := 330.0 * 330.0
		for w: Array in walls:
			var a: Vector2 = w[2]
			if absf(a.x - u.pos.x) > 900.0 or absf(a.y - u.pos.y) > 900.0:
				continue
			var d := Geometry2D.get_closest_point_to_segment(u.pos, a, w[3]).distance_squared_to(u.pos)
			if d < bd:
				bd = d
				best = w
		if best.is_empty():
			beside.erase(u.id)
		else:
			beside[u.id] = best
		if u.forced != null and u.forced.def.duty == ShipDef.Duty.WALL and (u.forced.down or not u.forced.alive):   # Bresche!
			u.forced = null
			u.target = null
			u.order = Unit.Order.IDLE
			u.goal = u.pos


## Ein Tier will von from nach u.pos. Steht ein Wall dazwischen, prallt es ab und greift den schwächeren Pfeiler an.
func bar(sim: BattleSim, u: Unit, from: Vector2) -> void:
	var w: Array = beside.get(u.id, NOTHING)
	if w.is_empty():
		return
	var a: Unit = w[0]
	var b: Unit = w[1]
	if a.down or b.down or not a.alive or not b.alive:
		return
	var go := u.pos - from
	var nose := u.pos + (go.normalized() * u.def.beam if go.length_squared() > 0.01 else Vector2.ZERO)
	var hit: Variant = Geometry2D.segment_intersects_segment(from, nose, w[2], w[3])
	if hit == null:
		return
	u.pos = from
	u.vel *= -0.35
	var weak := a if a.shield < b.shield else b
	if u.def == sim.teams[TEAM].ships[Kind.POD]:   # Ein Brocken zerschellt am Wall und reißt ihn fast mit.
		sim._damage(weak, 900.0, TEAM, from)
		if eggs.has(u.id):
			eggs[u.id][1] = from
		return
	if u.forced != weak and (u.forced == null or u.forced.def.duty != ShipDef.Duty.WALL):
		u.order = Unit.Order.ATTACK
		u.forced = weak
		u.target = weak
	if sim.tick % 10 == u.id % 10:
		sim._damage(u, u.hull_max * BURN / (1.0 + u.def.tier * 2.0), 0, hit)
		sim.ev(BattleSim.Ev.ZAP, hit, a.id, b.id)


## Schüsse des Schwarms bleiben im Wall hängen: Statt des Ziels dahinter trifft es einen Pfeiler.
func cover(from: Vector2, t: Unit) -> Unit:
	if t.def.duty == ShipDef.Duty.WALL:
		return t
	for w: Array in walls:
		if w[0].alive and w[1].alive and not w[0].down and not w[1].down and Geometry2D.segment_intersects_segment(from, t.pos, w[2], w[3]) != null:
			return w[0] if from.distance_squared_to(w[2]) < from.distance_squared_to(w[3]) else w[1]
	return t


# ------------------------------------------------------------------ Dyson-Sphäre

## So viel lädt die Sonne nach: für Schilde, Wälle und Module.
func power() -> float:
	return 0.25 * panels


## Die fertige Sphäre bündelt das Sonnenlicht auf das dichteste Gewimmel.
func _flare(sim: BattleSim) -> void:
	var best := Vector2.INF
	var most := 0.0
	for u: Unit in sim.team_units[TEAM]:
		if u.id % 3 != 0 or not u.seen_by(0):
			continue
		var s := 0.0
		for o: Unit in sim.team_units[TEAM]:
			if o.pos.distance_squared_to(u.pos) < 300.0 * 300.0:
				s += JAW[o.def.tier]
		if s > most:
			most = s
			best = u.pos
	if most < 4.0:
		lance = 2.0
		return
	lance = LANCE
	for i in 4:
		sim.strikes.append([0.7 + i * 0.22, best + (Vector2.ZERO if i == 0 else Vector2.from_angle(i * 2.1) * 170.0), 0, 2400.0])
	sim.ev(BattleSim.Ev.LANCE, best, 0.0)


# ------------------------------------------------------------------ Wellen

func budget() -> float:
	var n := wave + 1.0
	return (3600.0 + 2100.0 * n + 260.0 * n * n) * POWER[level] * armed * push


## Woher die nächste Welle kommt: eine Front aus der Richtung seiner Welt, oder von allen Seiten.
func _plan(sim: BattleSim) -> void:
	var next := wave + 1
	storm = next % 3 == 0 and next % CREST != 0
	var n := clampi(2 + next / 3, 3, 9) if storm else (1 if next < 2 else (2 if next < 5 else (3 if next < 9 else 5)))
	gates = PackedVector2Array()
	var from := sim.rng.randf() * TAU if around else side
	var wide := PI if around and not storm else 0.40
	for attempt in 300:
		var p := _rim(sim, from + sim.rng.randf_range(-wide, wide))
		var apart := true
		for q in gates:
			apart = apart and q.distance_to(p) > (330.0 if storm else 1100.0)
		if apart:
			gates.append(p)
			if gates.size() == n:
				break


## Brocken fliegen auf die Heimatwelt, die anderen Planeten und vorgeschobene Anlagen zu.
func _marks(sim: BattleSim) -> PackedVector2Array:
	var at := world(sim)
	var out := PackedVector2Array([at + (gates[0] - at).normalized() * (PLANET + 120.0), sim.teams[0].station.pos])
	for cp in sim.points:
		if not cp.dead:
			out.append(cp.pos)
	var posts: Array = sim.team_units[0].filter(func(u: Unit) -> bool: return u.def.role == ShipDef.Role.TOWER and u.def.duty != ShipDef.Duty.DYSON)
	for k in mini(3, posts.size()):
		out.append(posts[sim.rng.randi() % posts.size()].pos)
	return out


func _prey(sim: BattleSim, g: int, mid: Vector2) -> int:
	if g < EATERS and g % 4 == 2 and trade != null and trade.prey(sim, mid) != null:
		return CARGO
	if g >= EATERS or g % 3 == 0:
		var best := HOME
		var bd := world(sim).distance_to(mid) * (1.0 if g >= EATERS else 1.3)
		for cp in sim.points:
			if not cp.dead and cp.owner != TEAM and cp.pos.distance_to(mid) < bd:
				bd = cp.pos.distance_to(mid)
				best = cp.cell
		return best
	return YARD if g % 5 == 1 else HOME


## Rudel auf der Jagd nach Händlern setzen jedes Mal neu an, denn die fahren weiter.
func _lead(sim: BattleSim, g: int, crew: Array[Unit]) -> void:
	if packs.get(g, NONE) == CARGO:
		packs[g] = NONE
	_hunter = crew[0].pos
	super._lead(sim, g, crew)


func _aim(sim: BattleSim, goal: int) -> Array:
	if goal == CARGO:
		var u := trade.prey(sim, _hunter)
		return [u.pos + u.vel * 2.0, 0.0, 160.0, null]
	if goal != HOME:
		return super._aim(sim, goal)
	return [world(sim), PLANET * 0.7, PLANET + 210.0, sim.domes[0]]
