class_name Menu
extends CanvasLayer
## Startbild und Gefechtsauswahl. Dahinter läuft ein Gefecht KI gegen KI.

signal play(cfg: Dictionary)
signal resume

const FLEETS := [["Klein", [2, 1, 1, 0, 0, 0, 0, 0, 0, 0]], ["Normal", [2, 3, 4, 1, 1, 0, 0, 0, 0, 0]],
	["Groß", [3, 4, 6, 2, 4, 2, 1, 1, 0, 0]], ["Riesig", [5, 5, 9, 3, 6, 5, 2, 2, 2, 1]]]
## Zusätzliches Flottenlimit, damit neben der Startflotte noch gebaut werden kann.
const ROOM := [0, 10, 44, 150]
const MODES := ["Zerstörung", "Vorherrschaft"]
const MODE_TEXT := ["Wer die feindliche Werft zerstört, gewinnt.",
	"Wer weniger Planeten hält, verliert Punkte. Bei null ist Schluss."]
const ORES := [["Knapp", 500.0], ["Normal", 900.0], ["Reich", 2500.0]]
const LEVEL_TEXT := ["Der Gegner wirtschaftet langsam und sperrt keine Routen.",
	"Etwa gleich starke Wirtschaft, der Gegner sperrt auch mal Routen.",
	"Der Gegner bekommt 25 % mehr Erz und denkt schneller.",
	"Der Gegner bekommt 55 % mehr Erz und reagiert fast sofort."]
## Aufstellungen je Spielerzahl: [Name, Seite jeder Mannschaft]
const SHAPES := {
	2: [["1 gegen 1", [0, 1]]],
	3: [["Alle gegen alle", [0, 1, 2]], ["2 gegen 1", [0, 0, 1]], ["Du gegen 2", [0, 1, 1]]],
	4: [["Alle gegen alle", [0, 1, 2, 3]], ["2 gegen 2", [0, 0, 1, 1]], ["Du gegen 3", [0, 1, 1, 1]]],
}
const SIDE_NAMES := ["Mit dir", "Gegner A", "Gegner B", "Gegner C"]
## So heißen die Admirale der KI, je Fraktion.
const CHIEFS := [["Brandt", "Harlan", "Reyes", "Novak", "Lindner"], ["Drakon", "Morvath", "Szar", "Vargo", "Kahn"], ["Ilyra", "Senna", "Aelis", "Nuvai", "Thalis"]]
const POINT_ICONS := [Atlas.IC_ORE, Atlas.IC_ENERGY, Atlas.IC_ATTACK, Atlas.IC_SUPPLY]

## Startwert für das Sonnensystem des nächsten Gefechts. Die Vorschau zeigt genau dieses.
static var dice := randi() % 1000000

var root := Control.new()
var page := "start"
var tab := 0                  ## Gefechtsauswahl: 0 Sonnensystem und Regeln, 1 Mannschaften
var k := 1.0                  ## Vergrößerung fürs Handy
var _m := Vector4.ZERO
var btns: Array[Control] = []
var labels: Array = []        ## [Text, Ort] über den Auswahlzeilen
var marks := Control.new()    ## Zeichen über den Planeten der Vorschau
var _field: BattleSim         ## nur für die Kartenvorschau
var _field_id := ""
var _clock := 0.0
var _sky := Control.new()     ## Sonne und Planeten der Vorschau
var _globes: Array[Globe] = []


func _ready() -> void:
	layer = 5
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.draw.connect(_paint)
	add_child(root)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sky)
	marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_paint_marks)
	add_child(marks)
	get_viewport().size_changed.connect(_build)
	Updater.changed.connect(_build)
	_build()


func _process(dt: float) -> void:
	_clock += dt
	for g in _globes:
		g.turn(_clock * (1.0 if g.star else 3.0))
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


