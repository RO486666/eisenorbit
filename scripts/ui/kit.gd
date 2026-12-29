class_name Kit
## Farben, Schriften, Platten und Zeichenhilfen für die Oberfläche: Rauchglas und gebürsteter Stahl,
## Eislicht heißt gewählt, Bernstein heißt „hier geht es weiter“.

const ICE := Color("9adcff")
const AMBER := Color("ffb45a")
const CYAN := Color("4fd8ff")
const LINE := Color("6f8799")     ## Taste ohne eigene Farbe
const INK := Color("1c1106")      ## Schrift auf hellen Platten
const TEXT := Color("edf3f7")
const DIM := Color("9aabb8")
const ORE := Color("ffa24d")
const RED := Color("ff5d5f")
const GREEN := Color("4fe08d")
const GOLD := Color("ffc46b")
const NEUTRAL := Color("a9b2bf")

## Mannschaftsfarben in der Reihenfolge von SpriteBatch.skin(): [Fläche, Schüsse, Antrieb, Hyperraum]
const PAINT := [
	[Color("4fd8ff"), Color(0.45, 0.9, 1.0), Color(0.25, 0.75, 1.0, 0.75), Color(0.35, 0.72, 1.0)],   # Blau
	[Color("ff5f78"), Color(1.0, 0.45, 0.32), Color(1.0, 0.32, 0.25, 0.7), Color(1.0, 0.42, 0.36)],   # Rot
	[Color("5ff08c"), Color(0.55, 1.0, 0.55), Color(0.30, 1.0, 0.45, 0.65), Color(0.40, 1.0, 0.55)],  # Grün
	[Color("ffa63d"), Color(1.0, 0.75, 0.28), Color(1.0, 0.62, 0.15, 0.7), Color(1.0, 0.66, 0.26)],   # Orange
	[Color("c08bff"), Color(0.80, 0.55, 1.0), Color(0.66, 0.34, 1.0, 0.75), Color(0.72, 0.48, 1.0)],  # Violett
	[Color("e4ebf5"), Color(0.92, 0.95, 1.0), Color(0.80, 0.88, 1.0, 0.6), Color(0.85, 0.92, 1.0)],   # Weiß
	[Color("ff8ade"), Color(1.0, 0.60, 0.88), Color(1.0, 0.42, 0.80, 0.7), Color(1.0, 0.55, 0.85)],   # Rosa
	[Color("35e0c4"), Color(0.45, 1.0, 0.88), Color(0.20, 0.95, 0.80, 0.7), Color(0.35, 0.98, 0.85)],  # Türkis
	[Color("b4f03a"), Color(0.66, 1.0, 0.18), Color(0.50, 0.90, 0.10, 0.45), Color(0.55, 1.0, 0.15)],   # Säure
]
## Verbündete bekommen kühle Farben, Gegner warme.
const OURS: Array[int] = [0, 2, 7, 5]
const THEIRS: Array[int] = [1, 3, 4, 6, 5, 7, 2]

## Je Mannschaft im laufenden Gefecht, siehe dress()
static var TEAM: Array[Color] = [PAINT[0][0], PAINT[1][0]]
static var SHOT: Array[Color] = [PAINT[0][1], PAINT[1][1]]
static var TRAIL: Array[Color] = [PAINT[0][2], PAINT[1][2]]
static var WARP: Array[Color] = [PAINT[0][3], PAINT[1][3]]
static var BAR: Array[Color] = [GREEN, Color("ff4d55")]
static var SKIN: Array[int] = [0, SpriteBatch.SKIN]   ## auf die Bildnummer addiert

const FONT: Font = preload("res://assets/fonts/barlow.woff2")
const BOLD: Font = preload("res://assets/fonts/barlow-bold.woff2")
const TITLE: Font = preload("res://assets/fonts/title.tres")

## Platten in assets/ui.png, gemalt von tools/ui/plates.py.
enum { GLASS, STEEL, DOWN, LIT, RIM, WELL }
const PLATES: Texture2D = preload("res://assets/ui.png")

## Farbe des Schwarms, sonst trägt sie niemand.
const ACID := 8

