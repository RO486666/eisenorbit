class_name Menu
extends CanvasLayer
## Startbild, Einstellungen und Gefechtsauswahl. Dahinter fliegt die eigene Flotte, siehe Stage.

signal play(cfg: Dictionary)
signal resume
signal drop(order: Dictionary)   ## nur Bodenkampf, ohne Raumschlacht
signal travel(fresh: Galaxy)   ## zur Sternkarte, null heißt: zur gespeicherten

const FLEETS := [["Klein", [2, 1, 1, 0, 0, 0, 0, 0, 0, 0]], ["Normal", [2, 3, 4, 1, 1, 0, 0, 0, 0, 0]],
	["Groß", [3, 4, 6, 2, 4, 2, 1, 1, 0, 0]], ["Riesig", [5, 5, 9, 3, 6, 5, 2, 2, 2, 1]]]
## Zusätzliches Flottenlimit, damit neben der Startflotte noch gebaut werden kann.
const ROOM := [0, 10, 44, 150]
const MODES_SOLO := [["Gefecht", "Flotte gegen Flotte, bis zu vier Spieler, frei eingestellt."],
	["Verteidigung", "Eine Heimatwelt, eine Festung, und von draußen kommt der Schwarm."],
	["Bodenkampf", "Direkt auf den Planeten: Soldaten und Panzer, ohne Raumschlacht."],
	["Galaxis", "50 Systeme ausbauen, Handel treiben und Krieg führen."]]
const ROLES := ["Ich greife an", "Ich verteidige"]
const ROLE_TEXT := ["Du kommst mit Mutterschiff und Flotte an, ohne Planeten. Bau zuerst eine Werft.",
	"Du hältst die meisten Planeten, der Feind kommt mit großer Flotte."]
## Anteil der Planeten am Anfang, du und der Gegner, je Lage
const HELD := [[0.0, 0.5], [0.6, 0.25]]
## Ausgleich für die Seite mit weniger Planeten, je Lage: Startflotte, Startkapital, Einkommen,
## dazu die Startflotte der anderen Seite. Wer ankommt, hat schon das Mutterschiff. Gemessen mit test/boden_balance.gd.
const BOOST := [[0.65, 1.0, 1.0, 2.0], [1.15, 1.1, 1.1, 1.0]]
const DROP_LOOKS := ["terra", "jungle", "ocean", "city", "rust", "ash", "lava", "ice", "moon"]
## „Halten“ gibt es am Boden auch schon (auftrag=halten), es kommt erst mit der Verteidigung ins Menü.
const DROP_JOBS := [["Angriff", "angriff", "Nimm drei Flaggen, dann fällt der Schild. Danach stürm die Fabrik."],
	["Sabotage", "sabotage", "Spreng drei Orbitalgeschütze. Vorsicht, sie feuern auch auf dich."], ["Rettung", "rettung", "Befrei die Gefangenen und bring sie heil zurück."],
	["Bergung", "bergung", "Hol die Fracht aus dem Wrack und bring sie zum Schiff."],
	["Konvoi", "konvoi", "Lauer den Lastern an der Straße auf. Vier von sechs müssen brennen."],
	["Kopfgeld", "kopfgeld", "Jag den Kommandanten, bevor ihn sein Schiff abholt."]]
const HIVE_JOB := ["Ausrotten", "angriff", "Vernichte die Brutmutter. Sie legt Eier, und jede lebende Spore heilt sie."]
const DROP_SIDES := ["union", "dominat", "vael", "schwarm"]
const SIZES := [["Klein", "8 Welten"], ["Mittel", "12 Welten"], ["Groß", "18 Welten"], ["Riesig", "24 Welten"]]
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
## Startwert für das Sonnensystem des nächsten Gefechts. Die Vorschau zeigt genau dieses.
static var dice := randi() % 1000000

var root := Control.new()
var page := "start"
var tab := 0                  ## Gefechtsauswahl: 0 Sonnensystem und Regeln, 1 Mannschaften
var k := 1.0                  ## Vergrößerung fürs Handy
var _m := Vector4.ZERO
var btns: Array[Control] = []
static var set_tab := 0       ## Seite der Einstellungen: Grafik, Ton, Spiel
var sliders: Array[UiSlider] = []
var labels: Array = []        ## [Text, Ort, Farbe des Mitspielers] vor den Auswahlzeilen
var plates: Array[Rect2] = [] ## Glasplatten hinter Gruppen
var tracks: Array[Rect2] = [] ## Rillen, in denen Auswahlzeilen liegen
var stage := Stage.new()
var marks := Control.new()    ## Zeichen über den Planeten der Vorschau
var _field: BattleSim         ## nur für die Kartenvorschau
var _field_id := ""
var _clock := 0.0
var _sky := Control.new()     ## Sonne und Planeten der Vorschau
var _globes: Array[Globe] = []
var _card := PlanetCard.new() ## Steckbrief eines Planeten aus der Vorschau
var _lands: Array[WorldInfo] = []
var _left := Callable()       ## nur die Einstellungen, über einem Gefecht oder der Sternkarte: läuft beim Verlassen


## Die Einstellungen als Fenster über dem laufenden Spiel. f läuft beim Zurückgehen.
static func options(f: Callable) -> Menu:
	var m := Menu.new()
	m._left = f
	m.page = "set"
	return m



func _ready() -> void:
	layer = 5
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	if _left.is_valid():
		layer = 9
		stage.free()
		root.mouse_filter = Control.MOUSE_FILTER_STOP
		root.draw.connect(_paint)
		add_child(root)
		get_viewport().size_changed.connect(_build)
		_build()
		return
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.draw.connect(_paint)
	add_child(stage)
	add_child(root)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sky)
	marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_paint_marks)
	add_child(marks)
	add_child(_card)
	get_viewport().size_changed.connect(_build)
	Updater.changed.connect(_build)
	Lan.me.changed.connect(_net_news)
	Lan.me.lost.connect(_net_lost)
	_build()


func _process(dt: float) -> void:
	_clock += dt
	for g in _globes:
		g.turn(_clock * (1.0 if g.star else 3.0))
	if page == "defense":
		marks.queue_redraw()
	if Updater.state == Updater.State.LOADING:
		root.queue_redraw()


func _exit_tree() -> void:
	if _field != null:
		_field.dispose()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not _left.is_valid():   # sonst entscheidet das Spiel darunter
		if page == "start":
			get_tree().quit()
		else:
			open(_above())


## Eine Seite zurück: Die Gefechtsauswahl gehört zum Singleplayer.
func _above() -> String:
	if page == "lobby" or page == "setup" and hosting():
		return "multi"
	return "single" if page in ["setup", "defense", "purge", "ground", "galaxy"] else "start"


func open(p: String) -> void:
	if _left.is_valid():
		_left.call()
		return
	page = p
	var net := Lan.me.role
	if p == "multi":
		if net != Lan.Role.SEEK:
			Lan.me.seek()
	elif not (p == "setup" and net == Lan.Role.HOST) and not (p == "lobby" and net == Lan.Role.GUEST):
		Lan.me.close()
	_build()


# ------------------------------------------------------------------ Multiplayer

static func hosting() -> bool:
	return Lan.me != null and Lan.me.role == Lan.Role.HOST


## Die Mitspieler, wenn dieses Gerät gerade ein Spiel eröffnet hat.
static func _crew() -> Array:
	return Lan.me.guests() if hosting() else []


func _net_news() -> void:
	if page == "lobby" and Lan.me.role != Lan.Role.GUEST:
		return
	if hosting():   # Für jeden, der dazukommt, muss ein Platz da sein.
		var n := Lan.me.guests().size() + 1
		if App.settings.players < n:
			App.settings.players = n
			_line_up(SHAPES[n][0][1])
			return
	if page in ["multi", "lobby", "setup"]:
		_build()


func _net_lost(why: String) -> void:
	if page != "lobby":
		return
	open("multi")
	Lan.me.trouble = why
	_build()


## Suchen und eröffnen: links die eigene Taste, rechts die Spiele im WLAN.
func _build_multi() -> void:
	var f := _frame()
	_back_btn(Vector2(f.position.x, f.position.y - 66))
	var w := f.size.x * 0.36
	_btn("Spiel eröffnen", Rect2(f.position.x, f.position.y, w, 110), func() -> void:
		if Lan.me.open():
			tab = 0
			open("setup")
		else:
			Lan.me.seek()
			_build(), Kit.AMBER, false, "Du stellst alles ein, andere treten bei", true).lamp = true
	var x := f.position.x + w + 18
	var box := Rect2(x, f.position.y, f.end.x - x, f.size.y)
	plates.append(box)
	labels.append(["Spiele in deinem WLAN", Vector2(x + 20, box.position.y + 36), 24])
	var y := box.position.y + 56
	for ip: String in Lan.me.games.keys().slice(0, 6):
		var g: Dictionary = Lan.me.games[ip]
		var old: bool = g.version != Updater.version
		var say: String = "Andere Version: %s. Bitte beide aktualisieren" % g.version if old else "%s%s, %d %s" % ["Läuft schon. " if g.running else "", g.title, g.players, "Spieler" if g.players > 1 else "Spieler wartet"]
		var b := _btn(g.name, Rect2(x + 14, y, box.size.x - 28, 66), func() -> void:
			Lan.me.trouble = ""
			Lan.me.join(ip)
			page = "lobby"
			_build(), Kit.ICE, false, say)
		b.disabled = old
		y += 74
	if Lan.me.games.is_empty():
		labels.append(["Suche läuft …", Vector2(x + 20, y + 24)])


## Mitspieler: verbunden, der Gastgeber stellt ein. Die eigene Fraktion wählt man selbst.
func _build_lobby() -> void:
	var f := _frame()
	_back_btn(Vector2(f.position.x, f.position.y - 66))
	var info := Lan.me.lobby
	if info.is_empty():
		return
	var pw := (f.size.x - 24.0) / 3.0
	for i in 3:
		var b := _btn(Catalog.FACTIONS[i].title, Rect2(f.position.x + i * (pw + 12), f.position.y, pw, _poster_h()), func() -> void:
			App.settings.faction = i
			App.save_settings()
			Lan.me.choose(i)
			_build(), Kit.ICE, App.settings.faction == i)
		b.icon_idx = Atlas.NAMES[Catalog.FACTIONS[i].icon]
		b.painter = _paint_poster.bind(i)
	var r := Rect2(f.position.x, f.position.y + _poster_h() + 14, f.size.x, 0)
	var rows: Array = info.rows
	r.size.y = 50 + rows.size() * 40 + 10
	plates.append(r)
	labels.append([info.title, Vector2(r.position.x + 18, r.position.y + 34), 22])
	var look := Kit.paints(rows.map(func(e: Array) -> int: return e[1]), clampi(info.you, 0, rows.size() - 1))
	for i in rows.size():
		var y := r.position.y + 50 + i * 40 + 26
		var mate: bool = rows[i][1] == rows[mini(info.you, rows.size() - 1)][1]
		labels.append(["%s%s" % [rows[i][0], " (du)" if i == info.you else ""], Vector2(r.position.x + 32, y), Kit.PAINT[look[i]][0]])
		labels.append([Catalog.FACTIONS[App.settings.faction].title if i == info.you else rows[i][2], Vector2(r.position.x + f.size.x * 0.42, y)])
		if i != info.you:
			labels.append(["Verbündet" if mate else "Gegner", Vector2(r.position.x + f.size.x * 0.72, y)])


