class_name Hud
extends CanvasLayer
## Gefechtsanzeige: Fähigkeiten oben links, Rohstoffe oben Mitte, Karte oben rechts,
## Baukarten unten, Befehle unten rechts, Auswahl-Kürzel am linken Rand.

const CARD_H := 92.0

var view: BattleView
var root := Control.new()
var abilities: Array[UiButton] = []
var cards: Array[UiButton] = []
var chips: Array[UiButton] = []
var res := Control.new()
var note := Control.new()
var mini := Control.new()
var up_btn: UiButton
var up_panel := Control.new()
var up_tiles: Array[UiButton] = []
var info := Control.new()
var form_btn: UiButton
var box_btn: UiButton
var speed_btn: UiButton
var pause_btn: UiButton
var cmd: Array[UiButton] = []
var pause_box: Control
var msg := ""
var msg_t := 0.0
var msg_col := Kit.TEXT
var info_ship: ShipDef
var info_unit: Unit
var info_t := 0.0
var alarm_pos := Vector2.ZERO
var alarm_t := 0.0
var _beat := 0.0
var _m := Vector4.ZERO
var _tip := 0
var _tip_wait := 2.5

const TIPS := [
	"Tippe unten auf ein Schiff, um es zu bauen. Lange drücken zeigt Details.",
	"Tippe links auf „Alle“ und dann auf die Karte: Die Flotte fliegt dorthin.",
	"Links unten baust du die Werft aus. Bergbau lohnt sich zuerst.",
	"Nimm die Relaisstationen in der Mitte ein. Sie bringen Erz und Energie.",
	"Lange drücken und ziehen wählt mit einem Rahmen aus. Zwei Finger zoomen.",
	"Zerstöre die rote Werft, um das System zu erobern.",
]


