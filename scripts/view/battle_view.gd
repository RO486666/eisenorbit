class_name BattleView
extends Node2D
## Zeigt ein Gefecht an und übersetzt Berührungen in Befehle.
## Logik läuft in BattleSim, hier wird nur interpoliert und gezeichnet.

signal parked                    ## Spieler geht ins Menü, das Gefecht liegt eingefroren bereit
signal ended(outcome: int, left: PackedInt32Array, stats: Dictionary)

const SHOT_TINT := [Color(0.45, 0.9, 1.0), Color(1.0, 0.45, 0.32)]
const TRAIL_TINT := [Color(0.25, 0.75, 1.0, 0.75), Color(1.0, 0.32, 0.25, 0.7)]
const BAR_TINT := [Color("2fe07f"), Color("ff4d55")]
const WARP_TINT := [Color(0.35, 0.72, 1.0), Color(1.0, 0.42, 0.36)]
## Was von der Anzeige mit eingefroren wird.
const KEEP := ["cam_pos", "zoom", "speed", "formation", "clock", "sky_time", "_wrecks", "_later", "_beams", "_streaks"]
const TAP_SLOP := 16.0
## Wert von aiming, während der Spieler einen Sammelpunkt setzt.
const AIM_RALLY := 100
## So viele Bildpunkte schwebt das Geisterschiff über dem Finger, damit man es sieht.
const LIFT := 84.0

var cfg := {}
var demo := false
var frozen := {}                ## eingefrorenes Gefecht, das hier weitergeht, siehe Snapshot
var sim: BattleSim
var ais: Array[AiCommander] = []
var running := false
var speed := 1.0
var acc := 0.0
var selection: Array[Unit] = []
var squads := Squads.new()
var formation := Formation.Type.LINE
var aiming := -1                ## Fähigkeit, die auf einen Zielpunkt wartet
var placing := -1               ## Turmart, die gerade gesetzt wird
var warping := PackedInt32Array() ## Schiffe im Hyperraum, für die gerade ein Platz gesucht wird
var box_mode := false
var zoom := 0.6
var cam_pos := Vector2.ZERO
var hud: Hud
var over := false
var clock := 0.0
var sky_time := 0.0              ## dreht die Planeten, steht in der Pause still

var _cam := Camera2D.new()
var _space := ColorRect.new()
var _fog_view := SubViewport.new()
var _fog_batch: SpriteBatch
var _sectors := SectorLayer.new()
var _sky := Node2D.new()         ## Sonnen und Planeten
var _worlds: Array[Globe] = []   ## je Platz im System
var _suns: Array[Globe] = []
var _domes: Array[Dome] = []     ## Planetenschilde, null bei den Heimatwelten
var _dome_layer := Node2D.new()
var _ground := SpriteBatch.new(900)
var _clouds := SpriteBatch.new(120)
var _glow := SpriteBatch.new(1100, true)
var _ships := SpriteBatch.new(1000)
var _veil := SpriteBatch.new(80)
var _smoke := FxPool.new(520, false)
var _shots := SpriteBatch.new(1100, true)
var _sparks := FxPool.new(1200)
var _bars := SpriteBatch.new(640)
var _overlay := WorldOverlay.new()
var _beams: Array = []          ## [von, nach, Rest, Team]
var _streaks: Array = []        ## Lichtspuren von Sprüngen [Mitte, Drehung, Länge, Breite, Rest, Dauer, Team]
var _later: Array = []          ## verzögerte Folgeexplosionen [Zeit, Ort, Größe, Team]
var _shake := 0.0
var _touch := {}
var _press := Vector2.ZERO
var _press_at := 0
var _mode := 0                  ## 0 nichts, 1 möglich Tippen, 2 Schieben, 3 Rahmen, 4 Zoomen, 6 Turm setzen, 7 Schiff setzen
var _inertia := Vector2.ZERO
var _tap_at := 0
var _finger := Vector2.INF       ## Finger, der gerade ein Schiff aus dem Hyperraum setzt
var _finger_at := 0
var _ghosts: Array = []          ## Aufstellung am Finger: je Schiff [Bauplan, Ort]
var _tap_unit: Unit
var _ids := {}                  ## Bauplan -> Bildnummer
var _stones: Array = []         ## Haufen von Asteroiden [Mitte, Umkreis, [[Ort, Drehung, Größe, Bild], ...]]
var _wrecks: Array[Wreck] = []
var _view_rect := Rect2()
var _end_wait := 0.0
var _look := Vector2.ZERO        ## Blickziel der Menükamera
var _look_t := 0.0
var _warm := 1.0                ## nach dem Auftauen läuft die Zeit weich wieder an
var _pace := 1.0 / 60.0          ## gleitende Bilddauer

class Wreck:
	var idx := 0
	var pos := Vector2.ZERO
	var rot := 0.0
	var vel := Vector2.ZERO
	var kick := Vector2.ZERO   ## Stoß durch die letzte Explosion
	var spin := 0.0
	var wait := 0.0            ## Sekunden, bis das Schiff auseinanderbricht
	var age := 0.0
	var life := 10.0
	var width := 100.0
	var from := 0.0
	var to := 1.0


func _ready() -> void:
	var profile: int = cfg.get("profile", 1)
	if frozen.is_empty():
		sim = BattleSim.new()
		sim.setup(cfg)
		ais.append(AiCommander.new(sim, 1, profile, cfg.get("level", 1), cfg.get("seed", 1)))
	else:
		sim = frozen.sim
		ais.assign(frozen.ais)
	if demo:
		ais.append(AiCommander.new(sim, 0, profile + 1, 1, 5))
		sim.teams[0].income_factor = 1.0
	for ts in sim.teams:
		for d: ShipDef in ts.fleet.ships + ts.fleet.towers + [ts.fleet.drone, ts.fleet.station]:
			_ids[d] = Atlas.NAMES[d.sprite]
			if d.wing != null:
				_ids[d.wing] = Atlas.NAMES[d.wing.sprite]

	var back := CanvasLayer.new()
	back.layer = -5
	_space.set_anchors_preset(Control.PRESET_FULL_RECT)
	_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view/space.gdshader")
	m.set_shader_parameter("nebula", preload("res://assets/nebula.webp"))
	m.set_shader_parameter("stars_far", preload("res://assets/stars_0.png"))
	m.set_shader_parameter("stars_near", preload("res://assets/stars_1.png"))
	m.set_shader_parameter("tint", sim.map.tint)
	_space.material = m
	back.add_child(_space)
	add_child(back)
	_scatter_stones()

	_fog_view.size = Vector2i(int(sim.size.x / 32), int(sim.size.y / 32))
	_fog_view.disable_3d = true
	_fog_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_fog_view.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_fog_view.transparent_bg = false
	var fog_root := Node2D.new()
	fog_root.scale = Vector2.ONE / 32.0
	_fog_batch = SpriteBatch.new(420, true)
	fog_root.add_child(_fog_batch)
	_fog_view.add_child(fog_root)
	add_child(_fog_view)
	if not demo:
		var fog := ColorRect.new()
		fog.position = Vector2(-1500, -1500)
		fog.size = sim.size + Vector2(3000, 3000)
		fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fm := ShaderMaterial.new()
		fm.shader = preload("res://scripts/view/fog.gdshader")
		fm.set_shader_parameter("sight", _fog_view.get_texture())
		fm.set_shader_parameter("field", sim.size)
		fog.material = fm
		add_child(fog)
	_sectors.sim = sim
	_raise_worlds()
	for n: Node in [_sectors, _sky, _ground, _clouds, _glow, _ships, _veil, _smoke, _shots, _dome_layer, _sparks, _bars, _overlay]:
		add_child(n)
	_overlay.view = self
	add_child(_cam)
	_cam.make_current()
	zoom = 0.62
	cam_pos = sim.teams[0].station.pos + Vector2(420, 0)
	if not demo and frozen.is_empty():
		sim.teams[0].auto = App.settings.auto_warp
	if demo:
		zoom = 0.5
		cam_pos = sim.size * 0.5
	else:
		hud = Hud.new()
		hud.view = self
		add_child(hud)
	running = true
	if not frozen.is_empty():
		_thaw_view()


## Hält alles an und legt das Gefecht auf den Speicher des Handys. parked: Der Spieler geht
## selbst ins Menü, das Spiel startet dann beim nächsten Mal auch dort.
func freeze(parked := false) -> void:
	if demo or over:
		return
	if sim.winner >= 0:   # Entschieden, es läuft nur noch die Explosion.
		_finish.call_deferred(1 if sim.winner == 0 else -1)
		return
	running = false
	var part := {}
	for k: String in KEEP:
		part[k] = get(k)
	Snapshot.save({"sim": sim, "ais": ais, "cfg": cfg, "view": part, "tip": hud._tip},
		{"title": cfg.get("title", ""), "time": sim.time, "parked": parked})


