class_name ModulePanel
extends Control
## Tasten rechts unten unter dem Daumen: welche Module die gewählten Schiffe haben, das wichtigste ganz außen.
##
## Tippen setzt ein Modul bei allen gewählten Schiffen ein, die es bereit haben. Module mit Ziel
## warten danach auf einen Tipp auf die Karte oder werden gleich dorthin gezogen. Lange drücken
## schaltet die Automatik für dieses Modul ab und wieder an.

const MAX := 12
const SLOT := 62.0         ## schmalste Taste, darunter wird es in zwei Reihen geteilt
const NAMED := 84.0        ## ab hier steht der Name dabei
const WIDE := 96.0
const GAP := 5.0

class Row:
	var m: ModuleDef
	var units: Array[Unit] = []
	var ready := 0
	var wait := 0.0        ## Sekunden, bis das nächste Schiff bereit ist
	var full := 1.0        ## ganze Ladezeit
	var on := 0            ## wirkt gerade bei so vielen
	var out := 0           ## Jäger draußen
	var bay := 0           ## Jäger startklar

var hud: Hud
var rows: Array[Row] = []
var tiles: Array[UiButton] = []


func _init(h: Hud) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in MAX:
		var b := UiButton.new("", -1, _use.bind(i))
		b.painter = _paint.bind(i)
		b.held.connect(_toggle.bind(i))
		b.pull = _pull.bind(i)
		b.visible = false
		tiles.append(b)
		add_child(b)


## Bedienelemente, die gerade zu sehen sind, für Hud.covers().
func shown_controls() -> Array:
	return tiles if visible else []


## Liest die Auswahl neu ein und ordnet die Tasten rechtsbündig. full: ganze Breite, keep: Platz, den die
## gewählten Schiffe links brauchen. Liefert die Breite, die sie brauchen.
func arrange(full: float, keep: float) -> float:
	var sel := hud.view.selected()
	visible = not sel.is_empty()
	_scan(sel)
	var view := hud.view
	if view.aiming == BattleView.AIM_MODULE and not rows.any(func(r: Row) -> bool: return r.m == view.module):
		view.aiming = -1
	if not visible or rows.is_empty():
		return 0.0
	var n := rows.size()
	var lines := 1 if (full - keep + GAP) / n - GAP >= SLOT else 2
	var cols := ceili(float(n) / lines)
	var w := clampf((full - keep + GAP) / cols - GAP, 48.0, WIDE)
	var h := (Hud.CARD_H - (lines - 1) * 4.0) / lines
	for i in MAX:
		var b := tiles[i]
		b.visible = i < rows.size()
		if b.visible:
			b.position = Vector2(full - (i % cols + 1) * (w + GAP) + GAP, (i / cols) * (h + 4.0))
			b.size = Vector2(w, h)
			b.queue_redraw()
	return cols * (w + GAP) - GAP


func _scan(sel: Array[Unit]) -> void:
	rows.clear()
	var by := {}
	var list := sel.duplicate()
	list.sort_custom(func(a: Unit, b: Unit) -> bool: return a.def.cost > b.def.cost if a.def.cost != b.def.cost else a.id < b.id)
	for u: Unit in list:
		if u.mod_cd.size() != u.def.modules.size():
			continue
		for i in u.def.modules.size():
			var m := u.def.modules[i]
			var r: Row = by.get(m)
			if r == null:
				if rows.size() == MAX:
					continue
				r = Row.new()
				r.m = m
				r.wait = INF
				by[m] = r
				rows.append(r)
			r.units.append(u)
			if m.kind == ModuleDef.Kind.HANGAR:
				r.out += u.wing_n
				r.bay += u.bay
				if u.bay > 0 or u.wing_n > 0:
					r.ready += 1
				continue
			if u.mod_on[i] > 0.0:
				r.on += 1
			if u.mod_cd[i] <= 0.0 and u.warp <= 0.0:
				r.ready += 1
			var charge := hud.view.sim.teams[hud.view.sim.me].charge
			var left := maxf(0.0, u.mod_cd[i]) / charge
			if left < r.wait:
				r.wait = left
				r.full = (m.cooldown + m.time) / charge


# ------------------------------------------------------------------ Bedienung

func _use(i: int) -> void:
	if i >= rows.size():
		return
	var r := rows[i]
	var view := hud.view
	var sim := view.sim
	if r.m.aimed():
		if view.aiming == BattleView.AIM_MODULE and view.module == r.m:
			view.aiming = -1
			hud.refresh()
			return
		if r.ready == 0:
			_deny(r)
			return
		var sel := view.selected().duplicate()
		view.aim_warp(PackedInt32Array())
		view.box_mode = false
		view.select(sel)
		view.module = r.m
		view.aiming = BattleView.AIM_MODULE
		hud.toast("%s: Tippe auf die Karte, wohin" % r.m.title, Kit.GOLD, 4.0)
	elif r.m.kind == ModuleDef.Kind.HANGAR and r.out > 0:
		sim.tell(&"recall", [r.units])
		hud.toast("%d Jäger kommen zurück" % r.out, Kit.ICE, 2.0)
		Sfx.play("click", 0.6, 0.8)
	else:
		var n: int = sim.tell(&"use_module", [r.units, r.m, Vector2.INF])
		if n == 0:
			_deny(r)
			return
		if r.m.kind == ModuleDef.Kind.HANGAR:
			hud.toast("%d Jäger starten" % r.bay, Kit.ICE, 2.0)
		else:
			hud.toast("%s%s" % [r.m.title, " bei %d Schiffen" % n if n > 1 else ""], Kit.GREEN, 1.6)
		Sfx.buzz(20)
	hud.refresh()


