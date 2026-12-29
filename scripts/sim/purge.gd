class_name Purge
extends Swarm
## Säuberung: Der Spieler kommt nur mit dem Mutterschiff in ein unbekanntes System, das der Schwarm befallen hat.
## Er muss eine alte Station finden, sie mit Bauschiffen zur Werft ausbauen und dann Planet für Planet säubern.
## Befallene Planeten setzen Sporen aus. Die reifen im All, vermehren sich und werden zu Rudeln, die weiterziehen.
## Gewonnen: kein Planet mehr befallen, der Brutplanet leer, keine Spore übrig. Verloren: Mutterschiff und Werft weg.

const MINDS := [   ## je Schwierigkeit: Anteil befallener Planeten, Stärke, Sekunden zwischen Sporen, erster Angriff auf die Werft
	{"part": 0.35, "power": 0.55, "spore": 125.0, "raid": 600.0},
	{"part": 0.45, "power": 0.85, "spore": 100.0, "raid": 480.0},
	{"part": 0.55, "power": 1.3, "spore": 80.0, "raid": 360.0},
	{"part": 0.65, "power": 2.0, "spore": 60.0, "raid": 260.0}]
const LAIR := 300.0          ## Radius des Brutplaneten
const NEST_HIVES := 6        ## Brutstöcke um den Brutplaneten
const WORK := 160.0           ## Sekunden, die ein Bauschiff allein für die Werft braucht
const REACH := 480.0         ## so nah müssen die Bauschiffe heran
const RIPE := 70.0           ## Alter, in dem eine Spore neue aussetzt
const BURST := 150.0         ## Alter, in dem sie aufbricht
const CROWD := 170           ## mehr Tiere, Brutstöcke und Sporen gibt es nie
const SPORES := 36           ## mehr treiben nicht gleichzeitig herum
const DEN := 1000            ## Rudel ab hier bewachen den Planeten mit dieser Nummer
const LURK := 2000           ## Rudel ab hier liegen auf der Lauer
const HUNT := -3             ## Ziel eines Rudels: das nächste Schiff des Spielers
enum Find { ORE, SHIPS, TRAP, MAP }

var mind := {}
var mother: Unit             ## Mutterschiff
var base: ControlPoint       ## der Planet, an dem die Werft steht, sonst null
var fallen_base := false     ## Werft eben verloren, der Rest passiert im nächsten Schritt
var spores := {}             ## Unit.id -> [Alter, Planet, schon vermehrt]
var brew := {}               ## Planet -> [Sekunden bis zur nächsten Spore, bis zum nächsten Brutstock]
var lurks := {}              ## Rudel auf der Lauer -> Ort
var finds: Array = []        ## [Ort, Art, 0 unbekannt, 1 geortet, 2 geborgen, Wert]
var heart := -1              ## Nummer des Brutplaneten
var dead_heart := false      ## Brutplanet gesäubert
var start := Vector2.ZERO
var raid := 0.0
var spread := 0.0
var cleaned := 0             ## Planeten, die der Spieler gesäubert hat
var _ill := {}
var sick := 0                ## befallene Planeten, samt Brutplanet
var _crew := 0               ## Bauschiffe, die gerade bauen
var _site: ControlPoint      ## dort


static func setting(faction: int, lv: int, size: int, from := -1) -> Dictionary:
	var dice := from if from >= 0 else randi() % 99999
	return {"map": Catalog.FRONTIER[size], "layout": dice, "seed": dice, "warp_in": true, "swarm": lv, "purge": size, "level": lv, "sides": [0, 1],
		"mods": [{"ore": 2600.0, "supply": 40}], "names": ["Du", "Schwarm"], "factions": [faction, Catalog.SWARM], "title": "Säuberung, %s, %s" % [Catalog.FRONTIER[size].title, LEVELS[lv].title]}


# ------------------------------------------------------------------ Aufbau