func _ready() -> void:
	layer = 5
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for i in 4:
		var b := UiButton.new("", -1, _ability.bind(i))
		b.painter = _paint_ability.bind(i)
		b.held.connect(func() -> void: toast("%s: %s" % [Catalog.ABILITIES[i].title, Catalog.ABILITIES[i].hint], Kit.TEXT, 4.0))
		abilities.append(b)
		root.add_child(b)
	for i in 8:
		var b := UiButton.new("", -1, _card.bind(i))
		b.painter = _paint_card.bind(i)
		b.held.connect(_card_held.bind(i))
		cards.append(b)
		root.add_child(b)
	var kinds := [Atlas.IC_ALL, Atlas.IC_SMALL, Atlas.IC_MID, Atlas.IC_LARGE]
	for i in 4:
		var b := UiButton.new("", kinds[i], _chip.bind(i))
		b.painter = _paint_chip.bind(i)
		chips.append(b)
		root.add_child(b)
	up_btn = UiButton.new("", -1, toggle_upgrades)
	up_btn.painter = _paint_up_button
	root.add_child(up_btn)
	cmd = [
		UiButton.new("Angriff", Atlas.IC_ATTACK, _order.bind(0)),
		UiButton.new("Halten", Atlas.IC_HOLD, _order.bind(1)),
		UiButton.new("Rückzug", Atlas.IC_RETREAT, _order.bind(2)),
	]
	cmd[0].accent = Kit.RED
	cmd[2].accent = Kit.GOLD
	form_btn = UiButton.new("Linie", Atlas.IC_F_LINE, _next_formation)
	box_btn = UiButton.new("Rahmen", Atlas.IC_SELECT, func() -> void:
		view.box_mode = not view.box_mode
		if view.box_mode:
			toast("Ziehe einen Rahmen um deine Schiffe")
		refresh())
	for b: UiButton in cmd + [form_btn, box_btn]:
		root.add_child(b)
	speed_btn = UiButton.new("", Atlas.IC_SPEED, func() -> void:
		view.speed = 1.0 if view.speed > 1.0 else 2.0
		speed_btn.active = view.speed > 1.0
		speed_btn.queue_redraw())
	pause_btn = UiButton.new("", Atlas.IC_PAUSE, pause)
	root.add_child(speed_btn)
	root.add_child(pause_btn)
	for c: Control in [res, note, info]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(c)
	mini.gui_input.connect(_mini_input)
	root.add_child(mini)
	res.draw.connect(_draw_res)
	note.draw.connect(_draw_note)
	info.draw.connect(_draw_info)
	mini.draw.connect(_draw_mini)
	up_panel.visible = false
	up_panel.draw.connect(func() -> void:
		Kit.panel(up_panel, Rect2(Vector2.ZERO, up_panel.size), Color(0.02, 0.07, 0.12, 0.95), Kit.LINE, 12)
		Kit.text(up_panel, "WERFT AUSBAUEN", Vector2(18, 28), 17, Kit.CYAN, 0, Kit.BOLD))
	root.add_child(up_panel)
	for i in 6:
		var b := UiButton.new("", -1, _upgrade.bind(i))
		b.painter = _paint_upgrade.bind(i)
		up_tiles.append(b)
		up_panel.add_child(b)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	_m = App.margins()
	var l := _m.x
	var r := s.x - _m.z
	var b := s.y - _m.w
	for i in 4:
		_place(abilities[i], Rect2(l + i * 82, _m.y, 78, 78))
	_place(res, Rect2(s.x * 0.5 - 190, _m.y, 380, 46))
	_place(note, Rect2(s.x * 0.5 - 330, _m.y + 54, 660, 70))
	_place(mini, Rect2(r - 204, _m.y, 204, 112))
	_place(pause_btn, Rect2(r - 204 - 58, _m.y, 52, 52))
	_place(speed_btn, Rect2(r - 204 - 58, _m.y + 58, 52, 52))
	for i in 4:
		_place(chips[i], Rect2(l, _m.y + 112 + i * 70, 66, 64))
	_place(up_btn, Rect2(l, b - CARD_H, 150, CARD_H))
	# Rechts drei Befehle, darüber Formation und Rahmen.
	var cw := 82.0
	for i in 3:
		_place(cmd[i], Rect2(r - (3 - i) * (cw + 6) + 6, b - CARD_H, cw, CARD_H))
	_place(form_btn, Rect2(r - cw, b - CARD_H - 78, cw, 72))
	_place(box_btn, Rect2(r - cw * 2 - 6, b - CARD_H - 78, cw, 72))
	var x0 := l + 158
	var x1 := r - 3 * (cw + 6) - 2
	var w := minf(136.0, (x1 - x0 - 7 * 6) / 8.0)
	var off := (x1 - x0 - (w * 8 + 42)) * 0.5
	for i in 8:
		_place(cards[i], Rect2(x0 + off + i * (w + 6), b - CARD_H, w, CARD_H))
	_place(up_panel, Rect2(l, b - CARD_H - 8 - 262, 612, 262))
	for i in 6:
		_place(up_tiles[i], Rect2(12 + (i % 3) * 197, 40 + (i / 3) * 108, 192, 102))
	_place(info, Rect2(clampf(s.x * 0.5 - 220, l, r), b - CARD_H - 160, 440, 150))


func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size
	c.queue_redraw()


## Berührt dieser Punkt ein Bedienelement?
func covers(p: Vector2) -> bool:
	if pause_box != null:
		return true
	var list: Array = [up_btn, mini, pause_btn, speed_btn, form_btn, box_btn] + abilities + cards + chips + cmd
	if up_panel.visible:
		list.append(up_panel)
	for c: Control in list:
		if c.visible and c.get_global_rect().grow(3).has_point(p):
			return true
	return false


func _process(dt: float) -> void:
	if view.over:
		root.visible = false
		return
	msg_t = maxf(0.0, msg_t - dt)
	alarm_t = maxf(0.0, alarm_t - dt)
	if info_t > 0.0:
		info_t -= dt
		if info_t <= 0.0:
			info_ship = null
			info_unit = null
			info.queue_redraw()
	if App.settings.tips and _tip < TIPS.size():
		_tip_wait -= dt
		if _tip_wait <= 0.0 and msg_t <= 0.0:
			toast(TIPS[_tip], Kit.TEXT, 6.5)
			_tip += 1
			_tip_wait = 13.0
			if _tip == TIPS.size():
				App.settings.tips = false
				App.save_settings()
	_beat -= dt
	if _beat <= 0.0:
		_beat = 0.12
		refresh()


