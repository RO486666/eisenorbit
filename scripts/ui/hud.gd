class_name Hud
extends CanvasLayer
## Gefechtsanzeige: Fähigkeiten oben links, Rohstoffe oben Mitte, Karte oben rechts,
## Baukarten unten, Befehle unten rechts, Auswahl-Kürzel am linken Rand.

const CARD_H := 92.0

var view: BattleView
var root := Control.new()
var abilities: Array[UiButton] = []
var cards: Array[UiButton] = []
var tower_cards: Array[UiButton] = []
var tower_btn: UiButton
var rally_btn: UiButton
var rank_box: UiButton
var foe_icon := Control.new()    ## rotes Schiffsbild im Infofeld
var chips: Array[UiButton] = []
var res := Control.new()
var note := Control.new()
var mini := Control.new()
var mini_map := Control.new()   ## Sonnensystem darunter, ändert sich nur beim Erobern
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
var ice := false              ## pause_box ist das Eis nach dem Verlassen der App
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
	"Erobere Planeten: Halte Schiffe in seinem Ring, bis er ganz in deiner Farbe leuchtet.",
	"Mehr verbundene Planeten heißt höherer Rang. Damit werden bessere Schiffe frei.",
	"Planeten schirmen auch die Werft ab. Nimm dem Gegner erst sein System, dann seine Werft.",
	"„Türme“ links unten: Baue Geschütze bei deinen Planeten, am besten an der Front.",
	"„Sammeln“: Neue Schiffe springen dort aus dem Hyperraum, wenn der Punkt bei deinen Planeten liegt.",
	"Schneide den Gegner ab: Planeten ohne Route zu seiner Werft bringen ihm nichts.",
	"Lange drücken und ziehen wählt mit einem Rahmen aus. Zwei Finger zoomen.",
	"Greif von hinten an: Treffer ins Heck richten 40 % mehr Schaden an und legen oft den Antrieb lahm.",
	"Schiffe mit goldenen Sternen treffen besser und halten mehr aus. Bring sie zum Reparieren zurück.",
	"Zerstöre die rote Werft, um zu gewinnen.",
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
	for i in Catalog.SHIPS.size():
		var b := UiButton.new("", -1, _card.bind(i))
		b.painter = _paint_card.bind(i)
		b.held.connect(_card_held.bind(i))
		cards.append(b)
		root.add_child(b)
	for i in Catalog.TOWERS.size():
		var b := UiButton.new("", -1, _tower.bind(i))
		b.painter = _paint_tower.bind(i)
		b.visible = false
		tower_cards.append(b)
		root.add_child(b)
	tower_btn = UiButton.new("Türme", Atlas.IC_TOWER, toggle_towers)
	root.add_child(tower_btn)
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
	rally_btn = UiButton.new("Sammeln", Atlas.IC_FLAG, _rally)
	rally_btn.accent = Kit.GREEN
	for b: UiButton in cmd + [form_btn, box_btn, rally_btn]:
		root.add_child(b)
	speed_btn = UiButton.new("", Atlas.IC_SPEED, func() -> void:
		view.speed = 1.0 if view.speed > 1.0 else 2.0
		speed_btn.active = view.speed > 1.0
		speed_btn.queue_redraw())
	pause_btn = UiButton.new("", Atlas.IC_PAUSE, pause)
	root.add_child(speed_btn)
	root.add_child(pause_btn)
	foe_icon.material = ShaderMaterial.new()
	foe_icon.material.shader = preload("res://scripts/view/team_red.gdshader")
	foe_icon.draw.connect(_draw_foe_icon)
	info.add_child(foe_icon)
	rank_box = UiButton.new("", -1, _rank_info)
	rank_box.painter = func(_b: UiButton, _r: Rect2, _down: bool) -> void: _draw_rank()
	root.add_child(rank_box)
	for c: Control in [res, note, info, foe_icon]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if c != foe_icon:
			root.add_child(c)
	mini.gui_input.connect(_mini_input)
	mini_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	mini_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_map.show_behind_parent = true
	mini_map.draw.connect(_draw_mini_map)
	mini.add_child(mini_map)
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
	# Rohstoffe und Rang teilen sich den Platz zwischen Fähigkeiten und Pause.
	var free0 := l + 4 * 82 + 8
	var free1 := r - 204 - 58 - 8
	var rx := clampf(s.x * 0.5 - 190, free0, maxf(free0, free1 - 380 - 6 - 196))
	_place(res, Rect2(rx, _m.y, 380, 46))
	_place(rank_box, Rect2(rx + 386, _m.y, 196, 46))
	_place(note, Rect2(s.x * 0.5 - 330, _m.y + (72 if view.sim.domination else 54), 660, 70))
	_place(mini, Rect2(r - 204, _m.y, 204, 112))
	_place(pause_btn, Rect2(r - 204 - 58, _m.y, 52, 52))
	_place(speed_btn, Rect2(r - 204 - 58, _m.y + 58, 52, 52))
	for i in 4:
		_place(chips[i], Rect2(l, _m.y + 112 + i * 70, 66, 64))
	_place(up_btn, Rect2(l, b - CARD_H, 150, CARD_H))
	_place(tower_btn, Rect2(l, b - CARD_H - 72, 150, 64))
	# Rechts drei Befehle, darüber Formation und Rahmen.
	var cw := 82.0
	for i in 3:
		_place(cmd[i], Rect2(r - (3 - i) * (cw + 6) + 6, b - CARD_H, cw, CARD_H))
	_place(form_btn, Rect2(r - cw, b - CARD_H - 78, cw, 72))
	_place(box_btn, Rect2(r - cw * 2 - 6, b - CARD_H - 78, cw, 72))
	_place(rally_btn, Rect2(r - cw * 3 - 12, b - CARD_H - 78, cw, 72))
	var x0 := l + 158
	var x1 := r - 3 * (cw + 6) - 2
	var n := cards.size()
	var w := minf(136.0, (x1 - x0 - (n - 1) * 5) / n)
	var off := (x1 - x0 - (w * n + (n - 1) * 5)) * 0.5
	for i in n:
		_place(cards[i], Rect2(x0 + off + i * (w + 5), b - CARD_H, w, CARD_H))
	var tw := minf(270.0, (x1 - x0 - 12) / 3.0)
	for i in tower_cards.size():
		_place(tower_cards[i], Rect2(x0 + (x1 - x0 - tw * 3 - 12) * 0.5 + i * (tw + 6), b - CARD_H, tw, CARD_H))
	foe_icon.size = Vector2(148, 124)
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
	var list: Array = [rank_box, up_btn, tower_btn, mini, pause_btn, speed_btn, form_btn, box_btn, rally_btn] + abilities + cards + tower_cards + chips + cmd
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
			toast(TIPS[_tip] if _tip < TIPS.size() - 1 or not view.sim.domination else "Halte mehr Planeten als der Gegner, dann laufen seine Punkte ab.", Kit.TEXT, 6.5)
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
	for c: Control in [res, rank_box, note, mini, up_btn] + abilities + (cards if cards[0].visible else tower_cards) + chips:
		c.queue_redraw()
	rally_btn.active = view.aiming == BattleView.AIM_RALLY
	rally_btn.queue_redraw()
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
		view.placing = -1
		toast(a.hint, Kit.GOLD, 5.0)
	else:
		sim.ability(0, i)
		toast(a.title + "!", Kit.CYAN, 1.5)
	refresh()


