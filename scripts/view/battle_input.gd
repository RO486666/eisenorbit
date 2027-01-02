class_name BattleInput
extends Node
## Übersetzt Berührungen auf dem Schlachtfeld in Befehle.
##
## Ein Finger: tippen wählt aus oder schickt los, wischen schiebt die Karte, auf freier Fläche halten
## zieht einen Rahmen auf. Auf einem eigenen Schiff halten und dann ziehen gibt ihm ein Ziel.
## Zwei Finger zoomen. Aus den Leisten gezogene Ziele (Hyperraum, Verbände, Module, Aufträge) kommen
## über pull_warp(), pull_order() und drop().
##
## Am PC (Desk.on) wählt die linke Maustaste aus und zieht Rahmen, die rechte gibt Befehle, und was
## gesetzt werden soll, folgt schon vor dem Klick dem Mauszeiger (hover).
##
## Beim Zielen gilt überall dasselbe: Geisterschiffe schweben über dem Finger. Hält er still, rastet
## der Platz ein und der Finger dreht die Front. Loslassen auf einem Knopf bricht ab.

enum Mode { NONE, TAP, PAN, BOX, ZOOM, AFTER_ZOOM, TOWER, AIM }
enum Aim { NONE, WARP, MOVE, BLOCK, RING, GUARD, PATROL, PLANET, SECTORS, REACT, MODULE }   ## BLOCK bis REACT wie Mission.Kind

const GRAB_AFTER := 200    ## ms auf einem eigenen Schiff, dann zieht der Finger sein Ziel
const BOX_AFTER := 330     ## ms auf freier Fläche, dann zieht er einen Rahmen
const LOCK_AFTER := 0.6    ## s Stillstand beim Zielen, dann rastet der Platz ein
const TURN_FROM := 30.0    ## so weit vom eingerasteten Platz fängt das Drehen an
const LET_GO := 210.0      ## und so weit weg folgt der Platz wieder dem Finger
const DOUBLE := 380        ## ms zwischen zwei Tipps

var view: BattleView
var sim: BattleSim
var inertia := Vector2.ZERO

var slop := 16.0           ## Bildpunkte, ab denen aus Tippen Wischen wird
var reach := 30.0          ## so ungenau darf ein Tipp sein
var lift := 84.0           ## so hoch schwebt das Ziel über dem Finger

var aim := Aim.NONE
var finger := Vector2.INF  ## Finger, der gerade zielt
var ghosts: Array = []     ## Aufstellung am Ziel: je Schiff [Bauplan, Ort, Blickrichtung]
var plan := {}             ## Auftrag unter dem Finger, siehe Mission.plan()
var ward: Array[Unit] = [] ## wen die Schiffe dort begleiten würden
var spot := Vector2.INF
var rot := 0.0
var why := ""              ## warum es dort nicht geht
var foe: Unit              ## Gegner unter dem Ziel
var locked := false
var still := 0.0           ## Sekunden ohne Bewegung
var hover := false         ## Maus zeigt das Ziel nur, geklickt ist noch nicht

var _touch := {}
var _mode := Mode.NONE
var _press := Vector2.ZERO
var _press_at := 0
var _grab: Array[Unit] = []
var _grabbed := false
var _units: Array[Unit] = []   ## wer fliegen soll
var _pulled := false           ## der zielende Finger kommt aus einer Leiste
var _aim_at := 0
var _still_at := Vector2.ZERO
var _lock_at := Vector2.ZERO
var _face := NAN               ## vom Spieler gedrehte Front
var _serial := false            ## Es wurde schon eine Anlage gesetzt, die nächste ist dran.
var _edge_ok := false          ## erst scrollen, wenn der Finger einmal weg vom Rand war
var _tap_at := 0
var _tap_unit: Unit
var _tap_spot := Vector2.INF
var _right := false            ## rechte Maustaste gibt gerade einen Befehl
var _told := false             ## Der Hinweis auf die Trefferzonen kommt einmal je Gefecht.
var _drag := false             ## mittlere Maustaste schiebt die Karte


func setup(v: BattleView) -> void:
	view = v
	sim = v.sim
	var mm := App.px_per_mm()
	slop = 1.6 * mm
	reach = 3.0 * mm
	lift = clampf(8.5 * mm, 70.0, 120.0)
	if Desk.on:
		slop = 6.0
		reach = 16.0
		lift = 0.0


func aiming() -> bool:
	return aim != Aim.NONE and finger != Vector2.INF


func touching() -> bool:
	return not _touch.is_empty()


func _unhandled_input(e: InputEvent) -> void:
	if view.over and not view.invading or view.cinema.on:
		return
	if Desk.on and _mouse(e):
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			view.zoom_at(e.position, pow(1.12, App.settings.wheel))
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view.zoom_at(e.position, pow(1.12, -App.settings.wheel))
	elif e is InputEventScreenTouch:
		if e.pressed:
			if view.hud.covers(e.position):
				return
			_touch[e.index] = e.position
			inertia = Vector2.ZERO
			view.stop_glide()
			if _touch.size() == 1:
				_begin(e.position)
			else:
				_second()
		elif _touch.has(e.index):
			_touch.erase(e.index)
			if _touch.is_empty():
				if e.canceled:   # Android hat den Finger übernommen, etwa für die Zurück-Geste
					_second()
				else:
					_end(e.position)
				_mode = Mode.NONE
			else:
				_mode = Mode.AFTER_ZOOM   # nach dem Zoomen nicht ruckartig weiterschieben
	elif e is InputEventScreenDrag and _touch.has(e.index):
		_move(e)