## Färbt die Mannschaften ein. sides: Bündnis je Mannschaft, 0 ist die Seite des Spielers. wild: Nummer des Schwarms.
static func dress(sides: Array, wild := -1, me := 0) -> void:
	for a: Array in [TEAM, SHOT, TRAIL, WARP, BAR, SKIN]:
		a.clear()
	var look := paints(sides, me)
	if wild >= 0:
		look[wild] = ACID
	for t in sides.size():
		var foe: bool = sides[t] != sides[me]
		var c := look[t]
		TEAM.append(PAINT[c][0])
		SHOT.append(PAINT[c][1])
		TRAIL.append(PAINT[c][2])
		WARP.append(PAINT[c][3])
		BAR.append(Color("ff4d55") if foe else (GREEN if t == me else Color("4fd0c0")))
		SKIN.append(c * SpriteBatch.SKIN)

## Farbe je Mannschaft, als Nummer in PAINT.
static func paints(sides: Array, me := 0) -> PackedInt32Array:
	var out := PackedInt32Array()
	var used := [1, 0]   # Die erste eigene Farbe gehört dem Spieler selbst.
	for t in sides.size():
		var foe := 0 if sides[t] == sides[me] else 1
		out.append(OURS[0] if t == me else (THEIRS if foe else OURS)[used[foe]])
		used[foe] += 0 if t == me else 1
	return out


static func team_color(t: int) -> Color:
	return NEUTRAL if t < 0 else TEAM[t]

## Eine Platte in neun Teilen, damit Ecken und Kanten bei jeder Größe scharf bleiben. Der Schatten ragt über r hinaus.
static func plate(ci: CanvasItem, r: Rect2, kind: int, tint := Color.WHITE) -> void:
	var z := minf(0.5, minf(r.size.x, r.size.y) / 62.0)
	var b := r.grow(16.0 * z)
	var o := Vector2(kind % 3, kind / 3) * 160.0
	var m := 46.0 * z
	var x := [b.position.x, b.position.x + m, b.end.x - m, b.end.x]
	var y := [b.position.y, b.position.y + m, b.end.y - m, b.end.y]
	# Die Mitte wird nur gestreckt, nie gestaucht, sonst greift die Grafikkarte zu einem unscharfen Bild.
	var u := minf(34.0, (x[2] - x[1]) * 0.5 / z)
	var v := minf(34.0, (y[2] - y[1]) * 0.5 / z)
	var sx := [0.0, 80.0 - u, 114.0]
	var sy := [0.0, 80.0 - v, 114.0]
	for i in 9:
		var c := i % 3
		var l := i / 3
		ci.draw_texture_rect_region(PLATES, Rect2(x[c], y[l], x[c + 1] - x[c], y[l + 1] - y[l]),
			Rect2(o.x + sx[c], o.y + sy[l], 46.0 if c != 1 else u * 2.0, 46.0 if l != 1 else v * 2.0), tint)


## Glasplatte für alles, was nur anzeigt. lead: Farbe des Leuchtstreifens oben links.
static func glass(ci: CanvasItem, r: Rect2, lead := Color.TRANSPARENT, a := 1.0) -> void:
	plate(ci, r, GLASS, Color(1, 1, 1, a))
	if lead.a > 0.0:
		strip(ci, r.position + Vector2(10, 0), clampf(r.size.x * 0.3, 12.0, 54.0), lead)


## Taste aus Stahl. on: eingerastet, sie leuchtet dann in lead. dead: geht gerade nicht.
static func key(ci: CanvasItem, r: Rect2, down := false, on := false, lead := ICE, dead := false) -> void:
	if dead:
		plate(ci, r, WELL, Color(1, 1, 1, 0.92))
	else:
		plate(ci, r, DOWN if down else STEEL)
	if on:
		plate(ci, r, RIM, lead)
	elif lead != LINE and not dead:
		strip(ci, r.position + Vector2(9, 0), clampf(r.size.x * 0.24, 10.0, 34.0), Color(lead, 0.85))


## Helle Taste für den nächsten Schritt.
static func lamp(ci: CanvasItem, r: Rect2, down := false, col := AMBER) -> void:
	plate(ci, r, LIT, col.darkened(0.22) if down else col)