func _thaw_view() -> void:
	for k: String in KEEP:
		var v: Variant = frozen.view.get(k)
		var have: Variant = get(k)
		if have is Array:
			have.assign(v)
		elif v != null:
			set(k, v)
	hud._tip = frozen.tip
	hud.show_formation()
	select(sim.warships(0).filter(func(u: Unit) -> bool: return u.selected))
	frozen = {}
	hud.freeze()


func _exit_tree() -> void:
	sim.dispose()


## Himmelskörper des Systems. Die Heimatwelten liegen groß hinter den Werften.
func _raise_worlds() -> void:
	var kind := sim.map.sun
	for s: Array in sim.system.suns:
		var g := Globe.sun(kind, s[1], s[0])
		_suns.append(g)
		_sky.add_child(g)
	for c in sim.cells.size():
		var at := sim.center_of(c)
		var sun: Vector2 = sim.system.suns[0][0]
		for s: Array in sim.system.suns:
			if at.distance_to(s[0]) < at.distance_to(sun):
				sun = s[0]
		var cp: ControlPoint = sim.cells[c]
		var look := ""
		var r := 430.0
		if cp != null:
			look = cp.look
			r = cp.r
		else:
			var t := sim.cell_owner(c)
			look = sim.teams[t].fleet.faction.home_look
			at += Vector2(-350, -80) * (1.0 if t == 0 else -1.0)
		var g := Globe.planet(look, r, at, sun, kind, c * 7 + sim.layout)
		_worlds.append(g)
		_sky.add_child(g)
		var dome: Dome = null
		if cp != null:
			dome = Dome.over(cp.pos, sim.dome_radius(c))
			_dome_layer.add_child(dome)
		_domes.append(dome)
	_paint_worlds()
	_spare()


## Schimmer in der Farbe des Besitzers.
func _paint_worlds() -> void:
	_sectors.queue_redraw()
	for c in _worlds.size():
		var t := sim.cell_owner(c)
		_worlds[c].own(Kit.team_color(t), 0.0 if t < 0 else (0.85 if sim.holds(t, c) else 0.3))
	if hud != null:
		hud.mini_map.queue_redraw()


func _scatter_stones() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = sim.layout
	for z in sim.zones:
		if z.kind != Zone.Kind.BELT:
			continue
		var heap := []
		for i in int(z.r / 10.0):
			var far := pow(g.randf(), 0.6) * 1.12
			heap.append([z.pos + Vector2.from_angle(g.randf() * TAU) * z.r * far, g.randf_range(-0.2, 0.2),
				(g.randf_range(14, 40) if i % 4 != 0 else g.randf_range(60, 125)) * (1.2 - far * 0.45), Atlas.STONE0 + g.randi() % 3])
		_stones.append([z.pos, z.r * 1.2 + 80.0, heap])
	# Staub und Splitter entlang des ganzen Gürtels, nur zur Zierde
	var belt := sim.system.belt
	for k in 48:
		var heap := []
		var mid := sim.system.center + StarSystem._on(belt, (k + 0.5) / 48.0)
		for i in int((belt.x + belt.y) * 0.0012):
			var p := sim.system.center + StarSystem._on(belt * g.randf_range(0.91, 1.09), (k + g.randf()) / 48.0)
			if sim.points.all(func(cp: ControlPoint) -> bool: return cp.pos.distance_to(p) > cp.r + 90.0):
				heap.append([p, g.randf_range(-0.25, 0.25), g.randf_range(9, 36), Atlas.STONE0 + g.randi() % 3])
		_stones.append([mid, (belt.x + belt.y) * 0.1 + 300.0, heap])


# ------------------------------------------------------------------ Ablauf

func _process(dt: float) -> void:
	if running:
		clock += dt
		_warm = minf(1.0, _warm + dt * 1.6)
		_watch_pace(dt)
	if running and _end_wait <= 0.0:
		acc = minf(acc + dt * speed * _warm, 0.15)
		while acc >= BattleSim.STEP:
			acc -= BattleSim.STEP
			for a in ais:
				a.step(BattleSim.STEP)
			sim.step()
			_consume()
			if sim.winner >= 0:
				_station_falls()
				break
	if _end_wait > 0.0:
		_end_wait -= dt
		if _end_wait <= 0.0:
			_finish(1 if sim.winner == 0 else -1)
	var fx_dt := dt * _warm if running else 0.0
	sky_time += fx_dt
	_sparks.advance(fx_dt)
	_smoke.advance(fx_dt)
	_run_later(fx_dt)
	_hover(dt)
	_update_camera(dt)
	if not demo:
		squads.scan(sim)
	_draw_world(clampf(acc / BattleSim.STEP, 0, 1), fx_dt)
	_overlay.tick(dt)
	if _mode == 1 and not demo and Time.get_ticks_msec() - _press_at > 330 and _touch.size() == 1:
		_mode = 3   # lange gedrückt: Rahmen aufziehen
		Sfx.buzz(15)
		_drag_box(_press)


## Unter 42 Bildern pro Sekunde über längere Zeit: Grafik eine Stufe sparsamer.
func _watch_pace(dt: float) -> void:
	_pace = lerpf(_pace, minf(dt, 0.1), 0.012)
	if clock > 4.0 and _pace > 1.0 / 42.0 and App.lite < 2 and running:
		App.lite += 1
		_pace = 1.0 / 60.0
		_spare()


## Auf der kleinsten Stufe fallen die Wolken über den Planeten weg.
func _spare() -> void:
	if App.lite >= 2:
		for g in _worlds:
			g.mat.set_shader_parameter("clouds", 0.0)


func _rich() -> bool:
	return App.settings.effects and App.lite < 2


func _station_falls() -> void:
	var st := sim.teams[1 - sim.winner].station
	st.alive = false
	for i in 18:
		_later.append([0.11 * i, st.pos + Vector2.from_angle(randf() * TAU) * randf_range(20, 170), randf_range(90, 210), st.team])
	_later.append([2.0, st.pos, 560.0, st.team, true])
	for i in 4:
		var w := _add_wreck(st, i * 0.25, i * 0.25 + 0.25, 30.0)
		w.wait = 2.0
		w.kick = Vector2.from_angle(st.rot + PI + PI * i / 3.0) * randf_range(26, 50)
	_end_wait = 4.2
	if not demo:
		aiming = -1
		cam_pos = cam_pos.lerp(st.pos, 0.6)


## outcome: 1 Sieg, 0 Rückzug, -1 Niederlage
func _finish(outcome: int) -> void:
	if over:
		return
	over = true
	running = false
	if not demo:
		Snapshot.clear()
	var left := PackedInt32Array()
	left.resize(Catalog.SHIPS.size())
	var part := left.duplicate()
	for u in sim.warships(0):
		part[Catalog.ship_index(u.def.id)] += 1
	for i in left.size():
		left[i] = ceili(part[i] / float(Catalog.SHIPS[i].count))
	for i in left.size():
		left[i] += sim.teams[0].pool[i]
	var a := sim.teams[0]
	ended.emit(outcome, left, {"time": sim.time, "built": a.built, "lost": a.lost, "kills": a.kills, "mined": a.mined, "damage": a.damage})


func thaw() -> void:
	running = true
	_warm = 0.0


func give_up() -> void:
	_finish(0)


# ------------------------------------------------------------------ Kamera

func _update_camera(dt: float) -> void:
	var vs := get_viewport_rect().size
	if demo:
		_watch_action(dt)
	if _touch.is_empty():
		cam_pos += _inertia * dt
		_inertia *= pow(0.02, dt)
	var zmin := maxf(vs.y / (sim.size.y + 500), vs.x / (sim.size.x + 500))
	zoom = clampf(zoom, minf(zmin, 0.4), 1.7)
	var half := vs * 0.5 / zoom
	var low := Vector2(-160, -160) + half - Vector2(0, 40 / zoom)
	var high := sim.size + Vector2(160, 160) - half + Vector2(0, 90 / zoom)
	cam_pos.x = clampf(cam_pos.x, low.x, high.x) if low.x < high.x else sim.size.x * 0.5
	cam_pos.y = clampf(cam_pos.y, low.y, high.y) if low.y < high.y else sim.size.y * 0.5
	_shake = maxf(0.0, _shake - dt * 1.6)
	var s := _shake * _shake * 16.0 / zoom if App.settings.effects else 0.0
	_cam.position = cam_pos + Vector2(randf_range(-s, s), randf_range(-s, s))
	_cam.zoom = Vector2(zoom, zoom)
	_view_rect = Rect2(cam_pos - half, half * 2)
	var m: ShaderMaterial = _space.material
	m.set_shader_parameter("cam", _cam.position)
	m.set_shader_parameter("zoom", zoom)
	m.set_shader_parameter("view_size", vs)
	for g in _suns + _worlds:
		g.visible = _view_rect.intersects(Rect2(g.position, g.size))
		if g.visible:
			g.turn(sky_time)


