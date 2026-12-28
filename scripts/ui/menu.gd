class_name Menu
extends CanvasLayer
## Startbild und Gefechtsauswahl. Dahinter läuft ein Gefecht KI gegen KI.

signal play(cfg: Dictionary)

const FOES := [["Zufall", "Du erfährst erst im Gefecht, wer dir gegenübersteht."],
	["Schwarm", "Greift früh und oft mit vielen kleinen Schiffen an."],
	["Linie", "Ausgewogen, setzt auf Fregatten, Kreuzer und Schlachtschiffe."],
	["Belagerer", "Baut lange aus und kommt dann mit Raketen und Großschiffen."]]
const FLEETS := [["Klein", [2, 1, 1, 0, 0, 0, 0, 0]], ["Normal", [1, 1, 2, 0, 0, 0, 0, 0]], ["Groß", [2, 2, 4, 1, 1, 0, 0, 0]]]
const ORES := [["Knapp", 500.0], ["Normal", 900.0], ["Reich", 2500.0]]
const LEVEL_TEXT := ["Der Gegner wirtschaftet langsam und nutzt keine Fähigkeiten.",
	"Etwa gleich starke Wirtschaft, der Gegner nutzt Fähigkeiten.",
	"Der Gegner bekommt 25 % mehr Erz und denkt schneller.",
	"Der Gegner bekommt 55 % mehr Erz und reagiert fast sofort."]
const POINT_ICONS := [Atlas.IC_ORE, Atlas.IC_ENERGY, Atlas.IC_ATTACK, Atlas.IC_SUPPLY]

var root := Control.new()
var page := "start"
var btns: Array[Control] = []
var labels: Array = []        ## [Text, Ort] über den Auswahlzeilen
var _field: BattleSim         ## nur für die Kartenvorschau
var _field_id := ""


func _ready() -> void:
	layer = 5
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.draw.connect(_paint)
	add_child(root)
	get_viewport().size_changed.connect(_build)
	Updater.changed.connect(_build)
	_build()


func _process(_dt: float) -> void:
	if Updater.state == Updater.State.LOADING:
		root.queue_redraw()


func _exit_tree() -> void:
	if _field != null:
		_field.dispose()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if page == "start":
			get_tree().quit()
		else:
			open("start")


func open(p: String) -> void:
	page = p
	_build()


## Gefecht nach der gespeicherten Auswahl.
static func make_config() -> Dictionary:
	var s := App.settings
	var f := PackedInt32Array(FLEETS[clampi(s.fleet, 0, 2)][1])
	var ore: float = ORES[clampi(s.ore, 0, 2)][1]
	return {"map": Catalog.map(s.map), "seed": randi() % 9999, "fleets": [f, f.duplicate()],
		"mods": [{"ore": ore}, {"ore": ore}], "level": clampi(s.level, 0, AiCommander.LEVELS.size() - 1),
		"profile": randi() % 3 if s.foe == 0 else s.foe - 1,
		"title": "%s, %s" % [Catalog.map(s.map).title, AiCommander.LEVELS[clampi(s.level, 0, 3)].title]}


func _btn(text: String, r: Rect2, f: Callable, col := Kit.CYAN, on := false, sub := "", big := false) -> void:
	var b := UiButton.new(text, -1, f)
	b.accent = col
	b.active = on
	b.sub = sub
	b.big = big
	b.position = r.position
	b.size = r.size
	btns.append(b)
	root.add_child(b)


## Eine Zeile mit gleich breiten Knöpfen, die eine Einstellung setzen.
func _choice(title: String, key: String, names: Array, x: float, y: float, w: float, cols: Array = []) -> void:
	labels.append([title, Vector2(x, y + 14)])
	var n := names.size()
	var bw := (w - (n - 1) * 8.0) / n
	for i in n:
		_btn(names[i], Rect2(x + i * (bw + 8), y + 22, bw, 50), func() -> void:
			App.settings[key] = i
			App.save_settings()
			_build(), cols[i] if not cols.is_empty() else Kit.CYAN, App.settings[key] == i)