## Der kurze Leuchtstreifen an der Oberkante.
static func strip(ci: CanvasItem, p: Vector2, w: float, col: Color) -> void:
	ci.draw_rect(Rect2(p.x - 3, p.y - 3, w + 6, 8), Color(col, col.a * 0.13))
	ci.draw_rect(Rect2(p.x - 1, p.y - 1, w + 2, 4), Color(col, col.a * 0.32))
	ci.draw_rect(Rect2(p.x, p.y, w, 2), Color(col.lightened(0.35), col.a))


## Balken: Zustand, Fortschritt.
static func meter(ci: CanvasItem, r: Rect2, f: float, col: Color) -> void:
	ci.draw_rect(r.grow(1), Color(0, 0.01, 0.02, 0.72))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(f, 0.0, 1.0), r.size.y)), col)
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(f, 0.0, 1.0), minf(1.0, r.size.y * 0.4))), Color(1, 1, 1, 0.35 * col.a))


## Zustand von 0 bis 1 als Farbe.
static func health(f: float) -> Color:
	return GREEN if f > 0.5 else (GOLD if f > 0.25 else RED)


## Kleine runde Zahl.
static func badge(ci: CanvasItem, c: Vector2, s: String, col: Color, size := 14) -> void:
	var r := size * 0.74
	ci.draw_circle(c, r + 1.6, Color(0, 0.01, 0.02, 0.8))
	ci.draw_circle(c, r, col)
	text(ci, s, c + Vector2(0, size * 0.36), size, INK, 1, BOLD)


## Schieber für An und Aus, c ist die Mitte.
static func toggle(ci: CanvasItem, c: Vector2, on: bool, s := 1.0) -> void:
	var r := Rect2(c - Vector2(25, 13) * s, Vector2(50, 26) * s)
	plate(ci, r, WELL)
	if on:
		plate(ci, r, RIM, Color(GREEN, 0.9))
	var n := Rect2(c + Vector2(1.0 if on else -21.0, -9.0) * s, Vector2(18, 18) * s)
	ci.draw_rect(n, GREEN if on else Color(0.55, 0.61, 0.66))
	ci.draw_rect(Rect2(n.position, Vector2(n.size.x, n.size.y * 0.45)), Color(1, 1, 1, 0.28))
	for i in 3:   # Griffrillen
		ci.draw_rect(Rect2(n.position + Vector2(4.6 + i * 4.0, 5) * s, Vector2(1.4, 8) * s), Color(0, 0, 0, 0.35))


## Erz-Symbol mit Preis, rechtsbündig.
static func price(ci: CanvasItem, p: Vector2, v: float, size: int, ok: bool) -> void:
	var s := num(v)
	text(ci, s, p, size, TEXT if ok else RED, 2, BOLD)
	icon(ci, Atlas.IC_ORE, p - Vector2(text_w(s, size, BOLD) + size * 0.62, size * 0.36), size * 1.02, Color(1, 1, 1, 1.0 if ok else 0.6))


## Platz für die Oberfläche: der Schirm, geteilt durch die Vergrößerung ihrer Ebene.
static func room(c: CanvasItem) -> Vector2:
	var l := c.get_canvas_layer_node()
	return c.get_viewport().get_visible_rect().size / (l.scale if l != null else Vector2.ONE)

static func icon(ci: CanvasItem, idx: int, c: Vector2, size: float, col := Color.WHITE, rot := 0.0) -> void:
	var s := Atlas.RECTS[idx].size
	var k := size / maxf(s.x, s.y)
	if rot != 0.0:
		ci.draw_set_transform(c, rot)
		c = Vector2.ZERO
	ci.draw_texture_rect_region(Atlas.TEX, Rect2(c - s * k * 0.5, s * k), Atlas.RECTS[idx], col)
	if rot != 0.0:
		ci.draw_set_transform(Vector2.ZERO)