func setup(sim: BattleSim, lv: int, size: int, _prep: float) -> void:
	level = clampi(lv, 0, LEVELS.size() - 1)
	waves = 0
	mind = MINDS[level]
	raid = mind.raid
	spread = 200.0
	sim.siege_start = INF
	sim.teams[TEAM].auto = false
	heart = sim.home[TEAM]
	for u: Unit in sim.team_units[0]:
		u.alive = false
		sim._leave_rock(u)
	sim._sweep()
	var empty := sim.home[0]
	sim.home[0] = -1
	_settle(sim, empty, "Aurel")
	start = _landing(sim)
	_choose_sites(sim, size)
	_infest(sim)
	_ambush(sim)
	_scatter(sim, size)
	_arrive(sim)


## Wo die alte Station schwebt: neben ihrem Planeten, zur Sonne hin.
static func yard(sim: BattleSim, cp: ControlPoint) -> Vector2:
	return cp.pos + (sim.system.center - cp.pos).normalized() * (cp.r + 250.0)


## Aus einer Heimatwelt wird ein gewöhnlicher Planet.
func _settle(sim: BattleSim, c: int, title: String) -> void:
	sim._add_point(c, ControlPoint.Kind.DOCK, sim.rng.randi() % 3, title)
	sim.cells[c].presence.resize(sim.teams.size())


## Weit weg vom Brutplaneten, mitten im Nichts.
func _landing(sim: BattleSim) -> Vector2:
	var nest := sim.center_of(heart)
	var best := sim.size - nest
	var bs := -INF
	for attempt in 300:
		var p := Vector2(sim.rng.randf_range(700, sim.size.x - 700), sim.rng.randf_range(700, sim.size.y - 700))
		var near := INF
		for cp in sim.points:
			near = minf(near, p.distance_to(cp.pos) - cp.ring)
		if near < 750.0 or sim.zone_at(p) >= 0 or sim.system.off_sun(p) != p:
			continue
		var s := minf(p.distance_to(nest), sim.size.length() * 0.62) - absf(near - 1300.0) * 0.6 + sim.rng.randf() * 900.0
		if s > bs:
			bs = s
			best = p
	return best


func _choose_sites(sim: BattleSim, size: int) -> void:
	var near := sim.points.duplicate()
	near.sort_custom(func(a: ControlPoint, b: ControlPoint) -> bool: return a.pos.distance_squared_to(start) < b.pos.distance_squared_to(start))
	var n: int = [2, 3, 3, 4][size]
	for i in n:
		var from := 1 if i == 0 else roundi(near.size() * (0.25 + 0.6 * i / n))
		var cp: ControlPoint = near[mini(from + sim.rng.randi() % 3, near.size() - 1)]
		if cp.site:
			continue
		cp.site = true
		var many := 0
		for r in sim.rocks:
			many += 1 if r.pos.distance_to(cp.pos) < 900.0 else 0
		for attempt in 60:
			if many >= 4:
				break
			var p := cp.pos + Vector2.from_angle(sim.rng.randf() * TAU) * sim.rng.randf_range(cp.r + 230.0, cp.r + 480.0)
			if sim.bounds.has_point(p) and sim._free_spot(p, 190.0):
				sim._put_rock(p, 2800.0)
				many += 1


func _infest(sim: BattleSim) -> void:
	var nest := sim.center_of(heart)
	var list := sim.points.duplicate()
	list.sort_custom(func(a: ControlPoint, b: ControlPoint) -> bool: return a.pos.distance_squared_to(nest) < b.pos.distance_squared_to(nest))
	var want := roundi(list.size() * float(mind.part))
	var first: ControlPoint = null   # Die nächste alte Station ist nie befallen, sonst käme man nicht in Gang.
	for cp: ControlPoint in list:
		if cp.site and (first == null or cp.pos.distance_to(start) < first.pos.distance_to(start)):
			first = cp
	for i in range(4):
		_grow_hive(sim, heart, true)
	_guard(sim, heart, 3600.0 * mind.power)
	for cp: ControlPoint in list:
		if want <= 0:
			break
		if cp == first or cp.pos.distance_to(start) < 1900.0:
			continue
		want -= 1
		var close := 1.0 - clampf(cp.pos.distance_to(nest) / (sim.size.length() * 0.7), 0.0, 1.0)
		cp.owner = TEAM
		cp.by = TEAM
		cp.progress = 1.0
		cp.eaten = 0.5
		for k in 1 + int(close * 2.99):
			_grow_hive(sim, cp.cell, true)
		_guard(sim, cp.cell, (500.0 + 2600.0 * close) * mind.power)
		if sim.rng.randf() < 0.45:
			_mine(sim, cp.pos + (start - cp.pos).normalized().rotated(sim.rng.randf_range(-0.5, 0.5)) * (cp.ring + 260.0))
	_guard(sim, first.cell, 700.0 * mind.power)


