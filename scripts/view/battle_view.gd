class_name BattleView
extends Node2D
## Zeigt ein Gefecht an und übersetzt Berührungen in Befehle.
## Logik läuft in BattleSim, hier wird nur interpoliert und gezeichnet.

signal ended(outcome: int, left: PackedInt32Array, stats: Dictionary)

const SHOT_TINT := [Color(0.45, 0.9, 1.0), Color(1.0, 0.45, 0.32)]
const TRAIL_TINT := [Color(0.25, 0.75, 1.0, 0.75), Color(1.0, 0.32, 0.25, 0.7)]
const BAR_TINT := [Color("2fe07f"), Color("ff4d55")]
const TAP_SLOP := 16.0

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
var _ground := SpriteBatch.new(96)
var _glow := SpriteBatch.new(900, true)
var _ships := SpriteBatch.new(700)
var _smoke := FxPool.new(260, false)
var _shots := SpriteBatch.new(1100, true)
var _sparks := FxPool.new(900)
var _bars := SpriteBatch.new(520)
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
var _names := {}
var _view_rect := Rect2()
var _end_wait := 0.0


func _ready() -> void:
	sim = BattleSim.new()
	sim.setup(cfg)
	var profile: int = cfg.get("profile", 1)
	ais.append(AiCommander.new(sim, 1, profile, cfg.get("level", 1), cfg.get("seed", 1)))
	if demo:
		ais.append(AiCommander.new(sim, 0, profile + 1, 1, 5))
		sim.teams[0].income_factor = 1.0
	for s in Catalog.SHIPS + [Catalog.DRONE, Catalog.STATION]:
		_names[s] = [Atlas.NAMES["b_" + s.id], Atlas.NAMES["r_" + s.id]]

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
	add_child(back)

	_fog_view.size = Vector2i(int(sim.size.x / 32), int(sim.size.y / 32))
	_fog_view.disable_3d = true
	_fog_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_fog_view.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_fog_view.transparent_bg = false
	var fog_root := Node2D.new()
	fog_root.scale = Vector2.ONE / 32.0
	_fog_batch = SpriteBatch.new(260, true)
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
	for n: Node in [_ground, _glow, _ships, _smoke, _shots, _sparks, _bars, _overlay]:
		add_child(n)
	_overlay.view = self
	add_child(_cam)
	_cam.make_current()
	zoom = 0.62
	cam_pos = Vector2(sim.teams[0].station.pos.x + 560, sim.size.y * 0.5)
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


# ------------------------------------------------------------------ Ablauf

func _process(dt: float) -> void:
	clock += dt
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


func _station_falls() -> void:
	var st := sim.teams[1 - sim.winner].station
	for i in 14:
		_later.append([0.15 * i, st.pos + Vector2.from_angle(randf() * TAU) * randf_range(20, 170), randf_range(90, 210), st.team])
	_later.append([1.7, st.pos, 620.0, st.team])
	_end_wait = 3.2
	if not demo:
		aiming = -1
		cam_pos = cam_pos.lerp(st.pos, 0.6)


## outcome: 1 Sieg, 0 Rückzug, -1 Niederlage
func _finish(outcome: int) -> void:
	if over:
		return
	over = true
	running = false
	var left := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	var part := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
	for u in sim.warships(0):
		part[Catalog.ship_index(u.def.id)] += 1
	for i in 8:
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
				_mode = 1
			else:
				_mode = 4
				_overlay.box_on = false
		elif _touch.has(e.index):
			_touch.erase(e.index)
			if _touch.is_empty():
				if _mode == 1:
					_tap(e.position)
				elif _mode == 3:
					_end_box()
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
		if u.home != null and u.team == 0:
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
		if cp.owner != 0 and cp.pos.distance_to(c) < bs:
			bs = cp.pos.distance_to(c)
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
	var fx: bool = App.settings.effects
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
				_boom(p, a, int(b))
				var tier := int(c)
				if tier >= 2:
					for k in (9 if tier == 2 else 16):
						_later.append([randf_range(0.08, 0.9), p + Vector2.from_angle(randf() * TAU) * randf() * a * 0.42, a * randf_range(0.25, 0.55), int(b)])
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
				_sparks.emit(Atlas.CORE, p, 0, 520, Color(1, 0.8, 0.5), 0.7, FxPool.Mode.FLASH)
				_sparks.emit(Atlas.SHOCK, p, 0, 560, Color(1, 0.55, 0.2), 0.9, FxPool.Mode.WAVE)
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
				if not demo:
					var title: String = ControlPoint.TITLES[int(a)]
					if int(b) == 0:
						hud.toast("%s eingenommen: %s" % [title, ControlPoint.EFFECTS[int(a)]])
						Sfx.play("point", 0.7)
					elif int(c) == 0:
						hud.toast("%s verloren" % title, Kit.RED)
						Sfx.play("alarm", 0.4)
				if int(b) >= 0:
					_sparks.emit(Atlas.RING, p, 0, 560, Kit.TEAM[int(b)], 0.9, FxPool.Mode.WAVE)
			E.ALARM:
				if int(a) == 0 and not demo:
					hud.alarm(p, "Werft wird angegriffen!" if int(b) == ShipDef.Role.STATION else "Bergbaudrohnen unter Beschuss!")
			E.ABILITY:
				if int(b) == 0 and int(a) < 2 and not demo:
					Sfx.play("ability", 0.8)
	sim.events.clear()


