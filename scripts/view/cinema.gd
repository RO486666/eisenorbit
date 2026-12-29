class_name Cinema
extends CanvasLayer
## Kinomodus: Die Leisten verschwinden, eine Regie wählt Motive und führt die Kamera.
## Sie wechselt ständig die Entfernung: weite Totale, Fahrt an der Flotte, Nahaufnahme, Überflug dicht über große Rümpfe.
## In Ruhe sind die Einstellungen lang, im Kampf kommen schnelle Schnitte mittendrin.
## Das Gefecht läuft weiter. Ein Tipp schneidet zum nächsten Motiv, die Taste oben rechts beendet den Film.

enum Shot { CHASE, FLYBY, DUEL, FLEET, WORLD, FALL, ARRIVE,
	SKIM,      ## ganz dicht über einen großen Rumpf hinweg
	REVEAL,    ## beginnt auf dem Schiff und zieht auf, bis man alles sieht
	DIVE,      ## stürzt aus der Weite auf ein Schiff herab
	TOTAL,     ## von weitem über das ganze Geschehen
	WING }     ## mit einem Jäger durch den Kampf
## Entfernung am Anfang und am Ende jeder Einstellung, 0 fern bis 3 ganz nah. Ein Schnitt wechselt sie immer.
const RANGE := {Shot.CHASE: [2, 2], Shot.FLYBY: [2, 2], Shot.DUEL: [1, 1], Shot.FLEET: [1, 1], Shot.WORLD: [1, 1], Shot.FALL: [2, 2], Shot.ARRIVE: [1, 1],
	Shot.SKIM: [3, 3], Shot.REVEAL: [3, 0], Shot.DIVE: [0, 2], Shot.TOTAL: [0, 0], Shot.WING: [2, 2]}
## Wie gern die Regie sie nimmt, in Ruhe und im Kampf
const TASTE := {Shot.SKIM: [1.4, 1.1], Shot.REVEAL: [1.0, 1.0], Shot.DIVE: [0.8, 0.8], Shot.TOTAL: [1.0, 0.9], Shot.FLEET: [1.0, 0.0],
	Shot.WORLD: [0.9, 0.0], Shot.FLYBY: [1.1, 0.4], Shot.CHASE: [0.8, 1.1], Shot.DUEL: [0.0, 1.5], Shot.WING: [0.0, 1.2]}
const LONG := {Shot.SKIM: 1.15, Shot.REVEAL: 1.0, Shot.DIVE: 0.8, Shot.WING: 0.85, Shot.FLEET: 1.25}
const BAR := 0.105          ## Höhe der schwarzen Balken, Anteil am Bild
const NEAR := 2.3           ## so nah kommt die Kamera bei Nahaufnahmen
const TOUCH := 4.4          ## und beim Überflug
const BIG := 120.0          ## ab dieser Länge lohnt ein Überflug
const CALM := Vector2(9.0, 13.0)   ## Länge einer Einstellung in Sekunden
const HOT := Vector2(4.5, 7.5)

var view: BattleView
var on := false               ## läuft gerade
var roll := 0.0             ## leichte Neigung der Kamera
var time_scale := 1.0       ## Zeitlupe, wenn ein großes Schiff fällt

var _shot := Shot.CHASE
var _star: Unit             ## wen die Kamera begleitet
var _foil: Unit             ## sein Gegner
var _world := Vector2.ZERO
var _world_r := 400.0
var _t := 0.0
var _long := 8.0
var _side := 1.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _pull := Vector2.ZERO   ## dorthin rückt der Ausschnitt, wo am meisten los ist
var _since := 9.0          ## Sekunden seit der letzten Zeitlupe
var _z0 := 1.0             ## Vergrößerung am Anfang eines Sturzflugs
var _seen: Array[Unit] = [] ## zuletzt gezeigt, damit es abwechselt
var _used: Array[int] = []  ## letzte Einstellungen, die neueste vorn
var _black := 0.0           ## kurze Schwarzblende beim Schnitt
var _open := 0.0            ## Balken fahren ein
var _before := []
var _dust := PackedVector3Array()
var _drift := Vector2.ZERO
var _last := Vector2.ZERO
var _root := Control.new()
var _exit: UiButton