## Schwarm auf der Lauer in Nebeln und Asteroidenfeldern.
func _ambush(sim: BattleSim) -> void:
	var g := LURK
	var taken: Array[Vector2] = []
	for z in sim.zones:
		if z.pos.distance_to(start) < 1500.0 or sim.rng.randf() > 0.6 or taken.any(func(p: Vector2) -> bool: return p.distance_to(z.pos) < 1100.0):
			continue
		taken.append(z.pos)
		_lie_in_wait(sim, g, z.pos, sim.rng.randf_range(700.0, 2000.0) * mind.power, z.r * 0.6)
		g += 1


func _lie_in_wait(sim: BattleSim, g: int, p: Vector2, worth: float, r: float) -> void:
	for u in _spawn(sim, p, worth, r):
		u.group = g
		u.engage = false
	lurks[g] = p


## Funde: Wracks, Verschollene, Fallen und alte Sternkarten.
func _scatter(sim: BattleSim, size: int) -> void:
	var bag := []
	for i in [5, 8, 12, 16][size]:
		bag.append([Find.ORE, Find.TRAP, Find.SHIPS, Find.MAP, Find.ORE, Find.TRAP][i % 6])
	for attempt in 900:
		if bag.is_empty():
			break
		var p := Vector2(sim.rng.randf_range(400, sim.size.x - 400), sim.rng.randf_range(400, sim.size.y - 400))
		if p.distance_to(start) < 2300.0 or sim.system.off_sun(p) != p or p.distance_to(sim.center_of(heart)) < 1500.0:
			continue
		if finds.any(func(f: Array) -> bool: return p.distance_to(f[0]) < 1400.0) or sim.points.any(func(cp: ControlPoint) -> bool: return p.distance_to(cp.pos) < cp.ring + 350.0):
			continue
		var far := clampf(p.distance_to(start) / (sim.size.length() * 0.7), 0.0, 1.0)
		finds.append([p, bag.pop_back(), 0, far])


func _arrive(sim: BattleSim) -> void:
	var ts := sim.teams[0]
	var d: ShipDef = ts.fleet.ships.filter(func(x: ShipDef) -> bool: return x.mega)[0]
	ts.ships = ts.fleet.ships.duplicate()
	ts.ships.append(ts.fleet.builder)
	ts.pool.resize(ts.ships.size())
	ts.front = (sim.system.center - start).normalized()
	var face := ts.front.angle()
	mother = sim._add(d, 0, start, face)
	mother.goal = start
	mother.goal_rot = face
	ts.station = mother
	ts.rally = start + ts.front * 620.0
	var list: Array[Unit] = []
	for i: int in [0, 0, 1, 1, 2, 2]:
		list.append_array(sim._spawn_ship(i, 0, start))
	for i in 2:
		list.append_array(sim._spawn_ship(ts.ships.size() - 1, 0, start))
	Formation.assign(list, ts.rally, ts.front, Formation.Type.RANKS, sim.bounds)
	list.push_front(mother)
	for i in list.size():
		var u := list[i]
		sim._place(u, u.goal - Vector2.from_angle(u.goal_rot) * BattleSim.GLIDE, u.goal_rot)
		u.warp = BattleSim.WARP + 0.4 + 2.4 * i / list.size()
		u.warp_seen = true
	sim._count_supply(0)


# ------------------------------------------------------------------ Ablauf

func step(sim: BattleSim) -> void:
	if fallen_base:
		_lose_base(sim)
	if sim.tick % 6 == 0:
		_build(sim, BattleSim.STEP * 6.0)
		_drift(sim, BattleSim.STEP * 6.0)
	if sim.tick % 30 == 7:
		_count(sim)
		_breed(sim)
		_watch(sim)
		_search(sim)
		_think(sim)
		_plot(sim)
	if base == null and mother.alive and sim.tick % 15 == 2:
		sim.teams[0].rally = mother.pos + Vector2.from_angle(mother.rot) * 620.0