func refresh() -> void:
	for c: Control in [res, note, mini, up_btn] + abilities + cards + chips:
		c.queue_redraw()
	box_btn.active = view.box_mode
	box_btn.queue_redraw()
	if up_panel.visible:
		for t in up_tiles:
			t.queue_redraw()
	if info_unit != null:
		info.queue_redraw()


func toast(s: String, col := Kit.TEXT, secs := 3.0) -> void:
	msg = s
	msg_col = col
	msg_t = secs
	note.queue_redraw()


func alarm(p: Vector2, s: String) -> void:
	alarm_pos = p
	alarm_t = 5.0
	toast(s, Kit.RED, 3.0)
	Sfx.play("alarm", 0.5)
	Sfx.buzz(60)


# ------------------------------------------------------------------ Aktionen

func _ability(i: int) -> void:
	var a := Catalog.ABILITIES[i]
	var sim := view.sim
	if view.aiming == i:
		view.aiming = -1
		refresh()
		return
	if not sim.can_ability(0, i):
		var ts := sim.teams[0]
		if ts.levels[Catalog.Up.REACTOR] < a.reactor_level:
			toast("%s braucht Reaktor Stufe %d" % [a.title, a.reactor_level])
		elif ts.energy < a.energy:
			toast("Zu wenig Energie für %s" % a.title)
		else:
			toast("%s lädt noch" % a.title)
		Sfx.play("deny", 0.6)
		return
	if a.targeted:
		if i == Catalog.Ab.JUMP and view.selected().is_empty():
			toast("Wähle erst Schiffe für den Sprung aus")
			return
		view.aiming = i
		toast(a.hint, Kit.GOLD, 5.0)
	else:
		sim.ability(0, i)
		toast(a.title + "!", Kit.CYAN, 1.5)
	refresh()


func _card(i: int) -> void:
	var sim := view.sim
	var d := Catalog.SHIPS[i]
	if sim.build(0, i):
		Sfx.buzz(12)
	else:
		var ts := sim.teams[0]
		if ts.levels[Catalog.Up.YARD] < d.yard_level:
			toast("%s braucht Werft Stufe %d" % [d.title, d.yard_level])
		elif ts.ore < d.cost:
			toast("Zu wenig Erz für %s" % d.title)
		elif ts.queue.size() >= TeamState.QUEUE_MAX:
			toast("Bauliste ist voll")
		else:
			toast("Flottenlimit erreicht: Kommando ausbauen")
		Sfx.play("deny", 0.6)
	refresh()


## Lange drücken: laufenden Auftrag abbrechen, sonst Details zeigen.
func _card_held(i: int) -> void:
	if view.sim.cancel_build(0, i):
		toast("%s abgebrochen, Erz erstattet" % Catalog.SHIPS[i].title)
		refresh()
		return
	info_ship = Catalog.SHIPS[i]
	info_unit = null
	info_t = 6.0
	info.queue_redraw()


func show_unit(u: Unit) -> void:
	info_unit = u
	info_ship = u.def
	info_t = 4.0
	info.queue_redraw()


func _chip(i: int) -> void:
	var list: Array[Unit] = []
	for u in view.sim.warships(0):
		if i == 0 or u.def.tier == i - 1:
			list.append(u)
	var same := list.size() > 0 and list.size() == view.selected().size() and list[0].selected
	view.select([] as Array[Unit] if same else list)


func _order(i: int) -> void:
	if view.command_group().is_empty():
		toast("Noch keine Schiffe")
		return
	var who := "Auswahl" if not view.selected().is_empty() else "Ganze Flotte"
	match i:
		0:
			view.command_attack()
			toast(who + " greift an", Kit.RED, 1.5)
		1:
			view.command_hold()
			toast(who + " hält Position", Kit.TEXT, 1.5)
		2:
			view.command_retreat()
			toast(who + " zieht sich zur Werft zurück", Kit.GOLD, 1.5)
	Sfx.buzz(15)


func _next_formation() -> void:
	var f := (view.formation + 1) % 3
	form_btn.caption = Formation.TITLES[f]
	form_btn.icon_idx = [Atlas.IC_F_LINE, Atlas.IC_F_WEDGE, Atlas.IC_F_BLOCK][f]
	view.set_formation(f as Formation.Type)
	form_btn.queue_redraw()


