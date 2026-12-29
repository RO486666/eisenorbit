class_name StarSystem
extends RefCounted
## Geometrie eines Sonnensystems: Umlaufbahnen, Planetenplätze, Hyperraumrouten und
## Einflussgebiete. Jede Heimatwelt bekommt denselben Ausschnitt, reihum um die Mitte gedreht,
## damit alle dasselbe vorfinden. Bei zweien liegen sich Platz c und Platz n-1-c gegenüber.

const STEPS := 96             ## Winkelschritte der Gebietsgrenzen
const TILE := 110.0
const EDGE := Vector2(1080, 960)   ## Abstand der äußersten Bahn vom Rand
## Größte Ausdehnung eines Gebiets. Dazwischen liegt leerer Raum.
const GRIP := 860.0
const GRIP_HOME := 1080.0

const HEAT := 50.0           ## so nah kommt kein Schiff an die Sonne heran, gemessen von Bug oder Heck

var size := Vector2.ZERO
var center := Vector2.ZERO
var suns: Array = []                      ## [Ort, Radius]
var tracks := PackedVector2Array()        ## Halbachsen der Umlaufbahn jedes Planetenpaars
var belt := Vector2.ZERO                  ## Halbachsen des Asteroidengürtels
var spots := PackedVector2Array()
var lanes: Array[PackedInt32Array] = []   ## Nachbarn jedes Planeten über Hyperraumrouten
var reach: Array[PackedFloat32Array] = [] ## Gebietsgröße je Planet und Richtung
var shapes: Array[PackedVector2Array] = [] ## dieselben Gebiete als Umriss
var homes := PackedInt32Array()           ## Plätze der Heimatwelten, reihum im Uhrzeigersinn
var fold := 2                             ## So oft wiederholt sich das System um die Mitte.
var front := 0.0                          ## Heimatverteidigung: Von dort kommt der Schwarm.
var _squash := 1.0                        ## Höhe der Bahnen im Verhältnis zur Breite
var _tiles := PackedInt32Array()
var _cols := 0
var _rows := 0


func _init(m: MapDef = null, rng: RandomNumberGenerator = null) -> void:
	if m == null:   # kommt gleich vom Gastgeber
		return
	size = m.extent
	center = size * 0.5
	if m.lone > 0:
		_lonely(m, rng)
		_chart()
		return
	fold = maxi(2, m.homes)
	if m.twin and fold > 2:   # Zwei Sonnen eng beieinander in der Mitte
		var off := Vector2(m.sun_size * 1.15, 0)
		suns = [[center - off, m.sun_size], [center + off, m.sun_size]]
	elif m.twin:
		var off := Vector2(m.sun_size * 0.35, m.sun_size * 1.9)
		suns = [[center - off, m.sun_size], [center + off, m.sun_size]]
	else:
		suns = [[center, m.sun_size]]
	# Planeten auf die Bahnen verteilen, manchmal rückt ein Paar eine Bahn nach innen.
	var rings := m.rings.duplicate()
	var n := rings.size()
	if fold == 2 and n > 1 and rings[n - 1] >= 6 and rng.randf() < 0.45:
		rings[n - 1] -= 2
		rings[n - 2] += 2
	# Zu viert liegen die Heimatwelten in den Ecken, da dürfen die Bahnen weiter hinaus.
	var outer := center - (EDGE if fold != 4 else EDGE * 0.66)
	var inner := Vector2(maxf(outer.x * 0.40, m.sun_size + 900.0), maxf(outer.y * 0.48, m.sun_size + 620.0))
	if m.twin and fold == 2:
		inner.y = maxf(inner.y, m.sun_size * 2.9 + 420.0)
	if fold > 2:   # Alle Bahnen gleich geformt, sonst passen die gedrehten Ausschnitte nicht aufeinander.
		_squash = outer.y / outer.x
		inner = outer * maxf(0.42, (m.sun_size * (2.2 if m.twin else 1.0) + 760.0) / outer.y)
	var orbits := PackedVector2Array()
	for i in n:
		orbits.append(outer if i == n - 1 else inner.lerp(outer, i / float(n - 1)))
	belt = orbits[n - 1].lerp(orbits[n - 2], 0.5) if n > 1 else outer * 0.6
	var half := PackedVector2Array()   # ein Ausschnitt, die anderen sind gedreht
	for i in range(n - 1, -1, -1):
		half.append_array(_ring(orbits[i], rings[i], i == n - 1, half, rng))
	if fold == 2:
		for p in half:
			spots.append(center + p)
		if m.twin:
			spots.append(center)
		for i in range(half.size() - 1, -1, -1):
			spots.append(center - half[i])
		homes = PackedInt32Array([0, spots.size() - 1])
	else:
		for k in fold:
			homes.append(spots.size())
			for p in half:
				spots.append(center + _spin(p, k))
	_chart()