func over() -> bool:
	return false


func warned() -> bool:
	return false


func infested(_sim: BattleSim) -> int:
	return sick


## Der Brutplanet hält fast alles aus, solange seine Brutstöcke leben.
func ward() -> float:
	return minf(0.92, 0.31 * _nest_hives)

var _nest_hives := 0
var _mass := 0.0             ## alle Tiere zusammen, in Erz


## Zeit seit der Ankunft in Minuten, so alt ist die Plage.
func age(sim: BattleSim) -> float:
	return sim.time / 60.0


func spared(sim: BattleSim, u: Unit) -> bool:
	if u.team == TEAM:   # Brutplanet: Die übrigen Planeten sind damit noch nicht sauber.
		dead_heart = true
		return true
	if u == mother:
		return false
	if not mother.alive:
		return false
	sim.teams[0].station = mother
	fallen_base = true
	return true


func _count(sim: BattleSim) -> void:
	var before := {}
	for cp in sim.points:
		if cp.hives > 0:
			before[cp.cell] = true
		cp.hives = 0
	_nest_hives = 0
	_mass = 0.0
	for u: Unit in sim.team_units[TEAM]:
		_mass += float(u.def.cost) / u.def.count
		if u.def.id == "hive":
			var c := sim.cell_at(u.pos)
			if c == heart:
				_nest_hives += 1
			elif sim.cells[c] != null:
				sim.cells[c].hives += 1
	for c: int in before:
		if sim.cells[c] != null and sim.cells[c].hives == 0 and sim.cells[c].owner == TEAM:
			sim.ev(BattleSim.Ev.HIVE, sim.cells[c].pos, c)
	if dead_heart and sim.home[TEAM] >= 0:
		sim.home[TEAM] = -1
		_settle(sim, heart, "Brutwelt")
		sim.cells[heart].r = LAIR
		sim.cells[heart].ring = LAIR + 150.0
		sim.cells[heart].eaten = 0.6
		sim.cells[heart].owner = TEAM   # Auch hier muss noch jemand landen.
		sim.cells[heart].by = TEAM
		sim.cells[heart].progress = 1.0
		sim._link()
	sick = 0 if dead_heart else 1
	for cp in sim.points:
		if cp.owner == TEAM:
			sick += 1
			_ill[cp.cell] = true
			cp.eaten = minf(0.6, cp.eaten + 0.01)
		else:
			cleaned += 1 if _ill.erase(cp.cell) else 0
			cp.eaten = maxf(0.0, cp.eaten - 1.0 / HEAL)
	if sick == 0 and spores.is_empty() and sim.winner < 0:
		sim._fall(sim.teams[TEAM])


# ------------------------------------------------------------------ Werft

func _build(sim: BattleSim, dt: float) -> void:
	_crew = 0
	_site = null
	if base != null:
		return
	for cp in sim.points:
		if not cp.site or cp.owner == TEAM:
			continue
		var n := 0
		for u: Unit in sim.team_units[0]:
			if u.def == sim.teams[0].fleet.builder and u.alive and u.warp <= 0.0 and u.pos.distance_to(yard(sim, cp)) < REACH:
				n += 1
		if n == 0:
			continue
		_site = cp
		_crew = n
		if sim._foe_near(0, cp.pos, 900.0):   # unter Beschuss baut niemand
			_crew = -n
			return
		cp.works += dt / WORK * sqrt(n) * (1.0 if not sim.teams[0].cheats.has("bau") else 30.0)
		if cp.works >= 1.0:
			_raise(sim, cp)
		return


## Die alte Station ist wieder flott und wird zur Werft.
func _raise(sim: BattleSim, cp: ControlPoint) -> void:
	var ts := sim.teams[0]
	base = cp
	cp.works = 0.0
	sim.points.erase(cp)
	sim.cells[cp.cell] = null
	sim.home[0] = cp.cell
	var out := sim.system.center - cp.pos
	ts.front = out.normalized()
	var st := sim._add(ts.fleet.station, 0, yard(sim, cp), out.angle())
	st.seen = -1
	st.hull = st.hull_max * 0.6
	ts.station = st
	ts.rally = st.pos + ts.front * 620.0
	raid = maxf(raid, 240.0)
	sim.fog.rev += 1
	sim._link()
	sim.ev(BattleSim.Ev.BASE, st.pos, 1, cp.cell)