## Im Menü schwebt die Kamera dorthin, wo gekämpft wird. Links steht die Schrift, darum versetzt.
func _watch_action(dt: float) -> void:
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 9.0
		var best := -1.0
		for cp in sim.points:
			var heat := randf() * 0.5 + (2.0 if cp.contested else 0.0)
			for u in sim.units:
				if u.target != null and u.pos.distance_squared_to(cp.pos) < 490000.0:
					heat += 0.3 + u.def.tier
			if heat > best:
				best = heat
				_look = cp.pos
	var aim := _look + Vector2(-230.0 / zoom, 0) + Vector2(sin(clock * 0.21) * 60.0, cos(clock * 0.17) * 40.0)
	cam_pos = cam_pos.lerp(aim, 1.0 - exp(-dt * 0.55))


func to_world(p: Vector2) -> Vector2:
	return cam_pos + (p - get_viewport_rect().size * 0.5) / zoom


func _zoom_at(p: Vector2, factor: float) -> void:
	var before := to_world(p)
	zoom = clampf(zoom * factor, 0.06, 1.7)
	cam_pos += before - to_world(p)


# ------------------------------------------------------------------ Eingabe

func _unhandled_input(e: InputEvent) -> void:
	if demo or over:
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(e.position, 1.12)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(e.position, 1 / 1.12)
	elif e is InputEventScreenTouch:
		if e.pressed:
			if hud.covers(e.position):
				return
			_touch[e.index] = e.position
			_inertia = Vector2.ZERO
			if _touch.size() == 1:
				_press = e.position
				_press_at = Time.get_ticks_msec()
				_mode = 7 if not warping.is_empty() else (6 if placing >= 0 else 1)
				_ghost(e.position)
				if _mode == 7:
					hold_warp(e.position)
			else:
				_mode = 4
				_finger = Vector2.INF
				_overlay.ghost = -1
				_overlay.box_on = false
		elif _touch.has(e.index):
			_touch.erase(e.index)
			if _touch.is_empty():
				if _mode == 1:
					_tap(e.position)
				elif _mode == 3:
					_end_box()
				elif _mode == 6:
					_place(e.position)
				elif _mode == 7:
					drop_warp(e.position)
				_mode = 0
			else:
				_mode = 5   # nach dem Zoomen nicht ruckartig weiterschieben
	elif e is InputEventScreenDrag and _touch.has(e.index):
		var old: Vector2 = _touch[e.index]
		if _touch.size() >= 2:
			var ks := _touch.keys()
			var other: Vector2 = _touch[ks[1] if ks[0] == e.index else ks[0]]
			_touch[e.index] = e.position
			var d0 := maxf(20.0, old.distance_to(other))
			var d1 := maxf(20.0, e.position.distance_to(other))
			_zoom_at((e.position + other) * 0.5, d1 / d0)
			cam_pos -= (e.position - old) * 0.5 / zoom
			return
		_touch[e.index] = e.position
		if _mode == 1 and e.position.distance_to(_press) > TAP_SLOP:
			_mode = 3 if box_mode else 2
		if _mode == 2 or _mode == 5:
			cam_pos -= (e.position - old) / zoom
			_inertia = -e.velocity / zoom * 0.6
		elif _mode == 3:
			_drag_box(e.position)
		elif _mode == 6:
			_ghost(e.position)
		elif _mode == 7:
			hold_warp(e.position)


# ------------------------------------------------------------------ Schiffe einspringen lassen

## Welche wartenden Schiffe als Nächstes gesetzt werden. Leer beendet die Auswahl.
func aim_warp(list: PackedInt32Array) -> void:
	warping = list
	placing = -1
	aiming = -1
	_finger = Vector2.INF


## Der Finger liegt mit einem Schiff aus dem Hyperraum auf der Karte. pulled: von der Leiste gezogen.
func hold_warp(p: Vector2, pulled := false) -> void:
	if _finger == Vector2.INF:
		_finger_at = Time.get_ticks_msec() - (1000 if pulled else 0)
	_finger = p


## Zielort: Beim kurzen Tippen genau dort, beim Ziehen ein Stück über dem Finger.
func _warp_spot() -> Vector2:
	var held := clampf((Time.get_ticks_msec() - _finger_at - 130) / 170.0, 0.0, 1.0)
	return to_world(_finger - Vector2(0, LIFT * held))


## Finger losgelassen: Die Schiffe springen dort ein, wo die Geisterschiffe standen.
func drop_warp(p: Vector2) -> void:
	if _finger == Vector2.INF:
		return
	_finger = p
	var at := _warp_spot()
	_finger = Vector2.INF
	if hud.covers(p):   # zurück auf die Leiste gezogen
		return
	var why := sim.warp_problem(0, at, _warp_size())
	if why != "":
		hud.toast(why, Kit.RED)
		Sfx.play("deny", 0.7)
		return
	var ship := warping[0]
	var one := warping.size() == 1
	if sim.deploy(0, warping, at, formation):
		Sfx.play("ability", 0.5, 1.3)
		Sfx.buzz(25)
	# Ein einzelnes Schiff: gleich das nächste gleiche, solange noch welche warten.
	if not one or sim.teams[0].pool[ship] <= 0:
		warping = PackedInt32Array()
	hud.refresh()


func _warp_size() -> float:
	var r := 0.0
	for i in warping:
		r = maxf(r, sim.teams[0].ships[i].radius)
	return r


## Geisterschiffe folgen dem Finger. Am Bildrand wandert die Karte mit.
func _hover(dt: float) -> void:
	_ghosts.clear()
	_overlay.gate = Vector2.INF
	if _finger == Vector2.INF or warping.is_empty() or over:
		return
	var vs := get_viewport_rect().size
	var push := Vector2(clampf((_finger.x - vs.x + 70.0) / 70.0, 0, 1) - clampf((70.0 - _finger.x) / 70.0, 0, 1),
		clampf((_finger.y - vs.y + 40.0) / 40.0, 0, 1) - clampf((70.0 - _finger.y) / 70.0, 0, 1))
	cam_pos += push * 900.0 / zoom * dt
	if hud.covers(_finger):
		return
	var at := _warp_spot()
	var rot := sim.warp_facing(0, at)
	_ghosts = sim.warp_plan(0, warping, at, rot, formation)
	_overlay.gate = at
	_overlay.gate_rot = rot
	_overlay.gate_why = sim.warp_problem(0, at, _warp_size())


## Graues Abbild eines Schiffs, das noch im Hyperraum steckt.
func _draw_ghost(d: ShipDef, p: Vector2, rot: float, alpha: float, bad := false) -> void:
	var tone := Color(1.0, 0.42, 0.38) if bad else Color(0.90, 0.96, 1.0)
	_glow.sprite(Atlas.GLOW, p, 0, d.length * 1.9, Color(tone, 0.20 * alpha))
	_ships.sprite(_ids[d] + SpriteBatch.GHOST, p, rot, d.length * 1.12, Color(tone, 0.72 * alpha))


## Vorschau des Turms unter dem Finger.
func _ghost(p: Vector2) -> void:
	_overlay.ghost = placing
	if placing >= 0:
		_overlay.ghost_pos = to_world(p)
		_overlay.ghost_ok = sim.tower_problem(0, placing, to_world(p)) == ""


func _place(p: Vector2) -> void:
	_overlay.ghost = -1
	var w := to_world(p)
	var why := sim.tower_problem(0, placing, w)
	if why != "":
		hud.toast(why)
		Sfx.play("deny", 0.7)
		return
	sim.build_tower(0, placing, w)
	_sparks.emit(Atlas.RING, w, 0, 260, Kit.CYAN, 0.6, FxPool.Mode.WAVE)
	Sfx.play("built", 0.6, 0.8)
	Sfx.buzz(20)
	placing = -1
	hud.refresh()


func _drag_box(p: Vector2) -> void:
	var a := to_world(_press)
	_overlay.box = Rect2(a, Vector2.ZERO).expand(to_world(p))
	_overlay.box_on = true


func _end_box() -> void:
	_overlay.box_on = false
	var r := _overlay.box
	if r.size.length() * zoom < 20:
		return
	var list: Array[Unit] = []
	for u in sim.warships(0):
		if r.grow(u.def.radius * 0.5).has_point(u.pos):
			list.append(u)
	select(list)
	box_mode = false
	hud.refresh()


