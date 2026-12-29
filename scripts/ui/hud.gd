class_name Hud
extends CanvasLayer
## Gefechtsanzeige: Verbände oben links, Rohstoffe oben Mitte, Karte oben rechts, Auswahl-Kürzel am linken Rand.
## Unten eine Leiste mit drei Reitern: Schiffe, Anlagen, Ausbau. Sind Schiffe gewählt, zeigt sie die Auswahl,
## und rechts erscheinen Befehle und Aufträge. Auf dem Handy ist alles größer, siehe App.hud_scale().

const CARD_H := 92.0
const BOARD_ROW := 28.0
const TAB := Vector2(118, 51)     ## Reiter links unten
const PICKS := 10
const SPEEDS := [1.0, 2.0, 0.5]
## Knöpfe für Daueraufträge, in der Reihenfolge von Mission.Kind.
const MISSIONS: Array[String] = ["Blockade", "Sperrkreis", "Begleiten", "Patrouille"]
const MISSION_HINTS: Array[String] = [
	"Blockade: Tippe auf eine Hyperraumroute. Die Linie schneidet dem Gegner den Nachschub ab und hält seine Schiffe auf.",
	"Sperrkreis: Tippe auf einen Planeten. Deine Schiffe umstellen ihn, nichts kommt mehr durch.",
	"Begleiten: Tippe auf ein eigenes Schiff oder einen anderen Verband. Die Auswahl fliegt als Schirm mit.",
	"Patrouille: Tippe auf den zweiten Punkt. Die Auswahl fliegt zwischen hier und dort hin und her.",
]

enum Tray { SHIPS, TOWERS, UPGRADES }

var view: BattleView
var k := 1.0                      ## Vergrößerung der ganzen Anzeige
var tray := Tray.SHIPS            ## was die untere Leiste zeigt, solange nichts gewählt ist
var picked := false               ## Es sind Schiffe gewählt, die Leiste zeigt sie.
var picks: Array[UiButton] = []   ## gewählte Schiffe, eine Karte je Bauplan
var pick_defs: Array[ShipDef] = []
var pick_info: Array = []         ## je Karte [Anzahl, Zustand 0..1]
var ship_btn: UiButton
var root := Control.new()
var missions: Array[UiButton] = []   ## Aufträge für die Auswahl
var modules: ModulePanel              ## Module der gewählten Schiffe
var cards: Array[UiButton] = []
var tower_cards: Array[UiButton] = []
var gates: Array[UiButton] = []   ## fertige Schiffe im Hyperraum, je Bauplan eine Karte
var gate_all: UiButton            ## alle auf einmal
var gate_box := Control.new()
var tower_btn: UiButton
var rally_btn: UiButton
var rank_box: UiButton
var chips: Array[UiButton] = []
var squads: Array[UiButton] = []  ## Verbände oben links
var squad_new: UiButton           ## macht aus der Auswahl einen Verband
var res := Control.new()
var note := Control.new()
var mini := Control.new()
var board := Control.new()      ## Rangliste, wenn mehr als zwei Mannschaften spielen
var mini_map := Control.new()   ## Sonnensystem darunter, ändert sich nur beim Erobern
var up_btn: UiButton
var up_tiles: Array[UiButton] = []
var info := Control.new()
var form_btn: UiButton
var form_box := Control.new()     ## Auswahl der Formationen
var forms: Array[UiButton] = []
var box_btn: UiButton
var speed_btn: UiButton
var whole_btn: UiButton       ## ganzes System zeigen und zurück
var drop_sel: UiButton        ## Auswahl aufheben
var pause_btn: UiButton
var cheat_btn: UiButton       ## nur zum Testen, siehe Cheats
var cheats: Cheats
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
var _squad_w := 78.0
var _squad_last := -1
var _squad_at := 0

const TIPS := [
	"Verstärkung wartet im Hyperraum. Zieh ein Schiff von unten aufs Schlachtfeld: Genau dort springt es ein.",
	"Halte ein eigenes Schiff kurz und zieh es: Du siehst grau, wo es hinfliegt. Auf einen Gegner gezogen greift es ihn an.",
	"Bleib beim Ziehen kurz stehen: Der Platz rastet ein, und dein Finger dreht die Front. Bug zum Gegner hält mehr aus.",
	"Tippe unten auf ein Schiff, um es zu bauen. Danach wartet es im Hyperraum auf dich. Hast du Schiffe gewählt, holt „Schiffe“ links unten die Bauliste zurück.",
	"Tippe links auf „Alle“ und dann auf die Karte: Die Flotte fliegt dorthin. Beim Bauen hebt sich die Auswahl von selbst auf.",
	"„Ausbau“ links unten macht die Werft besser. Bergbau lohnt sich zuerst.",
	"Erobere Planeten: Halte Schiffe in seinem Ring, bis er ganz in deiner Farbe leuchtet.",
	"Mehr verbundene Planeten heißt höherer Rang. Damit werden bessere Schiffe frei.",
	"Planeten schirmen auch die Werft ab. Nimm dem Gegner erst sein System, dann seine Werft.",
	"„Anlagen“ links unten: Geschütze, Schilde und Minen für deine Planeten. Bergwerke stehen auf Erzbrocken.",
	"Ein Schildgenerator macht den Planeten uneinnehmbar. Beim Gegner heißt das: Erst den Schild zerschießen.",
	"Wähle Schiffe aus und tippe oben links auf „+ Verband“: So teilst du die Flotte in bis zu sechs Gruppen auf.",
	"Ist ein Verband gewählt, kommen neue Schiffe aus dem Hyperraum gleich in ihn und übernehmen seinen Befehl.",
	"Unten stehen deine gewählten Schiffe: Ein Tipp behält nur diese Sorte, langes Drücken nimmt sie aus der Auswahl.",
	"Links siehst du, was deine gewählten Schiffe können: Tippe auf ein Modul, und alle bereiten Schiffe setzen es ein.",
	"Ein grünes A heißt: Die Mannschaft nutzt das Modul von selbst. Lange drücken schaltet das um und erklärt es.",
	"Träger, Kreuzer und Großschiffe schicken Jäger los. Die kommen zum Auftanken zurück und starten dann wieder.",
	"Rechts gibst du der Auswahl Aufträge: Blockade, Sperrkreis, Begleiten, Patrouille. Tippe darauf und dann auf die Karte.",
	"Eine Blockade auf einer Route schneidet dem Gegner Planeten ab. Ohne Verbindung bringen sie ihm nichts.",
	"Rechts unten wählst du die Formation: Linie, Kolonne, Keil, Reihen oder Block. Jeder Verband merkt sich seine eigene.",
	"Mit einer Korvette vorneweg siehst du mehr. Wo du Sicht hast, kann deine Flotte einspringen.",
	"„Auto-Sprung“ an: Neue Schiffe springen von selbst ein. Aus: Du setzt jedes selbst.",
	"Schwere Schiffe laufen auf Minen. Korvetten räumen sie gefahrlos.",
	"Schneide den Gegner ab: Planeten ohne Route zu seiner Werft bringen ihm nichts.",
	"Auf freier Fläche halten und ziehen wählt mit einem Rahmen aus. Zwei Finger zoomen.",
	"Zieh einen Verband von oben links auf die Karte, um ihn loszuschicken. Zieh „Angriff“ auf die Karte, um dort alles zu bekämpfen.",
	"Zweimal auf freie Fläche tippen holt den Ort heran. Der Knopf mit dem Rahmen oben zeigt das ganze System.",
	"Greif von hinten an: Treffer ins Heck richten 40 % mehr Schaden an und legen oft den Antrieb lahm.",
	"Schiffe mit goldenen Sternen treffen besser und halten mehr aus. Bring sie zum Reparieren zurück.",
	"Zu dritt oder viert steht rechts oben, wer wie viele Planeten hält. Tippe auf einen Namen, und du siehst seine Werft.",
	"Zerstöre alle feindlichen Werften, um zu gewinnen.",
]