func _lose_base(sim: BattleSim) -> void:
	fallen_base = false
	if base == null:
		return
	sim.home[0] = -1
	sim.points.append(base)
	sim.cells[base.cell] = base
	base.owner = -1
	base.by = -1
	base.progress = 0.0
	base.works = 0.0
	var c := base.cell
	base = null
	sim.fog.owners[c] = -1
	sim.fog.rev += 1
	for cp in sim.points:
		cp.linked = false
	sim._link()
	sim.ev(BattleSim.Ev.BASE, sim.center_of(c), 0, c)


# ------------------------------------------------------------------ Brut

func _worth(sim: BattleSim) -> float:
	return (1.0 + age(sim) * 0.055) * mind.power


## Welche Arten es schon gibt: je älter die Plage, desto schwerer.
func _kind(sim: BattleSim) -> int:
	wave = 3 + int(age(sim) * 0.3)
	var k := _roll(sim.rng)
	return Kind.BITER if k == Kind.LARVA and sim.rng.randf() < 0.6 else k


func _spawn(sim: BattleSim, p: Vector2, worth: float, r: float) -> Array[Unit]:
	var out: Array[Unit] = []
	while worth > 0.0 and sim.team_units[TEAM].size() < CROWD:
		var k := _kind(sim)
		if sim.teams[TEAM].ships[k].cost > worth * 2.0 + 100.0:   # So viel ist nicht übrig.
			k = Kind.LARVA
		var d := sim.teams[TEAM].ships[k]
		worth -= d.cost
		for i in d.count:
			var q := p + Vector2.from_angle(sim.rng.randf() * TAU) * r * sqrt(sim.rng.randf())
			out.append(_born(sim, k, q.clamp(sim.bounds.position, sim.bounds.end)))
	return out


func _guard(sim: BattleSim, c: int, worth: float) -> void:
	for u in _spawn(sim, sim.center_of(c), worth, _wide(sim, c) + 260.0):
		u.group = DEN + c


func _wide(sim: BattleSim, c: int) -> float:
	return sim.cells[c].r if sim.cells[c] != null else LAIR


func _grow_hive(sim: BattleSim, c: int, ready := false) -> void:
	var r := _wide(sim, c) + 118.0
	for attempt in 20:
		var p := sim.center_of(c) + Vector2.from_angle(sim.rng.randf() * TAU) * r
		if sim.cells[c] != null and sim.cells[c].site and p.distance_to(yard(sim, sim.cells[c])) < 380.0:
			continue   # Die alte Station bleibt frei.
		if not sim.bounds.has_point(p) or sim.team_units[TEAM].any(func(u: Unit) -> bool: return u.def.id == "hive" and u.pos.distance_to(p) < 175.0):
			continue
		var u := _born(sim, Kind.HIVE, p)
		if not ready:
			u.building = u.def.build_time
			u.hull = u.hull_max * 0.2
		return


## Einmal je Sekunde: befallene Planeten brüten.
func _breed(sim: BattleSim) -> void:
	var nests := PackedInt32Array()
	if not dead_heart:
		nests.append(heart)
	for cp in sim.points:
		if cp.owner == TEAM:
			nests.append(cp.cell)
	for c in nests:
		var t: Array = brew.get(c, [sim.rng.randf_range(20.0, mind.spore), 130.0])
		t[0] -= 1.0
		t[1] -= 1.0
		var busy := sim._foe_near(TEAM, sim.center_of(c), _wide(sim, c) + 500.0)
		var hives: int = _nest_hives if c == heart and not dead_heart else sim.cells[c].hives
		if t[0] <= 0.0:
			t[0] = float(mind.spore) * sim.rng.randf_range(0.8, 1.25) * (0.7 if c == heart else 1.0) * (1.6 if dead_heart else 1.0)
			if hives > 0:
				_cast(sim, sim.center_of(c), c, _wide(sim, c))
		if t[1] <= 0.0:
			t[1] = 150.0
			if not busy and not dead_heart and hives < (NEST_HIVES if c == heart else mini(4, 1 + int(age(sim) / 7.0))):
				_grow_hive(sim, c)
		brew[c] = t