## Gastgeber: was die Mitspieler in ihrer Lobby sehen.
func _tell_lobby() -> void:
	var ally := sides()
	var facs := _factions()
	var rows := []
	var guests := Lan.me.guests()
	for t in ally.size():
		var who: String = Lan.my_name() if t == 0 else guests[t - 1].name if t <= guests.size() else "KI %s" % AiCommander.LEVELS[clampi(App.settings[_key("level", t)], 0, AiCommander.LEVELS.size() - 1)].title
		rows.append([who, ally[t], "Zufall" if t > guests.size() and App.settings[_key("foe", t)] == 0 else Catalog.FACTIONS[facs[t]].title])
	Lan.me.show({"title": "%s, %s" % [Catalog.map(App.settings.map).title, shape_name(ally) if ally.size() > 2 else "1 gegen 1"], "rows": rows})


## Gefecht mit Landungen: eigene Systeme, immer eins gegen eins. Im Mehrspieler und am Handy gibt es das noch nicht.
static func with_ground() -> bool:
	return App.settings.ground and WorldInfo.can_land() and not hosting()


## Das gewählte System, mit Boden sind es andere als ohne.
static func field() -> MapDef:
	if not with_ground():
		return Catalog.map(App.settings.map)
	var m := Catalog.map(App.settings.field)
	return m if Catalog.GROUND.has(m) else Catalog.GROUND[0]


static func role() -> int:
	return 0   # „Ich verteidige“ kommt erst mit der Verteidigung am Boden, bis dahin ist die Taste grau.


## Seite jeder Mannschaft nach der Auswahl, ohne Lücken durchgezählt. Der Spieler ist auf Seite 0.
static func sides() -> Array:
	if with_ground():
		return [0, 1]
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


## Mit Boden zeigt die Vorschau schon die Garnisonen, darum steht auch ein zufälliger Gegner vorher fest.
static func _hidden(i: int) -> int:
	return (dice / 7 + i) % 3


## Gefecht nach der gespeicherten Auswahl.
static func make_config() -> Dictionary:
	var s := App.settings
	var size := clampi(s.fleet, 0, FLEETS.size() - 1)
	var f := PackedInt32Array(FLEETS[size][1])
	var ore: float = ORES[clampi(s.ore, 0, 2)][1]
	var ally := sides()
	var facs := [clampi(s.faction, 0, 2)]
	var levels := []
	var guests := _crew()
	var names := [Lan.my_name() if hosting() else "Du"]
	var fleets := []
	var mods := []
	for t in ally.size():
		if t > 0 and t <= guests.size():
			facs.append(guests[t - 1].faction)
			levels.append(1)
			names.append(guests[t - 1].name)
		elif t > 0:
			var foe: int = s[_key("foe", t)]
			facs.append(foe - 1 if foe > 0 else _hidden(t) if with_ground() else randi() % 3)
			levels.append(clampi(s[_key("level", t)], 0, AiCommander.LEVELS.size() - 1))
			var crew: Array = Catalog.CHIEFS[facs[t]]
			names.append(crew[(dice + t) % crew.size()])
		fleets.append(BattleSim.reinforced(ally, t, f))
		mods.append(BattleSim.helped(ally, t, {"ore": ore, "supply": ROOM[size]}))
	var what := AiCommander.LEVELS[levels[0]].title as String
	if ally.size() > 2:
		what = shape_name(ally)
	var out := {"map": field(), "layout": dice, "seed": randi() % 9999, "warp_in": true, "fleets": fleets,
		"mods": mods, "level": levels.min(), "levels": levels, "sides": ally, "names": names,
		"factions": facs, "domination": s.mode == 1, "profile": randi() % 3,
		"title": "%s, %s" % [field().title, what]}
	if with_ground():
		out.merge({"ground": true, "held": HELD[role()], "domination": false}, true)
		# Wer weniger Planeten hat, bekommt dafür die größere Flotte und mehr Erz.
		var weak := role()
		var boost: Array = BOOST[weak]
		for t in 2:
			var more := PackedInt32Array()
			for n in f:
				more.append(roundi(n * boost[0 if t == weak else 3]))
			out.fleets[t] = more
		if role() == 0:   # Wer ankommt, hat noch keine Werft und braucht erst einmal Vorräte.
			out.arrive = 0
		out.mods[weak] = {"ore": ore * boost[1], "supply": ROOM[size] + [12, 24, 50, 110][size], "income": boost[2]}
	if hosting():   # Auf allen Geräten gelten die Grenzen vom Handy, damit keins davon überfordert ist.
		out.merge({"humans": guests.size() + 1, "wide": false, "title": "Multiplayer, %s" % Catalog.map(s.map).title}, true)
	return out


## Name der Aufstellung, etwa „2 gegen 2“.
static func shape_name(ally: Array) -> String:
	var n: int = ally.max() + 1
	if n == ally.size() and n > 2:
		return "Alle gegen alle"
	var counts := range(n).map(func(x: int) -> int: return ally.count(x))
	return " gegen ".join(counts)


func _btn(text: String, r: Rect2, f: Callable, col := Kit.ICE, on := false, sub := "", big := false) -> UiButton:
	var b := UiButton.new(text, -1, f)
	b.accent = col
	b.active = on
	b.sub = sub
	b.big = big
	b.position = r.position
	b.size = r.size
	btns.append(b)
	root.add_child(b)
	return b


## Auswahl aus mehreren Möglichkeiten: Felder in einer Rille, das gewählte ist eine Taste.
## each: wird mit der Nummer des Feldes aufgerufen.
func _pick(names: Array, now: int, r: Rect2, each: Callable, subs: Array = []) -> void:
	tracks.append(r)
	var w := r.size.x / names.size()
	for i in names.size():
		_btn(names[i], Rect2(r.position.x + i * w, r.position.y, w, r.size.y), each.bind(i), Kit.ICE, now == i, subs[i] if not subs.is_empty() else "").painter = _paint_field


func _paint_field(b: UiButton, r: Rect2, down: bool) -> void:
	if b.active or down:
		Kit.key(b, r.grow(-3), down, b.active)
	var y := r.size.y * 0.5 + 6.0 - (9.0 if b.sub != "" else 0.0)
	Kit.text(b, b.caption, Vector2(r.size.x * 0.5, y), 18, Kit.TEXT if b.active else Color(Kit.DIM, 0.45 if b.disabled else 1.0), 1, Kit.BOLD)
	if b.sub != "":
		Kit.text(b, b.sub, Vector2(r.size.x * 0.5, y + 18), 15, Kit.ICE if b.active else Color(Kit.DIM, 0.45 if b.disabled else 0.8), 1)


## Zeile mit Beschriftung links, die eine Einstellung setzt.
func _choice(title: String, key: String, names: Array, r: Rect2) -> void:
	labels.append([title, Vector2(r.position.x + 4, r.position.y + r.size.y * 0.5 + 6)])
	_pick(names, App.settings[key], Rect2(r.position.x + 116, r.position.y, r.size.x - 116, r.size.y), func(i: int) -> void:
		App.settings[key] = i
		App.save_settings()
		_build())


## Der Inhalt der Gefechtsauswahl unter der Kopfzeile.
func _frame() -> Rect2:
	var s := _room()
	var w := minf(s.x - _m.x - _m.z - 24, 1420)
	var h := minf(s.y - _m.y - 80 - _m.w, 600)
	return Rect2(_m.x + (s.x - _m.x - _m.z - w) * 0.5, _m.y + 74 + (s.y - _m.y - 80 - _m.w - h) * 0.4, w, h)


func _map_rect() -> Rect2:
	var f := _frame()
	return Rect2(f.position.x, f.position.y, f.size.x * 0.5, f.size.y)


func _room() -> Vector2:
	return get_viewport().get_visible_rect().size / k


func _build() -> void:
	k = App.hud_scale()
	scale = Vector2(k, k)
	_m = App.margins() / k
	marks.queue_redraw()
	_card.visible = false
	for b in btns:
		b.queue_free()
	btns.clear()
	for b in sliders:
		b.queue_free()
	sliders.clear()
	labels.clear()
	plates.clear()
	tracks.clear()
	for g in _globes:
		g.queue_free()
	_globes.clear()
	var s := _room()
	if not _left.is_valid():
		stage.show_fleet(clampi(App.settings.faction, 0, 2), s)
	match page:
		"start":
			_build_start(s)
		"single":
			_build_single()
		"setup":
			_build_setup()
		"defense":
			_build_defense()
		"purge":
			_build_purge()
		"ground":
			_build_drop()
		"galaxy":
			_build_galaxy()
		"multi":
			_build_multi()
		"lobby":
			_build_lobby()
		"set":
			_build_settings(s)
	root.queue_redraw()


func _build_start(s: Vector2) -> void:
	var x := _m.x + 44
	var w := 372.0
	var y := _start_y(s)
	var ice := Snapshot.peek()
	if not ice.is_empty():
		_btn("Gefecht fortsetzen", Rect2(x, y, w, 66), func() -> void: resume.emit(), Kit.AMBER, false, "%s, %s" % [ice.title, Kit.clock(ice.time)], true).lamp = true
		y += 74
	_btn("Singleplayer", Rect2(x, y, w, 66), open.bind("single"), Kit.AMBER if ice.is_empty() else Kit.ICE, false, "", true).lamp = ice.is_empty()
	_btn("Multiplayer", Rect2(x, y + 74, w, 66), open.bind("multi"), Kit.ICE, false, "Gegeneinander oder zusammen im WLAN", true)
	_btn("Einstellungen", Rect2(x, y + 148, w, 54), open.bind("set"), Kit.LINE)
	if Desk.on:
		_btn("Beenden", Rect2(x, s.y - _m.w - 90, 150, 46), get_tree().quit, Kit.LINE)
	if Updater.state == Updater.State.READY:
		_btn("Update %s ist da" % Updater.new_version if Updater.new_version != Updater.version else "Schnelle Engine ist da", Rect2(x, y + 210, w, 62), Updater.restart, Kit.GREEN, false, "Tippen zum Neustart").lamp = true
	elif Updater.state == Updater.State.NEEDS_APK:
		_btn("Version %s laden" % Updater.new_version, Rect2(x, y + 210, w, 62), Updater.open_download_page, Kit.GREEN, false, "Lädt die neue Datei von der Downloadseite" if OS.has_feature("windows") else "Dieses Update braucht eine neue APK").lamp = true
	var shop := _btn("Shop", Rect2(s.x - _m.z - 24 - 176, (s.y - 372) * 0.5, 176, 372), Callable(), Kit.GOLD)
	shop.disabled = true
	shop.painter = _paint_shop


