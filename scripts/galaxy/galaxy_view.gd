class_name GalaxyView
extends Node
## Die Sternkarte: zeigt eine Galaxy, schiebt und vergrößert sie mit den Fingern und macht aus Berührungen Befehle.
## Unten links steht, was gewählt ist, rechts daneben liegen die Karten dazu, oben Erz, Zeit und die beiden Seiten
## für Forschung und Diplomatie.

signal fight(cfg: Dictionary)
signal leave

const RUSH := 40.0                      ## Zeitraffer aus dem Testmenü
const SPEEDS := [1.0, 3.0, 8.0]          ## Tage je Sekunde
const TABS := [["Ausbau", Atlas.IC_YARD], ["Schiffe", Atlas.IC_SHIP], ["Großschiffe", Atlas.IC_CROWN], ["Flotte", Atlas.IC_ALL]]
const BUILDS := [["Bergwerk", Atlas.IC_MINING, "mehr Erz"], ["Werft", Atlas.IC_SHIP, "größere Schiffe"], ["Festung", Atlas.IC_SHIELD, "wehrt sich"],
	["Handelshafen", Atlas.IC_COIN, "Handelswege"], ["Labor", Atlas.IC_ENERGY, "Forschung"]]
const TECHS := [["Waffentechnik", Atlas.IC_WEAPON, "Schaden", 10], ["Panzerung", Atlas.IC_SHIELD, "Hülle", 10], ["Antriebe", Atlas.IC_ENGINE, "Tempo der Flotten", 15], ["Wirtschaft", Atlas.IC_ORE, "Einnahmen", 8]]
const PACTS := ["Krieg", "Frieden", "Handelsvertrag"]
const PACTS_SHORT := ["Krieg", "Frieden", "Handel"]
## Tipps für den Anfang: [Tag, Text]
const HINTS := [[0.0, "Das ist deine Heimat. Bau unten Bergwerke, die bringen Erz"], [9.0, "Tippe ein Nachbarsystem an und dann auf deine Flotte, so greifst du an"],
	[30.0, "Zwei Handelshäfen verbinden sich zu einem Handelsweg"], [50.0, "Unter Fraktionen schließt du Handel oder erklärst Krieg"], [70.0, "Ein Labor schaltet die Forschung frei"]]
const EDGE := 0.13                        ## so weit ragt das Bild der Galaxis über die Karte hinaus
const LAND := Vector2i(190, 120)
const RIM := 200.0                 ## so weit ragen Gebiete über die Karte hinaus

var g: Galaxy
var cam := Galaxy.SIZE * 0.5
var zoom := 0.5
var world: Galaxy.World                    ## gewähltes System
var trip: Galaxy.Trip                      ## oder gewählte Flotte
var aim := false                           ## Ein Tipp sucht jetzt das Ziel aus.
var tab := 0
var page := ""                             ## "", "tech" oder "pact"
var run := true
var speed := 0
var rush := false                       ## Zeitraffer aus dem Testmenü
var take := PackedInt32Array()             ## Schiffe, die mitfliegen sollen
var box: Dialog
var options: Menu
var btns: Array[UiButton] = []
var cards: Array[UiButton] = []            ## davon die Karten unten
var k := 1.0
var _m := Vector4.ZERO

var _space := ColorRect.new()
var _mat := ShaderMaterial.new()
var _chart := CanvasLayer.new()            ## Karte, in Einheiten der Galaxis
var _land := ColorRect.new()
var _land_mat := ShaderMaterial.new()
var _near := PackedByteArray()             ## je Bildpunkt der Gebietskarte das nächste System, 255 heißt keines
var _lines := Node2D.new()
var _glow := SpriteBatch.new(400, true)
var _ships := HullBatch.new(260)
var _globes: Array[Globe] = []
var _names := Control.new()                ## Schrift und Zeichen, immer gleich groß
var _hud := CanvasLayer.new()
var _above := CanvasLayer.new()            ## Fenster über allem
var _face := Control.new()                 ## Platten hinter den Tasten
var _toasts: Array = []                    ## [Text, Farbe, System, Uhr]
var _spots: Array = []                     ## [Rechteck, System] antippbarer Meldungen
var _clock := 0.0
var _sig := ""
var _fingers := {}                         ## Finger -> Ort
var _moved := 0.0
var _pinch := 0.0
var _glide := Vector2.INF
var _saved := 0.0
var _least := 0.4
var _asked := false                        ## Die offene Schlacht wird schon gezeigt.


func _init(galaxy: Galaxy = null) -> void:
	g = galaxy


func _ready() -> void:
	Kit.dress([0, 1, 2, 3], Galaxy.SWARM)
	var back := CanvasLayer.new()
	back.layer = -5
	add_child(back)
	_mat.shader = preload("res://scripts/view/space.gdshader")
	var none := Image.create(4, 4, false, Image.FORMAT_RGB8)   # keine Nebel, sie würden die Spirale verdecken
	_mat.set_shader_parameter("nebula", ImageTexture.create_from_image(none))
	_mat.set_shader_parameter("stars_far", preload("res://assets/stars_0.png"))
	_mat.set_shader_parameter("stars_near", preload("res://assets/stars_1.png"))
	_mat.set_shader_parameter("sunlight", Color(1.0, 0.8, 0.55))
	_mat.set_shader_parameter("reach", 1.0)
	_mat.set_shader_parameter("suns", [Galaxy.SIZE * 0.5, Galaxy.SIZE * 0.5])
	_space.material = _mat
	_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_space.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(_space)
	_chart.layer = -2
	add_child(_chart)
	var spiral := TextureRect.new()
	spiral.texture = preload("res://assets/galaxy.webp")
	spiral.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spiral.position = -Galaxy.SIZE * EDGE
	spiral.size = Galaxy.SIZE * (1.0 + EDGE * 2.0)
	spiral.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	spiral.material = add
	spiral.modulate = Color(0.66, 0.68, 0.74)
	_chart.add_child(spiral)
	_land_mat.shader = preload("res://scripts/galaxy/land.gdshader")
	_land_mat.set_shader_parameter("smoke", preload("res://assets/noise.png"))
	_land_mat.set_shader_parameter("cells", Vector2(LAND))
	_land.material = _land_mat
	_land.position = Vector2(-RIM, -RIM)
	_land.size = Galaxy.SIZE + Vector2(RIM, RIM) * 2.0
	_land.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chart.add_child(_land)
	_lines.draw.connect(_draw_lines)
	_chart.add_child(_lines)
	_chart.add_child(_glow)
	for w in g.worlds:
		var r := 34.0 if w.home >= 0 else 15.0 + w.slots * 1.7
		var c := Galaxy.SIZE * 0.5
		var b := Globe.planet(w.look, r, w.pos, w.pos + (c - w.pos).normalized() * 500.0 + Vector2(0, -160), "gelb" if w.sun == "loch" else w.sun, w.id)
		b.mat.set_shader_parameter("sun_dir", ((c - w.pos).normalized() + Vector2(0.0, -0.5)) * 0.45)   # fast von vorn, sonst sind die Kleinen nur Sicheln
		b.mat.set_shader_parameter("sun_col", Color(1.35, 1.30, 1.22))
		_globes.append(b)
		_chart.add_child(b)
	_ships.shine([[Vector2(-90000, -140000)]], Color(1.15, 1.02, 0.84))
	_chart.add_child(_ships)
	var top := CanvasLayer.new()
	top.layer = 2
	add_child(top)
	_names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_names.set_anchors_preset(Control.PRESET_FULL_RECT)
	_names.draw.connect(_draw_names)
	top.add_child(_names)
	_hud.layer = 5
	add_child(_hud)
	_above.layer = 8
	add_child(_above)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.draw.connect(_draw_face)
	_hud.add_child(_face)
	_map_out()
	get_viewport().size_changed.connect(_fit)
	_fit()
	var home := g.worlds[0]
	for w in g.worlds:
		if w.home == Galaxy.YOU:
			home = w
	zoom = maxf(_least, 0.62)
	cam = home.pos + Vector2(300, 60)
	_keep()
	select(home if home.owner == Galaxy.YOU else null)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if g != null:
				g.save()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if options != null:
				_options_done.call_deferred()
			elif box != null and g.clash.is_empty():
				_close.call_deferred()
			elif page != "":
				_open.call_deferred("")
			elif aim or world != null or trip != null:
				select.call_deferred(null)
			else:
				_pause.call_deferred()


func room() -> Vector2:
	return get_viewport().get_visible_rect().size / k


## Zu jedem Bildpunkt der Gebietskarte das nächste System. Ändert sich nie.
func _map_out() -> void:
	_near.resize(LAND.x * LAND.y)
	var step := (Galaxy.SIZE + Vector2(RIM, RIM) * 2.0) / Vector2(LAND)
	var spots := PackedVector2Array()
	for w in g.worlds:
		spots.append(w.pos)
	for y in LAND.y:
		for x in LAND.x:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * step - Vector2(RIM, RIM)
			var best := 250.0 * 250.0
			var who := 255
			for i in spots.size():
				var d := p.distance_squared_to(spots[i])
				if d < best:
					best = d
					who = i
			_near[y * LAND.x + x] = who