## Setzt eine Spore aus, die ein Stück hinaustreibt.
func _cast(sim: BattleSim, p: Vector2, c: int, r: float) -> void:
	if spores.size() >= SPORES or sim.team_units[TEAM].size() >= CROWD:
		return
	var a := sim.rng.randf() * TAU
	var goal := sim.system.off_sun(p + Vector2.from_angle(a) * (r + sim.rng.randf_range(450.0, 1300.0))).clamp(sim.bounds.position, sim.bounds.end)
	var u := _born(sim, Kind.SPORE, p + Vector2.from_angle(a) * r)
	u.goal = goal
	u.goal_rot = a
	u.order = Unit.Order.MOVE
	u.engage = false
	spores[u.id] = [0.0, c, false]
	sim.ev(BattleSim.Ev.HATCH, u.pos, 60.0)


## Wie weit eine Spore ist, 0..1. Danach richtet sich, wie groß sie aussieht.
func grown(id: int) -> float:
	return clampf(spores[id][0] / BURST, 0.0, 1.0) if spores.has(id) else 1.0


func _drift(sim: BattleSim, dt: float) -> void:
	for id: int in spores.keys():
		var s: Array = spores[id]
		var u: Unit = sim.by_id.get(id)
		if u == null or not u.alive:
			spores.erase(id)
			continue
		s[0] += dt
		if s[0] > RIPE and not s[2]:
			s[2] = true
			if not dead_heart and sim.rng.randf() < 0.55:
				_cast(sim, u.pos, s[1], 40.0)
		if s[0] >= BURST:   # Aus der Spore wird ein kleines Rudel.
			spores.erase(id)
			u.alive = false
			sim.fallen.append(u)
			sim.ev(BattleSim.Ev.HATCH, u.pos, 150.0)
			var den := _nearest_den(sim, u.pos)
			var full: bool = _mass > (8000.0 + 500.0 * age(sim) + 1000.0 * sick) * mind.power   # Mehr Tiere ernährt das System nicht.
			for b in _spawn(sim, u.pos, (100.0 if sim.team_units[TEAM].size() < 110 else 0.0) if full else 330.0 * _worth(sim), 60.0):
				b.group = DEN + den if den >= 0 else _fresh_pack(HUNT)


func _nearest_den(sim: BattleSim, p: Vector2) -> int:
	var best := -1 if dead_heart else heart
	var bd := INF if dead_heart else sim.center_of(heart).distance_to(p)
	for cp in sim.points:
		if cp.owner == TEAM and cp.pos.distance_to(p) < bd:
			bd = cp.pos.distance_to(p)
			best = cp.cell
	return best


func _fresh_pack(goal: int) -> int:
	_next += 1
	packs[_next] = goal
	return _next


func _mine(sim: BattleSim, p: Vector2) -> void:
	if not sim.bounds.has_point(p) or sim.system.off_sun(p) != p:
		return
	sim._lay_mines(TEAM, p, 0.0)


# ------------------------------------------------------------------ Verhalten

## Auf der Lauer: Kommt jemand nah heran, bricht das Rudel hervor.
func _watch(sim: BattleSim) -> void:
	for g: int in lurks.keys():
		var p: Vector2 = lurks[g]
		if not sim._foe_near(TEAM, p, 680.0):
			continue
		lurks.erase(g)
		var pack := _fresh_pack(HUNT)
		var many := 0
		for u: Unit in sim.team_units[TEAM]:
			if u.group == g:
				u.group = pack
				u.engage = true
				many += 1
		if many > 0:
			sim.ev(BattleSim.Ev.AMBUSH, p, many)


func _search(sim: BattleSim) -> void:
	for f in finds:
		if f[2] == 2:
			continue
		var bd := INF
		for u: Unit in sim.team_units[0]:
			if u.alive and u.warp <= 0.0 and u.home == null and u.def.role == ShipDef.Role.WARSHIP:
				bd = minf(bd, u.pos.distance_to(f[0]) - (900.0 if u == mother else 0.0))
				if u.pos.distance_to(f[0]) < 230.0 + u.def.radius:
					f[2] = 2
					_salvage(sim, f)
					break
		if f[2] == 0 and bd < 1500.0:
			f[2] = 1
			sim.ev(BattleSim.Ev.FIND, f[0], -1)


