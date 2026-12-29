class_name Kit
## Farben, Schriften und Zeichenhilfen für die Oberfläche.

const CYAN := Color("4fd8ff")
const DEEP := Color("0b2338")
const PANEL := Color(0.03, 0.10, 0.17, 0.88)
const LINE := Color("1f7fb0")
const TEXT := Color("e8f6ff")
const DIM := Color("8fb2c6")
const ORE := Color("ffa24d")
const RED := Color("ff5f78")
const GREEN := Color("2fe07f")
const GOLD := Color("ffd166")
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

const FONT: Font = preload("res://assets/fonts/chakra.woff2")
const BOLD: Font = preload("res://assets/fonts/chakra-bold.woff2")
const TITLE: Font = preload("res://assets/fonts/orbitron.woff2")

## Färbt die Mannschaften ein. sides: Bündnis je Mannschaft, 0 ist die Seite des Spielers.
static func dress(sides: Array) -> void:
	for a: Array in [TEAM, SHOT, TRAIL, WARP, BAR, SKIN]:
		a.clear()
	var used := [0, 0]
	for t in sides.size():
		var foe := 0 if sides[t] == 0 else 1
		var c: int = (THEIRS if foe else OURS)[used[foe]]
		used[foe] += 1
		TEAM.append(PAINT[c][0])
		SHOT.append(PAINT[c][1])
		TRAIL.append(PAINT[c][2])
		WARP.append(PAINT[c][3])
		BAR.append(Color("ff4d55") if foe else (GREEN if t == 0 else Color("4fd0c0")))
		SKIN.append(c * SpriteBatch.SKIN)

static func team_color(t: int) -> Color:
	return NEUTRAL if t < 0 else TEAM[t]

static func shape(r: Rect2, cut := 9.0) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y - cut), Vector2(b.x - cut, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y + cut)])

static func panel(ci: CanvasItem, r: Rect2, fill := PANEL, line := LINE, cut := 9.0, width := 1.6) -> void:
	var p := shape(r, cut)
	ci.draw_colored_polygon(p, fill)
	p.append(p[0])
	ci.draw_polyline(p, line, width, true)

static func icon(ci: CanvasItem, idx: int, c: Vector2, size: float, col := Color.WHITE, rot := 0.0) -> void:
	var s := Atlas.RECTS[idx].size
	var k := size / maxf(s.x, s.y)
	if rot != 0.0:
		ci.draw_set_transform(c, rot)
		c = Vector2.ZERO
	ci.draw_texture_rect_region(Atlas.TEX, Rect2(c - s * k * 0.5, s * k), Atlas.RECTS[idx], col)
	if rot != 0.0:
		ci.draw_set_transform(Vector2.ZERO)

static func text(ci: CanvasItem, s: String, p: Vector2, size := 16, col := TEXT, align := 0, font := FONT, width := -1.0) -> void:
	# align: 0 links, 1 Mitte, 2 rechts; p.y ist die Grundlinie.
	if align != 0:
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		p.x -= w * (0.5 if align == 1 else 1.0)
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)

static func text_w(s: String, size: int, font := FONT) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

static func paragraph(ci: CanvasItem, s: String, r: Rect2, size := 15, col := DIM) -> void:
	ci.draw_multiline_string(FONT, r.position + Vector2(0, size), s, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, size, -1, col)

static func num(v: float) -> String:
	var s := str(int(v))
	return s if s.length() < 4 else s.left(-3) + " " + s.right(3)

static func clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]