## Seite jeder Mannschaft nach der Auswahl, ohne Lücken durchgezählt. Der Spieler ist auf Seite 0.
static func sides() -> Array:
	var s := App.settings
	var out := [0]
	var seen := [0]
	for i in range(1, clampi(s.players, 2, 4)):
		var w: int = s["side%d" % i] if s.players > 2 else 1
		if not seen.has(w):
			seen.append(w)
		out.append(seen.find(w))
	if out.max() == 0:   # Ganz ohne Gegner geht es nicht.
		out[-1] = 1
	return out


## Schlüssel einer Einstellung für Mitspieler i, der erste nutzt die alten Namen.
static func _key(what: String, i: int) -> String:
	return what if i == 1 else "%s%d" % [what, i]


## Gefecht nach der gespeicherten Auswahl.
static func make_config() -> Dictionary:
	var s := App.settings
	var size := clampi(s.fleet, 0, FLEETS.size() - 1)
	var f := PackedInt32Array(FLEETS[size][1])
	var ore: float = ORES[clampi(s.ore, 0, 2)][1]
	var ally := sides()
	var facs := [clampi(s.faction, 0, 2)]
	var levels := []
	var names := ["Du"]
	var fleets := []
	var mods := []
	for t in ally.size():
		if t > 0:
			var foe: int = s[_key("foe", t)]
			facs.append(randi() % 3 if foe == 0 else foe - 1)
			levels.append(clampi(s[_key("level", t)], 0, AiCommander.LEVELS.size() - 1))
			var crew: Array = CHIEFS[facs[t]]
			names.append(crew[(dice + t) % crew.size()])
		fleets.append(BattleSim.reinforced(ally, t, f))
		mods.append(BattleSim.helped(ally, t, {"ore": ore, "supply": ROOM[size]}))
	var what := AiCommander.LEVELS[levels[0]].title as String
	if ally.size() > 2:
		what = shape_name(ally)
	return {"map": Catalog.map(s.map), "layout": dice, "seed": randi() % 9999, "warp_in": true, "fleets": fleets,
		"mods": mods, "level": levels.min(), "levels": levels, "sides": ally, "names": names,
		"factions": facs, "domination": s.mode == 1, "profile": randi() % 3,
		"title": "%s, %s" % [Catalog.map(s.map).title, what]}


## Name der Aufstellung, etwa „2 gegen 2“.
static func shape_name(ally: Array) -> String:
	var n: int = ally.max() + 1
	if n == ally.size() and n > 2:
		return "Alle gegen alle"
	var counts := range(n).map(func(x: int) -> int: return ally.count(x))
	return " gegen ".join(counts)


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
func _choice(title: String, key: String, names: Array, x: float, y: float, w: float, cols: Array = [], icons: Array = []) -> void:
	labels.append([title, Vector2(x, y + 15)])
	var n := names.size()
	var bw := (w - (n - 1) * 8.0) / n
	for i in n:
		_btn(names[i], Rect2(x + i * (bw + 8), y + 21, bw, 46), func() -> void:
			App.settings[key] = i
			App.save_settings()
			_build(), cols[i] if not cols.is_empty() else Kit.CYAN, App.settings[key] == i)
		if not icons.is_empty() and icons[i] >= 0:
			(btns[-1] as UiButton).icon_idx = icons[i]


## Der Inhalt der Gefechtsauswahl unter der Kopfzeile.
func _frame() -> Rect2:
	var s := _room()
	var w := minf(s.x - _m.x - _m.z - 24, 1420)
	var h := minf(s.y - 84 - _m.w, 590)
	return Rect2(_m.x + (s.x - _m.x - _m.z - w) * 0.5, 78 + (s.y - 84 - _m.w - h) * 0.4, w, h)


func _map_rect() -> Rect2:
	var f := _frame()
	return Rect2(f.position.x, f.position.y, f.size.x * 0.52, f.size.y - 66)


func _room() -> Vector2:
	return get_viewport().get_visible_rect().size / k