## Wechselt die untere Leiste zwischen Schiffen und Türmen.
func toggle_towers() -> void:
	var on := cards[0].visible
	for c in cards:
		c.visible = not on
	for c in tower_cards:
		c.visible = on
	view.placing = -1
	tower_btn.active = on
	tower_btn.caption = "Schiffe" if on else "Türme"
	tower_btn.icon_idx = Atlas.IC_SHIP if on else Atlas.IC_TOWER
	tower_btn.queue_redraw()
	refresh()


func _tower(i: int) -> void:
	var d := view.sim.teams[0].fleet.towers[i]
	if view.placing == i:
		view.placing = -1
	elif view.sim.teams[0].ore < d.cost:
		toast("Zu wenig Erz für %s" % d.title)
		Sfx.play("deny", 0.6)
	else:
		view.placing = i
		view.aiming = -1
		toast("%s: Tippe auf einen freien Platz in einem grünen Gebiet" % d.title, Kit.GREEN, 5.0)
	refresh()


## Erklärt, was für den nächsten Rang fehlt.
func _rank_info() -> void:
	var sim := view.sim
	var ts := sim.teams[0]
	if ts.rank >= 5:
		toast("Höchster Rang erreicht, alle Schiffe sind frei", Kit.GOLD, 4.0)
		return
	var fresh := []
	for d in ts.ships:
		if d.rank == ts.rank + 1:
			fresh.append(d.title)
	var need := sim.map.need(ts.rank + 1)
	var how := "Halte %d verbundene Planeten, du hast %d." % [need, ts.sectors] if ts.sectors < need else "Läuft, halte deine Planeten."
	toast("Rang %d bringt %s. %s" % [ts.rank + 1, " und ".join(fresh), how], Kit.GOLD, 6.0)