## Zeichen der Daueraufträge, siehe Mission.Kind. s ist die Kantenlänge.
static func mission(ci: CanvasItem, kind: int, c: Vector2, s: float, col: Color) -> void:
	var u := s / 40.0
	var w := maxf(1.4, 3.2 * u)
	match kind:
		Mission.Kind.BLOCK:   # drei Schiffe nebeneinander hinter einer Linie, quer zur Route
			ci.draw_line(c + Vector2(-19, -9) * u, c + Vector2(19, -9) * u, col, w * 1.25, true)
			for x: float in [-13.0, 0.0, 13.0]:
				_ship(ci, c + Vector2(x, 7) * u, -PI / 2, 8.5 * u, col)
			ci.draw_line(c + Vector2(0, -19) * u, c + Vector2(0, -14) * u, Color(col, col.a * 0.6), w * 0.8)
		Mission.Kind.RING:
			ci.draw_circle(c, 6.5 * u, Color(col, col.a * 0.45))
			ci.draw_arc(c, 6.5 * u, 0, TAU, 20, col, w * 0.7, true)
			for i in 6:
				var a := i * TAU / 6.0 + 0.52
				_ship(ci, c + Vector2.from_angle(a) * 15.0 * u, a, 6.5 * u, col)
		Mission.Kind.GUARD:
			_ship(ci, c + Vector2(0, 8) * u, -PI / 2, 11.0 * u, col)
			ci.draw_arc(c + Vector2(0, 8) * u, 24.0 * u, -PI * 0.86, -PI * 0.14, 24, col, w, true)
			for x: float in [-15.0, 15.0]:
				_ship(ci, c + Vector2(x, 5) * u, -PI / 2, 6.0 * u, Color(col, col.a * 0.8))
		Mission.Kind.PATROL:
			for k: float in [1.0, -1.0]:
				var y := -7.0 * k
				ci.draw_line(c + Vector2(-13 * k, y) * u, c + Vector2(9 * k, y) * u, col, w, true)
				_ship(ci, c + Vector2(13 * k, y) * u, 0.0 if k > 0 else PI, 7.5 * u, col)
				ci.draw_circle(c + Vector2(-18 * k, y) * u, 2.6 * u, col)
		Mission.Kind.PLANET:   # ein Planet hinter einem Schild
			ci.draw_circle(c + Vector2(-5, 2) * u, 10.0 * u, Color(col, col.a * 0.45))
			ci.draw_arc(c + Vector2(-5, 2) * u, 10.0 * u, 0, TAU, 24, col, w * 0.7, true)
			ci.draw_arc(c + Vector2(-5, 2) * u, 19.0 * u, -1.15, 1.15, 18, col, w * 1.2, true)
		Mission.Kind.SECTORS:   # drei Kreise
			for q: Vector2 in [Vector2(-10, 8), Vector2(10, 8), Vector2(0, -9)]:
				ci.draw_circle(c + q * u, 8.0 * u, Color(col, col.a * 0.25))
				ci.draw_arc(c + q * u, 8.0 * u, 0, TAU, 20, col, w * 0.75, true)
		Mission.Kind.REACT:   # Schiff eilt zu einem Ausruf
			_ship(ci, c + Vector2(-9, 7) * u, -0.5, 10.0 * u, col)
			ci.draw_line(c + Vector2(12, -17) * u, c + Vector2(12, -5) * u, col, w * 1.4, true)
			ci.draw_circle(c + Vector2(12, 2) * u, 2.6 * u, col)