func _boom(p: Vector2, size: float, team: int) -> void:
	if not _view_rect.grow(300).has_point(p):
		return
	var tint := Color(1.0, 0.66, 0.35)
	_sparks.emit(Atlas.CORE, p, 0, size * 2.0, tint, 0.38, FxPool.Mode.FLASH)
	_sparks.emit(Atlas.GLOW, p, 0, size * 3.4, SHOT_TINT[team], 0.5, FxPool.Mode.FLASH)
	_sparks.emit(Atlas.SHOCK, p, 0, size * 2.8, tint, 0.55, FxPool.Mode.WAVE)
	if not App.settings.effects:
		return
	var n := clampi(int(size / 9), 4, 18)
	for k in n:
		_sparks.emit(Atlas.BOLT, p, randf() * TAU, clampf(size * 0.35, 14, 50), Color(1, 0.62, 0.25), randf_range(0.35, 0.9), FxPool.Mode.SPARK, size * randf_range(0.6, 1.9))
	for k in clampi(int(size / 30), 1, 5):
		_smoke.emit(Atlas.SMOKE, p + Vector2.from_angle(randf() * TAU) * size * 0.2, randf() * TAU, size * randf_range(0.8, 1.4), Color(0.32, 0.26, 0.26), randf_range(0.8, 1.6), FxPool.Mode.SMOKE, size * 0.3)
	for k in clampi(int(size / 22), 1, 7):
		_smoke.emit(Atlas.B_DEBRIS if team == 0 else Atlas.R_DEBRIS, p, randf() * TAU, clampf(size * randf_range(0.1, 0.22), 7, 34), Color.WHITE, randf_range(0.7, 1.5), FxPool.Mode.SPARK, size * randf_range(0.5, 1.5))


func _run_later(dt: float) -> void:
	for i in range(_later.size() - 1, -1, -1):
		_later[i][0] -= dt
		if _later[i][0] <= 0.0:
			var l: Array = _later[i]
			_later.remove_at(i)
			_boom(l[1], l[2], l[3])
			if l[2] > 80:
				Sfx.play("boom_m" if l[2] < 400 else "boom_l", _loud(l[1]) * 0.6)
			if l[2] > 400:
				_shake = 1.2
				Sfx.buzz(220)


# ------------------------------------------------------------------ Zeichnen

func _draw_world(k: float, dt: float) -> void:
	for b: SpriteBatch in [_ground, _glow, _ships, _shots, _bars, _fog_batch]:
		b.begin()
	var vr := _view_rect.grow(170)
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
			_ground.sprite(Atlas.RELAY, cp.pos, clock * 0.05, 215.0, Color.WHITE.lerp(col, 0.75))
			_glow.sprite(Atlas.GLOW, cp.pos, 0, 250.0, Color(col, 0.35))
		if cp.owner == 0:
			_fog_batch.put(Atlas.GLOW, cp.pos, 0, 2100, 2100, Color.WHITE)
	var bar_h := clampf(4.2 / zoom, 4.5, 11.0)
	var small_bars := zoom > 0.34
	# Große zuerst: Jäger und Korvetten fliegen sichtbar darüber.
	for layer in 4:
		var tier := 3 - layer
		for u in sim.units:
			if u.def.tier != tier:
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
			var ids: Array = _names[d]
			if tier < 3:
				var go := u.vel.length() / d.speed
				if go > 0.08:
					var tl := d.length * (0.35 + 0.75 * go) * (1.5 if tier == 0 else 1.0)
					var tc: Color = TRAIL_TINT[u.team]
					tc.a *= u.fade * minf(1.0, go * 1.4)
					_glow.put(Atlas.TRAIL, p - Vector2.from_angle(rot) * (d.length * 0.44 + tl * 0.5), rot, tl, d.radius * 1.15, tc)
			else:
				_glow.sprite(Atlas.GLOW, p, 0, 560.0, Color(TRAIL_TINT[u.team], 0.22))
			if u.selected:
				_glow.sprite(Atlas.RING, p, 0, d.length * 1.12 + 14.0, Color(0.5, 1.0, 0.75, 0.75))
			_ships.sprite(ids[u.team], p, rot, d.length * 1.12, Color(1, 1, 1, u.fade), u.flash * 0.6)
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
				_ships.sprite(Atlas.B_ROCKET if sim.shot_team[i] == 0 else Atlas.R_ROCKET, p, a, 22)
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
	for b: SpriteBatch in [_ground, _glow, _ships, _shots, _bars, _fog_batch]:
		b.end()
