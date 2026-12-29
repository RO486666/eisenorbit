class_name WorldOverlay
extends Node2D
## Ringe um Stationen und Planeten, Befehlsmarken, Auswahlrahmen.

const KIND_ICONS := [Atlas.IC_ORE, Atlas.IC_ENERGY, Atlas.IC_WEAPON, Atlas.IC_SUPPLY]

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
	var n := clampf(0.62 * z, 0.75, 2.4)
	for t in 2:
		var ts := sim.teams[t]
		var st := ts.station
		if not st.alive:
			continue
		var good := t == 0
		_arc(st.pos, 262, st.hull / st.hull_max, Kit.GREEN if good else Color("ff7a2a"), 13)
		_arc(st.pos, 282, st.shield / st.shield_max, Color("7fe3ff") if good else Color("ffc09a"), 6)
		var g := maxf(1.0, n * 0.8)
		draw_set_transform(st.pos + Vector2(0, -278), 0.0, Vector2(g, g))
		_badge(sim, t)
		draw_set_transform(Vector2.ZERO)
	var seen := view._view_rect.grow(300)
	if view.placing >= 0:
		_draw_sites(sim, z)
	for cp in sim.points:
		if not seen.has_point(cp.pos):
			continue
		var col := Kit.team_color(cp.owner)
		_ring(cp.pos, cp.ring, Color(col, 0.34), 3.0 * n)
		var bar := cp.r + 24.0
		if absf(cp.progress) > 0.01 and absf(cp.progress) < 0.999:
			var c := Kit.team_color(0 if cp.progress > 0 else 1)
			draw_arc(cp.pos, bar, 0, TAU, 64, Color(0, 0.02, 0.05, 0.6), 14.0 * n, true)
			draw_arc(cp.pos, bar, -PI / 2, -PI / 2 + TAU * absf(cp.progress), 64, c, 11.0 * n, true)
		if cp.contested and fmod(sim.time, 0.6) < 0.3:
			draw_arc(cp.pos, bar + 16.0 * n, 0, TAU, 56, Kit.GOLD, 5.0 * n, true)
		# Schild mit Zeichen und Name, bleibt beim Herauszoomen lesbar
		var at := cp.pos + Vector2(0, -cp.r - 52.0 * n)
		var wide := Kit.BOLD.get_string_size(cp.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x * n
		var left := at.x - (wide + 50.0 * n) * 0.5
		draw_rect(Rect2(left - 8.0 * n, at.y - 21.0 * n, wide + 66.0 * n, 42.0 * n), Color(0.01, 0.04, 0.08, 0.72))
		draw_rect(Rect2(left - 8.0 * n, at.y + 19.0 * n, wide + 66.0 * n, 3.0 * n), Color(col, 0.9))
		Kit.icon(self, KIND_ICONS[cp.kind], Vector2(left + 16.0 * n, at.y), 34.0 * n, Color.WHITE if cp.kind == 0 else col.lightened(0.4))
		draw_set_transform(Vector2(left + 42.0 * n, at.y + 9.0 * n), 0.0, Vector2(n, n))
		Kit.text(self, cp.name, Vector2.ZERO, 24, col.lightened(0.55), 0, Kit.BOLD)
		draw_set_transform(Vector2.ZERO)
		if cp.owner >= 0 and not cp.linked:
			Kit.icon(self, Atlas.IC_CUT, Vector2(left + wide + 84.0 * n, at.y), 38.0 * n, Color(Kit.GOLD, 0.6 + 0.4 * sin(sim.time * 6.0)))
	if view.zoom < 0.34 and not view.demo:
		_draw_fleets(sim, z)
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


## Stufe der Werft und Stärke des Planetenschilds, um den Nullpunkt gezeichnet.
func _badge(sim: BattleSim, t: int) -> void:
	var good := t == 0
	var p := PackedVector2Array([Vector2(-32, -34), Vector2(32, -34), Vector2(32, 10), Vector2(0, 36), Vector2(-32, 10)])
	draw_colored_polygon(p, Color("12803f") if good else Color("b3470f"))
	p.append(p[0])
	draw_polyline(p, Color(1, 1, 1, 0.5), 3, true)
	Kit.text(self, str(sim.teams[t].levels[Catalog.Up.YARD]), Vector2(0, 13), 40, Color.WHITE, 1, Kit.BOLD)
	var ward := roundi(sim.ward(t) * 100.0)
	if ward > 0:   # so viel Schaden halten die eigenen Planeten von der Werft ab
		var tone := Color("7fe3ff") if good else Color("ffc09a")
		draw_rect(Rect2(44, -30, 124, 44), Color(0.01, 0.04, 0.08, 0.72))
		draw_rect(Rect2(44, 12, 124.0 * ward / (BattleSim.WARD * 100.0), 3), tone)
		draw_texture_rect_region(Atlas.TEX, Rect2(49, -25, 34, 34), Atlas.RECTS[Atlas.IC_SHIELD], tone)
		Kit.text(self, "%d %%" % ward, Vector2(90, 2), 27, tone.lightened(0.3), 0, Kit.BOLD)


## Weit herausgezoomt sind Schiffe winzig: Marken zeigen, wie viele wo stehen.
func _draw_fleets(sim: BattleSim, z: float) -> void:
	var groups := {}
	for u in sim.units:
		if u.def.role != ShipDef.Role.WARSHIP or u.home != null or u.warp > 0.0 or (u.team == 1 and not u.seen):
			continue
		var k := sim.cell_at(u.pos) * 2 + u.team
		var g: Array = groups.get(k, [Vector2.ZERO, 0, 0, false])
		g[0] += u.pos
		g[1] += 1
		g[2] = maxi(g[2], u.def.tier)
		g[3] = g[3] or u.selected
		groups[k] = g
	for k: int in groups:
		var g: Array = groups[k]
		var col: Color = Color("9dffce") if g[3] else Kit.TEAM[k % 2]
		draw_set_transform(g[0] / g[1] + Vector2(0, 34.0 * z), 0.0, Vector2(z, z))
		draw_rect(Rect2(-29, -14, 58, 28), Color(0.01, 0.04, 0.08, 0.82))
		draw_rect(Rect2(-29, -14, 58, 28), Color(col, 0.9), false, 2.0)
		draw_texture_rect_region(Atlas.TEX, Rect2(-26, -11, 22, 22), Atlas.RECTS[[Atlas.IC_SMALL, Atlas.IC_MID, Atlas.IC_LARGE][g[2]]], col)
		Kit.text(self, str(g[1]), Vector2(12, 7), 19, Color.WHITE, 1, Kit.BOLD)
	draw_set_transform(Vector2.ZERO)


## Eroberungsring: dreht sich langsam, vier Bögen mit Lücken.
func _ring(c: Vector2, r: float, col: Color, w: float) -> void:
	for i in 6:
		var a := i * TAU / 6.0 + view.sky_time * 0.05
		draw_arc(c, r, a, a + 0.78, 14, col, w, true)


## Beim Turmbau: erlaubte Gebiete hervorheben, Reichweite des Turms zeigen.
func _draw_sites(sim: BattleSim, z: float) -> void:
	var pulse := 0.10 + 0.05 * sin(view.clock * 5.0)
	for c in sim.cells.size():
		if sim.holds(0, c) and sim.towers_in(0, c) < BattleSim.TOWERS_PER_SECTOR:
			var line := sim.system.shapes[c].duplicate()
			draw_colored_polygon(line, Color(Kit.GREEN, pulse))
			line.append(line[0])
			draw_polyline(line, Color(Kit.GREEN, 0.7), 3 * z)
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
