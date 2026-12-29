class_name ModulePanel
extends Control
## Links neben den Auswahl-Kürzeln: wer gewählt ist und welche Module diese Schiffe haben.
##
## Tippen setzt ein Modul bei allen gewählten Schiffen ein, die es bereit haben. Module mit Ziel
## warten danach auf einen Tipp auf die Karte oder werden gleich dorthin gezogen. Lange drücken
## schaltet die Automatik für dieses Modul ab und wieder an.

const MAX := 12
const TILE := Vector2(158, 54)
const HEAD := Vector2(158, 62)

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
var head: UiButton
var tiles: Array[UiButton] = []


func _init(h: Hud) -> void:
	hud = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	head = UiButton.new("", -1, _look)
	head.painter = _paint_head
	add_child(head)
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
	return [head] + tiles if visible else []


## Liest die Auswahl neu ein und ordnet die Kacheln. room: Platz nach unten.
func arrange(room: float) -> void:
	var sel := hud.view.selected()
	visible = not sel.is_empty()
	_scan(sel)
	var view := hud.view
	if view.aiming == BattleView.AIM_MODULE and not rows.any(func(r: Row) -> bool: return r.m == view.module):
		view.aiming = -1
	if not visible:
		return
	head.size = HEAD
	head.queue_redraw()
	var deep := maxi(1, int((room - HEAD.y - 6.0 + 5.0) / (TILE.y + 5.0)))
	for i in MAX:
		var b := tiles[i]
		b.visible = i < rows.size()
		if b.visible:
			b.position = Vector2((i / deep) * (TILE.x + 5.0), HEAD.y + 6.0 + (i % deep) * (TILE.y + 5.0))
			b.size = TILE
			b.queue_redraw()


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
			var charge := hud.view.sim.teams[0].charge
			var left := maxf(0.0, u.mod_cd[i]) / charge
			if left < r.wait:
				r.wait = left
				r.full = (m.cooldown + m.time) / charge


# ------------------------------------------------------------------ Bedienung

## Antippen des Kopfs holt die gewählten Schiffe ins Bild.
func _look() -> void:
	var c := Vector2.ZERO
	var sel := hud.view.selected()
	if sel.is_empty():
		return
	for u in sel:
		c += u.pos / sel.size()
	hud.view.glide(c, maxf(hud.view.zoom, 0.5))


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
		for u in r.units:
			Modules.recall(sim, u)
		hud.toast("%d Jäger kommen zurück" % r.out, Kit.CYAN, 2.0)
		Sfx.play("click", 0.6, 0.8)
	else:
		var n := Modules.use(sim, r.units, r.m)
		if n == 0:
			_deny(r)
			return
		if r.m.kind == ModuleDef.Kind.HANGAR:
			hud.toast("%d Jäger starten" % r.bay, Kit.CYAN, 2.0)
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
		hud.toast("%s: %s" % [m.title, m.hint], Kit.CYAN, 6.0)
		return
	var off := hud.view.sim.teams[0].manual
	if off.has(m.id):
		off.erase(m.id)
	else:
		off[m.id] = true
	App.settings.manual = off.keys()
	App.save_settings()
	hud.toast("%s: %s %s" % [m.title, m.hint, "Automatik AUS, nur auf Knopfdruck." if off.has(m.id) else "Automatik AN, die Mannschaft nutzt es von selbst."], Kit.GOLD if off.has(m.id) else Kit.GREEN, 6.0)
	hud.refresh()


# ------------------------------------------------------------------ Zeichnen