func _chart() -> void:
	_route()
	_spread()
	for c in spots.size():
		shapes.append(outline(c))
	_cols = ceili(size.x / TILE)
	_rows = ceili(size.y / TILE)
	for y in _rows:
		for x in _cols:
			_tiles.append(_nearest(Vector2((x + 0.5) * TILE, (y + 0.5) * TILE)))


## Heimatverteidigung: eine Heimatwelt, die Sonne daneben und bis zu zwei weitere Planeten.
## Zum Schwarm hin bleibt viel leerer Raum.
func _lonely(m: MapDef, rng: RandomNumberGenerator) -> void:
	fold = 1
	front = (0.0 if rng.randf() < 0.5 else PI) + rng.randf_range(-0.22, 0.22)
	var ahead := Vector2.from_angle(front)
	var at := center - Vector2(ahead.x, 0.0).normalized() * size.x * (rng.randf_range(0.17, 0.22) if m.lone == 1 else rng.randf_range(0.02, 0.08))
	at.y += rng.randf_range(-0.1, 0.1) * size.y
	homes = PackedInt32Array([0, 0])
	spots = PackedVector2Array([at])
	var room := Rect2(Vector2(1300, 1300), size - Vector2(2600, 2600))
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var sun := at
	for attempt in 200:   # schräg hinter der Heimatwelt, damit der Weg des Schwarms frei ist
		sun = at + Vector2.from_angle(front + side * rng.randf_range(1.5, 2.6)) * rng.randf_range(2500.0, 3300.0)
		if room.has_point(sun):
			break
		if attempt % 20 == 19:
			side = -side
	suns = [[sun.clamp(room.position, room.end), m.sun_size]]
	belt = size * Vector2(0.38, 0.36)
	for k in rng.randi_range(0, 2):
		for attempt in 120:
			var p := at + Vector2.from_angle(front + rng.randf_range(-2.4, 2.4)) * rng.randf_range(2700.0, 4600.0)
			var ok := room.grow(-200.0).has_point(p) and p.distance_to(suns[0][0]) > m.sun_size + 1600.0
			for q in spots:
				ok = ok and p.distance_to(q) > 2500.0
			if ok:
				spots.append(p)
				break


## Dreht einen Ort (von der Mitte aus gesehen) um k Ausschnitte weiter.
func _spin(p: Vector2, k: int) -> Vector2:
	if k == 0:
		return p
	if fold == 2:
		return -p
	var q := Vector2(p.x, p.y / _squash).rotated(k * TAU / fold)
	return Vector2(q.x, q.y * _squash)