## Oberkante der ersten Taste. Mit eingefrorenem Gefecht steht eine mehr da.
func _start_y(s: Vector2) -> float:
	return s.y * 0.5 - (70.0 if Snapshot.peek().is_empty() else 96.0)


## Platzhalter: Regal mit drei leeren Fächern, bis es den Shop gibt.
func _paint_shop(b: UiButton, r: Rect2, _down: bool) -> void:
	Kit.glass(b, r, Kit.GOLD)
	Kit.icon(b, Atlas.IC_COIN, Vector2(32, 34), 30, Kit.GOLD)
	Kit.text(b, "SHOP", Vector2(56, 45), 32, Kit.TEXT, 0, Kit.TITLE)
	for i in 3:
		var slot := Rect2(14, 64 + i * 88, r.size.x - 28, 80)
		Kit.plate(b, slot, Kit.WELL)
		Kit.icon(b, Atlas.IC_LOCK, slot.get_center(), 30, Color(Kit.DIM, 0.45))
	Kit.text(b, "Kommt später", Vector2(r.size.x * 0.5, r.size.y - 18), 18, Kit.GOLD, 1, Kit.BOLD)


## Womit man allein spielt: Gefecht, Verteidigung, Bodenkampf und Galaxis.
func _build_single() -> void:
	var f := _frame()
	_back_btn(Vector2(f.position.x, f.position.y - 66))
	var c := make_config()
	_btn("Sofort starten", Rect2(f.end.x - 330, f.position.y - 66, 330, 54), func() -> void: play.emit(make_config()), Kit.ICE, false, c.title)
	var n := MODES_SOLO.size()
	var w := (f.size.x - 12.0 * (n - 1)) / n
	for i in MODES_SOLO.size():
		var m: Array = MODES_SOLO[i]
		var b := _btn(m[0], Rect2(f.position.x + i * (w + 12), f.position.y, w, f.size.y), open.bind(["setup", "defense", "ground", "galaxy"][i]), Kit.AMBER, false, m[1])
		b.disabled = i == 2 and not WorldInfo.can_land()
		b.painter = _paint_solo.bind(i)


## Verteidigung: links das bedrohte System mit dem Schwarm davor, rechts Fraktion und Schwierigkeit.
func _build_defense() -> void:
	var f := _frame()
	var top := f.position.y - 66
	_back_btn(Vector2(f.position.x, top))
	_btn("Verteidigung starten", Rect2(f.end.x - 300, top, 300, 54), func() -> void: play.emit(defense_config()), Kit.AMBER, false, "", true).lamp = true
	var w := f.size.x * 0.52
	var show := _btn("", Rect2(f.position, Vector2(w, f.size.y)), Callable(), Kit.LINE)
	show.disabled = true
	show.painter = _paint_swarm
	var at := f.position + Vector2(w * 0.20, f.size.y * 0.44)
	_globes.append(Globe.planet("terra", f.size.y * 0.20, at, at + Vector2(-300, -260), "gelb", 3))
	_globes[-1].gnaw(0.42, 0.0)
	_sky.add_child(_globes[-1])
	var x := f.position.x + w + 18
	var rw := f.end.x - x
	var row := 78.0 if f.size.y > 520.0 else 72.0   # drei Zeilen zur Auswahl, der Rest gehört der Fraktion
	var h := f.size.y - 3.0 * row - 34.0
	_flags(Rect2(x, f.position.y, rw, h))
	var lines := [["Schwierigkeit", "siege", Swarm.LEVELS.map(func(l: Swarm.Level) -> String: return l.title)],
		["Wellen", "siege_waves", Swarm.WAVES.map(func(n: int) -> String: return str(n) if n > 0 else "Unendlich")]]
	_lines(lines, Rect2(x, f.position.y + h, rw, row))
	var half := (rw - 14.0) * 0.5   # die letzte Zeile teilen sich zwei
	_lines([["Angriff", "siege_side", ["Eine Seite", "Alle Seiten"]]], Rect2(x, f.position.y + h + 2.0 * row, half, row))
	_lines([["Zeit zum Aufrüsten", "siege_prep", Swarm.PREP.map(func(t: float) -> String: return "%d Min." % (t / 60.0))]], Rect2(x + half + 14.0, f.position.y + h + 2.0 * row, half, row))
	var lv := clampi(App.settings.siege, 0, 3)
	var side := clampi(App.settings.siege_side, 0, 1)
	var top_n := int(App.settings.home_top[lv + 4 * side])
	var many: int = Swarm.WAVES[clampi(App.settings.siege_waves, 0, 3)]
	var say := "Noch nicht gehalten"
	if many == 0:
		say = "Rekord: Welle %d" % top_n if top_n > 0 else "Noch kein Rekord"
	else:
		var rec := App.record(siege_key(many, side), lv)
		if rec.get("wins", 0) > 0:
			say = "Schon %d Mal gehalten, am schnellsten in %s" % [rec.wins, Kit.clock(rec.best)]
	labels.append([say, Vector2(x + 4, f.end.y + 2)])


## Drei Fraktionen nebeneinander zur Wahl.
func _flags(r: Rect2) -> void:
	for i in 3:
		var c := (r.size.x - 16.0) / 3.0
		_btn(Catalog.FACTIONS[i].title, Rect2(r.position.x + i * (c + 8), r.position.y + 26, c, r.size.y - 34), func() -> void:
			App.settings.faction = i
			App.save_settings()
			_build(), Kit.ICE, App.settings.faction == i).painter = _paint_side.bind(i)
	labels.append(["Deine Fraktion", Vector2(r.position.x + 4, r.position.y + 16)])


## Auswahlzeilen mit Überschrift: [Titel, Einstellung, Namen, kleine Zeilen]. r ist die erste, die anderen folgen darunter.
func _lines(list: Array, r: Rect2) -> void:
	for i in list.size():
		var y := r.position.y + i * r.size.y
		var key: String = list[i][1]
		labels.append([list[i][0], Vector2(r.position.x + 4, y + 14)])
		_pick(list[i][2], clampi(App.settings[key], 0, list[i][2].size() - 1), Rect2(r.position.x, y + 22, r.size.x, r.size.y - 30), func(k: int) -> void:
			App.settings[key] = k
			App.save_settings()
			_build(), list[i][3] if list[i].size() > 3 else [])


## Säuberung: links das Mutterschiff vor dem Unbekannten, rechts Fraktion, Größe und Schwierigkeit.
func _build_purge() -> void:
	var f := _frame()
	var top := f.position.y - 66
	_back_btn(Vector2(f.position.x, top))
	_btn("Einsatz starten", Rect2(f.end.x - 300, top, 300, 54), func() -> void: play.emit(purge_config()), Kit.AMBER, false, "", true).lamp = true
	var w := f.size.x * 0.52
	var show := _btn("", Rect2(f.position, Vector2(w, f.size.y)), Callable(), Kit.LINE)
	show.disabled = true
	show.painter = _paint_unknown
	var x := f.position.x + w + 18
	var rw := f.end.x - x
	var row := 84.0 if f.size.y > 520.0 else 78.0
	var h := f.size.y - 2.0 * row - 34.0
	_flags(Rect2(x, f.position.y, rw, h))
	_lines([["Größe des Systems", "purge_size", SIZES.map(func(z: Array) -> String: return z[0]), SIZES.map(func(z: Array) -> String: return z[1])],
		["Schwierigkeit", "purge", Swarm.LEVELS.map(func(l: Swarm.Level) -> String: return l.title)]], Rect2(x, f.position.y + h, rw, row))
	var rec := App.record(purge_key(clampi(App.settings.purge_size, 0, 3)), clampi(App.settings.purge, 0, 3))
	labels.append(["Schon %d Mal gesäubert, am schnellsten in %s" % [rec.wins, Kit.clock(rec.best)] if rec.get("wins", 0) > 0 else "Noch nicht gesäubert", Vector2(x + 4, f.end.y + 2)])


## Galaxis: links die Spirale mit dem gespeicherten Stand, rechts Fraktion und Schwierigkeit für eine neue.
func _build_galaxy() -> void:
	var f := _frame()
	var top := f.position.y - 66
	_back_btn(Vector2(f.position.x, top))
	var old := Galaxy.load_saved()
	if old != null and old.won < 0:
		old = null
	var fresh := func() -> void: travel.emit(Galaxy.make(clampi(App.settings.faction, 0, 2), clampi(App.settings.galaxy, 0, 3)))
	if old != null:
		_btn("Fortsetzen", Rect2(f.end.x - 280, top, 280, 54), func() -> void: travel.emit(null), Kit.AMBER, false, "Tag %d, %d Systeme" % [old.day, old.number(0)]).lamp = true
		_btn("Neue Galaxis", Rect2(f.end.x - 480, top, 190, 54), func() -> void:
			var box := Dialog.make("Neu anfangen?", "Deine jetzige Galaxis an Tag %d mit %d Systemen geht dabei verloren." % [old.day, old.number(0)], [["Doch nicht", Kit.LINE, _build], ["Neu anfangen", Kit.RED, fresh]], [], Kit.RED)
			btns.append(box)
			root.add_child(box), Kit.LINE)
	else:
		_btn("Galaxis starten", Rect2(f.end.x - 300, top, 300, 54), fresh, Kit.AMBER, false, "", true).lamp = true
	var w := f.size.x * 0.52
	var show := _btn("", Rect2(f.position, Vector2(w, f.size.y)), Callable(), Kit.LINE)
	show.disabled = true
	show.painter = _paint_spiral
	var x := f.position.x + w + 18
	var rw := f.end.x - x
	var row := 84.0 if f.size.y > 520.0 else 78.0
	var h := f.size.y - row - 34.0
	_flags(Rect2(x, f.position.y, rw, h))
	_lines([["Schwierigkeit", "galaxy", Galaxy.LEVELS.map(func(l: Dictionary) -> String: return l.title)]], Rect2(x, f.position.y + h, rw, row))
	labels.append(["Fraktion und Schwierigkeit gelten für eine neue Galaxis" if old != null else "Ziel: 30 Systeme oder eine Galaxis ohne Schwarm und ohne Feinde", Vector2(x + 4, f.end.y + 2)])