## Färbt die Gebiete ein, wenn sich die Besitzer geändert haben.
func _color_land() -> void:
	var cols := PackedByteArray()
	cols.resize(256 * 4)
	for w in g.worlds:
		if w.owner >= 0 and w.seen:
			var c := Kit.TEAM[w.owner]
			cols[w.id * 4] = c.r8
			cols[w.id * 4 + 1] = c.g8
			cols[w.id * 4 + 2] = c.b8
			cols[w.id * 4 + 3] = 255
	var out := PackedByteArray()
	out.resize(_near.size() * 4)
	for i in _near.size():
		var n := _near[i] * 4
		if cols[n + 3] > 0:
			out[i * 4] = cols[n]
			out[i * 4 + 1] = cols[n + 1]
			out[i * 4 + 2] = cols[n + 2]
			out[i * 4 + 3] = 255
	_land_mat.set_shader_parameter("owners", ImageTexture.create_from_image(Image.create_from_data(LAND.x, LAND.y, false, Image.FORMAT_RGBA8, out)))


# ------------------------------------------------------------------ Kamera

func _fit() -> void:
	k = App.hud_scale()
	_hud.scale = Vector2(k, k)
	_above.scale = Vector2(k, k)
	_m = App.margins() / k
	var s := get_viewport().get_visible_rect().size
	_least = minf(s.x / (Galaxy.SIZE.x * 1.06), s.y / (Galaxy.SIZE.y * 1.12))
	_mat.set_shader_parameter("view_size", s)
	_keep()
	_sig = ""


func _keep() -> void:
	var s := get_viewport().get_visible_rect().size
	zoom = clampf(zoom, _least, 1.7)
	var half := s * 0.5 / zoom
	var over := Vector2(60, 60) + Vector2(0, 190) / zoom   # unten liegt die Leiste
	for a in 2:
		var lo := half[a] - 90.0
		var hi := Galaxy.SIZE[a] - half[a] + over[a]
		cam[a] = clampf(cam[a], lo, hi) if hi > lo else (lo + hi) * 0.5
	_chart.scale = Vector2(zoom, zoom)
	_chart.offset = s * 0.5 - cam * zoom
	_mat.set_shader_parameter("cam", cam)
	_mat.set_shader_parameter("zoom", zoom)
	_names.queue_redraw()


func to_screen(p: Vector2) -> Vector2:
	return p * zoom + _chart.offset


func to_map(p: Vector2) -> Vector2:
	return (p - _chart.offset) / zoom


## Liegt hier eine Taste oder Platte?
func covers(p: Vector2) -> bool:
	if box != null or page != "":
		return true
	var q := p / k
	for r in _plates():
		if r.grow(4).has_point(q):
			return true
	return btns.any(func(b: UiButton) -> bool: return b.is_visible_in_tree() and Rect2(b.position, b.size).grow(3).has_point(q))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_at(e.position, 1.12 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12)
	elif Desk.on and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		_right_click(e.position)
	elif Desk.on and e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		_glide = Vector2.INF
		cam -= e.relative / zoom
		_keep()
	elif e is InputEventScreenTouch:
		if e.pressed:
			if covers(e.position):
				return
			_fingers[e.index] = e.position
			_glide = Vector2.INF
			if _fingers.size() == 1:
				_moved = 0.0
			else:
				_moved = 99.0
				_pinch = _spread()
		elif _fingers.has(e.index):
			_fingers.erase(e.index)
			_pinch = _spread()
			if _fingers.is_empty() and _moved < 16.0 and not e.canceled:
				tap(e.position)
	elif e is InputEventScreenDrag and _fingers.has(e.index):
		var was: Vector2 = _fingers[e.index]
		_fingers[e.index] = e.position
		_moved += e.position.distance_to(was)
		if _moved < 16.0:
			return
		cam -= (e.position - was) / zoom / _fingers.size()
		if _fingers.size() == 2:
			var now := _spread()
			if _pinch > 10.0:
				var c: Vector2 = (_fingers.values()[0] + _fingers.values()[1]) * 0.5
				_zoom_at(c, now / _pinch)
			_pinch = now
		_keep()


## Maus am PC: Rechtsklick schickt die Schiffe des gewählten Systems oder die gewählte Flotte dorthin.
func _right_click(p: Vector2) -> void:
	if covers(p) or box != null:
		return
	var to := world_at(p)
	var ours := trip != null and trip.owner == Galaxy.YOU or world != null and world.owner == Galaxy.YOU and Galaxy.count(world.ships) > 0
	if to == null or not ours or to == world:
		select(null)
	else:
		_target(to)


func _unhandled_key_input(e: InputEvent) -> void:
	if not Desk.on or not e.pressed or e.echo or box != null:
		return
	match e.physical_keycode:
		KEY_SPACE:
			run = not run
		KEY_T:
			_next_speed()
		KEY_H:
			for w in g.worlds:
				if w.home == Galaxy.YOU:
					go(w.pos)
					select(w if w.owner == Galaxy.YOU else null)


func _spread() -> float:
	return (_fingers.values()[0] as Vector2).distance_to(_fingers.values()[1]) if _fingers.size() == 2 else 0.0


func _zoom_at(p: Vector2, f: float) -> void:
	var at := to_map(p)
	zoom = clampf(zoom * f, _least, 1.7)
	cam = at - (p - get_viewport().get_visible_rect().size * 0.5) / zoom
	_keep()


## Fliegt sanft dorthin.
func go(p: Vector2) -> void:
	_glide = p + Vector2(0, 70.0 / zoom)


func world_at(p: Vector2) -> Galaxy.World:
	var best: Galaxy.World = null
	var d := maxf(46.0 * k, 40.0 * zoom)
	for w in g.worlds:
		var x := to_screen(w.pos).distance_to(p)
		if x < d:
			d = x
			best = w
	return best


func trip_at(p: Vector2) -> Galaxy.Trip:
	for t in g.trips:
		if t.owner == Galaxy.YOU and to_screen(g.spot(t)).distance_to(p) < 34.0 * k:
			return t
	return null


func tap(p: Vector2) -> void:
	for s: Array in _spots:
		if (s[0] as Rect2).has_point(p / k):
			if s[1] >= 0:
				go(g.worlds[s[1]].pos)
				select(g.worlds[s[1]])
			return
	var w := world_at(p)
	if aim:
		if w != null:
			_target(w)
		else:
			aim = false
			_sig = ""
		return
	var t := trip_at(p)
	if t != null and (w == null or to_screen(g.spot(t)).distance_to(p) < to_screen(w.pos).distance_to(p)):
		select(null, t)
	else:
		select(w)


func select(w: Galaxy.World, t: Galaxy.Trip = null) -> void:
	if w != null or t != null:
		Sfx.play("click", 0.4)
	if w != world:
		take = PackedInt32Array()
	world = w
	trip = t
	aim = false
	_sig = ""


# ------------------------------------------------------------------ Befehle

## Schiffe, die losfliegen würden: alle, von denen nichts abgezogen wurde.
func _going() -> PackedInt32Array:
	if world == null:
		return PackedInt32Array()
	if take.size() != world.ships.size():
		take = world.ships.duplicate()
	for i in take.size():
		take[i] = mini(take[i], world.ships[i])
	return take


func _aim() -> void:
	aim = not aim
	_sig = ""


func _target(to: Galaxy.World) -> void:
	if trip != null:
		if not g.trips.has(trip):
			select(null)
		elif g.turn(trip, to.id):
			aim = false
			Sfx.play("point", 0.6)
		else:
			_toast("Dorthin führt kein Weg durch dein Gebiet", Kit.GOLD)
		_sig = ""
		return
	if world == null or to == world:
		aim = false
		_sig = ""
		return
	_launch(world, to, _going())


## Schickt Schiffe los. Gegen eine Fraktion, mit der Frieden herrscht, fragt das Spiel vorher nach.
func _launch(from: Galaxy.World, to: Galaxy.World, ships: PackedInt32Array) -> void:
	if g.way(Galaxy.YOU, from.id, to.id).is_empty():
		_toast("Dorthin führt kein Weg durch dein Gebiet", Kit.GOLD)
		Sfx.play("deny", 0.6)
		return
	if to.owner > 0 and to.seen and not g.at_war(Galaxy.YOU, to.owner):
		var o := to.owner
		_ask("Krieg mit %s?" % g.title_of(o), "%s gehört %s, und ihr habt einen Vertrag. Ein Angriff bedeutet Krieg." % [to.title, g.title_of(o)], [
			["Doch nicht", Kit.LINE, _close], ["Krieg erklären", Kit.RED, func() -> void:
				_close()
				g.treat(Galaxy.YOU, o, Galaxy.Pact.WAR)
				_launch(from, to, ships)]], [], Kit.RED)
		return
	if g.send(from, ships, to.id) != null:
		Sfx.play("jump", 0.7)
		Sfx.buzz(20)
		take = PackedInt32Array()
	aim = false
	_sig = ""


func _build(b: int) -> void:
	if world == null:
		return
	var lock := g.build_lock(world, b)
	if g.build(world, b):
		Sfx.play("upgrade", 0.6)
		Sfx.buzz(20)
	else:
		_toast(lock if lock != "" else "Zu wenig Erz", Kit.GOLD)
		Sfx.play("deny", 0.6)


func _raze(b: int) -> void:
	var w := world
	if w == null or w.levels[b] == 0:
		return
	_ask("%s abreißen?" % BUILDS[b][0], "Eine Stufe verschwindet und macht einen Bauplatz frei. Du bekommst ein Drittel vom Erz zurück.", [
		["Doch nicht", Kit.LINE, _close], ["Abreißen", Kit.RED, func() -> void:
			_close()
			if not g.raze(w, b):
				_toast("Die letzte Werft deiner Heimat bleibt stehen", Kit.GOLD)]])