func _build() -> void:
	k = App.hud_scale()
	scale = Vector2(k, k)
	_m = App.margins() / k
	marks.queue_redraw()
	for b in btns:
		b.queue_free()
	btns.clear()
	labels.clear()
	for g in _globes:
		g.queue_free()
	_globes.clear()
	var x := _m.x + 46
	var y := 186.0
	var w := 380.0
	match page:
		"start":
			var ice := Snapshot.peek()
			_btn("Gefecht gegen KI", Rect2(x, y, w, 72), open.bind("setup"), Kit.GREEN, true, "", true)
			var c := make_config()
			if ice.is_empty():
				_btn("Sofort starten", Rect2(x, y + 86, w, 72), func() -> void: play.emit(make_config()), Kit.CYAN, false, c.title, true)
			else:
				_btn("Gefecht fortsetzen", Rect2(x, y + 86, w, 72), func() -> void: resume.emit(), Kit.CYAN, true, "%s, %s" % [ice.title, Kit.clock(ice.time)], true)
			_btn("Einstellungen", Rect2(x, y + 172, w, 54), open.bind("set"), Kit.LINE)
			if Updater.state == Updater.State.READY:
				_btn("Update %s ist da" % Updater.new_version, Rect2(x, y + 240, w, 72), Updater.restart, Kit.GOLD, true, "Tippen zum Neustart", true)
			elif Updater.state == Updater.State.NEEDS_APK:
				_btn("Version %s laden" % Updater.new_version, Rect2(x, y + 240, w, 72), Updater.open_download_page, Kit.GOLD, true, "Dieses Update braucht eine neue APK", true)
		"setup":
			_build_setup()
		"set":
			var room := _room()
			var opts := [["big", "Große Anzeige", "Knöpfe und Schrift fürs Handy"], ["sound", "Töne", ""], ["music", "Musik", ""], ["haptics", "Vibration", ""],
				["effects", "Volle Effekte", "Aus spart Akku"], ["slow", "Zeitlupe beim Zielen", "Solange dein Finger zielt"],
				["auto_jump", "Auto-Sprung", "Neue Schiffe springen von selbst ein"], ["tips", "Tipps im Gefecht", ""], ["fps", "Bildrate zeigen", ""], ["cheats", "Cheat-Menü", "Zum Testen"]]
			var ow := minf((room.x - _m.x - _m.z - 92 - 12) * 0.5, 470)
			for i in opts.size():
				var o: Array = opts[i]
				_btn(o[1], Rect2(x + (i % 2) * (ow + 12), 88 + (i / 2) * 74, ow, 66), func() -> void:
					App.settings[o[0]] = not App.settings[o[0]]
					App.save_settings()
					Sfx.music()
					_build(), Kit.CYAN, App.settings[o[0]], o[2])
				(btns[-1] as UiButton).painter = _paint_switch
			_btn("Zurück", Rect2(x, 88 + 5 * 74 + 8, 180, 56), open.bind("start"), Kit.LINE)
	root.queue_redraw()