## Zeichen der Schiffsmodule, siehe ModuleDef.Kind.
static func module(ci: CanvasItem, kind: int, c: Vector2, s: float, col: Color) -> void:
	var u := s / 40.0
	var w := maxf(1.4, 3.0 * u)
	var dim := Color(col, col.a * 0.55)
	match kind:
		ModuleDef.Kind.BOOST:
			_ship(ci, c + Vector2(8, 0) * u, 0, 11.0 * u, col)
			for y: float in [-6.0, 0.0, 6.0]:
				ci.draw_line(c + Vector2(-4, y) * u, c + Vector2(-18 if y == 0.0 else -13, y) * u, col if y == 0.0 else dim, w, true)
		ModuleDef.Kind.PROBE:
			ci.draw_circle(c + Vector2(-9, 9) * u, 4.5 * u, col)
			for i in 3:
				ci.draw_arc(c + Vector2(-9, 9) * u, (11.0 + i * 7.5) * u, -PI / 2 - 0.1, 0.1, 18, Color(col, col.a * (1.0 - i * 0.25)), w, true)
		ModuleDef.Kind.BARRAGE:
			for i in 3:
				var y := (i - 1) * 9.5
				var x := -4.0 if i == 1 else 2.0
				ci.draw_line(c + Vector2(x - 12, y) * u, c + Vector2(x + 2, y) * u, dim, w * 0.8, true)
				ci.draw_line(c + Vector2(x + 5, y) * u, c + Vector2(x + 15, y) * u, col, w * 1.5, true)
		ModuleDef.Kind.SALVO:
			for i in 4:
				var a := (i - 1.5) * 0.42
				var p := c + Vector2(-18, 0) * u + Vector2.from_angle(a) * 32.0 * u
				ci.draw_line(c + Vector2(-16, 0) * u + Vector2.from_angle(a) * 8.0 * u, p, dim, w * 0.7, true)
				_ship(ci, p, a, 6.5 * u, col)
		ModuleDef.Kind.TRACTOR:
			_ship(ci, c + Vector2(-12, 0) * u, 0, 8.0 * u, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 0) * u, c + Vector2(17, -13) * u, c + Vector2(17, 13) * u]), Color(col, col.a * 0.25))
			for i in 3:
				ci.draw_arc(c + Vector2(-4, 0) * u, (8.0 + i * 6.5) * u, -0.5, 0.5, 10, col, w * 0.8, true)
		ModuleDef.Kind.SHIELD, ModuleDef.Kind.COVER:
			if kind == ModuleDef.Kind.SHIELD:
				var p := PackedVector2Array([Vector2(0, -17), Vector2(14, -11), Vector2(12, 5), Vector2(0, 17), Vector2(-12, 5), Vector2(-14, -11), Vector2(0, -17)])
				for i in p.size():
					p[i] = c + p[i] * u
				ci.draw_colored_polygon(p.slice(0, 6), Color(col, col.a * 0.22))
				ci.draw_polyline(p, col, w, true)
				ci.draw_polyline(PackedVector2Array([c + Vector2(-6, 2) * u, c + Vector2(0, -6) * u, c + Vector2(6, 2) * u]), col, w, true)
			else:
				ci.draw_arc(c + Vector2(0, 11) * u, 19.0 * u, -PI, 0, 28, col, w, true)
				ci.draw_line(c + Vector2(-19, 11) * u, c + Vector2(19, 11) * u, dim, w * 0.8)
				for x: float in [-8.0, 8.0]:
					_ship(ci, c + Vector2(x, 5) * u, -PI / 2, 6.5 * u, col)
		ModuleDef.Kind.REPAIR:
			ci.draw_line(c + Vector2(-11, 0) * u, c + Vector2(11, 0) * u, col, w * 2.0)
			ci.draw_line(c + Vector2(0, -11) * u, c + Vector2(0, 11) * u, col, w * 2.0)
			for i in 4:
				ci.draw_circle(c + Vector2.from_angle(PI / 4 + i * PI / 2) * 16.5 * u, 2.6 * u, dim)
		ModuleDef.Kind.HANGAR:
			ci.draw_line(c + Vector2(-17, -13) * u, c + Vector2(-17, 13) * u, col, w * 1.3)
			for p: Vector2 in [Vector2(12, 0), Vector2(1, -10), Vector2(1, 10)]:
				_ship(ci, c + p * u, 0, 7.5 * u, col)
				ci.draw_line(c + (p - Vector2(8, 0)) * u, c + (p - Vector2(13, 0)) * u, dim, w * 0.7)
		ModuleDef.Kind.STRIKE:
			ci.draw_arc(c + Vector2(0, 6) * u, 11.0 * u, 0, TAU, 28, col, w * 0.8, true)
			ci.draw_line(c + Vector2(9, -20) * u, c + Vector2(1, 4) * u, col, w * 1.4, true)
			ci.draw_circle(c + Vector2(0, 6) * u, 3.6 * u, col)
			for x: float in [-11.0, 11.0]:
				ci.draw_line(c + Vector2(x, 6) * u, c + Vector2(x * 1.55, 6) * u, col, w * 0.8)
		ModuleDef.Kind.JUMP:
			_ship(ci, c + Vector2(12, 0) * u, 0, 9.0 * u, col)
			_ship(ci, c + Vector2(-13, 0) * u, 0, 7.5 * u, dim)
			for x: float in [-5.0, 0.0]:
				ci.draw_circle(c + Vector2(x, 0) * u, 1.7 * u, col)
			ci.draw_arc(c + Vector2(6, 0) * u, 14.0 * u, -PI * 0.6, PI * 0.6, 20, dim, w * 0.7, true)
		ModuleDef.Kind.EMP:
			ci.draw_arc(c, 17.0 * u, 0, TAU, 32, dim, w * 0.8, true)
			var p := PackedVector2Array([Vector2(3, -13), Vector2(-7, 2), Vector2(-0.5, 2), Vector2(-3, 13), Vector2(7, -3), Vector2(0.5, -3)])
			for i in p.size():
				p[i] = c + p[i] * u
			ci.draw_colored_polygon(p, col)
		ModuleDef.Kind.LANCE:
			_ship(ci, c + Vector2(-14, 0) * u, 0, 8.0 * u, col)
			ci.draw_line(c + Vector2(-4, 0) * u, c + Vector2(20, 0) * u, col, w * 2.2)
			for y: float in [-7.0, 7.0]:
				ci.draw_line(c + Vector2(0, y) * u, c + Vector2(16, y) * u, dim, w * 0.7)
			ci.draw_circle(c + Vector2(-4, 0) * u, 4.2 * u, col)