func toggle_upgrades() -> void:
	up_panel.visible = not up_panel.visible
	refresh()


func _upgrade(i: int) -> void:
	var ts := view.sim.teams[0]
	if view.sim.upgrade(0, i):
		Sfx.buzz(20)
	elif ts.upgrade_cost(i) == 0:
		toast("Höchste Stufe erreicht")
	elif ts.up_left[i] > 0:
		toast("Ausbau läuft schon")
	else:
		toast("Zu wenig Erz")
		Sfx.play("deny", 0.6)
	refresh()


func pause() -> void:
	if pause_box != null or view.over:
		return
	view.running = false
	pause_box = Dialog.make("Pause", view.cfg.get("title", ""), [
		["Weiter", Kit.CYAN, _resume],
		["Ton: an" if App.settings.sound else "Ton: aus", Kit.LINE, _toggle_sound],
		["Rückzug aus dem Gefecht", Kit.GOLD, func() -> void:
			_resume()
			view.give_up()],
	])
	add_child(pause_box)


func _toggle_sound() -> void:
	App.settings.sound = not App.settings.sound
	App.settings.music = App.settings.sound
	App.save_settings()
	Sfx.music()
	_resume()
	pause()


func _resume() -> void:
	if pause_box != null:
		pause_box.queue_free()
		pause_box = null
	view.running = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if pause_box == null:
			pause()
		elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
			_resume()


# ------------------------------------------------------------------ Zeichnen