## Rechte und mittlere Maustaste. Liefert true, wenn das Ereignis damit erledigt ist.
func _mouse(e: InputEvent) -> bool:
	if e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_MIDDLE:
				_drag = e.pressed
				view.stop_glide()
				inertia = Vector2.ZERO
				return true
			MOUSE_BUTTON_RIGHT:
				if e.pressed:
					_order(e.position)
				elif _right:
					_right = false
					if aiming():
						drop(e.position)
				return true
	elif e is InputEventMouseMotion:
		if _drag:
			_drag = e.button_mask & MOUSE_BUTTON_MASK_MIDDLE != 0
		if _drag:
			view.cam_pos -= e.relative / view.zoom
		elif _right:
			finger = e.position
		return _drag or _right
	return false


## Rechtsklick: bricht Angefangenes ab, sonst fliegt die Auswahl dorthin oder greift an.
func _order(p: Vector2) -> void:
	if touching() or view.invading:
		return
	if not view.warping.is_empty() or view.placing >= 0 or view.aiming >= 0 or view.box_mode:
		var sel := view.selected().duplicate() as Array[Unit]
		_stop()
		view.aim_warp(PackedInt32Array())
		view.box_mode = false
		view.select(sel)
		return
	if view.selected().is_empty() or view.hud.covers(p) or _tap_part(p):
		return
	_right = true
	_units = view.selected().duplicate()
	_press = p
	_start(Aim.MOVE, p)
	_pin(p)


## Mit der Maus sitzt der Platz sofort, Ziehen dreht nur noch die Front.
func _pin(p: Vector2) -> void:
	locked = true
	spot = view.to_world(p)
	_lock_at = p


## Vorschau unter dem Mauszeiger, solange noch nichts gedrückt ist.
func _hover() -> void:
	if touching() or _pulled or _right:
		return
	var p := view.get_viewport().get_mouse_position()
	var want := Aim.NONE
	if not view.warping.is_empty():
		want = Aim.WARP
	elif not view.selected().is_empty():
		if view.aiming == BattleView.AIM_MODULE:
			want = Aim.MODULE
		elif view.aiming >= BattleView.AIM_MISSION:
			want = Aim.BLOCK + view.aiming - BattleView.AIM_MISSION as Aim
	if want == Aim.NONE:
		if hover:
			_stop()
	else:
		if want != aim:
			_start(want, p)
		hover = true
		finger = p
		_units = view.selected().duplicate()
	if view.placing >= 0 and not view.hud.covers(p):
		view._overlay.ghost_from = view.to_world(p)
		_tower_ghost(p)
	elif view._overlay.ghost >= 0:
		view._overlay.ghost = -1
	var foe_here := want == Aim.NONE and not view.selected().is_empty() and foe_at(view.to_world(p), reach / view.zoom) != null
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if want != Aim.NONE or foe_here else Input.CURSOR_ARROW)


func _begin(p: Vector2) -> void:
	if hover:
		_stop()
	_press = p
	_press_at = Time.get_ticks_msec()
	_grab = []
	_grabbed = false
	if _pulled:   # ein Daumen zielt, der andere schiebt die Karte
		_mode = Mode.PAN
	elif not view.warping.is_empty():
		_mode = Mode.AIM
		_start(Aim.WARP, p)
		if Desk.on:
			_pin(p)
	elif view.aiming == BattleView.AIM_MODULE and not view.selected().is_empty():
		_mode = Mode.AIM
		_units = view.selected().duplicate()
		_start(Aim.MODULE, p)
	elif view.aiming >= BattleView.AIM_MISSION and not view.selected().is_empty():
		_mode = Mode.AIM
		_units = view.selected().duplicate()
		_start(Aim.BLOCK + view.aiming - BattleView.AIM_MISSION as Aim, p)
		if Desk.on and aim == Aim.BLOCK:
			_pin(p)
	elif view.placing >= 0:
		_mode = Mode.TOWER
		view._overlay.ghost_from = view.to_world(p)
		_tower_ghost(p)
	else:
		_mode = Mode.TAP
		if view.aiming < 0 and not view.box_mode and not Desk.on and not view.invading:
			_grab = _grab_at(p)


# ------------------------------------------------------------------ Trefferzonen

const PART_KEY := 46.0   ## Kantenlänge der Tasten für die Trefferzonen, in Punkten der Anzeige
var _host: Unit          ## PC: das Großschiff unter dem Mauszeiger


## Das gegnerische Großschiff, dessen Trefferzonen gerade zur Wahl stehen: worauf die Auswahl schießt, am PC auch das unter der Maus.
func host() -> Unit:
	var sel := view.selected()
	if sel.is_empty() or aiming() or view.placing >= 0 or view.aiming >= 0 or view.box_mode or view.cinema.on:
		_host = null
		return null
	if Desk.on:
		var w := view.to_world(view.get_viewport().get_mouse_position())
		var u := foe_at(w, 0.0)
		if u != null and not u.parts.is_empty():
			_host = u
		elif _host != null and not (_host.alive and _host.shown() and _near_keys(_host, w)):
			_host = null
		if _host != null:
			return _host
	for u in sel:
		if u.forced != null:
			return u.forced if u.forced.alive and u.forced.shown() and not u.forced.parts.is_empty() else null
	return null