func _rally() -> void:
	if view.aiming == BattleView.AIM_RALLY:
		view.aiming = -1
	else:
		view.aiming = BattleView.AIM_RALLY
		view.placing = -1
		toast("Tippe auf die Karte: Dort sammeln sich neue Schiffe", Kit.GREEN, 5.0)
	refresh()


func _card(i: int) -> void:
	var sim := view.sim
	var d := sim.teams[0].ships[i]
	if sim.build(0, i):
		Sfx.buzz(12)
	else:
		var ts := sim.teams[0]
		if ts.rank < d.rank:
			toast("%s braucht Rang %d: Halte %d verbundene Planeten" % [d.title, d.rank, sim.map.need(d.rank)], Kit.GOLD, 4.0)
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
		toast("%s abgebrochen, Erz erstattet" % view.sim.teams[0].ships[i].title)
		refresh()
		return
	info_ship = view.sim.teams[0].ships[i]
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
	view.set_formation((view.formation + 1) % 3 as Formation.Type)
	show_formation()


func show_formation() -> void:
	form_btn.caption = Formation.TITLES[view.formation]
	form_btn.icon_idx = [Atlas.IC_F_LINE, Atlas.IC_F_WEDGE, Atlas.IC_F_BLOCK][view.formation]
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
		["Zum Menü (Gefecht bleibt eingefroren)", Kit.LINE, _park],
		["Aufgeben", Kit.GOLD, func() -> void:
			_resume()
			view.give_up()],
	])
	add_child(pause_box)


func _park() -> void:
	view.freeze(true)
	view.parked.emit()


## Eis über allem: Das Bild steht, ein Tipp und es geht genau hier weiter.
func freeze() -> void:
	if view.over:
		return
	view.running = false
	if pause_box != null:
		if ice:
			return
		pause_box.queue_free()
	ice = true
	pause_box = Control.new()
	pause_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_box.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_box.draw.connect(_paint_ice.bind(pause_box))
	pause_box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed:
			_resume()
			view.thaw())
	var menu := UiButton.new("Zum Menü", -1, _park)
	menu.accent = Kit.LINE
	var s := get_viewport().get_visible_rect().size
	menu.position = Vector2(s.x * 0.5 - 90, s.y * 0.5 + 66)
	menu.size = Vector2(180, 54)
	pause_box.add_child(menu)
	add_child(pause_box)


func _paint_ice(c: Control) -> void:
	var s := c.size
	c.draw_rect(Rect2(-20, -20, s.x + 40, s.y + 40), Color(0.10, 0.28, 0.42, 0.20))
	for i in 12:   # Raureif an den Rändern
		var w := 9.0
		var col := Color(0.75, 0.93, 1.0, 0.20 * pow(1.0 - i / 12.0, 1.6))
		c.draw_rect(Rect2(i * w, i * w, s.x - i * w * 2.0, s.y - i * w * 2.0), col, false, w)
	var y := s.y * 0.5
	c.draw_rect(Rect2(0, y - 62, s.x, 112), Color(0.01, 0.05, 0.09, 0.72))
	c.draw_rect(Rect2(0, y - 62, s.x, 2), Color(0.6, 0.9, 1.0, 0.5))
	c.draw_rect(Rect2(0, y + 48, s.x, 2), Color(0.6, 0.9, 1.0, 0.5))
	Kit.text(c, "EINGEFROREN", Vector2(s.x * 0.5, y - 10), 38, Color(0.82, 0.96, 1.0), 1, Kit.TITLE)
	Kit.text(c, "Tippe, und es geht genau hier weiter", Vector2(s.x * 0.5, y + 28), 20, Kit.TEXT, 1)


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
	ice = false
	view.running = true


