class_name GalaxyScreen
extends CanvasLayer
## Galaxiekarte: System wählen, Flotte und Forschung kaufen, Runde beenden.

signal fight(id: String, defending: bool)
signal leave()

var c: Campaign
var root := Control.new()
var space := TextureRect.new()
var stars := TextureRect.new()
var picked := ""
var tab := "system"
var btns: Array[Control] = []
var dialog: Dialog
var panel := Rect2()
var map := Rect2()
var clock := 0.0

func _ready() -> void:
	c = App.campaign
	layer = 5
	for t: Array in [[space, "res://assets/nebula.webp", TextureRect.STRETCH_KEEP_ASPECT_COVERED], [stars, "res://assets/stars_1.png", TextureRect.STRETCH_TILE]]:
		t[0].texture = load(t[1])
		t[0].expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t[0].stretch_mode = t[2]
		t[0].set_anchors_preset(Control.PRESET_FULL_RECT)
		t[0].mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t[0])
	space.modulate = Color(0.8, 0.8, 0.9)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.draw.connect(_paint)
	root.gui_input.connect(_input_map)
	add_child(root)
	get_viewport().size_changed.connect(_build)
	if picked == "":
		for s in Catalog.SECTORS:
			if c.can_attack(s.id):
				picked = s.id
				break
	_build()
	_check()

func _process(dt: float) -> void:
	clock += dt
	if fmod(clock, 0.066) < dt:
		root.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and dialog == null:
		leave.emit()

func _btn(b: UiButton, r: Rect2) -> UiButton:
	b.position = r.position
	b.size = r.size
	btns.append(b)
	root.add_child(b)
	return b

func _build() -> void:
	for b in btns:
		b.queue_free()
	btns.clear()
	var s := get_viewport().get_visible_rect().size
	var m := App.margins()
	panel = Rect2(s.x - m.z - 400, m.y + 58, 400, s.y - m.y - m.w - 58 - 76)
	map = Rect2(m.x + 40, m.y + 90, panel.position.x - m.x - 100, s.y - m.y - m.w - 190)
	var names := [["system", "System", Atlas.IC_FLAG], ["fleet", "Flotte", Atlas.IC_SMALL], ["tech", "Forschung", Atlas.IC_GEAR]]
	for i in 3:
		var b := _btn(UiButton.new(names[i][1], names[i][2], func() -> void:
			tab = names[i][0]
			_build()), Rect2(panel.position.x + i * 135, m.y, 130, 50))
		b.active = tab == names[i][0]
	_btn(UiButton.new("Menü", Atlas.IC_HOME, func() -> void: leave.emit()), Rect2(m.x, m.y, 120, 50)).accent = Kit.LINE
	var e := _btn(UiButton.new("Runde beenden", -1, _end_round), Rect2(panel.position.x, s.y - m.w - 66, 400, 66))
	e.sub = "+%d Credits" % c.income()
	e.accent = Kit.GOLD
	e.big = true
	var p := panel.position
	match tab:
		"system":
			if picked != "":
				if c.owner[picked] == 0:
					var b := _btn(UiButton.new("Verteidigung ausbauen", -1, func() -> void: _did(c.fortify(picked))), Rect2(p.x + 20, panel.end.y - 82, 360, 64))
					b.sub = "%d Credits" % c.defense_price(picked) if c.defense[picked] < Campaign.DEFENSE_MAX else "voll ausgebaut"
					b.disabled = c.defense[picked] >= Campaign.DEFENSE_MAX or c.credits < c.defense_price(picked)
				else:
					var b := _btn(UiButton.new("ANGREIFEN", Atlas.IC_ATTACK, func() -> void: fight.emit(picked, false)), Rect2(p.x + 20, panel.end.y - 82, 360, 64))
					b.accent = Kit.RED
					b.big = true
					b.active = true
					b.disabled = not c.can_attack(picked)
		"fleet":
			for i in 8:
				var b := _btn(UiButton.new("", -1, func() -> void: _did(c.buy(i))), Rect2(p.x + 10 + (i % 2) * 192, p.y + 52 + (i / 2) * 116, 188, 110))
				b.painter = _paint_ship.bind(i)
		"tech":
			for i in 6:
				var b := _btn(UiButton.new("", -1, func() -> void: _did(c.research(i))), Rect2(p.x + 10, p.y + 48 + i * 80, 380, 75))
				b.painter = _paint_tech.bind(i)
	root.queue_redraw()

