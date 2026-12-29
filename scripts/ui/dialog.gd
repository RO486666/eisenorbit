class_name Dialog
extends Control
## Fenster aus Rauchglas mit Titel, Text und Tasten. Bernstein ist die Taste, mit der es weitergeht.

const WIDE := 600.0
const ROW := 30.0

var title := ""
var body := ""
var lines: Array = []      ## [Beschriftung, Wert]
var accent := Kit.ICE
var box := Rect2()
var banner: Texture2D      ## Flottenbild hinter dem Titel
var _text_h := 0.0
var btns: Array[UiButton] = []

## buttons: [Text, Farbe, Funktion]
static func make(t: String, text: String, buttons: Array, rows: Array = [], col := Kit.ICE) -> Dialog:
	var d := Dialog.new()
	d.title = t
	d.body = text
	d.lines = rows
	d.accent = col
	for b: Array in buttons:
		var u := UiButton.new(b[0], -1, b[2])
		u.accent = b[1]
		u.lamp = b[1] == Kit.AMBER
		d.btns.append(u)
	return d

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	for b in btns:
		add_child(b)
	get_viewport().size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var s := Kit.room(self)
	var side := btns.size() <= 2 or not lines.is_empty()
	_text_h = Kit.FONT.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, WIDE - 80, 18).y + 12 if body != "" else 0.0
	var keys := 74.0 if side else btns.size() * 62.0 + 10.0
	var h := _head() + _text_h + lines.size() * ROW + (14 if not lines.is_empty() else 0) + keys + 14
	box = Rect2((s.x - WIDE) * 0.5, (s.y - h) * 0.5, WIDE, h)
	var y := box.end.y - keys - 8
	for i in btns.size():
		if side:
			var w := (WIDE - 56 - (btns.size() - 1) * 10) / btns.size()
			btns[i].position = Vector2(box.position.x + 28 + i * (w + 10), y)
			btns[i].size = Vector2(w, 58)
		else:
			btns[i].position = Vector2(box.position.x + 70, y + i * 62)
			btns[i].size = Vector2(WIDE - 140, 54)
	queue_redraw()


## Höhe des Titels, mit Bild ist er größer.
func _head() -> float:
	return 176.0 if banner != null else 92.0


func _draw() -> void:
	draw_rect(Rect2(-20, -20, size.x + 40, size.y + 40), Color(0, 0.01, 0.02, 0.62))
	Kit.plate(self, box, Kit.GLASS)
	Kit.plate(self, box, Kit.GLASS)
	var c := box.get_center().x
	if banner != null:
		var r := Rect2(box.position + Vector2(2, 2), Vector2(WIDE - 4, _head() + 6))
		draw_texture_rect_region(banner, r, Rect2(60, 150, 1290, 1290 * r.size.y / r.size.x), Color(0.80, 0.84, 0.90))
		var dark := Color(0.03, 0.045, 0.06)
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), dark, dark]))
	Kit.strip(self, box.position + Vector2(14, 0), 120, accent)
	Kit.text(self, title, Vector2(c, box.position.y + _head() - 28), 60 if banner != null else 46, accent.lightened(0.35), 1, Kit.TITLE)
	if body != "":
		draw_multiline_string(Kit.FONT, Vector2(box.position.x + 40, box.position.y + _head() + 8), body, HORIZONTAL_ALIGNMENT_CENTER, WIDE - 80, 18, -1, Kit.TEXT)
	var y := box.position.y + _head() + _text_h
	for i in lines.size():
		if i % 2 == 0:
			draw_rect(Rect2(box.position.x + 28, y, WIDE - 56, ROW), Color(1, 1, 1, 0.045))
		Kit.text(self, lines[i][0], Vector2(box.position.x + 44, y + 21), 18, Kit.DIM)
		Kit.text(self, str(lines[i][1]), Vector2(box.end.x - 44, y + 21), 19, Kit.TEXT, 2, Kit.BOLD)
		y += ROW