func _tap(p: Vector2) -> void:
	var w := to_world(p)
	if aiming == AIM_RALLY:
		sim.set_rally(0, w)
		hud.set_auto(true)
		_mark(sim.teams[0].rally, Kit.GREEN)
		hud.toast("Fertige Schiffe springen ab jetzt von selbst hierher", Kit.GREEN, 3.0)
		Sfx.play("click", 0.6)
		aiming = -1
		hud.refresh()
		return
	if aiming >= 0:
		var ok := sim.ability(0, aiming, w, selected())
		if not ok:
			hud.toast("Erst Schiffe auswählen" if aiming == Catalog.Ab.JUMP and selected().is_empty() else "Noch nicht bereit")
			Sfx.play("deny")
		aiming = -1
		hud.refresh()
		return
	var slop := 26.0 / zoom
	var best: Unit = null
	var bd := INF
	for u in sim.units:
		if u.team == 1 and not u.seen:
			continue
		if (u.home != null and u.team == 0) or (u.def.role == ShipDef.Role.TOWER and u.team == 0 and not selected().is_empty()):
			continue
		var d := u.pos.distance_to(w) - u.def.radius
		if d < slop and d < bd:
			bd = d
			best = u
	var tag := _tag_at(p)
	if tag >= 0:
		pick_squad(tag)
		Sfx.play("click", 0.5, 1.2)
		return
	var sel := selected()
	if best == null and not sel.is_empty():   # auf den Schild getippt: Der Generator ist gemeint
		var c := sim.cell_at(w)
		var gen := sim.domes[c]
		if gen != null and gen.team == 1 and gen.seen and w.distance_to(sim.cells[c].pos) < sim.cells[c].r:
			best = gen
			hud.toast("Feuer auf den Schildgenerator!", Kit.RED, 2.0)
	if best != null and best.team == 1:
		if sel.is_empty():
			hud.show_unit(best)
			return
		sim.order_attack(sel, best)
		_mark(best.pos, Kit.RED)
		Sfx.play("click", 0.6, 0.8)
		return
	if best != null and best.def.role == ShipDef.Role.STATION and sel.is_empty():
		hud.toggle_upgrades()
		return
	if best != null and best.def.role == ShipDef.Role.TOWER:
		hud.show_unit(best)
		return
	if best != null and best.def.role == ShipDef.Role.WARSHIP and (sel.is_empty() or bd < 4.0 / zoom):
		if best.group > 0 and Squads.exactly(sim, sel) != best.group - 1 and not (sel.size() == 1 and sel[0].group == best.group):
			# Erst der ganze Verband, nochmal tippen: nur dieses Schiff.
			pick_squad(best.group - 1)
			_tap_unit = null
			Sfx.play("click", 0.5, 1.2)
			return
		var twice := _tap_unit != null and _tap_unit.def == best.def and Time.get_ticks_msec() - _tap_at < 420
		_tap_unit = best
		_tap_at = Time.get_ticks_msec()
		if twice:
			var same: Array[Unit] = []
			for u in sim.warships(0):
				if u.def == best.def and _view_rect.has_point(u.pos):
					same.append(u)
			select(same)
		else:
			select([best] as Array[Unit])
		Sfx.play("click", 0.5, 1.2)
		return
	if not sel.is_empty():
		sim.order_move(sel, w, formation, false)
		_mark(w, Kit.CYAN)
		Sfx.play("click", 0.6)


func _mark(p: Vector2, c: Color) -> void:
	_overlay.marks.append([p, 0.6, c])


func select(list: Array[Unit]) -> void:
	for u in selection:
		u.selected = false
	selection = list
	for u in selection:
		u.selected = true
	if hud != null:
		hud.refresh()


## Nummernschild eines Verbands unter dem Finger, sonst -1.
func _tag_at(p: Vector2) -> int:
	for i in Squads.MAX:
		if squads.infos[i].n > 0 and _overlay.tag_spot(i).distance_to(to_world(p)) < 30.0 / zoom:
			return i
	return -1


func pick_squad(i: int) -> void:
	select(Squads.members(sim, i))


## Macht aus der Auswahl einen Verband. Liefert seine Nummer ab 0 oder -1.
func form_squad() -> int:
	var list := selected()
	var i := Squads.free_for(sim, list)
	if i >= 0:
		Squads.assign(list, i)
		squads.scan(sim)
	return i


func selected() -> Array[Unit]:
	selection = selection.filter(func(u: Unit) -> bool: return u.alive)
	return selection


## Befehlsknöpfe gelten für die Auswahl, ohne Auswahl für die ganze Flotte.
func command_group() -> Array[Unit]:
	var s := selected()
	return s if not s.is_empty() else sim.warships(0)


func command_attack() -> void:
	var g := command_group()
	if g.is_empty():
		return
	var c := Vector2.ZERO
	for u in g:
		c += u.pos
	c /= g.size()
	# Nächstes lohnendes Ziel: freier oder feindlicher Punkt, sonst die Station.
	var st := sim.teams[1].station
	var goal := st.pos
	var bs := c.distance_to(goal) * 0.8
	for cp in sim.points:
		if cp.owner == 0:
			continue
		var d := cp.pos.distance_to(c)
		if not Array(sim.neighbours(cp.cell)).any(func(n: int) -> bool: return sim.holds(0, n)):
			d += 900.0   # ohne Verbindung lohnt er sich nicht
		if d < bs:
			bs = d
			goal = cp.pos
	if goal == st.pos and c.distance_to(st.pos) < 900:
		sim.order_attack(g, st)
	else:
		sim.order_move(g, goal, formation)
	_mark(goal, Kit.RED)


func command_hold() -> void:
	sim.order_hold(command_group())


func command_retreat() -> void:
	sim.order_retreat(command_group(), formation)


func set_formation(f: Formation.Type) -> void:
	formation = f
	var g := selected()
	if g.is_empty():
		return
	var c := Vector2.ZERO
	for u in g:
		c += u.pos
	sim.order_move(g, c / g.size(), f, false)


# ------------------------------------------------------------------ Ereignisse

func _loud(p: Vector2) -> float:
	var d := (p - cam_pos).length() * zoom
	return clampf(1.15 - d / 1100.0, 0.0, 1.0) * clampf(zoom * 1.5, 0.35, 1.0) * (0.0 if demo else 1.0)