## Worauf die Auswahl bei diesem Schiff zielt, -1: auf das ganze.
func picked(u: Unit) -> int:
	for o in view.selected():
		if o.forced == u:
			return o.pick
	return -1


func _key_size() -> float:
	return PART_KEY * (0.82 if Desk.on else 1.0) * view.hud.k / view.zoom


## Tasten unter dem Schiff: [Zone, Mitte in der Welt], von links nach rechts wie die Zonen am Schiff.
func part_keys(u: Unit) -> Array:
	var zs: Array[int] = []
	for z in u.parts.size():
		if u.parts[z] >= 0.0:
			zs.append(z)
	var flip := cos(u.rot) < 0.0
	zs.sort_custom(func(a: int, b: int) -> bool: return (Unit.PART_AT[a] < Unit.PART_AT[b]) != flip)
	var s := _key_size()
	var gap := s * (1.34 if Desk.on else 1.28)
	var mid := u.pos + Vector2(0, u.def.radius * 0.8 + s * 1.1 - u.lift * BattleView.RISE)
	var out := []
	for i in zs.size():
		out.append([zs[i], mid + Vector2((i - (zs.size() - 1) * 0.5) * gap, 0)])
	return out


func _near_keys(u: Unit, w: Vector2) -> bool:
	var keys := part_keys(u)
	var r := Rect2(u.pos, Vector2.ZERO).expand(keys[0][1]).expand(keys[-1][1])
	return r.grow(_key_size() * 0.8).has_point(w)


## Taste einer Trefferzone unter dem Finger: gezielt darauf schießen, nochmal: wieder auf das ganze Schiff.
func _tap_part(p: Vector2) -> bool:
	var u := host()
	if u == null:
		return false
	var w := view.to_world(p)
	for e: Array in part_keys(u):
		if Rect2(e[1], Vector2.ZERO).grow(_key_size() * 0.62).has_point(w):
			var z: int = e[0]
			if u.parts[z] <= 0.0:
				Sfx.play("deny", 0.6)
				return true
			var again := picked(u) == z
			sim.tell(&"order_attack", [view.selected(), u, -1 if again else z])
			view.mark(u.part_spot(z) if not again else u.pos, Kit.RED)
			Sfx.play("click", 0.6, 0.8 if again else 1.3)
			Sfx.buzz(20)
			return true
	return false


## Zweiter Finger oder Abbruch: Was der erste angefangen hat, gilt nicht.
func _second() -> void:
	_mode = Mode.ZOOM
	if not _pulled:
		_stop()
	view._overlay.ghost = -1
	view._overlay.box_on = false


func _end(p: Vector2) -> void:
	match _mode:
		Mode.TAP:
			_tap(p)
		Mode.BOX:
			_end_box(p)
		Mode.TOWER:
			_place(p)
		Mode.AIM:
			drop(p)


func _move(e: InputEventScreenDrag) -> void:
	var old: Vector2 = _touch[e.index]
	if _touch.size() >= 2:
		var ks := _touch.keys()
		var other: Vector2 = _touch[ks[1] if ks[0] == e.index else ks[0]]
		_touch[e.index] = e.position
		var d0 := maxf(20.0, old.distance_to(other))
		var d1 := maxf(20.0, e.position.distance_to(other))
		view.zoom_at((e.position + other) * 0.5, d1 / d0)
		view.cam_pos -= (e.position - old) * 0.5 / view.zoom
		return
	_touch[e.index] = e.position
	if _mode == Mode.TAP and e.position.distance_to(_press) > slop:
		if _grabbed:
			_mode = Mode.AIM
			_units = _grab.filter(func(u: Unit) -> bool: return u.alive)
			view.select(_units)
			_start(Aim.MOVE, e.position)
		else:
			_mode = Mode.BOX if view.box_mode or Desk.on else Mode.PAN
	match _mode:
		Mode.PAN, Mode.AFTER_ZOOM:
			view.cam_pos -= (e.position - old) / view.zoom
			inertia = -e.velocity / view.zoom * 0.6
		Mode.BOX:
			_drag_box(e.position)
		Mode.TOWER:
			_tower_ghost(e.position)
		Mode.AIM:
			finger = e.position


## Einmal je Bild.
func step(dt: float) -> void:
	if _mode == Mode.TAP and _touch.size() == 1:
		var held := Time.get_ticks_msec() - _press_at
		if not _grab.is_empty():
			if held > GRAB_AFTER and not _grabbed:
				_grabbed = true
				Sfx.buzz(15)
				for u in _grab.slice(0, 40):
					view.mark(u.pos, Kit.GREEN)
		elif held > BOX_AFTER and view.aiming < 0 and not view.invading:
			_mode = Mode.BOX
			Sfx.buzz(15)
			_drag_box(_press)
	if _serial and Desk.on and not series() and _mode != Mode.TOWER:   # Umschalt losgelassen: fertig gebaut
		_serial = false
		view.placing = -1
		view._overlay.ghost = -1
		view.hud.refresh()
	if Desk.on and (view.invading or view.running and not view.over) and not view.cinema.on:
		if not view.invading:
			_hover()
		var v := Desk.push(view.get_viewport(), App.settings.edge and not _drag)
		if v != Vector2.ZERO:
			view.stop_glide()
			view.cam_pos += v * 1300.0 * float(App.settings.pan) / view.zoom * dt
	_aim(dt)