func _paint_spiral(b: UiButton, r: Rect2, _down: bool) -> void:
	Kit.plate(b, r, Kit.WELL)
	var inner := r.grow(-3)
	var tex := preload("res://assets/galaxy.webp")
	var part := inner.size.x / inner.size.y
	var h := minf(904.0, 1536.0 / part)
	b.draw_texture_rect_region(tex, inner, Rect2(768.0 - h * part * 0.5, 452.0 - h * 0.5, h * part, h))
	b.draw_rect(Rect2(inner.position.x, inner.end.y - 74, inner.size.x, 74), Color(0, 0.01, 0.02, 0.66))
	b.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 60)), Color(0, 0.01, 0.02, 0.45))
	Kit.text(b, "DIE GALAXIS", Vector2(22, 46), 38, Kit.TEXT, 0, Kit.TITLE)
	Kit.paragraph(b, "Bau deine Systeme aus, schick Flotten auf die Reise und schlag ihre Schlachten selbst. Mit den Fraktionen kannst du handeln oder Krieg führen, der Schwarm breitet sich aus.", Rect2(20, r.size.y - 68, r.size.x - 40, 60), 17, Kit.TEXT)


static func purge_config() -> Dictionary:
	return Purge.setting(clampi(App.settings.faction, 0, 2), clampi(App.settings.purge, 0, 3), clampi(App.settings.purge_size, 0, 3))


## Bestzeiten der Säuberung gelten je Größe.
static func purge_key(size: int) -> String:
	return Catalog.FRONTIER[size].id


## Dieselbe Art Gefecht noch einmal, mit der Auswahl von jetzt.
static func again(cfg: Dictionary) -> Dictionary:
	return purge_config() if cfg.has("purge") else defense_config() if cfg.has("swarm") else make_config()


static func defense_config() -> Dictionary:
	return Siege.setting(clampi(App.settings.faction, 0, 2), clampi(App.settings.siege, 0, 3), Swarm.WAVES[clampi(App.settings.siege_waves, 0, 3)], Swarm.PREP[clampi(App.settings.siege_prep, 0, 2)], App.settings.siege_side == 1)


## Bestzeiten der Verteidigung gelten je Zahl der Wellen und Richtung.
static func siege_key(waves: int, side: int) -> String:
	return "%s~%d" % [Catalog.HOMELAND[side].id, waves]


