class_name Galaxy
extends RefCounted
## Die Galaxis: fünfzig Systeme, dazwischen Hyperraumrouten. Der Spieler, zwei andere Fraktionen und der Schwarm teilen
## sie unter sich auf, der Rest ist frei. Hier stehen Wirtschaft, Ausbau, Flotten, Handel und Diplomatie. Gerechnet wird
## in Tagen, step() treibt die Zeit voran. Schlachten mit dem Spieler landen in clash und halten die Uhr an, alle
## anderen entscheidet fight() sofort.

const FREE := -1                   ## Besitzer: niemand
const YOU := 0
const SWARM := 3
const WORLDS := 50
const SIZE := Vector2(3400, 2000)
const GOAL := 30                   ## so viele Systeme sind der Sieg
enum Build { MINE, YARD, FORT, PORT, LAB }
enum Pact { WAR, PEACE, TRADE }
enum Tech { WEAPONS, ARMOR, ENGINES, ECONOMY }
const TOP := 3                     ## höchste Stufe einer Anlage
const COST: Array[float] = [350.0, 600.0, 500.0, 500.0, 700.0]
const STEEP: Array[float] = [1.0, 2.6, 6.0]
const DAYS: Array[float] = [10.0, 18.0, 30.0]
const TECH_TOP := 6
const TECH_COST := 900.0
const TECH_DAYS := 34.0
const PACE := 20.0                 ## Wegstrecke je Tag
const KEEP := 0.0055               ## Unterhalt je Tag, Anteil des Schiffspreises
const HEAL := 0.004                ## so viel repariert sich ein System am Tag von selbst
const TRIBUTE := 1.7               ## Handel: Erz je Tag, Stufe und Strecke
const QUEUE := 40
const LEVELS := [   ## Schwierigkeit: Wirtschaft der KI, Wuchs des Schwarms, Angriffslust
	{"title": "Leicht", "income": 0.75, "brood": 0.6, "nerve": 0.7},
	{"title": "Mittel", "income": 1.0, "brood": 1.0, "nerve": 1.0},
	{"title": "Schwer", "income": 1.3, "brood": 1.4, "nerve": 1.25},
	{"title": "Brutal", "income": 1.7, "brood": 1.9, "nerve": 1.5}]
const NAMES := ["Arkon", "Belgar", "Cygnara", "Doras", "Elysar", "Fenrath", "Gorvan", "Halvar", "Isolde", "Jorun", "Kelvara", "Lyrin", "Merakis",
	"Nimbara", "Orpheon", "Pallas", "Quorra", "Rhovan", "Sylvane", "Tarsos", "Ulmar", "Vesper", "Wolfram", "Xanthe", "Ymir", "Zephora", "Aldara",
	"Brakis", "Corvus", "Drava", "Ember", "Falkor", "Galene", "Hydris", "Ixion", "Jade", "Kasimir", "Lorient", "Mirova", "Nereus", "Ostara", "Praxis",
	"Raskol", "Selene", "Thessa", "Ursa", "Varuna", "Wega", "Yavara", "Zenith"]
const LOOKS := ["terra", "ocean", "jungle", "lava", "ash", "gas", "storm", "rust", "moon", "ice", "city"]
## Was eine Welt besonders gut kann. Alles andere kann keine besonders gut.
const TALENT := {"lava": Build.MINE, "rust": Build.MINE, "ash": Build.YARD, "moon": Build.FORT, "city": Build.PORT, "ocean": Build.PORT, "ice": Build.LAB, "storm": Build.LAB}

class World:
	var id := 0
	var title := ""
	var pos := Vector2.ZERO
	var look := "terra"
	var sun := "gelb"
	var dice := 0                  ## daraus entsteht das System im Gefecht
	var slots := 5                 ## so viele Stufen passen zusammen hierher
	var rich := 14.0               ## Erz je Tag ohne Bergwerk
	var lanes := PackedInt32Array()
	var owner := FREE
	var home := -1                 ## Heimat dieser Fraktion
	var levels := PackedInt32Array([0, 0, 0, 0, 0])
	var state := 1.0               ## 1 heil, darunter beschädigt
	var ships := PackedInt32Array()
	var brood := 0.0               ## Stärke des Schwarms in Erz
	var crew := 0                  ## Schiffe welcher Fraktion die freie Miliz fliegt
	var job := -1                  ## Anlage, die gerade gebaut wird
	var job_left := 0.0
	var yard := PackedInt32Array() ## bestellte Schiffe
	var yard_left := 0.0
	var seen := false              ## Der Spieler war schon einmal in der Nähe.
	var war := 0.0                 ## Tage, die nach einem Kampf noch Unruhe herrscht

	func used() -> int:
		var n := 0
		for l in levels:
			n += l
		return n + (1 if job >= 0 else 0)

class Trip:                        ## eine Flotte unterwegs
	var id := 0
	var owner := 0
	var ships := PackedInt32Array()
	var brood := 0.0
	var from := 0                  ## letztes System
	var path := PackedInt32Array() ## was noch kommt
	var gone := 0.0                ## Strecke auf der jetzigen Route
	var home := 0                  ## wohin sie zurückkann

var worlds: Array[World] = []
var trips: Array[Trip] = []
var kinds := PackedInt32Array([0, 1, 2, 3])          ## Fraktion je Besitzer, siehe Catalog.fleet
var ore := PackedFloat64Array([1500.0, 1500.0, 1500.0, 0.0])
var techs: Array = [PackedInt32Array([0, 0, 0, 0]), PackedInt32Array([0, 0, 0, 0]), PackedInt32Array([0, 0, 0, 0]), PackedInt32Array([0, 0, 0, 0])]
var study := PackedInt32Array([-1, -1, -1, -1])      ## woran geforscht wird
var study_left := PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var pacts := PackedInt32Array()                      ## siehe pact()
var likes := PackedFloat64Array()                    ## siehe like()
var since := PackedFloat64Array()                    ## Tag, an dem der Vertrag begann
var met := PackedInt32Array([1, 0, 0, 0])            ## Fraktionen, die der Spieler kennt
var level := 1
var day := 0.0
var clash := {}                                      ## offene Schlacht des Spielers, hält die Zeit an
var waiting: Array = []                              ## weitere Schlachten, die schon warten
var offers: Array = []                               ## Angebote an den Spieler: [Fraktion, Pact, bis Tag, Erz]
var routes: Array = []                               ## Handelswege: [Besitzer, Partner, Systeme, Erz je Tag]
var news: Array = []                                 ## [Tag, Text, System oder -1, 0 neutral 1 gut 2 schlecht], wird abgeholt
var won := 0                                         ## 1 gewonnen, -1 verloren
var seen_win := false
var auto_build := false                              ## Der Spieler lässt seine Systeme von selbst ausbauen.
var hint := 0                                        ## so viele Tipps gab es schon
var plunder := 0.0                                   ## Beute für die Bilanz
var cheated := false                                 ## Hier wurde getestet, siehe cheat().
var cheats := {}                                     ## was gerade gilt: "erz", "bau", "sicht"
var rng := RandomNumberGenerator.new()
var _ids := 0
var _next_ai := PackedFloat64Array([0.0, 3.0, 5.0, 40.0])
var _next_world := 1.0
var _stale := false                                  ## Die Handelswege müssen neu berechnet werden.
var _map := {}                                       ## Wege, neu bei jedem Besitzerwechsel


# ------------------------------------------------------------------ Entstehung