func _consume() -> void:
	var e := sim.events
	var fx := _rich()
	var E := BattleSim.Ev
	for i in range(0, e.size(), BattleSim.EV_STRIDE):
		var kind := int(e[i])
		var p := Vector2(e[i + 1], e[i + 2])
		var a := e[i + 3]
		var b := e[i + 4]
		var c := e[i + 5]
		var on := _view_rect.grow(150).has_point(p)
		match kind:
			E.SHOT:
				if on:
					var w := int(a)
					if w != WeaponDef.Kind.FLAK:
						_sparks.emit(Atlas.GLOW, p, 0, 46 if w == WeaponDef.Kind.PLASMA else 26, SHOT_TINT[int(b)], 0.14, FxPool.Mode.FLASH)
					Sfx.play(["laser", "plasma", "flak", "rocket", "beam"][w], _loud(p) * [0.28, 0.34, 0.2, 0.32, 0.8][w])
			E.HIT:
				if on:
					_sparks.emit(Atlas.CORE, p, 0, clampf(12 + a * 0.35, 14, 60), Color(1, 0.75, 0.45), 0.2, FxPool.Mode.FLASH)
					if c > 0.5 and a > 6.0:   # Treffer ins Heck
						_sparks.emit(Atlas.GLOW, p, 0, clampf(40 + a, 50, 170), Color(1, 0.72, 0.25), 0.3, FxPool.Mode.FLASH)
					if fx:
						for k in 2:
							_sparks.emit(Atlas.BOLT, p, randf() * TAU, 20, Color(1, 0.6, 0.25), randf_range(0.25, 0.5), FxPool.Mode.SPARK, randf_range(20, 60))
			E.SHIELD_HIT:
				if on:
					if b < 0.0:
						_sparks.emit(Atlas.RING, p, 0, a * 2.4, Color(0.4, 0.9, 1.0), 0.7, FxPool.Mode.WAVE)
					elif randf() < 0.6:
						_sparks.emit(Atlas.SHIELD, p, b, a * 2.0, Color(0.35, 0.8, 1.0) if c < 0.5 else Color(1.0, 0.5, 0.4), 0.32, FxPool.Mode.FLASH)
			E.BOOM:
				var tier := int(c)
				_boom(p, a * (1.25 if tier < 2 else 0.7), int(b))
				if tier >= 2:
					for k in (10 if tier == 2 else 18):
						_later.append([randf_range(0.08, 1.05), p + Vector2.from_angle(randf() * TAU) * randf() * a * 0.42, a * randf_range(0.25, 0.55), int(b)])
					_later.append([1.15, p, a * 1.15, int(b), true])
					_shake = maxf(_shake, 0.9 * clampf(_loud(p) * 1.5, 0, 1))
					if on and not demo:
						Sfx.buzz(70)
				Sfx.play("boom_l" if tier >= 2 else ("boom_m" if tier == 1 else "boom_s"), _loud(p) * (0.9 if tier >= 1 else 0.45))
			E.BEAM:
				_beams.append([p, Vector2(a, b), 0.6, int(c)])
				_sparks.emit(Atlas.CORE, Vector2(a, b), 0, 170, SHOT_TINT[int(c)], 0.5, FxPool.Mode.FLASH)
				_sparks.emit(Atlas.CORE, p, 0, 110, SHOT_TINT[int(c)], 0.5, FxPool.Mode.FLASH)
				Sfx.play("beam", _loud(p) * 0.8)
				_shake = maxf(_shake, 0.4 * _loud(p))
			E.STRIKE_WARN:
				Sfx.play("ability", 0.8, 0.8)
			E.STRIKE:
				_boom(p, 260, int(a))
				_sparks.emit(Atlas.CORE, p, 0, 520, Color(1, 0.8, 0.5), 0.7, FxPool.Mode.FLASH)
				_sparks.emit(Atlas.SHOCK, p, 0, 640, Color(1, 0.55, 0.2), 0.9, FxPool.Mode.WAVE)
				_beams.append([p + Vector2(260, -1500), p, 0.45, 1])
				for k in 26:
					_sparks.emit(Atlas.BOLT, p, randf() * TAU, 60, Color(1, 0.6, 0.25), randf_range(0.5, 1.1), FxPool.Mode.SPARK, randf_range(120, 330))
				_shake = 1.0
				Sfx.play("boom_l", 0.9)
				Sfx.buzz(90)
			E.JUMP:
				if c < 90.0 or demo:
					_arrived(p, a, int(b), c if c < 90.0 else 0.0)
			E.DOME:
				_domes[int(b)].hit(a)
				Sfx.play("beam", _loud(p) * 0.12, 1.7)
			E.DOME_DOWN:
				if on:
					_sparks.emit(Atlas.SHOCK, p, 0, 1300, WARP_TINT[int(a)], 0.8, FxPool.Mode.WAVE)
					_sparks.emit(Atlas.CORE, p, 0, 300, WARP_TINT[int(a)], 0.5, FxPool.Mode.FLASH)
					for k in 22:
						_sparks.emit(Atlas.BOLT, p + Vector2.from_angle(randf() * TAU) * randf_range(60, 420), randf() * TAU, randf_range(30, 80), Color(0.6, 0.88, 1.0), randf_range(0.3, 0.9), FxPool.Mode.SPARK, randf_range(60, 220))
				Sfx.play("boom_m", _loud(p) * 0.7, 1.3)
				if not demo:
					var name := sim.cell_name(sim.cell_at(p))
					if int(a) == 0:
						hud.alarm(p, "Der Schild von %s ist zusammengebrochen!" % name)
					elif on:
						hud.toast("Schild von %s ist unten: Jetzt erobern!" % name, Kit.GREEN, 3.0)
			E.DOME_UP:
				if on:
					_sparks.emit(Atlas.RING, p, 0, 420, WARP_TINT[int(a)], 0.9, FxPool.Mode.WAVE)
			E.MINE:
				if b > 0.5:   # geräumt
					_sparks.emit(Atlas.CORE, p, 0, 70, Color(1, 0.7, 0.4), 0.25, FxPool.Mode.FLASH)
					Sfx.play("boom_s", _loud(p) * 0.3)
				else:
					_boom(p, 105, int(a))
					_sparks.emit(Atlas.SHOCK, p, 0, 330, Color(1, 0.6, 0.3), 0.5, FxPool.Mode.WAVE)
					Sfx.play("boom_m", _loud(p) * 0.8, 1.15)
			E.LEAVE:
				if c < 90.0:   # Blickrichtung; 99 heißt: der Spieler sieht es nicht
					_streak(p + Vector2.from_angle(c) * 1300.0, c, 2600.0, a * 0.32, 0.5, int(b))
					_sparks.emit(Atlas.CORE, p, 0, a * 1.6, WARP_TINT[int(b)], 0.35, FxPool.Mode.FLASH)
					Sfx.play("warp_out", _loud(p) * 0.8)
			E.UPGRADE:
				if int(b) == 0 and not demo:
					Sfx.play("upgrade", 0.7)
					_sparks.emit(Atlas.RING, p, 0, 640, Kit.CYAN, 1.0, FxPool.Mode.WAVE)
					hud.toast("%s Stufe %d fertig" % [Catalog.UPGRADES[int(a)].title, int(c)])
			E.BUILT:
				if int(b) == 0 and not demo:
					Sfx.play("built", 0.4)
					hud.ready_ship(int(a))
			E.POINT:
				_paint_worlds()
				if not demo:
					var name := sim.cell_name(sim.cell_at(p))
					if int(b) == 0:
						hud.toast("%s erobert! %s: %s" % [name, ControlPoint.TITLES[int(a)], ControlPoint.EFFECTS[int(a)]], Kit.GREEN)
						Sfx.play("point", 0.7)
					elif int(c) == 0:
						hud.toast("%s verloren" % name, Kit.RED)
						Sfx.play("alarm", 0.4)
				if int(b) >= 0:
					_sparks.emit(Atlas.RING, p, 0, 560, Kit.TEAM[int(b)], 0.9, FxPool.Mode.WAVE)
					_sparks.emit(Atlas.SHOCK, p, 0, 1100, Color(Kit.TEAM[int(b)], 0.5), 1.1, FxPool.Mode.WAVE)
			E.CUT:
				_paint_worlds()
				if int(a) == 0 and not demo:
					hud.alarm(p, "%s ist abgeschnitten und bringt nichts mehr ein" % sim.cell_name(sim.cell_at(p)))
			E.RANK:
				if int(a) == 0 and not demo:
					var fresh := []
					for d in sim.teams[0].ships:
						if d.rank == int(b):
							fresh.append(d.title)
					hud.toast("Rang %d erreicht! Neu: %s" % [int(b), ", ".join(fresh)], Kit.GOLD, 5.0)
					Sfx.play("upgrade", 0.9, 0.8)
					_sparks.emit(Atlas.RING, p, 0, 760, Kit.GOLD, 1.2, FxPool.Mode.WAVE)
			E.STAR:
				if on and (int(b) == 0 or demo):
					_sparks.emit(Atlas.RING, p, 0, a * 2.0 + 60.0, Kit.GOLD, 0.8, FxPool.Mode.WAVE)
					for k in 7:
						_sparks.emit(Atlas.IC_STAR, p, 0, clampf(a * 0.16, 14, 34), Kit.GOLD, randf_range(0.6, 1.0), FxPool.Mode.SPARK, randf_range(50, 130))
					if not demo:
						Sfx.play("point", _loud(p) * 0.45, 1.4)
			E.BREAK:
				if on:
					_sparks.emit(Atlas.SHOCK, p, 0, a * 1.5, Color(0.5, 0.85, 1.0), 0.4, FxPool.Mode.WAVE)
					for k in 14:
						_sparks.emit(Atlas.BOLT, p, randf() * TAU, randf_range(24, 60), Color(0.55, 0.85, 1.0), randf_range(0.2, 0.6), FxPool.Mode.SPARK, randf_range(40, 150))
				if int(b) == 0 and a > 200.0 and not demo:
					hud.alarm(p, ["", "Antrieb eines Großschiffs ausgefallen!", "Geschütze eines Großschiffs ausgefallen!", "Schild eines Großschiffs ausgefallen!"][int(c)])
			E.TOWER:
				if on:
					_sparks.emit(Atlas.RING, p, 0, 220, Kit.TEAM[int(b)], 0.6, FxPool.Mode.WAVE)
				if int(b) == 0 and not demo:
					Sfx.play("built", 0.5)
			E.ALARM:
				if int(a) == 0 and not demo:
					hud.alarm(p, {ShipDef.Role.STATION: "Werft wird angegriffen!", ShipDef.Role.TOWER: "Anlagen unter Beschuss!"}.get(int(b), "Bergbaudrohnen unter Beschuss!"))
			E.ABILITY:
				if int(b) == 0 and int(a) < 2 and not demo:
					Sfx.play("ability", 0.8)
	sim.events.clear()
	for u in sim.fallen:
		_break_up(u)
	sim.fallen.clear()