func _paint_ability(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var a := Catalog.ABILITIES[i]
	var ts := view.sim.teams[0]
	var open := ts.levels[Catalog.Up.REACTOR] >= a.reactor_level
	var ready := view.sim.can_ability(0, i)
	Kit.panel(b, r, Color(0.03, 0.11, 0.2, 0.85), Kit.LINE, 8)
	var c := r.get_center()
	var ring := Kit.GOLD if view.aiming == i else (Kit.CYAN if ready else Color(Kit.LINE, 0.8))
	b.draw_circle(c, 31, Color(0.05, 0.2, 0.34, 0.9) if ready or down else Color(0.02, 0.07, 0.13, 0.9))
	b.draw_arc(c, 32, 0, TAU, 40, ring, 3, true)
	if not open:
		Kit.icon(b, Atlas.IC_LOCK, c - Vector2(0, 5), 24, Color(Kit.DIM, 0.6))
		Kit.text(b, "Reaktor %d" % a.reactor_level, c + Vector2(0, 21), 11, Color(Kit.DIM, 0.8), 1)
		return
	Kit.icon(b, Atlas.NAMES[a.icon], c - Vector2(0, 3), 36, Color.WHITE if ready else Color(1, 1, 1, 0.4))
	if ts.ability_cd[i] > 0.0:
		b.draw_arc(c, 27, -PI / 2, -PI / 2 + TAU * ts.ability_cd[i] / a.cooldown, 32, Color(Kit.CYAN, 0.5), 7, true)
		Kit.text(b, str(ceili(ts.ability_cd[i])), c + Vector2(0, 8), 22, Color.WHITE, 1, Kit.BOLD)
	else:
		Kit.text(b, str(int(a.energy)), c + Vector2(0, 27), 13, Kit.GOLD if ts.energy >= a.energy else Kit.RED, 1, Kit.BOLD)


func _draw_res() -> void:
	var ts := view.sim.teams[0]
	Kit.panel(res, Rect2(Vector2.ZERO, res.size), Kit.PANEL, Kit.LINE, 12)
	Kit.icon(res, Atlas.IC_ORE, Vector2(28, 23), 30)
	Kit.text(res, Kit.num(ts.ore), Vector2(48, 31), 23, Kit.TEXT, 0, Kit.BOLD)
	Kit.icon(res, Atlas.IC_ENERGY, Vector2(158, 23), 26, Kit.GOLD)
	Kit.text(res, "%d" % ts.energy, Vector2(176, 31), 21, Kit.TEXT, 0, Kit.BOLD)
	res.draw_rect(Rect2(176, 36, 62, 4), Color(1, 1, 1, 0.12))
	res.draw_rect(Rect2(176, 36, 62 * ts.energy / ts.energy_max(), 4), Kit.GOLD)
	Kit.icon(res, Atlas.IC_CAP, Vector2(268, 23), 26, Kit.CYAN)
	var full := ts.supply_used + ts.supply_queued >= ts.supply_max - 2
	Kit.text(res, "%d/%d" % [ts.supply_used + ts.supply_queued, ts.supply_max], Vector2(286, 31), 21, Kit.GOLD if full else Kit.TEXT, 0, Kit.BOLD)


func _draw_note() -> void:
	if msg_t <= 0.0:
		var ts := view.sim.teams[0]
		if not ts.reserve.is_empty():
			Kit.text(note, "Nachschub unterwegs: %d Schiffe, nächster Sprung in %d s" % [ts.reserve.size(), ceili(maxf(0, view.sim.reserve_time(0) - ts.reserve_t))], Vector2(note.size.x * 0.5, 18), 15, Kit.DIM, 1)
		return
	var a := minf(1.0, msg_t * 3.0)
	var w := minf(Kit.text_w(msg, 17), 620.0)
	var c := note.size.x * 0.5
	Kit.panel(note, Rect2(c - w * 0.5 - 16, 0, w + 32, 34), Color(0.02, 0.06, 0.1, 0.8 * a), Color(msg_col, 0.6 * a), 8)
	Kit.text(note, msg, Vector2(c - w * 0.5, 23), 17, Color(msg_col, a), 0, Kit.FONT, 640)


func _paint_card(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var d := Catalog.SHIPS[i]
	var ts := view.sim.teams[0]
	var open := ts.levels[Catalog.Up.YARD] >= d.yard_level
	var ok := view.sim.can_build(0, i)
	Kit.panel(b, r, Color(0.05, 0.28, 0.5, 0.92) if ok else Color(0.03, 0.12, 0.21, 0.92), Kit.CYAN if down else (Color("2f9bd6") if ok else Color(Kit.LINE, 0.5)), 8)
	var tint := Color.WHITE if ok else (Color(0.6, 0.7, 0.8, 0.75) if open else Color(0.35, 0.45, 0.55, 0.5))
	Kit.icon(b, Atlas.NAMES["b_" + d.id], Vector2(r.size.x * 0.5, 40), r.size.x * [0.42, 0.5, 0.62, 0.62, 0.72, 0.74, 0.8, 0.86][i], tint)
	Kit.text(b, _short(d.title, r.size.x), Vector2(7, 15), 11, Color(Kit.TEXT, 0.85 if open else 0.45))
	if not open:
		Kit.icon(b, Atlas.IC_LOCK, Vector2(16, r.size.y - 14), 15, Kit.DIM)
		Kit.text(b, "Werft %d" % d.yard_level, Vector2(27, r.size.y - 9), 13, Kit.DIM)
		return
	Kit.icon(b, Atlas.IC_ORE, Vector2(r.size.x - 9 - Kit.text_w(Kit.num(d.cost), 16, Kit.BOLD) - 11, r.size.y - 15), 17)
	Kit.text(b, Kit.num(d.cost), Vector2(r.size.x - 9, r.size.y - 9), 16, Kit.TEXT if ts.ore >= d.cost else Kit.RED, 2, Kit.BOLD)
	for k in d.tier + 1:
		var p := Vector2(12 + k * 9, r.size.y - 14)
		b.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4), p + Vector2(4, 0), p + Vector2(0, 4), p + Vector2(-4, 0)]), Color(Kit.CYAN, 0.7))
	var n := 0
	var best := 0.0
	for j in ts.queue:
		if j.ship == i:
			n += 1
			best = maxf(best, j.t / j.total)
	if n > 0:
		b.draw_rect(Rect2(4, r.size.y - 30, (r.size.x - 8), 4), Color(0, 0, 0, 0.5))
		b.draw_rect(Rect2(4, r.size.y - 30, (r.size.x - 8) * best, 4), Kit.GREEN)
		b.draw_circle(Vector2(r.size.x - 14, 15), 11, Kit.GREEN)
		Kit.text(b, str(n), Vector2(r.size.x - 14, 20), 15, Color("04210f"), 1, Kit.BOLD)


func _short(s: String, w: float) -> String:
	return s if Kit.text_w(s, 11) < w - 30 else s.left(int((w - 34) / 6.4)) + "."