static func make(faction: int, lv: int, from := -1) -> Galaxy:
	var g := Galaxy.new()
	g.rng.seed = from if from >= 0 else randi()
	g.level = clampi(lv, 0, LEVELS.size() - 1)
	var others := [0, 1, 2]
	others.erase(faction)
	g.kinds = PackedInt32Array([faction, others[0], others[1], Catalog.SWARM])
	g.pacts.resize(16)
	g.pacts.fill(Pact.PEACE)
	g.likes.resize(16)
	g.since.resize(16)
	for a in 3:
		g.pacts[a * 4 + SWARM] = Pact.WAR
		g.pacts[SWARM * 4 + a] = Pact.WAR
	g._scatter()
	g._lace()
	g._settle()
	g._look()
	g._trade()
	return g


func _scatter() -> void:
	var names := NAMES.duplicate()
	for i in range(names.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var s: String = names[i]
		names[i] = names[j]
		names[j] = s
	var gap := 262.0
	var spots: Array[Vector2] = []
	var tries := 0
	while spots.size() < WORLDS:
		tries += 1
		if tries % 300 == 0:
			gap *= 0.96
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var p := SIZE * 0.5 + Vector2.from_angle(a) * r * (SIZE * 0.5 - Vector2(130, 130))
		if r < 0.16 or spots.any(func(q: Vector2) -> bool: return q.distance_to(p) < gap):   # in der Mitte strahlt der Kern
			continue
		spots.append(p)
	for i in WORLDS:
		var w := World.new()
		w.id = i
		w.title = names[i]
		w.pos = spots[i].round()
		w.look = LOOKS[rng.randi() % LOOKS.size()]
		w.sun = ["gelb", "gelb", "rot", "blau", "loch"][rng.randi() % 5]
		w.dice = rng.randi() % 99999
		w.slots = rng.randi_range(4, 7)
		w.rich = roundf(rng.randf_range(8.0, 20.0))
		w.crew = rng.randi() % 3
		w.ships.resize(Catalog.SHIPS.size())
		worlds.append(w)


## Routen: zwei Systeme sind verbunden, wenn kein drittes näher an beiden liegt. So hängt immer alles zusammen.
func _lace() -> void:
	for a in worlds:
		for b in worlds:
			if b.id <= a.id:
				continue
			var d := a.pos.distance_to(b.pos)
			var free := true
			var open := true
			for c in worlds:
				if c == a or c == b:
					continue
				var x := c.pos.distance_to(a.pos)
				var y := c.pos.distance_to(b.pos)
				if maxf(x, y) < d:
					free = false
				if x * x + y * y < d * d * 1.12:
					open = false
				if not (free or open):
					break
			if free or (open and d < 520.0 and rng.randf() < 0.6):
				a.lanes.append(b.id)
				b.lanes.append(a.id)


func _settle() -> void:
	# Der Spieler beginnt am Rand, die anderen möglichst weit weg von ihm und voneinander.
	var seats: Array[World] = []
	var first := worlds[0]
	for w in worlds:
		if w.pos.x < first.pos.x:
			first = w
	seats.append(first)
	while seats.size() < 4:
		var best := worlds[0]
		var far := -1.0
		for w in worlds:
			var d := INF
			for s in seats:
				d = minf(d, s.pos.distance_to(w.pos))
			if d > far:
				far = d
				best = w
		seats.append(best)
	# Der Schwarm sitzt am weitesten weg vom Spieler.
	var last := 1
	for i in range(2, 4):
		if seats[i].pos.distance_to(first.pos) > seats[last].pos.distance_to(first.pos):
			last = i
	var s := seats[last]
	seats[last] = seats[3]
	seats[3] = s
	for o in 4:
		_claim(seats[o], o)
	for o in 4:
		var near := worlds.duplicate()
		near.sort_custom(func(a: World, b: World) -> bool: return a.pos.distance_squared_to(seats[o].pos) < b.pos.distance_squared_to(seats[o].pos))
		var n := 0
		for w: World in near:
			if w.owner == FREE and n < 2 and w.lanes.has(seats[o].id):
				w.owner = o
				n += 1
				if o == SWARM:
					w.brood = 1500.0
				else:
					w.ships[1] = 2
					w.ships[2] = 1
					w.levels[Build.MINE] = 1
	for w in worlds:   # freie Systeme wehren sich, weiter draußen stärker
		if w.owner != FREE:
			continue
		var near := INF
		for o in 4:
			near = minf(near, w.pos.distance_to(seats[o].pos))
		_militia(w, 500.0 + clampf((near - 250.0) / 700.0, 0.0, 1.0) * 3200.0 * rng.randf_range(0.6, 1.3))
		if rng.randf() < 0.5:
			w.levels[rng.randi() % 5] = 1


func _claim(w: World, o: int) -> void:
	w.owner = o
	w.home = o
	w.slots = 10
	w.rich = 34.0
	if o == SWARM:
		w.look = "jungle"
		w.brood = 5200.0
		return
	w.look = Catalog.FACTIONS[kinds[o]].home_look
	w.levels = PackedInt32Array([1, 1, 1, 0, 0])
	w.ships = _array([3, 4, 5, 1, 1])


static func _array(a: Array) -> PackedInt32Array:
	var out := PackedInt32Array(a)
	out.resize(Catalog.SHIPS.size())
	return out


## Freie Welten halten zusammen, was sie haben.
func _militia(w: World, worth: float) -> void:
	var left := worth
	var mix := [0, 1, 1, 2, 2, 3, 4, 5, 6]
	for attempt in 60:
		var i: int = mix[rng.randi() % mix.size()]
		var c := price(w.crew, i)
		if c <= left:
			w.ships[i] += 1
			left -= c


# ------------------------------------------------------------------ Fragen

static func price(kind: int, i: int) -> float:
	return Catalog.fleet(kind).ships[i].cost


## Erzwert einer Flotte.
func worth(kind: int, ships: PackedInt32Array) -> float:
	var s := 0.0
	for i in ships.size():
		if ships[i] > 0:
			s += ships[i] * price(kind, i)
	return s


static func count(ships: PackedInt32Array) -> int:
	var n := 0
	for i in ships:
		n += i
	return n


## Mit welcher Fraktion fliegt, wer dieses System hält.
func kind_of(w: World) -> int:
	return w.crew if w.owner == FREE else kinds[w.owner]


func title_of(o: int) -> String:
	return "Freie Welt" if o == FREE else ("Schwarm" if o == SWARM else Catalog.FACTIONS[kinds[o]].title)


func pact(a: int, b: int) -> int:
	if a == b:
		return Pact.TRADE
	return Pact.WAR if a == FREE or b == FREE else pacts[a * 4 + b]


func like(a: int, b: int) -> float:
	return likes[a * 4 + b]


func at_war(a: int, b: int) -> bool:
	return pact(a, b) == Pact.WAR


func owned(o: int) -> Array[World]:
	var out: Array[World] = []
	for w in worlds:
		if w.owner == o:
			out.append(w)
	return out


func number(o: int) -> int:
	var n := 0
	for w in worlds:
		n += 1 if w.owner == o else 0
	return n


## Sieht der Spieler gerade, was dort steht?
func in_view(w: World) -> bool:
	if cheats.has("sicht"):
		return true
	if w.owner == YOU or (w.owner > 0 and w.owner < SWARM and pact(YOU, w.owner) == Pact.TRADE):
		return true
	for n in w.lanes:
		if worlds[n].owner == YOU:
			return true
	return false


func _power(o: int) -> float:
	return 1.0 if o == FREE else 1.0 + 0.10 * (techs[o][Tech.WEAPONS] + techs[o][Tech.ARMOR])


## Kampfkraft einer Flotte in Erz.
func force(o: int, kind: int, ships: PackedInt32Array, brood := 0.0) -> float:
	return brood if o == SWARM else worth(kind, ships) * _power(o)


## Was ein System seinem Angreifer entgegensetzt.
func defence(w: World) -> float:
	var fort: float = [0.0, 1500.0, 4200.0, 9000.0][w.levels[Build.FORT]] * (0.4 + 0.6 * w.state) * (1.35 if TALENT.get(w.look, -1) == Build.FORT else 1.0)
	return force(w.owner, kind_of(w), w.ships, w.brood) + fort


func talent(w: World, b: int) -> float:
	return 1.5 if TALENT.get(w.look, -1) == b else 1.0


func yield_of(w: World) -> float:
	return w.rich * (1.0 + 0.55 * w.levels[Build.MINE] * talent(w, Build.MINE)) * w.state


## Einnahmen je Tag vor dem Unterhalt.
func gross(o: int) -> float:
	var s := 0.0
	for w in worlds:
		if w.owner == o:
			s += yield_of(w)
	return s * (1.0 + 0.08 * techs[o][Tech.ECONOMY]) * (1.0 if o == YOU else float(LEVELS[level].income)) + trade_of(o)


func trade_of(o: int) -> float:
	var s := 0.0
	for r: Array in routes:
		if r[0] == o or r[1] == o:
			s += r[3]
	return s


func upkeep(o: int) -> float:
	var s := 0.0
	for w in worlds:
		if w.owner == o:
			s += worth(kinds[o], w.ships)
	for t in trips:
		if t.owner == o:
			s += worth(kinds[o], t.ships)
	return s * KEEP


func net(o: int) -> float:
	return gross(o) - upkeep(o)


func pace(o: int) -> float:
	return PACE * (1.0 + 0.15 * techs[o][Tech.ENGINES])


## Weg durch eigenes Gebiet bis zum Ziel, das auch fremd sein darf. Leer: kein Weg.
func way(o: int, a: int, b: int, trade := false) -> PackedInt32Array:
	var prev := _tree(o, a, trade)[1] as PackedInt32Array
	var out := PackedInt32Array()
	if a != b and prev[b] >= 0:
		var at := b
		while at != a:
			out.append(at)
			at = prev[at]
		out.reverse()
	return out


## Kürzeste Wege von einem System zu allen anderen: [Strecken, Vorgänger].
func _tree(o: int, a: int, trade: bool) -> Array:
	var key := Vector3i(o, a, int(trade))
	if _map.has(key):
		return _map[key]
	var n := worlds.size()
	var dist := PackedFloat32Array()
	var prev := PackedInt32Array()
	var closed := PackedByteArray()
	dist.resize(n)
	dist.fill(INF)
	prev.resize(n)
	prev.fill(-1)
	closed.resize(n)
	dist[a] = 0.0
	var open := PackedInt32Array([a])
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if dist[open[i]] < dist[open[best]]:
				best = i
		var at := open[best]
		open.remove_at(best)
		if closed[at]:
			continue
		closed[at] = 1
		var w := worlds[at]
		if at != a and not _passes(o, w, trade):
			continue
		for x in w.lanes:
			var d := dist[at] + w.pos.distance_to(worlds[x].pos)
			if d < dist[x]:
				dist[x] = d
				prev[x] = at
				open.append(x)
	_map[key] = [dist, prev]
	return _map[key]


func _passes(o: int, w: World, trade: bool) -> bool:
	return w.owner == o or (w.owner >= 0 and w.owner < SWARM and pact(o, w.owner) == Pact.TRADE) or (trade and w.owner == FREE)


func length(from: int, path: PackedInt32Array) -> float:
	var s := 0.0
	var at := from
	for n in path:
		s += worlds[at].pos.distance_to(worlds[n].pos)
		at = n
	return s


## Ort einer Flotte auf der Karte.
func spot(t: Trip) -> Vector2:
	if t.path.is_empty():
		return worlds[t.from].pos
	var a := worlds[t.from].pos
	var b := worlds[t.path[0]].pos
	return a.lerp(b, clampf(t.gone / a.distance_to(b), 0.0, 1.0))


## Chance der einen Seite von 0 bis 1, nur geschätzt.
static func chance(a: float, b: float) -> float:
	if a + b <= 0.0:
		return 0.5
	return clampf(0.5 + (a - b) / (a + b) * 1.9, 0.02, 0.98)


# ------------------------------------------------------------------ Ausbau und Werft

func build_cost(w: World, b: int) -> float:
	return roundf(COST[b] * STEEP[mini(w.levels[b], TOP - 1)] / 10.0) * 10.0


## Was dem Ausbau im Weg steht. Leer: nichts.
func build_lock(w: World, b: int) -> String:
	if w.levels[b] >= TOP:
		return "Höchste Stufe"
	if w.job >= 0:
		return "Hier wird schon gebaut"
	if w.used() >= w.slots:
		return "Kein Bauplatz mehr frei"
	return ""


func build(w: World, b: int) -> bool:
	var c := build_cost(w, b)
	if build_lock(w, b) != "" or ore[w.owner] < c:
		return false
	ore[w.owner] -= c
	w.job = b
	w.job_left = DAYS[w.levels[b]]
	return true


## Reißt eine Stufe wieder ab und gibt Platz und ein Drittel des Erzes zurück.
func raze(w: World, b: int) -> bool:
	if w.levels[b] <= 0 or (w.home == w.owner and w.levels[b] == 1 and b == Build.YARD):
		return false
	w.levels[b] -= 1
	ore[w.owner] += build_cost(w, b) / 3.0
	_stale = true
	return true


func mend_cost(w: World) -> float:
	return ceilf((1.0 - w.state) * (400.0 + 260.0 * w.used()) / 10.0) * 10.0


func mend(w: World) -> bool:
	var c := mend_cost(w)
	if c <= 0.0 or ore[w.owner] < c:
		return false
	ore[w.owner] -= c
	w.state = 1.0
	return true


func best_lab(o: int) -> int:
	var n := 0
	for w in worlds:
		if w.owner == o:
			n = maxi(n, w.levels[Build.LAB])
	return n


## Werftstufe, die ein Schiff braucht.
static func yard_need(i: int) -> int:
	return 1 if i <= 4 else (2 if i <= 7 or i == 10 else 3)


static func lab_need(i: int) -> int:
	return [1, 2, 3][i - 10] if i >= 10 else 0


func ship_lock(w: World, i: int) -> String:
	if w.levels[Build.YARD] < yard_need(i):
		return "Werft %d" % yard_need(i)
	if best_lab(w.owner) < lab_need(i):
		return "Labor %d" % lab_need(i)
	return ""


func ship_days(w: World, i: int) -> float:
	return price(kinds[w.owner], i) / (75.0 * [1.0, 1.0, 2.0, 3.4][w.levels[Build.YARD]] * talent(w, Build.YARD) * (0.4 + 0.6 * w.state))


func order(w: World, i: int) -> bool:
	var c := price(kinds[w.owner], i)
	if ship_lock(w, i) != "" or ore[w.owner] < c or w.yard.size() >= QUEUE:
		return false
	ore[w.owner] -= c
	if w.yard.is_empty():
		w.yard_left = ship_days(w, i)
	w.yard.append(i)
	return true


## Nimmt die letzte Bestellung dieser Art zurück.
func recall(w: World, i: int) -> bool:
	var at := w.yard.rfind(i)
	if at < 0:
		return false
	w.yard.remove_at(at)
	ore[w.owner] += price(kinds[w.owner], i)
	if at == 0 and not w.yard.is_empty():
		w.yard_left = ship_days(w, w.yard[0])
	return true


func tech_cost(o: int, t: int) -> float:
	return roundf(TECH_COST * pow(techs[o][t] + 1.0, 1.5) / 50.0) * 50.0


func lab_power(o: int) -> float:
	var s := 0.0
	for w in worlds:
		if w.owner == o:
			s += w.levels[Build.LAB] * talent(w, Build.LAB) * w.state
	return s


func research(o: int, t: int) -> bool:
	if study[o] >= 0 or techs[o][t] >= TECH_TOP or lab_power(o) <= 0.0 or ore[o] < tech_cost(o, t):
		return false
	ore[o] -= tech_cost(o, t)
	study[o] = t
	study_left[o] = TECH_DAYS * (1.0 + 0.5 * techs[o][t])
	return true


# ------------------------------------------------------------------ Flotten

## Schickt Schiffe eines Systems los. Liefert die Flotte oder null.
func send(w: World, ships: PackedInt32Array, to: int, brood := 0.0) -> Trip:
	var path := way(w.owner, w.id, to)
	if path.is_empty() or (count(ships) == 0 and brood <= 0.0):
		return null
	var t := Trip.new()
	_ids += 1
	t.id = _ids
	t.owner = w.owner
	t.from = w.id
	t.home = w.id
	t.path = path
	t.ships.resize(w.ships.size())
	t.brood = brood
	w.brood -= brood
	for i in ships.size():
		var n := mini(ships[i], w.ships[i])
		w.ships[i] -= n
		t.ships[i] = n
	trips.append(t)
	return t


## Ruft alle Schiffe des Reichs hierher. Liefert, wie viele Flotten aufbrechen.
func gather(to: World) -> int:
	var n := 0
	for w in worlds:
		if w.owner == to.owner and w != to and count(w.ships) > 0 and send(w, w.ships.duplicate(), to.id) != null:
			n += 1
	return n


## Schickt eine Flotte im Flug woandershin. Umkehren geht mitten auf der Route.
func turn(t: Trip, to: int) -> bool:
	if t.path.is_empty():
		return false
	var next := t.path[0]
	var leg := worlds[t.from].pos.distance_to(worlds[next].pos)
	var back := PackedInt32Array() if to == t.from else way(t.owner, t.from, to)
	var ahead := PackedInt32Array() if to == next else way(t.owner, next, to)
	var a := t.gone + length(t.from, back) if to == t.from or not back.is_empty() else INF
	var b := leg - t.gone + length(next, ahead) if to == next or (not ahead.is_empty() and _passes(t.owner, worlds[next], false)) else INF
	if a == INF and b == INF:
		return false
	if b <= a:
		var p := PackedInt32Array([next])
		p.append_array(ahead)
		t.path = p
	else:
		var was := t.from
		t.from = next
		t.gone = leg - t.gone
		var p := PackedInt32Array([was])
		p.append_array(back)
		t.path = p
	return true


func _arrive(t: Trip) -> void:
	var w := worlds[t.path[0]]
	t.gone = 0.0
	if w.owner == t.owner:
		t.from = w.id
		t.home = w.id
		t.path.remove_at(0)
		if t.path.is_empty():
			_moor(t, w)
		return
	if w.owner != FREE and not at_war(t.owner, w.owner):
		if t.path.size() > 1 and _passes(t.owner, w, false):   # Handelspartner lassen einen durch.
			t.from = w.id
			t.path.remove_at(0)
			return
		_home(t)   # Inzwischen herrscht Frieden.
		return
	if t.owner == YOU or w.owner == YOU:
		var c := {"world": w.id, "trip": t.id}
		if clash.is_empty():
			clash = c
		else:
			waiting.append(c)
		return
	fight(t, w)


## Eine Flotte kehrt zum letzten eigenen System um. Gibt es keines mehr, ist sie verloren.
func _home(t: Trip) -> void:
	var goal := t.home if worlds[t.home].owner == t.owner else -1
	if goal < 0:
		var best := INF
		for w in worlds:
			if w.owner == t.owner and w.pos.distance_to(spot(t)) < best:
				best = w.pos.distance_to(spot(t))
				goal = w.id
	if goal < 0:
		trips.erase(t)
		return
	var at := t.path[0] if not t.path.is_empty() else t.from
	var p := way(t.owner, at, goal)
	if p.is_empty():   # Notsprung: direkt nach Hause, wenn der Rückweg abgeschnitten ist
		p = PackedInt32Array([goal])
	if t.from != at and p[0] == t.from:
		t.from = at
		t.path = p
	else:
		t.from = at
		t.path = p
	t.gone = 0.0


func _moor(t: Trip, w: World) -> void:
	for i in t.ships.size():
		w.ships[i] += t.ships[i]
	w.brood += t.brood
	trips.erase(t)


func trip(id: int) -> Trip:
	for t in trips:
		if t.id == id:
			return t
	return null


# ------------------------------------------------------------------ Kampf

## Rechnet einen Kampf aus, ohne ihn zu zeigen. Liefert true, wenn der Angreifer gewinnt.
func fight(t: Trip, w: World) -> bool:
	var a := force(t.owner, kinds[t.owner], t.ships, t.brood) * rng.randf_range(0.86, 1.16)
	var b := defence(w) * rng.randf_range(0.86, 1.16)
	var won_ := a > b
	var left := sqrt(maxf(0.0, 1.0 - pow(minf(a, b) / maxf(1.0, maxf(a, b)), 1.6)))
	if won_:
		settle(t, w, 1, _cut(t.ships, left), PackedInt32Array(), t.brood * left, 0.0)
	else:
		settle(t, w, -1, PackedInt32Array(), _cut(w.ships, left), 0.0, w.brood * left)
	return won_


func _cut(ships: PackedInt32Array, part: float) -> PackedInt32Array:
	var out := ships.duplicate()
	for i in out.size():
		var x := ships[i] * part
		out[i] = int(x) + (1 if rng.randf() < x - int(x) else 0)
	return out


## Trägt das Ergebnis einer Schlacht ein. result: 1 der Angreifer hat das System, -1 er ist geschlagen, 0 er zieht ab.
func settle(t: Trip, w: World, result: int, theirs: PackedInt32Array, ours: PackedInt32Array, brood_a := 0.0, brood_b := 0.0) -> void:
	var was := w.owner
	var size := Catalog.SHIPS.size()
	theirs.resize(size)
	ours.resize(size)
	if was >= 0:
		_sour(t.owner, was, -8.0)
	if result == 1:
		trips.erase(t)
		w.owner = t.owner
		w.ships = theirs
		w.brood = brood_a
		w.job = -1
		w.yard.clear()
		w.state = clampf(w.state - (0.45 if t.owner == SWARM else 0.30), 0.12, 1.0)
		for b in w.levels.size():
			if w.levels[b] > 0 and rng.randf() < (0.6 if t.owner == SWARM or was == SWARM else 0.35):
				w.levels[b] -= 1
		w.war = 12.0
		_changed(w, was)
	elif result == -1:
		trips.erase(t)
		w.ships = ours
		w.brood = brood_b
		w.state = maxf(0.2, w.state - 0.15)
		w.war = 8.0
		if t.owner == YOU:
			tell("Deine Flotte ist bei %s geschlagen" % w.title, w.id, 2)
		elif was == YOU:
			tell("%s hat den Angriff abgewehrt" % w.title, w.id, 1)
	else:
		t.ships = theirs
		t.brood = brood_a
		w.ships = ours
		w.brood = brood_b
		if count(t.ships) == 0 and t.brood <= 0.0:
			trips.erase(t)
		else:
			_home(t)


func _changed(w: World, was: int) -> void:
	_map.clear()
	if w.owner == YOU:
		tell("%s gehört jetzt dir" % w.title, w.id, 1)
	elif was == YOU:
		tell("%s ist an %s gefallen" % [w.title, _the(w.owner)], w.id, 2)
	elif in_view(w):
		tell("%s hat %s eingenommen" % [title_of(w.owner), w.title], w.id, 0)
	if was == SWARM:   # Wer den Schwarm schlägt, gefällt allen anderen.
		for o in 3:
			if o != w.owner and w.owner < SWARM:
				_sour(w.owner, o, 5.0)
	_look()
	_stale = true
	if was >= 0 and number(was) == 0:
		for t in trips.duplicate():
			if t.owner == was:
				trips.erase(t)
		tell("%s: ausgelöscht" % title_of(was), -1, 1 if was != YOU else 2)
	_judge()


static func _low(s: String) -> String:
	return s


func _the(o: int) -> String:
	return "den Schwarm" if o == SWARM else title_of(o)


## Die Schlacht des Spielers ist vorbei, die nächste ist dran.
func done() -> void:
	clash = {}
	while clash.is_empty() and not waiting.is_empty():
		var c: Dictionary = waiting.pop_front()
		var t := trip(c.trip)
		if t == null or t.path.is_empty() or t.path[0] != c.world:
			continue
		var w := worlds[c.world]
		if w.owner == t.owner or (w.owner >= 0 and not at_war(t.owner, w.owner)) or (t.owner != YOU and w.owner != YOU):
			_arrive(t)
		else:
			clash = c


## Einstellungen für das Gefecht um das System aus clash. Kämpft der Spieler gegen den Schwarm, wird daraus eine
## Säuberung oder eine Heimatverteidigung.
func battle() -> Dictionary:
	var t := trip(clash.trip)
	var w := worlds[clash.world]
	var attack := t.owner == YOU
	var foe := w.owner if attack else t.owner
	var mine := t.ships if attack else w.ships
	var tag := {"world": w.id, "attack": attack, "brought": mine.duplicate()}
	var lv := level if foe != FREE else maxi(0, level - 1)
	if foe == SWARM:
		var b := w.brood if attack else t.brood
		var hard := clampi(int(b / 3800.0) + (level + 1) / 2 - 1, 0, 3)
		var cfg := Purge.setting(kinds[YOU], hard, 0, w.dice) if attack else Siege.setting(kinds[YOU], clampi(level, 0, 3), clampi(3 + int(b / 2600.0), 3, 8), 90.0, false, w.dice)
		cfg["galaxy"] = tag
		cfg["mods"] = [_mods(YOU, w, not attack).merged({"ore": 2600.0 + 1300.0 * (0 if attack else w.levels[Build.FORT]), "supply": 60 + _room(mine), "income": 1.5}, true)]
		cfg["fleets"] = [Array(mine)]
		cfg["title"] = "%s: %s" % [w.title, "Säuberung" if attack else "Verteidigung"]
		return cfg
	var theirs := w.ships if attack else t.ships
	var kind := kind_of(w) if attack else kinds[foe]
	var maps := {"gelb": "helion", "rot": "glut", "blau": "frost", "loch": "schlund"}
	var m: String = maps[w.sun] if w.home >= 0 or w.slots >= 7 else ("frost" if w.sun == "blau" else "helion")
	var names: Array = Catalog.CHIEFS[kind]
	return {"map": Catalog.map(m), "layout": w.dice, "seed": rng.randi() % 9999, "warp_in": true, "first_wave": 0.75, "galaxy": tag,
		"fleets": [Array(mine), Array(theirs)], "held": [0.0 if attack else 0.4, (0.25 if foe == FREE else 0.4) if attack else 0.0],
		"mods": [_mods(YOU, w, not attack), _mods(foe, w, attack)], "level": lv, "levels": [lv], "sides": [0, 1],
		"names": ["Du", names[w.id % names.size()]], "factions": [kinds[YOU], kind], "domination": false, "profile": w.id % 3,
		"title": "%s: %s" % [w.title, "Angriff" if attack else "Verteidigung"]}


func _room(ships: PackedInt32Array) -> int:
	var n := 0
	for i in ships.size():
		n += ships[i] * Catalog.SHIPS[i].supply
	return n


func _mods(o: int, w: World, home_side: bool) -> Dictionary:
	var fort := w.levels[Build.FORT] if home_side else 0
	var mine := w.ships if home_side else trip(clash.trip).ships
	var up := 1 + fort
	return {"ore": (500.0 if o == FREE else 1500.0) + 1100.0 * fort, "income": 0.55 if o == FREE else 1.0, "supply": maxi(20, _room(mine) - 20), "levels": PackedInt32Array([up, 1, 1, up, up, 1]),
		"damage": 1.0 if o == FREE else 1.0 + 0.10 * techs[o][Tech.WEAPONS], "hull": 1.0 if o == FREE else 1.0 + 0.10 * techs[o][Tech.ARMOR]}


## Ergebnis eines selbst geschlagenen Gefechts. outcome wie in BattleView, left: Schiffe des Spielers, foes: die des Gegners.
func report(outcome: int, left: PackedInt32Array, foes: PackedInt32Array) -> void:
	var t := trip(clash.get("trip", -1))
	if t == null:
		done()
		return
	var w := worlds[clash.world]
	var attack := t.owner == YOU
	var mine := t.ships if attack else w.ships
	var kept := mine.duplicate()
	left.resize(kept.size())
	foes.resize(kept.size())
	for i in kept.size():   # Nachgebaute Schiffe bleiben zur Hälfte, sonst lohnte es sich, Schlachten auszusitzen.
		kept[i] = mini(left[i], mine[i]) + mini(maxi(0, left[i] - mine[i]) / 2, 3)
	if attack:
		if outcome > 0:
			_loot(w)
			settle(t, w, 1, kept, PackedInt32Array())
		elif outcome == 0:
			settle(t, w, 0, _cut(kept, 0.85), _less(w.ships, foes), 0.0, w.brood * 0.7)
		else:
			settle(t, w, -1, PackedInt32Array(), _less(w.ships, foes), 0.0, w.brood * 0.7)
	elif outcome > 0:
		settle(t, w, -1, PackedInt32Array(), kept)
	else:
		if outcome == 0:
			_flee(w, _cut(kept, 0.85))
		settle(t, w, 1, _less(t.ships, foes), PackedInt32Array(), t.brood * 0.7, 0.0)
	done()


static func _less(had: PackedInt32Array, left: PackedInt32Array) -> PackedInt32Array:
	var out := had.duplicate()
	for i in out.size():
		out[i] = mini(had[i], left[i])
	return out


func _loot(w: World) -> void:
	var gain := roundf((300.0 + 120.0 * w.used() + defence(w) * 0.10) / 10.0) * 10.0
	ore[YOU] += gain
	plunder += gain


# ------------------------------------------------------------------ Testmenü

const RICHES := 999999.0
const GIFT := [30, 30, 25, 15, 15, 10, 6, 4, 2, 2]   ## Schiffe, die gift_fleet() schenkt

## Schaltet eine Regel ab oder wieder an.
func cheat(key: String) -> void:
	cheated = true
	if cheats.has(key):
		cheats.erase(key)
		if key == "erz":
			ore[YOU] = minf(ore[YOU], 2500.0)
		return
	cheats[key] = true
	if key == "erz":
		ore[YOU] = RICHES
	elif key == "sicht":
		_look()


func learn_all() -> void:
	cheated = true
	study[YOU] = -1
	techs[YOU].fill(TECH_TOP)


## Das System gehört ab sofort dem Spieler, wer dort lag, ist weg.
func grab(w: World) -> bool:
	if w.owner == YOU:
		return false
	cheated = true
	var was := w.owner
	w.owner = YOU
	w.ships = _array([])
	w.brood = 0.0
	w.job = -1
	w.yard.clear()
	w.state = 1.0
	_changed(w, was)
	return true


func gift_fleet(w: World) -> bool:
	if w.owner != YOU:
		return false
	cheated = true
	for i in GIFT.size():
		w.ships[i] += GIFT[i]
	return true


## Der Spieler gewinnt die offene Schlacht ohne Verluste.
func win_clash() -> void:
	cheated = true
	var t := trip(clash.trip)
	report(1, (t.ships if t.owner == YOU else worlds[clash.world].ships).duplicate(), PackedInt32Array())


## Der Spieler lässt die Schlacht ausrechnen.
func auto() -> bool:
	var t := trip(clash.trip)
	var w := worlds[clash.world]
	var attack := t.owner == YOU
	if attack and force(YOU, kinds[YOU], t.ships) > defence(w) * 1.3:
		_loot(w)
	var out := fight(t, w)
	done()
	return out == attack


## Der Spieler weicht der Schlacht aus.
func retreat() -> void:
	var t := trip(clash.trip)
	var w := worlds[clash.world]
	if t.owner == YOU:
		_home(t)
	else:
		_flee(w, w.ships)
		w.ships = _array([])
		settle(t, w, 1, t.ships, PackedInt32Array(), t.brood)
	done()


## Die Flotte eines Systems setzt sich ins nächste eigene ab.
func _flee(w: World, ships: PackedInt32Array) -> void:
	for n in w.lanes:
		var to := worlds[n]
		if to.owner == w.owner:
			for i in ships.size():
				to.ships[i] += ships[i]
			return


# ------------------------------------------------------------------ Diplomatie

func _sour(a: int, b: int, by: float) -> void:
	for k: int in [a * 4 + b, b * 4 + a]:
		likes[k] = clampf(likes[k] + by, -100.0, 100.0)


func treat(a: int, b: int, p: int) -> void:
	var was := pact(a, b)
	pacts[a * 4 + b] = p
	pacts[b * 4 + a] = p
	since[a * 4 + b] = day
	since[b * 4 + a] = day
	_map.clear()
	if p == Pact.WAR:
		_sour(a, b, -45.0)
	elif was == Pact.WAR:
		likes[a * 4 + b] = maxf(likes[a * 4 + b], -10.0)
		likes[b * 4 + a] = maxf(likes[b * 4 + a], -10.0)
	offers = offers.filter(func(o: Array) -> bool: return o[0] != a and o[0] != b)
	if p != Pact.WAR:   # Wer schon unterwegs war, kehrt um.
		for t in trips.duplicate():
			var goal: int = worlds[t.path[-1]].owner if not t.path.is_empty() else t.owner
			if (t.owner == a and goal == b) or (t.owner == b and goal == a):
				turn(t, t.home) if worlds[t.home].owner == t.owner else _home(t)
	_stale = true
	if p == Pact.TRADE:
		_look()
	if a == YOU or b == YOU:
		var o := b if a == YOU else a
		tell(["Krieg mit %s", "Frieden mit %s", "Handelsvertrag mit %s"][p] % title_of(o), -1, 2 if p == Pact.WAR else 1)
	elif met[a] and met[b]:
		tell(["%s und %s führen Krieg", "%s und %s haben Frieden geschlossen", "%s und %s treiben Handel"][p] % [title_of(a), title_of(b)], -1, 0)


## Geht die Fraktion o auf diesen Vertrag ein? Leer: ja, sonst der Grund dagegen.
func refuses(o: int, p: int) -> String:
	if p == Pact.TRADE:
		if pact(YOU, o) == Pact.WAR:
			return "Zuerst müsst ihr Frieden schließen"
		if like(YOU, o) < 10.0:
			return "Sie trauen dir noch nicht. Ein Geschenk hilft"
	elif p == Pact.PEACE:
		if day - since[o] < 25.0:
			return "Der Krieg hat gerade erst begonnen"
		if like(YOU, o) < -35.0 and might(o) > might(YOU) * 0.8:
			return "Sie glauben, dass sie gewinnen. Schwäche sie oder schick ein Geschenk"
	return ""


func gift(o: int, much: float) -> bool:
	if ore[YOU] < much:
		return false
	ore[YOU] -= much
	ore[o] += much
	_sour(YOU, o, clampf(much / (60.0 + number(o) * 12.0), 2.0, 30.0))
	return true


## Gesamte Kampfkraft.
func might(o: int) -> float:
	var s := 0.0
	for w in worlds:
		if w.owner == o:
			s += force(o, kinds[o], w.ships, w.brood)
	for t in trips:
		if t.owner == o:
			s += force(o, kinds[o], t.ships, t.brood)
	return s


## Handelswege: Jeder Hafen fährt zum lohnendsten anderen, den er durch sichere Systeme erreicht.
func _trade() -> void:
	_stale = false
	routes.clear()
	var ports: Array[World] = []
	for w in worlds:
		if w.owner >= 0 and w.owner < SWARM and w.levels[Build.PORT] > 0:
			ports.append(w)
	var taken := {}
	for a in ports:
		var best := 0.0
		var pick: Array = []
		for b in ports:
			if a == b or taken.has(Vector2i(b.id, a.id)) or (a.owner != b.owner and pact(a.owner, b.owner) != Pact.TRADE):
				continue
			var far: float = _tree(a.owner, a.id, true)[0][b.id]
			if far == INF:
				continue
			var gain := TRIBUTE * sqrt(far / 250.0) * (a.levels[Build.PORT] * talent(a, Build.PORT) + b.levels[Build.PORT] * talent(b, Build.PORT)) * 0.5 * (1.5 if a.owner != b.owner else 1.0)
			if gain > best:
				best = gain
				var line := PackedInt32Array([a.id])
				line.append_array(way(a.owner, a.id, b.id, true))
				pick = [a.owner, b.owner, line, best]
		if not pick.is_empty():
			taken[Vector2i(a.id, pick[2][-1])] = true
			routes.append(pick)


# ------------------------------------------------------------------ Zeit

func tell(s: String, w := -1, mood := 0) -> void:
	news.append([day, s, w, mood])


## Was der Spieler jetzt zum ersten Mal sieht.
func _look() -> void:
	for w in worlds:
		if not w.seen and in_view(w):
			w.seen = true
			if w.owner > 0 and met[w.owner] == 0:
				met[w.owner] = 1
				tell("Kontakt: %s" % ("Der Schwarm ist bei %s" % w.title if w.owner == SWARM else "%s bei %s" % [title_of(w.owner), w.title]), w.id, 2 if w.owner == SWARM else 0)
		elif w.owner > 0 and met[w.owner] == 0 and in_view(w):
			met[w.owner] = 1
			tell("Kontakt: %s bei %s" % [title_of(w.owner), w.title], w.id, 0)


func _judge() -> void:
	if won != 0:
		return
	if number(YOU) == 0:
		won = -1
	elif number(YOU) >= GOAL:
		won = 1
	elif number(SWARM) == 0 and [1, 2].all(func(o: int) -> bool: return number(o) == 0 or pact(YOU, o) == Pact.TRADE):
		won = 1


func step(dt: float) -> void:
	if not clash.is_empty() or won < 0:
		return
	day += dt
	if cheats.has("erz"):
		ore[YOU] = maxf(ore[YOU], RICHES)
	if cheats.has("bau"):
		study_left[YOU] = 0.0
	for o in 3:
		if number(o) > 0:
			ore[o] = maxf(0.0, ore[o] + net(o) * dt) if ore[o] + net(o) * dt > 0.0 else 0.0
			if ore[o] <= 0.0 and net(o) < 0.0:
				_desert(o, dt)
		if study[o] >= 0:
			study_left[o] -= dt * (0.4 + 0.6 * lab_power(o)) if lab_power(o) > 0.0 else 0.0
			if study_left[o] <= 0.0:
				techs[o][study[o]] += 1
				if o == YOU:
					tell("%s Stufe %d erforscht" % [["Waffentechnik", "Panzerung", "Antriebe", "Wirtschaft"][study[o]], techs[o][study[o]]], -1, 1)
				study[o] = -1
	for w in worlds:
		_grow(w, dt)
	for t in trips.duplicate():
		if not trips.has(t) or t.path.is_empty():
			continue
		if clash.get("trip", -1) == t.id or waiting.any(func(c: Dictionary) -> bool: return c.trip == t.id):
			continue
		t.gone += pace(t.owner) * dt
		if t.gone >= worlds[t.from].pos.distance_to(worlds[t.path[0]].pos):
			_arrive(t)
	offers = offers.filter(func(o: Array) -> bool: return o[2] > day)
	if _stale:
		_trade()
	if day >= _next_world:   # Beziehungen und Handel einmal in zehn Tagen
		_next_world = day + 10.0
		_mood()
		_look()
		_stale = true
		_judge()
	if auto_build and day >= _next_ai[0]:
		_next_ai[0] = day + 2.0
		_improve(0, owned(0))
	for o in range(1, 4):
		if day >= _next_ai[o]:
			_next_ai[o] = day + (3.0 if o < SWARM else 7.0)
			if number(o) > 0:
				if o == SWARM:
					_swarm()
				else:
					_think(o)


## Wer seine Flotte nicht bezahlen kann, verliert nach und nach Schiffe.
func _desert(o: int, dt: float) -> void:
	if rng.randf() > dt * 0.25:
		return
	for w in worlds:
		if w.owner == o and count(w.ships) > 0:
			for i in w.ships.size():
				if w.ships[i] > 0:
					w.ships[i] -= 1
					if o == YOU:
						tell("Kein Erz für den Unterhalt: Ein Schiff verlässt %s" % w.title, w.id, 2)
					return


func _grow(w: World, dt: float) -> void:
	w.war = maxf(0.0, w.war - dt)
	if w.owner == SWARM:
		var most := 2600.0 + w.used() * 200.0 + (9000.0 if w.home == SWARM else 0.0) + day * 30.0
		w.brood = minf(most, w.brood + (13.0 + day * 0.05 + (26.0 if w.home == SWARM else 0.0)) * float(LEVELS[level].brood) * dt)
		w.state = maxf(0.12, w.state - 0.002 * dt)
		return
	if w.war <= 0.0:
		w.state = minf(1.0, w.state + HEAL * dt)
	if w.owner == FREE:
		return
	var now := w.owner == YOU and cheats.has("bau")
	if w.job >= 0:
		w.job_left = 0.0 if now else w.job_left - dt
		if w.job_left <= 0.0:
			w.levels[w.job] += 1
			if w.owner == YOU:
				tell("%s: %s Stufe %d fertig" % [w.title, ["Bergwerk", "Werft", "Festung", "Handelshafen", "Labor"][w.job], w.levels[w.job]], w.id, 1)
			var was := w.job
			w.job = -1
			if was == Build.PORT:
				_stale = true
	if not w.yard.is_empty() and w.levels[Build.YARD] > 0:
		w.yard_left = -INF if now else w.yard_left - dt
		while w.yard_left <= 0.0 and not w.yard.is_empty():
			w.ships[w.yard[0]] += 1
			w.yard.remove_at(0)
			if w.yard.is_empty():
				if w.owner == YOU:
					tell("Werft %s: alle Schiffe fertig" % w.title, w.id, 1)
			else:
				w.yard_left += ship_days(w, w.yard[0])


## Beziehungen verschieben sich: Handel verbindet, gemeinsame Grenzen reiben.
func _mood() -> void:
	for a in 3:
		for b in range(a + 1, 3):
			if number(a) == 0 or number(b) == 0:
				continue
			var d := rng.randf_range(-1.0, 1.0)
			var border := 0
			for w in worlds:
				if w.owner == a:
					for n in w.lanes:
						border += 1 if worlds[n].owner == b else 0
			d -= minf(border, 5) * 0.7 * float(LEVELS[level].nerve)
			match pact(a, b):
				Pact.TRADE:
					d += 4.0
				Pact.PEACE:
					if border > 0 and (_full(a) or _full(b)):   # Ohne freie Nachbarn wächst man nur noch auf Kosten anderer.
						d -= 3.0 * float(LEVELS[level].nerve)
					else:
						d += 0.6
			if number(SWARM) > 12:   # Vor dem Schwarm rücken alle zusammen.
				d += 2.0
			for o: int in [a, b]:   # Wer zu groß wird, macht Angst.
				d -= maxf(0.0, number(o) - 20) * 0.35
			var x := might(a)
			var y := might(b)
			if border > 0 and maxf(x, y) > 1.8 * minf(x, y):   # Der Starke wittert leichte Beute.
				d -= (2.2 if maxf(x, y) < 2.5 * minf(x, y) else 3.4) * float(LEVELS[level].nerve)
			_sour(a, b, d)


## Hat eine Fraktion keine freien Systeme mehr nebenan?
func _full(o: int) -> bool:
	if o == YOU:
		return false
	for w in worlds:
		if w.owner == o:
			for n in w.lanes:
				if worlds[n].owner == FREE or worlds[n].owner == SWARM:
					return false
	return true


# ------------------------------------------------------------------ Gegner

func _think(o: int) -> void:
	var mine := owned(o)
	_spend(o, mine)
	_treaties(o)
	_march(o, mine)


func _spend(o: int, mine: Array[World]) -> void:
	if study[o] < 0 and lab_power(o) > 0.0 and ore[o] > 900.0:
		var t := rng.randi() % 4
		if techs[o][t] < TECH_TOP and ore[o] > tech_cost(o, t) * 1.3:
			research(o, t)
	var income := gross(o)
	var army := upkeep(o)
	# Erst Wirtschaft, dann Schiffe: Der Unterhalt soll gut die Hälfte der Einnahmen kosten, im Krieg mehr.
	var war := range(3).any(func(x: int) -> bool: return x != o and at_war(o, x))
	var want := (0.80 if war else 0.62) + clampf((ore[o] - 3000.0) / 20000.0, 0.0, 0.25)
	if army > income * 0.3 or ore[o] > 2500.0:
		_improve(o, mine)
	if army < income * want:
		var yards := mine.filter(func(w: World) -> bool: return w.levels[Build.YARD] > 0 and w.yard.size() < 6)
		yards.sort_custom(func(a: World, b: World) -> bool: return a.levels[Build.YARD] > b.levels[Build.YARD])
		for w: World in yards:
			for attempt in 3 + mini(5, int(ore[o] / 4000.0)):
				var list := range(13).filter(func(i: int) -> bool: return ship_lock(w, i) == "")
				var i: int = list[rng.randi() % list.size()]
				if i < 3 and w.levels[Build.YARD] > 1 and rng.randf() < 0.5:
					i = list[-1 - rng.randi() % mini(3, list.size())]
				if ore[o] > price(kinds[o], i) * 1.15:
					order(w, i)


## Baut dort aus, wo es sich gerade am meisten lohnt. Macht auch der Auto-Bau des Spielers.
func _improve(o: int, mine: Array[World]) -> void:
	var busy := 0
	for w in mine:
		busy += 1 if w.job >= 0 else 0
	if busy >= 1 + mine.size() / 3:
		return
	var best: World = null
	var kind := -1
	var score := 0.0
	for w in mine:
		if w.state < 0.75 and ore[o] > mend_cost(w) * 2.0:
			mend(w)
		var edge := w.lanes.has(-1) or Array(w.lanes).any(func(n: int) -> bool: return worlds[n].owner != o)
		for b in 5:
			if build_lock(w, b) != "":
				continue
			var s: float = [1.5 * w.rich / 14.0, 1.0 if w.levels[Build.YARD] > 0 else (0.25 if mine.size() > 4 else 0.0), 0.7 if edge else 0.05, 0.9, 0.7][b] * talent(w, b) / STEEP[w.levels[b]] / COST[b] * 500.0 * rng.randf_range(0.7, 1.3)
			if s > score:
				score = s
				best = w
				kind = b
	if best != null and ore[o] >= build_cost(best, kind):
		build(best, kind)


func _treaties(o: int) -> void:
	for x in 3:
		if x == o or number(x) == 0 or (x == YOU and met[o] == 0):
			continue
		var l := like(o, x)
		var age := day - since[o * 4 + x]
		match pact(o, x):
			Pact.WAR:
				if age > 45.0 and (l > -30.0 or might(o) < might(x) * 0.7) and rng.randf() < 0.06:
					_offer(o, x, Pact.PEACE, 0.0)
				else:
					_sour(o, x, 0.25)
			Pact.PEACE:
				if l > 22.0 and rng.randf() < 0.05:
					_offer(o, x, Pact.TRADE, 0.0)
				elif l < -30.0 and age > 60.0 and might(o) > might(x) * (1.1 / float(LEVELS[level].nerve)) and rng.randf() < 0.09:
					treat(o, x, Pact.WAR)
			Pact.TRADE:
				if l < -15.0 and age > 60.0:
					treat(o, x, Pact.PEACE)


func _offer(o: int, x: int, p: int, much: float) -> void:
	if x == YOU:
		if not offers.any(func(a: Array) -> bool: return a[0] == o):
			offers.append([o, p, day + 30.0, much])
			tell("%s bietet %s an" % [title_of(o), "Frieden" if p == Pact.PEACE else "einen Handelsvertrag"], -1, 1)
	elif rng.randf() < 0.6:
		treat(o, x, p)


## Größte Flotte an der Grenze sucht ein Ziel, das sie sicher schlägt. Was im Hinterland liegt, rückt nach vorn.
func _march(o: int, mine: Array[World]) -> void:
	var nerve: float = LEVELS[level].nerve
	var under := {}
	for t in trips:
		if t.owner == o and not t.path.is_empty():
			under[t.path[-1]] = true
	var best := 0.0
	var from: World = null
	var goal: World = null
	for w in mine:
		var have := force(o, kinds[o], w.ships)
		if have < 700.0 or w.war > 0.0 and w.war > 6.0:
			continue
		for n in w.lanes:
			var to := worlds[n]
			if to.owner == o or under.has(n) or (to.owner != FREE and not at_war(o, to.owner)):
				continue
			var need := defence(to) * (1.7 - 0.25 * nerve)
			if have < need:
				continue
			var s := (to.rich + 6.0 * to.used() + (40.0 if to.home >= 0 else 0.0) + 10.0) / (need + 600.0) * rng.randf_range(0.7, 1.3)
			if to.owner >= 0 and to.owner < SWARM:
				s *= 1.5
			if s > best:
				best = s
				from = w
				goal = to
	if from != null:
		var part := clampf(defence(goal) * 2.3 / force(o, kinds[o], from.ships), 0.55, 1.0)
		var take := from.ships.duplicate()
		if part < 0.9:
			for i in take.size():
				take[i] = ceili(take[i] * part)
		send(from, take, goal.id)
		return
	# Truppen sammeln: am Grenzsystem, dem am meisten bevorsteht.
	var front: World = null
	var most := -INF
	for w in mine:
		var s := 0.0
		for n in w.lanes:
			var to := worlds[n]
			if to.owner == o:
				continue
			if to.owner == FREE or at_war(o, to.owner):
				s += 1.0 + (2.0 if to.owner >= 0 else 0.0)
		if s > 0.0:
			s += worth(kinds[o], w.ships) / 2500.0
			if s > most:
				most = s
				front = w
	if front == null:
		return
	for w in mine:
		if w == front or w.war > 0.0 or count(w.ships) == 0:
			continue
		var take := w.ships.duplicate()
		var edge := false
		for n in w.lanes:
			edge = edge or (worlds[n].owner >= 0 and at_war(o, worlds[n].owner) and worlds[n].owner != o)
		if edge:   # An der Kriegsgrenze bleibt die Hälfte da.
			for i in take.size():
				take[i] /= 2
		if worth(kinds[o], take) > 1300.0:
			send(w, take, front.id)


## Der Schwarm schickt Sporenflüge in Nachbarsysteme, die schwach genug sind.
func _swarm() -> void:
	var mine := owned(SWARM)
	var nerve: float = LEVELS[level].nerve
	for w in mine:
		if w.brood < 1500.0 or rng.randf() > 0.30 * nerve:
			continue
		var goal: World = null
		var best := 0.0
		for n in w.lanes:
			var to := worlds[n]
			if to.owner == SWARM:
				if to.brood < w.brood * 0.4 and rng.randf() < 0.3:
					send(w, PackedInt32Array(), n, w.brood * 0.3)
					break
				continue
			var need := defence(to) * 1.15
			if w.brood * 0.8 < need:
				continue
			var s := rng.randf_range(0.6, 1.4) / (need + 500.0)
			if s > best:
				best = s
				goal = to
		if goal != null and day > 45.0:
			send(w, PackedInt32Array(), goal.id, w.brood * 0.8)
			if goal.owner == YOU:
				tell("Sporenflug auf %s" % goal.title, goal.id, 2)
			return


# ------------------------------------------------------------------ Speichern

const FILE := "user://galaxis.bin"
const FORMAT := 1

static func _vars(o: Object) -> PackedStringArray:
	var out := PackedStringArray()
	for p in o.get_script().get_script_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not p.name in ["rng", "worlds", "trips", "_map", "_stale", "news"]:
			out.append(p.name)
	return out


static func _pack(o: Object) -> Dictionary:
	var d := {}
	for n in _vars(o):
		d[n] = o.get(n)
	return d


static func _fill(o: Object, d: Dictionary) -> void:
	for n in _vars(o):
		if d.has(n):
			var have: Variant = o.get(n)
			if have is Array:
				have.assign(d[n])
			else:
				o.set(n, d[n])


func pack() -> Dictionary:
	var d := _pack(self)
	d["format"] = FORMAT
	d["dice"] = [rng.seed, rng.state]
	d["worlds"] = worlds.map(_pack)
	d["trips"] = trips.map(_pack)
	return d


static func unpack(d: Dictionary) -> Galaxy:
	if d.get("format", 0) != FORMAT:
		return null
	var g := Galaxy.new()
	_fill(g, d)
	g.rng.seed = d.dice[0]
	g.rng.state = d.dice[1]
	for x: Dictionary in d.worlds:
		var w := World.new()
		_fill(w, x)
		g.worlds.append(w)
	for x: Dictionary in d.trips:
		var t := Trip.new()
		_fill(t, x)
		g.trips.append(t)
	return g


func save() -> void:
	var f := FileAccess.open(FILE + ".neu", FileAccess.WRITE)
	if f == null:
		push_warning("Galaxis nicht gespeichert: %d" % FileAccess.get_open_error())
		return
	f.store_var(pack())
	f.close()
	DirAccess.rename_absolute(FILE + ".neu", FILE)


static func load_saved() -> Galaxy:
	if not FileAccess.file_exists(FILE):
		return null
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f == null:
		return null
	var d: Variant = f.get_var()
	return unpack(d) if d is Dictionary else null


static func clear() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)