func _ready() -> void:
	layer = 5
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for i in 4:
		var b := UiButton.new("", -1, _mission.bind(i))
		b.painter = _paint_mission.bind(i)
		b.pull = _mission_pull.bind(i)
		b.visible = false
		missions.append(b)
		root.add_child(b)
	modules = ModulePanel.new(self)
	root.add_child(modules)
	for i in Catalog.SHIPS.size():
		var b := UiButton.new("", -1, _card.bind(i))
		b.painter = _paint_card.bind(i)
		b.held.connect(_card_held.bind(i))
		cards.append(b)
		root.add_child(b)
	for i in Catalog.TOWERS.size():
		var b := UiButton.new("", -1, _tower.bind(i))
		b.painter = _paint_tower.bind(i)
		b.held.connect(func() -> void:
			info_ship = view.sim.teams[0].fleet.towers[i]
			info_unit = null
			info_t = 6.0
			info.queue_redraw())
		b.visible = false
		tower_cards.append(b)
		root.add_child(b)
	gate_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gate_box.draw.connect(_draw_gate_box)
	root.add_child(gate_box)
	for i in Catalog.SHIPS.size() + 1:
		var one := i < Catalog.SHIPS.size()
		var b := UiButton.new("", -1, _gate.bind(i))
		b.painter = (_paint_gate if one else _paint_gate_all).bind(i)
		b.pull = _gate_pull.bind(i)
		b.visible = false
		root.add_child(b)
		if one:
			gates.append(b)
		else:
			gate_all = b
	for i in PICKS:
		var b := UiButton.new("", -1, _pick.bind(i))
		b.painter = _paint_pick.bind(i)
		b.held.connect(_pick_held.bind(i))
		b.visible = false
		picks.append(b)
		root.add_child(b)
	ship_btn = UiButton.new("Schiffe", Atlas.IC_SHIP, func() -> void: _show_tray(Tray.SHIPS))
	tower_btn = UiButton.new("Anlagen", Atlas.IC_TOWER, toggle_towers)
	up_btn = UiButton.new("Ausbau", Atlas.IC_YARD, toggle_upgrades)
	for i in 3:
		var b: UiButton = [ship_btn, tower_btn, up_btn][i]
		b.painter = _paint_tab.bind(i)
		root.add_child(b)
	var kinds := [Atlas.IC_ALL, Atlas.IC_SMALL, Atlas.IC_MID, Atlas.IC_LARGE]
	for i in 4:
		var b := UiButton.new("", kinds[i], _chip.bind(i))
		b.painter = _paint_chip.bind(i)
		b.held.connect(_chip_held.bind(i))
		chips.append(b)
		root.add_child(b)
	for i in Squads.MAX:
		var b := UiButton.new("", -1, _squad.bind(i))
		b.painter = _paint_squad.bind(i)
		b.held.connect(_squad_held.bind(i))
		b.ripe.connect(_squad_ripe.bind(i))
		b.late = true
		b.pull = _squad_pull.bind(i)
		b.visible = false
		squads.append(b)
		root.add_child(b)
	squad_new = UiButton.new("", -1, _squad_new)
	squad_new.painter = _paint_squad_new
	squad_new.visible = false
	root.add_child(squad_new)
	cmd = [
		UiButton.new("Angriff", Atlas.IC_ATTACK, _order.bind(0)),
		UiButton.new("Halten", Atlas.IC_HOLD, _order.bind(1)),
		UiButton.new("Rückzug", Atlas.IC_RETREAT, _order.bind(2)),
	]
	cmd[0].accent = Kit.RED
	cmd[0].pull = _attack_pull
	drop_sel = UiButton.new("", -1, func() -> void: view.select([] as Array[Unit]))
	drop_sel.painter = _paint_drop_sel
	root.add_child(drop_sel)
	whole_btn = UiButton.new("", -1, func() -> void: view.overview())
	whole_btn.painter = _paint_whole
	root.add_child(whole_btn)
	cmd[2].accent = Kit.GOLD
	form_btn = UiButton.new("", -1, func() -> void:
		form_box.visible = not form_box.visible
		refresh())
	form_btn.painter = _paint_form_btn
	form_box.visible = false
	form_box.draw.connect(func() -> void:
		Kit.panel(form_box, Rect2(Vector2.ZERO, form_box.size), Color(0.02, 0.07, 0.12, 0.95), Kit.LINE, 10))
	for i in Formation.TITLES.size():
		var b := UiButton.new("", -1, _pick_formation.bind(i))
		b.painter = _paint_form.bind(i)
		b.position = Vector2(8 + i * 88, 8)
		b.size = Vector2(84, 78)
		forms.append(b)
		form_box.add_child(b)
	box_btn = UiButton.new("Rahmen", Atlas.IC_SELECT, func() -> void:
		view.box_mode = not view.box_mode
		if view.box_mode:
			toast("Ziehe einen Rahmen um deine Schiffe")
		refresh())
	rally_btn = UiButton.new("", -1, _rally)
	rally_btn.painter = _paint_auto
	for b: UiButton in cmd + [form_btn, box_btn, rally_btn]:
		root.add_child(b)
	speed_btn = UiButton.new("", -1, func() -> void:
		view.speed = SPEEDS[(SPEEDS.find(view.speed) + 1) % SPEEDS.size()]
		speed_btn.queue_redraw())
	speed_btn.painter = _paint_speed
	pause_btn = UiButton.new("", Atlas.IC_PAUSE, pause)
	root.add_child(speed_btn)
	root.add_child(pause_btn)
	cheats = Cheats.new(self)
	cheat_btn = UiButton.new("", -1, func() -> void:
		cheats.visible = not cheats.visible
		cheats.show_rules())
	cheat_btn.painter = _paint_cheat
	cheat_btn.visible = App.settings.cheats
	root.add_child(cheat_btn)
	rank_box = UiButton.new("", -1, _rank_info)
	rank_box.painter = func(_b: UiButton, _r: Rect2, _down: bool) -> void: _draw_rank()
	root.add_child(rank_box)
	for c: Control in [res, note, info]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(c)
	mini.gui_input.connect(_mini_input)
	mini_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	mini_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_map.show_behind_parent = true
	mini_map.draw.connect(_draw_mini_map)
	mini.add_child(mini_map)
	root.add_child(mini)
	board.visible = view.sim.teams.size() > 2
	board.draw.connect(_draw_board)
	board.gui_input.connect(_board_input)
	root.add_child(board)
	res.draw.connect(_draw_res)
	note.draw.connect(_draw_note)
	info.draw.connect(_draw_info)
	mini.draw.connect(_draw_mini)
	for i in 6:
		var b := UiButton.new("", -1, _upgrade.bind(i))
		b.painter = _paint_upgrade.bind(i)
		b.visible = false
		up_tiles.append(b)
		root.add_child(b)
	root.add_child(form_box)
	root.add_child(cheats)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	k = App.hud_scale()
	scale = Vector2(k, k)
	var s := room()
	_m = App.margins() / k
	var l := _m.x
	var r := s.x - _m.z
	var b := s.y - _m.w
	# Verbände, Rohstoffe und Rang teilen sich den Platz bis zum Pausenknopf.
	var free1 := r - 204 - 58 - 8
	_squad_w = clampf((free1 - l - 547 - 12) / Squads.MAX - 5, 50.0, 78.0)
	var free0 := l + Squads.MAX * (_squad_w + 5) + 8
	var rx := clampf(s.x * 0.5 - 273, free0, maxf(free0, free1 - 547))
	_place(res, Rect2(rx, _m.y, 345, 46))
	_place(rank_box, Rect2(rx + 351, _m.y, 196, 46))
	_place(note, Rect2(s.x * 0.5 - 330, _m.y + 76, 660, 70))
	var my := _m.y + 142
	var mh := minf(86.0, (b - CARD_H - 88 - my) / 4.0)
	for i in 4:
		_place(missions[i], Rect2(r - 80, my + i * mh, 80, mh - 6))
	_place(mini, Rect2(r - 204, _m.y, 204, 112))
	_place(board, Rect2(r - 204, _m.y + 118, 118, view.sim.teams.size() * BOARD_ROW + 6))
	_place(pause_btn, Rect2(r - 204 - 58, _m.y, 52, 52))
	_place(speed_btn, Rect2(r - 204 - 58, _m.y + 58, 52, 52))
	_place(whole_btn, Rect2(r - 204 - 58, _m.y + 116, 52, 52))
	_place(cheat_btn, Rect2(r - 204 - 58, _m.y + 174, 52, 52))
	cheats.position = Vector2((s.x - cheats.size.x) * 0.5, _m.y + 132)
	modules.position = Vector2(l + 74, _m.y + 88)
	for i in 4:
		_place(chips[i], Rect2(l, _m.y + 88 + i * 70, 66, 64))
	for i in 3:
		_place([ship_btn, tower_btn, up_btn][i], Rect2(l, b - (3 - i) * (TAB.y + 5) + 5, TAB.x, TAB.y))
	# Rechts drei Befehle, darüber Auto-Sprung, Rahmen und Formation.
	var cw := 82.0
	for i in 3:
		_place(cmd[i], Rect2(r - (3 - i) * (cw + 6) + 6, b - CARD_H, cw, CARD_H))
	_place(rally_btn, Rect2(r - cw, b - CARD_H - 78, cw, 72))
	_place(form_box, Rect2(r - 88 - 452, b - CARD_H - 78 - 100, 452, 94))
	_place(box_btn, Rect2(r - cw * 2 - 6, b - CARD_H - 78, cw, 72))
	_place(form_btn, Rect2(r - cw * 3 - 12, b - CARD_H - 78, cw, 72))
	_row(cards, 150.0, r)
	_row(tower_cards, 230.0, r)
	_row(up_tiles, 230.0, r)
	_place(info, Rect2(clampf(s.x * 0.5 - 220, l, r), b - CARD_H - 284, 440, 172))