func _paint_up_button(b: UiButton, r: Rect2, down: bool) -> void:
	var ts := view.sim.teams[0]
	var ok := 0
	var run := 0.0
	for i in 6:
		if view.sim.can_upgrade(0, i):
			ok += 1
		if ts.up_left[i] > 0:
			run = maxf(run, 1.0 - ts.up_left[i] / Catalog.UPGRADES[i].times[ts.levels[i] - 1])
	Kit.panel(b, r, Color(0.02, 0.30, 0.33, 0.92) if ok > 0 or down else Color(0.02, 0.17, 0.2, 0.92), Color("37d6c8") if up_panel.visible or ok > 0 else Color("1f7f80"), 10, 2)
	Kit.icon(b, Atlas.IC_YARD, Vector2(26, 28), 28, Color.WHITE)
	Kit.text(b, "Ausbau", Vector2(48, 35), 21, Kit.TEXT, 0, Kit.BOLD)
	Kit.icon(b, Atlas.IC_MINING, Vector2(22, 62), 20, Kit.DIM)
	Kit.text(b, str(ts.drones), Vector2(36, 68), 17, Kit.TEXT)
	Kit.icon(b, Atlas.IC_WEAPON, Vector2(74, 62), 20, Kit.DIM)
	Kit.text(b, "+%d%%" % roundi((ts.damage_factor() - 1.0) * 100), Vector2(88, 68), 17, Kit.TEXT)
	if run > 0.0:
		b.draw_rect(Rect2(10, r.size.y - 12, r.size.x - 24, 4), Color(0, 0, 0, 0.5))
		b.draw_rect(Rect2(10, r.size.y - 12, (r.size.x - 24) * run, 4), Kit.GREEN)
	if ok > 0:
		b.draw_circle(Vector2(r.size.x - 15, 15), 10, Kit.GREEN)
		Kit.text(b, str(ok), Vector2(r.size.x - 15, 20), 14, Color("04210f"), 1, Kit.BOLD)


