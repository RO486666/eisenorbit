class_name WorldOverlay
extends Node2D
## Ringe um Stationen und Kontrollpunkte, Befehlsmarken, Auswahlrahmen.

var view: BattleView
var marks: Array = []      ## [Position, Restzeit, Farbe]
var box := Rect2()
var box_on := false
var ghost := -1            ## Turm, der gerade unter dem Finger liegt
var ghost_pos := Vector2.ZERO
var ghost_ok := false

func tick(dt: float) -> void:
	for i in range(marks.size() - 1, -1, -1):
		marks[i][1] -= dt
		if marks[i][1] <= 0.0:
			marks.remove_at(i)
	queue_redraw()

func _arc(c: Vector2, r: float, frac: float, col: Color, w: float) -> void:
	# Bogen über der Station wie ein Schutzschirm, 124 Grad weit.
	var a0 := deg_to_rad(-152)
	var a1 := deg_to_rad(-28)
	draw_arc(c, r, a0, a1, 40, Color(col, 0.16), w, true)
	if frac > 0.0:
		draw_arc(c, r, a0, lerpf(a0, a1, frac), 40, col, w, true)

func _draw() -> void:
	var sim := view.sim
	if sim == null or sim.teams.size() < 2 or sim.teams[0].station == null:
		return
	var z := 1.0 / view.zoom
	for t in 2:
		var ts := sim.teams[t]
		var st := ts.station
		if not st.alive:
			continue
		var good := t == 0
		_arc(st.pos, 262, st.hull / st.hull_max, Kit.GREEN if good else Color("ff7a2a"), 13)
		_arc(st.pos, 282, st.shield / st.shield_max, Color("7fe3ff") if good else Color("ffc09a"), 6)
		var b := st.pos + Vector2(0, -278)
		var p := PackedVector2Array([b + Vector2(-32, -34), b + Vector2(32, -34), b + Vector2(32, 10), b + Vector2(0, 36), b + Vector2(-32, 10)])
		draw_colored_polygon(p, Color("12803f") if good else Color("b3470f"))
		p.append(p[0])
		draw_polyline(p, Color(1, 1, 1, 0.5), 3, true)
		Kit.text(self, str(ts.levels[Catalog.Up.YARD]), b + Vector2(0, 13), 40, Color.WHITE, 1, Kit.BOLD)
	var seen := view._view_rect.grow(300)
	if view.placing >= 0:
		_draw_sites(sim, z)
	for cp in sim.points:
		if not seen.has_point(cp.pos):
			continue
		var col := Kit.team_color(cp.owner)
		draw_arc(cp.pos, ControlPoint.RADIUS, 0, TAU, 56, Color(col, 0.20), 3, true)
		if absf(cp.progress) > 0.01 and absf(cp.progress) < 0.999:
			var c := Kit.team_color(0 if cp.progress > 0 else 1)
			draw_arc(cp.pos, 108, -PI / 2, -PI / 2 + TAU * absf(cp.progress), 48, c, 11, true)
		if cp.contested and fmod(sim.time, 0.6) < 0.3:
			draw_arc(cp.pos, 122, 0, TAU, 40, Kit.GOLD, 5, true)
		var ic: int = [Atlas.IC_ORE, Atlas.IC_ENERGY, Atlas.IC_WEAPON, Atlas.IC_SUPPLY][cp.kind]
		draw_circle(cp.pos + Vector2(0, -140), 30, Color(0.02, 0.06, 0.1, 0.8))
		draw_arc(cp.pos + Vector2(0, -140), 30, 0, TAU, 32, col, 3, true)
		Kit.icon(self, ic, cp.pos + Vector2(0, -140), 40, Color.WHITE if cp.kind == 0 else col.lightened(0.4))
		if cp.owner >= 0 and not cp.linked:
			Kit.icon(self, Atlas.IC_CUT, cp.pos + Vector2(52, -140), 38, Color(Kit.GOLD, 0.6 + 0.4 * sin(sim.time * 6.0)))
	if view.hud != null:
		var flag := sim.teams[0].rally
		draw_arc(flag, 34, 0, TAU, 32, Color(Kit.GREEN, 0.35), 3, true)
		Kit.icon(self, Atlas.IC_FLAG, flag + Vector2(12, -20), 44, Color(Kit.GREEN, 0.75))
	for s: Array in sim.strikes:
		var k: float = 1.0 - s[0] / 1.6
		draw_arc(s[1], 210, 0, TAU, 56, Color(1, 0.5, 0.2, 0.5 + 0.4 * k), 5, true)
		draw_arc(s[1], 210 * (1.0 - k), 0, TAU, 48, Color(1, 0.8, 0.4, 0.9), 4, true)
	for m: Array in marks:
		var k: float = m[1] / 0.6
		draw_arc(m[0], 20 * z + 30 * z * k, 0, TAU, 32, Color(m[2], k), 3 * z, true)
		draw_circle(m[0], 5 * z, Color(m[2], k))
	if box_on:
		draw_rect(box, Color(Kit.CYAN, 0.10))
		draw_rect(box, Kit.CYAN, false, 2 * z)


## Beim Turmbau: erlaubte Quadranten hervorheben, Reichweite des Turms zeigen.
func _draw_sites(sim: BattleSim, z: float) -> void:
	var cell := sim.map.cell
	var pulse := 0.10 + 0.05 * sin(view.clock * 5.0)
	for c in sim.cells.size():
		if sim.holds(0, c) and sim.towers_in(0, c) < BattleSim.TOWERS_PER_SECTOR:
			var r := Rect2(Vector2(c % sim.map.cols, c / sim.map.cols) * cell, cell).grow(-16)
			draw_rect(r, Color(Kit.GREEN, pulse))
			draw_rect(r, Color(Kit.GREEN, 0.7), false, 3 * z)
	for u: Unit in sim.team_units[0]:
		if u.def.role == ShipDef.Role.TOWER:
			draw_arc(u.pos, u.def.reach(), 0, TAU, 64, Color(Kit.CYAN, 0.35), 2 * z, true)
	if ghost < 0:
		return
	var d := sim.teams[0].fleet.towers[ghost]
	var col := Kit.GREEN if ghost_ok else Kit.RED
	draw_circle(ghost_pos, d.reach(), Color(col, 0.07))
	draw_arc(ghost_pos, d.reach(), 0, TAU, 72, Color(col, 0.8), 3 * z, true)
	Kit.icon(self, Atlas.TW_BASE, ghost_pos, d.length * 1.5, Color(1, 1, 1, 0.85))
	Kit.icon(self, Atlas.NAMES[d.sprite], ghost_pos, d.length * 1.2, Color(1, 1, 1, 0.9))
	draw_arc(ghost_pos, 74, 0, TAU, 40, col, 5, true)
