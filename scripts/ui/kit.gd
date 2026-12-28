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
const TEAM: Array[Color] = [Color("4fd8ff"), Color("ff5f78")]
const NEUTRAL := Color("a9b2bf")

const FONT: Font = preload("res://assets/fonts/chakra.woff2")
const BOLD: Font = preload("res://assets/fonts/chakra-bold.woff2")
const TITLE: Font = preload("res://assets/fonts/orbitron.woff2")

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