func _init(v: BattleView) -> void:
	view = v
	layer = 6
	visible = false
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.draw.connect(_paint)
	_root.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT and _open > 0.6:
			_cut())
	add_child(_root)
	_exit = UiButton.new("", Atlas.IC_CLOSE, stop)
	_exit.accent = Kit.LINE
	_root.add_child(_exit)
	for i in 34:
		_dust.append(Vector3(randf(), randf(), randf()))


func start() -> void:
	if on or view.over:
		return
	on = true
	visible = true
	_open = 0.0
	_seen.clear()
	_before = [view.cam_pos, view.zoom]
	view.stop_glide()
	view.input.cancel()
	view.input.inertia = Vector2.ZERO
	_show(false)
	_used.clear()
	_cut(Shot.DIVE)   # Der Film beginnt dort, wo man gerade hinschaut.


func stop() -> void:
	if not on:
		return
	on = false
	visible = false
	time_scale = 1.0
	roll = 0.0
	_show(true)
	view.cam_pos = _before[0]
	view.zoom = _before[1]


## Im Film stören Balken, Schilder und Grenzen.
func _show(yes: bool) -> void:
	view.hud.visible = yes
	for n: CanvasItem in [view._bars, view._overlay, view._sectors]:
		n.visible = yes


# ------------------------------------------------------------------ Regie

## Nächstes Motiv. first: Der Film beginnt damit, ohne Schnitt.
func _cut(first := -1) -> void:
	_t = 0.0
	time_scale = 1.0
	_side = 1.0 if randf() < 0.5 else -1.0
	roll = _side * randf_range(0.015, 0.05)
	_foil = null
	_star = _pick(func(_u: Unit) -> bool: return true)
	var fight := _star != null and _star.target != null and _star.target.alive
	_shot = (_choose(fight) if first < 0 else first) as Shot
	if _star == null and _shot != Shot.WORLD:
		_shot = Shot.WORLD
	var lim := HOT if fight else CALM
	_long = randf_range(lim.x, lim.y) * LONG.get(_shot, 1.0)
	match _shot:
		Shot.WORLD:
			_frame_world()
		Shot.SKIM:
			_star = _pick(func(u: Unit) -> bool: return u.def.length >= BIG)
			_long = maxf(_long, 6.5)
			roll *= 2.0
		Shot.WING:
			_star = _fighter()
		Shot.DUEL:
			_foil = _star.target
		Shot.FLEET:
			_frame_fleet()
		Shot.TOTAL, Shot.REVEAL:
			_frame_all(fight)
		Shot.FLYBY:   # Die Kamera wartet vor dem Schiff, es zieht vorbei.
			var dir := Vector2.from_angle(_star.rot)
			_from = _star.pos + _star.vel * _long * 0.5 + dir.orthogonal() * _side * (_star.def.radius * 0.5 + 40.0)
	_used.push_front(_shot)
	if _used.size() > 6:
		_used.pop_back()
	if _star != null:
		_seen.push_front(_star)
		if _seen.size() > 5:
			_seen.pop_back()
	if first >= 0:
		_from = view.cam_pos
		_z0 = view.zoom
		return
	_black = 1.0
	if _shot == Shot.DIVE:
		_from = _star.pos + Vector2.from_angle(randf() * TAU) * 500.0
		_z0 = 0.42 * view.get_viewport_rect().size.y / 720.0
	_go(0.0, true)