func _notification(what: int) -> void:
	# Während einer Benachrichtigung nimmt der Baum keine neuen Knoten an, darum aufgeschoben.
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			(pause if pause_box == null else _resume).call_deferred()
		NOTIFICATION_APPLICATION_PAUSED:   # App verlassen: Android darf sie ab jetzt jederzeit beenden
			view.freeze()
			freeze.call_deferred()
		NOTIFICATION_APPLICATION_FOCUS_OUT:   # etwa die Benachrichtigungen heruntergezogen
			if OS.has_feature("mobile"):
				view.running = false
				freeze.call_deferred()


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
	if view.sim.domination:   # Punkte der Vorherrschaft: wer leer ist, verliert
		var half := res.size.x * 0.5
		for t in 2:
			var f := view.sim.tickets[t] / BattleSim.TICKETS
			var x := 0.0 if t == 0 else half + 4
			res.draw_rect(Rect2(x, 51, half - 4, 13), Color(0, 0.02, 0.05, 0.8))
			res.draw_rect(Rect2(x + (half - 4) * (1.0 - f) if t == 0 else x, 51, (half - 4) * f, 13), Color(Kit.TEAM[t], 0.75))
			Kit.text(res, str(ceili(view.sim.tickets[t])), Vector2(half - 10 if t == 0 else half + 10, 62), 12, Color.WHITE, 2 if t == 0 else 0, Kit.BOLD)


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


## Schiffsbild so groß, dass Klassen unterscheidbar bleiben und in die Karte passen.
func _ship_icon(b: Control, d: ShipDef, c: Vector2, w: float, h: float, tint: Color) -> void:
	var s := Atlas.RECTS[Atlas.NAMES[d.sprite]].size
	var want := w * lerpf(0.46, 0.95, clampf(sqrt(d.length / 290.0), 0.0, 1.0))
	Kit.icon(b, Atlas.NAMES[d.sprite], c, minf(want, h * maxf(s.x, s.y) / s.y), tint)


