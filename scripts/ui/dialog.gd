class_name Dialog
extends Control
## Abdunkelndes Fenster mit Titel, Text und Knöpfen.

var title := ""
var body := ""
var lines: Array = []      ## [Beschriftung, Wert]
var accent := Kit.CYAN
var box := Rect2()
var btns: Array[UiButton] = []

## buttons: [Text, Farbe, Funktion]
static func make(t: String, text: String, buttons: Array, rows: Array = [], col := Kit.CYAN) -> Dialog:
	var d := Dialog.new()
	d.title = t
	d.body = text
	d.lines = rows
	d.accent = col
	for b: Array in buttons:
		var u := UiButton.new(b[0], -1, b[2])
		u.accent = b[1]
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
	var s := get_viewport().get_visible_rect().size
	var side := btns.size() <= 2 or not lines.is_empty()
	var th := Kit.FONT.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, 500, 16).y if body != "" else 0.0
	var h := 84 + th + 14 + lines.size() * 28 + (70 if side else btns.size() * 62) + 16
	box = Rect2(s.x * 0.5 - 280, s.y * 0.5 - h * 0.5, 560, h)
	var y := box.end.y - (70 if side else btns.size() * 62) - 6
	for i in btns.size():
		if side:
			var w := (560.0 - 48 - (btns.size() - 1) * 10) / btns.size()
			btns[i].position = Vector2(box.position.x + 24 + i * (w + 10), y)
			btns[i].size = Vector2(w, 56)
		else:
			btns[i].position = Vector2(box.position.x + 60, y + i * 62)
			btns[i].size = Vector2(440, 54)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-20, -20, size.x + 40, size.y + 40), Color(0, 0.01, 0.03, 0.66))
	Kit.panel(self, box, Color(0.025, 0.08, 0.14, 0.97), accent, 16, 2)
	Kit.text(self, title, Vector2(box.get_center().x, box.position.y + 50), 30, accent, 1, Kit.TITLE)
	if body != "":
		draw_multiline_string(Kit.FONT, Vector2(box.position.x + 30, box.position.y + 90), body, HORIZONTAL_ALIGNMENT_CENTER, 500, 16, -1, Kit.TEXT)
	var th := Kit.FONT.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, 500, 16).y if body != "" else 0.0
	var y := box.position.y + 84 + th + 24
	for l: Array in lines:
		Kit.text(self, l[0], Vector2(box.position.x + 80, y), 17, Kit.DIM)
		Kit.text(self, str(l[1]), Vector2(box.end.x - 80, y), 18, Kit.TEXT, 2, Kit.BOLD)
		y += 28