## Verteilt Karten in der unteren Leiste zwischen den Reitern und to.
func _row(list: Array[UiButton], widest: float, to: float) -> void:
	var x0 := _m.x + TAB.x + 8.0
	var n := list.size()
	if n == 0:
		return
	var w := minf(widest, (to - x0 - (n - 1) * 5) / n)
	var y := room().y - _m.w - CARD_H
	for i in n:
		_place(list[i], Rect2(x0 + i * (w + 5), y, w, CARD_H))


## Platz für die Anzeige in ihren eigenen Maßen.
func room() -> Vector2:
	return get_viewport().get_visible_rect().size / k


func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size
	c.queue_redraw()


## Berührt dieser Punkt ein Bedienelement?
func covers(p: Vector2) -> bool:
	if pause_box != null:
		return true
	p /= k
	var list: Array = [rank_box, ship_btn, up_btn, tower_btn, mini, pause_btn, speed_btn, whole_btn, board, cheat_btn, cheats, drop_sel, form_btn, box_btn, rally_btn] + missions + cards + tower_cards + up_tiles + picks + chips + squads + cmd + gates + [gate_all, squad_new] + modules.shown_controls()
	if form_box.visible:
		list.append(form_box)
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
	if App.settings.tips and view.running and _tip < TIPS.size():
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
	_arrange_tray()
	for c: Control in [res, rank_box, note, mini, board, ship_btn, tower_btn, up_btn] + chips:
		c.queue_redraw()
	_arrange_gates()
	_arrange_squads()
	modules.arrange(ship_btn.position.y - 8.0 - modules.position.y)
	for b: UiButton in missions + cmd + [form_btn]:
		b.visible = picked
		b.queue_redraw()
	form_box.visible = form_box.visible and picked
	rally_btn.queue_redraw()
	box_btn.active = view.box_mode
	box_btn.queue_redraw()
	form_btn.queue_redraw()
	for b in forms if form_box.visible else []:
		b.queue_redraw()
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

## Auftrag für die Auswahl: Der nächste Tipp auf die Karte sagt, wo.
func _mission(i: int) -> void:
	if view.aiming == BattleView.AIM_MISSION + i:
		view.aiming = -1
	else:
		var sel := view.selected().duplicate()
		view.aim_warp(PackedInt32Array())
		view.box_mode = false
		view.select(sel)
		view.aiming = BattleView.AIM_MISSION + i
		toast(MISSION_HINTS[i], Kit.GOLD, 7.0)
	refresh()


## Oder den Knopf gleich dorthin ziehen.
func _mission_pull(p: Vector2, phase: UiButton.Pull, i: int) -> void:
	_pull(phase, p, func() -> void: view.input.pull_order(view.selected().duplicate(), BattleInput.Aim.BLOCK + i as BattleInput.Aim, p))


## Bestätigt, was die Schiffe jetzt vorhaben.
func sent(kind: Mission.Kind, p: Dictionary, guarded: Array[Unit]) -> void:
	var sim := view.sim
	match kind:
		Mission.Kind.BLOCK, Mission.Kind.RING:
			var where := "Sperrkreis um %s" % sim.cell_name(p.cell) if kind == Mission.Kind.RING else \
				("Blockade zwischen %s und %s" % [sim.cell_name(p.lane.x), sim.cell_name(p.lane.y)] if p.lane.x >= 0 else "Blockade in Linie")
			if p.weak:
				toast("%s. Zum Sperren sind es zu wenige, es braucht Schiffe für Limit %d" % [where, int(Mission.CREW)], Kit.GOLD, 4.5)
			else:
				toast("%s: Schiffe gehen auf ihre Plätze" % where, Kit.CYAN, 3.0)
		Mission.Kind.GUARD:
			toast("Begleitschutz für %s" % name_of(guarded), Kit.CYAN, 2.5)
		Mission.Kind.PATROL:
			toast("Patrouille fliegt hin und her und greift an, was ihr begegnet", Kit.CYAN, 3.0)


func name_of(list: Array[Unit]) -> String:
	return "Verband %d" % list[0].group if list[0].group > 0 else list[0].def.title


## Wechselt die untere Leiste zwischen Schiffen und Anlagen.
func toggle_towers() -> void:
	_show_tray(Tray.SHIPS if tray == Tray.TOWERS and not picked else Tray.TOWERS)


## Reiter gewählt: Die Auswahl wird aufgehoben, die Leiste zeigt wieder, was man bauen kann.
func _show_tray(what: Tray) -> void:
	view.drop_selection()
	view.placing = -1
	tray = what
	refresh()


## Leiste unten: gewählte Schiffe oder der Inhalt des Reiters.
func _arrange_tray() -> void:
	_scan_picks()
	for list: Array in [[cards, Tray.SHIPS], [tower_cards, Tray.TOWERS], [up_tiles, Tray.UPGRADES]]:
		var on: bool = not picked and tray == list[1]
		for b: UiButton in list[0]:
			b.visible = on
			if on:
				b.queue_redraw()
	var shown: Array[UiButton] = []
	for i in PICKS:
		picks[i].visible = i < pick_defs.size()
		if picks[i].visible:
			shown.append(picks[i])
	drop_sel.visible = picked
	if picked:
		var to := cmd[0].position.x - 8.0 - 71.0   # am Ende steht „Abwählen“
		_row(shown, 126.0, to)
		var last := shown.back() as UiButton
		_place(drop_sel, Rect2(last.position.x + last.size.x + 5.0, last.position.y, 66, CARD_H))


## Fasst die Auswahl nach Bauplan zusammen, teure Schiffe zuerst.
func _scan_picks() -> void:
	pick_defs.clear()
	pick_info.clear()
	var by := {}
	for u: Unit in view.selected():
		if u.def.role != ShipDef.Role.WARSHIP:
			continue
		var e: Array = by.get(u.def, [0, 0.0])
		e[0] += 1
		e[1] += (u.hull + u.shield) / (u.hull_max + u.shield_max)
		by[u.def] = e
	var defs := by.keys()
	defs.sort_custom(func(a: ShipDef, b: ShipDef) -> bool: return a.cost > b.cost)
	for d: ShipDef in defs.slice(0, PICKS):
		pick_defs.append(d)
		pick_info.append([by[d][0], by[d][1] / by[d][0]])
	picked = not pick_defs.is_empty()


## Nur diese Sorte behalten. Ist es die einzige, holt ein Tipp sie ins Bild.
func _pick(i: int) -> void:
	if i >= pick_defs.size():
		return
	var d := pick_defs[i]
	if pick_defs.size() == 1:
		modules._look()
		return
	view.select(view.selected().filter(func(u: Unit) -> bool: return u.def == d))
	refresh()