## Derselbe Ort in jedem Ausschnitt.
func images(p: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([p])
	for k in range(1, fold):
		out.append(size - p if fold == 2 else center + _spin(p - center, k))
	return out


## Abstand eines Ortes zu seinem nächsten Gegenstück.
func apart(p: Vector2) -> float:
	var d := INF
	for q in images(p).slice(1):
		d = minf(d, p.distance_to(q))
	return d


## Derselbe Platz in jedem Ausschnitt.
func twins(c: int) -> PackedInt32Array:
	var n := spots.size()
	if fold == 2:
		return PackedInt32Array([c] if c == n - 1 - c else [c, n - 1 - c])
	var out := PackedInt32Array()
	for k in fold:
		out.append((c + k * n / fold) % n)
	return out


## Zufällig, aber nicht zu eng verteilte Plätze auf einer Umlaufbahn. Der erste Wurf mit genug
## Abstand gilt, sonst der luftigste.
func _ring(axes: Vector2, count: int, first_ring: bool, have: PackedVector2Array, rng: RandomNumberGenerator) -> PackedVector2Array:
	var way := PackedFloat32Array([0.0])
	var last := Vector2(-axes.x, 0)
	for k in range(1, 361):
		var p := _on(axes, k / 360.0)
		way.append(way[-1] + p.distance_to(last))
		last = p
	var best := PackedVector2Array()
	var lines := PackedVector2Array()
	var bs := -1.0
	var enough := clampf(way[-1] / count * 0.74, 1650.0, 2300.0)
	for attempt in 140:
		# Auch die Heimatwelten liegen mal weiter oben, mal weiter unten.
		var turn := rng.randf_range(-0.075, 0.075) * 2.0 / fold if first_ring else rng.randf() / count
		if fold == 4 and first_ring:
			turn += 0.125   # Vier Heimatwelten liegen in den Ecken.
		var out := PackedVector2Array()
		var axis := PackedVector2Array()
		var worst := INF
		for i in count / fold:
			var first := first_ring and i == 0
			var f := turn + i / float(count) + (0.0 if first else rng.randf_range(-0.26, 0.26) / count)
			var k := way.bsearch(fposmod(f, 1.0) * way[-1])
			var far := 1.0 if first else (rng.randf_range(0.84, 1.03) if first_ring else rng.randf_range(0.86, 1.14))
			var p := _on(axes, k / 360.0) * far
			for q in have + out:
				for w in fold:
					worst = minf(worst, p.distance_to(_spin(q, w)))
			for s: Array in suns:
				worst = minf(worst, p.distance_to(s[0] - center) - s[1] + 700.0)
			for w in range(1, fold):
				worst = minf(worst, p.distance_to(_spin(p, w)))
			out.append(p)
			axis.append(axes * far)
		if worst > bs:
			bs = worst
			best = out
			lines = axis
		if bs > enough:
			break
	tracks.append_array(lines)
	return best


## Punkt auf der Ellipse, 0 liegt links bei der blauen Heimatwelt.
static func _on(axes: Vector2, f: float) -> Vector2:
	return Vector2(-cos(f * TAU) * axes.x, -sin(f * TAU) * axes.y)


## Hyperraumrouten: Zwei Planeten sind verbunden, wenn kein dritter dazwischen liegt
## und die Sonne nicht im Weg steht (Gabriel-Graph).
func _route() -> void:
	var n := spots.size()
	for i in n:
		lanes.append(PackedInt32Array())
	for i in n:
		for j in range(i + 1, n):
			if _clear(i, j) and _fair(i, j):
				_join(i, j)
	# Notfalls die kürzeste Brücke, damit alles von überall erreichbar ist.
	while true:
		var open := PackedInt32Array([0])
		var done := {0: true}
		while not open.is_empty():
			var c := open[-1]
			open.remove_at(open.size() - 1)
			for o in lanes[c]:
				if not done.has(o):
					done[o] = true
					open.append(o)
		if done.size() == n:
			return
		var a := -1
		var b := -1
		var bd := INF
		for i: int in done:
			for j in n:
				if not done.has(j) and spots[i].distance_to(spots[j]) < bd:
					bd = spots[i].distance_to(spots[j])
					a = i
					b = j
		var from := twins(a)
		var to := twins(b)
		for k in fold:
			if not lanes[from[k % from.size()]].has(to[k % to.size()]):
				_join(from[k % from.size()], to[k % to.size()])


## Bei mehr als zwei Heimatwelten sind die gedrehten Ausschnitte leicht verzerrt. Eine Route gibt
## es nur, wenn sie in jedem frei ist, sonst hätte jemand einen Weg mehr.
func _fair(i: int, j: int) -> bool:
	if fold == 2:
		return true
	var a := twins(i)
	var b := twins(j)
	for k in range(1, fold):
		if not _clear(a[k], b[k]):
			return false
	return true


func _join(a: int, b: int) -> void:
	lanes[a].append(b)
	lanes[b].append(a)


func _clear(i: int, j: int) -> bool:
	var a := spots[i]
	var b := spots[j]
	var mid := (a + b) * 0.5
	var r2 := a.distance_squared_to(b) * 0.25
	for k in spots.size():
		if k != i and k != j and spots[k].distance_squared_to(mid) < r2 * 0.96:
			return false
	for s: Array in suns:
		if Geometry2D.get_closest_point_to_segment(s[0], a, b).distance_to(s[0]) < s[1] + 40.0:
			return false
	return true


## Einflussgebiete: bis zur Mitte zum Nachbarn, mit runden Ecken und einem Spalt dazwischen.
func _spread() -> void:
	const P := 7.0
	for i in spots.size():
		var r := PackedFloat32Array()
		var c := spots[i]
		var most := GRIP_HOME if homes.has(i) else GRIP
		for k in STEPS:
			var u := Vector2.from_angle(k * TAU / STEPS)
			var s := pow(most, -P)
			for j in spots.size():
				var d := spots[j] - c
				var along := d.dot(u)
				if j != i and along > 1.0:
					s += pow(d.length_squared() * 0.5 / along, -P)
			for sun: Array in suns:   # Gebiete enden vor der Sonne
				var d: Vector2 = sun[0] - c
				var along := d.dot(u)
				var miss: float = absf(d.cross(u))
				var hot: float = sun[1] + 70.0
				if along > 0.0 and miss < hot:
					s += pow(maxf(60.0, along - sqrt(hot * hot - miss * miss)), -P)
			var wall := minf(((size.x - 40.0 if u.x > 0 else 40.0) - c.x) / u.x if absf(u.x) > 0.001 else INF,
				((size.y - 40.0 if u.y > 0 else 40.0) - c.y) / u.y if absf(u.y) > 0.001 else INF)
			s += pow(wall, -P)
			r.append(pow(s, -1.0 / P))
		reach.append(r)


func _nearest(p: Vector2) -> int:
	var best := 0
	var bd := INF
	for i in spots.size():
		var d := spots[i].distance_squared_to(p)
		if d < bd:
			bd = d
			best = i
	return best


## Nächster Planet, über ein grobes Raster nachgeschlagen.
func cell_at(p: Vector2) -> int:
	return _tiles[clampi(int(p.x / TILE), 0, _cols - 1) + clampi(int(p.y / TILE), 0, _rows - 1) * _cols]


## Liegt der Punkt im Einflussgebiet dieses Planeten?
func inside(c: int, p: Vector2) -> bool:
	var d := p - spots[c]
	return d.length() < reach[c][int(fposmod(d.angle(), TAU) / TAU * STEPS) % STEPS]


func outline(c: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in STEPS:
		out.append(spots[c] + Vector2.from_angle(k * TAU / STEPS) * reach[c][k])
	return out


## Umweg um die Sonne: liefert das Ziel oder einen Punkt seitlich an ihr vorbei.
func around(p: Vector2, dest: Vector2, pad := 0.0) -> Vector2:
	for s: Array in suns:
		var c: Vector2 = s[0]
		var r: float = s[1] + HEAT + 40.0 + pad
		var from := p - c
		if from.length_squared() < r * r:
			return c + (from.normalized() if from != Vector2.ZERO else Vector2.UP) * (r + 160.0) + (dest - p).limit_length(120.0)
		var d := dest - p
		var t := -from.dot(d) / maxf(d.length_squared(), 1.0)
		if t <= 0.0 or t >= 1.0:
			continue
		var near := from + d * t
		if near.length_squared() < r * r:
			var side := near.normalized() if near.length_squared() > 1.0 else d.orthogonal().normalized()
			return c + side * (r + 70.0)
	return dest


## Schiebt einen Zielpunkt aus der Sonne heraus. pad: halbe Länge des Schiffs, das dort stehen soll.
func off_sun(p: Vector2, pad := 0.0) -> Vector2:
	for s: Array in suns:
		var d: Vector2 = p - s[0]
		if d.length() < s[1] + HEAT + 80.0 + pad:
			return s[0] + (d.normalized() if d != Vector2.ZERO else Vector2.UP) * (s[1] + HEAT + 80.0 + pad)
	return p