## Wählt eine Einstellung, die es gerade geben kann. Was lange nicht dran war, ist wahrscheinlicher.
func _choose(fight: bool) -> int:
	var mood := 1 if fight else 0
	var sum := 0.0
	var odds := {}
	for k: int in TASTE:
		var w: float = TASTE[k][mood]
		if w <= 0.0 or not _possible(k):
			continue
		if not _used.is_empty() and RANGE[k][0] == RANGE[_used[0]][1]:
			w *= 0.04   # gleiche Entfernung wie eben: kein richtiger Schnitt
		var at := _used.find(k)
		if at >= 0:
			w *= 0.15 * at
		odds[k] = w
		sum += w
	var dice := randf() * sum
	for k: int in odds:
		dice -= odds[k]
		if dice <= 0.0:
			return k
	return Shot.CHASE if _star != null else Shot.WORLD


func _possible(shot: int) -> bool:
	match shot:
		Shot.WORLD:
			return true
		Shot.SKIM:
			return view.sim.units.any(func(u: Unit) -> bool: return _fits(u) and u.def.length >= BIG)
		Shot.WING:
			return _fighter() != null
		Shot.FLYBY:
			return _star != null and _star.vel.length() > 25.0
		Shot.DUEL:
			return _star != null and _star.target != null and _star.target.alive and _star.pos.distance_to(_star.target.pos) < 900.0
		Shot.FLEET:
			return _star != null and _frame_fleet()
	return _star != null


## Das sehenswerteste Schiff, für das ok gilt.
func _pick(ok: Callable) -> Unit:
	var out: Unit = null
	var best := -INF
	for u in view.sim.units:
		if _fits(u) and ok.call(u):
			var s := _heat(u)
			if s > best:
				best = s
				out = u
	return out


## Ein Jäger, der gerade angreift, möglichst nahe an großen Schiffen.
func _fighter() -> Unit:
	var out: Unit = null
	var best := -INF
	for u in view.sim.units:
		if u.alive and u.warp <= 0.0 and u.shown() and u.def.role == ShipDef.Role.WARSHIP and u.def.row == 0 and u.target != null and u.target.alive:
			var s := randf() + u.target.def.tier * 0.8 - (3.0 if _seen.has(u) else 0.0)
			if s > best:
				best = s
				out = u
	return out


func _fits(u: Unit) -> bool:
	return u.alive and u.warp <= 0.0 and u.shown() and u.def.role == ShipDef.Role.WARSHIP and u.home == null


## Wie sehenswert ist dieses Schiff gerade?
func _heat(u: Unit) -> float:
	var s := randf() * 1.6 + u.def.tier * 0.8 + (0.5 if u.side == view.sim.eye else 0.0)
	if u.target != null and u.target.alive:
		s += 2.5
		if u.def.tier > 0 and u.hull < u.hull_max * 0.3:
			s += 1.5
	elif u.vel.length() > 25.0:
		s += 0.8
	var at := _seen.find(u)
	return s - (4.0 - at * 0.5 if at >= 0 else 0.0)


## Fahrt an der ganzen Flotte entlang, vom einen Ende zum anderen.
func _frame_fleet() -> bool:
	var list: Array[Unit] = []
	for u in view.sim.units:
		if u.side == _star.side and _fits(u) and u.def.row > 0 and u.pos.distance_to(_star.pos) < 900.0:
			list.append(u)
	if list.size() < 5:
		return false
	var a := _star
	var b := _star
	for u in list:   # die beiden, die am weitesten auseinander liegen
		if u.pos.distance_to(_star.pos) > a.pos.distance_to(_star.pos):
			a = u
	for u in list:
		if u.pos.distance_to(a.pos) > b.pos.distance_to(a.pos):
			b = u
	_from = a.pos - _star.pos   # neben dem Leitschiff her, falls sie fliegen
	_to = b.pos - _star.pos
	return true