## Lange drücken: diese Sorte aus der Auswahl nehmen.
func _pick_held(i: int) -> void:
	if i >= pick_defs.size():
		return
	var d := pick_defs[i]
	view.select(view.selected().filter(func(u: Unit) -> bool: return u.def != d))
	toast("%s abgewählt" % d.title, Kit.GOLD, 1.5)
	refresh()


func _tower(i: int) -> void:
	view.drop_selection()
	var d := view.sim.teams[0].fleet.towers[i]
	if view.placing == i:
		view.placing = -1
	elif view.sim.teams[0].ore < d.cost:
		toast("Zu wenig Erz für %s" % d.title)
		Sfx.play("deny", 0.6)
	else:
		view.aim_warp(PackedInt32Array())
		view.placing = i
		toast("%s %s" % [d.hint, "Lege sie auf den Weg des Gegners." if d.duty == ShipDef.Duty.MINES else "Tippe in ein grünes Gebiet."], Kit.GREEN, 6.0)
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


## Schalter „Auto-Sprung“. Aus: Der Spieler setzt jedes Schiff selbst ein.
func _rally() -> void:
	if view.aiming == BattleView.AIM_RALLY:
		view.aiming = -1
	elif view.sim.teams[0].auto:
		set_auto(false)
		toast("Auto-Sprung aus: Neue Schiffe warten, bis du sie aufs Schlachtfeld ziehst", Kit.TEXT, 4.0)
	else:
		view.aim_warp(PackedInt32Array())
		view.aiming = BattleView.AIM_RALLY
		toast("Tippe auf die Karte: Dorthin springen fertige Schiffe dann von selbst", Kit.GREEN, 5.0)
	refresh()


func set_auto(on: bool) -> void:
	view.sim.teams[0].auto = on
	App.settings.auto_jump = on
	App.save_settings()


# ------------------------------------------------------------------ Hyperraum

## Welche Schiffe diese Karte setzt: eins vom gewählten Typ oder alle, die warten.
func _gate_list(i: int) -> PackedInt32Array:
	var pool := view.sim.teams[0].pool
	if i < pool.size():
		return PackedInt32Array([i]) if pool[i] > 0 else PackedInt32Array()
	var out := PackedInt32Array()
	for k in pool.size():
		for n in pool[k]:
			out.append(k)
	return out


## Verstärkung ist in einen Verband gekommen: sagen, was sie jetzt tut.
func enlisted(squad: int, list: PackedInt32Array) -> void:
	var u := Squads.members(view.sim, squad - 1).back() as Unit
	var job := "stellt sich dazu"
	if u.mission != null:
		job = "macht mit: %s" % Mission.TITLES[u.mission.kind]
	elif u.order == Unit.Order.ATTACK:
		job = "greift mit an"
	elif u.order == Unit.Order.RETREAT:
		job = "zieht sich mit zurück"
	elif u.order == Unit.Order.HOLD:
		job = "hält mit die Position"
	toast("%s kommt in Verband %d und %s" % [view.sim.teams[0].ships[list[0]].title if list.size() == 1 else "Verstärkung", squad, job], Squads.TINT[squad - 1], 3.5)


## In welchen Verband Schiffe aus dem Hyperraum gerade kämen, 0: in keinen.
func _gate_squad() -> int:
	return view.enlist if not view.warping.is_empty() else view._only_squad(view.selected())


## Angetippt: Der nächste Tipp auf die Karte setzt das Schiff.
func _gate(i: int) -> void:
	var list := _gate_list(i)
	if view.warping == list:
		list = PackedInt32Array()
	view.aim_warp(list)
	if not list.is_empty():
		toast("Tippe auf die Karte: Genau dort kommt %s aus dem Hyperraum" % (view.sim.teams[0].ships[i].title if i < gates.size() else "die ganze Verstärkung"), Kit.CYAN, 4.0)
	refresh()


## Von der Leiste direkt aufs Schlachtfeld ziehen.
func _gate_pull(p: Vector2, phase: UiButton.Pull, i: int) -> void:
	_pull(phase, p, func() -> void: view.input.pull_warp(_gate_list(i), p))
	if phase != UiButton.Pull.MOVE:
		view.aim_warp(PackedInt32Array())
		refresh()


## Verband auf die Karte ziehen: Dorthin fliegt er.
func _squad_pull(p: Vector2, phase: UiButton.Pull, i: int) -> void:
	_pull(phase, p, func() -> void: view.input.pull_order(Squads.members(view.sim, i), BattleInput.Aim.MOVE, p))


## „Angriff“ auf die Karte ziehen: Dorthin fliegen und unterwegs alles bekämpfen.
func _attack_pull(p: Vector2, phase: UiButton.Pull) -> void:
	if view.command_group().is_empty():
		if phase == UiButton.Pull.DROP:
			_nobody()
		return
	_pull(phase, p, func() -> void: view.input.pull_order(view.command_group().duplicate(), BattleInput.Aim.ATTACK, p))


func _pull(phase: UiButton.Pull, p: Vector2, move: Callable) -> void:
	match phase:
		UiButton.Pull.MOVE:
			move.call()
		UiButton.Pull.DROP:
			view.input.drop(p)
		UiButton.Pull.STOP:
			view.input.cancel()


## Neu fertig: Beim ersten Mal erklären, was zu tun ist.
func ready_ship(i: int) -> void:
	if view.sim.teams[0].auto:
		return
	var d := view.sim.teams[0].ships[i]
	toast("%s wartet im Hyperraum: Zieh die Karte aufs Schlachtfeld" % d.title, Kit.CYAN, 3.0)


func _arrange_gates() -> void:
	var pool := view.sim.teams[0].pool
	var n := view.sim.teams[0].waiting()
	var shown: Array[UiButton] = []
	for i in gates.size():
		gates[i].visible = pool[i] > 0
		if pool[i] > 0:
			shown.append(gates[i])
	gate_all.visible = n > 1
	if n > 1:
		shown.append(gate_all)
	gate_box.visible = n > 0
	if n == 0:
		if not view.warping.is_empty():
			view.aim_warp(PackedInt32Array())
		return
	var s := room()
	var x0 := _m.x + TAB.x + 12.0
	var x1 := s.x - _m.z - 3 * 88.0 - 8.0
	var w := minf(104.0, (x1 - x0 - 24.0) / shown.size() - 6.0)
	var full := shown.size() * (w + 6.0) - 6.0
	var x := (x0 + x1 - full) * 0.5
	var y := s.y - _m.w - CARD_H - 84.0
	gate_box.position = Vector2(x - 10, y - 20)
	gate_box.size = Vector2(full + 20, 98)
	for b in shown:
		b.position = Vector2(x, y)
		b.size = Vector2(w, 70)
		b.queue_redraw()
		x += w + 6.0
	gate_box.queue_redraw()


func _draw_gate_box() -> void:
	var r := Rect2(Vector2.ZERO, gate_box.size)
	var g := _gate_squad()
	var tone := Squads.TINT[g - 1] if g > 0 else Color(0.8, 0.92, 1.0)
	Kit.panel(gate_box, r, Color(0.02, 0.06, 0.11, 0.80), Color(tone, 0.95 if g > 0 else 0.55), 10)
	var say := "IM HYPERRAUM" if r.size.x < 330 else "IM HYPERRAUM: AUFS SCHLACHTFELD ZIEHEN"
	if g > 0:
		say = "KOMMT IN VERBAND %d" % g if r.size.x < 330 else "IM HYPERRAUM: KOMMT IN VERBAND %d" % g
	Kit.text(gate_box, say, Vector2(12, 15), 12, Color(tone, 0.95), 0, Kit.BOLD)