# ------------------------------------------------------------------ Zielen

func _start(kind: Aim, p: Vector2) -> void:
	aim = kind
	finger = p
	_aim_at = Time.get_ticks_msec()
	_still_at = p
	still = 0.0
	locked = false
	_face = NAN
	_edge_ok = false
	hover = false


func _stop() -> void:
	hover = false
	_right = false
	aim = Aim.NONE
	finger = Vector2.INF
	foe = null
	locked = false
	_pulled = false
	ghosts.clear()
	ward = []
	plan = {}


## Bricht ab, was gerade läuft. Liefert false, wenn es nichts gab.
func cancel() -> bool:
	if not aiming():
		return false
	_stop()
	_mode = Mode.PAN if touching() else Mode.NONE
	return true


## Schiff aus dem Hyperraum, von der Leiste gezogen.
func pull_warp(list: PackedInt32Array, p: Vector2) -> void:
	if not _pulled:
		if hover:
			_stop()
		if list.is_empty() or aiming():
			return
		view.aim_warp(list)
		_start(Aim.WARP, p)
		_pulled = true
	finger = p


## Ziel für Schiffe, aus der Verbandsleiste gezogen.
func pull_order(list: Array[Unit], kind: Aim, p: Vector2) -> void:
	if not _pulled:
		if hover:
			_stop()
		if list.is_empty() or aiming():
			return
		_units = list
		view.select(list)
		_start(kind, p)
		_pulled = true
	finger = p


## Zielort in der Welt: beim kurzen Tippen genau am Finger, beim Ziehen ein Stück darüber.
func _lifted() -> Vector2:
	var k := 1.0
	if not _pulled:
		k = clampf((Time.get_ticks_msec() - _aim_at - 130) / 170.0, 0.0, 1.0) if aim == Aim.WARP or aim >= Aim.BLOCK else clampf(finger.distance_to(_press) / 130.0, 0.0, 1.0)
	return view.to_world(finger - Vector2(0, lift * k))


## Geisterschiffe folgen dem Finger. Am Bildrand wandert die Karte mit.
func _aim(dt: float) -> void:
	ghosts.clear()
	foe = null
	if not aiming():
		return
	if view.over or (aim == Aim.WARP and view.warping.is_empty()):
		_stop()
		return
	var vs := view.get_viewport_rect().size
	var push := Vector2(clampf((finger.x - vs.x + 70.0) / 70.0, 0, 1) - clampf((70.0 - finger.x) / 70.0, 0, 1),
		clampf((finger.y - vs.y + 40.0) / 40.0, 0, 1) - clampf((70.0 - finger.y) / 70.0, 0, 1))
	if push == Vector2.ZERO:
		_edge_ok = true
	elif _edge_ok and not locked and not Desk.on:
		view.cam_pos += push * 900.0 / view.zoom * dt
	if view.hud.covers(finger):
		spot = Vector2.INF
		still = 0.0
		return
	_settle(dt)
	if aim == Aim.WARP:
		if not locked:
			spot = _lifted()
		rot = sim.warp_facing(sim.me, spot) if is_nan(_face) else _face
		ghosts = []
		for g: Array in sim.warp_plan(sim.me, view.warping, spot, rot, view.forms[view.enlist]):
			ghosts.append([sim.teams[sim.me].ships[g[0]], g[1], rot])
		why = sim.warp_problem(sim.me, spot, _warp_size())
		return
	_units = _units.filter(func(u: Unit) -> bool: return u.alive)
	if _units.is_empty():
		_stop()
		return
	if not locked:
		spot = _lifted()
	if aim == Aim.MODULE:
		why = Modules.why_not(sim, _units, view.module, spot)
		ward = Modules.takers(sim, _units, view.module, spot)
		if view.module.kind == ModuleDef.Kind.JUMP and not ward.is_empty():
			rot = sim.move_facing(ward, spot)
			for g: Array in Formation.plan(ward, spot, Vector2.from_angle(rot), Formation.Type.LINE):
				ghosts.append([g[0].def, g[1], rot])
		return
	if aim >= Aim.BLOCK:
		if aim == Aim.GUARD:
			ward = ward_at(spot)
		plan = Mission.plan(sim, aim - Aim.BLOCK as Mission.Kind, _units, spot, _face, ward, view.form_of(_units), _held(_units))
		why = plan.why
		rot = plan.rot
		for g: Array in plan.spots:
			ghosts.append([g[0].def, g[1], g[2]])
		return
	why = "Zurück am Start: Loslassen bricht ab" if _home() else ""
	foe = foe_at(spot, reach * 0.8 / view.zoom) if not locked and why == "" else null
	rot = sim.move_facing(_units, spot) if is_nan(_face) else _face
	if foe == null and why == "":
		for g: Array in Formation.plan(_units, spot, Vector2.from_angle(rot), view.form_of(_units)):
			ghosts.append([g[0].def, sim.system.off_sun(g[1]), rot])


## Finger ist wieder dort, wo er das Schiff gegriffen hat.
func _home() -> bool:
	return not Desk.on and not _pulled and aim < Aim.BLOCK and finger.distance_to(_press) < 44.0