func _paint_head(b: UiButton, r: Rect2, down: bool) -> void:
	var sel := hud.view.selected()
	if sel.is_empty():
		return
	Kit.panel(b, r, Color(0.06, 0.42, 0.55, 0.94) if down else Color(0.02, 0.09, 0.16, 0.90), Color(Kit.LINE, 0.9), 8)
	var d := sel[0].def
	var hull := 0.0
	var hull_max := 0.0
	var shield := 0.0
	var shield_max := 0.0
	var same := true
	for u in sel:
		same = same and u.def == d
		hull += u.hull
		hull_max += u.hull_max
		shield += u.shield
		shield_max += u.shield_max
	if same:
		hud._ship_icon(b, d, Vector2(33, 24), 58, 34, Color.WHITE)
	else:
		Kit.icon(b, Atlas.IC_ALL, Vector2(33, 24), 32, Color.WHITE)
	Kit.text(b, hud._short(d.title, 92) if same else "Gemischt", Vector2(64, 20), 13, Kit.TEXT, 0, Kit.BOLD)
	var x := 64.0
	if sel.size() > 1:
		var n := "%d Schiffe" % sel.size()
		Kit.text(b, n, Vector2(x, 37), 12, Kit.DIM)
		x += Kit.text_w(n, 12) + 8
	if same and sel.size() == 1:
		for i in sel[0].stars:
			Kit.icon(b, Atlas.IC_STAR, Vector2(x + 7, 32), 14, Kit.GOLD)
			x += 15
	for k in 2:
		var y := 46.0 + k * 7.0
		b.draw_rect(Rect2(8, y, r.size.x - 16, 4), Color(0, 0, 0, 0.6))
		var f: float = [shield / maxf(1.0, shield_max), hull / maxf(1.0, hull_max)][k]
		b.draw_rect(Rect2(8, y, (r.size.x - 16) * f, 4), Color("6fd8ff") if k == 0 else Color("ff5a48").lerp(Kit.GREEN, clampf(f * 1.4 - 0.3, 0.0, 1.0)))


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
	var line := Kit.GOLD if aim else (Kit.GREEN if busy else (Color(Kit.CYAN, 0.95) if ok else Color(Kit.LINE, 0.6)))
	Kit.panel(b, r, Color(Kit.GOLD, 0.34) if aim or down else (Color(0.04, 0.30, 0.20, 0.92) if busy else Color(0.03, 0.17, 0.29, 0.92) if ok else Color(0.02, 0.07, 0.12, 0.90)), line, 8, 2.2 if aim or busy else 1.5)
	var tone := Color(1.0, 0.93, 0.72) if aim else (Kit.CYAN.lightened(0.5) if ok or busy else Color(0.5, 0.6, 0.68))
	Kit.module(b, m.kind, Vector2(27, r.size.y * 0.5), 36.0, tone)
	Kit.text(b, m.title, Vector2(50, 22), 13, Kit.TEXT if ok or busy else Kit.DIM, 0, Kit.BOLD, r.size.x - 52)
	var n := row.units.size()
	var say := ""
	var col := Kit.CYAN
	if hangar:
		say = "%d draußen" % row.out if row.out > 0 else ("%d startklar" % row.bay if row.bay > 0 else "wird betankt")
		col = Kit.GREEN if row.out > 0 else (Kit.CYAN if row.bay > 0 else Kit.DIM)
	elif aim:
		say = "Ort antippen"
		col = Kit.GOLD
	elif row.on > 0:
		say = "läuft" if n == 1 else "läuft bei %d" % row.on
		col = Kit.GREEN
	elif ok:
		say = "bereit" if n == 1 else "%d von %d bereit" % [row.ready, n]
	else:
		say = "lädt %d s" % ceili(row.wait)
		col = Kit.DIM
	Kit.text(b, say, Vector2(50, 40), 12, col)
	if not hangar and not ok and row.wait < INF:
		b.draw_rect(Rect2(8, r.size.y - 6, r.size.x - 20, 3), Color(0, 0, 0, 0.6))
		b.draw_rect(Rect2(8, r.size.y - 6, (r.size.x - 20) * clampf(1.0 - row.wait / maxf(row.full, 0.1), 0.0, 1.0), 3), Kit.CYAN)
	# Rechts: Punkt grün, wenn die Mannschaft es von selbst auslöst, leer bei „nur auf Knopfdruck“.
	var at := Vector2(r.size.x - 15, 37)
	if m.aimed():
		for q in 4:
			var v := Vector2.from_angle(q * PI / 2.0)
			b.draw_line(at + v * 3.0, at + v * 8.0, Color(tone, 0.8), 1.8, true)
	elif view.sim.teams[0].manual.has(m.id):
		b.draw_arc(at, 6.5, 0, TAU, 20, Kit.DIM, 1.6, true)
	else:
		b.draw_circle(at, 8.0, Color(Kit.GREEN, 0.95 if ok or busy else 0.5))
		Kit.text(b, "A", at + Vector2(0, 4.5), 12, Color("05291a"), 1, Kit.BOLD)
