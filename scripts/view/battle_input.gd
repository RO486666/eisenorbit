class_name BattleInput
extends Node
## Übersetzt Berührungen auf dem Schlachtfeld in Befehle.
##
## Ein Finger: tippen wählt aus oder schickt los, wischen schiebt die Karte, auf freier Fläche halten
## zieht einen Rahmen auf. Auf einem eigenen Schiff halten und dann ziehen gibt ihm ein Ziel.
## Zwei Finger zoomen. Aus den Leisten gezogene Ziele (Hyperraum, Verbände, Module, Aufträge) kommen
## über pull_warp(), pull_order() und drop().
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
var _edge_ok := false          ## erst scrollen, wenn der Finger einmal weg vom Rand war
var _tap_at := 0
var _tap_unit: Unit
var _tap_spot := Vector2.INF


func setup(v: BattleView) -> void:
	view = v
	sim = v.sim
	var mm := App.px_per_mm()
	slop = 1.6 * mm
	reach = 3.0 * mm
	lift = clampf(8.5 * mm, 70.0, 120.0)


func aiming() -> bool:
	return aim != Aim.NONE and finger != Vector2.INF


func touching() -> bool:
	return not _touch.is_empty()


func _unhandled_input(e: InputEvent) -> void:
	if view.over or view.cinema.on:
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			view.zoom_at(e.position, 1.12)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			view.zoom_at(e.position, 1 / 1.12)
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


func _begin(p: Vector2) -> void:
	_press = p
	_press_at = Time.get_ticks_msec()
	_grab = []
	_grabbed = false
	if _pulled:   # ein Daumen zielt, der andere schiebt die Karte
		_mode = Mode.PAN
	elif not view.warping.is_empty():
		_mode = Mode.AIM
		_start(Aim.WARP, p)
	elif view.aiming == BattleView.AIM_MODULE and not view.selected().is_empty():
		_mode = Mode.AIM
		_units = view.selected().duplicate()
		_start(Aim.MODULE, p)
	elif view.aiming >= BattleView.AIM_MISSION and not view.selected().is_empty():
		_mode = Mode.AIM
		_units = view.selected().duplicate()
		_start(Aim.BLOCK + view.aiming - BattleView.AIM_MISSION as Aim, p)
	elif view.placing >= 0:
		_mode = Mode.TOWER
		view._overlay.ghost_from = view.to_world(p)
		_tower_ghost(p)
	else:
		_mode = Mode.TAP
		if view.aiming < 0 and not view.box_mode:
			_grab = _grab_at(p)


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
			_mode = Mode.BOX if view.box_mode else Mode.PAN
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
		elif held > BOX_AFTER and view.aiming < 0:
			_mode = Mode.BOX
			Sfx.buzz(15)
			_drag_box(_press)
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


func _stop() -> void:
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
		if list.is_empty() or aiming():
			return
		view.aim_warp(list)
		_start(Aim.WARP, p)
		_pulled = true
	finger = p


## Ziel für Schiffe, aus der Verbandsleiste gezogen.
func pull_order(list: Array[Unit], kind: Aim, p: Vector2) -> void:
	if not _pulled:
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
	elif _edge_ok and not locked:
		view.cam_pos += push * 900.0 / view.zoom * dt
	if view.hud.covers(finger):
		spot = Vector2.INF
		still = 0.0
		return
	_settle(dt)
	if aim == Aim.WARP:
		if not locked:
			spot = _lifted()
		rot = sim.warp_facing(0, spot) if is_nan(_face) else _face
		ghosts = []
		for g: Array in sim.warp_plan(0, view.warping, spot, rot, view.forms[view.enlist]):
			ghosts.append([sim.teams[0].ships[g[0]], g[1], rot])
		why = sim.warp_problem(0, spot, _warp_size())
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
	return not _pulled and aim < Aim.BLOCK and finger.distance_to(_press) < 44.0


## Hält der Finger still, rastet der Platz ein. Danach dreht er die Front, weit weg löst er sich wieder.
func _settle(dt: float) -> void:
	if aim > Aim.BLOCK:   # dort ergibt sich die Front von selbst
		return
	if locked:
		var d := finger - _lock_at
		if d.length() > LET_GO:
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
		sim.order_attack(units, target)
		view.mark(target.pos, Kit.RED)
	else:
		sim.order_move(units, at, view.form_of(units), false, face)
		view.mark(at, Kit.CYAN)
	Sfx.play("click", 0.6, 0.8 if target != null else 1.0)
	Sfx.buzz(20)


