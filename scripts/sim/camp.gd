class_name Camp
extends RefCounted
## Ankunft in einem fremden System, Gefecht mit Bodenkampf: Die Mannschaft besitzt keinen Planeten und keine Werft,
## nur ihr Mutterschiff, Bauschiffe und die Startflotte. Mit den Bauschiffen errichtet sie ihre Werft an einem
## freien Planeten. Vorher kann sie keine Schiffe bauen. Verloren ist erst alles, wenn Mutterschiff und Werft weg sind.

const WORK := 75.0           ## Sekunden, die ein Bauschiff allein für die Werft braucht
const REACH := 430.0         ## so nah müssen die Bauschiffe an den Ring des Planeten

var team := 0
var mother: Unit             ## Mutterschiff
var base: ControlPoint       ## der Planet, an dem die Werft steht, sonst null
var site: ControlPoint       ## dort wird gerade gebaut
var crew := 0                ## Bauschiffe dabei, unter null: Der Gegner ist zu nah
var fallen := false          ## Werft eben verloren, der Rest passiert im nächsten Schritt


## Läuft vor der Startflotte: Aus der Heimatwelt wird ein freier Planet, statt der Werft steht dort das Mutterschiff.
func setup(sim: BattleSim, t: int) -> void:
	team = t
	var ts := sim.teams[t]
	for u: Unit in sim.team_units[t]:
		u.alive = false
		sim._leave_rock(u)
	sim._sweep()
	var c := sim.home[t]
	sim.home[t] = -1
	sim._add_point(c, ControlPoint.Kind.DOCK, sim.rng.randi() % 3, "Aurel")
	var cp: ControlPoint = sim.cells[c]
	cp.presence.resize(sim.teams.size())
	var start := sim.system.off_sun(cp.pos + ts.front * (cp.ring + 620.0))
	ts.ships = ts.fleet.ships.duplicate()
	ts.ships.append(ts.fleet.builder)
	ts.pool.resize(ts.ships.size())
	var d: ShipDef = ts.fleet.ships.filter(func(x: ShipDef) -> bool: return x.mega)[0]
	mother = sim._add(d, t, start, ts.front.angle())
	mother.goal = start
	mother.goal_rot = ts.front.angle()
	ts.station = mother
	ts.rally = start + ts.front * 620.0


## Zwei Bauschiffe kommen mit, gleich neben dem Mutterschiff.
func escort(sim: BattleSim) -> void:
	var ts := sim.teams[team]
	for k: int in [-1, 1]:
		var p := mother.pos + ts.front.orthogonal() * 300.0 * k
		var u := sim._add(ts.fleet.builder, team, p, mother.rot)
		u.goal = p
		u.goal_rot = mother.rot


func step(sim: BattleSim) -> void:
	if fallen:
		_lose(sim)
	if sim.tick % 6 == 0:
		_build(sim, BattleSim.STEP * 6.0)
	if base == null and mother.alive and sim.tick % 15 == 2:
		sim.teams[team].rally = mother.pos + Vector2.from_angle(mother.rot) * 620.0


## Warum hier keine Werft stehen kann, leer: Es geht.
func problem(sim: BattleSim, cp: ControlPoint) -> String:
	if cp.dead or sim.hostile(team, cp.owner):
		return "gehört dem Gegner"
	if cp.guard >= 0 and cp.guard != team:
		return "ist am Boden besetzt"
	return ""


func _build(sim: BattleSim, dt: float) -> void:
	crew = 0
	site = null
	if base != null:
		return
	var best := INF
	for cp in sim.points:
		if problem(sim, cp) != "":
			continue
		var n := 0
		var near := INF
		for u: Unit in sim.team_units[team]:
			if u.def == sim.teams[team].fleet.builder and u.alive and u.warp <= 0.0:
				var d := u.pos.distance_to(cp.pos) - cp.ring
				if d < REACH:
					n += 1
					near = minf(near, d)
		if n > 0 and near - cp.works * 1000.0 < best:   # Was angefangen ist, wird fertig gebaut.
			best = near - cp.works * 1000.0
			site = cp
			crew = n
	if site == null:
		return
	if sim._foe_near(team, site.pos, 900.0):
		crew = -crew
		return
	site.works += dt / WORK * sqrt(crew) * (1.0 if not sim.teams[team].cheats.has("bau") else 30.0)
	if site.works >= 1.0:
		_raise(sim, site)


func _raise(sim: BattleSim, cp: ControlPoint) -> void:
	var ts := sim.teams[team]
	base = cp
	site = null
	cp.works = 0.0
	sim.points.erase(cp)
	sim.cells[cp.cell] = null
	sim.home[team] = cp.cell
	var out := sim.system.center - cp.pos
	ts.front = out.normalized()
	var st := sim._add(ts.fleet.station, team, Purge.yard(sim, cp), out.angle())
	st.seen = -1
	st.hull = st.hull_max * 0.6
	ts.station = st
	ts.rally = st.pos + ts.front * 620.0
	sim.fog.rev += 1
	sim._link()
	sim.ev(BattleSim.Ev.BASE, st.pos, 1, cp.cell)


## Fällt die Werft, solange das Mutterschiff lebt, geht es weiter. Ohne Werft zählt das Mutterschiff.
func spared(sim: BattleSim, u: Unit) -> bool:
	if u.team != team or u == mother or not mother.alive:
		return false
	sim.teams[team].station = mother
	fallen = true
	return true


func _lose(sim: BattleSim) -> void:
	fallen = false
	if base == null:
		return
	var c := base.cell
	sim.home[team] = -1
	sim.points.append(base)
	sim.cells[c] = base
	base.owner = -1
	base.by = -1
	base.progress = 0.0
	base = null
	sim.fog.owners[c] = -1
	sim.fog.rev += 1
	for cp in sim.points:
		if cp.owner == team:
			cp.linked = false
	sim._link()
	sim.ev(BattleSim.Ev.BASE, sim.center_of(c), 0, c)


## Was zu tun ist, für die Zeile oben im Bild: [Überschrift, Satz, Anteil oder unter null]
func task() -> Array:
	if site == null:
		return ["Werft bauen", "Schick deine Bauschiffe zu einem freien Planeten", -1.0]
	return ["Werft bauen", "Gegner zu nah, die Bautrupps warten" if crew < 0 else "%d Bauschiff%s arbeite%s bei %s" % [crew, "" if crew == 1 else "e", "t" if crew == 1 else "n", site.name], site.works]
