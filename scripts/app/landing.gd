class_name Landing
extends Node
## Zeigt den Bodenkampf (boden/, Original in tools/boden/) mitten im Hauptspiel und räumt danach wieder auf.

signal done(report: Dictionary)   ## leer: abgebrochen
signal up                         ## kurz hinauf in den Weltraum, der Bodenkampf wartet solange

const SCENE := "res://boden/gefecht.tscn"
const METAS: Array[String] = ["orbit", "einsatz", "gelandet", "volk", "haerte", "welt", "wurf", "karte", "auftrag", "bericht"]

var order := {}
var field: Node
var report := {}
var ready_to_play := false
var held := false                 ## Der Spieler ist oben, hier unten ist Pause.
var _seen: Array[CanvasLayer] = []
var _veil := CanvasLayer.new()
var _old := {}


func _init(what: Dictionary) -> void:
	order = what


func _ready() -> void:
	_take_screen()
	_curtain()
	_begin()


## Fenster, Eingabe und Ton so, wie der Boden sie braucht.
func _take_screen() -> void:
	var win := get_window()
	_old = {"size": win.content_scale_size, "msaa": get_viewport().msaa_3d, "touch": Input.emulate_touch_from_mouse, "mouse": Input.emulate_mouse_from_touch, "title": win.title}
	# Auf dem Handy ist alles größer und die Grafik sparsamer, siehe finger.gd.
	var small := OS.has_feature("mobile") or Engine.has_meta("finger")
	win.content_scale_size = Vector2i(1108, 623) if small else Vector2i(1440, 810)
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if small else Viewport.MSAA_4X
	RenderingServer.directional_shadow_atlas_set_size(2048 if small else 4096, true)
	if small:
		Input.emulate_mouse_from_touch = true
	Input.emulate_touch_from_mouse = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Sfx.hush(true)


## Der Spieler wechselt nach oben oder kommt zurück. Unten bleibt alles, wie es ist.
func hold(on: bool) -> void:
	if held == on or field == null:
		return
	held = on
	field.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	field.set("visible", not on)
	if on:
		field.get("pilot").leave()
		_seen.clear()
		for l: CanvasLayer in field.find_children("*", "CanvasLayer", true, false):
			if l.visible:
				_seen.append(l)
				l.visible = false
		_give_screen()
	else:
		for l in _seen:
			if is_instance_valid(l):
				l.visible = true
		_take_screen()
		field.mouse.shape = ""   # Der eigene Mauszeiger muss neu gesetzt werden.
	get_viewport().disable_3d = on


## Lufthoheit über dem Schlachtfeld, von 0 bis 1.
func air(share: float) -> void:
	if field != null and not held:
		field.air = share


func news(s: String, good: bool) -> void:
	if field != null and not held:
		field.life.news(s, Color("62e3a7") if good else Color("ff7a6b"))


func _curtain() -> void:
	_veil.layer = 50
	add_child(_veil)
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.add_child(c)
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.008, 0.012, 0.02))
		var m := c.size * 0.5
		Kit.text(c, "LANDUNG AUF %s" % str(order.get("name", "")).to_upper(), m, 46, Kit.TEXT, 1, Kit.TITLE)
		Kit.text(c, "Die Truppen gehen an Bord der Fregatte", m + Vector2(0, 34), 18, Kit.DIM, 1))


func _begin() -> void:
	report = {}
	ready_to_play = false
	_veil.visible = true
	# Zwei Bilder Zeit, damit der Vorhang wirklich zu sehen ist, bevor der Aufbau das Spiel kurz anhält.
	await get_tree().process_frame
	await get_tree().process_frame
	if field != null:
		field.queue_free()
		field = null
		await get_tree().process_frame
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var tree := get_tree()
	for m in METAS:
		if tree.has_meta(m):
			tree.remove_meta(m)
	tree.set_meta("orbit", true)
	tree.set_meta("einsatz", order)
	field = (load(SCENE) as PackedScene).instantiate()
	field.connect("round_over", func(r: Dictionary) -> void: report = r)
	field.connect("go_home", func() -> void: done.emit.call_deferred(report))
	field.connect("land_again", _begin, CONNECT_DEFERRED)
	field.connect("go_up", func() -> void: up.emit.call_deferred())
	add_child(field)
	_veil.visible = false
	ready_to_play = true


func _exit_tree() -> void:
	if not held:
		_give_screen()
	get_viewport().disable_3d = false
	for m in METAS:
		if get_tree().has_meta(m):
			get_tree().remove_meta(m)


func _give_screen() -> void:
	var win := get_window()
	win.content_scale_size = _old.size
	win.title = _old.title
	get_viewport().msaa_3d = _old.msaa
	Input.emulate_touch_from_mouse = _old.touch
	Input.emulate_mouse_from_touch = _old.mouse
	get_viewport().scaling_3d_scale = 1.0
	for shape: int in [Input.CURSOR_ARROW]:
		Input.set_custom_mouse_cursor(null, shape)
	RenderingServer.directional_shadow_atlas_set_size(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size"), true)
	App.set_rate()
	Sfx.hush(false)