func _salvage(sim: BattleSim, f: Array) -> void:
	var p: Vector2 = f[0]
	var far: float = f[3]
	var worth := 0.0
	match f[1]:
		Find.ORE:
			worth = roundf(500.0 + 1100.0 * far)
			sim.teams[0].ore += worth
		Find.SHIPS:   # Verschollene schließen sich an, je weiter draußen, desto größer
			var list: Array = [[2, 2], [2, 3], [4, 2], [4, 3], [5]][clampi(int(far * 5.0), 0, 4)]
			for i: int in list:
				for u in sim._spawn_ship(i, 0, p + Vector2.from_angle(sim.rng.randf() * TAU) * 130.0):
					u.goal = u.pos
					u.hull = u.hull_max * 0.6
					worth += 1.0
			sim._count_supply(0)
		Find.TRAP:
			var pack := _fresh_pack(HUNT)
			for u in _spawn(sim, p, (900.0 + 1500.0 * far) * mind.power, 260.0):
				u.group = pack
				worth += 1.0
			sim.ev(BattleSim.Ev.HATCH, p, 190.0)
		Find.MAP:
			sim.fog.chart(sim, p, 3400.0)
	sim.ev(BattleSim.Ev.FIND, p, f[1], worth)


## Was der Schwarm vorhat: weiterziehen und die Werft angreifen. Solange keine steht, sucht er das Mutterschiff.
func _plot(sim: BattleSim) -> void:
	if dead_heart:
		return
	spread -= 1.0
	if spread <= 0.0:
		spread = 45.0
		var from := _strongest(sim, 1700.0 * _worth(sim))
		if from >= 0:
			var goal := _next_world(sim, sim.center_of(from))
			if goal != NONE:
				spread = 170.0 / mind.power
				_send(sim, from, goal, 0.7)
	raid -= 1.0
	if raid <= 0.0:
		raid = 250.0
		var from := _strongest(sim, 0.0)
		if from < 0:
			from = heart
		var pack := _send(sim, from, YARD, 0.8)
		for u in _spawn(sim, sim.center_of(heart), (700.0 + 170.0 * age(sim)) * mind.power, 400.0):
			u.group = pack
		sim.ev(BattleSim.Ev.WAVE, sim.center_of(from), 0, 1)


## Der Planet mit den stärksten Wächtern, wenn sie mindestens so viel wert sind.
func _strongest(sim: BattleSim, least: float) -> int:
	var sum := {}
	for u: Unit in sim.team_units[TEAM]:
		if u.group >= DEN and u.group < LURK:
			sum[u.group - DEN] = sum.get(u.group - DEN, 0.0) + float(u.def.cost) / u.def.count
	var best := -1
	var most := least
	for c: int in sum:
		if sum[c] > most:
			most = sum[c]
			best = c
	return best


## Der nächste Planet, der noch sauber ist, lieber einer ohne Besitzer.
func _next_world(sim: BattleSim, p: Vector2) -> int:
	var best := NONE
	var bd := INF
	for cp in sim.points:
		if cp.owner == TEAM or cp.dome:
			continue
		var d := cp.pos.distance_to(p) * (1.0 if cp.owner < 0 else 1.3)
		for g: int in packs:
			if packs[g] == cp.cell:
				d += 4000.0
		if d < bd:
			bd = d
			best = cp.cell
	return best


func _send(sim: BattleSim, from: int, goal: int, part: float) -> int:
	var pack := _fresh_pack(goal)
	var list: Array = sim.team_units[TEAM].filter(func(u: Unit) -> bool: return u.group == DEN + from)
	for i in int(ceil(list.size() * part)):
		list[i].group = pack
	return pack


func _think(sim: BattleSim) -> void:
	var crews := {}
	for u: Unit in sim.team_units[TEAM]:
		if u.group > 0 and u.group < LURK and u.home == null and u.alive:
			if not crews.has(u.group):
				crews[u.group] = [] as Array[Unit]
			crews[u.group].append(u)
	for g: int in packs.keys():
		if not crews.has(g):
			packs.erase(g)
	for g: int in crews:
		if g >= DEN:
			_dwell(sim, g - DEN, crews[g])
		else:
			_lead(sim, g, crews[g])