## Zerstörte Schiffe zerbrechen in brennende Teile, große erst nach einer Kette von Explosionen.
func _break_up(u: Unit) -> void:
	if u.def.tier == ShipDef.Tier.SMALL or u.def.role == ShipDef.Role.STATION or not _ids.has(u.def) or not (u.seen or u.team == 0 or demo):
		return
	if u.def.role == ShipDef.Role.TOWER:
		var w := _add_wreck(u, 0.0, 1.0, 16.0)
		w.idx = Atlas.TW_BASE + (SpriteBatch.RED if u.team == 1 else 0)
		w.width = u.def.length * 1.5
		w.vel = Vector2.ZERO
		return
	var large := u.def.tier == ShipDef.Tier.LARGE
	var cut := randf_range(0.36, 0.62)
	var parts := [[0.0, cut * 0.55], [cut * 0.55, cut + 0.1], [cut + 0.1, 1.0]] if large else [[0.0, cut], [cut, 1.0]]
	for i in parts.size():
		var w := _add_wreck(u, parts[i][0], parts[i][1], (26.0 if large else 12.0) * randf_range(0.8, 1.2))
		w.wait = 1.15 if large else 0.0
		var along: float = (parts[i][0] + parts[i][1] - 1.0) * 1.4
		w.kick = Vector2.from_angle(u.rot) * along * randf_range(20, 44) + Vector2.from_angle(randf() * TAU) * randf_range(4, 16)
		w.spin = randf_range(-0.35, 0.35) / (1.6 if large else 1.0)


func _add_wreck(u: Unit, from: float, to: float, life: float) -> Wreck:
	var w := Wreck.new()
	w.idx = _ids[u.def] + (SpriteBatch.RED if u.team == 1 else 0)
	w.pos = u.pos
	w.rot = u.rot
	w.vel = u.vel * 0.45
	w.width = u.def.length * 1.12
	w.from = from
	w.to = to
	w.life = life
	_wrecks.append(w)
	if _wrecks.size() > 70:
		_wrecks.pop_front()
	return w


func _boom(p: Vector2, size: float, team: int, final := false) -> void:
	if not _view_rect.grow(size * 2.0 + 200.0).has_point(p):
		return
	var tint := Color(1.0, 0.66, 0.35)
	_sparks.emit(Atlas.CORE, p, 0, size * 2.0, tint, 0.26, FxPool.Mode.FLASH)
	_sparks.emit(Atlas.GLOW, p, 0, size * 4.2, Color(0.8, 0.36, 0.14), 0.6, FxPool.Mode.FLASH)
	_sparks.emit(Atlas.SHOCK, p, 0, size * 3.4, tint, 0.6, FxPool.Mode.WAVE)
	var fx := _rich()
	var slow := clampf(size / 95.0, 0.75, 1.9)
	for k in (clampi(int(size / 42), 1, 6) if fx else 1):
		var off := Vector2.ZERO if k == 0 else Vector2.from_angle(randf() * TAU) * size * randf_range(0.25, 0.65)
		_smoke.emit(Atlas.FIRE00, p + off, randf() * TAU, size * (2.1 if k == 0 else randf_range(0.8, 1.4)), Color.WHITE, randf_range(0.75, 1.1) * slow, FxPool.Mode.FIRE)
	if final:
		# Reaktor geht hoch: heller Schein über den Schirm, zweite Welle, Farbe der Besitzer.
		_sparks.emit(Atlas.GLOW, p, 0, size * 8.0, Color(0.85, 0.5, 0.26), 0.7, FxPool.Mode.FLASH)
		_sparks.emit(Atlas.RING, p, 0, size * 6.5, SHOT_TINT[team], 1.1, FxPool.Mode.WAVE)
		_sparks.emit(Atlas.SHOCK, p, 0, size * 5.2, Color(1, 0.85, 0.6), 0.85, FxPool.Mode.WAVE)
	if not fx:
		return
	var part := 1.0 if App.lite == 0 else 0.5
	for k in clampi(int(size / 7 * part), 4, 30):
		_sparks.emit(Atlas.BOLT, p, randf() * TAU, clampf(size * 0.35, 14, 60), Color(1, 0.62, 0.25), randf_range(0.35, 1.0), FxPool.Mode.SPARK, size * randf_range(0.7, 2.4))
	for k in clampi(int(size / 14 * part), 2, 14):   # Glut, die noch lange treibt
		_sparks.emit(Atlas.CORE, p, randf() * TAU, randf_range(5, 11), Color(1, 0.45, 0.14), randf_range(1.2, 2.8), FxPool.Mode.SPARK, size * randf_range(0.5, 1.9))
	for k in clampi(int(size / 34), 1, 6):
		_smoke.emit(Atlas.SMOKE, p + Vector2.from_angle(randf() * TAU) * size * 0.3, randf() * TAU, size * randf_range(1.0, 1.8), Color(0.24, 0.2, 0.2), randf_range(1.2, 2.6), FxPool.Mode.SMOKE, size * 0.3)
	for k in clampi(int(size / 18), 2, 10):
		_smoke.emit(Atlas.DEBRIS0 + randi() % 3, p, randf() * TAU, clampf(size * randf_range(0.10, 0.24), 7, 40), Color(0.9, 0.85, 0.8), randf_range(0.8, 2.0), FxPool.Mode.SPARK, size * randf_range(0.5, 1.9))


## Kurz vor der Ankunft: Der Hyperraum reißt auf, das Schiff schießt als Lichtstreifen heran.
func _draw_warp(u: Unit, x: float, vr: Rect2) -> void:
	if u.team == 0 and not demo and vr.has_point(u.pos):   # Platzhalter, bis das Schiff da ist
		_draw_ghost(u.def, u.pos + Vector2.from_angle(u.rot) * BattleSim.GLIDE, u.rot, clampf(x * 2.0, 0.0, 1.0))
	if x > 1.0:
		return
	var dir := Vector2.from_angle(u.rot)
	var c: Color = WARP_TINT[u.team]
	var size := u.def.length
	if vr.grow(200).has_point(u.pos):
		var open := 1.0 - x
		_glow.put(Atlas.GLOW, u.pos - dir * size * 0.4, u.rot, size * (0.5 + 2.2 * open), size * (0.2 + 0.7 * open), Color(c, open * 0.8))
		_glow.put(Atlas.BEAM, u.pos - dir * size * (0.4 + open), u.rot, size * (1.0 + 3.0 * open), 4.0 + size * 0.10 * open, Color(1, 1, 1, open))
	var y := x / 0.36
	if y >= 1.0:
		return
	var far := 3600.0 * pow(y, 1.5)
	var p := u.pos - dir * far
	if not vr.grow(1600).has_point(p):
		return
	var tail := size * 1.2 + 1700.0 * y
	_glow.put(Atlas.BEAM, p - dir * tail * 0.5, u.rot, tail, u.def.radius * 2.2, Color(c, 0.95))
	_glow.put(Atlas.BEAM, p - dir * tail * 0.4, u.rot, tail * 0.8, u.def.radius * 0.8, Color(1, 1, 1, 0.9))
	var idx: int = _ids[u.def] + (SpriteBatch.RED if u.team == 1 else 0)
	var r := Atlas.RECTS[idx & 255].size
	var w := size * 1.12
	_ships.put(idx, p - dir * size * 1.6 * y, u.rot, w * (1.0 + 3.6 * y), w * r.y / r.x * (1.0 - 0.45 * y), Color(1, 1, 1, 1.0 - 0.5 * y), 0.25 + 0.6 * y)


func _arrived(p: Vector2, size: float, team: int, rot: float) -> void:
	var loud := _loud(p)
	# Der Riss im Raum leuchtet noch nach, als hinge das Schiff an einem Lichtfaden.
	_streak(p - Vector2.from_angle(rot) * 1500.0, rot, 3000.0, size * 0.34, 0.55, team)
	if _view_rect.grow(size + 200.0).has_point(p):
		var c: Color = WARP_TINT[team]
		_sparks.emit(Atlas.CORE, p, 0, size * 1.9, c, 0.34, FxPool.Mode.FLASH)
		if size > 60.0:
			_sparks.emit(Atlas.GLOW, p, 0, size * 3.0, Color(c, 0.6), 0.5, FxPool.Mode.FLASH)
			_sparks.emit(Atlas.SHOCK, p, 0, size * 2.4, c, 0.65, FxPool.Mode.WAVE)
	if size > 200.0:
		_shake = maxf(_shake, 0.55 * clampf(loud * 1.4, 0, 1))
	Sfx.play("jump" if size > 60.0 else "jump_s", loud * (1.0 if size > 200.0 else (0.75 if size > 60.0 else 0.4)), clampf(1.25 - size / 900.0, 0.7, 1.25))


func _streak(mid: Vector2, rot: float, length: float, width: float, time: float, team: int) -> void:
	if _view_rect.grow(length * 0.5).has_point(mid):
		_streaks.append([mid, rot, length, width, time, time, team])