## Schalter in den Einstellungen: Name, Erklärung, rechts ein Schieber.
func _paint_switch(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.panel(b, r, Color(Kit.CYAN, 0.24) if b.active or down else Color(Kit.DEEP, 0.92), Color(Kit.CYAN, 0.9 if b.active else 0.4), 10, 1.6)
	var y := r.size.y * 0.5 + (7.0 if b.sub == "" else -3.0)
	Kit.text(b, b.caption, Vector2(18, y), 20, Kit.TEXT, 0, Kit.BOLD)
	if b.sub != "":
		Kit.text(b, b.sub, Vector2(18, y + 22), 15, Kit.DIM)
	var c := Vector2(r.size.x - 42, r.size.y * 0.5)
	var col := Kit.GREEN if b.active else Kit.DIM
	b.draw_circle(c + Vector2(-13, 0), 14, col.darkened(0.45))
	b.draw_circle(c + Vector2(13, 0), 14, col.darkened(0.45))
	b.draw_rect(Rect2(c.x - 13, c.y - 14, 26, 28), col.darkened(0.45))
	b.draw_circle(c + Vector2(13 if b.active else -13, 0), 11, Color.WHITE if b.active else Color(0.72, 0.78, 0.84))


func _build_setup() -> void:
	var f := _frame()
	var top := f.position.y - 68
	_btn("Zurück", Rect2(f.position.x, top, 122, 56), open.bind("start"), Kit.LINE)
	_btn("Gefecht starten", Rect2(f.end.x - 270, top, 270, 56), func() -> void: play.emit(make_config()), Kit.GREEN, true, "", true)
	var tw := minf((f.size.x - 122 - 270 - 48) * 0.5, 270)
	var ally := sides()
	for i in 2:
		_btn(["Sonnensystem", "Mannschaften"][i], Rect2(f.position.x + 138 + i * (tw + 8), top, tw, 56), func() -> void:
			tab = i
			_build(), Kit.CYAN, tab == i, [Catalog.map(App.settings.map).title, shape_name(ally) if ally.size() > 2 else "1 gegen 1"][i])
	var emblems := Catalog.FACTIONS.map(func(d: FactionDef) -> int: return Atlas.NAMES[d.icon])
	var names := Catalog.FACTIONS.map(func(d: FactionDef) -> String: return d.title)
	if tab == 0:
		_build_system(f)
	else:
		_build_faction(Rect2(f.position, Vector2(f.size.x * 0.40, f.size.y)), names, emblems)
		var x := f.position.x + f.size.x * 0.40 + 28
		_build_players(x, f.position.y, f.end.x - x, names, emblems)
	var id := "%s %d %s" % [App.settings.map, dice, ally]
	if _field_id != id:
		if _field != null:
			_field.dispose()
		_field = BattleSim.new()
		_field.setup({"map": Catalog.map(App.settings.map), "layout": dice, "sides": ally, "factions": _factions()})
		_field_id = id
	if tab == 0:
		_raise_globes()


## Rechts neben der Karte: neun Systeme, Siegart, Startflotte und Startkapital.
func _build_system(f: Rect2) -> void:
	var x := _map_rect().end.x + 24
	var w := f.end.x - x
	var y := f.position.y
	var low := 3 * 74.0
	var bh := clampf((f.size.y - low - 4 * 7.0 - 8.0) / 5.0, 42.0, 62.0)
	var bw := (w - 7) * 0.5
	for i in Catalog.MAPS.size() + 1:
		var r := Rect2(x + (i % 2) * (bw + 7), y + (i / 2) * (bh + 7), bw, bh)
		if i == Catalog.MAPS.size():
			_btn("Neu würfeln", r, func() -> void:
				dice = randi() % 1000000
				_build(), Kit.GOLD)
			break
		var m := Catalog.MAPS[i]
		_btn(m.title, r, func() -> void:
			App.settings.map = m.id
			App.save_settings()
			_build(), Kit.CYAN, App.settings.map == m.id)
	y = f.end.y - low + 4
	_choice("Sieg durch", "mode", MODES, x, y, w)
	_choice("Startflotte", "fleet", FLEETS.map(func(l: Array) -> String: return l[0]), x, y + 74, w)
	_choice("Startkapital", "ore", ORES.map(func(l: Array) -> String: return l[0]), x, y + 148, w)


## Eigene Fraktion: drei große Knöpfe, darunter steht, was sie kann.
func _build_faction(r: Rect2, names: Array, emblems: Array) -> void:
	labels.append(["Deine Fraktion", r.position + Vector2(0, 16)])
	for i in names.size():
		_btn(names[i], Rect2(r.position.x, r.position.y + 26 + i * 68, r.size.x, 60), func() -> void:
			App.settings.faction = i
			App.save_settings()
			_build(), Kit.CYAN, App.settings.faction == i, "", true)
		(btns[-1] as UiButton).icon_idx = emblems[i]


## Fraktionen für die Vorschau, der Zufall steht noch nicht fest.
func _factions() -> Array:
	var out := [clampi(App.settings.faction, 0, 2)]
	for i in range(1, sides().size()):
		out.append(clampi(App.settings[_key("foe", i)] - 1, 0, 2))
	return out


## Spielerzahl, Aufstellung und je KI eine Zeile: Fraktion, Stufe und mit wem sie kämpft.
## Ein Tipp schaltet weiter.
func _build_players(x: float, y: float, w: float, names: Array, emblems: Array) -> void:
	var s := App.settings
	var n := clampi(s.players, 2, 4)
	var pw := 192.0
	labels.append(["Spieler", Vector2(x, y + 16)])
	for c in 3:
		_btn(str(c + 2), Rect2(x + c * (pw + 8) / 3.0, y + 26, (pw - 16) / 3.0, 60), func() -> void:
			if s.players == c + 2:
				return
			s.players = c + 2
			_line_up(SHAPES[s.players][0][1]), Kit.CYAN, n == c + 2, "", true)
	var shapes: Array = SHAPES[n]
	var x1 := x + pw + 20.0
	var sw := (w - pw - 20.0 - (shapes.size() - 1) * 8.0) / shapes.size()
	labels.append(["Aufstellung", Vector2(x1, y + 16)])
	for c in shapes.size():
		_btn(shapes[c][0], Rect2(x1 + c * (sw + 8), y + 26, sw, 60), _line_up.bind(shapes[c][1]), Kit.CYAN, sides() == shapes[c][1])
	var look := Kit.paints(sides())
	var cw := (w - 74.0 - 16.0) / 3.0
	for i in range(1, n):
		var ry := y + 104 + (i - 1) * 66
		var col: Color = Kit.PAINT[look[i]][0]
		labels.append(["KI %d" % i, Vector2(x + 14, ry + 36), col])
		var foe: int = s[_key("foe", i)]
		_btn("Zufall" if foe == 0 else names[foe - 1], Rect2(x + 74, ry, cw, 58), _next.bind(_key("foe", i), names.size() + 1), col)
		if foe > 0:
			(btns[-1] as UiButton).icon_idx = emblems[foe - 1]
		var lv: int = clampi(s[_key("level", i)], 0, AiCommander.LEVELS.size() - 1)
		_btn(AiCommander.LEVELS[lv].title, Rect2(x + 82 + cw, ry, cw, 58), _next.bind(_key("level", i), AiCommander.LEVELS.size()), [Kit.GREEN, Kit.CYAN, Kit.GOLD, Kit.RED][lv])
		if n > 2:
			var side: int = s["side%d" % i]
			_btn(SIDE_NAMES[side], Rect2(x + 90 + cw * 2, ry, cw, 58), _swap.bind(i, n), Kit.GREEN if side == 0 else Kit.LINE)
		else:
			_btn("Gegner", Rect2(x + 90 + cw * 2, ry, cw, 58), Callable(), Kit.LINE)
			(btns[-1] as UiButton).disabled = true


func _next(key: String, count: int) -> void:
	App.settings[key] = (int(App.settings[key]) + 1) % count
	App.save_settings()
	_build()


func _line_up(ally: Array) -> void:
	for i in range(1, ally.size()):
		App.settings["side%d" % i] = ally[i]
	App.save_settings()
	_build()


## Nächste Seite für KI i. Mindestens einer muss Gegner bleiben.
func _swap(i: int, n: int) -> void:
	var key := "side%d" % i
	for c in n:
		App.settings[key] = (int(App.settings[key]) + 1) % n
		if range(1, n).any(func(o: int) -> bool: return App.settings["side%d" % o] > 0):
			break
	App.save_settings()
	_build()


func _paint() -> void:
	var s := _room()
	if page == "setup":
		_paint_setup(s)
		return
	var x := _m.x + 46
	if page == "set":
		root.draw_rect(Rect2(-20, -20, s.x + 40, s.y + 40), Color(0, 0.015, 0.035, 0.80))
		Kit.text(root, "EINSTELLUNGEN", Vector2(x, 60), 34, Kit.TEXT, 0, Kit.TITLE)
		return
	for i in 24:
		root.draw_rect(Rect2(i * 34, 0, 34, s.y), Color(0.0, 0.01, 0.03, 0.80 * (1.0 - i / 24.0)))
	Kit.text(root, "EISENORBIT", Vector2(x - 3, 96), 62, Kit.TEXT, 0, Kit.TITLE)
	root.draw_rect(Rect2(x, 114, 380, 4), Kit.CYAN)
	Kit.text(root, "Flotte gegen Flotte", Vector2(x, 148), 21, Kit.DIM)
	var wins := App.total("wins")
	var losses := App.total("losses")
	if wins + losses > 0:
		Kit.text(root, "Siege: %d     Niederlagen: %d" % [wins, losses], Vector2(x, s.y - 48), 18, Kit.DIM)
	if Updater.version != "":
		var t := "Version " + Updater.version
		if Updater.state == Updater.State.LOADING:
			t += "   Update wird geladen: %d %%" % int(Updater.progress() * 100.0)
		Kit.text(root, t, Vector2(x, s.y - 20), 16, Kit.DIM)


func _paint_setup(s: Vector2) -> void:
	root.draw_rect(Rect2(-20, -20, s.x + 40, s.y + 40), Color(0, 0.015, 0.035, 0.88))
	var f := _frame()
	for l: Array in labels:
		if l.size() > 2:   # Farbe des Mitspielers davor
			root.draw_rect(Rect2(l[1].x - 14, l[1].y - 25, 6, 38), l[2])
			Kit.text(root, l[0], l[1], 19, l[2].lightened(0.4), 0, Kit.BOLD)
		else:
			Kit.text(root, l[0], l[1], 17, Kit.DIM)
	if tab == 0:
		var r := _map_rect()
		var m := Catalog.map(App.settings.map)
		_paint_map(r)
		Kit.text(root, m.title, Vector2(r.position.x, r.end.y + 28), 23, Kit.TEXT, 0, Kit.BOLD)
		var rec := App.record(record_key(m.id, sides().size()), App.settings.level)
		var t := "%d Welten" % _field.system.spots.size()
		if rec.best > 0.0:
			t += ", Bestzeit " + Kit.clock(rec.best)
		Kit.text(root, t, Vector2(r.end.x, r.end.y + 28), 18, Kit.GOLD if rec.best > 0.0 else Kit.DIM, 2)
		Kit.text(root, m.about, Vector2(r.position.x, r.end.y + 55), 17, Kit.DIM, 0, Kit.FONT, r.size.x)
		Kit.text(root, MODE_TEXT[App.settings.mode], Vector2(f.end.x, f.end.y - 3 * 74.0 + 19), 15, Kit.DIM, 2)
		return
	var fd := Catalog.FACTIONS[clampi(App.settings.faction, 0, 2)]
	var y := f.position.y + 26 + 3 * 68 + 20
	var w := f.size.x * 0.40
	for l: Array in [[fd.about, Kit.TEXT], [fd.traits, Kit.GREEN], ["Eigenes Schiff: %s. %s" % [fd.special.title, fd.special.hint], Kit.DIM]]:
		Kit.paragraph(root, l[0], Rect2(f.position.x, y, w, 60), 18, l[1])
		y += Kit.FONT.get_multiline_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, w, 18).y + 8
	var ally := sides()
	var x := f.position.x + f.size.x * 0.40 + 28
	y = f.position.y + 104 + (ally.size() - 1) * 66 + 8
	var hint: String = "Tippe auf Fraktion, Stufe oder Team, um sie zu ändern."
	if ally.size() == 2:
		hint = LEVEL_TEXT[App.settings.level]
	elif BattleSim.outnumbered(ally, 0) > 0.0:
		hint = "Allein gegen mehrere: Du bekommst mehr Erz und eine größere Flotte."
	elif ally.count(0) > 1:
		hint = "Verbündete sehen für dich mit, helfen dir und leiten deinen Nachschub weiter."
	Kit.paragraph(root, hint, Rect2(x, y, f.end.x - x, 60), 17, Kit.DIM)
	# Die Schiffe der Fraktion als Reihe am unteren Rand.
	var ships := Catalog.fleet(App.settings.faction).ships
	var cell := f.size.x / ships.size()
	for i in ships.size():
		var at := Vector2(f.position.x + (i + 0.5) * cell, f.end.y - 58)
		Portraits.draw(root, ships[i].sprite, at, cell * (0.55 + 0.045 * i), 82)
		Kit.text(root, ships[i].title, Vector2(at.x, f.end.y - 2), 14, Kit.DIM, 1, Kit.FONT, cell - 4)