## Wächter bleiben bei ihrem Planeten. Ist er verloren, ziehen sie zum nächsten.
func _dwell(sim: BattleSim, c: int, crew: Array[Unit]) -> void:
	var ours: bool = (c == heart and not dead_heart) or (sim.cells[c] != null and sim.cells[c].owner == TEAM)
	if not ours:
		if sim.cells[c] != null and sim.cells[c].site and sim.cells[c].owner < 0 and age(sim) < 4.0:
			return   # hockt anfangs auf der alten Station
		var to := _nearest_den(sim, crew[0].pos)
		var pack := _fresh_pack(HUNT) if to < 0 or (sim.cells[c] == null and c != heart) else DEN + to
		for u in crew:
			u.group = pack
		return
	var at := sim.center_of(c)
	var r := _wide(sim, c)
	for u in crew:
		if u.order == Unit.Order.IDLE and u.target == null and u.goal.distance_to(at) > r + 520.0:
			u.goal = at + Vector2.from_angle((u.pos - at).angle() + sim.rng.randf_range(-0.8, 0.8)) * sim.rng.randf_range(r + 60.0, r + 320.0)
			u.order = Unit.Order.MOVE
			u.engage = true
			u.pace = INF


func _lead(sim: BattleSim, g: int, crew: Array[Unit]) -> void:
	var goal: int = packs.get(g, HUNT)
	if goal == HUNT:
		_chase(sim, crew)
		return
	if goal == YARD:
		_march(sim, YARD, crew, false)
		return
	var cp: ControlPoint = sim.cells[goal]
	if cp == null:   # Dort steht jetzt die Werft.
		packs[g] = YARD
	elif cp.owner == TEAM:   # Geschafft: Sie nisten sich ein.
		packs.erase(g)
		for u in crew:
			u.group = DEN + goal
		if cp.hives == 0:
			cp.eaten = 0.08
			_grow_hive(sim, goal)
	else:
		_march(sim, goal, crew, false)


func _chase(sim: BattleSim, crew: Array[Unit]) -> void:
	var mid := crew[0].pos
	var best: Unit = null
	var bd := INF
	for u: Unit in sim.team_units[0]:
		if u.alive and u.warp <= 0.0 and u.home == null:
			var d := u.pos.distance_to(mid)
			if d < bd:
				bd = d
				best = u
	if best == null:
		return
	for u in crew:
		if u.target == null and (u.order == Unit.Order.IDLE or u.goal.distance_to(best.pos) > 700.0):
			u.goal = best.pos + Vector2.from_angle(sim.rng.randf() * TAU) * sim.rng.randf_range(60.0, 260.0)
			u.order = Unit.Order.MOVE
			u.engage = true
			u.pace = INF


# ------------------------------------------------------------------ Für die Anzeige

## Was gerade zu tun ist: [Überschrift, Text, Fortschritt 0..1 oder -1]
func task(sim: BattleSim) -> Array:
	if base == null:
		if _site != null:
			return ["Werft bauen", "Gegner zu nah, die Bautrupps warten" if _crew < 0 else "%d Bauschiff%s arbeite%s" % [_crew, "" if _crew == 1 else "e", "t" if _crew == 1 else "n"], _site.works]
		for cp in sim.points:
			if cp.site and sim.fog.knows(sim, cp.cell):
				return ["Werft bauen", "Schick ein Bauschiff zu %s" % cp.name, -1.0]
		return ["Erkunden", "Finde eine alte Station", -1.0]
	var seen := 0
	for cp in sim.points:
		seen += 1 if sim.fog.owner(sim, cp.cell) == TEAM else 0
	var lair: bool = sim.fog.knows(sim, heart)
	if dead_heart:
		return ["Säubern", "noch %d befallen" % sick if sick > 0 else "noch %d Sporen" % spores.size(), -1.0]
	if seen == 0:
		return ["Säubern", "Brutplanet gefunden: Greif seine Brutstöcke an" if lair else "Nichts in Sicht. Such weiter nach dem Brutplaneten", -1.0]
	return ["Säubern", "%d befallen, Brutplanet %s" % [seen, "gefunden" if lair else "unbekannt"], -1.0]