## Kachel einer Fraktion: ihre Flotte, darunter der Name.
func _paint_side(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	Kit.plate(b, r, Kit.WELL)
	var inner := r.grow(-3)
	var part := inner.size.x / inner.size.y
	var tex := Stage.FLEETS[i]
	var cut := minf(760.0, 760.0 * part)
	b.draw_texture_rect_region(tex, inner, Rect2(720 - cut * 0.5, 405 - cut / part * 0.5, cut, cut / part), Color.WHITE if b.active else Color(0.5, 0.55, 0.62))
	b.draw_rect(Rect2(inner.position.x, r.size.y - 36, inner.size.x, 33), Color(0, 0.01, 0.02, 0.72))
	Kit.text(b, b.caption, Vector2(r.size.x * 0.5, r.size.y - 13), 19, Kit.TEXT if b.active else Kit.DIM, 1, Kit.BOLD)
	if b.active or down:
		Kit.plate(b, r, Kit.RIM, Kit.ICE)


## Der Schwarm fällt über eine Welt her.
func _paint_swarm(b: UiButton, r: Rect2, _down: bool) -> void:
	Kit.plate(b, r, Kit.WELL)
	var inner := r.grow(-3)
	b.draw_polygon(_cut(inner), PackedColorArray([Color(0.03, 0.06, 0.10), Color(0.16, 0.20, 0.03), Color(0.02, 0.03, 0.01), Color(0.02, 0.03, 0.01), Color(0.01, 0.015, 0.03)]))
	Kit.icon(b, Atlas.GLOW, Vector2(r.size.x * 0.72, r.size.y * 0.30), r.size.y * 1.1, Color(0.45, 0.75, 0.05, 0.22))
	Kit.text(b, "DEINE HEIMATWELT", Vector2(22, 46), 38, Kit.TEXT, 0, Kit.TITLE)
	Kit.paragraph(b, "Bau überall, zieh Ionenwälle und leg eine Dyson-Sphäre um die Sonne. Der Schwarm kommt aus der Tiefe des Alls und will deine Welt leer fressen.", Rect2(20, r.size.y - 66, r.size.x - 40, 52), 17, Kit.TEXT)


## Das Mutterschiff auf Erkundung: ein heller Kreis, ringsum Dunkelheit mit ungewissen Zeichen.
func _paint_unknown(b: UiButton, r: Rect2, _down: bool) -> void:
	Kit.plate(b, r, Kit.WELL)
	var inner := r.grow(-3)
	_paint_scout(b, inner, true)
	Kit.text(b, "UNBEKANNTES SYSTEM", Vector2(22, 46), 38, Kit.TEXT, 0, Kit.TITLE)
	Kit.paragraph(b, "Du kommst mit dem Mutterschiff und zwei Bauschiffen. Finde eine alte Station, bau sie zur Werft aus und säubere Planet für Planet, zuletzt den Brutplaneten.", Rect2(20, r.size.y - 66, r.size.x - 40, 52), 17, Kit.TEXT)


func _paint_scout(b: UiButton, inner: Rect2, wide: bool) -> void:
	b.draw_polygon(_cut(inner), PackedColorArray([Color(0.008, 0.014, 0.025), Color(0.02, 0.05, 0.09), Color(0.008, 0.014, 0.025), Color(0.008, 0.014, 0.025), Color(0.008, 0.012, 0.022)]))
	var mid := inner.position + inner.size * Vector2(0.40 if wide else 0.5, 0.52 if wide else 0.36)
	var big := minf(inner.size.x, inner.size.y) * (0.30 if wide else 0.40)
	Kit.icon(b, Atlas.GLOW, mid, big * 4.2, Color(0.20, 0.45, 0.75, 0.42))
	for i in 3:
		b.draw_arc(mid, big * (0.62 + i * 0.28), 0, TAU, 72, Color(Kit.ICE, 0.34 - i * 0.09), 1.5, true)
	var ship := "%s_titan" % "udv"[clampi(App.settings.faction, 0, 2)]
	if b.get_child_count() == 0:
		var own := HullBatch.new(1)
		b.add_child(own)
		own.shine([[Vector2(-900, -700)]], Color(1.0, 0.95, 0.85))
	var hull := b.get_child(0) as HullBatch
	hull.begin()
	hull.sprite(HullBatch.model(ship), mid, -0.5, big * 1.05)
	hull.end()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 7 if wide else 5:   # was da draußen wartet
		var a := i * TAU / (7.0 if wide else 5.0) + 0.5
		var p := mid + Vector2.from_angle(a) * big * rng.randf_range(1.3, 1.6) * (Vector2(1.25, 0.85) if wide else Vector2(0.85, 1.0))
		if not inner.grow(-26).has_point(p) or p.y > inner.end.y - (80.0 if wide else 120.0) or (wide and p.y < inner.position.y + 60.0):
			continue
		var col: Color = [Kit.GOLD, Color(0.62, 0.90, 0.16), Kit.ICE][i % 3]
		Kit.icon(b, Atlas.GLOW, p, 70, Color(col, 0.30))
		b.draw_arc(p, 13, 0, TAU, 28, Color(col, 0.8), 2.0, true)
		Kit.text(b, "?", p + Vector2(0, 7), 20, col, 1, Kit.BOLD)


func _paint_solo(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	Kit.plate(b, r, Kit.WELL)
	var on := not b.disabled
	var inner := r.grow(-3)
	var tone: Color = [Color("2c5f96"), Color("4d6a12"), Color("16456e"), Color("4a4a9a")][i]
	b.draw_polygon(_cut(inner), PackedColorArray([Color(0.01, 0.02, 0.035), Color(tone, 0.95 if on else 0.55), Color(0.01, 0.02, 0.035), Color(0.01, 0.02, 0.035), Color(0.01, 0.015, 0.03)]))
	var mid := Vector2(r.size.x * 0.5, r.size.y * 0.40)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + i
	match i:
		0:
			var tex := Stage.FLEETS[clampi(App.settings.faction, 0, 2)]
			var h := minf(inner.size.y * 0.78, inner.size.x * 0.95)
			var part := h * 1.0 / inner.size.x
			b.draw_texture_rect_region(tex, Rect2(inner.position + Vector2(0, (inner.size.y - 110 - h) * 0.5), Vector2(inner.size.x, h)), Rect2(1440 - 810 / part, 0, 810 / part, 810), Color(1.15, 1.15, 1.15) if down else Color.WHITE)
		1:   # die Brutmutter kommt
			var h := minf(inner.size.y * 0.78, inner.size.x * 0.85)
			var wide := 810.0 * inner.size.x / h
			b.draw_texture_rect_region(Stage.FLEETS[Catalog.SWARM], Rect2(inner.position + Vector2(0, (inner.size.y - 110 - h) * 0.5), Vector2(inner.size.x, h)), Rect2(710 - wide * 0.5, 0, wide, 810), Color(1.15, 1.15, 1.15) if down else Color.WHITE)
		2:   # ein Bild aus dem Bodenkampf
			var tex: Texture2D = preload("res://assets/bodenkampf.webp")
			var h := inner.size.y - 108.0
			var wide := minf(tex.get_width(), tex.get_height() * inner.size.x / h)
			b.draw_texture_rect_region(tex, Rect2(inner.position, Vector2(inner.size.x, h)), Rect2((tex.get_width() - wide) * 0.5, 0, wide, tex.get_height()), Color(0.45, 0.45, 0.45) if not on else Color(1.2, 1.2, 1.2) if down else Color.WHITE)
		3:
			var h := inner.size.y - 108.0
			var wide := minf(1536.0, 904.0 * inner.size.x / h)
			b.draw_texture_rect_region(preload("res://assets/galaxy.webp"), Rect2(inner.position, Vector2(inner.size.x, h)), Rect2(768.0 - wide * 0.5, 0, wide, 904), Color(1.25, 1.25, 1.25) if down else Color.WHITE)
	Kit.icon(b, [Atlas.IC_SWORDS, Atlas.IC_SHIELD, Atlas.IC_FLAG, Atlas.IC_PLANET][i], Vector2(36, r.size.y - 92), 36, Kit.ICE if on else Kit.DIM)
	Kit.text(b, b.caption, Vector2(62, r.size.y - 80), 34, Kit.TEXT if on else Color(Kit.TEXT, 0.7), 0, Kit.TITLE, r.size.x - 70)
	Kit.paragraph(b, b.sub, Rect2(18, r.size.y - 66, r.size.x - 34, 44), 17, Kit.DIM)
	if on:
		Kit.plate(b, r, Kit.RIM, Kit.ICE)
	else:
		var tag := Kit.text_w("Nur am PC", 16, Kit.BOLD) + 22
		b.draw_rect(Rect2(r.size.x - tag - 14, 14, tag, 28), Color(0, 0.01, 0.02, 0.75))
		Kit.text(b, "Nur am PC", Vector2(r.size.x - tag * 0.5 - 14, 34), 16, Kit.AMBER, 1, Kit.BOLD)


## Umriss mit der abgeschnittenen Ecke unten rechts.
static func _cut(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end - Vector2(0, 11), r.end - Vector2(11, 0), Vector2(r.position.x, r.end.y)])


func _build_settings(s: Vector2) -> void:
	# Schalter: Schlüssel, Name, Erklärung. Auswahl: dazu die Möglichkeiten. Regler: dazu der größte Wert.
	var opts: Array
	match set_tab:
		0:
			opts = [["quality", "Grafik", ["Auto", "Niedrig", "Mittel", "Hoch"]], ["sparks", "Funken und Trümmer", ["Wenig", "Normal", "Viel"]],
				["rate", "Bilder pro Sekunde", ["60", "144", "Frei"] if Desk.on else ["30", "60"]], ["shake", "Wackeln bei Explosionen", 1.0],
				["glare", "Leuchten und Druckwellen", "Kinobild im Gefecht" if Desk.on else "Nur bei Grafik Hoch"], ["bars", "Lebensbalken", "Über den Schiffen"], ["big", "Große Anzeige", "Knöpfe und Schrift fürs Handy"], ["fps", "Bildrate zeigen", ""]]
			if Desk.on:
				opts.insert(3, ["full", "Vollbild", "Auch mit F11"])
		1:
			opts = [["vol_music", "Musik", 1.0], ["vol_battle", "Gefecht", 1.0], ["vol_ui", "Knöpfe und Meldungen", 1.0]]
			if not Desk.on:
				opts.append(["haptics", "Vibration", ""])
		2:
			opts = [["auto_jump", "Auto-Sprung", "Neue Schiffe springen von selbst ein"], ["tips", "Tipps im Gefecht", ""], ["cheats", "Cheat-Menü", "Zum Testen"]]
			if Desk.on:
				opts.append_array([["edge", "Karte am Bildrand schieben", "Sonst mit W, A, S, D oder der mittleren Maustaste"], ["pan", "Tempo beim Schieben", 2.0], ["wheel", "Tempo beim Zoomen", 2.0]])
			else:
				opts.insert(0, ["slow", "Zeitlupe beim Zielen", "Solange dein Finger zielt"])
				opts.insert(1, ["series", "Mehrfach bauen", "Nach einer Anlage gleich die nächste, Ziehen setzt eine Reihe"])
	var w := minf(s.x - _m.x - _m.z - 24, 1120)
	var x := _m.x + (s.x - _m.x - _m.z - w) * 0.5
	var y := _m.y + 74.0
	_pick(["Grafik", "Ton", "Spiel"], set_tab, Rect2(x, y, w, 50), func(i: int) -> void:
		set_tab = i
		_build())
	y += 62.0
	var cw := (w - 16.0) * 0.5
	var rows := ceili(opts.size() * 0.5)
	var h := minf(84.0, (s.y - y - _m.w - 6.0) / maxi(4, rows))
	for c in 2:
		plates.append(Rect2(x + c * (cw + 16), y, cw, h * rows))
	for i in opts.size():
		var o: Array = opts[i]
		var r := Rect2(x + (i / rows) * (cw + 16), y + (i % rows) * h, cw, h)
		if o[2] is Array:
			labels.append([o[1], Vector2(r.position.x + 22, r.get_center().y + 7), 21])
			var pw := minf(cw - 40.0 - Kit.text_w(o[1], 21, Kit.BOLD), 84.0 * o[2].size())
			_pick(o[2], App.settings[o[0]], Rect2(r.end.x - pw - 14, r.get_center().y - 23, pw, 46), _set_option.bind(o[0]))
		elif o[2] is float:
			_slider(o[0], o[1], o[2], r, i % rows > 0)
		else:
			_btn(o[1], r, func() -> void: _set_option(not App.settings[o[0]], o[0]), Kit.ICE, App.settings[o[0]], o[2]).painter = _paint_switch.bind(i % rows > 0)
	if Desk.on:
		_btn("Tasten", Rect2(x + w - 124, _m.y + 8, 124, 54), _keys, Kit.LINE)
	_btn("Mitwirkende", Rect2(x + w - (314 if Desk.on else 174), _m.y + 8, 174, 54), _credits, Kit.LINE)
	_back_btn(Vector2(x, _m.y + 8))


## Wessen Arbeit im Spiel steckt. Die Lizenz der Waffentöne (CC BY 3.0) verlangt Name, Quelle und den Hinweis auf Änderungen.
const CREDITS := [["Waffentöne", "Michel Baradari, apollo-music.de"], ["Fundort und Lizenz", "opengameart.org, CC BY 3.0"], ["Änderungen", "Gekürzt, Tonhöhe und Lautstärke angepasst, gemischt"],
	["Musik im Gefecht", "„Twisted Sky“ von Trevor Lentz, CC BY 3.0, gekürzt"], ["Menümusik", "„Background Space Track“ von yd, opengameart.org"],
	["Lizenztext", "creativecommons.org/licenses/by/3.0"], ["Schrift", "Barlow, SIL Open Font License 1.1"], ["Engine", "Godot Engine, MIT-Lizenz, godotengine.org/license"]]


func _credits() -> void:
	var d := Dialog.make("Mitwirkende", "", [["Gut", Kit.AMBER, Callable()]], CREDITS)
	d.btns[0].pressed.connect(d.queue_free)
	add_child(d)


func _set_option(v: Variant, key: String) -> void:
	App.settings[key] = v
	App.save_settings()
	match key:
		"full":
			Desk.fullscreen(v)
		"quality":
			App.set_quality()
		"rate":
			App.set_rate()
	_build()


## Die Lautstärken wirken sofort. Aus heißt auch hier aus, und wer hochzieht, schaltet wieder ein.
func _slider(key: String, title: String, top: float, r: Rect2, line: bool) -> void:
	var on: String = {"vol_music": "music", "vol_battle": "sound", "vol_ui": "sound"}.get(key, "")
	var b := UiSlider.new(title, App.settings[key] if on == "" or App.settings[on] else 0.0, top)
	b.line = line
	b.position = r.position
	b.size = r.size
	b.moved.connect(func(v: float) -> void:
		App.settings[key] = v if on != "" else maxf(v, 0.0 if key == "shake" else 0.25)
		if on != "" and v > 0.0 and not App.settings[on]:
			App.settings[on] = true
			for o in sliders:   # der Ton war ganz aus: der andere Regler gilt damit auch wieder
				if o != b and on == "sound" and o.caption != "Musik":
					o.value = App.settings.vol_ui if key == "vol_battle" else App.settings.vol_battle
					o.queue_redraw()
		b.value = App.settings[key]
		Sfx.music())
	b.done.connect(func() -> void:
		App.save_settings()
		if key == "vol_battle":
			Sfx.play("beam", 0.6)
		elif key == "vol_ui":
			Sfx.play("built", 0.6))
	sliders.append(b)
	root.add_child(b)


## Was Maus und Tastatur am PC können.
func _keys() -> void:
	var d := Dialog.make("Maus und Tastatur", "", [["Gut", Kit.AMBER, Callable()]], Desk.KEYS)
	d.btns[0].pressed.connect(d.queue_free)
	add_child(d)


func _back_btn(p: Vector2) -> void:
	_btn("Zurück", Rect2(p, Vector2(124, 54)), open.bind(_above()), Kit.LINE).painter = func(b: UiButton, r: Rect2, down: bool) -> void:
		Kit.key(b, r, down, false, Kit.LINE)
		b.draw_polyline(PackedVector2Array([Vector2(28, 18), Vector2(19, 27), Vector2(28, 36)]), Kit.ICE, 3.0, true)
		Kit.text(b, b.caption, Vector2(42, 33), 19, Kit.TEXT, 0, Kit.BOLD)


## Schalter in den Einstellungen: Name, Erklärung, rechts ein Schieber. Die Zeilen teilen sich eine Glasplatte.
func _paint_switch(b: UiButton, r: Rect2, down: bool, line: bool) -> void:
	if down:
		b.draw_rect(r.grow_individual(-2, -1, -2, -1), Color(1, 1, 1, 0.07))
	if line:
		b.draw_rect(Rect2(18, 0, r.size.x - 36, 1), Color(1, 1, 1, 0.12))
	var y := r.size.y * 0.5 + (7.0 if b.sub == "" else -3.0)
	Kit.text(b, b.caption, Vector2(22, y), 21, Kit.TEXT, 0, Kit.BOLD)
	if b.sub != "":
		Kit.text(b, b.sub, Vector2(22, y + 22), 16, Kit.DIM)
	Kit.toggle(b, Vector2(r.size.x - 52, r.size.y * 0.5), b.active, 1.2)


func _build_setup() -> void:
	var f := _frame()
	var top := f.position.y - 66
	var ally := sides()
	_back_btn(Vector2(f.position.x, top))
	var go := _btn("Gefecht starten", Rect2(f.end.x - 256, top, 256, 54), func() -> void: play.emit(make_config()), Kit.AMBER, false, "", true)
	go.lamp = true
	if hosting():
		_tell_lobby()
		var many := Lan.me.guests().size()
		go.disabled = many == 0
		go.lamp = many > 0
		go.sub = "Warte auf Mitspieler" if many == 0 else ("%s ist da" % Lan.me.guests()[0].name if many == 1 else "%d Mitspieler sind da" % many)
	var tw := clampf(f.size.x - 124 - 256 - 40 - 220, 380, 480)
	_pick(["Sonnensystem", "Mannschaften"], tab, Rect2(f.end.x - 256 - 20 - tw, top, tw, 54), func(i: int) -> void:
		tab = i
		_build(), [field().title, shape_name(ally) if ally.size() > 2 else "1 gegen 1"])
	var id := "%s %d %s" % [field().id, dice, ally]
	if with_ground():
		id += " %d %s %d" % [role(), _factions(), App.settings.level]
	if _field_id != id:
		if _field != null:
			_field.dispose()
		_field = BattleSim.new()
		var cfg := {"map": field(), "layout": dice, "sides": ally, "factions": _factions(), "level": App.settings.level}
		if with_ground():
			cfg.merge({"ground": true, "held": HELD[role()]})
			if role() == 0:
				cfg.arrive = 0
		_field.setup(cfg)
		_lands.clear()
		if with_ground():
			_lands = WorldInfo.survey(_field, cfg)
		_field_id = id
	if tab == 0:
		_build_system(f)
		_raise_globes()
	else:
		_build_teams(f)


## Links die Karte, rechts die Systeme, darunter der Schalter für den Bodenkampf, Siegart oder Lage, Startflotte und Startkapital.
func _build_system(f: Rect2) -> void:
	var m := _map_rect()
	_btn("Neu würfeln", Rect2(m.end.x - 146, m.position.y + 10, 136, 46), func() -> void:
		dice = randi() % 1000000
		_build(), Kit.AMBER).painter = _paint_dice
	var x := m.end.x + 18
	var w := f.end.x - x
	var both := WorldInfo.can_land() and not hosting()
	var maps := Catalog.GROUND if with_ground() else Catalog.MAPS
	var low := 241.0 if both else 190.0
	var bw := (w - 16.0) / 3.0
	var lines := maps.size() / 3
	var bh := (f.size.y - low - 6.0 - 8.0 * lines) / lines
	for i in maps.size():
		var d := maps[i]
		var r := Rect2(x + (i % 3) * (bw + 8), f.position.y + (i / 3) * (bh + 8), bw, bh)
		_btn(d.title, r, func() -> void:
			App.settings["field" if with_ground() else "map"] = d.id
			App.save_settings()
			_build(), Kit.ICE, field() == d).painter = _paint_card.bind(d)
		if d.wild:
			continue
		var c := r.position + _orbit(r.size)
		for q in 2 if d.twin else 1:   # winzige lebendige Sonnen
			_globes.append(Globe.sun(d.sun, clampf(d.sun_size / 48.0, 6.0, 12.0), c + Vector2((q * 2 - 1) * 10.0 if d.twin else 0.0, 0)))
			_sky.add_child(_globes[-1])
	var box := Rect2(x, f.end.y - low, w, low)
	plates.append(box)
	var row := Rect2(x + 12, box.position.y + 11, w - 24, 44)
	if both:
		labels.append(["Bodenkampf", Vector2(row.position.x + 4, row.position.y + row.size.y * 0.5 + 6)])
		_pick(["Ohne", "Mit Landung"], 1 if App.settings.ground else 0, Rect2(row.position.x + 116, row.position.y, row.size.x - 116, row.size.y), func(i: int) -> void:
			App.settings.ground = i == 1
			App.save_settings()
			_build())
		row.position.y += 51
	if with_ground():
		labels.append(["Lage", Vector2(row.position.x + 4, row.position.y + row.size.y * 0.5 + 6)])
		_pick(ROLES, role(), Rect2(row.position.x + 116, row.position.y, row.size.x - 116, row.size.y), func(_i: int) -> void: pass, ["", "kommt später"])
		btns[-1].disabled = true
	else:
		_choice("Sieg durch", "mode", MODES, row)
	row.position.y += 51
	_choice("Startflotte", "fleet", FLEETS.map(func(l: Array) -> String: return l[0]), row)
	row.position.y += 51
	_choice("Startkapital", "ore", ORES.map(func(l: Array) -> String: return l[0]), row)


func _paint_dice(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, false, Kit.AMBER)
	var c := Vector2(25, r.size.y * 0.5)
	b.draw_rect(Rect2(c - Vector2(10, 10), Vector2(20, 20)), Kit.AMBER)
	for q: Vector2 in [Vector2(-5, -5), Vector2(5, -5), Vector2.ZERO, Vector2(-5, 5), Vector2(5, 5)]:
		b.draw_circle(c + q, 2.0, Kit.INK)
	Kit.text(b, b.caption, Vector2(44, c.y + 6), 17, Kit.TEXT, 0, Kit.BOLD)


## Taste, die bei jedem Tipp weiterschaltet, rechts zwei kleine Pfeile.
func _paint_cycle(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, false, b.accent, b.disabled)
	var c := r.size * 0.5
	var w := Kit.text_w(b.caption, 18, Kit.BOLD)
	if b.icon_idx >= 0:
		Kit.icon(b, b.icon_idx, c - Vector2(w * 0.5 + 8, 0), 25, Kit.ICE)
		c.x += 13
	Kit.text(b, b.caption, c + Vector2(0, 6), 18, Color(Kit.TEXT, 0.4 if b.disabled else 1.0), 1, Kit.BOLD)
	if not b.disabled:
		for q: float in [-1.0, 1.0]:
			var p := Vector2(r.size.x - 22, c.y + q * 5.0)
			b.draw_polyline(PackedVector2Array([p + Vector2(-5, 0), p + Vector2(0, q * 5.0), p + Vector2(5, 0)]), Kit.DIM, 2.0, true)


## Mitte der kleinen Umlaufbahnen auf einer Systemkarte.
func _orbit(s: Vector2) -> Vector2:
	return Vector2(s.x * 0.5, (s.y - 22.0) * 0.5 + 1.0)


func _paint_card(b: UiButton, r: Rect2, down: bool, d: MapDef) -> void:
	Kit.key(b, r, down, b.active, Kit.ICE if b.active else Kit.LINE)
	var c := _orbit(r.size)
	var span := Vector2(minf(r.size.x * 0.42, 84.0), c.y - 9.0)
	if d.wild:
		Kit.text(b, "?", c + Vector2(0, 17), 48, Kit.AMBER, 1, Kit.TITLE)
	else:
		for i in d.rings.size():
			var axes := span * (0.42 + 0.58 * (i + 1.0) / d.rings.size())
			var line := SectorLayer.ellipse(axes)
			for n in line.size():
				line[n] += c
			b.draw_polyline(line, Color(Kit.ICE, 0.22), 1.0, true)
			for n in d.rings[i]:
				var a := n * TAU / d.rings[i] + i * 0.55 + d.field_seed * 0.7
				b.draw_circle(c + Vector2.from_angle(a) * axes, 2.3 if (n + i) % 3 else 3.2, Kit.ICE if (n + i) % 3 else Kit.ORE)
	Kit.text(b, b.caption, Vector2(r.size.x * 0.5, r.size.y - 9), 17, Kit.TEXT if b.active else Color(Kit.TEXT, 0.8), 1, Kit.BOLD)


## Oben die drei Fraktionen als Plakate, darunter Spielerzahl, Aufstellung und je KI eine Zeile.
func _build_teams(f: Rect2) -> void:
	var emblems := Catalog.FACTIONS.map(func(d: FactionDef) -> int: return Atlas.NAMES[d.icon])
	var names := Catalog.FACTIONS.map(func(d: FactionDef) -> String: return d.title)
	var pw := (f.size.x - 24.0) / 3.0
	for i in names.size():
		var b := _btn(names[i], Rect2(f.position.x + i * (pw + 12), f.position.y, pw, _poster_h()), func() -> void:
			App.settings.faction = i
			App.save_settings()
			_build(), Kit.ICE, App.settings.faction == i)
		b.icon_idx = emblems[i]
		b.painter = _paint_poster.bind(i)
	_build_players(Rect2(f.position.x, f.position.y + _poster_h() + 56, f.size.x, 0), names, emblems)


func _poster_h() -> float:
	return clampf(_frame().size.y - 56.0 - 54.0 - 3 * 54.0 - 16.0, 150.0, 300.0)


## Plakat einer Fraktion: ihre Flotte, Name und Stärken.
func _paint_poster(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var fd := Catalog.FACTIONS[i]
	var on := b.active or down
	Kit.plate(b, r, Kit.WELL)
	var inner := r.grow(-3)
	var glow: Color = [Color("2c5f96"), Color("8a2208"), Color("0f6b70")][i]
	b.draw_polygon(_cut(inner),
		PackedColorArray([Color(0.01, 0.02, 0.035), Color(glow, 0.95 if on else 0.45), Color(0.01, 0.02, 0.035), Color(0.01, 0.02, 0.035), Color(0.01, 0.015, 0.03)]))
	var tex := Stage.FLEETS[i]
	var src := Rect2(70, 34, 1240, 1240.0 * inner.size.y / inner.size.x)
	b.draw_texture_rect_region(tex, inner, src, Color.WHITE if on else Color(0.62, 0.68, 0.74, 0.85))
	b.draw_polygon(PackedVector2Array([Vector2(inner.position.x, inner.end.y - 92), Vector2(inner.end.x, inner.end.y - 92), inner.end - Vector2(0, 11), inner.end - Vector2(11, 0), Vector2(inner.position.x, inner.end.y)]),
		PackedColorArray([Color(0, 0.01, 0.02, 0), Color(0, 0.01, 0.02, 0), Color(0, 0.01, 0.02, 0.85), Color(0, 0.01, 0.02, 0.85), Color(0, 0.01, 0.02, 0.92)]))
	Kit.icon(b, b.icon_idx, Vector2(34, r.size.y - 46), 34, Kit.ICE if on else Kit.DIM)
	Kit.text(b, fd.title, Vector2(60, r.size.y - 34), 34, Kit.TEXT if on else Color(Kit.TEXT, 0.75), 0, Kit.TITLE)
	Kit.text(b, fd.traits, Vector2(16, r.size.y - 11), 15, Kit.GREEN if on else Kit.DIM, 0, Kit.FONT, r.size.x - 30)
	if b.active:
		Kit.plate(b, r, Kit.RIM, Kit.ICE)


## Fraktionen für die Vorschau, der Zufall steht noch nicht fest.
func _factions() -> Array:
	var out := [clampi(App.settings.faction, 0, 2)]
	var guests := _crew()
	for i in range(1, sides().size()):
		out.append(guests[i - 1].faction if i <= guests.size() else _hidden(i) if with_ground() and App.settings[_key("foe", i)] == 0 else clampi(App.settings[_key("foe", i)] - 1, 0, 2))
	return out


## Spielerzahl, Aufstellung und je KI eine Zeile: Fraktion, Stufe und mit wem sie kämpft.
## Ein Tipp schaltet weiter.
func _build_players(r: Rect2, names: Array, emblems: Array) -> void:
	var s := App.settings
	var n := 2 if with_ground() else clampi(s.players, 2, 4)
	var x := r.position.x + 14
	var y := r.position.y + 8
	r.size.y = 54 + (n - 1) * 54 + 8
	plates.append(r)
	var shapes: Array = SHAPES[n]
	var guests := _crew()
	if n == 2 and with_ground():
		labels.append(["Mit Bodenkampf gibt es bisher nur eins gegen eins.", Vector2(x, y + 28)])
	else:
		labels.append(["Spieler", Vector2(x, y + 28)])
		_pick(["2", "3", "4"], n - 2, Rect2(x + 74, y, 204, 44), func(i: int) -> void:
			if i + 2 > guests.size() and s.players != i + 2:
				s.players = i + 2
				_line_up(SHAPES[s.players][0][1]))
		labels.append(["Aufstellung", Vector2(x + 306, y + 28)])
		_pick(shapes.map(func(e: Array) -> String: return e[0]), shapes.find_custom(func(e: Array) -> bool: return e[1] == sides()),
			Rect2(x + 402, y, r.end.x - 14 - x - 402, 44), func(i: int) -> void: _line_up(shapes[i][1]))
	var look := Kit.paints(sides())
	var x0 := x + 74.0
	var cw := (r.end.x - 14.0 - x0 - 16.0) / 3.0
	for i in range(1, n):
		var ry := y + i * 54.0
		var col: Color = Kit.PAINT[look[i]][0]
		var human := i <= guests.size()
		labels.append(["KI %d" % i if not human else "WLAN", Vector2(x + 14, ry + 29), col])
		var foe: int = s[_key("foe", i)] if not human else guests[i - 1].faction + 1
		_btn("Zufall" if foe == 0 else names[foe - 1], Rect2(x0, ry, cw, 46), _next.bind(_key("foe", i), names.size() + 1), Kit.LINE).icon_idx = emblems[foe - 1] if foe > 0 else -1
		var lv: int = clampi(s[_key("level", i)], 0, AiCommander.LEVELS.size() - 1)
		_btn(AiCommander.LEVELS[lv].title, Rect2(x0 + cw + 8, ry, cw, 46), _next.bind(_key("level", i), AiCommander.LEVELS.size()), [Kit.GREEN, Kit.ICE, Kit.AMBER, Kit.RED][lv])
		if human:   # Fraktion und Name bestimmt der Mitspieler selbst.
			btns[-2].disabled = true
			btns[-1].disabled = true
			btns[-1].caption = guests[i - 1].name
		var side: int = s["side%d" % i] if n > 2 else 1
		var b := _btn(SIDE_NAMES[side] if n > 2 else "Gegner", Rect2(x0 + (cw + 8) * 2, ry, cw, 46), _swap.bind(i, n), Kit.GREEN if side == 0 else Kit.LINE)
		b.disabled = n == 2
		for c in btns.slice(-3):
			c.painter = _paint_cycle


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
	if page == "start":
		_paint_start(s)
		return
	root.draw_rect(Rect2(-20, -20, s.x + 40, s.y + 40), Color(0, 0.012, 0.025, 0.72 if page == "set" and not _left.is_valid() else (0.94 if page == "set" else 0.86)))
	for r in plates:
		Kit.glass(root, r, Kit.ICE)
	if page == "set":
		Kit.text(root, "OPTIONEN" if _left.is_valid() else "EINSTELLUNGEN", Vector2(btns[-1].position.x + 146, _m.y + 47), 40, Kit.TEXT, 0, Kit.TITLE)
	elif page != "setup":
		Kit.text(root, {"single": "SINGLEPLAYER", "defense": "VERTEIDIGUNG", "purge": "SÄUBERUNG", "ground": "BODENKAMPF", "galaxy": "GALAXIS", "multi": "MULTIPLAYER", "lobby": "MULTIPLAYER"}[page], _frame().position + Vector2(146, -27), 38, Kit.TEXT, 0, Kit.TITLE)
	else:
		_paint_setup()
	if page in ["multi", "lobby"]:
		_paint_net()
	for r in tracks:
		Kit.plate(root, r, Kit.WELL)
	for l: Array in labels:
		if l.size() > 2 and l[2] is int:
			Kit.text(root, l[0], l[1], l[2], Kit.TEXT, 0, Kit.BOLD)
		elif l.size() > 2:   # Farbe des Mitspielers davor
			root.draw_rect(Rect2(l[1].x - 14, l[1].y - 23, 5, 34), l[2])
			Kit.text(root, l[0], l[1], 19, l[2].lightened(0.4), 0, Kit.BOLD)
		else:
			Kit.text(root, l[0], l[1], 18, Kit.DIM)


func _paint_net() -> void:
	var f := _frame()
	if page == "lobby":
		var info := Lan.me.lobby
		Kit.text(root, "Verbinde …" if info.is_empty() else "Verbunden. Such dir eine Fraktion aus, %s startet das Gefecht" % info.rows[0][0], Vector2(f.position.x + 400, f.position.y - 30), 19, Kit.DIM if info.is_empty() else Kit.GREEN, 0, Kit.FONT, f.size.x - 410)
		return
	var w := f.size.x * 0.36
	var y := f.position.y + 150
	var tips := ["Alle Geräte müssen im selben WLAN sein und dieselbe Version haben, hier %s." % (Updater.version if Updater.version != "" else "ohne Nummer"),
		"Handy und PC spielen zusammen, bis zu vier Spieler. Freie Plätze übernimmt die KI.", "Reißt die Verbindung ab, führt die KI die Flotte weiter, bis der Spieler wieder beitritt."]
	if Desk.on:
		tips.append("Fragt Windows beim ersten Mal nach der Firewall, wähle „Zugriff zulassen“, sonst findet dich keiner.")
	if Lan.me.trouble != "":
		tips.push_front(Lan.me.trouble)
	for i in tips.size():
		var bad: bool = i == 0 and Lan.me.trouble != ""
		var h := Kit.FONT.get_multiline_string_size(tips[i], HORIZONTAL_ALIGNMENT_LEFT, w - 8, 18).y
		root.draw_multiline_string(Kit.FONT, Vector2(f.position.x + 4, y), tips[i], HORIZONTAL_ALIGNMENT_LEFT, w - 8, 18, -1, Kit.RED if bad else Kit.DIM)
		y += h + 12


func _paint_start(s: Vector2) -> void:
	# Links dunkler, damit Tasten und Schrift ruhig stehen.
	root.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x * 0.62, 0), Vector2(s.x * 0.46, s.y), Vector2(0, s.y)]),
		PackedColorArray([Color(0, 0.01, 0.02, 0.86), Color(0, 0.01, 0.02, 0.0), Color(0, 0.01, 0.02, 0.0), Color(0, 0.01, 0.02, 0.90)]))
	var x := _m.x + 44
	var y := _start_y(s)
	var logo := preload("res://assets/logo.webp")
	var w := 440.0
	root.draw_texture_rect(logo, Rect2(x - 8, y - 148, w, w * logo.get_height() / logo.get_width()), false)
	Kit.strip(root, Vector2(x, y - 55), 54, Kit.AMBER)
	Kit.text(root, "Flotte gegen Flotte um jedes Sonnensystem", Vector2(x, y - 30), 20, Kit.DIM)
	var t := ""
	if Updater.version != "":
		t = "Version " + Updater.version
		if Updater.state == Updater.State.LOADING:
			t += "   Update wird geladen: %d %%" % int(Updater.progress() * 100.0)
	var wins := App.total("wins")
	var losses := App.total("losses")
	if wins + losses > 0:
		t += "%sSiege %d, Niederlagen %d" % ["     " if t != "" else "", wins, losses]
	Kit.text(root, t, Vector2(x, s.y - _m.w - 12), 17, Kit.DIM)