## Hält der Finger still, rastet der Platz ein. Danach dreht er die Front, weit weg löst er sich wieder.
func _settle(dt: float) -> void:
	if aim > Aim.BLOCK or hover:   # dort ergibt sich die Front von selbst
		return
	if locked:
		var d := finger - _lock_at
		if d.length() > LET_GO and not Desk.on:
			locked = false
			_face = NAN
			still = 0.0
			_still_at = finger
		elif d.length() > TURN_FROM:
			_face = d.angle()
		return
	if finger.distance_to(_still_at) > 9.0 or foe != null or why != "":
		_still_at = finger
		still = 0.0
		return
	still += dt
	if still > LOCK_AFTER:
		locked = true
		_lock_at = finger
		spot = _lifted()
		Sfx.buzz(20)


## Finger losgelassen: Der Befehl gilt.
func drop(p: Vector2) -> void:
	if not aiming():
		return
	finger = p
	if not locked:
		spot = _lifted()
	var kind := aim
	var at := spot
	var face := _face
	var home := _home()
	var units := _units
	_stop()
	if view.hud.covers(p):   # zurück auf eine Leiste gezogen
		return
	if kind == Aim.WARP:
		_warp(at, face)
		return
	units = units.filter(func(u: Unit) -> bool: return u.alive)
	if home or units.is_empty():
		return
	if kind == Aim.MODULE:
		_module(units, at)
		return
	if kind >= Aim.BLOCK:
		_send(kind - Aim.BLOCK as Mission.Kind, units, at, face)
		return
	var target := foe_at(at, reach * 0.8 / view.zoom) if is_nan(face) else null
	if target != null:
		sim.tell(&"order_attack", [units, target])
		view.mark(target.pos, Kit.RED)
	else:
		sim.tell(&"order_move", [units, at, view.form_of(units), false, face])
		view.mark(at, Kit.CYAN)
	Sfx.play("click", 0.6, 0.8 if target != null else 1.0)
	Sfx.buzz(20)


## Die Schiffe springen dort ein, wo die Geisterschiffe standen.
func _warp(at: Vector2, face: float) -> void:
	var list := view.warping
	var problem := sim.warp_problem(sim.me, at, _warp_size())
	if problem != "":
		view.hud.toast(problem, Kit.RED)
		Sfx.play("deny", 0.7)
		return
	if sim.tell(&"deploy", [sim.me, list, at, view.forms[view.enlist], face, view.enlist]):
		if view.enlist > 0:
			view.hud.enlisted(view.enlist, list)
		Sfx.play("ability", 0.5, 1.3)
		Sfx.buzz(25)
	# Ein einzelnes Schiff: gleich das nächste gleiche, solange noch welche warten.
	if list.size() != 1 or sim.teams[sim.me].pool[list[0]] <= 0:
		view.warping = PackedInt32Array()
	view.hud.refresh()


## Modul mit Ziel: Sonde, Orbitalschlag oder Sprung.
func _module(units: Array[Unit], at: Vector2) -> void:
	var m := view.module
	var problem := Modules.why_not(sim, units, m, at)
	if problem != "" or sim.tell(&"use_module", [units, m, at]) == 0:
		view.hud.toast(problem if problem != "" else "Dort ist kein Platz", Kit.RED)
		Sfx.play("deny", 0.7)
		return
	view.aiming = -1
	view.mark(at, Kit.CYAN if m.kind == ModuleDef.Kind.PROBE or m.kind == ModuleDef.Kind.JUMP else Kit.RED)
	Sfx.buzz(25)
	view.hud.toast({ModuleDef.Kind.PROBE: "Sonde unterwegs, sie deckt %d Sekunden lang auf" % int(m.time), ModuleDef.Kind.STRIKE: "Orbitalschlag kommt!", ModuleDef.Kind.JUMP: "Sprung!", ModuleDef.Kind.LANCE: "%s lädt auf!" % m.title}[m.kind], Kit.GREEN, 2.5)
	view.hud.refresh()


## Auftrag ohne Ziel auf der Karte, für alle gewählten Schiffe.
func pick_job(kind: Mission.Kind) -> void:
	var units := view.selected().duplicate() as Array[Unit]
	if not units.is_empty():
		_send(kind, units, sim.teams[sim.me].station.pos, NAN)


## Sektoren, die diese Schiffe schon halten.
func _held(units: Array[Unit]) -> Array:
	var m := units[0].mission
	if m == null or m.kind != Mission.Kind.SECTORS or not units.all(func(u: Unit) -> bool: return u.mission == m):
		return []
	return m.areas


## Dauerauftrag für die Auswahl.
func _send(kind: Mission.Kind, units: Array[Unit], at: Vector2, face: float) -> void:
	var guarded: Array[Unit] = []
	if kind == Mission.Kind.GUARD:
		guarded = ward_at(at, units)
	var p := Mission.plan(sim, kind, units, at, face, guarded, view.form_of(units), _held(units))
	if sim.tell(&"order_mission", [kind, p, guarded]) == null:
		view.hud.toast(p.why, Kit.GOLD)
		Sfx.play("deny", 0.7)
		return
	if view.aiming >= BattleView.AIM_MISSION and kind != Mission.Kind.SECTORS:   # Sektoren tippt man nacheinander an
		view.aiming = -1
	view.mark(p.spot if kind != Mission.Kind.SECTORS else at, Kit.GOLD)
	Sfx.play("ability", 0.5, 1.15)
	Sfx.buzz(25)
	view.hud.sent(kind, p, guarded)
	view.hud.refresh()


