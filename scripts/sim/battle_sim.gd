class_name BattleSim
extends RefCounted
## Komplette Gefechtslogik in festen Schritten, ohne Grafik und Eingabe.
## Spieler und KI benutzen dieselben Befehle (Abschnitt "Befehle").

const STEP := 1.0 / 30.0
const MAX_SHOTS := 800
const MANY_SHOTS := 6000   ## mit Rechenkern
const KERN := 4            ## diese Fassung von tools/kern gehört zu den Regeln hier
## Anteil der Startflotte, der gleich auf dem Feld steht. Der Rest wartet im Hyperraum.
const FIRST_WAVE := 0.6
## Ab dann halten Stationen jede Minute weniger aus, große Karten bekommen mehr Zeit.
const SIEGE_START := 420.0
const CELL := 340.0
## Getarnte Schiffe und Schiffe im Nebel sieht man erst aus dieser Nähe.
const HIDE_SIGHT := 300.0
const TOWERS_PER_SECTOR := 6
## So weit neben einem Erzbrocken darf der Finger liegen, das Bergwerk rastet auf ihm ein.
const DIG_SNAP := 210.0
const MINE_FIELDS := 10
## Erz pro Sekunde, das die Heimatwelt immer liefert.
const BASE_INCOME := 12.0
const MINE_DAMAGE := 230.0
## Dauer des Anflugs aus dem Hyperraum.
const WARP := 0.9
## So weit vor ihrem Platz fallen Schiffe aus dem Hyperraum und gleiten den Rest.
const GLIDE := 80.0
const TICKETS := 600.0
## Sekunden, die man die Planeten für den nächsten Rang halten muss (Index = jetziger Rang).
const RANK_TIME: Array[float] = [0.0, 35.0, 70.0, 110.0, 150.0]
const AURA := 340.0
const PLANET_SIGHT := 950.0
## Luft zwischen zwei Rümpfen. Wer dichter kommt, wird sanft weggeschoben.
const SPACE := 16.0
## So viele Sekunden schauen Schiffe voraus und machen einen Bogen, bevor es eng wird.
const LOOK := 6.0
## Ausweichen beginnt sanft und klingt noch sanfter aus, sonst zappeln die Schiffe.
const EASE_IN := 0.25
const EASE_OUT := 0.08
## Anteil der gewünschten Fahrt an der Vorhersage, der Rest ist die wirkliche.
const WISH := 0.4
const HELM := 3.0      ## so rasch folgt das Ruder, höchstens mit def.turn
const AROUND := 1.4    ## Bogen um ein stehendes Schiff
const ASIDE := 0.75    ## kleiner Schlenker vor einem, das selbst fährt
const OUTPOST := 640.0  ## so weit repariert ein Vorposten
const PILOT := 900.0    ## so weit voraus sucht ein Schiff seinen Weg um Liegende
const DECKS := 3        ## so viele Höhen gibt es über und unter der Ebene
const FAR := 2.6        ## so viele Sekunden im Voraus wechselt ein Schiff die Höhe
const CLEAR := 7.0      ## Luft zwischen zwei Rümpfen auf gleicher Höhe
const LIFT := 1.3       ## so schnell steigt es, in Höhen je Sekunde
const SIDLE := 9.0      ## Schub der Steuerdüsen, wenn keine Höhe frei ist
const FEW := 6          ## um so viele Liegende macht es einen Bogen, bei mehr geht es darüber
const BEND := 0.17      ## Schritt, in dem es Umwege ausprobiert
const BLAST := 260.0    ## Stoß einer Druckwelle, siehe _blast()
const DRIFT := 0.35    ## seitlicher Versatz mit den Steuerdüsen, dabei bleibt der Bug gerade
## Zuschlag auf das Tempo, wenn weit und breit kein Gegner ist.
const CRUISE := 3.4
const WARD := 0.7
## Treffer von hinten auf mittlere und große Schiffe. Der Bug ist dafür besser gepanzert.
const REAR := 1.4
const BOW := 0.88
const PART_AT := Unit.PART_AT   # der Rechenkern liest sie hier
const PART_HP := Unit.PART_HP
const MEND := 40.0          ## Sekunden ohne Treffer, bis eine zerschossene Trefferzone wieder geht
const PICKED := 1.3         ## gezielter Schuss: So viel mehr bekommt die Zone ab …
const SPARED := 0.7         ## … und so viel nur noch die Hülle
const ADRIFT := 0.12        ## Tempo ohne Antrieb
const LAST_GUNS := 0.25     ## Feuerrate mit zerschossenen Geschützen
const SALVAGE := 0.25       ## so viel vom Preis steckt noch im Wrack
const HULK_TIME := 300.0    ## so lange bleibt es liegen
const HULKS := 40
## Schaden im Verhältnis zur eigenen Stärke, ab dem ein Schiff einen Stern bekommt.
const STARS: Array[float] = [1.3, 3.2, 6.5]

## Ausgleich für den, der allein gegen mehrere steht, je Gegner zu viel.
const EXTRA_FLEET := 0.35
const EXTRA_ROOM := 40.0
const EXTRA_ORE := 0.25
const EXTRA_HULL := 0.03

enum Ev { SHOT, HIT, SHIELD_HIT, BOOM, BEAM, SPAWN, STRIKE_WARN, STRIKE, JUMP, UPGRADE, POINT, ALARM, BUILT, RANK, TOWER, CUT, LEAVE, STAR, BREAK, DOME, DOME_DOWN, DOME_UP, MINE, OUT,
	NET, WARD_LOST, MODULE, LAND,
	WAVE, EATEN, HATCH,   # Schwarm: neue Welle, Planet leer gefressen, Larven geschlüpft
	FOUND,     # Kampfnebel: Der Spieler hat einen Planeten entdeckt (Platz oder -1 für eine Werft, Mannschaft)
	BASE, FIND, AMBUSH, HIVE,   # Säuberung: Werft gebaut (1) oder verloren (0), Fund (Art, Menge), Hinterhalt, letzter Brutstock bei einem Planeten weg (Platz)
	GNAW, WALL, ZAP, LANCE,   # Heimatverteidigung: Schaden an der Heimatwelt (Rest), Ionenpfeiler aus oder an (Mannschaft, 0/1), Tier am Wall, Sonnenlanze
	TRADE }    # Handel: siehe Trade.Ev, dazu Weg, Erz oder Stufe
const EV_STRIDE := 6
## Ereignisse für Grafik und Ton: je 6 Zahlen (Art, x, y, a, b, c).
var events := PackedFloat32Array()

var size := Vector2(4600, 2400)
var bounds := Rect2()
var time := 0.0
var tick := 0
var winner := -1             ## Seite, die gewonnen hat
var teams: Array[TeamState] = []
var sides := 2               ## Bündnisse, siehe TeamState.side. Der Spieler ist auf Seite 0.
var units: Array[Unit] = []
var team_units: Array = []   ## Schiffe und Anlagen je Mannschaft
var foes: Array = []         ## je Seite alle Gegner, siehe against()
var by_id := {}
var points: Array[ControlPoint] = []
var map: MapDef
var layout := 0              ## Startwert, aus dem dieses Sonnensystem gewürfelt ist
var system: StarSystem
var cells: Array = []        ## Planet je Platz im System, null bei den Heimatwelten
var home := PackedInt32Array()
var fell := -1               ## zuletzt geschlagene Mannschaft
var zones: Array[Zone] = []
var cheated := false         ## Hier wurde getestet, das Ergebnis zählt nicht.
var domination := false      ## Sieg auch über gehaltene Planeten
var tickets := PackedFloat32Array()   ## je Seite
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
var shot_by: Array[Unit] = []

var strikes: Array = []   ## [Zeit, Position, Team, Schaden]
var probes: Array = []    ## Sonden: [Alter, Ort, Seite, Umkreis, Dauer, Start], unter 0 noch unterwegs
var fields: Array[MineField] = []
var domes: Array[Unit] = []  ## je Platz im System der Generator, dessen Schild gerade steht
var missions: Array[Mission] = []
var swarm: Swarm             ## Verteidigung: führt Mannschaft 1, sonst null
var contest := -1            ## Platz des Planeten, auf dem der Spieler gerade am Boden kämpft: Dort will der Gegner den Himmel zurück.
var camp: Camp               ## Gefecht mit Bodenkampf: Der Angreifer kommt ohne Werft an, sonst null
var fog := Fog.new()         ## was der Spieler vom System kennt
var closed := {}             ## gesperrte Routen, siehe lane_key(): Seiten, die nicht durchkommen, als Bits

var _grid := {}
var kern: RefCounted        ## Rechenkern der PC-Engine (tools/kern), sonst null: Dann rechnet alles in GDScript.
var _kern_asked := false
var me := 0                  ## Mannschaft, die an diesem Gerät gespielt wird
var eye := 0                 ## und ihre Seite: aus ihrer Sicht zeigt die Anzeige das Gefecht
var link: RefCounted         ## Multiplayer: Leitung zu den anderen Geräten (Link), sonst null
var echo := false            ## Dieses Gerät rechnet nur mit. Was entsteht und was zerstört wird, sagt der Gastgeber.
var sure := false            ## und das hier kommt gerade von ihm


func setup(cfg: Dictionary) -> void:
	layout = cfg.get("layout", cfg.map.field_seed)
	var facs: Array = cfg.get("factions", [0, 1])
	var ally: Array = cfg.get("sides", range(facs.size()))
	Unit.eye = 0
	map = cfg.map.rolled(layout, facs.size())
	size = map.size()
	siege_start = SIEGE_START + map.planets() * 24.0
	domination = cfg.get("domination", false)
	bounds = Rect2(Vector2(90, 90), size - Vector2(180, 180))
	if cfg.has("swarm"):
		swarm = Purge.new() if cfg.has("purge") else (Siege.new() if cfg.has("siege") else Swarm.new())
	var shots_max := MANY_SHOTS if has_kern() else MAX_SHOTS
	shot_pos.resize(shots_max)
	shot_vel.resize(shots_max)
	shot_ttl.resize(shots_max)
	shot_dmg.resize(shots_max)
	shot_kind.resize(shots_max)
	shot_team.resize(shots_max)
	shot_weapon.resize(shots_max)
	shot_target.resize(shots_max)
	shot_by.resize(shots_max)
	# Das Sonnensystem hängt nur von Karte und Wurf ab, alles Weitere vom Gefecht.
	rng.seed = layout
	_build_field(map)
	rng.seed = cfg.get("seed", map.field_seed)
	home = _seats(ally)
	sides = ally.max() + 1
	tickets.resize(sides)
	tickets.fill(TICKETS)
	for s in sides:
		foes.append([])
	for t in facs.size():
		team_units.append([])
	for cp in points:
		cp.presence.resize(facs.size())
	for f in rocks:
		f.miners.resize(facs.size())
	for t in facs.size():
		var ts := TeamState.new()
		ts.side = ally[t]
		var in_ := system.center - center_of(home[t])
		ts.front = (Vector2.RIGHT if in_.x > 0.0 else Vector2.LEFT) if facs.size() == 2 else in_.normalized()
		if map.lone > 0:
			ts.front = Vector2.from_angle(system.front)
		ts.fleet = Catalog.fleet(facs[t])
		ts.ships = ts.fleet.ships
		ts.flat = map.lone > 0 and ts.side == 0
		ts.wide = cfg.get("wide", has_kern())
		ts.towers = ts.fleet.towers + ts.fleet.works if ts.flat else ts.fleet.towers
		ts.pool.resize(ts.ships.size())
		var given: Array = cfg.get("mods", [])
		var mods: Dictionary = given[t] if t < given.size() else {}
		ts.ore = mods.get("ore", 900.0)
		ts.mod_damage = mods.get("damage", 1.0)
		ts.mod_hull = mods.get("hull", 1.0)
		ts.mod_income = mods.get("income", 1.0)
		ts.mod_supply = mods.get("supply", 0)
		var lv: PackedInt32Array = mods.get("levels", PackedInt32Array([1, 1, 1, 1, 1, 1]))
		for i in lv.size():
			ts.levels[i] = clampi(lv[i], 1, ts.plan(i).max_level())
		teams.append(ts)
		ts.station = _add(ts.fleet.station, t, center_of(home[t]), ts.front.angle())
		ts.station.seen = -1 if ts.side == 0 else ~1   # Die KI kennt jede Werft, der Spieler muss sie finden.
		ts.rally = ts.station.pos + _forward(t) * 620.0
		for i in ts.drones_max() if not _wild(t) else 0:
			_spawn_drone(t)
	if cfg.has("arrive"):
		camp = Camp.new()
		camp.setup(self, cfg.arrive)
	var fleets: Array = cfg.get("fleets", [])
	for t in fleets.size():
		var list: Array[Unit] = []
		var room := 0.0
		for i in fleets[t].size():
			room += int(fleets[t][i]) * teams[t].room(teams[t].ships[i])
		room *= cfg.get("first_wave", FIRST_WAVE)
		# Reihum von jedem Typ eines, damit die erste Welle gemischt ist.
		for k in 60:
			for i in fleets[t].size():
				if k >= int(fleets[t][i]):
					continue
				var need := teams[t].room(teams[t].ships[i])
				if room >= need or list.is_empty():
					room -= need
					list.append_array(_spawn_ship(i, t, teams[t].station.pos))
				else:
					teams[t].pool[i] += 1
		Formation.assign(list, teams[t].rally, _forward(t), Formation.Type.RANKS, bounds)
		# Die Flotte springt nacheinander ein, die größten Schiffe zuletzt.
		list.sort_custom(func(a: Unit, b: Unit) -> bool: return a.def.length < b.def.length)
		for i in list.size():
			var u := list[i]
			_place(u, u.goal, u.goal_rot)
			if cfg.get("warp_in", false):
				_place(u, u.goal - Vector2.from_angle(u.goal_rot) * GLIDE, u.goal_rot)
				u.warp = WARP + 0.4 + 2.4 * i / list.size()
				u.warp_seen = u.side == 0
		_count_supply(t)
	if camp != null:
		camp.escort(self)
		_count_supply(camp.team)
	var held: Array = cfg.get("held", [])   # Galaxis: Der Verteidiger besitzt schon einen Teil des Systems.
	for t in held.size():
		for cp in claim(t, held[t]):
			cp.owner = t
			cp.by = t
			cp.progress = 1.0
	if swarm != null:
		swarm.setup(self, cfg.swarm, cfg.get("purge", cfg.get("waves", 10)), cfg.get("prep", 300.0))
	if cfg.has("galaxy") and swarm is Purge:   # Die Flotte wartet im Hyperraum, bis das Mutterschiff einen Platz hat.
		for i in fleets[0].size():
			teams[0].pool[i] = int(fleets[0][i])
	_link()
	_update_sight()
	fog.setup(self)
	if cfg.get("ground", false):   # Späher haben das System schon vermessen, nur die Flotten sieht man nicht.
		fog.reveal(self)
		for ts in teams:   # Auch die Raumstationen gehören zur Karte, sonst sähe man dort nur einen leeren Himmel.
			ts.station.seen = -1
	if map.lone > 0:   # Das eigene System kennt man, nur nicht, was gerade darin herumfliegt.
		fog.reveal(self)


## Befehl eines Spielers oder einer KI. Im Multiplayer erfahren ihn auch die anderen Geräte, siehe Link.CALLS.
func tell(what: StringName, args: Array) -> Variant:
	return callv(what, args) if link == null else link.tell(what, args)


## An diesem Gerät wird Mannschaft t gespielt.
func look_from(t: int) -> void:
	me = t
	eye = teams[t].side
	Unit.eye = eye


## Gehört diese Mannschaft zum Schwarm? Der wirtschaftet nicht.
## Steht die Werft schon? In der Säuberung kommt man nur mit dem Mutterschiff an.
func based(t: int) -> bool:
	return home[t] >= 0


func _wild(t: int) -> bool:
	return swarm != null and t == Swarm.TEAM


## Nach dem Auftauen: Geometrie des Systems, die nicht im Spielstand steht.
func rebuild() -> void:
	map = map.rolled(layout, teams.size())
	var g := RandomNumberGenerator.new()
	g.seed = layout
	system = StarSystem.new(map, g)


## Um wie viel die stärkste andere Seite größer ist: 0 gleich viele, 2 einer gegen drei.
static func outnumbered(ally: Array, t: int) -> float:
	var most := 0
	for s: int in ally:
		if s != ally[t]:
			most = maxi(most, ally.count(s))
	return maxf(0.0, most / float(ally.count(ally[t])) - 1.0)