## Zeichen der Formationen, vorn ist oben.
static func formation(ci: CanvasItem, type: int, c: Vector2, s: float, col: Color) -> void:
	var u := s / 40.0
	var spots: Array = [
		[[-16, 0, 6], [-8, 0, 6], [0, 0, 6], [8, 0, 6], [16, 0, 6]],
		[[0, -16, 6], [0, -5.5, 6], [0, 5, 6], [0, 15.5, 6]],
		[[0, -13, 6.5], [-8, -3, 6], [8, -3, 6], [-16, 7, 6], [16, 7, 6]],
		[[-10, -13, 5], [0, -13, 5], [10, -13, 5], [-7, 0, 6.5], [7, 0, 6.5], [0, 14, 8]],
		[[-6, -11, 6], [6, -11, 6], [-6, 0.5, 6], [6, 0.5, 6], [-6, 12, 6], [6, 12, 6]],
	][type]
	for p: Array in spots:
		_ship(ci, c + Vector2(p[0], p[1]) * u, -PI / 2, p[2] * u, col)


static func _ship(ci: CanvasItem, c: Vector2, rot: float, r: float, col: Color) -> void:
	var f := Vector2.from_angle(rot) * r
	var q := f.orthogonal() * 0.72
	ci.draw_colored_polygon(PackedVector2Array([c + f, c - f * 0.7 + q, c - f * 0.35, c - f * 0.7 - q]), col)


static func text(ci: CanvasItem, s: String, p: Vector2, size := 16, col := TEXT, align := 0, font := FONT, width := -1.0) -> void:
	# align: 0 links, 1 Mitte, 2 rechts; p.y ist die Grundlinie.
	if Desk.on:
		s = Desk.say(s)
	if align != 0:
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		p.x -= w * (0.5 if align == 1 else 1.0)
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)

static func text_w(s: String, size: int, font := FONT) -> float:
	return font.get_string_size(Desk.say(s) if Desk.on else s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

static func paragraph(ci: CanvasItem, s: String, r: Rect2, size := 15, col := DIM) -> void:
	ci.draw_multiline_string(FONT, r.position + Vector2(0, size), Desk.say(s) if Desk.on else s, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, size, -1, col)

static func num(v: float) -> String:
	var s := str(int(v))
	return s if s.length() < 4 else s.left(-3) + " " + s.right(3)

static func clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]