func _paint_setup() -> void:
	var f := _frame()
	if f.size.x > 1130:
		Kit.text(root, "MULTIPLAYER" if hosting() else "NEUES GEFECHT", Vector2(f.position.x + 146, f.position.y - 27), 38, Kit.TEXT, 0, Kit.TITLE)
	if tab == 0:
		var r := _map_rect()
		var m := field()
		_paint_map(r)
		Kit.text(root, m.title, Vector2(r.position.x + 18, r.position.y + 42), 36, Kit.TEXT, 0, Kit.TITLE)
		var rec := App.record(record_key(m.id, sides().size()), App.settings.level)
		Kit.text(root, ("%d Welten. Klick einen Planeten an" if with_ground() else "%d Welten, noch unerforscht") % _field.system.spots.size(), Vector2(r.position.x + 18, r.position.y + 64), 17, Kit.DIM)
		if rec.best > 0.0:
			Kit.text(root, "Bestzeit " + Kit.clock(rec.best), Vector2(r.position.x + 18, r.position.y + 85), 17, Kit.GOLD)
		Kit.text(root, m.about, Vector2(r.position.x + 18, r.end.y - 14), 17, Kit.DIM, 0, Kit.FONT, r.size.x - 40)
		Kit.text(root, ROLE_TEXT[role()] if with_ground() else MODE_TEXT[App.settings.mode], Vector2(r.end.x + 34, f.end.y - 13), 16, Kit.DIM, 0, Kit.FONT, f.end.x - r.end.x - 48)
		return
	var fd := Catalog.FACTIONS[clampi(App.settings.faction, 0, 2)]
	var y := f.position.y + _poster_h()
	Kit.text(root, fd.about, Vector2(f.position.x + 4, y + 24), 18, Kit.TEXT, 0, Kit.FONT, f.size.x * 0.6)
	Kit.text(root, "Eigenes Schiff: %s. %s" % [fd.special.title, fd.special.hint], Vector2(f.position.x + 4, y + 46), 17, Kit.DIM, 0, Kit.FONT, f.size.x - 8)
	var ally := sides()
	var hint: String = "Tippe auf Fraktion, Stufe oder Team, um sie zu ändern."
	if ally.size() == 2:
		hint = LEVEL_TEXT[App.settings.level]
	elif BattleSim.outnumbered(ally, 0) > 0.0:
		hint = "Allein gegen mehrere: Du bekommst mehr Erz und eine größere Flotte."
	elif ally.count(0) > 1:
		hint = "Verbündete sehen für dich mit, helfen dir und leiten deinen Nachschub weiter."
	var end := plates[-1].end.y
	if end + 26 < _room().y - _m.w:
		Kit.text(root, hint, Vector2(f.position.x + 4, end + 24), 17, Kit.DIM)
	# Zu zweit bleibt unten Platz: die Schiffe der Fraktion.
	if f.end.y - end > 104:
		var ships := Catalog.fleet(App.settings.faction).ships
		var cell := f.size.x / ships.size()
		for i in ships.size():
			var at := Vector2(f.position.x + (i + 0.5) * cell, (end + 28 + f.end.y - 18) * 0.5)
			Portraits.draw(root, ships[i].sprite, at, cell * (0.50 + 0.045 * i), f.end.y - end - 58)
			Kit.text(root, ships[i].title, Vector2(at.x, f.end.y - 3), 15, Kit.DIM, 1, Kit.FONT, cell - 4)


