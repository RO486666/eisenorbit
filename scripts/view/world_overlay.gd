class_name WorldOverlay
extends Node2D
## Ringe um Stationen und Kontrollpunkte, Befehlsmarken, Auswahlrahmen.

var view: BattleView
var marks: Array = []      ## [Position, Restzeit, Farbe]
var box := Rect2()
var box_on := false
var aim_radius := 0.0
var aim_pos := Vector2.ZERO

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
	for cp in sim.points:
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