## Die Schiffe springen dort ein, wo die Geisterschiffe standen.
func _warp(at: Vector2, face: float) -> void:
	var list := view.warping
	var problem := sim.warp_problem(0, at, _warp_size())
	if problem != "":
		view.hud.toast(problem, Kit.RED)
		Sfx.play("deny", 0.7)
		return
	if sim.deploy(0, list, at, view.forms[view.enlist], face, view.enlist):
		if view.enlist > 0:
			view.hud.enlisted(view.enlist, list)
		Sfx.play("ability", 0.5, 1.3)
		Sfx.buzz(25)
	# Ein einzelnes Schiff: gleich das nächste gleiche, solange noch welche warten.
	if list.size() != 1 or sim.teams[0].pool[list[0]] <= 0:
		view.warping = PackedInt32Array()
	view.hud.refresh()


## Modul mit Ziel: Sonde, Orbitalschlag oder Sprung.
func _module(units: Array[Unit], at: Vector2) -> void:
	var m := view.module
	var problem := Modules.why_not(sim, units, m, at)
	if problem != "" or Modules.use_at(sim, units, m, at) == 0:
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
		_send(kind, units, sim.teams[0].station.pos, NAN)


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
	if sim.order_mission(kind, p, guarded) == null:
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
		r = maxf(r, sim.teams[0].ships[i].radius)
	return r


# ------------------------------------------------------------------ Anlagen und Rahmen

## Vorschau des Turms unter dem Finger.
func _tower_ghost(p: Vector2) -> void:
	var o := view._overlay
	o.ghost = view.placing
	if view.placing >= 0:
		o.ghost_pos = view.to_world(p)
		o.ghost_ok = sim.tower_problem(0, view.placing, o.ghost_pos) == ""


func _place(p: Vector2) -> void:
	view._overlay.ghost = -1
	var w := view.to_world(p)
	if sim.teams[0].towers[view.placing].duty == ShipDef.Duty.WALL:
		_wall(view._overlay.ghost_from, w)
		return
	var problem := sim.tower_problem(0, view.placing, w)
	if problem != "":
		view.hud.toast(problem)
		Sfx.play("deny", 0.7)
		return
	sim.build_tower(0, view.placing, w)
	view._sparks.emit(Atlas.RING, w, 0, 260, Kit.CYAN, 0.6, FxPool.Mode.WAVE)
	Sfx.play("built", 0.6, 0.8)
	Sfx.buzz(20)
	view.placing = -1
	view.hud.refresh()


## Ein Wall entlang der gezogenen Linie. Danach geht es gleich mit dem nächsten Stück weiter.
func _wall(a: Vector2, b: Vector2) -> void:
	var sg: Siege = sim.swarm
	var spots := sg.wall_spots(sim, a, b)
	var why := ""
	for q in spots:
		if why == "":
			why = sim.tower_problem(0, view.placing, q)
	var n := sg.build_wall(sim, a, b)
	if n == 0:
		view.hud.toast(why if why != "" else "Hier steht schon ein Pfeiler. Zieh von ihm aus weiter")
		Sfx.play("deny", 0.7)
		return
	if n < spots.size():
		view.hud.toast("%d von %d Pfeilern gesetzt. %s" % [n, spots.size(), "Mehr Erz ist nicht da" if sim.teams[0].ore < sim.teams[0].towers[view.placing].cost else why], Kit.GOLD, 4.0)
	for q in spots:
		view._sparks.emit(Atlas.RING, q, 0, 260, Kit.CYAN, 0.6, FxPool.Mode.WAVE)
	Sfx.play("built", 0.6, 0.8)
	Sfx.buzz(20)
	if sim.teams[0].ore < sim.teams[0].towers[view.placing].cost:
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
	for u in sim.warships(0):
		if r.grow(u.def.radius * 0.5).has_point(u.pos):
			list.append(u)
	view.select(list)
	view.box_mode = false
	view.hud.refresh()


# ------------------------------------------------------------------ Tippen

## Nummernschild eines Verbands unter dem Finger, sonst -1.
func _tag_at(p: Vector2) -> int:
	for i in Squads.MAX:
		if view.squads.infos[i].n > 0 and view._overlay.tag_spot(i).distance_to(view.to_world(p)) < reach / view.zoom:
			return i
	return -1