func _paint_card(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[0]
	var d := ts.ships[i]
	var open := ts.rank >= d.rank
	var ok := view.sim.can_build(0, i)
	Kit.panel(b, r, Color(0.05, 0.28, 0.5, 0.92) if ok else Color(0.03, 0.12, 0.21, 0.92), Kit.CYAN if down else (Color("2f9bd6") if ok else Color(Kit.LINE, 0.5)), 8)
	var tint := Color.WHITE if ok else (Color(0.6, 0.7, 0.8, 0.8) if open else Color(0.35, 0.45, 0.55, 0.55))
	_ship_icon(b, d, Vector2(r.size.x * 0.5, 42), r.size.x, 46, tint)
	Kit.text(b, _short(d.title, r.size.x), Vector2(7, 15), 11, Color(Kit.TEXT, 0.9 if open else 0.5))
	if not open:
		Kit.icon(b, Atlas.IC_LOCK, Vector2(15, r.size.y - 14), 15, Kit.GOLD)
		Kit.text(b, "Rang %d" % d.rank, Vector2(26, r.size.y - 9), 13, Kit.GOLD)
		return
	var cost := Kit.num(d.cost)
	Kit.icon(b, Atlas.IC_ORE, Vector2(r.size.x - 9 - Kit.text_w(cost, 16, Kit.BOLD) - 11, r.size.y - 15), 17)
	Kit.text(b, cost, Vector2(r.size.x - 9, r.size.y - 9), 16, Kit.TEXT if ts.ore >= d.cost else Kit.RED, 2, Kit.BOLD)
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


func _paint_tower(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[0]
	var d := ts.fleet.towers[i]
	var ok := ts.ore >= d.cost
	var on := view.placing == i
	Kit.panel(b, r, Color(Kit.GREEN, 0.25) if on else (Color(0.05, 0.28, 0.5, 0.92) if ok else Color(0.03, 0.12, 0.21, 0.92)), Kit.GREEN if on or down else (Color("2f9bd6") if ok else Color(Kit.LINE, 0.5)), 8)
	var tint := Color.WHITE if ok else Color(0.6, 0.7, 0.8, 0.75)
	Kit.icon(b, Atlas.TW_BASE, Vector2(44, 48), 70, tint)
	Kit.icon(b, Atlas.NAMES[d.sprite], Vector2(44, 48), 56, tint, -0.5)
	Kit.text(b, d.title, Vector2(86, 24), 17, Kit.TEXT, 0, Kit.BOLD)
	Kit.paragraph(b, d.hint, Rect2(86, 28, r.size.x - 92, 40), 12)
	Kit.icon(b, Atlas.IC_ORE, Vector2(r.size.x - 10 - Kit.text_w(Kit.num(d.cost), 16, Kit.BOLD) - 11, r.size.y - 14), 17)
	Kit.text(b, Kit.num(d.cost), Vector2(r.size.x - 10, r.size.y - 8), 16, Kit.TEXT if ok else Kit.RED, 2, Kit.BOLD)


## Eroberte Planeten und Fortschritt zum nächsten Rang.
func _draw_rank() -> void:
	var sim := view.sim
	var ts := sim.teams[0]
	Kit.panel(rank_box, Rect2(Vector2.ZERO, rank_box.size), Kit.PANEL, Kit.LINE, 12)
	Kit.icon(rank_box, Atlas.IC_PLANET, Vector2(22, 23), 24, Kit.CYAN)
	var x := 96.0
	if ts.rank >= 5:
		Kit.text(rank_box, str(ts.sectors), Vector2(40, 31), 21, Kit.TEXT, 0, Kit.BOLD)
		Kit.text(rank_box, "Rang 5", Vector2(x - 20, 21), 15, Kit.GOLD, 0, Kit.BOLD)
		Kit.text(rank_box, "alle Schiffe frei", Vector2(x - 20, 37), 12, Kit.DIM)
		return
	var need := sim.map.need(ts.rank + 1)
	var going := ts.sectors >= need
	Kit.text(rank_box, "%d/%d" % [ts.sectors, need], Vector2(38, 30), 19, Kit.GREEN if going else Kit.TEXT, 0, Kit.BOLD)
	Kit.text(rank_box, "Rang %d" % ts.rank, Vector2(x, 20), 15, Kit.GOLD, 0, Kit.BOLD)
	var w := rank_box.size.x - x - 12
	if going:
		Kit.text(rank_box, "%d s" % ceili((BattleSim.RANK_TIME[ts.rank] - ts.rank_t) / (1.0 + 0.12 * (ts.sectors - need))), Vector2(rank_box.size.x - 12, 20), 13, Kit.GREEN, 2)
	rank_box.draw_rect(Rect2(x, 28, w, 7), Color(1, 1, 1, 0.12))
	rank_box.draw_rect(Rect2(x, 28, w * ts.rank_t / BattleSim.RANK_TIME[ts.rank], 7), Kit.GREEN if going else Kit.GOLD)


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


func _draw_mini_map() -> void:
	var sim := view.sim
	var r := Rect2(Vector2.ZERO, mini.size)
	Kit.panel(mini_map, r, Color(0.01, 0.03, 0.06, 0.88), Kit.LINE, 8)
	var k := minf((r.size.x - 10) / sim.size.x, (r.size.y - 10) / sim.size.y)
	var o := (r.size - sim.size * k) * 0.5
	SectorLayer.paint(mini_map, sim, k, o, false)
	var fire: Array = Globe.FIRE[sim.map.sun]
	for s: Array in sim.system.suns:
		mini_map.draw_circle(o + s[0] * k, s[1] * k + 3.0, Color(fire[1], 0.35))
		mini_map.draw_circle(o + s[0] * k, s[1] * k, fire[1] if sim.map.sun != "loch" else Color.BLACK)
	for cp in sim.points:
		mini_map.draw_circle(o + cp.pos * k, 3.4, Kit.team_color(cp.owner).lightened(0.15))


func _draw_mini() -> void:
	var sim := view.sim
	var r := Rect2(Vector2.ZERO, mini.size)
	var k := minf((r.size.x - 10) / sim.size.x, (r.size.y - 10) / sim.size.y)
	var o := (r.size - sim.size * k) * 0.5
	for cp in sim.points:
		if cp.contested or absf(cp.progress) < 0.999 and absf(cp.progress) > 0.02:
			mini.draw_arc(o + cp.pos * k, 5, 0, TAU, 14, Kit.GOLD if cp.contested else Kit.team_color(0 if cp.progress > 0 else 1), 2, true)
	for u in sim.units:
		if u.team == 1 and not u.seen:
			continue
		var s: float = [2.0, 3.2, 5.0, 10.0][u.def.tier]
		if u.def.role == ShipDef.Role.DRONE:
			continue
		if u.def.role == ShipDef.Role.TOWER:
			mini.draw_circle(o + u.pos * k, 1.8, Kit.TEAM[u.team].lightened(0.4))
			continue
		mini.draw_rect(Rect2(o + u.pos * k - Vector2(s, s) * 0.5, Vector2(s, s)), Color("9dffce") if u.selected else Kit.TEAM[u.team])
	var v := view._view_rect
	mini.draw_rect(Rect2(o + v.position * k, v.size * k).intersection(r.grow(-3)), Color(1, 1, 1, 0.7), false, 1.5)
	if App.settings.fps:
		Kit.text(mini, "%d FPS" % Engine.get_frames_per_second() + ("" if App.lite == 0 else "  Sparstufe %d" % App.lite), Vector2(r.size.x - 6, r.size.y + 18), 14, Kit.DIM, 2)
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
	foe_icon.queue_redraw()
	if info_ship == null:
		return
	var d := info_ship
	var r := Rect2(Vector2.ZERO, info.size)
	var foe := info_unit != null
	Kit.panel(info, r, Color(0.02, 0.07, 0.12, 0.95), Kit.RED if foe and info_unit.team == 1 else Kit.CYAN, 12)
	if not foe or info_unit.team == 0:
		_info_icon(info)
	Kit.text(info, d.title, Vector2(148, 30), 21, Kit.TEXT, 0, Kit.BOLD)
	for i in info_unit.stars if foe else 0:
		Kit.icon(info, Atlas.IC_STAR, Vector2(r.size.x - 24 - i * 24, 23), 20, Kit.GOLD)
	Kit.paragraph(info, d.hint, Rect2(148, 36, 280, 50), 14)
	var hull := info_unit.hull if foe else d.hull
	var sh := info_unit.shield if foe else d.shield
	Kit.text(info, "Hülle %s   Schild %s   Schaden/s %d" % [Kit.num(maxf(0, hull)), Kit.num(sh), d.dps()], Vector2(16, 114), 14, Kit.TEXT)
	var good := []
	if not d.weapons.is_empty():
		var v := d.weapons[0].versus
		for i in 3:
			if v[i] >= 1.0:
				good.append(["kleine", "mittlere", "große"][i])
	Kit.text(info, "Stark gegen: %s   Reichweite %d%s" % [", ".join(good) if good else "nichts", d.reach(), "   Limit %d" % d.supply if d.supply > 0 else ""], Vector2(16, 136), 14, Kit.DIM)


func _info_icon(on: Control) -> void:
	var c := Vector2(74, 62)
	if info_ship.role == ShipDef.Role.TOWER:
		Kit.icon(on, Atlas.TW_BASE, c, 96)
		Kit.icon(on, Atlas.NAMES[info_ship.sprite], c, 76, Color.WHITE, -0.4)
	else:
		_ship_icon(on, info_ship, c, 124, 92, Color.WHITE)


func _draw_foe_icon() -> void:
	if info_ship != null and info_unit != null and info_unit.team == 1:
		_info_icon(foe_icon)