## Mitte und Ausdehnung des Geschehens rund um das Leitschiff, für den Blick von weitem.
func _frame_all(fight: bool) -> void:
	var box := Rect2(_star.pos, Vector2.ZERO)
	for u in view.sim.units:
		if _fits(u) and u.pos.distance_to(_star.pos) < 1300.0 and (not fight or u.target != null):
			box = box.expand(u.pos)
	_world = box.get_center()
	_world_r = clampf(maxf(box.size.x * 0.5, box.size.y), 1150.0, 2200.0)


func _frame_world() -> void:
	var sim := view.sim
	var spots: Array = [[sim.teams[sim.me].station.pos, 380.0]]
	for cp in sim.points:
		if cp.owner >= 0 and sim.teams[cp.owner].side == sim.eye:
			spots.append([cp.pos, cp.r])
	var pick: Array = spots[randi() % spots.size()]
	_world = pick[0]
	_world_r = pick[1]


## Ein großes Schiff bricht auseinander: Die Regie bleibt dran und dreht die Zeit herunter.
func fall(p: Vector2, length: float, tier: int) -> void:
	if on and _shot != Shot.FALL and _since > 9.0 and (tier >= 2 or (tier == 1 and _shot in [Shot.CHASE, Shot.DUEL, Shot.FLYBY])) and p.distance_to(view.cam_pos) < (700.0 if tier >= 2 else 260.0):
		_shot = Shot.FALL
		_world = p
		_world_r = length
		_t = 0.0
		_long = 4.0
		_since = 0.0
		time_scale = 0.35


## Schiffe kommen aus dem Hyperraum: hinsehen, wenn gerade nichts Besseres läuft.
func arrive(p: Vector2, length: float, team: int) -> void:
	if on and view.sim.teams[team].side == view.sim.eye and length > 90.0 and _t > 2.5 and _shot not in [Shot.DUEL, Shot.FALL, Shot.ARRIVE, Shot.DIVE] and (_star == null or _star.target == null):
		_shot = Shot.ARRIVE
		_world = p
		_world_r = length
		_t = 0.0
		_long = 4.5
		_black = 1.0
		_go(0.0, true)


# ------------------------------------------------------------------ Kamera

## Führt die Kamera. Liefert den Ort und die Vergrößerung für diesen Augenblick.
func step(dt: float) -> void:
	_t += dt
	_since += dt
	_open = minf(1.0, _open + dt * 2.0)
	_black = maxf(0.0, _black - dt * 3.5)
	if _shot == Shot.FALL and _t > 1.8:
		time_scale = move_toward(time_scale, 1.0, dt * 0.9)
	var lost := _shot not in [Shot.WORLD, Shot.FALL, Shot.ARRIVE, Shot.TOTAL] and (_star == null or not _star.alive or not _star.shown())
	if _t >= _long or lost:
		_cut()
	_go(dt, false)
	var move := (view.cam_pos - _last) * view.zoom
	_drift = _drift.lerp(move / maxf(dt, 0.004) if move.length() < 400.0 else Vector2.ZERO, 0.2)
	_last = view.cam_pos
	_root.queue_redraw()


