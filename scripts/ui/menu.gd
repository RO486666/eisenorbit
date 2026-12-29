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
	labels.append([title, Vector2(x, y + 14)])
	var n := names.size()
	var bw := (w - (n - 1) * 8.0) / n
	for i in n:
		_btn(names[i], Rect2(x + i * (bw + 8), y + 22, bw, 50), func() -> void:
			App.settings[key] = i
			App.save_settings()
			_build(), cols[i] if not cols.is_empty() else Kit.CYAN, App.settings[key] == i)
		if not icons.is_empty() and icons[i] >= 0:
			(btns[-1] as UiButton).icon_idx = icons[i]


## Karte links, Auswahl rechts. Breite und Höhe richten sich nach dem Handy.
func _frame() -> Rect2:
	var s := get_viewport().get_visible_rect().size
	var m := App.margins()
	var w := minf(s.x - m.x - m.z - 40, 1360)
	return Rect2(m.x + (s.x - m.x - m.z - w) * 0.5, (s.y - 700) * 0.5, w, 700)


func _map_rect() -> Rect2:
	var f := _frame()
	var w := f.size.x * 0.46
	return Rect2(f.position.x, f.position.y + 76, w, minf(w * 0.58, 380))


func _build() -> void:
	marks.queue_redraw()
	for b in btns:
		b.queue_free()
	btns.clear()
	labels.clear()
	for g in _globes:
		g.queue_free()
	_globes.clear()
	var x := App.margins().x + 60
	var y := 262.0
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
				_btn("Update %s ist da" % Updater.new_version, Rect2(x, y + 300, w, 72), Updater.restart, Kit.GOLD, true, "Tippen zum Neustart", true)
			elif Updater.state == Updater.State.NEEDS_APK:
				_btn("Version %s laden" % Updater.new_version, Rect2(x, y + 300, w, 72), Updater.open_download_page, Kit.GOLD, true, "Dieses Update braucht eine neue APK", true)
		"setup":
			_build_setup()
		"set":
			var opts := [["sound", "Töne"], ["music", "Musik"], ["haptics", "Vibration"], ["effects", "Volle Effekte"], ["slow", "Zeitlupe beim Zielen"], ["auto_jump", "Neue Schiffe springen von selbst ein"], ["tips", "Tipps im Gefecht"], ["fps", "Bildrate zeigen"], ["cheats", "Cheat-Menü zum Testen"]]
			for i in opts.size():
				var k: String = opts[i][0]
				_btn("%s: %s" % [opts[i][1], "an" if App.settings[k] else "aus"], Rect2(x, y + i * 44, w, 40), func() -> void:
					App.settings[k] = not App.settings[k]
					App.save_settings()
					Sfx.music()
					_build(), Kit.CYAN, App.settings[k])
			_btn("Zurück", Rect2(x, y + 400, 160, 48), open.bind("start"), Kit.LINE)
	root.queue_redraw()


