class_name BattleView
extends Node2D
## Zeigt ein Gefecht an und übersetzt Berührungen in Befehle.
## Logik läuft in BattleSim, hier wird nur interpoliert und gezeichnet.

signal ended(outcome: int, left: PackedInt32Array, stats: Dictionary)

const SHOT_TINT := [Color(0.45, 0.9, 1.0), Color(1.0, 0.45, 0.32)]
const TRAIL_TINT := [Color(0.25, 0.75, 1.0, 0.75), Color(1.0, 0.32, 0.25, 0.7)]
const BAR_TINT := [Color("2fe07f"), Color("ff4d55")]
const TAP_SLOP := 16.0
## Wert von aiming, während der Spieler einen Sammelpunkt setzt.
const AIM_RALLY := 100

var cfg := {}
var demo := false
var sim: BattleSim
var ais: Array[AiCommander] = []
var running := false
var speed := 1.0
var acc := 0.0
var selection: Array[Unit] = []
var formation := Formation.Type.LINE
var aiming := -1                ## Fähigkeit, die auf einen Zielpunkt wartet
var placing := -1               ## Turmart, die gerade gesetzt wird
var box_mode := false
var zoom := 0.6
var cam_pos := Vector2.ZERO
var hud: Hud
var over := false
var clock := 0.0

var _cam := Camera2D.new()
var _space := ColorRect.new()
var _fog_view := SubViewport.new()
var _fog_batch: SpriteBatch
var _planet := Sprite2D.new()
var _sectors := SectorLayer.new()
var _ground := SpriteBatch.new(460)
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
var _later: Array = []          ## verzögerte Folgeexplosionen [Zeit, Ort, Größe, Team]
var _shake := 0.0
var _touch := {}
var _press := Vector2.ZERO
var _press_at := 0
var _mode := 0                  ## 0 nichts, 1 möglich Tippen, 2 Schieben, 3 Rahmen, 4 Zoomen
var _inertia := Vector2.ZERO
var _tap_at := 0
var _tap_unit: Unit
var _ids := {}                  ## Bauplan -> Bildnummer
var _stones: Array = []         ## Brocken der Asteroidenfelder [Ort, Drehung, Größe, Bild]
var _wrecks: Array[Wreck] = []
var _view_rect := Rect2()
var _end_wait := 0.0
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
	sim = BattleSim.new()
	sim.setup(cfg)
	var profile: int = cfg.get("profile", 1)
	ais.append(AiCommander.new(sim, 1, profile, cfg.get("level", 1), cfg.get("seed", 1)))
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
	m.set_shader_parameter("tint", cfg.map.tint)
	_space.material = m
	back.add_child(_space)
	_planet.texture = load("res://assets/planet_%s.webp" % sim.map.planet)
	_planet.modulate = Color(0.80, 0.80, 0.84)   # Schiffe davor sollen klar hervortreten
	back.add_child(_planet)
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
		fog.size = sim.size
		fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fm := ShaderMaterial.new()
		fm.shader = preload("res://scripts/view/fog.gdshader")
		fm.set_shader_parameter("sight", _fog_view.get_texture())
		fog.material = fm
		add_child(fog)
	_sectors.sim = sim
	for n: Node in [_sectors, _ground, _clouds, _glow, _ships, _veil, _smoke, _shots, _sparks, _bars, _overlay]:
		add_child(n)
	_overlay.view = self
	add_child(_cam)
	_cam.make_current()
	zoom = 0.62
	cam_pos = sim.teams[0].station.pos + Vector2(420, 0)
	if demo:
		zoom = 0.42
		cam_pos = sim.size * 0.5
	else:
		hud = Hud.new()
		hud.view = self
		add_child(hud)
	running = true


func _exit_tree() -> void:
	sim.dispose()


func _scatter_stones() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = sim.map.field_seed
	for z in sim.zones:
		if z.kind == Zone.Kind.BELT:
			for i in 34:
				var far := sqrt(g.randf())
				_stones.append([z.pos + Vector2.from_angle(g.randf() * TAU) * z.r * far, g.randf_range(-0.25, 0.25),
					g.randf_range(26, 104) * (1.25 - far * 0.6), Atlas.STONE0 + g.randi() % 3])


# ------------------------------------------------------------------ Ablauf