## Lage der Vorschau: [Ursprung, Maßstab]. Unten bleibt Platz für eine Zeile Text.
func _map_fit(r: Rect2) -> Array:
	r = r.grow_individual(-14, -14, -14, -36)
	var z := minf(r.size.x / _field.size.x, r.size.y / _field.size.y)
	return [r.get_center() - _field.size * z * 0.5, z]


func _paint_map(r: Rect2) -> void:
	Kit.glass(root, r, Kit.ICE)
	var fit := _map_fit(r)
	var o: Vector2 = fit[0]
	var k: float = fit[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	for z in _field.zones:
		if z.kind == Zone.Kind.NEBULA:
			for i in 5:
				var at := z.pos + Vector2.from_angle(i * 1.9 + z.pos.x) * z.r * 0.42
				Kit.icon(root, Atlas.GLOW, o + at * k, z.r * k * rng.randf_range(2.0, 3.0), Color(0.55, 0.34, 0.95, 0.24))
		else:   # Brocken im Gürtel
			for i in 9:
				var at := z.pos + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * z.r
				root.draw_circle(o + at * k, rng.randf_range(0.7, 1.9), Color(0.72, 0.68, 0.62, 0.7))
	var cols: Array[Color] = []
	for i in Kit.paints(sides()):
		cols.append(Kit.PAINT[i][0])
	SectorLayer.paint(root, _field, k, o, false, cols)
	for a in _field.rocks:
		if _field.fog.explored(a.pos):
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
		if _lands.is_empty() and (cp != null or _field.cell_owner(c) != 0):   # Was dort draußen liegt, muss man erst finden.
			continue
		var at := o + _field.center_of(c) * k
		var look: String = cp.look if cp != null else _field.teams[_field.home.find(c)].fleet.faction.home_look
		var big := cp.r * 1.5 * k if cp != null else 430.0 * k
		_globes.append(Globe.planet(look, big, at, o + _field.system.center * k, kind, c * 7 + _field.layout))
		if not _lands.is_empty():
			var half := maxf(big + 9.0, 20.0)
			_btn("", Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0), _inspect.bind(c)).painter = _paint_world.bind(c, big)
	for g in _globes:
		if g.get_parent() == null:
			_sky.add_child(g)