func _paint_gate(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[0]
	var on := view.warping.size() == 1 and view.warping[0] == i
	var glow := 0.5 + 0.5 * sin(view.clock * 4.0)
	Kit.panel(b, r, Color(0.35, 0.42, 0.48, 0.55 if on or down else 0.28), Color(1, 1, 1, 0.95) if on else Color(0.72, 0.86, 0.95, 0.45 + 0.35 * glow), 8, 2.4 if on else 1.6)
	_ship_icon(b, ts.ships[i], Vector2(r.size.x * 0.5, 30), r.size.x, 40, Color(0.80, 0.84, 0.88, 0.75 + 0.2 * glow))
	Kit.text(b, _short(ts.ships[i].title, r.size.x, 12, 8.0), Vector2(r.size.x * 0.5, r.size.y - 7), 12, Kit.TEXT, 1)
	if ts.pool[i] > 1:
		b.draw_circle(Vector2(r.size.x - 13, 14), 11, Color(0.86, 0.94, 1.0))
		Kit.text(b, str(ts.pool[i]), Vector2(r.size.x - 13, 19), 15, Color("0b2338"), 1, Kit.BOLD)


func _paint_gate_all(b: UiButton, r: Rect2, down: bool, _i: int) -> void:
	var on := view.warping.size() > 1
	Kit.panel(b, r, Color(Kit.CYAN, 0.42 if on or down else 0.18), Color(1, 1, 1, 0.95) if on else Kit.CYAN, 8, 2.4 if on else 1.6)
	Kit.icon(b, Atlas.IC_ALL, Vector2(r.size.x * 0.5, 28), 34)
	Kit.text(b, "Alle %d" % view.sim.teams[0].waiting(), Vector2(r.size.x * 0.5, r.size.y - 8), 14, Kit.TEXT, 1, Kit.BOLD)


func _card(i: int) -> void:
	view.drop_selection()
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


## Vorhandene Verbände nebeneinander, dahinter der Knopf für einen neuen.
func _arrange_squads() -> void:
	var x := _m.x
	for i in Squads.MAX:
		var b := squads[i]
		b.visible = view.squads.infos[i].n > 0
		if b.visible:
			_place(b, Rect2(x, _m.y, _squad_w, 72))
			x += _squad_w + 5
	squad_new.visible = Squads.free_for(view.sim, view.selected()) >= 0
	if squad_new.visible:
		_place(squad_new, Rect2(x, _m.y, _squad_w, 72))


## Tippen wählt den Verband, zweimal kurz springt zu ihm, später nochmal hebt die Auswahl auf.
func _squad(i: int) -> void:
	var f := view.squads.infos[i]
	var now := Time.get_ticks_msec()
	var twice := _squad_last == i and now - _squad_at < 450
	_squad_last = i
	_squad_at = now
	if twice:
		view.glide(f.pos, maxf(view.zoom, 0.45))
		view.pick_squad(i)
	elif f.picked == f.n and view.selected().size() == f.n:
		view.select([] as Array[Unit])
	else:
		view.pick_squad(i)


func _squad_new() -> void:
	var i := view.form_squad()
	if i < 0:
		return
	Sfx.buzz(20)
	toast("Verband %d steht: %d Schiffe. Tippe oben links auf die %d, um ihn zu wählen" % [i + 1, view.squads.infos[i].n, i + 1], Squads.TINT[i], 3.5)
	refresh()


func _squad_ripe(i: int) -> void:
	var n := view.selected().filter(func(u: Unit) -> bool: return u.group != i + 1).size()
	toast("Loslassen: %s. Ziehen: losschicken" % ("Verband %d auflösen" % (i + 1) if n == 0 else "%d %s in Verband %d aufnehmen" % [n, "Schiff" if n == 1 else "Schiffe", i + 1]), Squads.TINT[i], 2.0)


## Lange drücken: Ausgewählte Schiffe kommen dazu. Gibt es keine anderen, löst er sich auf.
func _squad_held(i: int) -> void:
	var list := view.selected().filter(func(u: Unit) -> bool: return u.group != i + 1)
	if list.is_empty():
		var old := Squads.members(view.sim, i)
		Squads.assign(old, -1)
		view.select(old)
		toast("Verband %d aufgelöst" % (i + 1), Kit.GOLD)
	else:
		Squads.assign(list, i)
		view.pick_squad(i)
		toast("%d %s zu Verband %d" % [list.size(), "Schiff kommt" if list.size() == 1 else "Schiffe kommen", i + 1], Squads.TINT[i])
	view.squads.scan(view.sim)
	refresh()


## Lange drücken: nur die, die gerade im Bild sind.
func _chip_held(i: int) -> void:
	var seen := view._view_rect
	var list: Array[Unit] = view.sim.warships(0).filter(func(u: Unit) -> bool: return (i == 0 or u.def.tier == i - 1) and seen.has_point(u.pos))
	view.select(list)
	toast("%d %s im Bild ausgewählt" % [list.size(), "Schiff" if list.size() == 1 else "Schiffe"], Kit.GREEN, 2.0)


func _order(i: int) -> void:
	if view.command_group().is_empty():
		_nobody()
		return
	var who := "Auswahl"
	if view.selected().size() == view.sim.warships(0).size():
		who = "Ganze Flotte"
	var squad := Squads.exactly(view.sim, view.selected())
	if squad >= 0:
		who = "Verband %d" % (squad + 1)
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


func _nobody() -> void:
	toast("Wähle erst Schiffe oder einen Verband aus. „Alle“ links nimmt die ganze Flotte", Kit.GOLD, 3.5)
	Sfx.play("deny", 0.5)


## Auswahl der Formation über den Knöpfen rechts unten.
func _pick_formation(i: int) -> void:
	view.set_formation(i as Formation.Type)
	form_box.visible = false
	var squad := view._only_squad(view.selected())
	toast("%s%s. %s" % ["Verband %d: " % squad if squad > 0 else "", Formation.TITLES[i], Formation.HINTS[i]], Squads.TINT[squad - 1] if squad > 0 else Kit.CYAN, 3.0)
	Sfx.buzz(15)
	refresh()


## Ein echter Schalter, damit man auf einen Blick sieht, ob Schiffe von selbst kommen.
func _paint_auto(b: UiButton, r: Rect2, down: bool) -> void:
	var on := view.sim.teams[0].auto
	var pick := view.aiming == BattleView.AIM_RALLY
	var col := Kit.GOLD if pick else Kit.GREEN if on else Kit.DIM
	Kit.panel(b, r, Color(col, 0.28) if on or pick or down else Color(Kit.DEEP, 0.92), Color(col, 0.95), 10)
	var c := Vector2(r.size.x * 0.5, 23)
	if pick:
		Kit.icon(b, Atlas.IC_FLAG, c, 28, Kit.GOLD)
	else:
		var a := c + Vector2(-13, 0)
		var z := c + Vector2(13, 0)
		b.draw_circle(a, 12, col.darkened(0.45))
		b.draw_circle(z, 12, col.darkened(0.45))
		b.draw_rect(Rect2(a.x, c.y - 12, 26, 24), col.darkened(0.45))
		b.draw_circle(z if on else a, 9.5, Color.WHITE if on else Color(0.72, 0.78, 0.84))
	Kit.text(b, "Auto-Sprung", Vector2(r.size.x * 0.5, r.size.y - 22), 12, Kit.TEXT, 1)
	Kit.text(b, "Ort antippen" if pick else "AN" if on else "AUS", Vector2(r.size.x * 0.5, r.size.y - 7), 12, col.lightened(0.25), 1, Kit.BOLD)


func _paint_form_btn(b: UiButton, r: Rect2, down: bool) -> void:
	var f := view.form_of(view.selected())
	Kit.panel(b, r, Color(Kit.CYAN, 0.30) if form_box.visible or down else Color(Kit.DEEP, 0.92), Color(Kit.CYAN, 0.95), 10)
	Kit.formation(b, f, Vector2(r.size.x * 0.5, r.size.y * 0.40), 34.0, Kit.CYAN.lightened(0.5))
	Kit.text(b, Formation.TITLES[f], Vector2(r.size.x * 0.5, r.size.y - 9), 14, Kit.TEXT, 1)


func _paint_form(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var on := view.form_of(view.selected()) == i
	Kit.panel(b, r, Color(0.04, 0.30, 0.20, 0.95) if on or down else Color(Kit.DEEP, 0.95), Kit.GREEN if on else Color(Kit.CYAN, 0.9), 8, 2.2 if on else 1.5)
	Kit.formation(b, i, Vector2(r.size.x * 0.5, r.size.y * 0.40), 40.0, Kit.CYAN.lightened(0.5))
	Kit.text(b, Formation.TITLES[i], Vector2(r.size.x * 0.5, r.size.y - 9), 14, Kit.TEXT, 1)


func toggle_upgrades() -> void:
	_show_tray(Tray.SHIPS if tray == Tray.UPGRADES and not picked else Tray.UPGRADES)


func _upgrade(i: int) -> void:
	view.drop_selection()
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
	pause_box.size = room()
	pause_box.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_box.draw.connect(_paint_ice.bind(pause_box))
	pause_box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed:
			_resume()
			view.thaw())
	var menu := UiButton.new("Zum Menü", -1, _park)
	menu.accent = Kit.LINE
	var s := room()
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
			_back.call_deferred()
		NOTIFICATION_APPLICATION_PAUSED:   # App verlassen: Android darf sie ab jetzt jederzeit beenden
			view.freeze()
			freeze.call_deferred()
		NOTIFICATION_APPLICATION_FOCUS_OUT:   # etwa die Benachrichtigungen heruntergezogen
			if OS.has_feature("mobile"):
				view.running = false
				freeze.call_deferred()


## Zurück-Taste oder Zurück-Geste: erst das Angefangene abbrechen, dann Pause.
func _back() -> void:
	if pause_box != null:
		_resume()
	elif view.input.cancel():
		view.aim_warp(PackedInt32Array())
	elif not view.warping.is_empty() or view.placing >= 0 or view.aiming >= 0 or view.box_mode:
		view.aim_warp(PackedInt32Array())
		view.box_mode = false
	elif form_box.visible:
		form_box.visible = false
	elif cheats.visible:
		cheats.visible = false
	elif tray == Tray.UPGRADES and not picked:
		toggle_upgrades()
	elif tray == Tray.TOWERS and not picked:
		toggle_towers()
	else:
		pause()
		return
	refresh()


# ------------------------------------------------------------------ Zeichnen

func _paint_mission(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var on := view.aiming == BattleView.AIM_MISSION + i or view.input.aim == BattleInput.Aim.BLOCK + i
	var busy := view.selection.size() > 0 and view.selection.all(func(u: Unit) -> bool: return u.mission != null and u.mission.kind == i)
	Kit.panel(b, r, Color(Kit.GOLD, 0.34) if on or down else (Color(0.04, 0.30, 0.20, 0.92) if busy else Color(Kit.DEEP, 0.92)), Kit.GOLD if on else (Kit.GREEN if busy else Color(Kit.CYAN, 0.95)), 10, 2.4 if on or busy else 1.6)
	Kit.mission(b, i, Vector2(r.size.x * 0.5, r.size.y * 0.40), minf(40.0, r.size.y * 0.52), Color(1.0, 0.93, 0.72) if on else Kit.CYAN.lightened(0.5))
	Kit.text(b, MISSIONS[i], Vector2(r.size.x * 0.5, r.size.y - 9), 13, Kit.TEXT, 1)


func _draw_res() -> void:
	var ts := view.sim.teams[0]
	Kit.panel(res, Rect2(Vector2.ZERO, res.size), Kit.PANEL, Kit.LINE, 12)
	Kit.icon(res, Atlas.IC_ORE, Vector2(28, 23), 30)
	Kit.text(res, Kit.num(ts.ore), Vector2(48, 31), 23, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(res, "+%d/s" % roundi(ts.income), Vector2(140, 30), 17, Kit.GREEN, 0, Kit.BOLD)
	Kit.icon(res, Atlas.IC_CAP, Vector2(226, 23), 26, Kit.CYAN)
	var used := view.sim.supply(0)
	var full := used >= ts.supply_max - 2
	Kit.text(res, "%d/%d" % [used, ts.supply_max], Vector2(244, 31), 21, Kit.GOLD if full else Kit.TEXT, 0, Kit.BOLD)
	if view.sim.domination:   # Punkte der Vorherrschaft: wer leer ist, verliert
		var n := view.sim.sides
		var w := (res.size.x + 8.0) / n - 8.0
		for s in n:
			var f := view.sim.tickets[s] / BattleSim.TICKETS
			var x := s * (w + 8.0)
			var right := s == 0 and n == 2   # Zu zweit treffen sich die Balken in der Mitte.
			var col := Kit.TEAM[view.sim.teams.find_custom(func(o: TeamState) -> bool: return o.side == s)]
			res.draw_rect(Rect2(x, 51, w, 13), Color(0, 0.02, 0.05, 0.8))
			res.draw_rect(Rect2(x + w * (1.0 - f) if right else x, 51, w * f, 13), Color(col, 0.75))
			Kit.text(res, str(ceili(view.sim.tickets[s])), Vector2(x + w - 6 if right else x + 6, 62), 12, Color.WHITE, 2 if right else 0, Kit.BOLD)


func _draw_note() -> void:
	if msg_t <= 0.0:
		return
	var a := minf(1.0, msg_t * 3.0)
	var rows := PackedStringArray([msg])
	if Kit.text_w(msg, 17) > 600.0:   # in der Mitte umbrechen
		var cut := -1
		for i in msg.length():
			if msg[i] == " " and (cut < 0 or absi(i - msg.length() / 2) < absi(cut - msg.length() / 2)):
				cut = i
		rows = PackedStringArray([msg.left(cut), msg.substr(cut + 1)])
	var w := 0.0
	for s in rows:
		w = maxf(w, Kit.text_w(s, 17))
	var c := note.size.x * 0.5
	Kit.panel(note, Rect2(c - w * 0.5 - 16, 0, w + 32, 12 + 22 * rows.size()), Color(0.02, 0.06, 0.1, 0.8 * a), Color(msg_col, 0.6 * a), 8)
	for i in rows.size():
		Kit.text(note, rows[i], Vector2(c, 23 + 22 * i), 17, Color(msg_col, a), 1)


## Schiffsbild so groß, dass Klassen unterscheidbar bleiben und in die Karte passen.
func _ship_icon(b: Control, d: ShipDef, c: Vector2, w: float, h: float, tint: Color, skin := 0) -> void:
	var want := w * lerpf(0.46, 0.95, clampf(sqrt(d.length / 290.0), 0.0, 1.0))
	Portraits.draw(b, d.sprite, c, want, h * 1.12, tint, skin)


func _paint_card(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[0]
	var d := ts.ships[i]
	var open := ts.rank >= d.rank
	var ok := view.sim.can_build(0, i)
	Kit.panel(b, r, Color(0.05, 0.28, 0.5, 0.92) if ok else Color(0.03, 0.12, 0.21, 0.92), Kit.CYAN if down else (Color("2f9bd6") if ok else Color(Kit.LINE, 0.5)), 8)
	var tint := Color.WHITE if ok else (Color(0.72, 0.78, 0.85, 0.85) if open else Color(0.55, 0.64, 0.74, 0.55))
	_ship_icon(b, d, Vector2(r.size.x * 0.5, 42), r.size.x, 46, tint)
	Kit.text(b, _short(d.title, r.size.x, 13, 12.0), Vector2(7, 17), 13, Color(Kit.TEXT, 0.95 if open else 0.55))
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
		b.draw_circle(Vector2(r.size.x - 16, 35), 11, Kit.GREEN)
		Kit.text(b, str(n), Vector2(r.size.x - 16, 40), 15, Color("04210f"), 1, Kit.BOLD)


func _paint_tower(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var ts := view.sim.teams[0]
	var d := ts.fleet.towers[i]
	var ok := ts.ore >= d.cost
	var on := view.placing == i
	Kit.panel(b, r, Color(Kit.GREEN, 0.25) if on else (Color(0.05, 0.28, 0.5, 0.92) if ok else Color(0.03, 0.12, 0.21, 0.92)), Kit.GREEN if on or down else (Color("2f9bd6") if ok else Color(Kit.LINE, 0.5)), 8)
	var tint := Color.WHITE if ok else Color(0.6, 0.7, 0.8, 0.75)
	var at := Vector2(36, 56)
	Portraits.draw(b, d.sprite, at, 62, 58, tint)
	Kit.text(b, d.title, Vector2(9, 18), 15 if Kit.text_w(d.title, 15, Kit.BOLD) < r.size.x - 16 else 13, Kit.TEXT, 0, Kit.BOLD)
	Kit.paragraph(b, ["gegen Jäger", "gegen Kreuzer", "sehr weit", "sperrt Planeten", "Falle", "+4 Erz/s"][i], Rect2(70, 28, r.size.x - 74, 40), 12)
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


func _short(s: String, w: float, fs := 11, pad := 14.0) -> String:
	if Kit.text_w(s, fs) <= w - pad:
		return s
	var n := s.length() - 1
	while n > 3 and Kit.text_w(s.left(n) + ".", fs) > w - pad:
		n -= 1
	return s.left(n) + "."


## Reiter links unten: Symbol, Name, beim Ausbau dazu, was gerade geht oder läuft.
func _paint_tab(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var on := tray == i and not picked
	var tone: Color = [Kit.CYAN, Color("8fc7ff"), Color("37d6c8")][i]
	Kit.panel(b, r, Color(tone, 0.32) if on or down else Color(0.02, 0.10, 0.16, 0.90), Color(tone, 1.0 if on else 0.55), 10, 2.2 if on else 1.4)
	Kit.icon(b, b.icon_idx, Vector2(22, r.size.y * 0.5), 26, tone.lightened(0.5 if on else 0.2))
	Kit.text(b, b.caption, Vector2(39, r.size.y * 0.5 + 6), 17, Kit.TEXT if on else Color(Kit.TEXT, 0.82), 0, Kit.BOLD)
	if i < Tray.UPGRADES:
		return
	var ts := view.sim.teams[0]
	var ok := 0
	var run := 0.0
	for u in 6:
		if view.sim.can_upgrade(0, u):
			ok += 1
		if ts.up_left[u] > 0:
			run = maxf(run, 1.0 - ts.up_left[u] / Catalog.UPGRADES[u].times[ts.levels[u] - 1])
	if run > 0.0:
		b.draw_rect(Rect2(10, r.size.y - 9, r.size.x - 24, 4), Color(0, 0, 0, 0.5))
		b.draw_rect(Rect2(10, r.size.y - 9, (r.size.x - 24) * run, 4), Kit.GREEN)
	if ok > 0:
		b.draw_circle(Vector2(r.size.x - 11, 11), 10, Kit.GREEN)
		Kit.text(b, str(ok), Vector2(r.size.x - 11, 16), 14, Color("04210f"), 1, Kit.BOLD)


## Gewählte Schiffe eines Bauplans: Bild, Anzahl, Zustand.
func _paint_pick(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	if i >= pick_defs.size():
		return
	var d := pick_defs[i]
	Kit.panel(b, r, Color(0.05, 0.36, 0.24, 0.94) if down else Color(0.03, 0.17, 0.15, 0.92), Kit.GREEN, 8)
	_ship_icon(b, d, Vector2(r.size.x * 0.5, 43), r.size.x, 46, Color.WHITE)
	Kit.text(b, _short(d.title, r.size.x, 13), Vector2(8, 17), 13, Kit.TEXT)
	Kit.text(b, "%d×" % pick_info[i][0], Vector2(9, r.size.y - 13), 18, Kit.TEXT, 0, Kit.BOLD)
	var life: float = pick_info[i][1]
	b.draw_rect(Rect2(40, r.size.y - 22, r.size.x - 50, 6), Color(0, 0, 0, 0.55))
	b.draw_rect(Rect2(40, r.size.y - 22, (r.size.x - 50) * life, 6), Kit.GREEN if life > 0.5 else (Kit.GOLD if life > 0.25 else Kit.RED))


func _paint_upgrade(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var d := Catalog.UPGRADES[i]
	var ts := view.sim.teams[0]
	var c := ts.upgrade_cost(i)
	var ok := view.sim.can_upgrade(0, i)
	var run := ts.up_left[i] > 0.0
	Kit.panel(b, r, Color(0.04, 0.30, 0.33, 0.94) if ok or down else Color(0.03, 0.12, 0.17, 0.92), Color("37d6c8") if ok else Color(Kit.LINE, 0.5), 8)
	Kit.icon(b, Atlas.NAMES[d.icon], Vector2(23, 22), 27, Color("7ff0e4") if ok or run else Kit.DIM)
	Kit.text(b, d.title, Vector2(42, 21), 16, Kit.TEXT, 0, Kit.BOLD)
	for n in d.max_level():
		b.draw_rect(Rect2(42 + n * 13, 28, 10, 5), Color("37d6c8") if n < ts.levels[i] else Color(1, 1, 1, 0.14))
	Kit.paragraph(b, d.effect.replace(" %", "\u00a0%"), Rect2(10, 38, r.size.x - 14, 32), 13)
	if run:
		var f := 1.0 - ts.up_left[i] / d.times[ts.levels[i] - 1]
		b.draw_rect(Rect2(10, r.size.y - 13, r.size.x - 24, 6), Color(0, 0, 0, 0.5))
		b.draw_rect(Rect2(10, r.size.y - 13, (r.size.x - 24) * f, 6), Kit.GREEN)
	elif c == 0:
		Kit.text(b, "voll ausgebaut", Vector2(r.size.x - 10, r.size.y - 8), 13, Kit.GREEN, 2)
	else:
		Kit.icon(b, Atlas.IC_ORE, Vector2(r.size.x - 12 - Kit.text_w(Kit.num(c), 17, Kit.BOLD) - 12, r.size.y - 14), 18)
		Kit.text(b, Kit.num(c), Vector2(r.size.x - 12, r.size.y - 8), 17, Kit.TEXT if ts.ore >= c else Kit.RED, 2, Kit.BOLD)


func _paint_chip(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var n := 0
	var sel := 0
	for u in view.sim.warships(0):
		if i == 0 or u.def.tier == i - 1:
			n += 1
			if u.selected:
				sel += 1
	var on := n > 0 and sel == n
	Kit.panel(b, r, Color(0.04, 0.30, 0.20, 0.92) if on or down else Color(0.03, 0.11, 0.2, 0.8), Kit.GREEN if sel > 0 else Color(Kit.LINE, 0.9 if n > 0 else 0.4), 8)
	Kit.icon(b, b.icon_idx, Vector2(r.size.x * 0.5, 24), 30, Color(1, 1, 1, 0.95 if n > 0 else 0.35))
	Kit.text(b, "%s %d" % [["Alle", "Klein", "Mittel", "Groß"][i], n], Vector2(r.size.x * 0.5, 57), 13, Color(Kit.TEXT, 1.0 if n > 0 else 0.4), 1)


func _paint_drop_sel(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.panel(b, r, Color(0.06, 0.42, 0.55, 0.94) if down else Color(0.03, 0.11, 0.2, 0.86), Color(Kit.TEXT, 0.6), 8)
	var c := Vector2(r.size.x * 0.5, r.size.y * 0.42)
	for d: Vector2 in [Vector2(10, 10), Vector2(10, -10)]:
		b.draw_line(c - d, c + d, Kit.TEXT, 3.5, true)
	Kit.text(b, "Abwählen", Vector2(r.size.x * 0.5, r.size.y - 8), 12, Kit.TEXT, 1)


func _paint_whole(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.panel(b, r, Color(Kit.CYAN, 0.30) if down else Color(Kit.DEEP, 0.92), Color(Kit.CYAN, 0.95), 10)
	var c := r.get_center()
	for i in 4:   # vier Ecken eines Rahmens um eine kleine Welt
		var q := Vector2(-1 if i % 2 == 0 else 1, -1 if i < 2 else 1) * 14.0
		b.draw_polyline(PackedVector2Array([c + Vector2(q.x * 0.45, q.y), c + q, c + Vector2(q.x, q.y * 0.45)]), Kit.CYAN.lightened(0.35), 3.0)
	b.draw_circle(c, 4.5, Kit.CYAN.lightened(0.35))


func _paint_cheat(b: UiButton, r: Rect2, down: bool) -> void:
	var on := cheats.visible or not view.sim.teams[0].cheats.is_empty()
	Kit.panel(b, r, Color(Kit.GOLD, 0.30) if on or down else Color(0.12, 0.09, 0.02, 0.9), Color(Kit.GOLD, 0.9), 10)
	Kit.icon(b, Atlas.IC_STAR, Vector2(r.size.x * 0.5, 20), 24, Kit.GOLD)
	Kit.text(b, "Cheats", Vector2(r.size.x * 0.5, r.size.y - 7), 12, Kit.TEXT, 1, Kit.BOLD)


func _paint_speed(b: UiButton, r: Rect2, down: bool) -> void:
	var on := view.speed != 1.0
	Kit.panel(b, r, Color(Kit.CYAN, 0.30) if on or down else Color(Kit.DEEP, 0.92), Color(Kit.CYAN, 0.95), 10)
	Kit.icon(b, Atlas.IC_SPEED, Vector2(r.size.x * 0.5, 19), 24, Kit.CYAN.lightened(0.35))
	Kit.text(b, "½×" if view.speed < 1.0 else "%d×" % int(view.speed), Vector2(r.size.x * 0.5, r.size.y - 7), 14, Kit.TEXT, 1, Kit.BOLD)


func _paint_squad(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var f := view.squads.infos[i]
	if f.lead == null:
		return
	var col := Squads.TINT[i]
	var on := f.picked == f.n
	var line := Kit.GREEN if f.picked > 0 else Color(col, 0.75)
	if f.hot and fmod(view.clock, 0.6) < 0.3:
		line = Kit.RED
	Kit.panel(b, r, Color(0.04, 0.30, 0.20, 0.92) if on or down else Color(0.03, 0.11, 0.2, 0.86), line, 8, 2.2)
	_ship_icon(b, f.lead, Vector2(r.size.x * 0.5 + 9, r.size.y * 0.36), minf(64.0, r.size.x - 14), 36, Color.WHITE)
	if f.job >= 0:
		Kit.mission(b, f.job, Vector2(19, r.size.y - 22), 21, Kit.GOLD)
	b.draw_colored_polygon(PackedVector2Array([Vector2(8, 1), Vector2(25, 1), Vector2(25, 21), Vector2(1, 21), Vector2(1, 8)]), col)
	Kit.text(b, str(i + 1), Vector2(13, 17), 17, Color("0b2338"), 1, Kit.BOLD)
	Kit.text(b, str(f.n), Vector2(r.size.x - 8, r.size.y - 13), 15, Kit.TEXT, 2, Kit.BOLD)
	b.draw_rect(Rect2(8, r.size.y - 9, r.size.x - 16, 4), Color(0, 0, 0, 0.55))
	b.draw_rect(Rect2(8, r.size.y - 9, (r.size.x - 16) * f.life, 4), Kit.GREEN if f.life > 0.5 else (Kit.GOLD if f.life > 0.25 else Kit.RED))


func _paint_squad_new(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.panel(b, r, Color(0.06, 0.42, 0.55, 0.94) if down else Color(0.04, 0.24, 0.34, 0.92), Kit.CYAN, 8, 2.0)
	var c := Vector2(r.size.x * 0.5, r.size.y * 0.36)
	b.draw_rect(Rect2(c.x - 11, c.y - 2.5, 22, 5), Kit.TEXT)
	b.draw_rect(Rect2(c.x - 2.5, c.y - 11, 5, 22), Kit.TEXT)
	Kit.text(b, "Verband", Vector2(r.size.x * 0.5, r.size.y - 9), 13, Kit.TEXT, 1, Kit.BOLD)


## Rangliste: Farbe, Name und Planeten jeder Mannschaft. Ein Tipp zeigt ihre Werft.
func _draw_board() -> void:
	var sim := view.sim
	Kit.panel(board, Rect2(Vector2.ZERO, board.size), Color(0.01, 0.04, 0.08, 0.80), Color(Kit.LINE, 0.7), 8)
	for t in sim.teams.size():
		var ts := sim.teams[t]
		var y := 3.0 + t * BOARD_ROW
		var col := Kit.TEAM[t]
		var a := 1.0 if ts.alive else 0.35
		board.draw_rect(Rect2(6, y + 5, 5, BOARD_ROW - 10), Color(col, a))
		if ts.side == 0 and t > 0:   # Verbündete
			board.draw_arc(Vector2(105, y + 14), 8.5, 0, TAU, 20, Color(Kit.GREEN, 0.7 * a), 1.5, true)
		Kit.text(board, view.title(t), Vector2(17, y + 20), 15, Color(col.lightened(0.45), a), 0, Kit.BOLD, 76)
		if ts.alive:
			Kit.text(board, str(ts.held), Vector2(105, y + 19), 15, Kit.TEXT, 1, Kit.BOLD)
		else:
			board.draw_line(Vector2(15, y + 15), Vector2(112, y + 15), Color(col, 0.6), 1.5)


func _board_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		var t := clampi(int((e.position.y - 3.0) / BOARD_ROW), 0, view.sim.teams.size() - 1)
		view.glide(view.sim.teams[t].station.pos, maxf(view.zoom, 0.45))


## Jemand ist ausgeschieden, das Gefecht läuft weiter.
func knocked_out(t: int) -> void:
	board.queue_redraw()
	if t != 0:
		var mate := view.sim.teams[t].side == 0
		toast("%s ist geschlagen%s" % [view.title(t), "" if mate else "! Seine Planeten sind frei"], Kit.RED if mate else Kit.GOLD, 5.0)
		Sfx.play("lose" if mate else "win", 0.7)
		return
	view.select([] as Array[Unit])
	view.running = false
	pause_box = Dialog.make("DEINE WERFT IST GEFALLEN", "Dein Verbündeter kämpft weiter. Gewinnt er, hast du auch gewonnen.", [
		["Zuschauen", Kit.CYAN, _resume],
		["Aufgeben", Kit.GOLD, func() -> void:
			_resume()
			view.give_up()],
	], [], Kit.RED)
	add_child(pause_box)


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
		if cp.contested or cp.progress < 0.999 and cp.progress > 0.02:
			mini.draw_arc(o + cp.pos * k, 5, 0, TAU, 14, Kit.GOLD if cp.contested else Kit.team_color(cp.by), 2, true)
	for u in sim.units:
		if not u.shown():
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
		view.stop_glide()
		view.input.inertia = Vector2.ZERO


func _draw_info() -> void:
	if info_ship == null:
		return
	var d := info_ship
	var r := Rect2(Vector2.ZERO, info.size)
	var foe := info_unit != null
	r.size.y -= 22.0 if d.modules.is_empty() else 0.0
	Kit.panel(info, r, Color(0.02, 0.07, 0.12, 0.95), Kit.RED if foe and info_unit.side != 0 else Kit.CYAN, 12)
	_info_icon(info)
	Kit.text(info, d.title, Vector2(148, 30), 21, Kit.TEXT, 0, Kit.BOLD)
	for i in info_unit.stars if foe else 0:
		Kit.icon(info, Atlas.IC_STAR, Vector2(r.size.x - 24 - i * 24, 23), 20, Kit.GOLD)
	Kit.paragraph(info, d.hint, Rect2(148, 36, 280, 50), 14)
	var hull := info_unit.hull if foe else d.hull
	var sh := info_unit.shield if foe else d.shield
	if d.duty == ShipDef.Duty.MINES:
		return
	if not d.modules.is_empty():
		Kit.text(info, "Module: " + ", ".join(d.modules.map(func(m: ModuleDef) -> String: return m.title)), Vector2(16, 158), 14, Kit.CYAN)
	Kit.text(info, "Hülle %s   Schild %s%s" % [Kit.num(maxf(0, hull)), Kit.num(sh), "   Schaden/s %d" % d.dps() if d.weapons else ""], Vector2(16, 114), 14, Kit.TEXT)
	if d.weapons.is_empty():
		return
	var good := []
	if not d.weapons.is_empty():
		var v := d.weapons[0].versus
		for i in 3:
			if v[i] >= 1.0:
				good.append(["kleine", "mittlere", "große"][i])
	Kit.text(info, "Stark gegen: %s   Reichweite %d%s" % [", ".join(good) if good else "nichts", d.reach(), "   Limit %d" % d.supply if d.supply > 0 else ""], Vector2(16, 136), 14, Kit.DIM)


func _info_icon(on: Control) -> void:
	var skin: int = Kit.SKIN[info_unit.team] if info_unit != null else 0
	if info_ship.role == ShipDef.Role.TOWER or info_ship.duty == ShipDef.Duty.MINES:
		Portraits.draw(on, info_ship.sprite, Vector2(74, 62), 100, 96, Color.WHITE, skin)
	else:
		_ship_icon(on, info_ship, Vector2(74, 62), 130, 88, Color.WHITE, skin)