func _process(dt: float) -> void:
	clock += dt
	_watch_pace(dt)
	if running and _end_wait <= 0.0:
		acc = minf(acc + dt * speed, 0.15)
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
	var fx_dt := dt if running else 0.0
	_sparks.advance(fx_dt)
	_smoke.advance(fx_dt)
	_run_later(fx_dt)
	_update_camera(dt)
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
	var left := PackedInt32Array()
	left.resize(Catalog.SHIPS.size())
	var part := left.duplicate()
	for u in sim.warships(0):
		part[Catalog.ship_index(u.def.id)] += 1
	for i in left.size():
		left[i] = ceili(part[i] / float(Catalog.SHIPS[i].count))
	for i in sim.teams[0].reserve:
		left[i] += 1
	var a := sim.teams[0]
	ended.emit(outcome, left, {"time": sim.time, "built": a.built, "lost": a.lost, "kills": a.kills, "mined": a.mined, "damage": a.damage})


func give_up() -> void:
	_finish(0)


# ------------------------------------------------------------------ Kamera

func _update_camera(dt: float) -> void:
	var vs := get_viewport_rect().size
	if demo:
		cam_pos = sim.size * 0.5 + Vector2(sin(clock * 0.05) * 700, cos(clock * 0.037) * 260)
	if _touch.is_empty():
		cam_pos += _inertia * dt
		_inertia *= pow(0.02, dt)
	var zmin := maxf(vs.y / (sim.size.y + 500), vs.x / (sim.size.x + 500))
	zoom = clampf(zoom, minf(zmin, 0.45), 1.7)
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
	var far := (sim.map.planet_at * sim.size - _cam.position) * 0.22 * (0.45 + zoom * 0.55)
	_planet.position = vs * 0.5 + far
	_planet.scale = Vector2.ONE * (0.62 + zoom * 0.42) * vs.y / 720.0


func to_world(p: Vector2) -> Vector2:
	return cam_pos + (p - get_viewport_rect().size * 0.5) / zoom