func _go(dt: float, jump: bool) -> void:
	var f := clampf(_t / _long, 0.0, 1.0)
	var soft := f * f * (3.0 - 2.0 * f)
	var vs := view.get_viewport_rect().size
	var unit := vs.y / 720.0
	var to := view.cam_pos
	var z := view.zoom
	match _shot:
		Shot.CHASE:   # langsam am Rumpf entlang, vom Heck zum Bug
			var dir := Vector2.from_angle(_star.rot)
			var l := _star.def.length
			to = _where(_star) + dir * l * lerpf(-0.45, 0.35, soft) + dir.orthogonal() * _side * l * 0.12 + _busy(jump, dt)
			z = lerpf(1.0, 1.18, soft) * _close(l, 0.72) * unit
		Shot.FLYBY:   # Kamera steht und schwenkt mit
			to = _from.lerp(_where(_star), 0.42)
			z = lerpf(0.92, 1.12, sin(f * PI)) * _close(_star.def.length, 0.60) * unit
		Shot.DUEL:   # beide im Bild, dann immer dichter heran
			var a := _where(_star)
			var b := _where(_foil) if _foil != null and _foil.alive else a + Vector2.from_angle(_star.rot) * 300.0
			to = a.lerp(b, lerpf(0.5, 0.30, soft))
			z = clampf(vs.x * 0.62 / maxf(a.distance_to(b), 240.0), 0.75 * unit, NEAR * unit) * lerpf(1.0, 1.25, soft)
		Shot.FLEET:
			to = _where(_star) + _from.lerp(_to, lerpf(0.06, 0.94, soft))
			z = lerpf(1.5, 1.15, sin(f * PI)) * unit
		Shot.ARRIVE:
			to = _world
			z = lerpf(0.9, 1.1, soft) * _close(_world_r, 0.42) * unit
		Shot.WORLD:   # weit über einen Planeten hinweg
			to = _world + Vector2(lerpf(-1.0, 1.0, soft) * _side * _world_r * 0.9, lerpf(0.5, -0.1, soft) * _world_r)
			z = lerpf(0.95, 1.25, soft) * unit
		Shot.SKIM:   # so dicht, dass der Rumpf nicht ins Bild passt, vom Heck bis über den Bug
			var l := _star.def.length
			var dir := HullBatch.lay(Vector2.from_angle(_star.rot))
			to = _where(_star) + dir * l * lerpf(-0.50, 0.46, lerpf(f, soft, 0.5)) * _way() + dir.orthogonal() * _star.def.beam * 0.35 * sin(f * PI) * _side
			z = clampf(vs.x / unit * 1.9 / l, NEAR, TOUCH) * lerpf(1.06, 0.94, soft) * unit
		Shot.REVEAL:   # kurz ganz nah, dann immer schneller zurück
			var g := smoothstep(0.16, 1.0, f)
			var far := vs.x / unit * 0.40 / _world_r
			to = (_where(_star) + Vector2.from_angle(_star.rot) * _star.def.length * 0.30).lerp(_world, smoothstep(0.1, 0.9, g))
			z = TOUCH * pow(far / TOUCH, g) * unit
		Shot.DIVE:
			var g := smoothstep(0.0, 0.8, f)
			to = _from.lerp(_where(_star), smoothstep(0.0, 0.55, f))
			z = _z0 * pow(_close(_star.def.length, 0.7) * unit / _z0, g) * lerpf(1.0, 1.06, f)
		Shot.TOTAL:
			to = _world + Vector2(lerpf(-0.30, 0.30, f) * _side, lerpf(0.10, -0.10, f)) * _world_r
			z = vs.x / _world_r * lerpf(0.36, 0.42, soft)
		Shot.WING:   # legt sich mit dem Jäger in die Kurve
			var turn := wrapf(_star.rot - _star.prev_rot, -PI, PI) / BattleSim.STEP
			roll = lerpf(roll, clampf(turn * 0.08, -0.16, 0.16), 1.0 - exp(-dt * 2.0))
			to = _where(_star) + _star.vel * 0.45
			z = lerpf(1.55, 1.95, soft) * unit
		Shot.FALL:
			to = _world
			z = lerpf(1.0, 1.3, soft) * _close(_world_r, 0.55) * unit
	var k := 1.0 if jump else 1.0 - exp(-dt * 5.0)
	view.cam_pos = view.cam_pos.lerp(to, k)
	view.zoom = lerpf(view.zoom, z, k)
	if jump:
		_last = view.cam_pos