func _paint_marks() -> void:
	if page == "defense":
		_paint_horde()
		return
	if page != "setup" or _field == null or tab != 0:
		return
	var fit := _map_fit(_map_rect())
	var look := Kit.paints(sides())
	var w := clampf(560.0 * float(fit[1]), 28, 62)
	for t in _field.teams.size() if not _lands.is_empty() else 1:
		var st := _field.teams[t].station
		Portraits.draw(marks, st.def.sprite, fit[0] + st.pos * float(fit[1]), w, w, Color.WHITE, look[t] * SpriteBatch.SKIN)
	for l in _lands:
		if l.held():
			var big: float = (_field.cells[l.cell].r * 1.5 if _field.cells[l.cell] != null else 430.0) * float(fit[1])
			Kit.badge(marks, fit[0] + _field.center_of(l.cell) * float(fit[1]) + Vector2(big, -big) * 0.85, "!", Kit.RED, 13)


## Ring um einen Planeten der Vorschau, in der Farbe des Besitzers.
func _paint_world(b: UiButton, r: Rect2, down: bool, c: int, big: float) -> void:
	var t := _field.cell_owner(c)
	var col: Color = Kit.NEUTRAL if t < 0 else Kit.PAINT[Kit.paints(sides())[t]][0]
	var on := down or b.is_hovered() or _card.visible and _card.info != null and _card.info.cell == c
	b.draw_arc(r.get_center(), big + 5.0, 0, TAU, 40, Color.WHITE if on else Color(col, 0.9), 3.0 if on else 2.0, true)


## Steckbrief eines Planeten aus der Vorschau, rechts neben der Karte.
func _inspect(c: int) -> void:
	var t := _field.cell_owner(c)
	var cp: ControlPoint = _field.cells[c]
	_card.owner_name = "Niemandem unterstellt" if t < 0 else "Gehört dir" if t == 0 else "Gehört dem Gegner"
	_card.owner_col = Kit.NEUTRAL if t < 0 else Kit.PAINT[Kit.paints(sides())[t]][0]
	_card.bonus = "%s: %s" % [ControlPoint.TITLES[cp.kind], ControlPoint.EFFECTS[cp.kind]] if cp != null else "Heimatwelt"
	_card.why = "Erst die Raumstation zerstören, dann landen"
	_card.open(_lands[c], (_field.system.center - _field.center_of(c)).normalized(), _field.map.sun)
	var m := _map_rect()
	_card.position = Vector2(m.end.x + 18.0, clampf(m.position.y, 8.0, maxf(8.0, _room().y - _card.size.y - 8.0)))
	for b in btns:
		b.queue_redraw()


## Nur Bodenkampf: links der Planet, rechts Landschaft, Gegner, Auftrag und Schwierigkeit.
func _build_drop() -> void:
	var f := _frame()
	var top := f.position.y - 66
	var s := App.settings
	_back_btn(Vector2(f.position.x, top))
	var w := drop_world()
	var jobs := drop_jobs()
	var job: Array = jobs[clampi(s.drop_job, 0, jobs.size() - 1)]
	var go := _btn("Landen", Rect2(f.end.x - 300, top, 300, 54), func() -> void:
		drop.emit(w.order(900).merged({"auftrag": job[1]}, true)), Kit.AMBER, false, "", true)
	go.lamp = true
	go.disabled = not WorldInfo.can_land()
	var lw := f.size.x * 0.48
	var show := _btn("", Rect2(f.position, Vector2(lw, f.size.y)), Callable(), Kit.LINE)
	show.disabled = true
	show.painter = _paint_drop.bind(w, job)
	_btn("Neu würfeln", Rect2(f.position.x + lw - 146, f.position.y + 10, 136, 46), func() -> void:
		dice = randi() % 1000000
		_build(), Kit.AMBER).painter = _paint_dice
	var at := f.position + Vector2(lw * 0.5, f.size.y * 0.42)
	_globes.append(Globe.planet(w.look, f.size.y * 0.24, at, at + Vector2(-300, -220), "gelb", w.number))
	var x := f.position.x + lw + 18
	var rw := f.end.x - x
	var row := 70.0
	var h := f.size.y - 4.0 * row - 8.0
	var cw := (rw - 16.0) / 3.0
	var ch := (h - 16.0) / 3.0
	for i in DROP_LOOKS.size():
		var r := Rect2(x + (i % 3) * (cw + 8), f.position.y + (i / 3) * (ch + 8), cw, ch)
		_btn(WorldInfo.TYPES[DROP_LOOKS[i]][0], r, func() -> void:
			s.drop_look = i
			App.save_settings()
			_build(), Kit.ICE, s.drop_look == i).painter = func(b: UiButton, q: Rect2, down: bool) -> void:
				Kit.key(b, q, down, b.active, Kit.ICE if b.active else Kit.LINE)
				Kit.text(b, b.caption, Vector2(q.size.x * 0.5, q.size.y - 10), 17, Kit.TEXT if b.active else Color(Kit.TEXT, 0.8), 1, Kit.BOLD, q.size.x - 8)
		var c := r.position + Vector2(cw * 0.5, (ch - 26.0) * 0.5 + 3.0)
		_globes.append(Globe.planet(DROP_LOOKS[i], minf(cw, ch - 30.0) * 0.44, c, c + Vector2(-60, -50), "gelb", i * 3 + 1))
	for g in _globes:
		_sky.add_child(g)
	var names := ["Union", "Dominat", "Vael", "Mutanten"]
	_lines([["Deine Fraktion", "drop_side", names.slice(0, 3)], ["Gegner", "drop_foe", names], ["Auftrag", "drop_job", jobs.map(func(j: Array) -> String: return j[0])],
		["Schwierigkeit", "drop_level", ["Leicht", "Normal", "Schwer"]]], Rect2(x, f.position.y + h + 8.0, rw, row))


## Mutanten haben keine Anlagen, die man sprengen könnte.
static func drop_jobs() -> Array:
	if App.settings.drop_foe == 3:
		return [HIVE_JOB] + DROP_JOBS.slice(2, 4)
	return DROP_JOBS


static func drop_world() -> WorldInfo:
	var s := App.settings
	return WorldInfo.single(DROP_LOOKS[clampi(s.drop_look, 0, DROP_LOOKS.size() - 1)], dice + 1, DROP_SIDES[clampi(s.drop_foe, 0, 3)], clampi(s.drop_level, 0, 2),
		DROP_SIDES[clampi(s.drop_side, 0, 2)])


func _paint_drop(b: UiButton, r: Rect2, _down: bool, w: WorldInfo, job: Array) -> void:
	Kit.plate(b, r, Kit.WELL)
	var inner := r.grow(-3)
	b.draw_polygon(_cut(inner), PackedColorArray([Color(0.01, 0.02, 0.035), Color(0.05, 0.12, 0.2), Color(0.01, 0.02, 0.035), Color(0.01, 0.02, 0.035), Color(0.01, 0.015, 0.03)]))
	Kit.text(b, w.name.to_upper(), Vector2(22, 46), 38, Kit.TEXT, 0, Kit.TITLE)
	Kit.text(b, "%s, %d °C" % [w.type(), w.heat], Vector2(22, 70), 18, Kit.ICE, 0, Kit.BOLD)
	var y := r.size.y - 110.0
	Kit.text(b, "%d %s, %d %s" % [w.heads(), "Mutanten" if w.folk == "schwarm" else "Kämpfer", w.tanks(), "Bestien" if w.folk == "schwarm" else "Panzer"], Vector2(22, y), 19, Kit.RED.lightened(0.35), 0, Kit.BOLD)
	Kit.text(b, "Gefahren: " + (", ".join(w.dangers.map(func(d: String) -> String: return WorldInfo.DANGERS[d][0])) if not w.dangers.is_empty() else "keine bekannt"), Vector2(22, y + 25), 17, Kit.GOLD)
	Kit.paragraph(b, job[2], Rect2(20, y + 36, r.size.x - 40, 48), 18, Kit.TEXT)


## Der Schwarm zieht auf den Planeten zu.
func _paint_horde() -> void:
	var f := _frame()
	var w := f.size.x * 0.52
	var tex := Stage.FLEETS[Catalog.SWARM]
	var big := Vector2(w * 0.86, w * 0.86 * tex.get_height() / tex.get_width())
	marks.draw_texture_rect(tex, Rect2(f.position + Vector2(w * 0.985 - big.x, f.size.y * 0.43 - big.y * 0.5) + Vector2(sin(_clock * 0.4) * 7.0, sin(_clock * 0.6) * 5.0), big), false)


## Bestzeiten gelten je Karte und Spielerzahl.
static func record_key(map: String, players: int) -> String:
	return map if players == 2 else "%s*%d" % [map, players]