## Eigenes Schiff samt seinem Verband an diesem Ort, ohne die Schiffe, die gerade losgeschickt werden.
func ward_at(w: Vector2, without: Array[Unit] = _units) -> Array[Unit]:
	var best: Unit = null
	var bd := 1.6 * reach / view.zoom
	for u: Unit in sim.team_units[0]:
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


## Wen dieser Finger greifen würde: einen Verband, die Auswahl oder ein einzelnes Schiff.
func _grab_at(p: Vector2) -> Array[Unit]:
	var tag := _tag_at(p)
	if tag >= 0:
		return Squads.members(sim, tag)
	var w := view.to_world(p)
	var best: Unit = null
	var bd := 12.0 / view.zoom
	for u in sim.warships(0):
		var d := u.pos.distance_to(w) - u.def.radius
		if d < bd and u.warp <= 0.0:
			bd = d
			best = u
	var out: Array[Unit] = []
	if best == null:
		return out
	if best.selected:
		out.assign(view.selected())
	elif best.group > 0:
		out = Squads.members(sim, best.group - 1)
	else:
		out.append(best)
	return out


## Sichtbarer Gegner an diesem Ort. Unter einem Planetenschild ist dessen Generator gemeint.
func foe_at(w: Vector2, tolerance: float) -> Unit:
	var best: Unit = null
	var bd := tolerance
	for u: Unit in sim.foes[0]:
		if u.shown():
			var d := u.pos.distance_to(w) - u.def.radius
			if d < bd:
				bd = d
				best = u
	if best == null:
		var c := sim.cell_at(w)
		var gen := sim.domes[c]
		if gen != null and gen.side != 0 and gen.shown() and w.distance_to(sim.cells[c].pos) < sim.cells[c].r:
			return gen
	return best


func _tap(p: Vector2) -> void:
	var w := view.to_world(p)
	if view.aiming == BattleView.AIM_RALLY:
		sim.set_rally(0, w)
		view.hud.set_auto(true)
		view.mark(sim.teams[0].rally, Kit.GREEN)
		view.hud.toast("Auto-Sprung an: Fertige Schiffe kommen ab jetzt von selbst hierher", Kit.GREEN, 3.5)
		Sfx.play("click", 0.6)
		view.aiming = -1
		view.hud.refresh()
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
	for u: Unit in sim.team_units[0]:
		if u.home != null or u.def.role == ShipDef.Role.DRONE or (not sel.is_empty() and u.def.role != ShipDef.Role.WARSHIP):
			continue
		var d := u.pos.distance_to(w) - u.def.radius
		if d < bd:
			bd = d
			own = u
	if enemy != null and (own == null or enemy.pos.distance_to(w) - enemy.def.radius < bd):
		if sel.is_empty():
			view.hud.show_unit(enemy)
			return
		sim.order_attack(sel, enemy)
		if enemy.def.duty == ShipDef.Duty.SHIELD:
			view.hud.toast("Feuer auf den Schildgenerator!", Kit.RED, 2.0)
		view.mark(enemy.pos, Kit.RED)
		Sfx.play("click", 0.6, 0.8)
		return
	if own != null:
		_tap_own(own, sel)
		return
	if not sel.is_empty():
		sim.order_move(sel, w, view.form_of(sel), false)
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


func _tap_own(u: Unit, sel: Array[Unit]) -> void:
	if u.def.role == ShipDef.Role.STATION:
		view.hud.toggle_upgrades()
		return
	if u.def.role == ShipDef.Role.TOWER:
		view.hud.show_unit(u)
		return
	Sfx.play("click", 0.5, 1.2)
	if u.group > 0 and Squads.exactly(sim, sel) != u.group - 1 and not (sel.size() == 1 and sel[0].group == u.group):
		view.pick_squad(u.group - 1)   # erst der ganze Verband, nochmal tippen: nur dieses Schiff
		_tap_unit = null
		return
	var twice := _tap_unit != null and _tap_unit.def == u.def and Time.get_ticks_msec() - _tap_at < DOUBLE
	_tap_unit = u
	_tap_at = Time.get_ticks_msec()
	if not twice:
		view.select([u] as Array[Unit])
		return
	var same: Array[Unit] = []
	for o in sim.warships(0):
		if o.def == u.def and view._view_rect.has_point(o.pos):
			same.append(o)
	view.select(same)