func _paint_upgrade(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var d := Catalog.UPGRADES[i]
	var ts := view.sim.teams[0]
	var c := ts.upgrade_cost(i)
	var ok := view.sim.can_upgrade(0, i)
	var run := ts.up_left[i] > 0.0
	Kit.panel(b, r, Color(0.05, 0.28, 0.45, 0.95) if ok or down else Color(0.03, 0.11, 0.18, 0.95), Kit.CYAN if ok else Color(Kit.LINE, 0.5), 8)
	Kit.icon(b, Atlas.NAMES[d.icon], Vector2(26, 26), 30, Kit.CYAN if ok or run else Kit.DIM)
	Kit.text(b, d.title, Vector2(48, 24), 18, Kit.TEXT, 0, Kit.BOLD)
	for k in d.max_level():
		b.draw_rect(Rect2(48 + k * 15, 31, 12, 5), Kit.CYAN if k < ts.levels[i] else Color(1, 1, 1, 0.14))
	Kit.paragraph(b, d.effect, Rect2(12, 43, r.size.x - 20, 36), 13)
	if run:
		var f := 1.0 - ts.up_left[i] / d.times[ts.levels[i] - 1]
		b.draw_rect(Rect2(12, r.size.y - 14, r.size.x - 28, 6), Color(0, 0, 0, 0.5))
		b.draw_rect(Rect2(12, r.size.y - 14, (r.size.x - 28) * f, 6), Kit.GREEN)
	elif c == 0:
		Kit.text(b, "voll ausgebaut", Vector2(r.size.x - 12, r.size.y - 9), 13, Kit.GREEN, 2)
	else:
		Kit.icon(b, Atlas.IC_ORE, Vector2(r.size.x - 14 - Kit.text_w(Kit.num(c), 17, Kit.BOLD) - 12, r.size.y - 15), 18)
		Kit.text(b, Kit.num(c), Vector2(r.size.x - 14, r.size.y - 9), 17, Kit.TEXT if ts.ore >= c else Kit.RED, 2, Kit.BOLD)


func _paint_chip(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var n := 0
	var sel := 0
	for u in view.sim.warships(0):
		if i == 0 or u.def.tier == i - 1:
			n += 1
			if u.selected:
				sel += 1
	var on := n > 0 and sel == n
	Kit.panel(b, r, Color(Kit.GREEN, 0.28) if on or down else Color(0.03, 0.11, 0.2, 0.8), Kit.GREEN if sel > 0 else Color(Kit.LINE, 0.9 if n > 0 else 0.4), 8)
	Kit.icon(b, b.icon_idx, Vector2(r.size.x * 0.5, 24), 30, Color(1, 1, 1, 0.95 if n > 0 else 0.35))
	Kit.text(b, "%s %d" % [["Alle", "Klein", "Mittel", "Groß"][i], n], Vector2(r.size.x * 0.5, 57), 13, Color(Kit.TEXT, 1.0 if n > 0 else 0.4), 1)


func _draw_mini() -> void:
	var sim := view.sim
	var r := Rect2(Vector2.ZERO, mini.size)
	Kit.panel(mini, r, Color(0.01, 0.03, 0.06, 0.88), Kit.LINE, 8)
	var k := minf((r.size.x - 10) / sim.size.x, (r.size.y - 10) / sim.size.y)
	var o := (r.size - sim.size * k) * 0.5
	for a in sim.rocks:
		if a.ore > 50:
			mini.draw_rect(Rect2(o + a.pos * k - Vector2(1.5, 1.5), Vector2(3, 3)), Color(Kit.ORE, 0.8))
	for cp in sim.points:
		mini.draw_arc(o + cp.pos * k, 6, 0, TAU, 16, Kit.team_color(cp.owner), 2.5, true)
	for u in sim.units:
		if u.team == 1 and not u.seen:
			continue
		var s: float = [2.0, 3.2, 5.0, 10.0][u.def.tier]
		if u.def.role == ShipDef.Role.DRONE:
			continue
		mini.draw_rect(Rect2(o + u.pos * k - Vector2(s, s) * 0.5, Vector2(s, s)), Color("9dffce") if u.selected else Kit.TEAM[u.team])
	var v := view._view_rect
	mini.draw_rect(Rect2(o + v.position * k, v.size * k).intersection(r.grow(-3)), Color(1, 1, 1, 0.7), false, 1.5)
	if alarm_t > 0.0 and fmod(alarm_t, 0.5) > 0.2:
		mini.draw_arc(o + alarm_pos * k, 11, 0, TAU, 20, Kit.RED, 3, true)


func _mini_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventMouseMotion and e.button_mask != 0):
		var sim := view.sim
		var k := minf((mini.size.x - 10) / sim.size.x, (mini.size.y - 10) / sim.size.y)
		var o := (mini.size - sim.size * k) * 0.5
		view.cam_pos = (e.position - o) / k
		view._inertia = Vector2.ZERO


func _draw_info() -> void:
	if info_ship == null:
		return
	var d := info_ship
	var r := Rect2(Vector2.ZERO, info.size)
	var foe := info_unit != null
	Kit.panel(info, r, Color(0.02, 0.07, 0.12, 0.95), Kit.RED if foe else Kit.CYAN, 12)
	Kit.icon(info, Atlas.NAMES[("r_" if foe else "b_") + d.id], Vector2(74, 62), 112)
	Kit.text(info, d.title, Vector2(148, 30), 21, Kit.TEXT, 0, Kit.BOLD)
	Kit.paragraph(info, d.hint, Rect2(148, 36, 280, 50), 14)
	var hull := info_unit.hull if foe else d.hull
	var sh := info_unit.shield if foe else d.shield
	var dps := 0.0
	for w in d.weapons:
		dps += w.damage * w.burst / (w.cooldown + w.burst_gap * (w.burst - 1))
	Kit.text(info, "Hülle %s   Schild %s   Schaden/s %d" % [Kit.num(maxf(0, hull)), Kit.num(sh), dps * d.count], Vector2(16, 114), 14, Kit.TEXT)
	var good := []
	if not d.weapons.is_empty():
		var v := d.weapons[0].versus
		for i in 3:
			if v[i] >= 1.0:
				good.append(["kleine", "mittlere", "große"][i])
	Kit.text(info, "Stark gegen: %s   Reichweite %d   Limit %d" % [", ".join(good) if good else "nichts", d.reach(), d.supply], Vector2(16, 136), 14, Kit.DIM)