## Karte links, Auswahl rechts. Breite und Höhe richten sich nach dem Handy.
func _frame() -> Rect2:
	var s := get_viewport().get_visible_rect().size
	var m := App.margins()
	var w := minf(s.x - m.x - m.z - 40, 1360)
	return Rect2(m.x + (s.x - m.x - m.z - w) * 0.5, (s.y - 700) * 0.5, w, 700)


func _map_rect() -> Rect2:
	var f := _frame()
	var w := f.size.x * 0.46
	return Rect2(f.position.x, f.position.y + 84, w, minf(w * 0.56, 360))


func _build() -> void:
	for b in btns:
		b.queue_free()
	btns.clear()
	labels.clear()
	var x := App.margins().x + 60
	var y := 262.0
	var w := 380.0
	match page:
		"start":
			_btn("Gefecht gegen KI", Rect2(x, y, w, 72), open.bind("setup"), Kit.GREEN, true, "", true)
			var c := make_config()
			_btn("Sofort starten", Rect2(x, y + 86, w, 72), func() -> void: play.emit(make_config()), Kit.CYAN, false, c.title, true)
			_btn("Einstellungen", Rect2(x, y + 172, w, 54), open.bind("set"), Kit.LINE)
			if Updater.state == Updater.State.READY:
				_btn("Update %s ist da" % Updater.new_version, Rect2(x, y + 300, w, 72), Updater.restart, Kit.GOLD, true, "Tippen zum Neustart", true)
			elif Updater.state == Updater.State.NEEDS_APK:
				_btn("Version %s laden" % Updater.new_version, Rect2(x, y + 300, w, 72), Updater.open_download_page, Kit.GOLD, true, "Dieses Update braucht eine neue APK", true)
		"setup":
			_build_setup()
		"set":
			var opts := [["sound", "Töne"], ["music", "Musik"], ["haptics", "Vibration"], ["effects", "Volle Effekte"], ["tips", "Tipps im Gefecht"]]
			for i in opts.size():
				var k: String = opts[i][0]
				_btn("%s: %s" % [opts[i][1], "an" if App.settings[k] else "aus"], Rect2(x, y + i * 60, w, 52), func() -> void:
					App.settings[k] = not App.settings[k]
					App.save_settings()
					Sfx.music()
					_build(), Kit.CYAN, App.settings[k])
			_btn("Zurück", Rect2(x, y + 312, 160, 50), open.bind("start"), Kit.LINE)
	root.queue_redraw()


func _build_setup() -> void:
	var f := _frame()
	var r := _map_rect()
	_btn("Zurück", Rect2(f.position.x, f.position.y + 10, 130, 50), open.bind("start"), Kit.LINE)
	# Kartenreihe unter der Vorschau
	var n := Catalog.MAPS.size()
	var bw := (r.size.x - 24) / 4.0
	for i in n:
		var m := Catalog.MAPS[i]
		_btn(m.title, Rect2(r.position.x + (i % 4) * (bw + 8), r.end.y + 82 + (i / 4) * 56, bw, 50), func() -> void:
			App.settings.map = m.id
			App.save_settings()
			_build(), Kit.CYAN, App.settings.map == m.id)
	var x := r.end.x + 36
	var w := f.end.x - x
	var y := f.position.y + 72
	_choice("Schwierigkeit", "level", AiCommander.LEVELS.map(func(l: Dictionary) -> String: return l.title), x, y, w, [Kit.GREEN, Kit.CYAN, Kit.GOLD, Kit.RED])
	_choice("Gegner", "foe", FOES.map(func(l: Array) -> String: return l[0]), x, y + 118, w)
	_choice("Startflotte", "fleet", FLEETS.map(func(l: Array) -> String: return l[0]), x, y + 236, w)
	_choice("Startkapital", "ore", ORES.map(func(l: Array) -> String: return l[0]), x, y + 326, w)
	_btn("Gefecht starten", Rect2(x, f.end.y - 100, w, 76), func() -> void: play.emit(make_config()), Kit.GREEN, true, "", true)
	if _field_id != App.settings.map:
		if _field != null:
			_field.dispose()
		_field = BattleSim.new()
		_field.setup({"map": Catalog.map(App.settings.map)})
		_field_id = App.settings.map