## Wer in der Unterzahl ist, bringt mehr Schiffe mit.
static func reinforced(ally: Array, t: int, fleet: Array) -> PackedInt32Array:
	var k := 1.0 + outnumbered(ally, t) * EXTRA_FLEET
	return PackedInt32Array(fleet.map(func(n: int) -> int: return roundi(n * k)))


## Und bekommt mehr Erz, mehr Platz und zähere Schiffe.
static func helped(ally: Array, t: int, mods: Dictionary) -> Dictionary:
	var x := outnumbered(ally, t)
	if x <= 0.0:
		return mods
	return mods.merged({"ore": mods.get("ore", 900.0) * (1.0 + x), "supply": mods.get("supply", 0) + roundi(x * EXTRA_ROOM), "income": 1.0 + x * EXTRA_ORE,
		"hull": 1.0 + x * EXTRA_HULL, "damage": 1.0 + x * EXTRA_HULL}, true)


## Verteilt die Mannschaften auf die Heimatwelten: Verbündete sitzen nebeneinander.
func _seats(ally: Array) -> PackedInt32Array:
	var n := ally.size()
	var row := range(n)   # reihum, der Spieler zuerst
	row.sort_custom(func(a: int, b: int) -> bool: return a < b if ally[a] == ally[b] else ally[a] < ally[b])
	var out := PackedInt32Array()
	out.resize(n)
	for i in n:   # gegen den Uhrzeigersinn: Zu viert sitzt der Verbündete dann unten links
		out[row[i]] = system.homes[(n - i) % n]
	return out