func _did(ok: bool) -> void:
	if ok:
		Sfx.play("upgrade", 0.5)
		Sfx.buzz(15)
		App.save_campaign()
	else:
		Sfx.play("deny", 0.6)
	_build()

func _end_round() -> void:
	c.end_round()
	App.save_campaign()
	_build()
	_check()

## Offene Angriffe und das Ende des Feldzugs melden.
func _check() -> void:
	if dialog != null:
		return
	if c.result != 0:
		var won := c.result > 0
		Sfx.play("win" if won else "lose")
		_show(Dialog.make("GALAXIE GEEINT" if won else "HEIMAT VERLOREN",
			"Der Blutthron ist gefallen. Das Rote Dominion kapituliert nach %d Runden." % c.round_no if won else "Neu Kiel ist gefallen. Der Feldzug endet in Runde %d." % c.round_no,
			[["Zum Menü", Kit.CYAN, func() -> void: leave.emit()]], [], Kit.GREEN if won else Kit.RED))
	elif c.pending != "":
		picked = c.pending
		var s := Campaign.sector(c.pending)
		Sfx.play("alarm", 0.6)
		_show(Dialog.make("ANGRIFF AUF " + s.title.to_upper(), "Das Rote Dominion greift an. Führst du die Verteidigung selbst?", [
			["Verteidigen", Kit.CYAN, func() -> void: fight.emit(c.pending, true)],
			["Automatisch (%d %%)" % roundi(c.auto_odds() * 100), Kit.GOLD, func() -> void:
				_close()
				var ok := c.auto_defend()
				Sfx.play("win" if ok else "lose", 0.7)
				App.save_campaign()
				_build()
				_check()],
		], [["Stärke des Angreifers", Kit.num(c.pending_power)], ["Deine Flotte", Kit.num(c.fleet_value())], ["Verteidigung", "Stufe %d" % c.defense[c.pending]]], Kit.RED))

func _show(d: Dialog) -> void:
	dialog = d
	add_child(d)

func _close() -> void:
	dialog.queue_free()
	dialog = null

func _at(id: String) -> Vector2:
	return map.position + Campaign.sector(id).place * map.size