func _paint() -> void:
	var s := root.size
	if page == "setup":
		_paint_setup(s)
		return
	var x := App.margins().x + 60
	for i in 24:
		root.draw_rect(Rect2(i * 34, 0, 34, s.y), Color(0.0, 0.01, 0.03, 0.80 * (1.0 - i / 24.0)))
	Kit.text(root, "EISENORBIT", Vector2(x - 3, 150), 68, Kit.TEXT, 0, Kit.TITLE)
	root.draw_rect(Rect2(x, 170, 380, 4), Kit.CYAN)
	Kit.text(root, "Flotte gegen Flotte", Vector2(x, 206), 21, Kit.DIM)
	var wins := App.total("wins")
	var losses := App.total("losses")
	if page == "start" and wins + losses > 0:
		Kit.text(root, "Siege: %d     Niederlagen: %d" % [wins, losses], Vector2(x, 524), 18, Kit.DIM)
	if page == "start" and Updater.version != "":
		var t := "Version " + Updater.version
		if Updater.state == Updater.State.LOADING:
			t += "   Update wird geladen: %d %%" % int(Updater.progress() * 100.0)
		Kit.text(root, t, Vector2(x, s.y - 22), 15, Kit.DIM)


func _paint_setup(s: Vector2) -> void:
	root.draw_rect(Rect2(-20, -20, s.x + 40, s.y + 40), Color(0, 0.015, 0.035, 0.88))
	var f := _frame()
	var r := _map_rect()
	var m := Catalog.map(App.settings.map)
	Kit.text(root, "GEFECHT", Vector2(f.position.x + 152, f.position.y + 47), 32, Kit.TEXT, 0, Kit.TITLE)
	_paint_map(r)
	Kit.text(root, m.title, Vector2(r.position.x, r.end.y + 30), 22, Kit.TEXT, 0, Kit.BOLD)
	var rec := App.record(m.id, App.settings.level)
	var t := "Größe: " + m.size_name
	if rec.best > 0.0:
		t = "Bestzeit " + Kit.clock(rec.best)
	Kit.text(root, t, Vector2(r.end.x, r.end.y + 30), 17, Kit.GOLD if rec.best > 0.0 else Kit.DIM, 2)
	Kit.text(root, m.about, Vector2(r.position.x, r.end.y + 58), 16, Kit.DIM, 0, Kit.FONT, r.size.x)
	for l: Array in labels:
		Kit.text(root, l[0], l[1], 17, Kit.DIM)
	var x := r.end.x + 36
	Kit.text(root, LEVEL_TEXT[App.settings.level], Vector2(x, f.position.y + 166), 15, Kit.DIM, 0, Kit.FONT, f.end.x - x)
	Kit.text(root, FOES[App.settings.foe][1], Vector2(x, f.position.y + 284), 15, Kit.DIM, 0, Kit.FONT, f.end.x - x)
	Kit.text(root, "Startflotte und Kapital gelten für beide Seiten.", Vector2(x, f.position.y + 494), 15, Kit.DIM)


func _paint_map(r: Rect2) -> void:
	Kit.panel(root, r, Color(0.01, 0.035, 0.07, 0.95), Kit.LINE, 14, 2)
	var k := minf((r.size.x - 20) / _field.size.x, (r.size.y - 20) / _field.size.y)
	var o := r.get_center() - _field.size * k * 0.5
	for a in _field.rocks:
		root.draw_circle(o + a.pos * k, 5.0 * a.size + 1.0, Color(Kit.ORE, 0.75))
	for cp in _field.points:
		var p := o + cp.pos * k
		root.draw_circle(p, ControlPoint.RADIUS * k, Color(Kit.NEUTRAL, 0.10))
		root.draw_arc(p, ControlPoint.RADIUS * k, 0, TAU, 40, Color(Kit.NEUTRAL, 0.6), 1.5, true)
		Kit.icon(root, POINT_ICONS[cp.kind], p, 24)
	for t in 2:
		Kit.icon(root, [Atlas.B_STATION, Atlas.R_STATION][t], o + _field.teams[t].station.pos * k, 52, Color.WHITE)