func _order(i: int) -> void:
	if world == null:
		return
	if g.order(world, i):
		Sfx.play("built", 0.5)
	else:
		var lock := g.ship_lock(world, i)
		_toast("Braucht %s hier" % lock if lock.begins_with("Werft") else ("Braucht ein %s in deinem Reich" % lock if lock != "" else "Zu wenig Erz"), Kit.GOLD)
		Sfx.play("deny", 0.6)


func _recall(i: int) -> void:
	if world != null and g.recall(world, i):
		_toast("Bestellung zurückgenommen", Kit.TEXT)


func _less(i: int) -> void:
	if world == null:
		return
	_going()
	take[i] = take[i] - 1 if take[i] > 0 else world.ships[i]


func _none(i: int) -> void:
	if world != null:
		_going()
		take[i] = 0 if take[i] > 0 else world.ships[i]


func _mend() -> void:
	if world == null:
		return
	if g.mend(world):
		Sfx.play("upgrade", 0.6)
	else:
		_toast("Zu wenig Erz", Kit.GOLD)
		Sfx.play("deny", 0.6)
	_sig = ""


func _next_speed() -> void:
	speed = 0 if rush else (speed + 1) % SPEEDS.size()
	rush = false
	run = true


func _open(p: String) -> void:
	page = p
	_sig = ""


