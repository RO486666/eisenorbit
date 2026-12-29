class_name UiSlider
extends Control
## Schieberegler in den Einstellungen: Name und Wert oben, darunter die Rille. Geht in Schritten von 5 %.

signal moved(v: float)
signal done                ## losgelassen

const STEP := 0.05

var caption := ""
var value := 0.0
var top := 1.0             ## größter Wert
var line := false          ## Trennstrich darüber
var _hold := false


func _init(text: String, now: float, most := 1.0) -> void:
	caption = text
	value = now
	top = most


func track() -> Rect2:
	return Rect2(34, size.y * 0.5 + 8, size.x - 68, 10)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_hold = e.pressed
		if e.pressed:
			_go(e.position.x)
		else:
			done.emit()
		queue_redraw()
		accept_event()
	elif e is InputEventMouseMotion and _hold:
		_go(e.position.x)
		accept_event()


func _go(x: float) -> void:
	var r := track()
	var v := snappedf(clampf((x - r.position.x) / r.size.x, 0.0, 1.0) * top, STEP)
	if not is_equal_approx(v, value):
		value = v
		moved.emit(v)
		queue_redraw()


func _draw() -> void:
	if line:
		draw_rect(Rect2(18, 0, size.x - 36, 1), Color(1, 1, 1, 0.12))
	var r := track()
	Kit.text(self, caption, Vector2(22, size.y * 0.5 - 8), 21, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(self, "Aus" if value <= 0.0 else "%d %%" % roundi(value * 100.0), Vector2(size.x - 24, size.y * 0.5 - 8), 19, Kit.ICE if value > 0.0 else Kit.DIM, 2, Kit.BOLD)
	Kit.plate(self, r.grow(2), Kit.WELL)
	var x := r.position.x + r.size.x * value / top
	draw_rect(Rect2(r.position + Vector2(1, 2), Vector2(maxf(0.0, x - r.position.x - 1), r.size.y - 4)), Color(Kit.ICE, 0.85))
	Kit.key(self, Rect2(x - 12, r.get_center().y - 16, 24, 32), _hold, true)