func _zoom_at(p: Vector2, factor: float) -> void:
	var before := to_world(p)
	zoom = clampf(zoom * factor, 0.2, 1.7)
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
				_mode = 1 if placing < 0 else 6
				_ghost(e.position)
			else:
				_mode = 4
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
		_mark(sim.teams[0].rally, Kit.GREEN)
		hud.toast("Neue Schiffe sammeln sich jetzt hier", Kit.GREEN, 2.0)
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
	var sel := selected()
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
				var tint: Color = SHOT_TINT[int(b)]
				_sparks.emit(Atlas.CORE, p, 0, a * 2.0, tint, 0.45, FxPool.Mode.FLASH)
				_sparks.emit(Atlas.SHOCK, p, 0, a * 2.2, tint, 0.6, FxPool.Mode.WAVE)
				Sfx.play("jump", _loud(p))
			E.UPGRADE:
				if int(b) == 0 and not demo:
					Sfx.play("upgrade", 0.7)
					_sparks.emit(Atlas.RING, p, 0, 640, Kit.CYAN, 1.0, FxPool.Mode.WAVE)
					hud.toast("%s Stufe %d fertig" % [Catalog.UPGRADES[int(a)].title, int(c)])
			E.BUILT:
				if int(b) == 0 and not demo:
					Sfx.play("built", 0.4)
			E.POINT:
				_sectors.queue_redraw()
				if not demo:
					var name := sim.cell_name(sim.cell_at(p))
					if int(b) == 0:
						hud.toast("Quadrant %s erobert: %s, %s" % [name, ControlPoint.TITLES[int(a)], ControlPoint.EFFECTS[int(a)]], Kit.GREEN)
						Sfx.play("point", 0.7)
					elif int(c) == 0:
						hud.toast("Quadrant %s verloren" % name, Kit.RED)
						Sfx.play("alarm", 0.4)
				if int(b) >= 0:
					_sparks.emit(Atlas.RING, p, 0, 560, Kit.TEAM[int(b)], 0.9, FxPool.Mode.WAVE)
					_sparks.emit(Atlas.SHOCK, p, 0, 1100, Color(Kit.TEAM[int(b)], 0.5), 1.1, FxPool.Mode.WAVE)
			E.CUT:
				_sectors.queue_redraw()
				if int(a) == 0 and not demo:
					hud.alarm(p, "Quadrant %s ist abgeschnitten und bringt nichts mehr ein" % sim.cell_name(sim.cell_at(p)))
			E.RANK:
				if int(a) == 0 and not demo:
					var fresh := []
					for d in sim.teams[0].ships:
						if d.rank == int(b):
							fresh.append(d.title)
					hud.toast("Rang %d erreicht! Neu: %s" % [int(b), ", ".join(fresh)], Kit.GOLD, 5.0)
					Sfx.play("upgrade", 0.9, 0.8)
					_sparks.emit(Atlas.RING, p, 0, 760, Kit.GOLD, 1.2, FxPool.Mode.WAVE)
			E.TOWER:
				if on:
					_sparks.emit(Atlas.RING, p, 0, 220, Kit.TEAM[int(b)], 0.6, FxPool.Mode.WAVE)
				if int(b) == 0 and not demo:
					Sfx.play("built", 0.5)
			E.ALARM:
				if int(a) == 0 and not demo:
					hud.alarm(p, {ShipDef.Role.STATION: "Werft wird angegriffen!", ShipDef.Role.TOWER: "Türme unter Beschuss!"}.get(int(b), "Bergbaudrohnen unter Beschuss!"))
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
	for cp in sim.points:
		if vr.has_point(cp.pos):
			var col := Kit.team_color(cp.owner)
			var live := cp.owner < 0 or cp.linked
			_ground.sprite(Atlas.RELAY, cp.pos, clock * 0.05, 215.0, Color.WHITE.lerp(col, 0.75 if live else 0.3).darkened(0.0 if live else 0.45))
			if live:
				_glow.sprite(Atlas.GLOW, cp.pos, 0, 250.0, Color(col, 0.35))
		if cp.owner == 0:
			_fog_batch.put(Atlas.GLOW, cp.pos, 0, 2100, 2100, Color.WHITE)
	var bar_h := clampf(4.2 / zoom, 4.5, 11.0)
	var small_bars := zoom > 0.34
	var fx: bool = _rich() and dt > 0.0
	# Große zuerst: Jäger und Korvetten fliegen sichtbar darüber.
	for layer in 4:
		var tier := 3 - layer
		for u in sim.units:
			if u.def.tier != tier or not u.alive:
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
			if tier == 3 or u.home != null or (tier == 0 and not small_bars and not u.selected):
				continue
			var bw := clampf(d.length * 0.82, 24.0, 170.0)
			var bc: Color = BAR_TINT[u.team]
			bc.a = u.fade
			var split := 0.42 if u.shield_max > 0.0 else 0.0
			_bars.put(SpriteBatch.BAR, p + Vector2(0, -d.radius - 9.0 - bar_h), 0, bw, bar_h * (1.5 if split > 0.0 else 1.0), bc, split, u.shield / maxf(1.0, u.shield_max), u.hull / u.hull_max)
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
	for b: Array in _stones:
		if vr.has_point(b[0]):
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


func _draw_tower(u: Unit, p: Vector2, rot: float, idx: int, harm: float, bar_h: float) -> void:
	var red := SpriteBatch.RED if u.team == 1 else 0
	var d := u.def
	var done := u.building <= 0.0
	_ships.sprite(Atlas.TW_BASE + red, p, 0.0, d.length * 1.5, Color(1, 1, 1, u.fade * (1.0 if done else 0.55)), u.flash * 0.5, harm if done else 0.0)
	if done:
		_ships.sprite(idx, p, rot, d.length * 1.2, Color(1, 1, 1, u.fade), u.flash * 0.6)
	var c: Color = BAR_TINT[u.team]
	c.a = u.fade
	if not done:
		_bars.put(SpriteBatch.BAR, p + Vector2(0, -d.radius - 26.0 - bar_h), 0, 86.0, bar_h, Color(Kit.GOLD, u.fade), 0.0, 0.0, 1.0 - u.building / d.build_time)
	elif u.hull < u.hull_max or u.shield < u.shield_max:
		_bars.put(SpriteBatch.BAR, p + Vector2(0, -d.radius - 26.0 - bar_h), 0, 86.0, bar_h * 1.5, c, 0.42, u.shield / u.shield_max, u.hull / u.hull_max)