## Welche eigenen Flotten dieses System erreichen, die nächsten zuerst: [System, Tage]
func near_fleets(to: Galaxy.World) -> Array:
	var out := []
	for w in g.worlds:
		if w.owner != Galaxy.YOU or w == to or Galaxy.count(w.ships) == 0:
			continue
		var p := g.way(Galaxy.YOU, w.id, to.id)
		if not p.is_empty():
			out.append([w, g.length(w.id, p) / g.pace(Galaxy.YOU)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return out.slice(0, 5)


func _toast(s: String, col := Kit.TEXT, w := -1) -> void:
	_toasts = _toasts.filter(func(t: Array) -> bool: return t[0] != s)
	_toasts.append([s, col, w, 6.0])
	while _toasts.size() > 5:
		_toasts.pop_front()


# ------------------------------------------------------------------ Fenster

func _ask(title: String, text: String, buttons: Array, rows: Array = [], col := Kit.ICE, banner: Texture2D = null) -> void:
	_close()
	box = Dialog.make(title, text, buttons, rows, col)
	box.banner = banner
	_above.add_child(box)


func _close() -> void:
	if box != null:
		box.queue_free()
	box = null
	_sig = ""


func _pause() -> void:
	run = false
	g.save()
	_ask("Galaxis", "Tag %d, %d von %d Systemen für den Sieg. Der Stand ist gespeichert." % [g.day, g.number(0), Galaxy.GOAL], [
		["Weiter", Kit.AMBER, func() -> void:
			_close()
			run = true],
		["Optionen", Kit.LINE, _options],
		["Zum Menü", Kit.LINE, func() -> void: leave.emit()]])


## Alle Einstellungen aus dem Hauptmenü, der Tag steht so lange still.
func _options() -> void:
	if options != null:
		return
	box.hide()
	options = Menu.options(_options_done)
	add_child(options)


func _options_done() -> void:
	if options == null:
		return
	options.queue_free()
	options = null
	if box != null:
		box.show()
	if page == "cheat" and not App.settings.cheats:
		page = ""
	_fit()


## Der Spieler ist in eine Schlacht verwickelt: selbst kämpfen, ausrechnen lassen oder ausweichen.
func _show_clash() -> void:
	var t := g.trip(g.clash.trip)
	if t == null:
		g.done()
		return
	_asked = true
	var w := g.worlds[g.clash.world]
	go(w.pos)
	var attack := t.owner == Galaxy.YOU
	var foe := w.owner if attack else t.owner
	var mine := g.force(0, g.kinds[0], t.ships) if attack else g.defence(w)
	var theirs := g.defence(w) if attack else g.force(t.owner, g.kinds[t.owner], t.ships, t.brood)
	var odds := Galaxy.chance(mine, theirs)
	var ships := t.ships if attack else w.ships
	var rows := [["Deine Flotte", "%s, Stärke %s" % [_ships_text(Galaxy.count(ships)), Kit.num(mine)]],
		[g.title_of(foe), "Stärke %s" % Kit.num(theirs)],
		["Aussicht", _odds(odds)]]
	var kind := Catalog.SWARM if foe == Galaxy.SWARM else (g.kind_of(w) if attack else g.kinds[foe])
	Sfx.play("alarm", 0.7)
	var win := [["Sofort gewinnen", Kit.GOLD, func() -> void:
		_close()
		g.win_clash()
		_after()]] if App.settings.cheats else []
	_ask(w.title, "Du greifst an." if attack else "%s greift dein System an!" % g.title_of(foe), [
		["Rückzug", Kit.LINE, func() -> void:
			_close()
			g.retreat()
			_after()],
		["Ausrechnen", Kit.LINE, func() -> void:
			_close()
			var good := g.auto()
			Sfx.play("win" if good else "lose", 0.7)
			_after()],
		["Selbst kämpfen", Kit.AMBER, func() -> void:
			_close()
			g.save()
			fight.emit(g.battle())]] + win, rows, Kit.ICE if attack else Kit.RED, Stage.FLEETS[kind])


func _after() -> void:
	_asked = false
	g.save()
	_sig = ""


static func _ships_text(n: int) -> String:
	return "keine Schiffe" if n == 0 else ("1 Schiff" if n == 1 else "%d Schiffe" % n)


static func _odds(f: float) -> String:
	for s: Array in [[0.80, "sehr gut"], [0.60, "gut"], [0.42, "ausgeglichen"], [0.22, "schlecht"]]:
		if f > s[0]:
			return s[1]
	return "sehr schlecht"


func _show_end() -> void:
	g.seen_win = true
	run = false
	var good := g.won > 0
	Sfx.play("win" if good else "lose")
	var free := g.number(Galaxy.SWARM) == 0 and g.number(0) < Galaxy.GOAL
	var rows := [["Dauer", "%d Tage" % g.day], ["Deine Systeme", str(g.number(0))], ["Beute", Kit.num(g.plunder)]]
	if g.cheated:
		rows.append(["Cheats", "benutzt"])
	var keys := [["Zum Menü", Kit.LINE if good else Kit.AMBER, func() -> void: leave.emit()]]
	if good:
		keys.append(["Weiterspielen", Kit.AMBER, func() -> void:
			_close()
			run = true])
	_ask("SIEG" if good else "NIEDERLAGE", ("Der Schwarm ist vernichtet und alle sind deine Partner. Die Galaxis hat Frieden." if free else "Die Galaxis gehört dir.") if good else "Dein letztes System ist gefallen.", keys, rows, Kit.GREEN if good else Kit.RED, Stage.FLEETS[g.kinds[0] if good else g.kinds[Galaxy.SWARM]])


# ------------------------------------------------------------------ Ablauf

func _process(dt: float) -> void:
	_clock += dt
	if Desk.on and box == null and page == "":
		var v := Desk.push(get_viewport(), App.settings.edge)
		if v != Vector2.ZERO:
			_glide = Vector2.INF
			cam += v * 900.0 * float(App.settings.pan) / zoom * dt
			_keep()
	if box == null and page == "" and run and not aim:
		var days := minf(dt, 0.1) * (RUSH if rush else float(SPEEDS[speed]))
		while days > 0.0:   # in kleinen Schritten, sonst überspringt der Zeitraffer Ankünfte
			g.step(minf(days, 0.8))
			days -= 0.8
	if App.settings.tips and g.hint < HINTS.size() and g.day >= HINTS[g.hint][0] and box == null and page == "":
		_toast(HINTS[g.hint][1], Kit.ICE)
		_toasts[-1][3] = 11.0
		g.hint += 1
	for n: Array in g.news:
		if n[3] == 2:
			Sfx.play("alarm", 0.5)
		_toast(n[1], [Kit.TEXT, Kit.GREEN, Kit.RED][n[3]], n[2])
	g.news.clear()
	for t: Array in _toasts:
		t[3] -= dt
	_toasts = _toasts.filter(func(t: Array) -> bool: return t[3] > 0.0)
	if trip != null and not g.trips.has(trip):
		select(null)
	if not g.clash.is_empty() and not _asked and box == null:
		page = ""
		_show_clash()
	elif g.won != 0 and not g.seen_win and box == null:
		_show_end()
	_saved += dt
	if _saved > 20.0 and g.clash.is_empty():
		_saved = 0.0
		g.save()
	if _glide != Vector2.INF:
		cam = cam.lerp(_glide, 1.0 - exp(-dt * 5.0))
		_keep()
		if cam.distance_to(_glide) < 4.0:
			_glide = Vector2.INF
	var sig := _state()
	if sig != _sig and not btns.any(func(b: UiButton) -> bool: return b.button_pressed):
		_sig = sig
		_make()
		_color_land()
		_lines.queue_redraw()
	_move()
	_names.queue_redraw()
	_face.queue_redraw()
	for b in btns:
		b.queue_redraw()


## Ändert sich das hier, werden die Tasten neu gelegt.
func _state() -> String:
	var o := PackedByteArray()
	for w in g.worlds:
		o.append(w.owner + 1 + (16 if w.seen else 0))
	return "%s|%d|%d|%d|%s|%s|%s|%d|%s|%s" % [o.hex_encode(), world.id if world != null else -1, trip.id if trip != null else -1, tab, aim, page, k,
		g.offers.size(), "" if world == null else "%s%s%s%s" % [world.state < 0.99, world.ships.size() if world.owner != 0 else Array(world.ships).map(func(n: int) -> bool: return n > 0), world.levels, world.owner], [g.pacts, g.routes.size(), _asked, near_fleets(world).size() if world != null and world.owner != 0 else 0]]


## Planeten, Frachter und Flotten.
func _move() -> void:
	for w in g.worlds:
		var b := _globes[w.id]
		b.visible = w.seen
		if w.seen and Engine.get_process_frames() % 3 == w.id % 3:
			b.turn(_clock * 4.0)
			b.gnaw(0.5 if w.owner == Galaxy.SWARM else 0.0, _clock)
	_land_mat.set_shader_parameter("clock", _clock)
	_glow.begin()
	_ships.begin()
	var small := clampf(0.55 / zoom, 0.55, 1.25)
	for w in g.worlds:
		if not w.seen:
			_glow.put(Atlas.GLOW, w.pos, 0, 44, 44, Color(0.6, 0.75, 1.0, 0.30))
			continue
		var c: Color = Globe.LIGHT[w.sun]
		_glow.put(Atlas.GLOW, w.pos, 0, 210, 210, Color(c, 0.20))
		if w.war > 0.0:
			_glow.put(Atlas.GLOW, w.pos, 0, 150, 150, Color(1.0, 0.35, 0.12, 0.22 + 0.10 * sin(_clock * 5.0 + w.id)))
	for r: Array in g.routes:
		var line: PackedInt32Array = r[2]
		if not (g.worlds[line[0]].seen and g.worlds[line[-1]].seen):
			continue
		var total := g.length(line[0], line.slice(1))
		var many := clampi(int(total / 420.0), 1, 4)
		for i in many:
			var way := fposmod(_clock * 26.0 + i * 2.0 * total / many, total * 2.0)
			var back := way > total
			var at := _along(line, total * 2.0 - way if back else way)
			var rot: float = at[1] + (PI if back else 0.0)
			_ships.sprite(HullBatch.model(Catalog.fleet(g.kinds[r[1] if back else r[0]]).freighter.sprite) + Kit.SKIN[r[1] if back else r[0]], at[0] + Vector2.from_angle(rot + PI / 2) * 6.0, rot, 25.0 * small)
	for t in g.trips:
		if not _shown(t):
			continue
		var p := g.spot(t)
		var to := g.worlds[t.path[0]].pos if not t.path.is_empty() else p + Vector2.RIGHT
		var rot := (to - g.worlds[t.from].pos).angle()
		var u := Vector2.from_angle(rot)
		_glow.put(Atlas.GLOW, p - u * 14.0 * small, 0, 120 * small, 120 * small, Color(Kit.TEAM[t.owner], 0.38))
		var list := _parade(t)
		for i in list.size():
			var off: Vector2 = u * (-30.0 if i > 0 else 0.0) + u.orthogonal() * float([0.0, 21.0, -21.0][i])
			_glow.put(Atlas.TRAIL, p + (off - u * 34.0) * small, rot, 58 * small, 13 * small, Kit.TRAIL[t.owner])
			_ships.sprite(list[i][0], p + off * small, rot, list[i][1] * small)
	_glow.end()
	_ships.end()


## Die drei größten Schiffe einer Flotte als [Bild, Breite].
func _parade(t: Galaxy.Trip) -> Array:
	var fl := Catalog.fleet(g.kinds[t.owner])
	var out := []
	if t.owner == Galaxy.SWARM:
		for i: int in [Swarm.Kind.MOTHER, Swarm.Kind.RIPPER, Swarm.Kind.RIPPER] if t.brood > 5000.0 else [Swarm.Kind.RIPPER, Swarm.Kind.BITER, Swarm.Kind.BITER]:
			out.append([HullBatch.model(fl.ships[i].sprite) + Kit.SKIN[Galaxy.SWARM], 52.0 if i == Swarm.Kind.MOTHER else 34.0])
		return out
	for i in range(t.ships.size() - 1, -1, -1):
		for n in t.ships[i]:
			if out.size() < 3:
				out.append([HullBatch.model(fl.ships[i].sprite) + Kit.SKIN[t.owner], lerpf(24.0, 62.0, clampf(sqrt(fl.ships[i].length / 540.0), 0.0, 1.0))])
	return out


## Sieht der Spieler diese Flotte?
func _shown(t: Galaxy.Trip) -> bool:
	if t.owner == Galaxy.YOU or g.pact(0, t.owner) == Galaxy.Pact.TRADE:
		return true
	return g.in_view(g.worlds[t.from]) or (not t.path.is_empty() and g.in_view(g.worlds[t.path[0]]))


## Ort und Richtung auf einem Handelsweg nach dieser Strecke.
func _along(line: PackedInt32Array, way: float) -> Array:
	for i in line.size() - 1:
		var a := g.worlds[line[i]].pos
		var b := g.worlds[line[i + 1]].pos
		var d := a.distance_to(b)
		if way <= d or i == line.size() - 2:
			return [a.lerp(b, clampf(way / d, 0.0, 1.0)), (b - a).angle()]
		way -= d
	return [g.worlds[line[0]].pos, 0.0]


# ------------------------------------------------------------------ Karte zeichnen

func _draw_lines() -> void:
	for w in g.worlds:
		for n in w.lanes:
			var to := g.worlds[n]
			if n < w.id or not (w.seen or to.seen):
				continue
			var u := (to.pos - w.pos).normalized()
			var a := w.pos + u * 38.0
			var b := to.pos - u * 38.0
			var ours := w.owner == to.owner and w.owner >= 0
			if ours and w.seen and to.seen:
				_lines.draw_line(a, b, Color(Kit.TEAM[w.owner], 0.14), 9.0, true)
				_lines.draw_line(a, b, Color(Kit.TEAM[w.owner], 0.62), 2.2, true)
			else:
				_lines.draw_dashed_line(a, b, Color(0.72, 0.86, 1.0, 0.50 if w.seen and to.seen else 0.24), 2.4, 10.0)
	for r: Array in g.routes:
		var line: PackedInt32Array = r[2]
		if g.worlds[line[0]].seen and g.worlds[line[-1]].seen:
			for i in line.size() - 1:
				var a := g.worlds[line[i]].pos
				var b := g.worlds[line[i + 1]].pos
				var u := (b - a).normalized()
				_lines.draw_dashed_line(a + u * 38.0, b - u * 38.0, Color(Kit.GOLD, 0.55), 2.4, 16.0)


func _draw_names() -> void:
	var s := _names.get_viewport_rect().size
	var on := _names
	var fs := int(17 * k)
	if aim and (world != null or trip != null):   # erreichbare Ziele leuchten
		var from := world.id if world != null else trip.from
		for w in g.worlds:
			if w.id != from and not g.way(Galaxy.YOU, from, w.id).is_empty():
				on.draw_arc(to_screen(w.pos), 40.0 * zoom + 8.0 + 3.0 * sin(_clock * 5.0), 0, TAU, 40, Color(Kit.ICE if w.owner == 0 or not w.seen else Kit.AMBER, 0.85), 2.5, true)
	if trip != null:
		var line := PackedVector2Array([to_screen(g.spot(trip))])
		for n in trip.path:
			line.append(to_screen(g.worlds[n].pos))
		if line.size() > 1:
			on.draw_polyline(line, Color(Kit.ICE, 0.8), 3.0, true)
		on.draw_arc(line[0], 34.0 * k, 0, TAU, 40, Kit.ICE, 2.5, true)
	for w in g.worlds:
		var p := to_screen(w.pos)
		if not Rect2(-90, -90, s.x + 180, s.y + 180).has_point(p):
			continue
		if not w.seen:
			on.draw_circle(p, 3.0 * k, Color(0.8, 0.9, 1.0, 0.7))
			continue
		var r := _globes[w.id].size.x / _globes[w.id].span * 0.5 * zoom
		var col := Kit.team_color(w.owner)
		if w == world:
			on.draw_arc(p, r + 13.0 * k, _clock * 0.7, _clock * 0.7 + TAU * 0.80, 48, Kit.TEXT, 3.0 * k, true)
		if w.owner >= 0:
			on.draw_arc(p, r + 6.0 * k, 0, TAU, 48, Color(col, 0.75), 2.0 * k, true)
			if w.state < 0.97:
				on.draw_arc(p, r + 6.0 * k, -PI / 2, -PI / 2 + TAU * (1.0 - w.state), 32, Kit.RED, 3.0 * k, true)
		var y := p.y + r + 25.0 * k
		if w.home >= 0:
			Kit.icon(on, Atlas.IC_CROWN, Vector2(p.x - Kit.text_w(w.title, fs, Kit.BOLD) * 0.5 - 12.0 * k, y - 6 * k), 17.0 * k, Kit.GOLD)
		on.draw_string_outline(Kit.BOLD, Vector2(p.x - Kit.text_w(w.title, fs, Kit.BOLD) * 0.5, y), w.title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0.01, 0.03, 0.85))
		Kit.text(on, w.title, Vector2(p.x, y), fs, Kit.TEXT if w.owner < 0 else col.lightened(0.35), 1, Kit.BOLD)
		if not g.in_view(w):
			continue
		var n := Galaxy.count(w.ships) if zoom > 0.36 or w == world else 0
		if w.owner == Galaxy.SWARM:
			_tag(p + Vector2(0, r + 34.0 * k), Kit.num(w.brood), col, Atlas.IC_CAP)
		elif n > 0 and (w.owner >= 0 or zoom > 0.55):
			_tag(p + Vector2(0, r + 34.0 * k), str(n), col, Atlas.IC_SHIP)
		if w.owner == 0 and (w.job >= 0 or not w.yard.is_empty()):
			var f := 1.0 - w.job_left / Galaxy.DAYS[w.levels[w.job]] if w.job >= 0 else 1.0 - w.yard_left / maxf(0.1, g.ship_days(w, w.yard[0]))
			Kit.meter(on, Rect2(p.x - 20 * k, p.y - r - 16 * k, 40 * k, 4 * k), f, Kit.GREEN)
	for t in g.trips:
		if not _shown(t):
			continue
		var p := to_screen(g.spot(t))
		_tag(p + Vector2(0, 24 * k), Kit.num(t.brood) if t.owner == Galaxy.SWARM else str(Galaxy.count(t.ships)), Kit.TEAM[t.owner], Atlas.IC_JUMP)
		if t.owner != 0 and not t.path.is_empty() and g.worlds[t.path[0]].owner == 0 and g.at_war(0, t.owner):
			on.draw_arc(to_screen(g.worlds[t.path[0]].pos), 46.0 * zoom + 14.0 * k + 5.0 * sin(_clock * 6.0), 0, TAU, 40, Color(Kit.RED, 0.9), 3.0 * k, true)


## Kleines Schild mit Zeichen und Zahl.
func _tag(p: Vector2, s: String, col: Color, pic: int) -> void:
	var fs := int(15 * k)
	var w := Kit.text_w(s, fs, Kit.BOLD) + 27.0 * k
	var r := Rect2(p.x - w * 0.5, p.y, w, 21.0 * k)
	_names.draw_rect(r, Color(0.01, 0.025, 0.04, 0.78))
	_names.draw_rect(Rect2(r.position, Vector2(r.size.x, 1.5 * k)), Color(col, 0.9))
	Kit.icon(_names, pic, r.position + Vector2(11, 11) * k, 15.0 * k, col)
	Kit.text(_names, s, r.position + Vector2(20, 16) * k, fs, Kit.TEXT, 0, Kit.BOLD)


# ------------------------------------------------------------------ Tasten

func _btn(text: String, r: Rect2, f: Callable, col := Kit.ICE, icon := -1) -> UiButton:
	var b := UiButton.new(text, icon, f)
	b.accent = col
	b.position = r.position
	b.size = r.size
	btns.append(b)
	_hud.add_child(b)
	return b


func _low() -> float:
	return room().y - _m.w - 4.0


## Platte links unten: was gewählt ist.
func _info() -> Rect2:
	return Rect2(_m.x, _low() - 158.0, 252.0, 158.0)


func _top() -> Rect2:
	return Rect2((room().x - 520.0) * 0.5, _m.y, 520.0, 50.0)


func _panel() -> Rect2:
	var s := room()
	var w := minf(s.x - _m.x - _m.z - 20.0, 1080.0)
	return Rect2((s.x - w) * 0.5, _m.y + 62.0, w, _low() - _m.y - 72.0)


func _plates() -> Array[Rect2]:
	var out: Array[Rect2] = [_top()]
	if world != null or trip != null:
		out.append(_info())
	return out


func _make() -> void:
	for b in btns:
		b.queue_free()
	btns.clear()
	cards.clear()
	var s := room()
	_btn("", Rect2(_m.x, _m.y, 54, 50), _pause, Kit.LINE, Atlas.IC_GEAR)
	var tech := _btn("Forschung", Rect2(_m.x + 60, _m.y, 138, 50), func() -> void: _open("" if page == "tech" else "tech"), Kit.ICE, Atlas.IC_ENERGY)
	tech.active = page == "tech"
	var pact := _btn("Fraktionen", Rect2(_m.x + 204, _m.y, 142, 50), func() -> void: _open("" if page == "pact" else "pact"), Kit.AMBER if not g.offers.is_empty() else Kit.ICE, Atlas.IC_FLAG)
	pact.active = page == "pact"
	pact.lamp = not g.offers.is_empty() and page != "pact"
	_btn("", Rect2(s.x - _m.z - 54, _m.y, 54, 50), func() -> void: run = not run, Kit.LINE).painter = func(b: UiButton, r: Rect2, down: bool) -> void:
		Kit.key(b, r, down, not run, Kit.AMBER)
		if run:
			Kit.icon(b, Atlas.IC_PAUSE, r.get_center(), 26, Kit.TEXT)
		else:
			b.draw_colored_polygon(PackedVector2Array([Vector2(20, 14), Vector2(38, 25), Vector2(20, 36)]), Kit.TEXT)
	_btn("", Rect2(s.x - _m.z - 114, _m.y, 54, 50), func() -> void:
		_next_speed(), Kit.LINE).painter = func(b: UiButton, r: Rect2, down: bool) -> void:
			Kit.key(b, r, down, rush, Kit.GOLD if rush else Kit.LINE)
			Kit.text(b, "%d×" % (RUSH if rush else SPEEDS[speed]), Vector2(27, 32), 20, Kit.TEXT, 1, Kit.BOLD)
	if App.settings.cheats:
		_btn("", Rect2(s.x - _m.z - 174, _m.y, 54, 50), func() -> void: _open("" if page == "cheat" else "cheat"), Kit.GOLD).painter = func(b: UiButton, r: Rect2, down: bool) -> void:
			Kit.key(b, r, down, page == "cheat" or not g.cheats.is_empty(), Kit.GOLD)
			Kit.icon(b, Atlas.IC_STAR, r.get_center(), 24, Kit.GOLD)
	match page:
		"cheat":
			_make_cheats()
			return
		"tech":
			_make_tech()
			return
		"pact":
			_make_pact()
			return
	if trip != null:
		var y := _low() - 54.0
		var x := _info().end.x + 10.0
		_btn("Ziel antippen" if aim else "Umleiten", Rect2(x, y, 190, 54), _aim, Kit.AMBER).lamp = not aim
		_btn("Umkehren", Rect2(x + 200, y, 150, 54), func() -> void:
			if trip != null:
				g.turn(trip, trip.home)
			_sig = "", Kit.LINE)
	elif world != null and world.seen:
		if world.owner == Galaxy.YOU:
			_make_own()
		else:
			_make_foreign()


func _make_own() -> void:
	var s := room()
	var low := _low()
	var x := _info().end.x + 10.0
	var right := s.x - _m.z
	var y := low - 158.0
	var tx := x
	for i in TABS.size():
		var w := Kit.text_w(TABS[i][0], 17, Kit.BOLD) + 52.0
		_btn(TABS[i][0], Rect2(tx, y, w, 46), func() -> void:
			tab = i
			_sig = "", Kit.ICE, TABS[i][1]).painter = _paint_tab.bind(i)
		tx += w + 6
	var n := Galaxy.count(world.ships)
	if n > 0:
		var go_ := _btn("Ziel antippen" if aim else "Flotte schicken", Rect2(right - 196, y, 196, 46), _aim, Kit.AMBER, Atlas.IC_JUMP)
		go_.lamp = not aim
		go_.active = aim
	if world.state < 0.99:
		_btn("", Rect2(right - (196 + 8 if n > 0 else 0) - 158, y, 158, 46), _mend, Kit.GREEN).painter = func(b: UiButton, r: Rect2, down: bool) -> void:
			if world == null:
				return
			Kit.key(b, r, down, false, Kit.GREEN)
			Kit.text(b, "Reparieren", Vector2(12, 29), 16, Kit.TEXT, 0, Kit.BOLD)
			Kit.price(b, Vector2(r.size.x - 9, 29), g.mend_cost(world), 15, g.ore[0] >= g.mend_cost(world))
	var deck: Array = []   # [Bemalung, Druck, langer Druck]
	match tab:
		0:
			for i in 5:
				deck.append([_paint_build.bind(i), _build.bind(i), _raze.bind(i)])
			deck.append([_paint_auto, func() -> void:
				g.auto_build = not g.auto_build
				_toast("Deine Systeme bauen sich jetzt von selbst aus" if g.auto_build else "Auto-Bau aus", Kit.ICE), func() -> void: pass])
		1, 2:
			for i in range(0, 7) if tab == 1 else range(7, Catalog.SHIPS.size()):
				deck.append([_paint_order.bind(i), _order.bind(i), _recall.bind(i)])
		3:
			for i in world.ships.size():
				if world.ships[i] > 0:
					deck.append([_paint_take.bind(i), _less.bind(i), _none.bind(i)])
			if g.worlds.any(func(w: Galaxy.World) -> bool: return w.owner == 0 and w != world and Galaxy.count(w.ships) > 0):
				deck.append([_paint_gather, _gather, func() -> void: pass])
	var gap := 6.0
	var w := minf((right - x - gap * (deck.size() - 1)) / maxi(1, deck.size()), 178.0)
	for i in deck.size():
		var b := _btn("", Rect2(x + i * (w + gap), low - 106.0, w, 106.0), deck[i][1])
		b.painter = deck[i][0]
		b.held.connect(deck[i][2])
		cards.append(b)


## Fremdes System: Womit könnte man es holen?
func _make_foreign() -> void:
	if world.owner > 0 and world.owner < Galaxy.SWARM and not g.at_war(0, world.owner):
		_btn("Diplomatie", Rect2(_info().end.x + 10.0, _low() - 54.0, 170, 54), _open.bind("pact"), Kit.ICE, Atlas.IC_FLAG)
		return
	var x := _info().end.x + 10.0
	var list := near_fleets(world)
	var gap := 6.0
	var w := minf((room().x - _m.z - x - gap * 4) / 5.0, 190.0)
	for i in list.size():
		var from: Galaxy.World = list[i][0]
		var b := _btn("", Rect2(x + i * (w + gap), _low() - 106.0, w, 106.0), func() -> void:
			if world != null and from.owner == 0:
				_launch(from, world, from.ships.duplicate()), Kit.AMBER)
		b.painter = _paint_from.bind(from, list[i][1])
		cards.append(b)


func _make_tech() -> void:
	var p := _panel()
	_btn("Schließen", Rect2(p.end.x - 146, p.position.y + 12, 130, 46), _open.bind(""), Kit.LINE)
	var h := minf((p.size.y - 88.0) / 4.0, 100.0)
	for i in 4:
		_btn("", Rect2(p.position.x + 16, p.position.y + 74 + i * h, p.size.x - 32, h - 8), func() -> void:
			if g.research(0, i):
				Sfx.play("upgrade", 0.6)
			else:
				_toast("Dafür brauchst du ein Labor" if g.lab_power(0) <= 0.0 else ("Es läuft schon eine Forschung" if g.study[0] >= 0 else ("Höchste Stufe erreicht" if g.techs[0][i] >= Galaxy.TECH_TOP else "Zu wenig Erz")), Kit.GOLD)
				Sfx.play("deny", 0.6)).painter = _paint_tech.bind(i)


## Testmenü der Sternkarte, das im Gefecht steht in Cheats.
func _make_cheats() -> void:
	var p := _panel()
	_btn("Schließen", Rect2(p.end.x - 146, p.position.y + 12, 130, 46), _open.bind(""), Kit.LINE)
	var here := world if world != null and world.seen else null
	var rows := [   # [Text, Wirkung, leuchtet, geht]
		["Erz ohne Ende", g.cheat.bind("erz"), g.cheats.has("erz"), true],
		["Sofort fertig", g.cheat.bind("bau"), g.cheats.has("bau"), true],
		["Alles sehen", g.cheat.bind("sicht"), g.cheats.has("sicht"), true],
		["Zeitraffer 40×", func() -> void:
			g.cheated = true
			rush = not rush
			run = true, rush, true],
		["Alles erforscht", g.learn_all, false, true],
		["%s gehört mir" % (here.title if here != null else "System"), func() -> void: g.grab(here), false, here != null and here.owner != Galaxy.YOU],
		["Große Flotte hierher", func() -> void: g.gift_fleet(here), false, here != null and here.owner == Galaxy.YOU]]
	for o in [1, 2]:
		if g.number(o) > 0:
			for to in [Galaxy.Pact.TRADE, Galaxy.Pact.PEACE, Galaxy.Pact.WAR]:
				rows.append(["%s: %s" % [g.title_of(o), PACTS_SHORT[to]], func() -> void:
					g.cheated = true
					g.met[o] = 1
					g.treat(0, o, to), g.pact(0, o) == to, g.pact(0, o) != to])
	var w := (p.size.x - 32.0 - 24.0) / 4.0
	var at := 0
	for e: Array in rows:
		if at == 7:   # Die Fraktionen beginnen in einer neuen Zeile, je drei nebeneinander.
			at = 8
		elif at == 11:
			at = 12
		var b := _btn(e[0], Rect2(p.position.x + 16 + (at % 4) * (w + 8), p.position.y + 78 + (at / 4) * 66, w, 58), func() -> void:
			if not e[3]:
				Sfx.play("deny", 0.6)
				return
			Sfx.buzz(15)
			(e[1] as Callable).call()
			_sig = "", Kit.GREEN if at < 4 else Kit.GOLD)
		b.active = e[2]
		b.disabled = not e[3]
		at += 1


func _make_pact() -> void:
	var p := _panel()
	_btn("Schließen", Rect2(p.end.x - 146, p.position.y + 12, 130, 46), _open.bind(""), Kit.LINE)
	for o in [1, 2]:
		if g.met[o] == 0 or g.number(o) == 0:
			continue
		var r := _pact_box(o)
		var y := r.end.y - 60.0
		var w := (r.size.x - 32.0 - 16.0) / 3.0
		var offer := g.offers.filter(func(a: Array) -> bool: return a[0] == o)
		if not offer.is_empty():
			_btn("%s annehmen" % PACTS[offer[0][1]], Rect2(r.position.x + 16, y - 58, r.size.x - 32, 52), func() -> void:
				g.treat(0, o, offer[0][1])
				_sig = "", Kit.GREEN).lamp = true
		var now := g.pact(0, o)
		var next := now + 1
		if next <= Galaxy.Pact.TRADE:
			_btn("Frieden" if next == Galaxy.Pact.PEACE else "Handel", Rect2(r.position.x + 16, y, w, 48), _propose.bind(o, next), Kit.GREEN)
		if now != Galaxy.Pact.WAR:
			_btn("Krieg", Rect2(r.position.x + 24 + w, y, w, 48), func() -> void:
				_ask("Krieg mit %s?" % g.title_of(o), "Ihre Flotten dürfen dann in dein Gebiet, und der Handel mit ihnen endet.", [["Doch nicht", Kit.LINE, _close], ["Krieg erklären", Kit.RED, func() -> void:
					_close()
					g.treat(0, o, Galaxy.Pact.WAR)]], [], Kit.RED), Kit.RED)
		_btn("", Rect2(r.position.x + 32 + 2 * w, y, w, 48), func() -> void:
			if g.gift(o, 1000.0):
				Sfx.play("built", 0.6)
			else:
				_toast("Zu wenig Erz", Kit.GOLD)
				Sfx.play("deny", 0.6), Kit.GOLD).painter = func(b: UiButton, r2: Rect2, down: bool) -> void:
					Kit.key(b, r2, down, false, Kit.GOLD, g.ore[0] < 1000.0)
					Kit.text(b, "Geschenk", Vector2(12, 30), 17, Kit.TEXT, 0, Kit.BOLD)
					Kit.price(b, Vector2(r2.size.x - 9, 30), 1000.0, 15, g.ore[0] >= 1000.0)


func _propose(o: int, p: int) -> void:
	var no := g.refuses(o, p)
	if no == "":
		g.treat(0, o, p)
		Sfx.play("point", 0.7)
	else:
		_toast(no, Kit.GOLD)
		Sfx.play("deny", 0.6)
	_sig = ""


func _pact_box(o: int) -> Rect2:
	var p := _panel()
	var w := (p.size.x - 48.0) * 0.5
	return Rect2(p.position.x + 16 + (o - 1) * (w + 16), p.position.y + 72, w, p.size.y - 88.0)


# ------------------------------------------------------------------ Bemalung

func _paint_tab(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var on := tab == i
	Kit.key(b, r, down, on, Kit.ICE if on else Kit.LINE)
	Kit.icon(b, b.icon_idx, Vector2(20, r.size.y * 0.5), 23, Color.WHITE if on else Kit.ICE)
	Kit.text(b, b.caption, Vector2(36, r.size.y * 0.5 + 6), 17, Kit.TEXT if on else Color(Kit.TEXT, 0.82), 0, Kit.BOLD)
	if world == null:
		return
	if i == 3 and Galaxy.count(world.ships) > 0:
		Kit.badge(b, Vector2(r.size.x - 9, 8), str(Galaxy.count(world.ships)), Kit.ICE, 14)
	if (i == 1 or i == 2) and Array(world.yard).any(func(x: int) -> bool: return (x < 7) == (i == 1)):
		Kit.meter(b, Rect2(9, r.size.y - 7, r.size.x - 26, 3), 1.0 - world.yard_left / maxf(0.1, g.ship_days(world, world.yard[0])), Kit.GREEN)


func _paint_build(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var w := world
	if w == null or w.owner != 0:
		return
	var busy := w.job == i
	var lock := g.build_lock(w, i)
	var c := g.build_cost(w, i)
	Kit.key(b, r, down, busy, Kit.GREEN if busy else Kit.ICE, lock != "" and not busy)
	Kit.icon(b, BUILDS[i][1], Vector2(23, 23), 27, Kit.ICE if lock == "" or busy else Kit.DIM)
	Kit.text(b, _short(BUILDS[i][0], r.size.x - 50, 17), Vector2(43, 22), 17, Kit.TEXT, 0, Kit.BOLD)
	for n in Galaxy.TOP:
		b.draw_rect(Rect2(43 + n * 19, 30, 16, 5), Kit.ICE if n < w.levels[i] else Color(1, 1, 1, 0.16))
	if Galaxy.TALENT.get(w.look, -1) == i:   # Hier lohnt es sich besonders.
		Kit.icon(b, Atlas.IC_STAR, Vector2(r.size.x - 17, 38), 16, Kit.GOLD)
	Kit.text(b, _short(_effect(w, i), r.size.x - 22, 15, Kit.FONT), Vector2(12, 62), 15, Kit.DIM)
	if busy:
		Kit.meter(b, Rect2(12, r.size.y - 16, r.size.x - 30, 5), 1.0 - w.job_left / Galaxy.DAYS[w.levels[i]], Kit.GREEN)
	elif w.levels[i] >= Galaxy.TOP:
		Kit.text(b, "voll ausgebaut", Vector2(r.size.x - 13, r.size.y - 11), 14, Kit.GREEN, 2)
	elif w.used() >= w.slots:
		Kit.text(b, "kein Platz", Vector2(r.size.x - 13, r.size.y - 11), 15, Kit.GOLD, 2)
	else:
		Kit.price(b, Vector2(r.size.x - 13, r.size.y - 11), c, 18, g.ore[0] >= c)


func _paint_auto(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, g.auto_build, Kit.GREEN if g.auto_build else Kit.LINE)
	Kit.text(b, "Auto-Bau", Vector2(12, 24), 17, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(b, _short("baut überall aus", r.size.x - 22, 15, Kit.FONT), Vector2(12, 46), 15, Kit.DIM)
	Kit.toggle(b, Vector2(r.size.x * 0.5, r.size.y - 26), g.auto_build)


func _gather() -> void:
	if world != null and g.gather(world) > 0:
		_toast("Alle Schiffe fliegen nach %s" % world.title, Kit.ICE)
		Sfx.play("jump", 0.7)


func _paint_gather(b: UiButton, r: Rect2, down: bool) -> void:
	Kit.key(b, r, down, false, Kit.ICE)
	Kit.icon(b, Atlas.IC_HOME, Vector2(r.size.x * 0.5, 50), 34, Kit.ICE)
	Kit.text(b, _short("Alle hierher", r.size.x - 18, 15), Vector2(10, 19), 15, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(b, _short("sammelt Schiffe", r.size.x - 18, 14, Kit.FONT), Vector2(10, r.size.y - 11), 14, Kit.DIM)


func _effect(w: Galaxy.World, i: int) -> String:
	var l := w.levels[i]
	match i:
		Galaxy.Build.MINE:
			return "+%d Erz am Tag" % roundi(g.yield_of(w))
		Galaxy.Build.YARD:
			return ["baut Schiffe", "bis Zerstörer", "bis Träger", "baut alles"][l]
		Galaxy.Build.FORT:
			return ["wehrt Angriffe ab", "Stärke +1 500", "Stärke +4 200", "Stärke +9 000"][l]
		Galaxy.Build.PORT:
			var s := 0.0
			for r: Array in g.routes:
				if r[2][0] == w.id or r[2][-1] == w.id:
					s += r[3]
			return "+%d durch Handel" % roundi(s) if s > 0.0 else ("sucht zweiten Hafen" if l > 0 else "eröffnet Handel")
	return "forscht" if l > 0 else "schaltet Forschung frei"


func _paint_order(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var w := world
	if w == null or w.owner != 0:
		return
	var d := Catalog.fleet(g.kinds[0]).ships[i]
	var lock := g.ship_lock(w, i)
	var ok := lock == "" and g.ore[0] >= d.cost
	Kit.key(b, r, down, false, Kit.ICE, not ok)
	Portraits.draw(b, d.sprite, Vector2(r.size.x * 0.5, 50), (r.size.x - 8) * lerpf(0.5, 0.95, clampf(sqrt(d.length / 290.0), 0.0, 1.0)), 56, Color.WHITE if ok else (Color(0.66, 0.72, 0.78, 0.85) if lock == "" else Color(0.46, 0.53, 0.60, 0.5)))
	Kit.text(b, _short(d.title, r.size.x - 18, 15), Vector2(10, 19), 15, Color(Kit.TEXT, 1.0 if lock == "" else 0.5), 0, Kit.BOLD)
	if lock != "":
		Kit.icon(b, Atlas.IC_LOCK, Vector2(17, r.size.y - 16), 15, Kit.GOLD)
		Kit.text(b, lock, Vector2(28, r.size.y - 11), 15, Kit.GOLD, 0, Kit.BOLD)
		return
	Kit.price(b, Vector2(r.size.x - 12, r.size.y - 11), d.cost, 17, g.ore[0] >= d.cost)
	var n := w.yard.count(i)
	if n > 0:
		if w.yard[0] == i:
			Kit.meter(b, Rect2(10, r.size.y - 15, r.size.x - 78, 4), 1.0 - w.yard_left / maxf(0.1, g.ship_days(w, i)), Kit.GREEN)
		Kit.badge(b, Vector2(r.size.x - 15, 38), str(n), Kit.GREEN, 15)


func _paint_take(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	if world == null or world.owner != 0:
		return
	var d := Catalog.fleet(g.kinds[0]).ships[i]
	var n := _going()[i]
	Kit.key(b, r, down, n > 0, Kit.GREEN)
	Portraits.draw(b, d.sprite, Vector2(r.size.x * 0.5, 50), (r.size.x - 8) * lerpf(0.5, 0.95, clampf(sqrt(d.length / 290.0), 0.0, 1.0)), 56, Color.WHITE if n > 0 else Color(0.5, 0.56, 0.62, 0.6))
	Kit.text(b, _short(d.title, r.size.x - 18, 15), Vector2(10, 19), 15, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(b, "%d" % n, Vector2(12, r.size.y - 11), 21, Kit.TEXT if n > 0 else Kit.DIM, 0, Kit.BOLD)
	Kit.text(b, "von %d" % world.ships[i], Vector2(16 + Kit.text_w(str(n), 21, Kit.BOLD), r.size.y - 11), 15, Kit.DIM)


func _paint_from(b: UiButton, r: Rect2, down: bool, from: Galaxy.World, days: float) -> void:
	if world == null:
		return
	var a := g.force(0, g.kinds[0], from.ships)
	var odds := Galaxy.chance(a, g.defence(world)) if g.in_view(world) else -1.0
	var col := Kit.LINE if odds < 0.0 else (Kit.GREEN if odds > 0.6 else (Kit.GOLD if odds > 0.42 else Kit.RED))
	Kit.key(b, r, down, false, Kit.AMBER)
	Kit.text(b, "Angriff von", Vector2(12, 21), 14, Kit.DIM)
	Kit.text(b, _short(from.title, r.size.x - 22, 18), Vector2(12, 42), 18, Kit.TEXT, 0, Kit.BOLD)
	Kit.icon(b, Atlas.IC_SHIP, Vector2(20, 61), 17, Kit.ICE)
	Kit.text(b, "%d" % Galaxy.count(from.ships), Vector2(33, 67), 16, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(b, "%d Tage" % ceili(days), Vector2(r.size.x - 12, 67), 15, Kit.DIM, 2)
	if odds >= 0.0:
		Kit.text(b, _short("Aussicht " + _odds(odds), r.size.x - 20, 15), Vector2(12, r.size.y - 13), 15, col, 0, Kit.BOLD)


func _paint_tech(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	var l: int = g.techs[0][i]
	var busy := g.study[0] == i
	var full := l >= Galaxy.TECH_TOP
	var c := g.tech_cost(0, i)
	var ok := not full and g.study[0] < 0 and g.lab_power(0) > 0.0 and g.ore[0] >= c
	var mid := r.size.y * 0.5
	Kit.key(b, r, down, busy, Kit.GREEN if busy else Kit.ICE, not ok and not busy)
	Kit.icon(b, TECHS[i][1], Vector2(38, mid), 38, Kit.ICE if ok or busy or l > 0 else Kit.DIM)
	Kit.text(b, TECHS[i][0], Vector2(74, mid - 5), 23, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(b, "%s +%d %%" % [TECHS[i][2], l * TECHS[i][3]] + ("" if full else ", danach +%d %%" % ((l + 1) * TECHS[i][3])), Vector2(74, mid + 19), 17, Kit.DIM)
	var x := r.size.x * 0.56
	for n in Galaxy.TECH_TOP:
		b.draw_rect(Rect2(x + n * 34, mid - 5, 29, 9), Kit.ICE if n < l else Color(1, 1, 1, 0.15))
	if busy:
		Kit.meter(b, Rect2(x, mid + 14, 200, 5), 1.0 - g.study_left[0] / (Galaxy.TECH_DAYS * (1.0 + 0.5 * l)), Kit.GREEN)
		Kit.text(b, "läuft", Vector2(r.size.x - 22, mid + 7), 19, Kit.GREEN, 2, Kit.BOLD)
	elif full:
		Kit.text(b, "fertig", Vector2(r.size.x - 22, mid + 7), 19, Kit.GREEN, 2, Kit.BOLD)
	else:
		Kit.price(b, Vector2(r.size.x - 22, mid + 7), c, 21, g.ore[0] >= c)


static func _short(s: String, w: float, fs: int, font := Kit.BOLD) -> String:
	if Kit.text_w(s, fs, font) <= w:
		return s
	var n := s.length() - 1
	while n > 3 and Kit.text_w(s.left(n) + ".", fs, font) > w:
		n -= 1
	return s.left(n) + "."


func _draw_face() -> void:
	var on := _face
	var top := _top()
	Kit.glass(on, top, Kit.ICE)
	Kit.icon(on, Atlas.IC_ORE, top.position + Vector2(24, 25), 26)
	var net := g.net(0)
	Kit.text(on, Kit.num(g.ore[0]), top.position + Vector2(42, 33), 24, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(on, "%s%s am Tag" % ["+" if net >= 0 else "", Kit.num(net)], top.position + Vector2(148, 32), 17, Kit.GREEN if net >= 0 else Kit.RED, 0, Kit.BOLD)
	Kit.icon(on, Atlas.IC_PLANET, top.position + Vector2(292, 25), 24, Kit.ICE)
	Kit.text(on, "%d" % g.number(0), top.position + Vector2(309, 33), 22, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(on, "von %d" % Galaxy.GOAL, top.position + Vector2(314 + Kit.text_w(str(g.number(0)), 22, Kit.BOLD), 32), 16, Kit.DIM)
	Kit.text(on, "Tag %d" % g.day, Vector2(top.end.x - 16, top.position.y + 32), 19, Kit.TEXT if run else Kit.AMBER, 2, Kit.BOLD)
	_draw_toasts()
	if page != "":
		on.draw_rect(Rect2(-10, _m.y + 56, room().x + 20, room().y), Color(0, 0.01, 0.02, 0.55))
		var p := _panel()
		Kit.plate(on, p, Kit.GLASS)
		Kit.plate(on, p, Kit.GLASS)
		Kit.text(on, {"tech": "Forschung", "pact": "Fraktionen", "cheat": "Cheats"}[page], p.position + Vector2(22, 46), 38, Kit.TEXT, 0, Kit.TITLE)
		if page == "tech":
			var lab := g.lab_power(0)
			Kit.text(on, "Mehr Labore forschen schneller. Labor auf Stufe 1 bis 3 schaltet auch die Forschungsschiffe frei." if lab > 0.0 else "Bau in einem deiner Systeme ein Labor, dann kann es losgehen.", p.position + Vector2(212, 42), 16, Kit.DIM if lab > 0.0 else Kit.GOLD)
		elif page == "cheat":
			Kit.text(on, "Nur zum Testen. %s" % ("Gewählt: %s" % world.title if world != null and world.seen else "Wähl vorher ein System, dann kannst du es dir nehmen."), p.position + Vector2(160, 42), 16, Kit.DIM)
		else:
			_draw_pacts()
		return
	if world != null:
		_draw_world()
	elif trip != null:
		_draw_trip()


func _draw_toasts() -> void:
	_spots.clear()
	var y := _m.y + 74.0
	for t: Array in _toasts:
		var a := clampf(t[3], 0.0, 1.0)
		var w := minf(Kit.text_w(t[0], 17) + 34, room().x * 0.6)
		var r := Rect2(_m.x, y, w, 34)
		if page != "":
			r.position = Vector2((room().x - w) * 0.5, _low() - 40.0 - (y - _m.y - 74.0))
		Kit.glass(_face, r, t[1], a)
		Kit.text(_face, t[0], r.position + Vector2(16, 23), 17, Color(t[1] if t[1] != Kit.TEXT else Kit.TEXT, a))
		_spots.append([r, t[2]])
		y += 39.0


func _draw_world() -> void:
	var w := world
	var r := _info()
	var on := _face
	var col := Kit.team_color(w.owner)
	if not w.seen:
		Kit.glass(on, r, Kit.LINE)
		Kit.text(on, "Unerforscht", r.position + Vector2(16, 40), 30, Kit.TEXT, 0, Kit.TITLE)
		Kit.paragraph(on, "Hol dir ein System gleich nebenan, dann siehst du, was hier ist.", Rect2(r.position + Vector2(16, 54), r.size - Vector2(30, 60)), 17, Kit.DIM)
		return
	Kit.glass(on, r, col)
	Kit.text(on, w.title, r.position + Vector2(16, 36), 31, Kit.TEXT, 0, Kit.TITLE, r.size.x - 30)
	Kit.text(on, ("Deine Heimat" if w.home == 0 else "Dein System") if w.owner == 0 else g.title_of(w.owner), r.position + Vector2(16, 58), 17, col.lightened(0.25), 0, Kit.BOLD)
	var x := r.position.x + 16
	var y := r.position.y + 84
	var rows := []   # [Beschriftung, Wert, Farbe]
	if w.owner == 0:
		rows = [["Erz am Tag", "+%d" % roundi(g.yield_of(w)), Kit.GREEN], ["Bauplätze", "%d von %d" % [w.used(), w.slots], Kit.TEXT if w.used() < w.slots else Kit.GOLD],
			["Stärke", Kit.num(g.defence(w)), Kit.TEXT]]
	elif g.in_view(w):
		rows = [["Stärke", Kit.num(g.defence(w)), Kit.TEXT], ["Schiffe", "Brut" if w.owner == Galaxy.SWARM else str(Galaxy.count(w.ships)), Kit.TEXT],
			["Festung", "Stufe %d" % w.levels[Galaxy.Build.FORT] if w.levels[Galaxy.Build.FORT] > 0 else "keine", Kit.TEXT]]
	else:
		rows = [["Stärke", "unbekannt", Kit.DIM]]
	for e: Array in rows:
		Kit.text(on, e[0], Vector2(x, y), 16, Kit.DIM)
		Kit.text(on, e[1], Vector2(r.end.x - 14, y), 16, e[2], 2, Kit.BOLD)
		y += 22
	Kit.meter(on, Rect2(x, r.end.y - 13, r.size.x - 34, 5), w.state, Kit.health(w.state))
	if w.owner == 0 and not aim:
		return
	var hint := ""
	if aim:
		hint = "Tippe auf das Ziel. Goldene Kreise sind Angriffe"
	elif w.owner == Galaxy.SWARM or w.owner == Galaxy.FREE or g.at_war(0, w.owner):
		hint = "Tippe auf eine Flotte, sie greift dann an" if not near_fleets(w).is_empty() else "Keine deiner Flotten kommt hierher. Nimm zuerst ein System daneben"
	else:
		hint = "%s mit %s" % [PACTS[g.pact(0, w.owner)], g.title_of(w.owner)]
	var hw := Kit.text_w(hint, 17) + 30
	var at := Rect2(r.end.x + 10, r.position.y + (6 if not aim else -48), hw, 36)
	Kit.glass(on, at, Kit.ICE)
	Kit.text(on, hint, at.position + Vector2(15, 24), 17, Kit.TEXT)


func _draw_trip() -> void:
	var r := _info()
	var on := _face
	Kit.glass(on, r, Kit.ICE)
	Kit.text(on, "Flotte", r.position + Vector2(16, 36), 31, Kit.TEXT, 0, Kit.TITLE)
	var goal := g.worlds[trip.path[-1]] if not trip.path.is_empty() else g.worlds[trip.from]
	var days := (g.length(trip.from, trip.path) - trip.gone) / g.pace(0)
	Kit.text(on, "nach %s, noch %d Tage" % [goal.title, ceili(days)], r.position + Vector2(16, 60), 16, Kit.ICE, 0, Kit.BOLD, r.size.x - 26)
	var fl := Catalog.fleet(g.kinds[0])
	var x := 0
	for i in range(trip.ships.size() - 1, -1, -1):
		if trip.ships[i] > 0 and x < 8:
			var c := r.position + Vector2(40 + (x % 4) * 58, 88 + (x / 4) * 40)
			Portraits.draw(on, fl.ships[i].sprite, c, 46, 28)
			Kit.text(on, str(trip.ships[i]), c + Vector2(22, 14), 15, Kit.TEXT, 2, Kit.BOLD)
			x += 1


func _draw_pacts() -> void:
	var on := _face
	for o in [1, 2]:
		var r := _pact_box(o)
		var col := Kit.TEAM[o]
		Kit.plate(on, r, Kit.WELL)
		if g.met[o] == 0 or g.number(o) == 0:
			Kit.text(on, "Noch unbekannt" if g.met[o] == 0 else "%s ist ausgelöscht" % g.title_of(o), r.get_center(), 22, Kit.DIM, 1, Kit.BOLD)
			continue
		var pic := Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, clampf(r.size.y - 268.0, 60.0, 190.0)))
		on.draw_texture_rect_region(Stage.FLEETS[g.kinds[o]], pic, Rect2(80, 240, 1240, 1240 * pic.size.y / pic.size.x), Color(0.85, 0.88, 0.94))
		on.draw_rect(Rect2(pic.position.x, pic.end.y - 46, pic.size.x, 46), Color(0, 0.01, 0.02, 0.6))
		Kit.text(on, g.title_of(o), Vector2(pic.position.x + 14, pic.end.y - 12), 32, col.lightened(0.3), 0, Kit.TITLE)
		var p := g.pact(0, o)
		Kit.text(on, PACTS[p], Vector2(pic.end.x - 14, pic.end.y - 15), 20, [Kit.RED, Kit.TEXT, Kit.GOLD][p], 2, Kit.BOLD)
		var y := pic.end.y + 28
		var l := g.like(0, o)
		Kit.text(on, "Verhältnis", Vector2(r.position.x + 18, y), 17, Kit.DIM)
		Kit.text(on, "herzlich" if l > 40 else ("gut" if l > 10 else ("kühl" if l > -15 else ("gereizt" if l > -40 else "feindselig"))), Vector2(r.end.x - 18, y), 17, Kit.health((l + 60.0) / 120.0), 2, Kit.BOLD)
		var bar := Rect2(r.position.x + 18, y + 9, r.size.x - 36, 6)
		on.draw_rect(bar.grow(1), Color(0, 0, 0, 0.6))
		var c := bar.position.x + bar.size.x * 0.5
		on.draw_rect(Rect2(minf(c, c + l * 0.005 * bar.size.x), bar.position.y, absf(l) * 0.005 * bar.size.x, 6), Kit.GREEN if l > 0 else Kit.RED)
		on.draw_rect(Rect2(c - 1, bar.position.y - 3, 2, 12), Kit.TEXT)
		y += 42
		for e: Array in [["Systeme", "%d, du hast %d" % [g.number(o), g.number(0)]], ["Flotte", "Stärke %s, deine %s" % [Kit.num(g.might(o)), Kit.num(g.might(0))]], ["Handel", "+%d am Tag" % roundi(_with(o))]]:
			Kit.text(on, e[0], Vector2(r.position.x + 18, y), 17, Kit.DIM)
			Kit.text(on, e[1], Vector2(r.end.x - 18, y), 17, Kit.TEXT, 2, Kit.BOLD)
			y += 25


## Was der Handel mit dieser Fraktion am Tag bringt.
func _with(o: int) -> float:
	var s := 0.0
	for r: Array in g.routes:
		if (r[0] == 0 and r[1] == o) or (r[0] == o and r[1] == 0):
			s += r[3]
	return s
