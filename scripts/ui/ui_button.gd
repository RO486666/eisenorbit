class_name UiButton
extends BaseButton
## Schlichter Knopf im Spielstil. painter überschreibt den Inhalt.

signal held
signal ripe                 ## bei late: lange genug gedrückt, Loslassen löst held aus

enum Pull { MOVE, DROP, STOP }
const HOLD := 420          ## ms bis zum langen Druck

var caption := ""
var sub := ""
var icon_idx := -1
var accent := Kit.CYAN
var active := false
var big := false
var painter: Callable
## Vom Knopf weggezogen: pull(Ort auf dem Schirm, Pull). Danach löst der Knopf selbst nicht mehr aus.
var pull: Callable
var late := false          ## langer Druck gilt erst beim Loslassen, dazwischen kann man noch ziehen
var _down_at := 0
var _held := false
var _finger := -1          ## Finger auf diesem Knopf
var _pulling := false

func _init(text := "", icon := -1, on_press := Callable()) -> void:
	caption = text
	icon_idx = icon
	focus_mode = Control.FOCUS_NONE
	action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button_down.connect(_down)
	button_up.connect(queue_redraw)
	if on_press.is_valid():
		pressed.connect(func() -> void:
			if _held or _pulling:
				return
			Sfx.play("click", 0.5)
			on_press.call())


func _down() -> void:
	_down_at = Time.get_ticks_msec()
	_held = false
	_pulling = false
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			if _finger < 0 or e.index == _finger:
				_finger = e.index
		elif e.index == _finger:
			_lift(e)
	elif e is InputEventScreenDrag and e.index == _finger and pull.is_valid():
		if _pulling or not Rect2(Vector2.ZERO, size).grow(10).has_point(e.position):
			_pulling = true
			pull.call(get_global_transform_with_canvas() * e.position, Pull.MOVE)


func _lift(e: InputEventScreenTouch) -> void:
	_finger = -1
	if _pulling:
		pull.call(get_global_transform_with_canvas() * e.position, Pull.STOP if e.canceled else Pull.DROP)
	elif _held and late and not e.canceled and Rect2(Vector2.ZERO, size).has_point(e.position):
		held.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _finger >= 0 and not is_visible_in_tree():
		_finger = -1
		if _pulling:
			pull.call_deferred(Vector2.ZERO, Pull.STOP)


func _process(_dt: float) -> void:
	if button_pressed and not _held and not _pulling and held.get_connections().size() > 0 and Time.get_ticks_msec() - _down_at > HOLD:
		_held = true
		Sfx.buzz(18)
		if late:
			ripe.emit()
		else:
			held.emit()

func was_held() -> bool:
	return _held

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var down := button_pressed and not disabled
	if painter.is_valid():
		painter.call(self, r, down)
		return
	var fill := Color(accent, 0.30) if active or down else Color(Kit.DEEP, 0.92)
	Kit.panel(self, r, fill, Color(accent, 0.35 if disabled else 0.95), 10.0, 2.0 if big else 1.6)
	var col := Color(Kit.TEXT, 0.4) if disabled else Kit.TEXT
	var fs := 22 if big else 16
	if icon_idx >= 0 and caption != "":
		if size.y > 58 and size.x < 130:
			Kit.icon(self, icon_idx, Vector2(size.x * 0.5, size.y * 0.40), size.y * 0.46, Color(accent.lightened(0.35), col.a))
			Kit.text(self, caption, Vector2(size.x * 0.5, size.y - 9), 14, col, 1)
		else:
			var w := Kit.text_w(caption, fs, Kit.BOLD) + 34
			Kit.icon(self, icon_idx, Vector2(size.x * 0.5 - w * 0.5 + 11, size.y * 0.5), 24, Color(accent.lightened(0.35), col.a))
			Kit.text(self, caption, Vector2(size.x * 0.5 - w * 0.5 + 32, size.y * 0.5 + fs * 0.35), fs, col, 0, Kit.BOLD)
	elif icon_idx >= 0:
		Kit.icon(self, icon_idx, size * 0.5, minf(size.x, size.y) * 0.56, Color(accent.lightened(0.35), col.a))
	else:
		var y := size.y * 0.5 + fs * 0.35 - (9 if sub != "" else 0)
		Kit.text(self, caption, Vector2(size.x * 0.5, y), fs, col, 1, Kit.BOLD)
		if sub != "":
			Kit.text(self, sub, Vector2(size.x * 0.5, y + 20), 14, Color(Kit.DIM, col.a), 1)