func _input_map(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for s in Catalog.SECTORS:
			if _at(s.id).distance_to(e.position) < 44:
				picked = s.id
				tab = "system"
				Sfx.play("click", 0.6)
				_build()
				return

func _paint() -> void:
	var ok := c.supplied(0) + c.supplied(1)
	for s in Catalog.SECTORS:
		for l in s.links:
			if l > s.id:
				var same: bool = c.owner[l] == c.owner[s.id] and c.owner[l] >= 0
				var col := Kit.team_color(c.owner[l]) if same else Color(0.55, 0.65, 0.75)
				var a := _at(s.id)
				var b := _at(l)
				root.draw_line(a, b, Color(col, 0.55 if same else 0.25), 3.0 if same else 1.6, true)
				if same and l in ok and s.id in ok:   # Nachschub fließt
					var f := fmod(clock * 0.25 + a.x * 0.01, 1.0)
					root.draw_circle(a.lerp(b, f), 3.5, col)
	for s in Catalog.SECTORS:
		var p := _at(s.id)
		var o: int = c.owner[s.id]
		var col := Kit.team_color(o)
		var r := 24.0 if s.capital else 17.0
		var idx: int = Atlas.GLOW
		Kit.icon(root, idx, p, r * 6, Color(col, 0.55))
		root.draw_circle(p, r, Color(col.darkened(0.55)))
		root.draw_arc(p, r, 0, TAU, 36, col, 3, true)
		if s.bonus != 0:
			Kit.icon(root, [0, Atlas.IC_ORE, Atlas.IC_YARD, Atlas.IC_GEAR, Atlas.IC_SHIELD][s.bonus], p, r * 1.25)
		elif s.capital:
			Kit.icon(root, Atlas.IC_HOME, p, r * 1.2)
		if s.id == picked:
			root.draw_arc(p, r + 9 + sin(clock * 4) * 2, 0, TAU, 40, Color.WHITE, 2.5, true)
		if c.can_attack(s.id):
			root.draw_arc(p, r + 5, clock, clock + 1.2, 12, Kit.GOLD, 3, true)
			root.draw_arc(p, r + 5, clock + PI, clock + PI + 1.2, 12, Kit.GOLD, 3, true)
		if s.id == c.pending:
			root.draw_arc(p, r + 14 + fmod(clock * 30, 16), 0, TAU, 40, Kit.RED, 3, true)
		Kit.text(root, s.title, p + Vector2(0, r + 22), 15, Kit.TEXT, 1)
		var d: int = c.defense[s.id]
		for k in d:
			root.draw_rect(Rect2(p.x - d * 5 + k * 10 + 1, p.y + r + 28, 7, 4), col)
		if o == 0 and s.id not in ok:
			Kit.text(root, "abgeschnitten", p + Vector2(0, r + 50), 13, Kit.GOLD, 1)
	# Kopfzeile
	var m := App.margins()
	var hx := m.x + 134
	Kit.panel(root, Rect2(hx, m.y, 440, 50), Kit.PANEL, Kit.LINE, 10)
	Kit.icon(root, Atlas.IC_COIN, Vector2(hx + 28, m.y + 25), 28, Kit.GOLD)
	Kit.text(root, Kit.num(c.credits), Vector2(hx + 48, m.y + 33), 22, Kit.TEXT, 0, Kit.BOLD)
	Kit.icon(root, Atlas.IC_CAP, Vector2(hx + 152, m.y + 25), 26, Kit.CYAN)
	Kit.text(root, "%d/%d" % [c.fleet_supply(), c.fleet_max()], Vector2(hx + 172, m.y + 33), 21, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(root, "Runde %d" % c.round_no, Vector2(hx + 280, m.y + 32), 18, Kit.DIM)
	Kit.text(root, "%d/14" % c.owned(0).size(), Vector2(hx + 424, m.y + 32), 18, Kit.CYAN, 2)
	for i in mini(3, c.news.size()):
		Kit.text(root, str(c.news[i]), Vector2(m.x + 10, map.end.y + 66 + i * 22), 15, Color(Kit.TEXT, 1.0 - i * 0.3))
	Kit.panel(root, panel, Color(0.02, 0.07, 0.12, 0.9), Kit.LINE, 14)
	if tab == "system":
		_paint_system()
	elif tab == "fleet":
		Kit.text(root, "Flotte  %d/%d" % [c.fleet_supply(), c.fleet_max()], panel.position + Vector2(16, 34), 19, Kit.CYAN, 0, Kit.BOLD)
		Kit.text(root, "fliegt in jedes Gefecht mit", Vector2(panel.end.x - 14, panel.position.y + 33), 14, Kit.DIM, 2)
	else:
		Kit.text(root, "Forschung", panel.position + Vector2(16, 32), 19, Kit.CYAN, 0, Kit.BOLD)
		Kit.text(root, "gilt in allen Gefechten", Vector2(panel.end.x - 14, panel.position.y + 31), 14, Kit.DIM, 2)

func _paint_system() -> void:
	var p := panel.position + Vector2(20, 0)
	if picked == "":
		Kit.text(root, "Tippe auf ein System", p + Vector2(0, 40), 18, Kit.DIM)
		return
	var s := Campaign.sector(picked)
	var o: int = c.owner[picked]
	Kit.text(root, s.title, p + Vector2(0, 44), 28, Kit.TEXT, 0, Kit.TITLE)
	Kit.text(root, ["Piraten", "Deine Flotte", "Rotes Dominion"][o + 1], p + Vector2(0, 70), 17, Kit.team_color(o))
	var y := p.y + 108
	var rows := [["Einkommen je Runde", "+%d" % s.income], ["Verteidigung", "Stufe %d" % c.defense[picked]],
		["Kontrollpunkte", str(s.points.size())], ["Besonderheit", Campaign.BONUS_TITLES[s.bonus] if s.bonus else "keine"]]
	for r: Array in rows:
		Kit.text(root, r[0], Vector2(p.x, y), 16, Kit.DIM)
		Kit.text(root, r[1], Vector2(panel.end.x - 20, y), 17, Kit.TEXT, 2, Kit.BOLD)
		y += 30
	if s.bonus:
		Kit.paragraph(root, Campaign.BONUS_TEXTS[s.bonus] + ".", Rect2(p.x, y - 14, 360, 44), 15, Kit.CYAN)
		y += 40
	var hint := ""
	if o == 0:
		if picked not in c.supplied(0):
			hint = "Ohne Verbindung nach Neu Kiel kommt nur ein Viertel des Einkommens an."
		else:
			hint = "Höhere Verteidigung heißt: bessere Werft und Technik, wenn das Dominion angreift."
	elif c.can_attack(picked):
		hint = "Deine Flotte (%d Schiffe) fliegt mit. Was überlebt, bleibt dir erhalten." % Array(c.fleet).reduce(func(a: int, b: int) -> int: return a + b, 0)
	else:
		hint = "Noch nicht erreichbar. Erobere zuerst ein Nachbarsystem mit Verbindung nach Neu Kiel."
	Kit.paragraph(root, hint, Rect2(p.x, y, 360, 80), 15)

func _paint_ship(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var d := Catalog.SHIPS[i]
	var open := c.ship_unlocked(i)
	var ok := c.can_buy(i)
	Kit.panel(b, r, Color(0.05, 0.28, 0.5, 0.92) if ok or down else Color(0.03, 0.12, 0.21, 0.92), Color("2f9bd6") if ok else Color(Kit.LINE, 0.5), 8)
	Kit.icon(b, Atlas.NAMES["b_" + d.id], Vector2(r.size.x * 0.5, 52), [54, 66, 88, 88, 108, 116, 124, 140][i], Color.WHITE if open else Color(0.4, 0.5, 0.6, 0.5))
	Kit.text(b, d.title, Vector2(9, 18), 14, Color(Kit.TEXT, 0.9 if open else 0.5))
	if open:
		Kit.text(b, "x%d" % c.fleet[i], Vector2(10, r.size.y - 10), 20, Kit.GREEN if c.fleet[i] > 0 else Kit.DIM, 0, Kit.BOLD)
		var t := Kit.num(c.ship_price(i))
		Kit.text(b, t, Vector2(r.size.x - 10, r.size.y - 10), 17, Kit.TEXT if c.credits >= c.ship_price(i) else Kit.RED, 2, Kit.BOLD)
		Kit.icon(b, Atlas.IC_COIN, Vector2(r.size.x - 22 - Kit.text_w(t, 17, Kit.BOLD), r.size.y - 16), 17, Kit.GOLD)
	else:
		Kit.icon(b, Atlas.IC_LOCK, Vector2(18, r.size.y - 16), 16, Kit.DIM)
		Kit.text(b, "ab %d Systemen" % Campaign.SHIP_UNLOCK[i], Vector2(32, r.size.y - 10), 14, Kit.DIM)

func _paint_tech(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var t: Dictionary = Campaign.TECHS[i]
	var full := c.tech[i] >= Campaign.TECH_MAX
	var ok := not full and c.credits >= c.tech_price(i)
	Kit.panel(b, r, Color(0.05, 0.28, 0.5, 0.92) if ok or down else Color(0.03, 0.12, 0.21, 0.92), Color("2f9bd6") if ok else Color(Kit.LINE, 0.5), 8)
	Kit.icon(b, Atlas.NAMES[t.icon], Vector2(36, 37), 38, Color.WHITE)
	Kit.text(b, t.title, Vector2(68, 28), 18, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(b, t.effect, Vector2(68, 49), 14, Kit.DIM)
	for k in Campaign.TECH_MAX:
		b.draw_rect(Rect2(68 + k * 18, 58, 14, 5), Kit.CYAN if k < c.tech[i] else Color(1, 1, 1, 0.14))
	if full:
		Kit.text(b, "voll", Vector2(r.size.x - 14, 44), 16, Kit.GREEN, 2)
	else:
		var s := Kit.num(c.tech_price(i))
		Kit.text(b, s, Vector2(r.size.x - 14, 44), 19, Kit.TEXT if ok else Kit.RED, 2, Kit.BOLD)
		Kit.icon(b, Atlas.IC_COIN, Vector2(r.size.x - 28 - Kit.text_w(s, 19, Kit.BOLD), 38), 19, Kit.GOLD)