func _run_later(dt: float) -> void:
	for i in range(_later.size() - 1, -1, -1):
		_later[i][0] -= dt
		if _later[i][0] <= 0.0:
			var l: Array = _later[i]
			_later.remove_at(i)
			_boom(l[1], l[2], l[3], l.size() > 4)
			if l.size() > 4:
				var loud := _loud(l[1])
				Sfx.play("boom_l", loud, 0.85)
				_shake = maxf(_shake, 1.25 * clampf(loud * 1.5, 0, 1))
				if loud > 0.4:
					Sfx.buzz(140)
			elif l[2] > 60:
				Sfx.play("boom_m" if l[2] < 400 else "boom_l", _loud(l[1]) * 0.6)


# ------------------------------------------------------------------ Zeichnen

func _draw_world(k: float, dt: float) -> void:
	for b: SpriteBatch in [_ground, _clouds, _glow, _ships, _veil, _shots, _bars, _fog_batch]:
		b.begin()
	var vr := _view_rect.grow(170)
	_draw_zones(vr)
	_draw_wrecks(vr, dt)
	for r in sim.rocks:
		if not vr.has_point(r.pos):
			continue
		var f := r.ore / r.ore_max
		var rot := r.spin * clock
		var dim := 0.45 + 0.55 * f
		_ground.sprite(Atlas.ROCK0 + r.look, r.pos, rot, 150.0 * r.size * (0.72 + 0.28 * f), Color(dim, dim, dim))
		if f > 0.05:
			_glow.sprite(Atlas.GLOW, r.pos, 0, 190.0 * r.size, Color(1.0, 0.45, 0.12, 0.16 * f))
	for f in sim.fields:
		if (f.team == 0 or f.seen or demo) and vr.grow(200).has_point(f.pos):
			var ready := f.arm <= 0.0
			for i in f.mines.size():
				var q := f.mines[i] + Vector2.from_angle(clock * 0.4 + i * 1.7) * 5.0
				_ground.sprite(Atlas.MINE + (SpriteBatch.RED if f.team == 1 else 0), q, clock * 0.25 + i, 38.0, Color(1, 1, 1, 1.0 if ready else 0.45))
				if ready and fmod(clock + i * 0.23, 1.6) < 0.16:
					_glow.sprite(Atlas.GLOW, q, 0, 62.0, Color(1.0, 0.25, 0.18, 0.9))
	for cp in sim.points:
		var dome := _domes[cp.cell]
		var gen := sim.domes[cp.cell]
		if gen != null or dome.show > 0.0:
			dome.tick(gen if gen == null or gen.team == 0 or gen.seen or demo else null, clock, dt)
		if vr.grow(300).has_point(cp.pos):
			for i in cp.satellites():
				var q := cp.satellite(i, sim.time - (1.0 - k) * BattleSim.STEP)
				_ground.sprite(Atlas.SAT + (SpriteBatch.RED if cp.owner == 1 else 0), q, (q - cp.pos).angle(), 66.0, Color.WHITE if cp.linked else Color(0.45, 0.45, 0.45))
				if cp.linked and fmod(sim.time + i * 0.5, 2.0) < 0.25:
					_glow.sprite(Atlas.GLOW, q, 0, 46.0, Color(Kit.TEAM[cp.owner], 0.9))
		if cp.owner == 0:
			_fog_batch.put(Atlas.GLOW, cp.pos, 0, 3100, 3100, Color.WHITE)
	var bar_h := clampf(4.2 / zoom, 4.5, 11.0)
	var small_bars := zoom > 0.34
	var fx: bool = _rich() and dt > 0.0
	# Große zuerst: Jäger und Korvetten fliegen sichtbar darüber.
	for layer in 4:
		var tier := 3 - layer
		for u in sim.units:
			if u.def.tier != tier or not u.alive:
				continue
			if u.warp > 0.0:
				if u.warp_seen or demo:
					_draw_warp(u, (u.warp + (1.0 - k) * BattleSim.STEP) / BattleSim.WARP, vr)
				continue
			var d := u.def
			if u.team == 0 and not demo:
				var s := d.sight * 2.6
				_fog_batch.put(Atlas.GLOW, u.pos, 0, s, s, Color.WHITE)
			var want := 1.0 if u.team == 0 or u.seen or demo else 0.0
			u.fade = move_toward(u.fade, want, dt * 4.0)
			if u.fade <= 0.0:
				continue
			var p := u.prev_pos.lerp(u.pos, k)
			if not vr.has_point(p):
				continue
			var rot := lerp_angle(u.prev_rot, u.rot, k)
			var idx: int = _ids[d] + (SpriteBatch.RED if u.team == 1 else 0)
			var health := u.hull / u.hull_max
			var harm := clampf(1.0 - health * 1.15, 0.0, 1.0)
			if d.role == ShipDef.Role.TOWER:
				_draw_tower(u, p, rot, idx, harm, bar_h)
				continue
			if fx and harm > 0.42 and tier > 0 and randf() < dt * (2.0 + 5.0 * tier) * harm:
				_burn(p + Vector2.from_angle(rot) * d.length * randf_range(-0.36, 0.3), d.length)
			if tier < 3:
				var go := minf(u.vel.length() / d.speed, 2.2)
				if go > 0.08:
					var tl := d.length * (0.35 + 0.75 * go) * (1.5 if tier == 0 else 1.0)
					var tc: Color = TRAIL_TINT[u.team]
					tc.a *= u.fade * minf(1.0, go * 1.4)
					_glow.put(Atlas.TRAIL, p - Vector2.from_angle(rot) * (d.length * 0.44 + tl * 0.5), rot, tl, d.radius * 1.15, tc)
			else:
				_glow.sprite(Atlas.GLOW, p, 0, 560.0, Color(TRAIL_TINT[u.team], 0.22))
				var ward := sim.ward(u.team)
				if ward > 0.0:
					_glow.sprite(Atlas.RING, p, sky_time * 0.1, 640.0 + 8.0 * sin(sky_time), Color(WARP_TINT[u.team], 0.55 * ward))
			if u.selected:
				_glow.sprite(Atlas.RING, p, 0, d.length * 1.12 + 14.0, Color(0.5, 1.0, 0.75, 0.75))
			var veil := 1.0
			if u.hidden:   # getarnt oder im Nebel, der Gegner sieht es nicht
				veil = 0.5 + 0.08 * sin(clock * 3.0 + u.id) if d.stealth else 0.8
			_ships.sprite(idx, p, rot, d.length * 1.12, Color(1, 1, 1, u.fade * veil), u.flash * 0.6, harm)
			if d.aura > 0.0 and tier < 3:
				_glow.sprite(Atlas.RING, p, 0, BattleSim.AURA * (1.6 + 0.4 * fmod(clock * 0.6 + u.id * 0.3, 1.0)), Color(0.35, 0.85, 1.0, 0.16 * (1.0 - fmod(clock * 0.6 + u.id * 0.3, 1.0))))
			if d.role == ShipDef.Role.DRONE:
				if u.drone_state == Unit.DroneState.MINING and u.rock != null:
					var q := u.rock.pos - p
					_shots.put(Atlas.BEAM, p + q * 0.42, q.angle(), q.length() * 0.84, 7, Color(1, 0.6, 0.2, 0.6 + 0.3 * sin(clock * 30 + u.id)))
				elif u.cargo > 0.0:
					_glow.sprite(Atlas.GLOW, p, 0, 34, Color(1, 0.55, 0.15, 0.8))
				continue
			if u.broke != Unit.Broke.NONE and fx and randf() < dt * 9.0:
				_sparks.emit(Atlas.BOLT, p + Vector2.from_angle(rot) * d.length * (randf_range(-0.5, -0.3) if u.broke == Unit.Broke.ENGINE else randf_range(-0.2, 0.35)), randf() * TAU, randf_range(18, 46), Color(0.5, 0.82, 1.0), randf_range(0.12, 0.3), FxPool.Mode.SPARK, randf_range(10, 50))
			if tier == 3 or u.home != null or (tier == 0 and not small_bars and not u.selected):
				continue
			var bw := clampf(d.length * 0.82, 24.0, 170.0)
			var bc: Color = BAR_TINT[u.team]
			bc.a = u.fade
			var split := 0.42 if u.shield_max > 0.0 else 0.0
			var top := p + Vector2(0, -d.radius - 9.0 - bar_h)
			_bars.put(SpriteBatch.BAR, top, 0, bw, bar_h * (1.5 if split > 0.0 else 1.0), bc, split, u.shield / maxf(1.0, u.shield_max), u.hull / u.hull_max)
			var tag := bar_h * 2.9
			for i in u.stars:
				_bars.put(Atlas.IC_STAR, top + Vector2((i - (u.stars - 1) * 0.5) * tag, -bar_h - tag * 0.5), 0, tag, tag, Color(Kit.GOLD, u.fade))
			if u.broke != Unit.Broke.NONE and fmod(clock, 0.7) < 0.5:
				_bars.put([0, Atlas.IC_ENGINE, Atlas.IC_WEAPON, Atlas.IC_SHIELD][u.broke], top + Vector2(bw * 0.5 + tag, 0), 0, tag * 1.35, tag * 1.35, Color(1.0, 0.55, 0.3, u.fade))
	for g: Array in _ghosts:
		_draw_ghost(sim.teams[0].ships[g[0]], g[1], _overlay.gate_rot, 0.9 + 0.1 * sin(clock * 6.0), _overlay.gate_why != "")
	var back := (1.0 - k) * BattleSim.STEP
	for i in sim.shot_n:
		var v := sim.shot_vel[i]
		var p := sim.shot_pos[i] - v * back
		if not vr.has_point(p):
			continue
		var c: Color = SHOT_TINT[sim.shot_team[i]]
		var a := v.angle()
		match sim.shot_kind[i]:
			WeaponDef.Kind.LASER:
				_shots.put(Atlas.BOLT, p, a, 44, 7, c)
			WeaponDef.Kind.PLASMA:
				_shots.put(Atlas.BOLT, p, a, 46, 17, c)
				_shots.put(Atlas.GLOW, p, a, 40, 34, Color(c, 0.55))
			WeaponDef.Kind.FLAK:
				_shots.put(Atlas.BOLT, p, a, 20, 5, Color(1.0, 0.9, 0.55))
			WeaponDef.Kind.ROCKET:
				_ships.sprite(Atlas.ROCKET + (SpriteBatch.RED if sim.shot_team[i] == 1 else 0), p, a, 24)
				_glow.put(Atlas.TRAIL, p - v.normalized() * 34, a, 52, 14, Color(1, 0.65, 0.3, 0.9))
	for i in range(_streaks.size() - 1, -1, -1):
		var b: Array = _streaks[i]
		b[4] -= dt
		if b[4] <= 0.0:
			_streaks.remove_at(i)
			continue
		var w: float = b[4] / b[5]
		_glow.put(Atlas.BEAM, b[0], b[1], b[2], b[3] * w, Color(WARP_TINT[b[6]], w))
		_glow.put(Atlas.BEAM, b[0], b[1], b[2], b[3] * w * 0.3, Color(1, 1, 1, w * w))
	for i in range(_beams.size() - 1, -1, -1):
		var b: Array = _beams[i]
		b[2] -= dt
		if b[2] <= 0.0:
			_beams.remove_at(i)
			continue
		var q: Vector2 = b[1] - b[0]
		var w: float = b[2] / 0.6
		_shots.put(Atlas.BEAM, b[0] + q * 0.5, q.angle(), q.length(), 60 * w, Color(SHOT_TINT[b[3]], w))
		_shots.put(Atlas.BEAM, b[0] + q * 0.5, q.angle(), q.length(), 20 * w, Color(1, 1, 1, w))
	for b: SpriteBatch in [_ground, _clouds, _glow, _ships, _veil, _shots, _bars, _fog_batch]:
		b.end()