func _warp_size() -> float:
	var r := 0.0
	for i in view.warping:
		r = maxf(r, sim.teams[sim.me].ships[i].radius)
	return r


# ------------------------------------------------------------------ Anlagen und Rahmen

## Vorschau des Turms unter dem Finger.
func _tower_ghost(p: Vector2) -> void:
	var o := view._overlay
	o.ghost = view.placing
	if view.placing >= 0:
		o.ghost_pos = view.to_world(p)
		o.ghost_ok = sim.tower_problem(sim.me, view.placing, o.ghost_pos) == ""


## Bleibt die Anlage nach dem Setzen gewählt? Am PC mit gedrückter Umschalttaste, am Handy über die Einstellungen.
func series() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) if Desk.on else App.settings.series


const ROW := 24             ## so viele Anlagen höchstens in einer gezogenen Reihe

## Plätze einer gezogenen Reihe, so dicht wie erlaubt. Leer: nur ein einzelner Platz.
func row_spots(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var duty := sim.teams[sim.me].towers[view.placing].duty
	if not series() or a.distance_to(b) * view.zoom < slop * 2.0 or duty in [ShipDef.Duty.WALL, ShipDef.Duty.DIG, ShipDef.Duty.SHIELD, ShipDef.Duty.DYSON]:
		return out
	var gap := MineField.R * 1.85 if duty == ShipDef.Duty.MINES else 1510.0 if duty == ShipDef.Duty.OUTPOST else 112.0
	for i in mini(int(a.distance_to(b) / gap) + 1, ROW):
		out.append(a + a.direction_to(b) * gap * i)
	return out


func _place_row(spots: PackedVector2Array) -> void:
	var n := 0
	var why := ""
	for q in spots:
		var problem := sim.tower_problem(sim.me, view.placing, q)
		if problem != "":
			why = problem
			continue
		sim.tell(&"build_tower", [sim.me, view.placing, q])
		view._sparks.emit(Atlas.RING, q, 0, 260, Kit.CYAN, 0.6, FxPool.Mode.WAVE)
		n += 1
	if n < spots.size():
		view.hud.toast("%d von %d gesetzt. %s" % [n, spots.size(), why] if n > 0 else why, Kit.GOLD, 4.0)
	Sfx.play("built" if n > 0 else "deny", 0.6, 0.8)
	_next_site(n > 0)


## Nach dem Setzen: Schluss, oder gleich die nächste, solange das Erz reicht.
func _next_site(built: bool) -> void:
	var on := series()
	if built and (not on or sim.teams[sim.me].ore < sim.teams[sim.me].towers[view.placing].cost):
		view.placing = -1
	_serial = view.placing >= 0 and on
	view.hud.refresh()


func _place(p: Vector2) -> void:
	view._overlay.ghost = -1
	var w := view.to_world(p)
	var row := row_spots(view._overlay.ghost_from, w)
	if row.size() > 1:
		_place_row(row)
		return
	if sim.teams[sim.me].towers[view.placing].duty == ShipDef.Duty.WALL:
		_wall(view._overlay.ghost_from, w)
		return
	var problem := sim.tower_problem(sim.me, view.placing, w)
	if problem != "":
		view.hud.toast(problem)
		Sfx.play("deny", 0.7)
		return
	sim.tell(&"build_tower", [sim.me, view.placing, w])
	view._sparks.emit(Atlas.RING, w, 0, 260, Kit.CYAN, 0.6, FxPool.Mode.WAVE)
	Sfx.play("built", 0.6, 0.8)
	Sfx.buzz(20)
	_next_site(true)


## Ein Wall entlang der gezogenen Linie. Danach geht es gleich mit dem nächsten Stück weiter.
func _wall(a: Vector2, b: Vector2) -> void:
	var sg: Siege = sim.swarm
	var spots := sg.wall_spots(sim, a, b)
	var why := ""
	for q in spots:
		if why == "":
			why = sim.tower_problem(sim.me, view.placing, q)
	var n := sg.build_wall(sim, a, b)
	if n == 0:
		view.hud.toast(why if why != "" else "Hier steht schon ein Pfeiler. Zieh von ihm aus weiter")
		Sfx.play("deny", 0.7)
		return
	if n < spots.size():
		view.hud.toast("%d von %d Pfeilern gesetzt. %s" % [n, spots.size(), "Mehr Erz ist nicht da" if sim.teams[sim.me].ore < sim.teams[sim.me].towers[view.placing].cost else why], Kit.GOLD, 4.0)
	for q in spots:
		view._sparks.emit(Atlas.RING, q, 0, 260, Kit.CYAN, 0.6, FxPool.Mode.WAVE)
	Sfx.play("built", 0.6, 0.8)
	Sfx.buzz(20)
	if sim.teams[sim.me].ore < sim.teams[sim.me].towers[view.placing].cost:
		view.placing = -1
	view.hud.refresh()


func _drag_box(p: Vector2) -> void:
	view._overlay.box = Rect2(view.to_world(_press), Vector2.ZERO).expand(view.to_world(p))
	view._overlay.box_on = true


func _end_box(p: Vector2) -> void:
	view._overlay.box_on = false
	var r := view._overlay.box
	if r.size.length() * view.zoom < slop:   # nur langsam getippt
		_tap(p)
		return
	var list: Array[Unit] = []
	for u in sim.warships(sim.me):
		if r.grow(u.def.radius * 0.5).has_point(u.pos):
			list.append(u)
	view.select(_more(list))
	view.box_mode = false
	view.hud.refresh()


## Mit gedrückter Umschalttaste kommt etwas zur Auswahl dazu. toggle: Was schon drin war, fliegt raus.
func _more(list: Array[Unit], toggle := false) -> Array[Unit]:
	if not Desk.on or not Input.is_key_pressed(KEY_SHIFT):
		return list
	var out := view.selected().duplicate() as Array[Unit]
	if toggle and list.all(func(u: Unit) -> bool: return u.selected):
		return out.filter(func(u: Unit) -> bool: return not list.has(u))
	for u in list:
		if not out.has(u):
			out.append(u)
	return out


# ------------------------------------------------------------------ Tippen

## Nummernschild eines Verbands unter dem Finger, sonst -1.
func _tag_at(p: Vector2) -> int:
	var w := view.to_world(p)
	var near := -1
	for i in Squads.MAX:
		if view.squads.infos[i].n == 0:
			continue
		if view._overlay.tag_rect(i).has_point(w):
			return i
		if view._overlay.tag_spot(i).distance_to(w) < reach / view.zoom:
			near = i
	# Knapp neben dem Schild gilt nur, wenn dort kein Schiff liegt: Wer ein Schiff antippt, will das Schiff.
	if near >= 0 and sim.warships(sim.me).any(func(u: Unit) -> bool: return u.pos.distance_to(w) < u.def.radius + 4.0 / view.zoom):
		return -1
	return near


## Eigenes Schiff samt seinem Verband an diesem Ort, ohne die Schiffe, die gerade losgeschickt werden.
func ward_at(w: Vector2, without: Array[Unit] = _units) -> Array[Unit]:
	var best: Unit = null
	var bd := 1.6 * reach / view.zoom
	for u: Unit in sim.team_units[sim.me]:
		if u.warp <= 0.0 and (u.def.role == ShipDef.Role.WARSHIP and u.home == null or u.def.role == ShipDef.Role.FREIGHT) and not without.has(u):
			var d := u.pos.distance_to(w) - u.def.radius
			if d < bd:
				bd = d
				best = u
	var out: Array[Unit] = []
	if best == null:
		return out
	if best.group == 0:
		out.append(best)
		return out
	return Squads.members(sim, best.group - 1).filter(func(u: Unit) -> bool: return not without.has(u))


## Wen dieser Finger greifen würde: einen Verband an seinem Schild, die Auswahl oder ein einzelnes Schiff.
func _grab_at(p: Vector2) -> Array[Unit]:
	var tag := _tag_at(p)
	if tag >= 0:
		return Squads.members(sim, tag)
	var w := view.to_world(p)
	var best: Unit = null
	var bd := 12.0 / view.zoom
	for u in sim.warships(sim.me):
		var d := u.pos.distance_to(w) - u.def.radius
		if d < bd and u.warp <= 0.0:
			bd = d
			best = u
	var out: Array[Unit] = []
	if best == null:
		return out
	if best.selected:
		out.assign(view.selected())
	else:
		out.append(best)
	return out


## Sichtbarer Gegner an diesem Ort. Unter einem Planetenschild ist dessen Generator gemeint.
func foe_at(w: Vector2, tolerance: float) -> Unit:
	var best: Unit = null
	var bd := tolerance
	for u: Unit in sim.foes[sim.eye]:
		if u.shown():
			var d := u.pos.distance_to(w) - u.def.radius
			if d < bd:
				bd = d
				best = u
	if best == null:
		var c := sim.cell_at(w)
		var gen := sim.domes[c]
		if gen != null and gen.side != sim.eye and gen.shown() and w.distance_to(sim.cells[c].pos) < sim.cells[c].r:
			return gen
	return best


func _tap(p: Vector2) -> void:
	var w := view.to_world(p)
	if view.invading:
		view.picked_world.emit(view.world_at(w))
		return
	if view.aiming == BattleView.AIM_RALLY:
		sim.tell(&"set_rally", [sim.me, w])
		view.hud.set_auto(true)
		view.mark(sim.teams[sim.me].rally, Kit.GREEN)
		view.hud.toast("Auto-Sprung an: Fertige Schiffe kommen ab jetzt von selbst hierher", Kit.GREEN, 3.5)
		Sfx.play("click", 0.6)
		view.aiming = -1
		view.hud.refresh()
		return
	if _tap_part(p):
		return
	var sel := view.selected()
	var tag := _tag_at(p)
	if tag >= 0:
		view.pick_squad(tag)
		Sfx.play("click", 0.5, 1.2)
		return
	# Mit einer Auswahl ist meist der Gegner gemeint, darum zählt er schon ein Stück daneben.
	var enemy := foe_at(w, reach / view.zoom)
	var own: Unit = null
	var bd := reach / view.zoom if sel.is_empty() else 4.0 / view.zoom
	for u: Unit in sim.team_units[sim.me]:
		if u.home != null or u.def.role == ShipDef.Role.DRONE or (not sel.is_empty() and u.def.role != ShipDef.Role.WARSHIP):
			continue
		var d := u.pos.distance_to(w) - u.def.radius
		if d < bd:
			bd = d
			own = u
	# Ein Planet unter der Maus zählt, außer sie steht genau auf einem Schiff: Um umkämpfte Welten schwärmen immer welche.
	if Desk.on and not Input.is_key_pressed(KEY_SHIFT):
		var c := view.world_at(w)
		if c >= 0 and (enemy == null or enemy.pos.distance_to(w) > enemy.def.radius) and (own == null or own.pos.distance_to(w) > own.def.radius):
			view.hud.show_world(c)
			return
	if enemy != null and (own == null or enemy.pos.distance_to(w) - enemy.def.radius < bd):
		if sel.is_empty() or Desk.on:
			view.hud.show_unit(enemy)
			return
		sim.tell(&"order_attack", [sel, enemy])
		if not enemy.parts.is_empty() and not _told:
			_told = true
			view.hud.toast("Tippe unten auf ein Teil: Dann schießen alle genau darauf", Kit.ICE, 4.0)
		if enemy.def.duty == ShipDef.Duty.SHIELD:
			view.hud.toast("Feuer auf den Schildgenerator!", Kit.RED, 2.0)
		view.mark(enemy.pos, Kit.RED)
		Sfx.play("click", 0.6, 0.8)
		return
	if own != null:
		_tap_own(own)
		return
	if (sel.is_empty() or Desk.on) and not Input.is_key_pressed(KEY_SHIFT):
		view.hud.show_world(view.world_at(w))
	if not sel.is_empty() and Desk.on:
		if not Input.is_key_pressed(KEY_SHIFT):
			view.select([] as Array[Unit])
		return
	if not sel.is_empty():
		sim.tell(&"order_move", [sel, w, view.form_of(sel), false])
		view.mark(w, Kit.CYAN)
		Sfx.play("click", 0.6)
		return
	# Freie Fläche ohne Auswahl: zweimal tippen holt den Ort heran oder zeigt wieder alles.
	var now := Time.get_ticks_msec()
	if now - _tap_at < DOUBLE and _tap_spot.distance_to(p) < 60.0:
		if view.zoom < 0.45:
			view.glide(w, 0.7)
		else:
			view.overview()
		_tap_at = 0
		return
	_tap_at = now
	_tap_spot = p


## Ein Tipp wählt genau dieses eine Schiff. Verbände wählt man oben links oder an ihrem Schild, zweimal schnell auf dasselbe Schiff alle seiner Bauart im Bild.
func _tap_own(u: Unit) -> void:
	if u.def.role == ShipDef.Role.STATION:
		view.hud.toggle_upgrades()
		return
	if u.def.role == ShipDef.Role.TOWER:
		view.hud.show_unit(u)
		return
	Sfx.play("click", 0.5, 1.2)
	if Desk.on and Input.is_key_pressed(KEY_SHIFT):
		view.select(_more([u] as Array[Unit], true))
		return
	var twice := _tap_unit == u and Time.get_ticks_msec() - _tap_at < DOUBLE
	_tap_unit = u
	_tap_at = Time.get_ticks_msec()
	if not twice:
		view.select([u] as Array[Unit])
		return
	var same: Array[Unit] = []
	for o in sim.warships(sim.me):
		if o.def == u.def and view._view_rect.has_point(o.pos):
			same.append(o)
	view.select(same)


# ------------------------------------------------------------------ Tastatur

func _unhandled_key_input(e: InputEvent) -> void:
	if not Desk.on or not e.pressed or e.echo or view.over or view.hud == null or view.hud.pause_box != null:
		return
	var hud := view.hud
	var k: Key = e.physical_keycode
	if view.cinema.on:
		if k == KEY_K:
			view.cinema.stop()
		return
	var n := k - KEY_1
	if n >= 0 and n < Squads.MAX:
		if e.ctrl_pressed or e.meta_pressed:
			hud.set_squad(n)
		elif view.squads.infos[n].n > 0:
			hud._squad(n)
		return
	if e.ctrl_pressed:
		if e.keycode == KEY_A:
			view.select(sim.warships(sim.me).filter(func(u: Unit) -> bool: return u.home == null))
		return
	match k:
		KEY_SPACE when view.link == null:
			view.halt = not view.halt
			hud.toast("Weiter geht es" if not view.halt else "Angehalten. Befehlen geht trotzdem, Leertaste: weiter", Kit.ICE, 1.0 if not view.halt else 3.0)
		KEY_Q, KEY_E, KEY_R, KEY_F:
			hud.modules._use([KEY_Q, KEY_E, KEY_R, KEY_F].find(k))
		KEY_C:
			hud._show_tray(Hud.Tray.SHIPS)
		KEY_V:
			hud._show_tray(Hud.Tray.TOWERS)
		KEY_B:
			hud._show_tray(Hud.Tray.UPGRADES)
		KEY_N:
			hud._show_tray(Hud.Tray.SPECIAL)
		KEY_T:
			if view.link == null:
				hud.speed_btn.pressed.emit()
		KEY_M:
			view.overview()
		KEY_H:
			view.glide(sim.teams[sim.me].station.pos, maxf(view.zoom, 0.45))
		KEY_K:
			hud.film_btn.pressed.emit()
