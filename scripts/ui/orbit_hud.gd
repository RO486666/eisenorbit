class_name OrbitHud
extends CanvasLayer
## Nach dem Sieg im Weltraum: Das System gehört der Flotte, am Boden sitzen noch Garnisonen.
## Der Spieler fährt über die Karte, klickt Planeten an und landet.

signal land(info: WorldInfo)
signal leave
signal dive                     ## zurück zum laufenden Bodenkampf

var view: BattleView
var card := PlanetCard.new()
var marks := Control.new()
var news := ""
var news_t := 0.0
var news_col := Kit.GREEN
var _menu: UiButton
var _down: UiButton
var _order: UiButton            ## neue Fregatte, wenn keine mehr da ist
var _clock := 0.0


func _init(v: BattleView) -> void:
	view = v
	layer = 6


func _ready() -> void:
	scale = Vector2.ONE * App.hud_scale()
	marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks)
	add_child(marks)
	_menu = UiButton.new("Menü", -1, func() -> void: leave.emit())
	_menu.accent = Kit.LINE
	add_child(_menu)
	_down = UiButton.new("Zum Boden: %s" % view.front, -1, func() -> void: dive.emit())
	_down.accent = Kit.AMBER
	_down.lamp = true
	_down.visible = view.front != ""
	add_child(_down)
	_order = UiButton.new("Fregatte anfordern: %d Erz" % view.frigate_price(), -1, func() -> void:
		view.order_frigate()
		_order.visible = false
		tell("Eine neue Fregatte ist da, ihr könnt landen")
		if card.visible:
			view.fill_card(card, card.info.cell))
	_order.accent = Kit.AMBER
	_order.lamp = true
	_order.visible = view.front == "" and view.frigate(0) == null
	add_child(_order)
	card.land.connect(func(w: WorldInfo) -> void: land.emit(w))
	add_child(card)
	get_viewport().size_changed.connect(_layout)
	view.picked_world.connect(show_world)
	_layout()


func _layout() -> void:
	var s := Kit.room(marks)
	_menu.position = Vector2(16, 14)
	_menu.size = Vector2(120, 48)
	_down.position = Vector2(s.x * 0.5 - 170, 126)
	_down.size = Vector2(340, 50)
	_order.position = Vector2(s.x * 0.5 - 170, s.y - 80)
	_order.size = _down.size
	card.position = Vector2(s.x - card.size.x - 16, maxf(14.0, (s.y - card.size.y) * 0.5))


func tell(s: String, col := Kit.GREEN, secs := 6.0) -> void:
	news = s
	news_col = col
	news_t = secs


func show_world(c: int) -> void:
	if c < 0:
		card.close()
		return
	Sfx.play("click", 0.5)
	view.fill_card(card, c)
	_layout()
	# Der Planet rückt so weit nach links, dass der Steckbrief ihn nicht verdeckt.
	view.glide(view.world_rect(c).get_center() + Vector2(card.size.x * 0.5 * scale.x / maxf(view.zoom, 0.45), 0), maxf(view.zoom, 0.45))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		if card.visible:
			card.close()
		else:
			leave.emit()


func _process(dt: float) -> void:
	_clock += dt
	news_t = maxf(0.0, news_t - dt)
	marks.queue_redraw()


func _draw_marks() -> void:
	var s := Kit.room(marks)
	var left := view.worlds().filter(func(w: WorldInfo) -> bool: return w.held()).size()
	var all := view.worlds().filter(func(w: WorldInfo) -> bool: return w.folk != "").size()
	for w in view.worlds():
		var r := view.world_rect(w.cell)
		var at := view.to_screen(r.get_center()) / scale.x
		var rad := r.size.x * 0.5 * view.zoom / scale.x
		if at.x < -rad or at.y < -rad or at.x > s.x + rad or at.y > s.y + rad:
			continue
		var under := at + Vector2(0, rad + 24)
		if w.held():
			var beat := 0.5 + 0.5 * sin(_clock * 3.0 + w.cell)
			marks.draw_arc(at, rad + 7.0 + beat * 3.0, 0, TAU, 64, Color(Kit.RED, 0.45 + 0.4 * beat), 2.5, true)
			Kit.badge(marks, at + Vector2(rad, -rad) * 0.74, "!", Kit.RED, 18)
			if view.sim.cells[w.cell] == null:   # Die anderen tragen ihr Namensschild schon oben.
				Kit.text(marks, w.name, under + Vector2(0, 38), 18, Kit.TEXT, 1, Kit.BOLD)
			Kit.text(marks, w.type(), under, 16, Kit.TEXT, 1, Kit.BOLD)
			Kit.text(marks, "%d %s" % [w.heads(), "Mutanten" if w.folk == "schwarm" else "Kämpfer"], under + Vector2(0, 18), 15, Kit.RED.lightened(0.3), 1)
		else:
			var own := w.land() != WorldInfo.Land.NONE
			if own:
				Kit.icon(marks, Atlas.IC_CHECK, at + Vector2(rad, -rad) * 0.74, 20, Kit.GREEN)
			if view.sim.cells[w.cell] == null:
				Kit.text(marks, w.name, under + Vector2(0, 19), 16, Color(Kit.TEXT, 0.75), 1, Kit.BOLD)
			Kit.text(marks, w.type(), under, 15, Kit.DIM, 1)
		if card.visible and card.info == w:
			marks.draw_arc(at, rad + 15.0, 0, TAU, 64, Kit.AMBER, 2.0, true)
	var box := Rect2(s.x * 0.5 - 250, 12, 500, 66)
	for i in 2:
		Kit.glass(marks, box, Kit.GREEN)
	Kit.text(marks, "ORBIT GESICHERT", Vector2(s.x * 0.5, 42), 30, Kit.GREEN.lightened(0.3), 1, Kit.TITLE)
	Kit.text(marks, ("%d von %d Garnisonen halten noch. Klicke einen roten Planeten an" % [left, all]) if left > 0 else "Das ganze System gehört dir", Vector2(s.x * 0.5, 66), 16, Kit.TEXT, 1)
	if news_t > 0.0:
		Kit.text(marks, news, Vector2(s.x * 0.5, 112), 24, Color(news_col, minf(1.0, news_t)), 1, Kit.BOLD)