func _draw_zones(vr: Rect2) -> void:
	for z in sim.zones:
		if z.kind != Zone.Kind.NEBULA or not vr.grow(z.r).has_point(z.pos):
			continue
		var tone := Color(0.42, 0.30, 0.72) if z.look % 4 < 2 else Color(0.20, 0.52, 0.58)
		for k in 9 if App.lite == 0 and App.settings.effects else 5:
			var a := k * 2.399 + z.look
			var far := z.r * 0.78 * sqrt((k + 0.4) / 9.0)
			var q := z.pos + Vector2.from_angle(a + sin(clock * 0.05 + k) * 0.06) * far
			var size := z.r * (1.25 - 0.045 * k)
			var c := tone.lerp(Color(0.75, 0.55, 0.85), 0.25 * (k % 3))
			(_clouds if k % 3 != 2 else _veil).put(Atlas.CLOUD0 + k % 2, q, a + clock * 0.015 * (1 if k % 2 == 0 else -1), size, size, Color(c, 0.62 if k % 3 != 2 else 0.42))
	var least := 5.0 / zoom   # was kleiner als ein paar Bildpunkte wäre, fällt weg
	for heap: Array in _stones:
		if vr.grow(heap[1]).has_point(heap[0]):
			for b: Array in heap[2]:
				if b[2] > least and vr.has_point(b[0]):
					_ground.sprite(b[3], b[0], b[1] * clock + b[2], b[2])


func _draw_wrecks(vr: Rect2, dt: float) -> void:
	var fx: bool = _rich() and dt > 0.0
	for i in range(_wrecks.size() - 1, -1, -1):
		var w := _wrecks[i]
		w.age += dt
		if w.age >= w.life:
			_wrecks.remove_at(i)
			continue
		if w.wait > 0.0:
			w.wait -= dt
		elif w.kick != Vector2.ZERO:
			w.vel += w.kick
			w.kick = Vector2.ZERO
		w.pos += w.vel * dt
		w.vel *= 1.0 - 0.12 * dt
		if w.wait <= 0.0:
			w.rot += w.spin * dt
		if not vr.has_point(w.pos):
			continue
		var heat := clampf(1.4 - w.age / w.life * 2.2, 0.0, 1.2)
		_ships.wreck(w.idx, w.pos, w.rot, w.width, clampf((w.life - w.age) * 0.5, 0.0, 1.0), heat, w.from, w.to)
		if fx and heat > 0.25 and randf() < dt * 7.0 * heat:
			_burn(w.pos + Vector2.from_angle(w.rot) * w.width * ((w.from + w.to) * 0.5 - 0.5 + randf_range(-0.1, 0.1)), w.width)


## Kleine Flamme mit Rauchfahne auf beschädigten Schiffen und Wracks.
func _burn(p: Vector2, length: float) -> void:
	var s := clampf(length * randf_range(0.14, 0.30), 14, 80)
	_smoke.emit(Atlas.SMOKE, p, randf() * TAU, s * 1.7, Color(0.16, 0.14, 0.15), randf_range(1.0, 2.0), FxPool.Mode.SMOKE, s * 1.1)
	_smoke.emit(Atlas.FIRE00, p, randf() * TAU, s, Color.WHITE, randf_range(0.5, 0.9), FxPool.Mode.FIRE)


## Bergwerk: Ein Strahl holt Erz vom Planeten herauf.
func _dig(u: Unit, p: Vector2, rot: float) -> void:
	var c := sim.cell_at(p)
	var at := sim.center_of(c)
	var q := at - p
	if sim.cells[c] == null or sim.cells[c].owner != u.team:
		return
	var far: float = q.length() - sim.cells[c].r * 0.72
	var dir := q.normalized()
	_glow.put(Atlas.BEAM, p + dir * far * 0.5, dir.angle(), far, 15.0, Color(1, 0.6, 0.2, (0.45 + 0.2 * sin(clock * 9.0 + u.id)) * u.fade))
	for i in 3:
		_glow.sprite(Atlas.GLOW, p + dir * far * (1.0 - fmod(clock * 0.45 + i / 3.0, 1.0)), 0, 26.0, Color(1, 0.72, 0.35, 0.9 * u.fade))


func _draw_tower(u: Unit, p: Vector2, rot: float, idx: int, harm: float, bar_h: float) -> void:
	var red := SpriteBatch.RED if u.team == 1 else 0
	var d := u.def
	var done := u.building <= 0.0
	_ships.sprite(Atlas.TW_BASE + red, p, 0.0, d.length * 1.5, Color(1, 1, 1, u.fade * (1.0 if done else 0.55)), u.flash * 0.5, harm if done else 0.0)
	if done:
		_ships.sprite(idx, p, rot, d.length * (1.2 if d.duty == ShipDef.Duty.GUN else 1.35), Color(1, 1, 1, u.fade), u.flash * 0.6)
		if d.duty == ShipDef.Duty.SHIELD:
			var beat := 0.75 + 0.25 * sin(clock * 5.0)
			_glow.sprite(Atlas.GLOW, p, 0, 190.0 * beat, Color(WARP_TINT[u.team] if not u.down else Color(1, 0.35, 0.2), 0.75 * u.fade))
		elif d.duty == ShipDef.Duty.DIG:
			_dig(u, p, rot)
	var c: Color = BAR_TINT[u.team]
	c.a = u.fade
	if not done:
		_bars.put(SpriteBatch.BAR, p + Vector2(0, -d.radius - 26.0 - bar_h), 0, 86.0, bar_h, Color(Kit.GOLD, u.fade), 0.0, 0.0, 1.0 - u.building / d.build_time)
	elif u.hull < u.hull_max or u.shield < u.shield_max:
		_bars.put(SpriteBatch.BAR, p + Vector2(0, -d.radius - 26.0 - bar_h), 0, 86.0, bar_h * 1.5, c, 0.42, u.shield / u.shield_max, u.hull / u.hull_max)