## Sagt, warum es gerade nicht geht, vom Schiff aus, das am ehesten bereit wäre.
func _deny(r: Row) -> void:
	var say := ""
	for u in r.units:
		say = Modules.problem(hud.view.sim, u, Modules.slot(u.def, r.m))
		if not say.contains(" lädt "):
			break
	if say.contains(" lädt "):
		say = "%s lädt noch %d s" % [r.m.title, ceili(r.wait)]
	hud.toast("%s wirkt schon" % r.m.title if say == "" else say, Kit.GOLD, 2.0)
	Sfx.play("deny", 0.5)


func _pull(p: Vector2, phase: UiButton.Pull, i: int) -> void:
	if i >= rows.size() or not rows[i].m.aimed():
		return
	var r := rows[i]
	if r.ready == 0:
		if phase == UiButton.Pull.DROP:
			_deny(r)
		return
	hud._pull(phase, p, func() -> void:
		hud.view.module = r.m
		hud.view.input.pull_order(hud.view.selected().duplicate(), BattleInput.Aim.MODULE, p))


## Lange drücken: erklärt das Modul und schaltet seine Automatik um.
func _toggle(i: int) -> void:
	if i >= rows.size():
		return
	var m := rows[i].m
	if m.aimed():
		hud.toast("%s: %s" % [m.title, m.hint], Kit.ICE, 6.0)
		return
	var off := hud.view.sim.teams[hud.view.sim.me].manual.keys()
	if off.has(m.id):
		off.erase(m.id)
	else:
		off.append(m.id)
	hud.view.sim.tell(&"option", [hud.view.sim.me, "manual", off])
	App.settings.manual = off
	App.save_settings()
	hud.toast("%s: %s %s" % [m.title, m.hint, "Automatik AUS, nur auf Knopfdruck." if off.has(m.id) else "Automatik AN, die Mannschaft nutzt es von selbst."], Kit.GOLD if off.has(m.id) else Kit.GREEN, 6.0)
	hud.refresh()


# ------------------------------------------------------------------ Zeichnen

func _paint(b: UiButton, r: Rect2, down: bool, i: int) -> void:
	if i >= rows.size():
		return
	var row := rows[i]
	var m := row.m
	var view := hud.view
	var aim := (view.aiming == BattleView.AIM_MODULE or view.input.aim == BattleInput.Aim.MODULE) and view.module == m
	var hangar := m.kind == ModuleDef.Kind.HANGAR
	var ok := row.ready > 0
	var busy := row.on > 0 or row.out > 0
	var tone := Kit.AMBER if aim else (Kit.GREEN if busy else Kit.ICE)
	Kit.key(b, r, down, aim or busy, tone, not ok and not busy)
	var tall := r.size.y > 60.0
	var named := tall and r.size.x >= NAMED
	var c := Vector2(r.size.x * 0.5, 33.0 if named else r.size.y * (0.42 if tall else 0.5))
	Kit.module(b, m.kind, c, 42.0 if tall else 29.0, tone if ok or busy or aim else Color(0.5, 0.57, 0.63))
	var n := row.units.size()
	if named:   # genug Platz: Name und Zustand stehen darunter
		var say := ""
		if hangar:
			say = "%d draußen" % row.out if row.out > 0 else ("%d startklar" % row.bay if row.bay > 0 else "wird betankt")
		elif aim:
			say = "Ort antippen"
		elif row.on > 0:
			say = "läuft" if n == 1 else "%d× läuft" % row.on
		elif ok:
			say = "bereit" if n == 1 else "%d/%d bereit" % [row.ready, n]
		else:
			say = "lädt %d s" % ceili(row.wait)
		Kit.text(b, hud._short(m.title, r.size.x, 14, 8.0, Kit.BOLD), Vector2(r.size.x * 0.5, 64), 14, Kit.TEXT if ok or busy else Kit.DIM, 1, Kit.BOLD)
		Kit.text(b, say, Vector2(r.size.x * 0.5, 78), 13, tone if ok or busy or aim else Kit.DIM, 1)
	elif not ok and not busy and row.wait < INF:
		Kit.text(b, str(ceili(row.wait)), c + Vector2(0, 7), 20, Color.WHITE, 1, Kit.BOLD)
	elif hangar and row.out + row.bay > 0:
		Kit.text(b, str(row.out if row.out > 0 else row.bay), Vector2(r.size.x - 7, r.size.y - 5), 14, Kit.TEXT, 2, Kit.BOLD)
	elif row.ready > 1:
		Kit.text(b, str(row.ready), Vector2(r.size.x - 7, r.size.y - 5), 14, Kit.TEXT, 2, Kit.BOLD)
	if not hangar and not ok and row.wait < INF:
		Kit.meter(b, Rect2(6, r.size.y - 5, r.size.x - 20, 3), 1.0 - row.wait / maxf(row.full, 0.1), Kit.ICE)
	# Oben rechts: grünes A, wenn die Mannschaft es von selbst auslöst, leerer Ring bei „nur auf Knopfdruck“, Fadenkreuz mit Ziel.
	var at := Vector2(r.size.x - 10, 10)
	if m.aimed():
		for q in 4:
			var v := Vector2.from_angle(q * PI / 2.0)
			b.draw_line(at + v * 2.0, at + v * 6.0, Color(tone, 0.85), 1.6, true)
	elif view.sim.teams[view.sim.me].manual.has(m.id):
		b.draw_arc(at, 4.5, 0, TAU, 16, Kit.DIM, 1.5, true)
	else:
		Kit.text(b, "A", at + Vector2(0, 6), 14, Color(Kit.GREEN, 1.0 if ok or busy else 0.55), 1, Kit.BOLD)