func _build_field(m: MapDef) -> void:
	system = StarSystem.new(m, rng)
	var n := system.spots.size()
	home = system.homes
	if m.lone > 0:
		_build_lone(m)
		return
	# Jeder Planet kommt in allen Ausschnitten vor, damit alle Seiten dasselbe vorfinden.
	cells.resize(n)
	domes.resize(n)
	var bag := []
	for c in range(1, n / system.fold):
		bag.append([0, 1, 0, 3, 2, 0, 3, 1, 0, 2][bag.size() % 10])
	for i in range(bag.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var h: int = bag[i]
		bag[i] = bag[k]
		bag[k] = h
	var names := NAMES.duplicate()
	for i in range(names.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var h: String = names[i]
		names[i] = names[k]
		names[k] = h
	for c in range(1, (n + 1) / 2 if system.fold == 2 else n / system.fold):
		var same := system.twins(c)
		if same.size() == 1:
			_add_point(c, ControlPoint.Kind.TURRET, 0, names.pop_back())
			continue
		var kind: int = bag.pop_back()
		var look: int = rng.randi() % ControlPoint.LOOKS[kind].size()
		for o in same:
			_add_point(o, kind, look, names.pop_back())
	var st := center_of(home[0])
	for off: Vector2 in [Vector2(-90, -470), Vector2(170, 430), Vector2(330, -390), Vector2(-150, 455)]:
		_mirror_rock((st + off).clamp(Vector2(110, 110), size - Vector2(110, 110)), m.ore_amount * 0.8)
	var pairs := m.ore_fields
	var tries := 0
	while pairs > 0 and tries < 900:
		tries += 1
		var cp: ControlPoint = points[rng.randi_range(0, points.size() - 1)]
		var p := cp.pos + Vector2.from_angle(rng.randf() * TAU) * (cp.r + rng.randf_range(190, 520))
		if p.x > 130 and p.y > 130 and p.x < size.x - 130 and p.y < size.y - 130 and _free_spot(p, 260 if tries < 500 else 190):
			_mirror_rock(p, m.ore_amount * rng.randf_range(0.8, 1.4))
			pairs -= 1
	for i in m.belts:
		_lay_belt()
	_lay_clouds(Zone.Kind.NEBULA, m.nebulas, 420.0, 700.0)
	_lay_clouds(Zone.Kind.BELT, 1, 330.0, 470.0)


## Heimatverteidigung: eine Heimatwelt, bis zu zwei Planeten und Erzbrocken bis weit nach vorn.
func _build_lone(m: MapDef) -> void:
	var n := system.spots.size()
	cells.resize(n)
	domes.resize(n)
	var names := NAMES.duplicate()
	var kinds := [ControlPoint.Kind.REFINERY, ControlPoint.Kind.REACTOR, ControlPoint.Kind.DOCK, ControlPoint.Kind.TURRET]
	for c in range(1, n):
		var kind: int = kinds.pop_at(rng.randi() % kinds.size())
		_add_point(c, kind, rng.randi() % ControlPoint.LOOKS[kind].size(), names.pop_at(rng.randi() % names.size()))
	var at := Siege.world(self)
	var ahead := Vector2.from_angle(system.front)
	var area := Rect2(Vector2(300, 300), size - Vector2(600, 600))
	var left := m.ore_fields
	for attempt in 900:
		if left <= 0:
			break
		# Ein Drittel liegt bei der Heimatwelt, der Rest lockt nach draußen.
		var p := at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(Siege.PLANET + 260.0, 1500.0)
		if left <= m.ore_fields * 2 / 3:
			p = Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
			if m.lone == 1 and (p - at).dot(ahead) > (size.x - 3000.0) * 0.6:   # nicht direkt vor den Toren des Schwarms
				continue
		if area.has_point(p) and p.distance_to(at) > Siege.PLANET + 170.0 and _free_spot(p, 330.0):
			_put_rock(p, m.ore_amount * rng.randf_range(0.8, 1.4))
			left -= 1
	for i in m.belts:
		_lay_belt()
	_lay_clouds(Zone.Kind.NEBULA, m.nebulas, 480.0, 800.0)
	_lay_clouds(Zone.Kind.BELT, 2, 330.0, 470.0)


## Ein Stück Asteroidengürtel zwischen zwei Umlaufbahnen, dazu sein Spiegelbild.
func _lay_belt() -> void:
	for attempt in 30:
		var axes := system.belt * rng.randf_range(0.9, 1.1)
		var f := rng.randf()
		var chain: Array = []
		var want := rng.randi_range(4, 9) if system.fold == 2 else rng.randi_range(3, 6)
		var last := Vector2.INF
		for k in 400:
			var p := system.center + StarSystem._on(axes, f + k / 400.0)
			if last != Vector2.INF and p.distance_to(last) < 330.0:
				continue
			var r := rng.randf_range(215, 290)
			if not _roomy(p, r, 0.8) or (system.fold > 2 and system.apart(p) < 700.0):
				break
			chain.append([p, r])
			last = p
			if chain.size() >= want:
				break
		if chain.size() < 3:
			continue
		for e: Array in chain:
			for q in system.images(e[0]):
				zones.append(Zone.new(Zone.Kind.BELT, q, e[1], zones.size()))
		return


func _lay_clouds(kind: int, left: int, r0: float, r1: float) -> void:
	var tries := 0
	while left > 0 and tries < 500:
		tries += 1
		var r := rng.randf_range(r0, r1)
		var p := Vector2(rng.randf_range(500, size.x - 500), rng.randf_range(400, size.y - 400))
		if system.apart(p) > r * 1.7 and _roomy(p, r, 0.9, kind == Zone.Kind.NEBULA):
			for q in system.images(p):
				zones.append(Zone.new(kind, q, r, zones.size()))
			left -= 1


## Platz für einen Nebel oder Asteroiden: Heimat, Sonnen und Planeten bleiben frei.
func _roomy(p: Vector2, r: float, near: float, over_planets := false) -> bool:
	for h in home:
		if p.distance_to(center_of(h)) < r + 900.0:
			return false
	for z in zones:
		if z.pos.distance_to(p) < z.r + r * near:
			return false
	for s: Array in system.suns:
		if p.distance_to(s[0]) < r * 0.7 + s[1] + 120.0:
			return false
	if not over_planets:
		for cp in points:
			if p.distance_to(cp.pos) < cp.r + r + 60.0:
				return false
	return Rect2(Vector2(200, 200), size - Vector2(400, 400)).has_point(p)


const NAMES: Array[String] = ["Korven", "Ashari", "Velmora", "Drun", "Ostara", "Kesh", "Myrrha", "Tolvan", "Sarn", "Ibexa",
	"Quor", "Nerith", "Halvar", "Zephra", "Orune", "Brakk", "Cindal", "Lumae", "Vexis", "Thorne", "Eldur", "Pallas",
	"Rhune", "Sovar", "Tamsin", "Ulgar", "Wyrd", "Yorrik", "Zadok", "Isolde", "Arkon", "Belisar", "Caldur", "Dessia",
	"Fenra", "Gorran", "Hexa", "Jorun", "Krait", "Lazul", "Morvan", "Nyx", "Ophira", "Pyrrh", "Skarn", "Talos"]


func _add_point(c: int, kind: int, look: int, title: String) -> void:
	var cp := ControlPoint.new()
	cp.cell = c
	cp.kind = kind as ControlPoint.Kind
	cp.pos = center_of(c)
	cp.name = title
	cp.look = ControlPoint.LOOKS[kind][look] if map.looks.is_empty() else map.looks[points.size() % map.looks.size()]
	cp.r = ControlPoint.SIZES[cp.look]
	cp.ring = cp.r + 150.0
	cells[c] = cp
	points.append(cp)


## Die Planeten, die Mannschaft t bei diesem Anteil am Anfang besitzt: die nächsten an ihrer Heimat.
func claim(t: int, share: float) -> Array[ControlPoint]:
	if home[t] < 0:
		return []
	var near := points.duplicate()
	var from := center_of(home[t])
	near.sort_custom(func(a: ControlPoint, b: ControlPoint) -> bool: return a.pos.distance_squared_to(from) < b.pos.distance_squared_to(from))
	return near.slice(0, roundi(near.size() * share))


func center_of(c: int) -> Vector2:
	return system.spots[c]


func cell_at(p: Vector2) -> int:
	return system.cell_at(p)


func cell_name(c: int) -> String:
	if cells[c] != null:
		return cells[c].name
	if camp != null and camp.base != null and camp.base.cell == c:
		return camp.base.name
	var t := home.find(c)
	var own: String = teams[t].fleet.faction.home
	var twins := 0
	for o in t:
		if teams[o].fleet == teams[t].fleet:
			twins += 1
	return ["", "Neu-", "Alt-", "Groß-", "Klein-", "Ober-", "Unter-", "Fern-"][twins] + own


func cell_owner(c: int) -> int:
	if cells[c] == null:
		var t := home.find(c)
		return t if teams[t].alive else -1
	return cells[c].owner


## Kämpfen diese Mannschaften gegeneinander? -1 steht für niemanden.
func hostile(a: int, b: int) -> bool:
	return a >= 0 and b >= 0 and teams[a].side != teams[b].side


## Planeten, um die sich je zwei Mannschaften streiten. Zu zweit sind das alle.
func share() -> float:
	return maxf(1.0, points.size() * 2.0 / teams.size())


func friendly(a: int, b: int) -> bool:
	return b >= 0 and teams[a].side == teams[b].side


## Alle Gegner dieser Mannschaft.
func against(t: int) -> Array:
	return foes[teams[t].side]


## Gehört der Planet dieser Seite und ist er mit ihrer Werft verbunden?
func holds(t: int, c: int) -> bool:
	return (c == home[t] and teams[t].alive) or (cells[c] != null and cells[c].owner == t and cells[c].linked)


func neighbours(c: int) -> PackedInt32Array:
	return system.lanes[c]


static func lane_key(a: int, b: int) -> int:
	return mini(a, b) * 256 + maxi(a, b)


## Kommt der Nachschub dieser Mannschaft hier durch? Blockaden des Gegners schneiden Routen ab.
func lane_open(t: int, a: int, b: int) -> bool:
	return closed.get(lane_key(a, b), 0) >> teams[t].side & 1 == 0


func _close_lanes() -> void:
	closed.clear()
	for m in missions:
		if not m.firm:
			continue
		var others := ((1 << sides) - 1) & ~(1 << m.side)
		if m.lane.x >= 0:
			var k := lane_key(m.lane.x, m.lane.y)
			closed[k] = closed.get(k, 0) | others
		elif m.cell >= 0:
			for n in neighbours(m.cell):
				var k := lane_key(m.cell, n)
				closed[k] = closed.get(k, 0) | others


## Eine Sperre steht jetzt oder ist gefallen.
func net_changed(m: Mission) -> void:
	var before := _cut_off(m.side)
	_link()
	ev(Ev.NET, m.spot, m.team, m.kind, _cut_off(m.side) - before if m.firm else -1)


## Wie viele Planeten der Gegner dieser Seite keine Verbindung haben.
func _cut_off(side: int) -> int:
	var n := 0
	for cp in points:
		if cp.owner >= 0 and teams[cp.owner].side != side and not cp.linked:
			n += 1
	return n


## Hält eine feindliche Sperre hier den Reiseantrieb auf?
func _netted(u: Unit) -> bool:
	for m in missions:
		if m.firm and m.side != u.side:
			if Geometry2D.get_closest_point_to_segment(u.pos, m.a, m.b).distance_squared_to(u.pos) < Mission.NET * Mission.NET:
				return true
	return false


## Nur Planeten mit Verbindung zur eigenen Werft bringen etwas ein.
func _link() -> void:
	_close_lanes()
	for t in teams.size():
		if home[t] < 0:   # Der Schwarm hat keine Werft.
			continue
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
				if not done.has(n) and (friendly(t, cell_owner(n)) or (cells[n] != null and cells[n].dead)) and lane_open(t, c, n):   # auch über Verbündete
					done[n] = true
					open.append(n)
		var tied := 1
		for cp in points:
			if cp.owner == t:
				var now := done.has(cp.cell)
				tied += 1 if now else 0
				if cp.linked and not now and not cp.fresh:
					ev(Ev.CUT, cp.pos, t)
				cp.linked = now
				cp.fresh = false
		var ts := teams[t]
		ts.sectors = tied
		ts.held = own


func _free_spot(p: Vector2, d: float) -> bool:
	for r in rocks:
		if r.pos.distance_to(p) < d or (system.fold == 2 and r.pos.distance_to(size - p) < d):
			return false
	for cp in points:
		if cp.pos.distance_to(p) < cp.r + 95.0:
			return false
	for h in home:
		if center_of(h).distance_to(p) < 460:
			return false
	for s: Array in system.suns:
		if p.distance_to(s[0]) < s[1] + 230.0:
			return false
	return system.apart(p) > d


func _mirror_rock(p: Vector2, ore: float) -> void:
	for q in system.images(p):
		_put_rock(q, ore)


func _put_rock(p: Vector2, ore: float) -> void:
	var r := OreField.new()
	r.pos = p
	r.ore = ore
	r.ore_max = ore
	r.look = rocks.size() % 3
	r.size = clampf(ore / 2600.0, 0.7, 1.4)
	r.spin = rng.randf_range(-0.12, 0.12)
	r.miners.resize(teams.size())
	rocks.append(r)


## Löst Verweise zwischen Schiffen, damit der Speicher frei wird.
func dispose() -> void:
	for u in units:
		u.target = null
		u.target2 = null
		u.forced = null
		u.home = null
		u.seers.clear()
		u.rock = null
		u.mission = null
	for m in missions:
		m.crew.clear()
		m.ward.clear()
	missions.clear()
	fallen.clear()
	units.clear()
	team_units.clear()
	foes.clear()
	by_id.clear()
	shot_target.fill(null)
	shot_by.fill(null)
	for cp in points:
		cp.target = null
	for ts in teams:
		ts.station = null
	for f in rocks:
		f.drill = null


func _forward(t: int) -> Vector2:
	return teams[t].front


# ------------------------------------------------------------------ Einheiten

func _add(d: ShipDef, t: int, p: Vector2, r: float) -> Unit:
	var u := Unit.new()
	u.id = next_id
	next_id += 1
	u.setup(d, t, p, r)
	u.scan = rng.randf() * 0.35
	var ts := teams[t]
	u.side = ts.side
	u.hull_max = d.hull * ts.mod_hull * (ts.hull_factor() if d.role == ShipDef.Role.WARSHIP else 1.0)
	u.shield_max = d.shield * ts.shield_factor()
	if d.role == ShipDef.Role.STATION:
		u.hull_max *= _station_factor(t)
	u.hull = u.hull_max
	u.shield = u.shield_max
	if not echo:   # sonst ist es nur ein Platzhalter, das echte kommt vom Gastgeber
		enroll(u)
		if link != null:
			link.born(u)
	return u


func enroll(u: Unit) -> void:
	u.seers.resize(sides)
	units.append(u)
	team_units[u.team].append(u)
	for s in sides:
		if s != u.side:
			foes[s].append(u)
	by_id[u.id] = u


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
	var digs := 0
	if kern != null:
		var sum: Array = kern.supply(t)
		s = sum[1 if ts.flat else 0]
		dr = sum[2]
		for u: Unit in sum[3]:
			digs += 1 if ts.flat or holds(t, cell_at(u.pos)) else 0
	for u: Unit in team_units[t] if kern == null else []:
		if u.def.role == ShipDef.Role.DRONE:
			dr += 1
		elif u.home == null and u.def.role == ShipDef.Role.WARSHIP:
			s += ts.room(u.def) / float(u.def.count)
		elif u.def.duty == ShipDef.Duty.DIG and u.building <= 0.0 and (ts.flat or holds(t, cell_at(u.pos))):
			digs += 1
	ts.digs = digs
	ts.supply_used = ceili(s)
	ts.drones = dr
	var q := 0
	for j in ts.queue:
		q += ts.room(ts.ships[j.ship])
	ts.supply_queued = q
	q = 0
	for i in ts.pool.size():
		q += ts.pool[i] * ts.room(ts.ships[i])
	ts.supply_pool = q
	var m := 58 + 24 * ts.levels[Catalog.Up.COMMAND] + ts.mod_supply
	for cp in points:
		if cp.owner == t and cp.linked and cp.kind == ControlPoint.Kind.DOCK:
			m += 10
	ts.supply_max = mini(m, TeamState.SUPPLY_HARD_MAX) + ts.bonus_supply
	if ts.flat:
		ts.supply_max = mini(TeamState.FLAT_MAX, 50 + 50 * ts.levels[Catalog.Up.COMMAND])
	ts.supply_plan = ts.supply_max
	if ts.wide:
		ts.supply_plan = maxi(ts.supply_max, 80 + int(time * 0.3))
		ts.supply_max = TeamState.WIDE_MAX if not ts.cheats.has("limit") else TeamState.NO_LIMIT
	elif ts.cheats.has("limit"):
		ts.supply_max = 999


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
	return winner < 0 and ts.alive and (camp == null or based(t)) and ts.ship_lock(d) == "" and ts.ore >= d.cost and (not d.mega or megas(t) == 0) \
		and ts.queue.size() < ts.queue_max() and supply(t) + ts.room(d) <= ts.supply_max


## Megaschiffe dieser Mannschaft: auf dem Feld, im Hyperraum und in Bau.
func megas(t: int) -> int:
	var ts := teams[t]
	var n := 0
	for i in ts.ships.size():
		if ts.ships[i].mega:
			n += ts.pool[i]
			for j in ts.queue:
				n += 1 if j.ship == i else 0
	for u: Unit in team_units[t]:
		n += 1 if u.def.mega and u.alive else 0
	return n


## Belegtes Flottenlimit: auf dem Feld, im Hyperraum und in Bau.
func supply(t: int) -> int:
	return teams[t].supply_used + teams[t].supply_pool + teams[t].supply_queued


func build(t: int, ship: int) -> bool:
	if not can_build(t, ship):
		return false
	var ts := teams[t]
	var j := TeamState.Job.new()
	j.ship = ship
	j.total = ts.ships[ship].build_time
	ts.queue.append(j)
	ts.ore -= ts.ships[ship].cost
	ts.supply_queued += ts.room(ts.ships[ship])
	return true


## Nimmt den letzten Auftrag dieses Typs zurück und erstattet ihn ganz.
func cancel_build(t: int, ship: int) -> bool:
	var ts := teams[t]
	for i in range(ts.queue.size() - 1, -1, -1):
		if ts.queue[i].ship == ship:
			ts.ore += ts.ships[ship].cost
			ts.supply_queued -= ts.room(ts.ships[ship])
			ts.queue.remove_at(i)
			return true
	return false


## Warum hier kein Turm stehen kann. Leer heißt: Platz ist frei.
func tower_problem(t: int, kind: int, p: Vector2) -> String:
	var ts := teams[t]
	if winner >= 0 or ts.ore < ts.towers[kind].cost:
		return "Zu wenig Erz für %s" % ts.towers[kind].title
	if ts.flat:
		return (swarm as Siege).site_problem(self, kind, p)
	var c := cell_at(p)
	var duty := ts.towers[kind].duty
	if duty == ShipDef.Duty.MINES:
		return _mine_problem(t, c, p)
	if duty == ShipDef.Duty.DIG:
		var rock := rock_near(p)
		if rock == null:
			return "Bergwerke stehen nur auf Erzbrocken. Tippe auf einen, der grün leuchtet"
		if not holds(t, cell_at(rock.pos)):
			return "Dieser Erzbrocken liegt nicht bei einem deiner Planeten"
		var world: ControlPoint = cells[cell_at(rock.pos)]
		if world != null and world.guard >= 0 and world.guard != t:
			return "%s ist am Boden noch besetzt. Lande dort und erobere ihn, dann kannst du bauen" % world.name
		if rock.drill != null:
			return "Auf diesem Erzbrocken steht schon ein Bergwerk"
		return _foe_close(t, rock.pos)
	if not bounds.has_point(p) or not holds(t, c) or not system.inside(c, p):
		return "Anlagen gehen nur ins Gebiet eigener, verbundener Planeten"
	if cells[c] != null and cells[c].guard >= 0 and cells[c].guard != t:
		return "%s ist am Boden noch besetzt. Lande dort und erobere ihn, dann kannst du bauen" % cell_name(c)
	if towers_in(t, c) >= TOWERS_PER_SECTOR:
		return "Bei %s stehen schon %d Anlagen" % [cell_name(c), TOWERS_PER_SECTOR]
	if duty == ShipDef.Duty.SHIELD:
		if cells[c] == null:
			return "Die Werft hat schon ihren Planetenschild"
		if towers_in(t, c, duty) > 0:
			return "%s hat schon einen Schildgenerator" % cell_name(c)
		if p.distance_to(cells[c].pos) > cells[c].ring + 60.0:
			return "Der Generator muss näher an den Planeten"
	if p.distance_to(ts.station.pos) < 290.0:
		return "Zu nah an der Werft"
	if cells[c] != null and p.distance_to(cells[c].pos) < cells[c].r + 40.0:
		return "Anlagen brauchen Platz neben dem Planeten"
	for r in rocks:
		if r.pos.distance_to(p) < 85.0 * r.size + 45.0:
			return "Hier liegt ein %s" % ("Asteroid" if r.hulk == null else "Wrack")
	for u: Unit in team_units[t]:
		if u.def.role == ShipDef.Role.TOWER and u.pos.distance_to(p) < 100.0:
			return "Zu nah an einer anderen Anlage"
	return _foe_close(t, p)


func _foe_close(t: int, p: Vector2) -> String:
	for u: Unit in against(t):
		if u.seen_by(teams[t].side) and u.def.role != ShipDef.Role.DRONE and u.pos.distance_to(p) < 420.0:
			return "Der Gegner ist zu nah"
	return ""


## Nächster Erzbrocken in Reichweite des Fingers.
func rock_near(p: Vector2) -> OreField:
	var best: OreField = null
	var bd := DIG_SNAP
	for f in rocks:
		var d := f.pos.distance_to(p)
		if d < bd and f.hulk == null:
			bd = d
			best = f
	return best


## Freie Erzbrocken bei eigenen, verbundenen Planeten.
func free_rocks(t: int) -> Array[OreField]:
	return rocks.filter(func(f: OreField) -> bool: return f.drill == null and f.hulk == null and (teams[t].flat or holds(t, cell_at(f.pos))))


## Minen dürfen überall hin, wo man Sicht hat, nur nicht ins Gebiet des Gegners.
func _mine_problem(t: int, c: int, p: Vector2) -> String:
	var ts := teams[t]
	if not bounds.has_point(p):
		return "Das liegt außerhalb des Systems"
	if hostile(t, cell_owner(c)) and system.inside(c, p):
		return "%s gehört dem Gegner" % cell_name(c)
	if not lit(t, p):
		return "Dort hast du keine Sicht"
	if p.distance_to(ts.station.pos) < 420.0:
		return "Zu nah an der Werft"
	if cells[c] != null and p.distance_to(cells[c].pos) < cells[c].r + MineField.R * 0.8:
		return "Minen brauchen Platz neben dem Planeten"
	for s: Array in system.suns:
		if p.distance_to(s[0]) < s[1] + 200.0:
			return "Zu nah an der Sonne"
	var n := 0
	for f in fields:
		if f.team == t:
			n += 1
			if f.pos.distance_to(p) < MineField.R * 1.8:
				return "Hier liegen schon Minen"
	if n >= MINE_FIELDS:
		return "Mehr als %d Minenfelder gehen nicht" % MINE_FIELDS
	return _foe_close(t, p)


## Anlagen einer Seite bei diesem Planeten, auf Wunsch nur mit einer Aufgabe. Bergwerke zählen nur einzeln.
func towers_in(t: int, c: int, duty := -1) -> int:
	var n := 0
	for u: Unit in team_units[t]:
		if u.def.role == ShipDef.Role.TOWER and (u.def.duty != ShipDef.Duty.DIG if duty < 0 else u.def.duty == duty) and cell_at(u.pos) == c:
			n += 1
	return n


func build_tower(t: int, kind: int, p: Vector2) -> bool:
	if tower_problem(t, kind, p) != "":
		return false
	var ts := teams[t]
	var d := ts.towers[kind]
	ts.ore -= d.cost
	if d.duty == ShipDef.Duty.MINES:
		_lay_mines(t, p, d.build_time)
		return true
	var rock := rock_near(p) if d.duty == ShipDef.Duty.DIG else null
	var slot := (swarm as Siege)._slot(self) if d.duty == ShipDef.Duty.DYSON else -1
	if slot >= 0:
		p = Siege.panel_at(self, slot)
	var u := _add(d, t, rock.pos if rock != null else p, Siege.panel_rot(self, slot) if slot >= 0 else _forward(t).angle())
	if slot >= 0:
		u.seat = slot
	if rock != null:
		rock.drill = u
	u.building = d.build_time if not ts.cheats.has("bau") else 0.1
	u.hull = u.hull_max * 0.2
	u.shield = 0.0
	u.seen = false
	return true


func _lay_mines(t: int, p: Vector2, time_to_arm: float) -> void:
	var f := MineField.new()
	f.pos = p
	f.team = t
	f.side = teams[t].side
	f.arm = time_to_arm
	var turn := rng.randf() * TAU
	for k in MineField.COUNT:   # gleichmäßig in Sonnenblumenform
		f.mines.append(p + Vector2.from_angle(turn + k * 2.39996) * MineField.R * sqrt((k + 0.4) / MineField.COUNT))
	fields.append(f)


## Neue Schiffe sammeln sich ab jetzt hier.
func set_rally(t: int, p: Vector2) -> void:
	teams[t].rally = system.off_sun(p.clamp(bounds.position + Vector2(200, 200), bounds.end - Vector2(200, 200)))


func can_upgrade(t: int, i: int) -> bool:
	var ts := teams[t]
	var c := ts.upgrade_cost(i)
	return winner < 0 and ts.alive and based(t) and c > 0 and ts.up_left[i] <= 0.0 and ts.ore >= c and ts.upgrade_lock(i) == ""


func upgrade(t: int, i: int) -> bool:
	if not can_upgrade(t, i):
		return false
	var ts := teams[t]
	ts.ore -= ts.upgrade_cost(i)
	ts.up_left[i] = ts.plan(i).times[ts.levels[i] - 1]
	return true


## face: gewünschte Blickrichtung am Ziel, sonst zählt die Flugrichtung.
func order_move(list: Array[Unit], p: Vector2, type: Formation.Type, engage := true, face := NAN) -> void:
	if list.is_empty():
		return
	_quit(list)
	var slow := INF
	for u in list:
		slow = minf(slow, u.def.speed)
	var dir := Vector2.from_angle(move_facing(list, p) if is_nan(face) else face)
	_line_up(list, p.clamp(bounds.position, bounds.end), dir, type)
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	for u in list:
		from += u.pos / list.size()
		to += u.goal / list.size()
	var going := true   # Schon unterwegs und nur ein neues Ziel: kein zweites Mal anlaufen
	for u in list:
		going = going and (u.def.row == 0 or u.march > 0.0 and u.bear.dot(to - from) > 0.7 * from.distance_to(to))
	for u in list:
		u.march = from.distance_to(to) if list.size() > 1 and from.distance_squared_to(to) > 500.0 * 500.0 else 0.0
		u.bear = (to - from).normalized()
		u.gait = u.gait if going else 0.5
		u.order = Unit.Order.MOVE
		u.engage = engage
		u.forced = null
		u.pace = slow * 1.12
		u.passing = false
		if not engage:
			u.target = null


## Verteilt die Plätze. Liegen dort schon eigene Schiffe, eine Sonne oder der Kartenrand, rückt die ganze Aufstellung daneben.
func _line_up(list: Array[Unit], p: Vector2, dir: Vector2, type: Formation.Type) -> void:
	var plan := Formation.plan(list, p, dir, type)
	var lo := p
	var hi := p
	for g: Array in plan:
		lo = lo.min(g[1])
		hi = hi.max(g[1])
	var frame := bounds.grow(-40.0)
	var off := Vector2.ZERO
	for i in 2:
		if hi[i] - lo[i] < frame.size[i]:
			off[i] = maxf(0.0, frame.position[i] - lo[i]) - maxf(0.0, hi[i] - frame.end[i])
	# Wo liegt schon wer? Kiele als Punktreihen in einem groben Raster.
	var mine := {}
	for u in list:
		mine[u] = true
	var taken := {}
	for u: Unit in team_units[list[0].team]:
		if u.def.row == 0 or mine.has(u) or u.def.role == ShipDef.Role.DRONE or u.def.role == ShipDef.Role.FREIGHT:
			continue
		for q in _keel(u, u.goal, u.goal_rot):
			var k := Vector2i(q / 160.0)
			if not taken.has(k):
				taken[k] = []
			taken[k].append([q, u.def.beam])
	var turn := dir.angle()
	var best := _crammed(plan, off, turn, taken, INF)
	var pick := off
	if best > plan.size() / 8:
		var home := (list[0].pos - p).angle()   # am liebsten auf der Seite, von der sie kommen
		for i in 48:
			var ring := i / 8 + 1
			var to := off + Vector2.from_angle(home + PI * 0.25 * ((i % 8 + 1) / 2) * (1 if i % 2 == 0 else -1)) * ring * 170.0
			if not frame.encloses(Rect2(lo + to, hi - lo)):
				continue
			var n := _crammed(plan, to, turn, taken, best)
			if n < best:
				best = n
				pick = to
				if n == 0:
					break
	for g: Array in plan:
		g[0].goal = system.off_sun((g[1] + pick).clamp(bounds.position, bounds.end), g[0].reach_own)
		g[0].goal_rot = turn


static func _keel(u: Unit, p: Vector2, rot: float) -> PackedVector2Array:
	var h := Vector2.from_angle(rot) * u.spine
	return PackedVector2Array([p, p + h, p - h]) if u.spine > 30.0 else PackedVector2Array([p])


## So viele Schiffe hätten dort keinen Platz. Zählt nur bis most.
func _crammed(plan: Array, off: Vector2, rot: float, taken: Dictionary, most: float) -> float:
	var out := 0.0
	for g: Array in plan:
		var u: Unit = g[0]
		if u.def.row == 0:
			continue
		var bad: bool = system.off_sun(g[1] + off, u.reach_own) != g[1] + off
		if not bad and not taken.is_empty():
			for q in _keel(u, g[1] + off, rot):
				var c := Vector2i(q / 160.0)
				for k: Vector2i in [c, c + Vector2i.RIGHT, c + Vector2i.LEFT, c + Vector2i.UP, c + Vector2i.DOWN]:
					if taken.has(k):
						for o: Array in taken[k]:
							var far: float = u.def.beam + o[1]
							bad = bad or q.distance_squared_to(o[0]) < far * far
				if bad:
					break
		if bad:
			out += 1.0
			if out >= most:
				break
	return out


## Blickrichtung nach einem Flug dorthin.
func move_facing(list: Array[Unit], p: Vector2) -> float:
	var c := Vector2.ZERO
	for u in list:
		c += u.pos
	var dir := p - c / list.size()
	# kurze Wege: Front zum Gegner beibehalten
	return dir.angle() if dir.length() >= 260.0 else _forward(list[0].team).angle()


## Dauerauftrag an diesem Ort. Der Plan kommt von Mission.plan().
func order_mission(kind: Mission.Kind, plan: Dictionary, ward: Array[Unit] = []) -> Mission:
	if plan.why != "" or winner >= 0:
		return null
	var list: Array[Unit] = []
	for g: Array in plan.spots:
		list.append(g[0])
	_quit(list)
	# Wer selbst begleitet wird, schickt seine Begleiter nicht im Kreis.
	for u in ward:
		if u.mission != null and u.mission.kind == Mission.Kind.GUARD and u.mission.ward.any(func(o: Unit) -> bool: return list.has(o)):
			_quit([u] as Array[Unit])
	var m := Mission.new()
	m.start(self, kind, plan, ward)
	missions.append(m)
	return m


## Ein neuer Befehl beendet den Dauerauftrag dieser Schiffe.
func _quit(list: Array[Unit]) -> void:
	for u in list:
		if u.mission != null:
			u.mission.crew.erase(u)
			u.mission = null


func _step_missions() -> void:
	for i in range(missions.size() - 1, -1, -1):
		var m := missions[i]
		if not m.step(self):
			missions.remove_at(i)
			m.finish(self)


## part: nur auf diese Trefferzone zielen, siehe Unit.Part.
func order_attack(list: Array[Unit], target: Unit, part := -1) -> void:
	_quit(list)
	for u in list:
		u.order = Unit.Order.ATTACK
		u.forced = target
		u.pick = part
		u.target = target
		u.engage = true
		u.pace = INF


func order_hold(list: Array[Unit]) -> void:
	_quit(list)
	for u in list:
		u.order = Unit.Order.HOLD
		u.goal = u.pos + u.vel * 0.4
		u.goal_rot = u.rot
		u.forced = null
		u.pace = INF


func order_retreat(list: Array[Unit], type: Formation.Type) -> void:
	if list.is_empty():
		return
	_quit(list)
	var t := list[0].team
	Formation.assign(list, teams[t].station.pos + _forward(t) * 420.0, _forward(t), type, bounds)
	for u in list:
		u.order = Unit.Order.RETREAT
		u.forced = null
		u.target = null
		u.pace = INF


## Neue Schiffe kommen in einen Verband und machen mit, was er gerade tut.
func join(fresh: Array[Unit], squad: int, type: Formation.Type) -> void:
	var old: Array[Unit] = []
	for u in warships(fresh[0].team):
		if u.group == squad and not fresh.has(u):
			old.append(u)
	for u in fresh:
		u.group = squad
	for u in old:
		if u.mission != null and u.mission.join(self, fresh):
			return
	for u in old:
		if u.order == Unit.Order.ATTACK and u.forced != null and u.forced.alive:
			order_attack(fresh, u.forced, u.pick)
			return
	# Mitfliegen oder dazustellen: Die Aufstellung wird mit den Neuen neu verteilt, ihre Mitte bleibt.
	var lead: Unit = null
	for o: Unit.Order in [Unit.Order.RETREAT, Unit.Order.MOVE, Unit.Order.HOLD, Unit.Order.IDLE]:
		for u in old:
			if lead == null and u.order == o:
				lead = u
	if lead == null:
		return
	var with: Array[Unit] = []
	for u in old:
		if u.order == lead.order:
			with.append(u)
	var dir := Vector2.from_angle(lead.goal_rot)
	var mid := Vector2.ZERO
	for u in with:
		mid += u.goal / with.size()
	var off := Vector2.ZERO
	for g: Array in Formation.plan(with, mid, dir, type):
		off += (g[1] - g[0].goal) / with.size()
	var all := with + fresh
	match lead.order:
		Unit.Order.RETREAT:
			order_retreat(all, type)
		Unit.Order.HOLD:
			Formation.assign(all, mid - off, dir, type, bounds)
			for u in all:
				u.goal = system.off_sun(u.goal, u.reach_own)
				u.order = Unit.Order.HOLD
		_:
			order_move(all, mid - off, type, lead.engage, lead.goal_rot)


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
	for t in teams.size():
		if teams[t].alive and not _wild(t):
			_economy(t)
	for ts in teams:
		if ts.foreman != null and ts.alive and not echo:
			ts.foreman.step(self)
	if swarm != null and winner < 0:
		swarm.step(self)
	if camp != null and winner < 0:
		camp.step(self)
	if tick % 6 == 0:
		_points(STEP * 6.0)
	if tick % 30 == 0:
		for r in rocks:
			if r.hulk == null:
				r.ore = minf(r.ore_max, r.ore + r.ore_max * 0.0035)
		_step_hulks()
	if kern == null and not _kern_asked:
		_start_kern()
	if kern != null:
		kern.sight(tick % 7)
		fog.step(self)
		kern.separate()
		_step_missions()
		kern.units()
		kern.shots()
	else:
		_update_sight(tick % 7)
		fog.step(self)
		_separate()
		_step_missions()
		for u in units:
			if u.alive:
				_step_unit(u)
		_step_shots()
	_step_strikes()
	for i in range(probes.size() - 1, -1, -1):
		probes[i][0] += STEP
		if probes[i][0] > probes[i][4]:
			probes.remove_at(i)
	if tick % 5 == 3:
		_step_mines()
	if kern != null:
		if kern.sweep():
			for u in fallen:
				u.rock = null
	else:
		_sweep()


# ------------------------------------------------------------------ Rechenkern

## Hat diese Engine den schnellen Rechenkern? Er macht Sicht, Ausweichen, Steuerung und Kampf der Schiffe
## nach denselben Regeln wie die Funktionen hier, nur für Tausende. Seltenes ruft er über _kern_... zurück.
static func has_kern() -> bool:
	return ClassDB.class_exists(&"Kern") and OS.get_environment("EISENORBIT_KERN") != "0" and ClassDB.class_call_static(&"Kern", &"version") == KERN


func _start_kern() -> void:
	_kern_asked = true
	if has_kern():
		kern = ClassDB.instantiate(&"Kern")
		if not kern.start(self):
			kern = null


func _kern_modules(u: Unit) -> void:
	Modules.step(self, u)


func _kern_act(u: Unit, i: int) -> void:
	u.mod_on[i] -= STEP
	Modules._act(self, u, u.def.modules[i], u.mod_on[i])


func _kern_try(u: Unit, i: int) -> void:
	if Modules.wants(self, u, i):
		Modules.fire(self, u, i)


func _kern_hangar(u: Unit) -> void:
	Modules._hangar(self, u)


func _kern_adopt(u: Unit) -> void:
	Modules.adopt(self, u)


func _kern_land(u: Unit) -> void:
	Modules.land(self, u)


func _kern_freight(u: Unit) -> bool:
	return (swarm as Siege).trade.steer(self, u)


func _kern_bar(u: Unit, from: Vector2) -> void:
	swarm.bar(self, u, from)


func _economy(t: int) -> void:
	var ts := teams[t]
	var f := ts.income_factor * ts.mod_income
	# Wer zurückliegt, dem hilft die Heimat: bis zu doppelt so viel Erz.
	var ahead := 0
	for o in teams:
		if o.side != ts.side:
			ahead = maxi(ahead, o.sectors)
	var behind := clampf((ahead - ts.sectors) / (0.6 * share()), 0.0, 1.0)
	var gain := BASE_INCOME * (1.0 + behind if based(t) else 0.4) * f * STEP
	if ts.cheats.has("erz"):
		ts.ore = maxf(ts.ore, 99999.0)
	ts.alarm_t = maxf(0.0, ts.alarm_t - STEP)
	var cells_on := 0            # verbundene Energiewelten
	for cp in points:
		if cp.owner == t and cp.linked:
			var got := (ControlPoint.ORE_REFINERY if cp.kind == ControlPoint.Kind.REFINERY else ControlPoint.ORE) * f * STEP
			gain += got
			ts.mined += got
			if cp.kind == ControlPoint.Kind.REACTOR:
				cells_on += 1
	var dug := ts.digs * ControlPoint.ORE_DIG * f * STEP
	ts.mined += dug
	gain += dug
	if ts.flat:   # Die Dyson-Sphäre bringt auch Erz.
		gain += (swarm as Siege).panels * Siege.PANEL_ORE * f * STEP
	ts.ore += gain
	ts.earned += gain
	ts.charge = 1.0 + 0.25 * (ts.levels[Catalog.Up.REACTOR] - 1) + 0.15 * cells_on + (swarm.power() if ts.flat else 0.0)
	if tick % 30 == 0:   # geglättet, weil die Drohnen in Schüben liefern
		ts.income = lerpf(ts.income, ts.earned, 0.08) if tick > 30 else ts.earned
		ts.earned = 0.0
	for i in ts.up_left.size():
		if ts.up_left[i] > 0.0:
			ts.up_left[i] -= STEP if not ts.cheats.has("bau") else 999.0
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
	if ts.auto and (tick + t * 5) % 24 == 0:   # nacheinander, nicht alle auf einmal
		for i in ts.pool.size():
			if ts.pool[i] > 0:
				arrive(t, i)
				break
	if ts.queue.is_empty():
		return
	var yard := ts.levels[Catalog.Up.YARD]
	var slots := ts.slots()
	var speed := (1.0 + 0.18 * (yard - 1)) * (0.4 if ts.station.lost >> Unit.Part.HANGAR & 1 else 1.0)
	var i := 0
	while i < mini(slots, ts.queue.size()):
		var j := ts.queue[i]
		j.t += STEP * speed if not ts.cheats.has("bau") else j.total
		if j.t >= j.total:
			ts.queue.remove_at(i)
			_finish_ship(t, j.ship)
		else:
			i += 1


func _finish_upgrade(t: int, i: int) -> void:
	var ts := teams[t]
	var before := _station_factor(t)
	var sh := ts.shield_factor()
	var hu := ts.hull_factor()
	ts.up_left[i] = 0.0
	ts.levels[i] += 1
	var st := ts.station
	var k := _station_factor(t) / before
	st.hull *= k
	st.hull_max *= k
	if i == Catalog.Up.SHIELDS:
		for u: Unit in team_units[t]:
			u.shield_max *= ts.shield_factor() / sh
	if i == Catalog.Up.ARMOR:
		for u: Unit in team_units[t]:
			if u.def.role == ShipDef.Role.WARSHIP:
				u.hull_max *= ts.hull_factor() / hu
				u.hull *= ts.hull_factor() / hu
	ev(Ev.UPGRADE, st.pos, i, t, ts.levels[i])


func _finish_ship(t: int, ship: int) -> void:
	teams[t].built += 1
	teams[t].pool[ship] += 1
	_count_supply(t)
	ev(Ev.BUILT, teams[t].station.pos, ship, t)


## Ruft ein wartendes Schiff an den Sammelpunkt. Liegt der nicht im sicheren eigenen Gebiet,
## kommt es am nächsten eigenen Planeten an und fliegt den Rest.
func arrive(t: int, ship: int) -> bool:
	var ts := teams[t]
	if ts.pool[ship] <= 0 or winner >= 0:
		return false
	ts.pool[ship] -= 1
	var gate := arrival(t)
	var direct := gate.distance_squared_to(ts.rally) < 1.0
	var i := 0
	for u in _spawn_ship(ship, t, gate):
		var spot := _rally_spot(u)
		var rot := (gate - ts.station.pos).angle() if gate.distance_to(ts.station.pos) > 900.0 else _forward(t).angle()
		_warp_to(u, spot if direct else system.off_sun(gate + (spot - ts.rally).limit_length(320.0), u.reach_own), rot, 0.12 * i)
		u.goal = spot
		u.goal_rot = rot
		u.order = Unit.Order.MOVE
		u.engage = true
		i += 1
	_count_supply(t)
	return true


## Warum hier kein Schiff einspringen kann. Leer heißt: Platz ist frei.
func warp_problem(t: int, p: Vector2, r := 60.0) -> String:
	if winner >= 0:
		return "Das Gefecht ist vorbei"
	if not bounds.has_point(p):
		return "Das liegt außerhalb des Systems"
	if teams[t].side == eye and not fog.explored(p):
		return "Dort war noch niemand. Schicke erst ein Schiff hin"
	for s: Array in system.suns:
		if p.distance_to(s[0]) < s[1] + 150.0 + r:
			return "Zu nah an der Sonne"
	for cp in points:
		if p.distance_to(cp.pos) < cp.r + r * 0.7 + 15.0:
			return "Da ist ein Planet im Weg"
	for ts in teams:
		if ts.alive and p.distance_to(ts.station.pos) < 230.0 + r * 0.7:
			return "Zu nah an der Werft"
	if zone_at(p) == Zone.Kind.BELT:
		return "Im Asteroidengürtel kann niemand einspringen"
	var c := cell_at(p)
	if hostile(t, cell_owner(c)) and system.inside(c, p):
		return "%s gehört dem Gegner und stört den Sprung" % cell_name(c)
	if not lit(t, p):
		return "Dort hast du keine Sicht. Schicke erst ein Schiff hin"
	for u: Unit in against(t):
		if u.seen_by(teams[t].side) and u.def.role != ShipDef.Role.DRONE and u.pos.distance_squared_to(p) < 600.0 * 600.0:
			return "Der Gegner ist zu nah"
	return ""


## Sieht diese Seite den Ort?
func lit(t: int, p: Vector2) -> bool:
	if teams[t].cheats.has("sicht"):
		return true
	var side := teams[t].side
	for b: Array in probes:
		if b[2] == side and b[0] >= 0.0 and p.distance_squared_to(b[1]) < b[3] * b[3]:
			return true
	for o in teams.size():
		if teams[o].side == side:
			for u: Unit in team_units[o]:
				if u.warp <= 0.0 and u.pos.distance_squared_to(p) < u.sight2:
					return true
	for cp in points:
		if cp.owner >= 0 and teams[cp.owner].side == side and cp.pos.distance_squared_to(p) < PLANET_SIGHT * PLANET_SIGHT:
			return true
	return false


## Aufstellung wartender Schiffe um einen Ort: je Schiff [Bauplan, Ort].
func warp_plan(t: int, list: PackedInt32Array, p: Vector2, rot: float, type := Formation.Type.RANKS) -> Array:
	var defs: Array[ShipDef] = []
	var kinds := PackedInt32Array()
	for i in list:
		for k in teams[t].ships[i].count:
			defs.append(teams[t].ships[i])
			kinds.append(i)
	var spots := Formation.layout(defs, p, Vector2.from_angle(rot), type)
	var out := []
	for i in spots.size():
		var q := system.off_sun(spots[i].clamp(bounds.position, bounds.end), defs[i].length * 0.48)
		for cp in points:
			var d := q - cp.pos
			var need := cp.r + defs[i].radius + 20.0
			if d.length() < need:
				q = cp.pos + (d.normalized() if d != Vector2.ZERO else Vector2.UP) * need
		out.append([kinds[i], q])
	return out


## Die nächste gegnerische Mannschaft, gemessen an ihrer Werft.
func rival(t: int, p: Vector2) -> TeamState:
	var best: TeamState = null
	var bd := INF
	for ts in teams:
		if ts.side != teams[t].side and ts.alive:
			var d := ts.station.pos.distance_squared_to(p)
			if d < bd:
				bd = d
				best = ts
	return best if best != null else teams[t]


## Blickrichtung für Neuankömmlinge: zum nächsten sichtbaren Gegner, sonst zu seiner Werft.
func warp_facing(t: int, p: Vector2) -> float:
	var at := rival(t, p).station.pos
	var bd := 1400.0 * 1400.0
	for u: Unit in against(t):
		if u.seen_by(teams[t].side) and u.def.role != ShipDef.Role.DRONE:
			var d := u.pos.distance_squared_to(p)
			if d < bd:
				bd = d
				at = u.pos
	return (at - p).angle()


## Holt wartende Schiffe genau hier aus dem Hyperraum. Mit squad kommen sie gleich in diesen Verband.
func deploy(t: int, list: PackedInt32Array, p: Vector2, type := Formation.Type.RANKS, face := NAN, squad := 0) -> bool:
	var ts := teams[t]
	var big := 0.0
	for i in list:
		big = maxf(big, ts.ships[i].radius)
	if list.is_empty() or warp_problem(t, p, big) != "":
		return false
	for i in list:
		if ts.pool[i] < list.count(i):
			return false
	var rot := warp_facing(t, p) if is_nan(face) else face
	var plan := warp_plan(t, list, p, rot, type)
	# Kleine zuerst, die größten Schiffe zuletzt.
	plan.sort_custom(func(a: Array, b: Array) -> bool: return ts.ships[a[0]].length < ts.ships[b[0]].length)
	var fresh: Array[Unit] = []
	for i in plan.size():
		var u := _add(ts.ships[plan[i][0]], t, plan[i][1], rot)
		_warp_to(u, plan[i][1], rot, minf(2.6, 0.13 * i))
		u.goal = plan[i][1]
		u.goal_rot = rot
		fresh.append(u)
	if squad > 0:
		join(fresh, squad, type)
	for i in list:
		ts.pool[i] -= 1
	_count_supply(t)
	return true


## Wo Verstärkung aus dem Hyperraum kommt.
func arrival(t: int) -> Vector2:
	var ts := teams[t]
	var c := cell_at(ts.rally)
	if (ts.flat or (holds(t, c) and system.inside(c, ts.rally))) and not _foe_near(t, ts.rally, 760.0):
		return ts.rally
	var out := ts.station.pos + _forward(t) * 620.0
	var bd := out.distance_to(ts.rally)
	for cp in points:
		if cp.owner == t and cp.linked:
			var p := cp.pos + (ts.station.pos - cp.pos).normalized() * (cp.r + 120.0)
			var d := p.distance_to(ts.rally)
			if d < bd and not _foe_near(t, cp.pos, 850.0):
				bd = d
				out = p
	return out


func _foe_near(t: int, p: Vector2, r: float) -> bool:
	for u: Unit in against(t):
		if u.def.role != ShipDef.Role.DRONE and u.pos.distance_squared_to(p) < r * r:
			return true
	return false


func _place(u: Unit, p: Vector2, r: float) -> void:
	u.pos = p
	u.prev_pos = p
	u.rot = r
	u.prev_rot = r
	u.vel = Vector2.ZERO
	u.push = Vector2.ZERO


## Schickt ein Schiff durch den Hyperraum an einen Ort. Es ist dort nach WARP Sekunden da.
func _warp_to(u: Unit, p: Vector2, r: float, delay := 0.0) -> void:
	_place(u, p - Vector2.from_angle(r) * GLIDE, r)
	u.warp = WARP + delay
	u.target = null
	u.target2 = null
	u.forced = null
	u.seen = 0
	u.seers.fill(null)
	u.warp_seen = u.side == eye or lit(me, p)


## Erster freier Platz in den Reihen vor der Werft.
func _rally_spot(u: Unit) -> Vector2:
	var ts := teams[u.team]
	var f := _forward(u.team)
	var need := u.def.radius
	for col in 14:
		for k in 15:
			var lane := (k + 1) / 2 * (1 if k % 2 == 0 else -1)
			var p := ts.rally + Vector2(0, lane * 76.0) + f * (3 - u.def.row - col * 1.1) * 115.0
			if not bounds.has_point(p) or system.off_sun(p, u.reach_own) != p:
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
		cp.presence.fill(0.0)
	# Jeder Ring liegt ganz im Gebiet seines Planeten, darum genügt ein Blick je Schiff.
	if kern != null:
		var mids := PackedVector2Array()
		var rings := PackedFloat32Array()
		for cp: ControlPoint in cells:
			mids.append(cp.pos if cp != null else Vector2.ZERO)
			rings.append(cp.ring if cp != null else 0.0)
		var sums: PackedFloat32Array = kern.presence(mids, rings)
		for cp in points:
			for t in teams.size():
				cp.presence[t] = sums[cp.cell * teams.size() + t]
	for u in units if kern == null else []:
		if u.alive and u.warp <= 0.0 and u.def.role == ShipDef.Role.WARSHIP:
			var cp: ControlPoint = cells[cell_at(u.pos)]
			if cp != null and u.pos.distance_squared_to(cp.pos) < cp.ring * cp.ring:
				cp.presence[u.team] += u.def.supply / float(u.def.count)
	_raise_domes()
	for cp in points:
		if cp.dead:
			continue
		cp.dome = domes[cp.cell] != null
		var here := -1           # Seite, die gerade hier ist
		var best := -1           # und ihre stärkste Mannschaft
		var force := 0.0
		cp.contested = false
		for t in teams.size():
			var w := cp.presence[t]
			if w <= 0.0 or ((cp.dome or cp.hives > 0) and hostile(cp.owner, t)):   # Schild oben: Der Angreifer kommt nicht heran.
				continue
			if here >= 0 and teams[t].side != here:
				cp.contested = true
			here = teams[t].side
			force += w
			if best < 0 or w > cp.presence[best]:
				best = t
		if not cp.contested:
			if here >= 0:
				var s := minf(0.085, 0.024 + 0.003 * force) * dt
				if cp.by < 0 or cp.progress <= 0.0:
					cp.by = best
				if teams[cp.by].side == here:
					cp.progress = minf(cp.progress + s, 1.0)
				else:
					cp.progress -= s * 2.0   # fremde Planeten fallen schneller, als man eigene gewinnt
					if cp.progress < 0.0:
						cp.progress = -cp.progress
						if cp.owner >= 0:
							_lose(cp)
							changed = true
						cp.by = best
			elif cp.owner >= 0:
				cp.progress = move_toward(cp.progress, 1.0, 0.03 * dt)
			else:
				cp.progress = move_toward(cp.progress, 0.0, 0.03 * dt)
		if cp.owner >= 0 and cp.progress <= 0.0:
			_lose(cp)
			changed = true
		elif cp.owner < 0 and cp.by >= 0 and cp.progress >= 0.999:
			cp.owner = cp.by
			cp.linked = false
			cp.fresh = true
			changed = true
			ev(Ev.POINT, cp.pos, cp.kind, cp.owner, -1)
		if cp.owner >= 0:
			_point_guard(cp, dt)
	if changed:
		_link()
	# Rang: genug Planeten halten, bis die Forschung fertig ist. Mehr Planeten, schneller fertig.
	for t in teams.size():
		var ts := teams[t]
		if ts.rank < 5 and ts.alive and not _wild(t):
			var extra := ts.sectors - map.need(ts.rank + 1)
			if extra >= 0:
				ts.rank_t += dt * (1.0 + 0.12 * extra)
				if ts.rank_t >= RANK_TIME[ts.rank]:
					ts.rank_t = 0.0
					ts.rank += 1
					ev(Ev.RANK, ts.station.pos, t, ts.rank)
	if domination and winner < 0:
		_drain(dt)


func _lose(cp: ControlPoint) -> void:
	var old := cp.owner
	cp.owner = -1
	cp.linked = false
	cp.fresh = true
	ev(Ev.POINT, cp.pos, cp.kind, -1, old)


## Vorherrschaft: Wer weniger Planeten hält als die stärkste Seite, dem laufen die Punkte weg.
func _drain(dt: float) -> void:
	var held := PackedInt32Array()
	held.resize(sides)
	for ts in teams:
		if ts.alive:
			held[ts.side] += ts.sectors
	var most := 0
	for h in held:
		most = maxi(most, h)
	for s in sides:
		if tickets[s] <= 0.0:
			continue
		tickets[s] = maxf(0.0, tickets[s] - (most - held[s]) / float(cells.size()) * 3.0 * (1.0 + 0.35 * (sides - 2)) * dt)
		if tickets[s] <= 0.0:
			for ts in teams:
				if ts.side == s and ts.alive:
					_fall(ts)


## Diese Mannschaft ist geschlagen: Ihre Planeten werden frei, der Rest der Flotte vergeht.
func _fall(ts: TeamState) -> void:
	if echo and not sure:
		return
	if link != null and not echo:
		link.fell(teams.find(ts))
	ts.alive = false
	var t := teams.find(ts)
	fell = t
	ts.queue.clear()
	ts.pool.fill(0)
	var left := {}
	for o in teams:
		if o.alive:
			left[o.side] = true
	if left.size() <= 1:
		winner = left.keys()[0] if left.size() == 1 else 1 - ts.side
		return
	ev(Ev.OUT, ts.station.pos, t)
	for u: Unit in team_units[t]:
		if u.alive:
			u.alive = false
			fallen.append(u)
			_leave_rock(u)
			_leave_drill(u)
			ev(Ev.BOOM, u.pos, u.def.length, t, u.def.tier)
	for i in range(fields.size() - 1, -1, -1):
		if fields[i].team == t:
			fields.remove_at(i)
	for cp in points:
		if cp.owner == t:
			_lose(cp)
		if cp.by == t:
			cp.by = -1
			cp.progress = 0.0
	ts.sectors = 0
	ts.held = 0
	_link()


## Welche Planeten gerade unter einem Schild liegen.
func _raise_domes() -> void:
	domes.fill(null)
	for t in teams.size():
		for u: Unit in team_units[t]:
			if u.def.duty == ShipDef.Duty.SHIELD and u.building <= 0.0 and u.alive and not u.down:
				var c := cell_at(u.pos)
				if c == home[t] or (cells[c] != null and cells[c].owner == t):
					domes[c] = u


func dome_radius(c: int) -> float:
	return cells[c].ring + 70.0 if cells[c] != null else Siege.PLANET + 260.0


func dome_center(c: int) -> Vector2:
	return cells[c].pos if cells[c] != null else Siege.world(self)


## Minen zünden unter größeren Schiffen. Korvetten räumen sie ungefährlich.
func _step_mines() -> void:
	for i in range(fields.size() - 1, -1, -1):
		var f := fields[i]
		if f.arm > 0.0:
			f.arm -= STEP * 5.0
			continue
		var prey := against(f.team)
		for u: Unit in prey:
			if u.def.role != ShipDef.Role.WARSHIP or u.warp > 0.0 or not u.alive:
				continue
			var d := u.pos.distance_to(f.pos)
			if d > MineField.R + 260.0:
				continue
			f.seen |= 1 << u.side
			var small := u.def.tier == ShipDef.Tier.SMALL
			if small and u.def.row == 0:
				continue
			var trip := 210.0 if small else u.radius + 34.0
			if small and rng.randf() > 0.22:
				continue
			for k in f.mines.size():
				var p := f.mines[k]
				if p.distance_squared_to(u.pos) < trip * trip:
					f.mines.remove_at(k)
					ev(Ev.MINE, p, f.team, 1.0 if small else 0.0)
					if not small:
						for o: Unit in prey:
							var far := maxf(0.0, o.pos.distance_to(p) - o.radius)
							if o.alive and o.warp <= 0.0 and o.def.role != ShipDef.Role.STATION and far < 110.0:
								_damage(o, MINE_DAMAGE * (1.0 - 0.6 * far / 110.0), f.team, p)
					break
		if f.mines.is_empty():
			fields.remove_at(i)


const _GUN_LIGHT: WeaponDef = preload("res://data/guard_light.tres")
const _GUN_HEAVY: WeaponDef = preload("res://data/guard_heavy.tres")

func _point_guard(cp: ControlPoint, dt: float) -> void:
	if _wild(cp.owner):
		return
	var gun := _GUN_HEAVY if cp.kind == ControlPoint.Kind.TURRET else _GUN_LIGHT
	if cp.kind == ControlPoint.Kind.DOCK:
		for u: Unit in team_units[cp.owner]:
			if u.pos.distance_squared_to(cp.pos) < 430.0 * 430.0:
				u.hull = minf(u.hull_max, u.hull + u.hull_max * 0.02 * dt)
	cp.cd -= dt
	if cp.cd > 0.0:
		return
	var best: Unit = null
	var bd := gun.reach * gun.reach
	var side := teams[cp.owner].side
	for u: Unit in foes[side]:
		var d := u.pos.distance_squared_to(cp.pos)
		if d < bd and u.alive and u.seen_by(side):
			bd = d
			best = u
	if best == null:
		cp.cd = 0.4   # niemand da, später wieder nachsehen
		return
	_shoot(cp.satellite(cp.burst, time), best, gun, cp.owner, 1.0)
	cp.burst += 1
	cp.cd = gun.burst_gap
	if cp.burst >= gun.burst:
		cp.burst = 0
		cp.cd = gun.cooldown


## Jeder Schritt prüft nur einen Teil der Schiffe (phase 0..6), -1 prüft alle.
func _update_sight(phase := -1) -> void:
	for u in units:
		if (phase >= 0 and u.id % 7 != phase) or u.def.role == ShipDef.Role.STATION or u.warp > 0.0:
			continue
		var p := u.pos
		var ship := u.def.role == ShipDef.Role.WARSHIP
		if ship:
			u.zone = zone_at(p)
		u.hidden = ship and u.reveal <= 0.0 and (u.def.stealth or u.zone == Zone.Kind.NEBULA)
		var mask := 1 if teams[0].cheats.has("sicht") else 0
		for side in sides:
			if side != u.side and _spotted(u, side):
				mask |= 1 << side
		u.seen = mask


## Sieht diese Seite das Schiff?
func _spotted(u: Unit, side: int) -> bool:
	var p := u.pos
	for b: Array in probes:   # Sonden sehen auch Getarnte
		if b[2] == side and b[0] >= 0.0 and p.distance_squared_to(b[1]) < b[3] * b[3]:
			return true
	# Wer zuletzt hingesehen hat, sieht es meist immer noch.
	var s := u.seers[side]
	if s != null:
		if s.alive and s.pos.distance_squared_to(p) < (HIDE_SIGHT * HIDE_SIGHT if u.hidden else s.sight2):
			return true
		u.seers[side] = null
	for t in teams.size():
		if teams[t].side != side:
			continue
		for m: Unit in team_units[t]:
			if m.pos.distance_squared_to(p) < (HIDE_SIGHT * HIDE_SIGHT if u.hidden else m.sight2):
				u.seers[side] = m
				return true
	if not u.hidden:
		for cp in points:
			if cp.owner >= 0 and teams[cp.owner].side == side and cp.pos.distance_squared_to(p) < PLANET_SIGHT * PLANET_SIGHT:
				return true
	return false


## Nebel oder Asteroidenfeld an dieser Stelle, sonst -1.
func zone_at(p: Vector2) -> int:
	for z in zones:
		if z.pos.distance_squared_to(p) < z.r2:
			return z.kind
	return -1


# ------------------------------------------------------------------ Bewegung

## Großes fliegt auf Höhen: Bevor es eng wird, steigt oder sinkt der Kleinere rechtzeitig und gleitet vorbei. Ist jede
## Höhe besetzt, wartet er. Geschoben wird nicht. Jäger fliegen über alles hinweg und halten nur untereinander Abstand.
var _moored: Array[Unit] = []   ## alle, die still auf ihrem Platz liegen
var _settled := 0               ## so viele suchten in diesem Schritt schon einen anderen Platz
var _ahead := {}                ## Raster mit den Orten in FAR Sekunden

func _separate() -> void:
	if tick % 3 != 0:
		return
	_grid.clear()
	_moored.clear()
	_ahead.clear()
	_settled = 0
	var far := tick % 6 == 0
	for u in units:
		if u.def.role == ShipDef.Role.DRONE or u.warp > 0.0:
			continue
		u.asleep = false
		u.dodge = Vector2.ZERO
		u.room = minf(1.0, u.room + 0.08)
		var tiny := u.def.row == 0
		if not tiny:
			if u.moored:
				_moored.append(u)
				# Wer still und allein liegt, wird mit anderen Liegenden nur jedes vierte Mal geprüft.
				u.asleep = tick % 12 != 0 and u.deck == 0 and u.busy == 0 and absf(angle_difference(u.rot, u.helm)) < 0.02
			if not u.asleep:
				u.busy = 0
				u.over = 0
			u.soft = 0
			u.touch = false
			u.wish = u.vel.lerp(u.wish, WISH)
			u.quarter = int(fposmod(u.helm - 0.6, TAU) / (PI * 0.5)) & 3
			if far:
				var q := u.pos + u.wish * FAR
				var c := int(q.x / CELL) + int(q.y / CELL) * 512
				if _ahead.has(c):
					_ahead[c].append(u)
				else:
					_ahead[c] = [u]
		var cell := 70.0 if tiny else CELL
		var k := int(u.pos.x / cell) + int(u.pos.y / cell) * 512 + (0 if tiny else 1 << 20)
		if _grid.has(k):
			_grid[k].append(u)
		else:
			_grid[k] = [u]
	_pairs(_grid, false)
	_pairs(_ahead, true)
	for u in units:
		if u.def.row == 0:   # Weich ins Ausweichen hinein und noch weicher wieder heraus, sonst zappeln sie.
			if u.dodge != Vector2.ZERO or u.steer != Vector2.ZERO:
				u.steer = u.steer.lerp(u.dodge, EASE_IN if u.dodge.length_squared() > u.steer.length_squared() else EASE_OUT)
				if u.steer.length_squared() < 0.0004:
					u.steer = Vector2.ZERO
		elif (u.busy | u.soft) != 0 or u.deck != 0 or u.stuck:
			_climb(u)


func _pairs(grid: Dictionary, ahead: bool) -> void:
	for k: int in grid:
		var a: Array = grid[k]
		var n := a.size()
		for i in n:
			var u: Unit = a[i]
			for j in range(i + 1, n):
				var o: Unit = a[j]
				if not (u.asleep and o.asleep):
					if u.def.row == 0:
						_buzz(u, o)
					else:
						_meet(u, o, ahead)
		for off: int in [1, 511, 512, 513]:
			var b: Variant = grid.get(k + off)
			if b != null:
				for u: Unit in a:
					for o: Unit in b:
						if not (u.asleep and o.asleep):
							if u.def.row == 0:
								_buzz(u, o)
							else:
								_meet(u, o, ahead)


## Zwei Große: Kommen sich die Rümpfe jetzt, gleich oder in FAR Sekunden zu nahe, brauchen sie verschiedene Höhen.
func _meet(a: Unit, b: Unit, ahead: bool) -> void:
	var p := b.pos - a.pos
	var v := a.wish - b.wish
	var reach := a.reach_own + b.reach_own + CLEAR
	var t := FAR
	if not ahead:
		var vv := v.length_squared()
		t = clampf(p.dot(v) / vv, 0.0, FAR) if vv > 16.0 else 0.0
	var q := p - v * t   # b von a aus gesehen, wenn sie sich am nächsten sind
	if q.length_squared() >= reach * reach:
		return
	var wide := a.def.beam + b.def.beam + CLEAR
	var hit := not ahead and p.length_squared() < reach * reach and _hulls(a, b, p, 0.0) < wide
	if not hit and _hulls(a, b, q, maxf(t, 0.9)) >= wide and (ahead or t < 0.9 or _hulls(a, b, p - v * t * 0.5, t * 0.5) >= wide):
		return
	# Vorfahrt: was fest steht, dann wer liegt. Kreuzen sich Kurse, weicht immer dieselbe Seite aus, so bleibt jede Flotte
	# für sich geordnet. Sonst hat der Größere Vorfahrt.
	var first := a.id < b.id
	if (a.def.speed <= 0.0) != (b.def.speed <= 0.0):
		first = a.def.speed <= 0.0
	elif a.moored != b.moored:
		first = a.moored
	elif not a.moored and a.quarter != b.quarter and cos(a.helm - b.helm) < 0.6:
		first = a.quarter < b.quarter
	elif a.def.beam != b.def.beam:
		first = a.def.beam > b.def.beam
	var u := b if first else a
	var o := a if first else b
	u.busy |= 1 << (o.deck + DECKS) | 1 << (roundi(o.lift) + DECKS)
	if u.stuck and (hit or t < 1.2) and absf(u.lift - o.lift) < 0.6:   # Letzter Ausweg im größten Gedränge: langsam seitlich vorbei
		var right := Vector2.from_angle(u.rot + PI * 0.5)
		u.push += right * (SIDLE if (u.pos - o.pos).dot(right) > -2.0 else -SIDLE)
	if u.stuck and not o.moored:   # Der Kleine findet keine Höhe, also macht auch der Große Platz.
		o.busy |= 1 << (roundi(u.lift) + DECKS)
	else:
		o.soft |= 1 << (u.deck + DECKS) | 1 << (roundi(u.lift) + DECKS)
	if hit:
		a.over |= 1 << (floori(b.lift) + DECKS) | 1 << (ceili(b.lift) + DECKS)
		b.over |= 1 << (floori(a.lift) + DECKS) | 1 << (ceili(a.lift) + DECKS)
		u.touch = u.touch or o.moored or o.def.speed <= 0.0


## Abstand der Kiele in t Sekunden, b dann bei p. Bis dahin drehen beide zu ihrem Kurs.
func _hulls(a: Unit, b: Unit, p: Vector2, t: float) -> float:
	var ra := a.rot + clampf(angle_difference(a.rot, a.helm), -a.def.turn * t, a.def.turn * t)
	var rb := b.rot + clampf(angle_difference(b.rot, b.helm), -b.def.turn * t, b.def.turn * t)
	return _between(p, Vector2.from_angle(ra) * a.spine, Vector2.from_angle(rb) * b.spine).length()


## Wählt die Höhe: weg von allen mit Vorfahrt, und zurück auf die Ebene, sobald dort eine Weile Platz ist.
func _climb(u: Unit) -> void:
	if u.def.speed <= 0.0:
		return
	var all := u.busy | u.soft
	u.stuck = false
	var at := roundi(u.lift)
	if u.busy >> (u.deck + DECKS) & 1 or not _shaft(u, at, u.deck):
		var best := INF
		var pick := 99
		var side := 1 if u.quarter < 2 else -1   # Gegenverkehr verteilt sich: die einen oben, die anderen unten
		for d in range(-DECKS, DECKS + 1):
			if u.busy >> (d + DECKS) & 1 or not _shaft(u, at, d):
				continue
			var way := absf(d - u.lift) + absf(d) * 0.6 + (0.7 if all >> (d + DECKS) & 1 else 0.0) + (2.0 if d * side < 0 else 0.0)
			for m in range(mini(d, at) + 1, maxi(d, at)):
				way += 1.5 * (all >> (m + DECKS) & 1)
			if way < best:
				best = way
				pick = d
		u.calm = 0.0
		if pick < 99:
			u.deck = pick
		else:   # überall besetzt: warten
			u.deck = at
			u.stuck = true
			u.room = maxf(0.1, u.room - 0.25)
	elif u.deck != 0:
		var free := true
		for m in range(mini(0, u.deck), maxi(0, u.deck) + 1):
			free = free and (m == u.deck or all >> (m + DECKS) & 1 == 0)
		u.calm = u.calm + STEP * 3.0 if free else 0.0
		if u.calm > FAR:
			u.deck = 0
			u.calm = 0.0
	if u.touch and u.moored and u.target == null and u.mission == null and (u.order == Unit.Order.IDLE or u.order == Unit.Order.MOVE):
		u.jam += STEP * 3.0
		if u.jam > 1.0 and _settled < 2:   # liegt über einem anderen: daneben ist auch noch Platz
			_settled += 1
			u.jam = -2.0
			_settle(u)


## Ist der Weg von Höhe a nach b frei, liegt also keiner genau dazwischen?
func _shaft(u: Unit, a: int, b: int) -> bool:
	while a != b:
		a += signi(b - a)
		if u.over >> (a + DECKS) & 1:
			return false
	return true


func _settle(u: Unit) -> void:
	var near: Array[Unit] = []
	for o in units:
		if o != u and o.def.row != 0 and o.def.role != ShipDef.Role.DRONE and o.warp <= 0.0 and o.goal.distance_squared_to(u.goal) < 1400.0 * 1400.0:
			near.append(o)
	_berth(u, near, 20)


## Jäger machen einen Bogen umeinander und halten etwas Abstand.
func _buzz(a: Unit, b: Unit) -> void:
	var p := b.pos - a.pos
	var v := a.vel.lerp(a.wish, WISH) - b.vel.lerp(b.wish, WISH)
	var reach := a.reach_own + b.reach_own + SPACE * 2.0
	var vv := v.length_squared()
	var t := clampf(p.dot(v) / vv, 0.0, LOOK) if vv > 16.0 else 0.0
	var q := p - v * t   # b von a aus gesehen, wenn sie sich am nächsten sind
	if q.length_squared() >= reach * reach:
		return
	var ha := Vector2.from_angle(a.rot) * a.spine
	var hb := Vector2.from_angle(b.rot) * b.spine
	var wide := a.def.beam + b.def.beam
	var wa := a.def.radius * a.def.radius
	var wb := b.def.radius * b.def.radius
	var give := wb / (wa + wb)   # Anteil, mit dem a nachgibt
	if p.length_squared() < reach * reach:
		var n := _between(p, ha, hb)
		var l := n.length()
		if l < wide + SPACE:
			n = n / l if l > 0.5 else (-p.normalized() if p.length_squared() > 1.0 else Vector2.from_angle(a.id * 2.4))
			var f := wide + SPACE - l
			f = minf(f, SPACE) * 1.2 + maxf(0.0, f - SPACE) * 3.0   # nah: sanft, überdeckt: kräftig
			a.push += n * f * give
			b.push -= n * f * (1.0 - give)
	if t < 0.05:
		return
	var m := _between(q, ha, hb)
	var gap := m.length() - wide
	var clear := SPACE * 2.0
	if gap >= clear:
		return
	var k := clampf(1.0 - gap / clear, 0.0, 1.5) * (1.0 - t / LOOK * 0.6)
	_dodge(a, b, p, -q, k * minf(1.0, give * 1.6), t)
	_dodge(b, a, -p, q, k * minf(1.0, (1.0 - give) * 1.6), t)


## u macht einen Bogen um o, das bei to steht. off ist sein Platz neben dem anderen im engsten Moment.
func _dodge(u: Unit, o: Unit, to: Vector2, off: Vector2, k: float, t: float) -> void:
	var fore := Vector2.from_angle(u.rot)
	var ahead := to.dot(fore) > 0.0
	var still := o.vel.length_squared() < 15.0 * 15.0
	if not still and fore.dot(Vector2.from_angle(o.rot)) > 0.7:
		# Gleiche Richtung: Der hintere geht vom Gas, die Formation bleibt gerade.
		if ahead:
			u.room = minf(u.room, clampf(t / 2.0, 0.5, 1.0))
		return
	var right := Vector2(-fore.y, fore.x)
	var side := 1.0 if off.dot(right) > -u.def.beam * 0.5 else -1.0
	u.dodge += right * side * k * (AROUND if still else ASIDE)
	if still and ahead:
		u.room = minf(u.room, clampf(t / 1.5, 0.35, 1.0))


## Liegen nur wenige im Weg, genügt ein kleiner Bogen. Das Ergebnis steht in lane. Sonst geht es geradeaus darüber oder darunter.
func _pilot(u: Unit, dest: Vector2, dist: float) -> void:
	var near: Array[Unit] = []
	var far := minf(PILOT, dist)
	var close := u.march <= 0.0 and dist < u.def.length * 1.5 + 200.0 and u.order == Unit.Order.MOVE and u.mission == null
	for o in _moored:
		if o != u and o != u.target and o.moored and o.pos.distance_squared_to(u.pos) < (far + 260.0) * (far + 260.0):
			near.append(o)
			if near.size() > FEW and not close:
				break
	if near.is_empty():
		u.lane = 0.0
		return
	if close:
		dest = _berth(u, near)
		far = minf(PILOT, u.pos.distance_to(dest))
	if near.size() > FEW:
		u.lane = 0.0
		return
	var way := (dest - u.pos).angle()
	var need := PackedFloat32Array()
	for o in near:   # Wer schon dicht dran steht, darf nur nicht noch näher kommen.
		var gap := u.def.beam + o.def.beam + SPACE * 0.75
		if o.pos.distance_to(u.pos) < gap + 1.0 + o.spine:
			gap = minf(gap, _between(o.pos - u.pos, Vector2.ZERO, Vector2.from_angle(o.rot) * o.spine).length() - 1.0)
		need.append(gap)
	var side := 1.0 if u.lane >= 0.0 else -1.0
	for i in 4:   # Die bisherige Seite hat Vorrang, sonst pendelt es.
		for other: bool in [false, true]:
			if other and i == 0:
				continue
			var bend := (-i if other else i) * BEND * side
			if _run_free(u, near, need, Vector2.from_angle(way + bend), far, far - 1.0) >= far:
				u.lane = bend
				return
	u.lane = 0.0


## So weit kommt u in Richtung dir, bevor ein Liegender im Weg ist. Bis least ist der Weg ohnehin zu kurz.
func _run_free(u: Unit, near: Array[Unit], need: PackedFloat32Array, dir: Vector2, far: float, least: float) -> float:
	var free := far
	for i in near.size():
		var o := near[i]
		var p := o.pos - u.pos
		var along := p.dot(dir)
		if along < -o.spine - need[i] or along > free + o.spine + need[i] or absf(p.cross(dir)) > o.spine + need[i]:
			continue
		var h := Vector2.from_angle(o.rot) * o.spine
		var c := Geometry2D.get_closest_points_between_segments(Vector2.ZERO, dir * far, p - h, p + h)
		if c[0].distance_squared_to(c[1]) < need[i] * need[i]:
			free = minf(free, maxf(0.0, c[0].length() - need[i]))
			if free <= least:
				break
	return free


## Liegt auf dem Zielplatz schon einer, nimmt u den nächsten freien daneben.
func _berth(u: Unit, near: Array[Unit], rings := 9) -> Vector2:
	var h := Vector2.from_angle(u.goal_rot) * u.spine
	for ring in rings:
		var n := 1 if ring == 0 else 6 + ring * 2
		for i in n:
			var p := u.goal + Vector2.from_angle(u.goal_rot + TAU * i / n) * ring * (u.def.beam * 0.8 + 24.0)
			var ok := true
			for o in near:
				if o.pos.distance_squared_to(o.goal) > 1600.0:   # will selbst noch weg
					continue
				if _between(o.pos - p, h, Vector2.from_angle(o.rot) * o.spine).length() < u.def.beam + o.def.beam + 4.0:
					ok = false
					break
			if ok:
				u.goal = p
				return p
	return u.goal


## Kürzeste Strecke vom Kiel hb (Mitte bei p) zum Kiel ha (Mitte im Ursprung).
static func _between(p: Vector2, ha: Vector2, hb: Vector2) -> Vector2:
	var c := Geometry2D.get_closest_points_between_segments(-ha, ha, p - hb, p + hb)
	return c[0] - c[1]


func _step_unit(u: Unit) -> void:
	u.prev_pos = u.pos
	u.prev_rot = u.rot
	if u.warp > 0.0:
		u.warp -= STEP
		if u.warp <= 0.0:
			u.warp = 0.0
			u.vel = Vector2.from_angle(u.rot) * minf(160.0, u.def.speed)
			ev(Ev.JUMP, u.pos, u.def.length, u.team, u.rot if u.warp_seen else 99.0)
		return
	u.flash = maxf(0.0, u.flash - STEP * 5.0)
	u.reveal = maxf(0.0, u.reveal - STEP)
	if u.def.regen > 0.0 and u.hull < u.hull_max and u.building <= 0.0:
		u.hull = minf(u.hull_max, u.hull + u.hull_max * u.def.regen * STEP)
	if u.shield_max > 0.0:
		if u.shield_wait > 0.0:
			u.shield_wait -= STEP
		elif u.shield < u.shield_max and u.broke != Unit.Broke.SHIELD and u.lost >> Unit.Part.SHIELD & 1 == 0:
			u.shield = minf(u.shield_max, u.shield + u.shield_max * 0.05 * teams[u.team].charge * STEP)
	if u.broke != Unit.Broke.NONE:
		u.broke_t -= STEP
		if u.broke_t <= 0.0:
			u.broke = Unit.Broke.NONE
	if u.lost != 0:
		u.mend_t -= STEP
		if u.mend_t <= 0.0:
			u.mend_t = MEND
			for z in 4:
				if u.lost >> z & 1:
					u.lost &= ~(1 << z)
					u.parts[z] = 0.6
					ev(Ev.BREAK, u.part_spot(z), u.def.length, u.team, 20 + z)
					break
	match u.def.role:
		ShipDef.Role.DRONE:
			_step_drone(u)
		ShipDef.Role.STATION:
			_step_station(u)
		ShipDef.Role.TOWER:
			_step_tower(u)
		ShipDef.Role.FREIGHT:
			_step_freight(u)
		_:
			_step_ship(u)


func _step_freight(u: Unit) -> void:
	if (swarm as Siege).trade.steer(self, u):
		_fly(u, u.goal, u.def.speed, INF, false)


func _step_station(u: Unit) -> void:
	_acquire(u)
	_weapons(u)
	if u.shield_wait <= 0.0 and u.hull < u.hull_max:
		u.hull = minf(u.hull_max, u.hull + u.hull_max * 0.002 * STEP)
	if tick % 15 == u.team:
		for o: Unit in team_units[u.team]:
			if o != u and o.hull < o.hull_max and o.building <= 0.0 and o.pos.distance_squared_to(u.pos) < 480.0 * 480.0:
				o.hull = minf(o.hull_max, o.hull + o.hull_max * 0.03 * 0.5)
				_patch(o)


## Neben Werft und Vorposten sind auch Trefferzonen schneller wieder heil.
func _patch(u: Unit) -> void:
	u.mend_t -= 1.0
	for z in u.parts.size():
		if u.parts[z] > 0.0:
			u.parts[z] = minf(1.0, u.parts[z] + 0.02)


func _step_tower(u: Unit) -> void:
	if u.building > 0.0:
		u.building -= STEP
		u.hull = minf(u.hull_max, u.hull + u.hull_max * 0.8 * STEP / u.def.build_time)
		if u.building <= 0.0:
			ev(Ev.TOWER, u.pos, teams[u.team].towers.find_custom(func(d: ShipDef) -> bool: return d.id == u.def.id), u.team)
		return
	if u.shield_wait <= 0.0 and u.hull < u.hull_max:
		u.hull = minf(u.hull_max, u.hull + u.hull_max * 0.006 * STEP)
	if u.def.duty == ShipDef.Duty.OUTPOST:
		_acquire(u)
		_weapons(u)
		if tick % 15 == u.id % 15:
			for o: Unit in team_units[u.team]:
				if o != u and o.hull < o.hull_max and o.building <= 0.0 and o.pos.distance_squared_to(u.pos) < OUTPOST * OUTPOST:
					o.hull = minf(o.hull_max, o.hull + o.hull_max * 0.0125)
					_patch(o)
		return
	if u.def.duty != ShipDef.Duty.GUN:
		if u.def.duty == ShipDef.Duty.SHIELD:
			u.rot = wrapf(u.rot + u.def.turn * (0.1 if u.down else 0.5) * STEP, -PI, PI)
		if u.down and u.shield > u.shield_max * 0.35:
			u.down = false
			ev(Ev.DOME_UP if u.def.duty == ShipDef.Duty.SHIELD else Ev.WALL, u.pos, u.team, 1.0)
		return
	_acquire(u)
	if u.target != null:
		u.rot += clampf(wrapf((u.target.pos - u.pos).angle() - u.rot, -PI, PI), -u.def.turn * STEP, u.def.turn * STEP)
	_weapons(u)


func _step_ship(u: Unit) -> void:
	u.covered -= STEP
	u.held -= STEP
	if not u.def.modules.is_empty():
		Modules.step(self, u)
		if u.warp > 0.0:   # gerade abgesprungen
			return
		if u.def.wing != null and u.def.mends and tick % 30 == u.id % 30:
			for o: Unit in team_units[u.team]:
				if o != u and o.pos.distance_squared_to(u.pos) < 260.0 * 260.0:
					o.hull = minf(o.hull_max, o.hull + o.hull_max * 0.012)
	if not is_nan(u.aim):   # die Lanze lädt oder brennt: stillhalten und zielen
		_acquire_near(u)
		_brake(u, u.aim)
		u.rot += clampf(wrapf(u.aim - u.rot, -PI, PI), -0.9 * STEP, 0.9 * STEP)
		_weapons(u)
		return
	if u.home != null:
		if not u.home.alive:
			Modules.adopt(self, u)
		elif _homeward(u):
			return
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
	var tempo := teams[u.team].speed_factor()
	var cap := u.def.speed * tempo * _limp(u) * u.swift * (0.1 if u.held > 0.0 or u.stun > time else 1.0)
	var fighting := false
	var beast := _wild(u.team)   # Tiere wenden sich ihrer Beute zu. Schiffe behalten ihren Kurs, nur die Geschütze drehen sich.
	if u.escaping():
		cap *= 1.3 if u.def.tier == ShipDef.Tier.SMALL else 1.12
	if u.zone == Zone.Kind.BELT and u.def.tier != ShipDef.Tier.SMALL:
		cap *= 0.65
	if u.home != null and u.target == null:
		dest = u.home.pos + Vector2.from_angle(u.id * 1.7 + time * 0.5) * (u.home.def.radius + 60.0)
		face = u.home.rot
	elif u.target != null and u.order != Unit.Order.RETREAT and u.order != Unit.Order.HOLD and u.engage \
			and (u.order != Unit.Order.IDLE or u.home != null or u.target == u.forced or _near_post(u)) \
			and (u.mission == null or not u.mission.stands(u)) and not (_rigid(u) and (u.order == Unit.Order.IDLE or not _in_range(u))):
		fighting = true
	elif u.order == Unit.Order.MOVE and not u.escaping():
		cap = minf(cap, u.pace * u.swift * tempo)
	elif beast and u.order == Unit.Order.HOLD and u.target != null:
		face = (u.target.pos - u.pos).angle()
	if u.mission != null and not fighting and u.target != null and u.mission.kind <= Mission.Kind.RING and u.pos.distance_squared_to(u.goal) < Mission.POST * Mission.POST:
		dest = u.pos   # steht in der Sperre und schießt, erst danach zurück auf den Platz
		face = u.rot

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
			if not beast and u.moored:   # Wer schon steht, rückt erst nach, wenn wirklich etwas außer Reichweite ist.
				want = maxf(want * 1.12, u.def.reach() * 0.98 + u.target.def.radius * 0.7 if u.order == Unit.Order.IDLE else 0.0)
			if dist > want:
				_fly(u, u.target.pos, minf(cap, u.pace * tempo * 1.15), INF, false)
			elif not beast:
				_brake(u, u.rot)
			elif u.def.tier == ShipDef.Tier.MID and u.def.weapons[0].kind != WeaponDef.Kind.BEAM and u.target.def.speed > 0.0:
				# Mittlere Tiere umkreisen ihre Beute.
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
			var calm := (dist > 420.0 or (u.mission != null and u.mission.hurry)) and u.target == null and u.shield_wait <= 0.0 and u.home == null and u.def.tempo and u.lost & 1 == 0 \
				and not (u.zone == Zone.Kind.BELT and u.def.tier != ShipDef.Tier.SMALL) and not _netted(u)
			u.cruise = move_toward(u.cruise, 1.0 if calm else 0.0, STEP * (0.6 if calm else 2.0))
			if u.march > 0.0 and u.order == Unit.Order.MOVE and _march(u, dest, tempo):
				pass
			else:
				_fly(u, dest, cap * (1.0 + CRUISE * u.cruise), dist, true)
	if fighting:
		u.cruise = 0.0
	_weapons(u)


## Was vom Tempo bleibt, wenn der Antrieb etwas abbekommen hat.
func _limp(u: Unit) -> float:
	return ADRIFT if u.lost & 1 else (0.45 if u.broke == Unit.Broke.ENGINE else 1.0)


## Lange Wege fliegt eine Flotte in Aufstellung: Die Plätze wandern gemeinsam zum Ziel, jeder reiht sich gleich am Anfang
## auf seiner Bahn ein und hält Schritt. false: Der Rest geht geradewegs auf den eigenen Platz.
func _march(u: Unit, dest: Vector2, tempo: float) -> bool:
	var rush := (1.0 + CRUISE * u.cruise) * tempo * u.swift
	var speed := u.pace * 0.85 * rush
	u.gait = minf(1.0, u.gait + STEP * 0.25)
	u.march -= speed * u.gait * STEP
	if u.march <= 0.0 or (dest - u.pos).dot(u.bear) < speed * 1.1 + 160.0:
		u.march = 0.0
		return false
	var d := dest - u.bear * u.march - u.pos   # hier wäre jetzt sein Platz
	var behind := d.dot(u.bear)
	var side := d - u.bear * behind
	var far := 260.0 + speed
	var cap := minf(u.def.speed * rush, speed * clampf(u.gait + behind / 350.0, 0.2, 1.9)) * _limp(u) * (0.1 if u.held > 0.0 or u.stun > time else 1.0)
	_fly(u, u.pos + u.bear * far + side.limit_length(far * 1.2), cap, INF, false)
	return true


## Die Schiffe des Spielers stehen wie Festungen: Außer Jägern fliegt keines von selbst zum Gegner, auch unterwegs nicht.
## Kommt einer in Reichweite, halten sie an und feuern. Angriffsbefehle und Aufträge gehen vor.
func _rigid(u: Unit) -> bool:
	return teams[u.team].steady and u.def.row != 0 and u.home == null and u.mission == null and u.forced == null


func _in_range(u: Unit) -> bool:
	var far := (u.def.fight_distance() + u.target.def.radius * 0.7) * (1.12 if u.moored else 1.0)
	return u.pos.distance_squared_to(u.target.pos) < far * far


## Ohne Angriffsbefehl bleibt ein Schiff bei seinem Posten und jagt niemandem hinterher.
func _near_post(u: Unit) -> bool:
	var leash := u.def.reach() + 170.0
	return u.target.pos.distance_squared_to(u.goal) < leash * leash


## Fliegt vorwärts auf ein Ziel zu. arrive bremst rechtzeitig ab.
func _fly(u: Unit, dest: Vector2, cap: float, dist: float, arrive: bool) -> void:
	u.goal = system.off_sun(u.goal, u.reach_own)
	var way := system.around(u.pos, dest, u.reach_own)
	if way != dest:   # Umweg um die Sonne, dort nicht abbremsen
		dest = way
		dist = INF
	u.moored = false
	if u.def.row != 0 and u.def.speed > 0.0:
		if (tick + u.id) % (6 if _moored.size() < 80 else 12) == 0:   # sehr große Flotten schauen seltener voraus
			_pilot(u, dest, minf(dist, dest.distance_to(u.pos)))
	else:
		u.lane = 0.0
	var d := (dest - u.pos).rotated(u.lane)
	var way_on := d
	u.wish = d.normalized() * u.vel.length()
	if u.steer != Vector2.ZERO:
		if u.order != Unit.Order.RETREAT and u.engage:
			way_on = d.normalized() + u.steer.limit_length(1.8)
			cap *= u.room
		else:   # wer flieht, bremst für niemanden
			way_on = d.normalized() + u.steer.limit_length(0.35)
	elif u.def.row != 0:
		cap *= u.room
	u.helm = way_on.angle()
	var diff := wrapf(u.helm - u.rot, -PI, PI)
	var before := u.rot
	u.rot += clampf(diff * HELM, -u.def.turn, u.def.turn) * STEP
	var v := cap * clampf(1.15 - absf(diff) * 0.75, 0.0 if u.def.tier > 0 else 0.55, 1.0)
	if arrive:
		v = minf(v, dist * 1.3 + 4.0)
		if dist < u.def.length * 1.2 and absf(diff) > 0.5:
			# Kurze Korrekturen seitlich treiben statt Kreise fliegen, der Bug dreht schon in die Endrichtung.
			u.rot = before + clampf(wrapf(u.goal_rot - before, -PI, PI) * HELM, -u.def.turn, u.def.turn) * STEP
			u.helm = u.goal_rot
			u.vel = u.vel.lerp(d / dist * minf(cap * 0.45, dist * 1.5), 4.0 * STEP)
			_advance(u)
			return
	if u.stuck:
		u.vel *= 1.0 - 3.0 * STEP
	u.vel = u.vel.lerp(Vector2.from_angle(u.rot) * v + u.steer.limit_length(1.0) * v * DRIFT, clampf((2.6 if u.def.tier == 0 else 1.5) * STEP, 0, 1))
	_advance(u)


func _brake(u: Unit, face: float) -> void:
	u.wish = Vector2.ZERO
	var diff := wrapf(face - u.rot, -PI, PI)
	u.rot += clampf(diff, -u.def.turn * STEP, u.def.turn * STEP)
	u.vel *= 1.0 - 2.2 * STEP
	u.moored = u.vel.length_squared() < 20.0 * 20.0
	u.lane = 0.0
	u.helm = face
	_advance(u)


func _advance(u: Unit) -> void:
	if u.lift != u.deck:
		u.lift = move_toward(u.lift, u.deck, STEP * LIFT)
	var from := u.pos
	u.pos += (u.vel + u.push * 3.0) * STEP
	u.push *= 0.72
	if swarm != null and u.team == Swarm.TEAM:
		swarm.bar(self, u, from)
	for s: Array in system.suns:   # Sperrgebiet: Kein Schiff schiebt sich über die Sonne.
		var out: Vector2 = u.pos - s[0]
		var near: float = s[1] + StarSystem.HEAT + u.reach_own
		if out.length_squared() < near * near:
			var gap := near - out.length()
			var up := out.normalized() if out != Vector2.ZERO else Vector2.UP
			u.pos += up * minf(gap, 2.5 + gap * 0.06)
			u.vel -= up * minf(0.0, u.vel.dot(up))
	u.pos = u.pos.clamp(bounds.position, bounds.end)


## Jäger mit leerem Tank fliegt heim und landet. Ohne Gegner reicht der Sprit kürzer.
func _homeward(u: Unit) -> bool:
	if u.home.warp > 0.0:
		u.fuel = maxf(u.fuel, 1.0)
	u.fuel -= STEP * (1.0 if u.target != null else 4.0)
	if u.fuel > 0.0:
		return false
	u.target = null
	u.target2 = null
	# Wer die Bucht verfehlt, wird mit der Zeit auch weiter draußen eingefangen.
	if u.pos.distance_to(u.home.pos) < u.home.def.radius * 0.7 + 14.0 + minf(80.0, -u.fuel * 5.0):
		Modules.land(self, u)
	else:
		_fly(u, u.home.pos, u.def.speed * 1.15, INF, false)
	return true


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
				var take := minf(36.0 * (1.0 if u.rock.hulk == null else 4.0) * (1.0 + 0.12 * (ts.levels[Catalog.Up.MINING] - 1)), u.rock.ore)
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
				ts.earned += got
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


func _leave_drill(u: Unit) -> void:
	if u.def.duty == ShipDef.Duty.DIG:
		for f in rocks:
			if f.drill == u:
				f.drill = null


func _pick_rock(u: Unit) -> void:
	var st := teams[u.team].station.pos
	var best: OreField = null
	var bs := INF
	for r in rocks:
		if r.ore < 20.0:
			continue
		var s := r.pos.distance_to(st)
		if r.hulk != null:   # Wracks lohnen auch einen weiten Weg, aber nicht mitten im Feuer.
			if r.hot >> u.side & 1:
				continue
			s = 200.0 + s * 0.3
		for t in r.miners.size():
			s += r.miners[t] * (170.0 if t == u.team else 260.0)
		if s < bs:
			bs = s
			best = r
	u.rock = best
	if best != null:
		best.miners[u.team] += 1


# ------------------------------------------------------------------ Kampf

func _valid(u: Unit, t: Unit) -> bool:
	return t != null and t.alive and t.side != u.side and t.seen_by(u.side)


## Hauptziel und Nebenziel suchen, zeitlich über die Schiffe verteilt.
func _acquire(u: Unit) -> void:
	if u.target != null and not _valid(u, u.target):
		u.target = null
	if u.target2 != null and not u.target2.alive:
		u.target2 = null
	if u.forced != null:
		var there := u.forced.seen_by(u.side)
		if u.forced.alive and (there or u.order == Unit.Order.ATTACK):
			u.target = u.forced if there else null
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
		look = 740.0
	elif _rigid(u):   # nur was es von hier aus trifft
		look = u.def.reach() + 20.0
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
	if kern != null:
		kern.find(u, look)
		return
	var best: Unit = null
	var bs := INF
	var best2: Unit = null
	var bs2 := 410.0 * 410.0
	var main := u.def.weapons[0]
	var p := u.pos
	var look2 := look + 100.0
	look2 *= look2
	var small := main.versus[0]
	var mid := main.versus[1]
	var large := main.versus[2]
	var eye := 1 << u.side
	for o: Unit in foes[u.side]:
		if o.seen & eye == 0 or not o.alive:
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
	if u.stun > time:
		return
	var ws := u.def.weapons
	var ts := teams[u.team]
	var rate := STEP * (0.55 if u.broke == Unit.Broke.WEAPONS else 1.0) * (LAST_GUNS if u.lost >> Unit.Part.GUNS & 1 else 1.0) * u.rapid
	for i in ws.size():
		if u.cds[i] > 0.0:
			u.cds[i] -= rate
			continue
		var w := ws[i]
		var t := u.target2 if w.secondary else u.target
		if t == null or not t.alive or not t.seen_by(u.side):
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
		if u.def.role == ShipDef.Role.TOWER and u.def.duty == ShipDef.Duty.GUN and absf(wrapf(d.angle() - u.rot, -PI, PI)) > 0.3:
			continue
		if w.kind == WeaponDef.Kind.BEAM and _wild(u.team) and absf(wrapf(d.angle() - u.rot, -PI, PI)) > 0.2:
			continue
		var m := w.mounts[u.mount % w.mounts.size()] * u.def.length
		u.mount += 1
		var factor := ts.damage_factor()
		if u.def.role == ShipDef.Role.STATION:
			factor *= 1.0 + 0.25 * (ts.levels[Catalog.Up.YARD] - 1)
		var from := u.pos + m.rotated(u.rot)
		_shoot(from + (_aim_spot(u, t) - from).limit_length(w.tube), t, w, u.team, factor * u.skill(), u)
		u.reveal = 2.5
		u.bursts[i] += 1
		u.cds[i] = w.burst_gap
		if u.bursts[i] >= w.burst:
			u.bursts[i] = 0
			u.cds[i] = w.cooldown * rng.randf_range(0.92, 1.08)


func _shoot(from: Vector2, t: Unit, w: WeaponDef, team: int, factor: float, by: Unit = null) -> void:
	if swarm != null and team == Swarm.TEAM:
		t = swarm.cover(from, t)
	var dmg := w.damage * factor * w.versus[t.def.tier]
	if w.kind == WeaponDef.Kind.BEAM:
		var spot := _aim_spot(by, t)
		ev(Ev.BEAM, from, spot.x, spot.y, team)
		_damage(t, dmg, team, from, by)
		return
	if shot_n >= shot_pos.size():
		_damage(t, dmg, team, from, by)   # Pool voll: Treffer ohne sichtbares Geschoss
		return
	var i := shot_n
	shot_n += 1
	var aim := _aim_spot(by, t) + t.vel * (from.distance_to(t.pos) / w.shot_speed)
	var dir := (aim - from).normalized()
	var dodge := t.def.evasion + (0.2 if t.def.tier == ShipDef.Tier.SMALL and (t.swift > 1.0 or t.escaping()) else 0.0)
	if t.held > 0.0:
		dodge = 0.0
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
	shot_by[i] = by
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
				var z := _aimed(shot_by[i], t) if not t.parts.is_empty() else -1
				var d := (t.pos if z < 0 else t.part_spot(z)) - p
				var l := d.length()
				var sp := v.length()
				if l < (t.def.radius * 0.55 if z < 0 else t.def.beam * 0.5) + sp * STEP:
					_damage(t, shot_dmg[i], shot_team[i], p if z < 0 else t.pos - v.normalized() * t.def.radius, shot_by[i])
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
			shot_by[i] = shot_by[n]
			shot_target[n] = null
			shot_by[n] = null
			continue
		shot_pos[i] = p + v * STEP
		shot_vel[i] = v
		i += 1


func _damage(t: Unit, dmg: float, by: int, from: Vector2, who: Unit = null) -> void:
	if not t.alive or winner >= 0 or teams[t.team].cheats.has("schutz"):
		return
	if t.def.role == ShipDef.Role.STATION:
		dmg *= 1.0 - ward(t.team)
		if time > siege_start:
			dmg *= 1.0 + (time - siege_start) / 60.0 * 0.25   # lange Belagerungen enden
	if t.def.role == ShipDef.Role.TOWER:
		# Ein Planetenschild fängt alles ab, was die Anlagen darunter trifft.
		var c := cell_at(t.pos)
		var d := domes[c]
		if d != null and d.team == t.team and d.alive and not d.down and t.pos.distance_to(dome_center(c)) < dome_radius(c):
			t = d
			ev(Ev.DOME, dome_center(c), (from - dome_center(c)).angle(), c, t.team)
	t.shield_wait = 4.0
	t.hit_dir = (from - t.pos).angle()
	var rear := false
	if t.def.role == ShipDef.Role.WARSHIP:
		if t.def.tier != ShipDef.Tier.SMALL:
			var side := cos(t.hit_dir - t.rot)
			rear = side < -0.55
			dmg *= REAR if rear else (BOW if side > 0.6 else 1.0)
		dmg *= (1.0 - 0.07 * t.stars) * (1.0 - t.armor) * (0.5 if t.covered > 0.0 else 1.0)
	teams[by].damage += dmg
	if who != null:
		_learn(who, minf(dmg, t.hull + t.shield))
	if t.shield > 0.0:
		var s := minf(t.shield, dmg)
		t.shield -= s
		dmg -= s
		if (t.def.duty != ShipDef.Duty.SHIELD and t.def.duty != ShipDef.Duty.WALL) or t.down:
			ev(Ev.SHIELD_HIT, t.pos, t.def.radius * 1.35, t.hit_dir, t.team)
		elif t.shield <= 0.0:
			t.down = true
			ev(Ev.DOME_DOWN if t.def.duty == ShipDef.Duty.SHIELD else Ev.WALL, t.pos, t.team)
	if dmg > 0.0:
		var zone := _aimed(who, t) if not t.parts.is_empty() else -1
		ev(Ev.HIT, t.pos + Vector2.from_angle(t.hit_dir) * t.def.radius * 0.5 if zone < 0 else t.part_spot(zone), dmg, t.team, 1.0 if rear else 0.0)
		if not t.parts.is_empty():
			dmg = _wound(t, dmg, zone, rear)
		t.hull -= dmg
		t.flash = 1.0
		if t.def.tier == ShipDef.Tier.MID and t.broke == Unit.Broke.NONE and t.def.role == ShipDef.Role.WARSHIP \
				and t.hull < t.hull_max * 0.7 and t.hull > 0.0 and rng.randf() < dmg / t.hull_max * (2.4 if rear else 0.9):
			# Volltreffer: Von hinten trifft es meist den Antrieb.
			t.broke = Unit.Broke.ENGINE if rng.randf() < (0.7 if rear else 0.25) else (Unit.Broke.WEAPONS if rng.randf() < 0.5 else Unit.Broke.SHIELD)
			t.broke_t = 14.0
			if t.broke == Unit.Broke.SHIELD:
				t.shield = 0.0
			ev(Ev.BREAK, t.pos, t.def.length, t.team, t.broke)
	if t.def.role != ShipDef.Role.WARSHIP and teams[t.team].alarm_t <= 0.0:
		teams[t.team].alarm_t = 14.0
		ev(Ev.ALARM, t.pos, t.team, t.def.role)
	if t.hull <= 0.0:
		_kill(t, by)


## Auf welche Zone von t dieses Schiff zielt, -1: aufs ganze Schiff. Jäger zielen wie ihr Träger.
func _aimed(u: Unit, t: Unit) -> int:
	if u == null or t.parts.is_empty():
		return -1
	if u.home != null:
		u = u.home
	var z := u.pick if u.forced == t else teams[u.team].focus
	return z if z >= 0 and t.parts[z] > 0.0 else -1


func _aim_spot(u: Unit, t: Unit) -> Vector2:
	var z := _aimed(u, t)
	return t.pos if z < 0 else t.part_spot(z)


## Ein Treffer auf die Hülle eines Großschiffs beschädigt auch die getroffene Zone. Liefert, was die Hülle selbst abbekommt.
func _wound(t: Unit, dmg: float, zone: int, rear: bool) -> float:
	t.mend_t = MEND
	var z := zone
	if z < 0:   # ungezielt: von hinten den Antrieb, sonst irgendetwas
		z = Unit.Part.ENGINE if rear else 1 + rng.randi() % 3
		if t.parts[z] <= 0.0:
			return dmg
	t.parts[z] -= dmg * (PICKED if zone >= 0 else 1.0) / (t.hull_max * Unit.PART_HP[z])
	if t.parts[z] <= 0.0:
		t.parts[z] = 0.0
		t.lost |= 1 << z
		if z == Unit.Part.SHIELD:
			t.shield = 0.0
		ev(Ev.BREAK, t.part_spot(z), t.def.length, t.team, 10 + z)
	return dmg * (SPARED if zone >= 0 else 1.0)


## Planetenschild: Verbundene Planeten schirmen die Werft ab. Erst wer das System erobert,
## kommt an sie heran. Liefert den abgewehrten Anteil 0..WARD.
func ward(t: int) -> float:
	if _wild(t):
		return swarm.ward()
	if not based(t):
		return 0.0
	# Am Anfang hält der Schild auch allein, bis zur Belagerungszeit lässt er nach.
	var alone := lerpf(1.0, 0.25, clampf(time / siege_start, 0.0, 1.0))
	return WARD * clampf(maxf(alone, (teams[t].sectors - 1) / (0.38 * share())), 0.0, 1.0)


## Erfahrung sammeln. Jäger lernen für ihr Trägerschiff mit.
func _learn(u: Unit, dmg: float) -> void:
	if u.home != null and u.home.alive:
		u = u.home
	if u.stars >= STARS.size() or u.def.role == ShipDef.Role.STATION or not u.alive:
		return
	u.xp += dmg / (u.hull_max + u.shield_max)
	if u.xp >= STARS[u.stars]:
		u.stars += 1
		u.hull = minf(u.hull_max, u.hull + u.hull_max * 0.2)
		ev(Ev.STAR, u.pos, u.def.length, u.team, u.stars)


func _kill(t: Unit, by: int) -> void:
	if echo and not sure:
		t.hull = maxf(t.hull, 1.0)
		return
	if link != null and not echo:
		link.gone(t, by)
	t.alive = false
	teams[by].kills += 1
	fallen.append(t)
	ev(Ev.BOOM, t.pos, t.def.length, t.team, t.def.tier)
	if t.def.role == ShipDef.Role.WARSHIP and t.home == null:
		teams[t.team].lost += 1
	if t.home != null:
		t.home.wing_n -= 1
	elif t.def.role == ShipDef.Role.WARSHIP and t.def.tier == ShipDef.Tier.LARGE:
		_leave_hulk(t)
		_blast(t.pos, t.def.length)
	_leave_rock(t)
	_leave_drill(t)
	if t == teams[t.team].station and not (swarm != null and swarm.spared(self, t)) and not (camp != null and camp.spared(self, t)):
		_fall(teams[t.team])


## Die Druckwelle eines Großschiffs wirft Jäger und Drohnen aus der Bahn. Größere Schiffe halten ihren Kurs.
func _blast(p: Vector2, size: float) -> void:
	var reach := size * 1.6
	for u in units:
		if u.def.row == 0 and u.def.tier == ShipDef.Tier.SMALL and u.alive and u.warp <= 0.0 and (u.def.role == ShipDef.Role.WARSHIP or u.def.role == ShipDef.Role.DRONE):
			var d := u.pos.distance_to(p)
			if d < reach and d > 1.0:
				u.push += (u.pos - p) / d * (1.0 - d / reach) * BLAST


## Ein Großschiff bleibt als Wrack liegen. Darin steckt noch Erz, und wer das Schlachtfeld hält, holt es.
func _leave_hulk(t: Unit) -> void:
	var r := OreField.new()
	r.hulk = t.def
	r.team = t.team
	r.rot = t.rot
	r.pos = (t.pos + t.vel * 1.25).clamp(bounds.position, bounds.end)
	r.slide = r.pos - t.pos
	r.ore = t.def.cost * SALVAGE * (0.4 if _wild(t.team) else 1.0)
	r.ore_max = r.ore
	r.size = clampf(t.def.length / 150.0, 0.9, 3.0)
	r.born = time
	r.miners.resize(teams.size())
	rocks.append(r)
	var n := 0
	for i in range(rocks.size() - 1, -1, -1):
		if rocks[i].hulk != null:
			n += 1
			if n > HULKS:   # Das älteste verglüht.
				rocks[i].ore = 0.0


## Jede Sekunde: leere und alte Wracks verschwinden, und die Drohnen erfahren, wo es gerade zu heiß ist.
func _step_hulks() -> void:
	for i in range(rocks.size() - 1, -1, -1):
		var r := rocks[i]
		if r.hulk == null:
			continue
		if r.ore < 1.0 or time - r.born > HULK_TIME:
			r.ore = 0.0
			rocks.remove_at(i)
			continue
		if (tick / 30 + i) % 3 != 0:
			continue
		r.hot = 0
		for s in sides:
			for u: Unit in foes[s]:
				if u.def.role != ShipDef.Role.DRONE and u.def.role != ShipDef.Role.FREIGHT and u.warp <= 0.0 and u.pos.distance_squared_to(r.pos) < 810000.0:
					r.hot |= 1 << s
					break


func _step_strikes() -> void:
	for i in range(strikes.size() - 1, -1, -1):
		var s: Array = strikes[i]
		s[0] -= STEP
		if s[0] <= 0.0:
			var p: Vector2 = s[1]
			ev(Ev.STRIKE, p, s[2])
			for u: Unit in against(s[2]).duplicate():
				var d := maxf(0.0, u.pos.distance_to(p) - u.def.radius * 0.6)
				if d < 210.0:
					_damage(u, (s[3] if s.size() > 3 else 900.0) * (1.0 - 0.55 * d / 210.0), s[2], p)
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
	for t in teams.size():
		for u: Unit in team_units[t]:
			if not u.alive:
				by_id.erase(u.id)
				u.target = null
				u.target2 = null
				u.forced = null
				u.mission = null
				u.grip = null
				u.seers.fill(null)
		team_units[t] = team_units[t].filter(func(u: Unit) -> bool: return u.alive)
	for s in sides:
		foes[s] = foes[s].filter(func(u: Unit) -> bool: return u.alive)
	for u in units:
		if u.target != null and not u.target.alive:
			u.target = null
		if u.target2 != null and not u.target2.alive:
			u.target2 = null


# ------------------------------------------------------------------ Testen

## Ruft eine gemischte Flotte dorthin, auch gegen Limit und Sicht. Nur für das Cheat-Menü.
func conjure(t: int, p: Vector2, list: PackedInt32Array, face: float) -> void:
	var defs := PackedInt32Array()
	for i in list.size():
		for k in list[i]:
			defs.append(i)
	for g: Array in warp_plan(t, defs, p, face, Formation.Type.RANKS):
		var u := _add(teams[t].ships[g[0]], t, g[1], face)
		_warp_to(u, g[1], face, rng.randf() * 1.2)
		u.warp_seen = true
		u.goal = g[1]
		u.goal_rot = face
	_count_supply(t)


## Was von dieser Liste noch in room Plätze passt, reihum von jedem Typ eines.
func fitting(t: int, list: PackedInt32Array, room: float) -> PackedInt32Array:
	var ts := teams[t]
	var out := PackedInt32Array()
	out.resize(list.size())
	var more := true
	while more:
		more = false
		for i in list.size():
			if out[i] < list[i] and ts.room(ts.ships[i]) <= room:
				room -= ts.room(ts.ships[i])
				out[i] += 1
				more = true
	return out


## Nimmt oder gibt alle Planeten.
func grant_all(t: int) -> void:
	for cp in points:
		if cp.owner != t and not cp.dead:
			var old := cp.owner
			cp.owner = t
			cp.by = t
			cp.progress = 1.0
			cp.fresh = true
			ev(Ev.POINT, cp.pos, cp.kind, t, old)
	_link()


## Schiffe kommen in Verband i, -1: in keinen.
func enlist(list: Array[Unit], i: int) -> void:
	for u in list:
		u.group = i + 1


## Löst ein Modul aus, mit at an diesem Ort. Liefert, bei wie vielen Schiffen es geklappt hat.
func use_module(list: Array[Unit], m: ModuleDef, at := Vector2.INF) -> int:
	return Modules.use(self, list, m) if at == Vector2.INF else Modules.use_at(self, list, m, at)


func fire_module(u: Unit, i: int, at: Vector2) -> bool:
	return Modules.fire(self, u, i, at)


## Ruft die Jäger dieser Träger zurück.
func recall(list: Array[Unit]) -> void:
	for u in list:
		Modules.recall(self, u)


## Vorlieben eines Spielers, die ins Gefecht hineinwirken.
func option(t: int, key: String, value: Variant) -> void:
	var ts := teams[t]
	if ts.foreman == null:
		ts.foreman = Foreman.new()
		ts.foreman.team = t
	match key:
		"auto":
			ts.auto = value
		"steady":
			ts.steady = value
		"build":
			ts.foreman.on = value
		"manual", "skip":
			var set := {}
			for id: Variant in value:
				set[id] = true
			if key == "manual":
				ts.manual = set
			else:
				ts.foreman.skip = set


## Diese Mannschaft gibt auf, ihre Werft geht hoch.
func resign(t: int) -> void:
	for o in teams.size():
		if hostile(t, o) and teams[o].alive and teams[t].alive:
			destroy(teams[t].station, o)
			return


func destroy(u: Unit, by: int) -> void:
	if u.alive and winner < 0:
		_kill(u, by)