func _build_setup() -> void:
	var f := _frame()
	var r := _map_rect()
	_btn("Zurück", Rect2(f.position.x, f.position.y + 10, 130, 50), open.bind("start"), Kit.LINE)
	# Kartenreihe unter der Vorschau
	var n := Catalog.MAPS.size()
	var bw := (r.size.x - 32) / 5.0
	for i in n:
		var m := Catalog.MAPS[i]
		_btn(m.title, Rect2(r.position.x + (i % 5) * (bw + 8), r.end.y + 82 + (i / 5) * 56, bw, 50), func() -> void:
			App.settings.map = m.id
			App.save_settings()
			_build(), Kit.CYAN, App.settings.map == m.id)
	_btn("Neu würfeln", Rect2(r.end.x - bw, r.end.y + 138, bw, 50), func() -> void:
		dice = randi() % 1000000
		_build(), Kit.GOLD)
	var x := r.end.x + 36
	var w := f.end.x - x
	var y := f.position.y + 72
	var emblems := Catalog.FACTIONS.map(func(d: FactionDef) -> int: return Atlas.NAMES[d.icon])
	var names := Catalog.FACTIONS.map(func(d: FactionDef) -> String: return d.title)
	_choice("Deine Fraktion", "faction", names, x, y - 22, w, [], emblems)
	_build_players(x, y + 126, w, names, emblems)
	_choice("Sieg durch", "mode", MODES, x, y + 362, w)
	var hw := (w - 20) * 0.56
	_choice("Startflotte", "fleet", FLEETS.map(func(l: Array) -> String: return l[0]), x, y + 442, hw)
	_choice("Startkapital", "ore", ORES.map(func(l: Array) -> String: return l[0]), x + hw + 20, y + 442, w - hw - 20)
	_btn("Gefecht starten", Rect2(x, f.end.y - 104, w, 72), func() -> void: play.emit(make_config()), Kit.GREEN, true, "", true)
	var id := "%s %d %s" % [App.settings.map, dice, sides()]
	if _field_id != id:
		if _field != null:
			_field.dispose()
		_field = BattleSim.new()
		_field.setup({"map": Catalog.map(App.settings.map), "layout": dice, "sides": sides(), "factions": _factions()})
		_field_id = id
	_raise_globes()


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
	var pw := 168.0
	labels.append(["Spieler", Vector2(x, y + 14)])
	for k in 3:
		_btn(str(k + 2), Rect2(x + k * (pw + 8) / 3.0, y + 22, (pw - 16) / 3.0, 50), func() -> void:
			if s.players == k + 2:
				return
			s.players = k + 2
			_line_up(SHAPES[s.players][0][1]), Kit.CYAN, n == k + 2)
	var shapes: Array = SHAPES[n]
	var x1 := x + pw + 20.0
	var sw := (w - pw - 20.0 - (shapes.size() - 1) * 8.0) / shapes.size()
	labels.append(["Aufstellung", Vector2(x1, y + 14)])
	for k in shapes.size():
		_btn(shapes[k][0], Rect2(x1 + k * (sw + 8), y + 22, sw, 50), _line_up.bind(shapes[k][1]), Kit.CYAN, sides() == shapes[k][1])
	var look := Kit.paints(sides())
	var cw := (w - 74.0 - 16.0) / 3.0
	for i in range(1, n):
		var ry := y + 80 + (i - 1) * 52
		var col: Color = Kit.PAINT[look[i]][0]
		labels.append(["KI %d" % i, Vector2(x + 14, ry + 30), col])
		var foe: int = s[_key("foe", i)]
		_btn("Zufall" if foe == 0 else names[foe - 1], Rect2(x + 74, ry, cw, 46), _next.bind(_key("foe", i), names.size() + 1), col)
		if foe > 0:
			(btns[-1] as UiButton).icon_idx = emblems[foe - 1]
		var lv: int = clampi(s[_key("level", i)], 0, AiCommander.LEVELS.size() - 1)
		_btn(AiCommander.LEVELS[lv].title, Rect2(x + 82 + cw, ry, cw, 46), _next.bind(_key("level", i), AiCommander.LEVELS.size()), [Kit.GREEN, Kit.CYAN, Kit.GOLD, Kit.RED][lv])
		if n > 2:
			var side: int = s["side%d" % i]
			_btn(SIDE_NAMES[side], Rect2(x + 90 + cw * 2, ry, cw, 46), _swap.bind(i, n), Kit.GREEN if side == 0 else Kit.LINE)
		else:
			_btn("Gegner", Rect2(x + 90 + cw * 2, ry, cw, 46), Callable(), Kit.LINE)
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
	for k in n:
		App.settings[key] = (int(App.settings[key]) + 1) % n
		if range(1, n).any(func(o: int) -> bool: return App.settings["side%d" % o] > 0):
			break
	App.save_settings()
	_build()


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
	var rec := App.record(record_key(m.id, sides().size()), App.settings.level)
	var t := "%d Welten" % _field.system.spots.size()
	if rec.best > 0.0:
		t = "Bestzeit " + Kit.clock(rec.best)
	Kit.text(root, t, Vector2(r.end.x, r.end.y + 30), 17, Kit.GOLD if rec.best > 0.0 else Kit.DIM, 2)
	Kit.text(root, m.about, Vector2(r.position.x, r.end.y + 58), 16, Kit.DIM, 0, Kit.FONT, r.size.x)
	for l: Array in labels:
		if l.size() > 2:   # Farbe des Mitspielers davor
			root.draw_rect(Rect2(l[1].x - 14, l[1].y - 21, 6, 30), l[2])
			Kit.text(root, l[0], l[1], 18, l[2].lightened(0.4), 0, Kit.BOLD)
		else:
			Kit.text(root, l[0], l[1], 17, Kit.DIM)
	var x := r.end.x + 36
	var y := f.position.y + 72
	var fd := Catalog.FACTIONS[clampi(App.settings.faction, 0, 2)]
	Kit.text(root, fd.about, Vector2(x, y + 71), 15, Kit.TEXT, 0, Kit.FONT, f.end.x - x)
	Kit.text(root, fd.traits, Vector2(x, y + 91), 15, Kit.GREEN, 0, Kit.FONT, f.end.x - x)
	Kit.text(root, "Eigenes Schiff: %s. %s" % [fd.special.title, fd.special.hint], Vector2(x, y + 111), 15, Kit.DIM, 0, Kit.FONT, f.end.x - x)
	var ally := sides()
	if ally.size() == 2:
		Kit.text(root, LEVEL_TEXT[App.settings.level], Vector2(x, y + 276), 15, Kit.DIM, 0, Kit.FONT, f.end.x - x)
	elif BattleSim.outnumbered(ally, 0) > 0.0 and ally.size() < 4:
		Kit.text(root, "Allein gegen mehrere: Du bekommst mehr Erz und eine größere Flotte.", Vector2(x, y + 328), 15, Kit.GREEN, 0, Kit.FONT, f.end.x - x)
	Kit.text(root, MODE_TEXT[App.settings.mode], Vector2(f.end.x, y + 376), 15, Kit.DIM, 2)


## Lage der Vorschau: [Ursprung, Maßstab]
func _map_fit(r: Rect2) -> Array:
	var k := minf((r.size.x - 20) / _field.size.x, (r.size.y - 20) / _field.size.y)
	return [r.get_center() - _field.size * k * 0.5, k]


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
	if page != "setup" or _field == null:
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