## Lage der Vorschau: [Ursprung, Maßstab]
func _map_fit(r: Rect2) -> Array:
	var z := minf((r.size.x - 20) / _field.size.x, (r.size.y - 20) / _field.size.y)
	return [r.get_center() - _field.size * z * 0.5, z]


func _paint_map(r: Rect2) -> void:
	Kit.panel(root, r, Color(0.005, 0.02, 0.045, 0.96), Kit.LINE, 14, 2)
	var fit := _map_fit(r)
	var o: Vector2 = fit[0]
	var k: float = fit[1]
	for z in _field.zones:
		root.draw_circle(o + z.pos * k, z.r * k, Color(0.5, 0.36, 0.85, 0.24) if z.kind == Zone.Kind.NEBULA else Color(0.6, 0.6, 0.65, 0.13))
	var cols: Array[Color] = []
	for i in Kit.paints(sides()):
		cols.append(Kit.PAINT[i][0])
	SectorLayer.paint(root, _field, k, o, false, cols)
	for a in _field.rocks:
		root.draw_circle(o + a.pos * k, 1.6 * a.size + 0.8, Color(Kit.ORE, 0.75))


## Kleine drehende Himmelskörper in der Vorschau, etwas größer als maßstäblich.
func _raise_globes() -> void:
	var fit := _map_fit(_map_rect())
	var o: Vector2 = fit[0]
	var k: float = fit[1]
	var kind := _field.map.sun
	for s: Array in _field.system.suns:
		_globes.append(Globe.sun(kind, s[1] * k, o + s[0] * k))
	for c in _field.cells.size():
		var cp: ControlPoint = _field.cells[c]
		var at := o + _field.center_of(c) * k
		var look := ""
		var r := 0.0
		if cp != null:
			look = cp.look
			r = cp.r * k * 1.35
		else:
			look = _field.teams[_field.cell_owner(c)].fleet.faction.home_look
			r = 430.0 * k
		_globes.append(Globe.planet(look, r, at, o + _field.system.center * k, kind, c * 7 + _field.layout))
	for g in _globes:
		_sky.add_child(g)


func _paint_marks() -> void:
	if page != "setup" or _field == null or tab != 0:
		return
	var fit := _map_fit(_map_rect())
	for cp in _field.points:
		var p: Vector2 = fit[0] + cp.pos * float(fit[1]) + Vector2(0, cp.r * float(fit[1]) * 1.35 + 9.0)
		marks.draw_circle(p, 9.5, Color(0.01, 0.05, 0.09, 0.85))
		Kit.icon(marks, POINT_ICONS[cp.kind], p, 14)
	var look := Kit.paints(sides())
	var w := clampf(560.0 * float(fit[1]), 28, 62)
	for t in _field.teams.size():
		var st := _field.teams[t].station
		Portraits.draw(marks, st.def.sprite, fit[0] + st.pos * float(fit[1]), w, w, Color.WHITE, look[t] * SpriteBatch.SKIN)


## Bestzeiten gelten je Karte und Spielerzahl.
static func record_key(map: String, players: int) -> String:
	return map if players == 2 else "%s*%d" % [map, players]