## Rückt den Ausschnitt ein Stück dorthin, wo rundum die meisten Schiffe sind.
func _busy(jump: bool, dt: float) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0.0
	for u in view.sim.units:
		if u != _star and u.alive and u.shown() and u.warp <= 0.0:
			var d := u.pos - _star.pos
			if d.length_squared() < 640000.0:
				var w := 1.0 + u.def.tier + (2.0 if u == _star.target else 0.0)
				sum += d * w
				n += w
	var want := (sum / maxf(n, 1.0) * 0.45).limit_length(150.0)
	_pull = want if jump else _pull.lerp(want, 1.0 - exp(-dt * 0.7))
	return _pull


## Vergrößerung, bei der ein Schiff dieser Länge den Anteil part der Bildbreite füllt.
func _close(l: float, part: float) -> float:
	return clampf(1280.0 * part / l, 1.1, NEAR)


## Überflug mal vom Heck zum Bug, mal andersherum.
func _way() -> float:
	return 1.0 if roll * _side > 0.0 and _star.id % 2 == 0 else -1.0


func _where(u: Unit) -> Vector2:
	return u.prev_pos.lerp(u.pos, clampf(view.acc / BattleSim.STEP, 0.0, 1.0))


# ------------------------------------------------------------------ Bild

func _paint() -> void:
	var s := _root.size
	# Staub dicht vor der Linse zieht gegen die Kamerafahrt vorbei.
	for d in _dust:
		var near := 1.4 + d.z * 2.6
		var p := Vector2(fposmod(d.x * s.x - view.cam_pos.x * view.zoom * near, s.x + 160.0) - 80.0, fposmod(d.y * s.y - view.cam_pos.y * view.zoom * near, s.y + 160.0) - 80.0)
		var tail := (_drift * near * 0.03).limit_length(90.0)
		_root.draw_line(p, p + tail + Vector2(1.5, 0), Color(0.85, 0.93, 1.0, 0.05 + 0.11 * d.z), 1.0 + d.z * 1.6, true)
	# Dunkler Rand
	var dark := Color(0, 0, 0, 0.55)
	var none := Color(0, 0, 0, 0)
	var w := s.x * 0.16
	_root.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, s.y), Vector2(0, s.y)]), PackedColorArray([dark, none, none, dark]))
	_root.draw_polygon(PackedVector2Array([Vector2(s.x - w, 0), Vector2(s.x, 0), s, Vector2(s.x - w, s.y)]), PackedColorArray([none, dark, dark, none]))
	var h := s.y * BAR * (1.0 - pow(1.0 - _open, 3.0))
	_root.draw_rect(Rect2(0, 0, s.x, h), Color.BLACK)
	_root.draw_rect(Rect2(0, s.y - h, s.x, h), Color.BLACK)
	var k := App.hud_scale()
	var m := App.margins()
	if _black > 0.0:
		_root.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, _black * 0.9))
	var a := clampf(minf(_t * 1.5, (4.5 - _t) * 1.2), 0.0, 1.0)
	if a > 0.0 and _shot in [Shot.CHASE, Shot.FLYBY, Shot.DUEL, Shot.SKIM, Shot.REVEAL, Shot.DIVE] and _star != null:
		_root.draw_set_transform(Vector2(m.x + 30.0 * k, s.y - h * 0.5), 0.0, Vector2(k, k))
		Kit.text(_root, _star.def.title.to_upper(), Vector2(0, 9), 26, Color(Kit.TEXT, a), 0, Kit.TITLE)
		_root.draw_set_transform(Vector2.ZERO)
	_root.draw_set_transform(Vector2(s.x - m.z - 30.0 * k, s.y - h * 0.5), 0.0, Vector2(k, k))
	Kit.text(_root, "Tippen für den nächsten Schnitt", Vector2(0, 6), 16, Color(Kit.DIM, 0.8 * clampf(5.0 - _t, 0.0, 1.0) if _seen.size() < 3 else 0.0), 2)
	_root.draw_set_transform(Vector2.ZERO)
	_exit.scale = Vector2(k, k)
	_exit.size = Vector2(54, 44)
	_exit.position = Vector2(s.x - m.z - 66.0 * k, m.y + 8.0 * k)
