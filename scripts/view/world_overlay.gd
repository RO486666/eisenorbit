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
var ghost_from := Vector2.ZERO   ## Anfang des Ionenwalls
var ghost_ok := false
var _tags := PackedVector2Array([Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF])
var _tag_z := 1.0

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

## Gefecht mit Bodenkampf: unter jeder besetzten Welt steht, was dort zu tun ist. Unter der Maus leuchtet ein Ring.
func _draw_worlds(sim: BattleSim, n: float, big: float) -> void:
	if view.worlds().is_empty():
		return
	var g := maxf(n, big * 0.5)
	var hover := view.world_at(view.get_global_mouse_position()) if Desk.on and not view.input.aiming() and view.placing < 0 else -1
	for w in view.worlds():
		var r := view.world_rect(w.cell)
		if not view._view_rect.grow(300).intersects(r):
			continue
		var at := r.get_center()
		if w.cell == hover:
			draw_arc(at, r.size.x * 0.5 + 10.0 * n, 0, TAU, 72, Color(1, 1, 1, 0.75), 4.0 * n, true)
		if not w.held() or view.invading:   # Im Orbit beschriftet orbit_hud.gd die Planeten.
			continue
		var free := view.landing_block(w.cell) == ""
		var air: Array = [0.0, 0.0, false] if view.station_shields(w.cell) else view.sky(w.cell)
		var say := "%d %s am Boden" % [w.heads(), "Mutanten" if w.folk == "schwarm" else "Kämpfer"]
		if w.name == view.front:
			say = "Hier kämpfen deine Truppen"
		elif free:
			say = "Klicken und landen"
		elif air[0] >= BattleView.SKY_NEED and not air[2] and air[1] > 0.0:
			say = "Zum Landen fehlt eine Fregatte"
		elif air[1] > 0.0 and air[0] > 0.03:
			say = "Lufthoheit %d %%" % roundi(air[0] * 100.0)
		var col := Kit.GREEN if free else Kit.GOLD if air[1] > 0.0 and air[0] > 0.03 else Kit.TEAM[Swarm.TEAM].lerp(Color("b9ff5a"), 0.8) if w.folk == "schwarm" else Kit.RED.lightened(0.25)
		if w.capital:
			say = "%s: %s" % [w.name, say]
		var wide := Kit.BOLD.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x * g
		var p := at + Vector2(-wide * 0.5, r.size.y * 0.5 + 34.0 * g)
		draw_rect(Rect2(p.x - 10.0 * g, p.y - 20.0 * g, wide + 20.0 * g, 29.0 * g), Color(0.01, 0.04, 0.08, 0.72))
		draw_set_transform(p, 0.0, Vector2(g, g))
		Kit.text(self, say, Vector2.ZERO, 19, Color(col, 0.7 + 0.3 * sin(view.clock * 4.0)) if free else col, 0, Kit.BOLD)
		draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	var sim := view.sim
	if sim == null or sim.teams.size() < 2 or sim.teams[sim.me].station == null:
		return
	var z := 1.0 / view.zoom
	var n := clampf(0.62 * z, 0.75, 2.4)
	var big := z * (view.hud.k if view.hud != null else 1.0)   # so groß wie die Schrift der Anzeige
	for t in sim.teams.size():
		var ts := sim.teams[t]
		var st := ts.station
		if not st.alive or sim.fog.owner(sim, sim.home[t]) == Fog.UNKNOWN:
			continue
		var good := ts.side == sim.eye
		_arc(st.pos, 262, st.hull / st.hull_max, Kit.GREEN if good else (Color("ff7a2a") if sim.teams.size() == 2 else Kit.TEAM[t]), 13)
		_arc(st.pos, 282, st.shield / st.shield_max, Color("7fe3ff") if good else Color("ffc09a"), 6)
		var g := maxf(1.0, big * 0.34)
		draw_set_transform(st.pos + Vector2(0, -278), 0.0, Vector2(g, g))
		_badge(sim, t)
		draw_set_transform(Vector2.ZERO)
	var seen := view._view_rect.grow(300)
	if view.placing >= 0:
		_draw_sites(sim, z)
	if not view.warping.is_empty():
		_draw_gates(sim, z)
	for cp in sim.points:
		if not seen.has_point(cp.pos):
			continue
		var own := sim.fog.owner(sim, cp.cell)
		if cp.dead or own == Fog.UNKNOWN:
			continue
		var live := sim.fog.clear(cp.pos)   # sonst so, wie man ihn zuletzt gesehen hat
		var col := Kit.team_color(own)
		_ring(cp.pos, cp.ring, Color(col, 0.34), 3.0 * n)
		var bar := cp.r + 24.0
		if live and cp.progress > 0.01 and cp.progress < 0.999:
			var c := Kit.team_color(cp.by)
			draw_arc(cp.pos, bar, 0, TAU, 64, Color(0, 0.02, 0.05, 0.6), 14.0 * n, true)
			draw_arc(cp.pos, bar, -PI / 2, -PI / 2 + TAU * cp.progress, 64, c, 11.0 * n, true)
		if live and cp.contested and fmod(sim.time, 0.6) < 0.3:
			draw_arc(cp.pos, bar + 16.0 * n, 0, TAU, 56, Kit.GOLD, 5.0 * n, true)
		# Schild mit Zeichen und Name, bleibt beim Herauszoomen lesbar
		var g := maxf(n, big * 0.5)
		var at := cp.pos + Vector2(0, -cp.r - 14.0 * n - 38.0 * g)
		var wide := Kit.BOLD.get_string_size(cp.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x * g
		var left := at.x - (wide + 50.0 * g) * 0.5
		draw_rect(Rect2(left - 8.0 * g, at.y - 21.0 * g, wide + 66.0 * g, 42.0 * g), Color(0.01, 0.04, 0.08, 0.72))
		draw_rect(Rect2(left - 8.0 * g, at.y + 19.0 * g, wide + 66.0 * g, 3.0 * g), Color(col, 0.9))
		Kit.icon(self, KIND_ICONS[cp.kind], Vector2(left + 16.0 * g, at.y), 34.0 * g, Color.WHITE if cp.kind == 0 else col.lightened(0.4))
		draw_set_transform(Vector2(left + 42.0 * g, at.y + 9.0 * g), 0.0, Vector2(g, g))
		Kit.text(self, cp.name, Vector2.ZERO, 24, col.lightened(0.55), 0, Kit.BOLD)
		draw_set_transform(Vector2.ZERO)
		if live and cp.dome:
			Kit.icon(self, Atlas.IC_DOME, Vector2(left - 32.0 * g, at.y), 36.0 * g, Kit.WARP[cp.owner].lightened(0.35))
		if live and cp.owner >= 0 and not cp.linked:
			Kit.icon(self, Atlas.IC_CUT, Vector2(left + wide + 84.0 * g, at.y), 38.0 * g, Color(Kit.GOLD, 0.6 + 0.4 * sin(sim.time * 6.0)))
	_draw_worlds(sim, n, big)
	if sim.camp != null and sim.camp.base == null and sim.camp.team == sim.me:
		_draw_camp(sim, sim.camp, n, big)
	if sim.swarm is Purge:
		_draw_purge(sim, sim.swarm, z, n, big)
	elif sim.swarm != null:
		_draw_swarm(sim, z, n, big)
		if sim.swarm is Siege:
			_draw_home(sim, sim.swarm, z, n, big)
	if view.zoom < 0.34:
		_draw_fleets(sim, big)
	_draw_tags(big)
	_draw_hulks(sim, z, big)
	_draw_calls(z)
	_draw_parts(big)
	_draw_orders(z)
	_draw_missions(z, n)
	if view.input.aiming() and view.input.spot != Vector2.INF:
		if view.input.aim == BattleInput.Aim.MODULE:
			_draw_module(z)
		elif view.input.aim >= BattleInput.Aim.BLOCK:
			_draw_plan(z, n)
		else:
			_draw_aim(z)
	if view.hud != null and sim.teams[sim.me].auto:
		var flag := sim.teams[sim.me].rally
		draw_arc(flag, 34, 0, TAU, 32, Color(Kit.GREEN, 0.35), 3, true)
		Kit.icon(self, Atlas.IC_FLAG, flag + Vector2(12, -20), 44, Color(Kit.GREEN, 0.75))
	for b: Array in sim.probes:   # Restzeit der eigenen Sonden
		if b[2] == 0 and b[0] >= 0.0:
			draw_arc(b[1], b[3], 0, TAU, 96, Color(0.45, 0.9, 1.0, 0.22), 2.0 * z, true)
			draw_arc(b[1], 42.0, -PI / 2, -PI / 2 + TAU * (1.0 - b[0] / b[4]), 32, Color(0.6, 0.95, 1.0, 0.9), 4.0 * z, true)
	for s: Array in sim.strikes:
		if s[0] > 1.6:
			continue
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


## Wie weit befallene Planeten gefressen sind, und wo die nächste Welle hereinbricht.
func _draw_swarm(sim: BattleSim, z: float, n: float, big: float) -> void:
	var acid: Color = Kit.TEAM[Swarm.TEAM]
	for cp in sim.points:
		if cp.dead or cp.eaten < 0.01 or not view._view_rect.grow(400).has_point(cp.pos):
			continue
		var on := cp.owner == Swarm.TEAM
		var r := cp.r + 14.0 + 6.0 * n
		draw_arc(cp.pos, r, 0, TAU, 72, Color(0, 0.02, 0.05, 0.65), 15.0 * n, true)
		draw_arc(cp.pos, r, -PI / 2, -PI / 2 + TAU * cp.eaten, 72, Kit.RED.lerp(acid, 0.5 + 0.5 * sin(view.clock * 5.0)) if on else Color(Kit.GREEN, 0.8), 12.0 * n, true)
		if on:
			var g := maxf(n, big * 0.5)
			draw_set_transform(cp.pos + Vector2(0, r + 30.0 + 34.0 * g), 0.0, Vector2(g, g))
			var s := "%d %% gefressen" % int(cp.eaten * 100.0)
			var w := Kit.text_w(s, 22, Kit.BOLD) + 24.0
			draw_rect(Rect2(-w * 0.5, -22, w, 32), Color(0.01, 0.04, 0.08, 0.72))
			Kit.text(self, s, Vector2(0, 3), 22, acid.lightened(0.3), 1, Kit.BOLD)
			draw_set_transform(Vector2.ZERO)
	var soon := sim.swarm.wait < 10.0
	var k := maxf(1.0, big * 0.16)
	for g in sim.swarm.gates if sim.swarm.warned() else PackedVector2Array():
		var d := (sim.system.center - g).normalized()
		var beat := fmod(view.clock * (1.6 if soon else 0.8), 1.0)
		for i in 3:   # Pfeile laufen ins System hinein
			var a := clampf(1.0 - absf(i - beat * 3.0 + 0.3), 0.15, 1.0)
			var q := g + d * (120.0 + i * 130.0) * k
			var l := 95.0 * k
			draw_polyline(PackedVector2Array([q - d.rotated(0.75) * l, q, q - d.rotated(-0.75) * l]), Color(acid, a * (0.9 if soon else 0.55)), 16.0 * k, true)


## Heimatverteidigung: wie viel von der Heimatwelt übrig ist und wo die Schwarmwelt liegt.
func _draw_home(sim: BattleSim, w: Siege, z: float, n: float, big: float) -> void:
	var at := Siege.world(sim)
	var g := maxf(n, big * 0.5)
	if w.life < 0.985 and view._view_rect.grow(700).has_point(at):
		var r := Siege.PLANET + 26.0 + 6.0 * n
		var hot := w.gnawed and fmod(view.clock, 0.6) < 0.3
		draw_arc(at, r, 0, TAU, 96, Color(0, 0.02, 0.05, 0.65), 20.0 * n, true)
		draw_arc(at, r, -PI / 2, -PI / 2 + TAU * w.life, 96, Kit.RED if hot else Kit.health(w.life), 15.0 * n, true)
		_tag(at + Vector2(0, r + 30.0 + 30.0 * g), "Heimatwelt %d %%" % ceili(w.life * 100.0), Kit.RED if w.gnawed else Kit.TEXT, g)
	if w.trade != null:
		_draw_trade(w, z, big)
	if w.around:
		return
	var out := Vector2.from_angle(w.side)
	var rim := w._rim(sim, w.side)
	var acid: Color = Kit.TEAM[Swarm.TEAM]
	_tag(rim - out * 170.0 * big + Vector2(0, -40.0 * big), "Schwarmwelt: %s Lichtjahre" % ("%.1f" % w.far).replace(".", ","), acid.lightened(0.25), big)
	for i in 3:
		var q := rim - out * (70.0 + i * 26.0) * big
		var l := 20.0 * big
		draw_polyline(PackedVector2Array([q + out.rotated(2.4) * l, q, q + out.rotated(-2.4) * l]), Color(acid, 0.75 - i * 0.2), 4.0 * big, true)


## Handelswege als goldene Striche, vorn steht die Stufe, und was die Händler gerade abliefern.
func _draw_trade(w: Siege, z: float, big: float) -> void:
	for r: Dictionary in w.trade.routes.values():
		var way: PackedVector2Array = r.way
		var busy: bool = r.out > 0
		for i in way.size() - 1:
			var d := way[i + 1] - way[i]
			var far := d.length() - Trade.DOCK
			var dir := d.normalized()
			var gap := 150.0 * maxf(1.0, big * 0.12)
			var x := fmod(view.clock * 90.0, gap)
			while x < far:
				var p := way[i] + dir * x
				draw_line(p, p + dir * gap * 0.42, Color(Kit.AMBER, 0.55 if busy else 0.22), 3.0 * z, true)
				x += gap
		_tag(way[0].lerp(way[1], 0.4) if r.post < 0 else way[0] + Vector2(0, 190.0 + 20.0 * big), "Handel Stufe %d" % (r.level + 1), Kit.AMBER, big * 0.8)


## Kleine Meldungen, die über einem Ort aufsteigen: Gutschriften und zerschossene Trefferzonen.
func _draw_calls(z: float) -> void:
	for i in range(view._paid.size() - 1, -1, -1):
		var e: Array = view._paid[i]
		var t: float = view.clock - e[2]
		if t > 2.2:
			view._paid.remove_at(i)
			continue
		draw_set_transform(e[0] - Vector2(0, (60.0 + 60.0 * t) * z), 0.0, Vector2(z, z) * 1.2)
		Kit.text(self, e[1], Vector2(2, 2), 26, Color(0, 0, 0, 0.7 * minf(1.0, 2.2 - t)), 1, Kit.BOLD)
		Kit.text(self, e[1], Vector2.ZERO, 26, Color(e[3] if e.size() > 3 else Kit.AMBER, minf(1.0, 2.2 - t)), 1, Kit.BOLD)
		draw_set_transform(Vector2.ZERO)


## Was in den Wracks noch steckt. Weit herausgezoomt nur ein Erzzeichen.
func _draw_hulks(sim: BattleSim, z: float, big: float) -> void:
	for r in sim.rocks:
		if r.hulk == null or r.ore < 20.0 or sim.time - r.born < 3.0 or not view._view_rect.grow(100).has_point(r.pos) or not sim.fog.clear(r.pos):
			continue
		var at := r.pos + Vector2(0, r.hulk.radius * 0.5 + 18.0 * big)
		if view.zoom < 0.3:
			Kit.icon(self, Atlas.IC_ORE, r.pos, 20.0 * big, Color(1, 1, 1, 0.8))
			continue
		draw_set_transform(at, 0.0, Vector2(big, big))
		var s := Kit.num(r.ore)
		var w := Kit.text_w(s, 14, Kit.BOLD)
		Kit.icon(self, Atlas.IC_ORE, Vector2(-w * 0.5 - 3, 0), 18.0)
		Kit.text(self, s, Vector2(9.0 - w * 0.5, 5), 14, Kit.AMBER, 0, Kit.BOLD)
		draw_set_transform(Vector2.ZERO)


## Tasten für die Trefferzonen des Großschiffs, das gerade im Visier ist. Immer gleich groß, wie weit man auch weg ist.
func _draw_parts(big: float) -> void:
	var u := view.input.host()
	if u == null:
		return
	var side := BattleInput.PART_KEY * (0.82 if Desk.on else 1.0)
	var pick := view.input.picked(u)
	for e: Array in view.input.part_keys(u):
		var z: int = e[0]
		var c: Vector2 = e[1]
		var left := u.parts[z]
		var gone := left <= 0.0
		var on := pick == z and not gone
		var at := u.part_spot(z) - Vector2(0, u.lift * BattleView.RISE)
		at = u.pos + HullBatch.lay(at - u.pos)
		var tone := Kit.ICE if on else Color(0.75, 0.82, 0.9, 0.55)
		draw_line(c - Vector2(0, side * 0.5 * big), at, Color(0, 0.02, 0.05, 0.6), 4.0 * big, true)
		draw_line(c - Vector2(0, side * 0.5 * big), at, tone, 1.8 * big, true)
		draw_arc(at, (9.0 + (2.0 * sin(view.clock * 6.0) if on else 0.0)) * big, 0, TAU, 24, Kit.RED if gone else tone, 2.4 * big, true)
		draw_set_transform(c, 0.0, Vector2(big, big))
		var r := Rect2(-side * 0.5, -side * 0.5, side, side)
		Kit.key(self, r, false, on, Kit.ICE, gone)
		Kit.icon(self, BattleView.PART_ICONS[z], Vector2(0, -2), side * 0.56, Color(1.0, 0.45, 0.35, 0.55) if gone else (Color.WHITE if on else Color(0.88, 0.92, 0.97)))
		if gone:
			draw_line(Vector2(-side, -side) * 0.24, Vector2(side, side) * 0.24, Kit.RED, 3.0, true)
		else:
			Kit.meter(self, Rect2(-side * 0.36, side * 0.5 - 8.0, side * 0.72, 4.0), left, Kit.health(left))
		var s := view.part_name(u.team, z)
		Kit.text(self, s, Vector2(1, side * 0.5 + 14), 12, Color(0, 0, 0, 0.8), 1, Kit.BOLD)
		Kit.text(self, s, Vector2(0, side * 0.5 + 13), 12, Kit.ICE if on else (Kit.DIM if gone else Kit.TEXT), 1, Kit.BOLD)
		draw_set_transform(Vector2.ZERO)


## Bereich, den ein Verband hält. Wo gerade gekämpft wird, leuchtet er rot.
func _zone(at: Vector2, r: float, col: Color, hot: bool, n: float) -> void:
	var c := Kit.RED if hot else col
	draw_circle(at, r, Color(c, 0.05))
	draw_arc(at, r, 0, TAU, 96, Color(c, col.a * 0.5), 2.5 * n, true)
	for i in 4:
		var q := i * TAU / 4.0 + view.clock * 0.05
		draw_arc(at, r, q, q + 0.5, 16, Color(c, col.a), 7.0 * n, true)


## Beim Bauen in der Heimatverteidigung: kein Gebiet, nur was schon steht und wo der Finger ist.
func _draw_free(sim: BattleSim, w: Siege, z: float) -> void:
	var duty := sim.teams[sim.me].towers[view.placing].duty
	var beat := 0.5 + 0.5 * sin(view.clock * 5.0)
	if duty == ShipDef.Duty.DYSON:
		var sun: Vector2 = sim.system.suns[0][0]
		var wide := Siege.ring(sim)
		draw_set_transform(sun, 0.0, Vector2(1.0, HullBatch.FLAT))
		draw_arc(Vector2.ZERO, wide, 0, TAU, 96, Color(Kit.GREEN, 0.35 + 0.4 * beat), 6.0 * z, true)
		draw_set_transform(Vector2.ZERO)
		var next := w._slot(sim)
		if next >= 0:
			draw_arc(Siege.panel_at(sim, next), 150.0 + 12.0 * beat, 0, TAU, 48, Color(Kit.GREEN, 0.9), 4.0 * z, true)
		return
	if duty == ShipDef.Duty.OUTPOST and ghost >= 0:
		draw_arc(ghost_pos, BattleSim.OUTPOST, 0, TAU, 96, Color(Kit.GREEN if ghost_ok else Kit.RED, 0.5), 3.0 * z, true)
		draw_dashed_line(ghost_pos, sim.teams[sim.me].station.pos, Color(Kit.AMBER, 0.6), 3.0 * z, 40.0 * z)
	if duty != ShipDef.Duty.WALL:
		return
	for u: Unit in sim.team_units[sim.me]:   # Hier lässt sich anschließen.
		if u.def.duty == ShipDef.Duty.WALL and u.alive:
			draw_arc(u.pos, 74.0 + 6.0 * beat, 0, TAU, 32, Color(Kit.GREEN, 0.8), 3.0 * z, true)
	if ghost < 0:
		return
	var d := sim.teams[sim.me].towers[ghost]
	var spots := w.wall_spots(sim, ghost_from, ghost_pos)
	var ok := sim.teams[sim.me].ore >= d.cost * spots.size()
	var col := Kit.GREEN if ok else Kit.GOLD
	draw_line(ghost_from, ghost_pos, Color(col, 0.30), 26.0, true)
	draw_line(ghost_from, ghost_pos, Color(col, 0.9), 4.0 * z, true)
	for p in spots:
		var fits := w.site_problem(sim, ghost, p) == ""
		Portraits.draw(self, d.sprite, p, d.length * 1.6, d.length * 1.6, Color(1, 1, 1, 0.9))
		draw_arc(p, 74, 0, TAU, 40, col if fits else Kit.RED, 5, true)
	var g := maxf(1.0, 1.05 * z)
	_tag(ghost_pos + Vector2(0, -96.0 - 34.0 * g), "%d Pfeiler, %d Erz" % [spots.size(), spots.size() * d.cost] if spots.size() > 0 else "Hier steht schon einer", col, g)


## Noch ohne Werft: Wo sie stehen kann, und wie weit die Bauschiffe sind.
func _draw_camp(sim: BattleSim, camp: Camp, n: float, big: float) -> void:
	var g := maxf(n, big * 0.5)
	var seen := view._view_rect.grow(500)
	for cp in sim.points:
		if not seen.has_point(cp.pos) or camp.problem(sim, cp) != "" or camp.site != null and camp.site != cp:
			continue
		var p := Purge.yard(sim, cp)
		var hurry := camp.crew < 0
		if camp.site == cp:
			draw_arc(p, 236.0, 0, TAU, 72, Color(0, 0.02, 0.05, 0.6), 16.0 * n, true)
			draw_arc(p, 236.0, -PI / 2, -PI / 2 + TAU * cp.works, 72, Kit.RED if hurry else Kit.GOLD, 12.0 * n, true)
		else:
			for i in 6:
				var a := view.clock * 0.25 + i * TAU / 6.0
				draw_arc(p, 170.0, a, a + TAU / 9.0, 10, Color(Kit.GOLD, 0.35 + 0.25 * sin(view.clock * 3.0)), 5.0 * n, true)
		_tag(p + Vector2(0, (270.0 if camp.site == cp else 200.0) + 24.0 * g), ("Gegner zu nah" if hurry else "Werft %d %%" % int(cp.works * 100.0)) if camp.site == cp else "Platz für deine Werft", Kit.RED if hurry and camp.site == cp else Kit.GOLD, g)


## Säuberung: Brutstöcke, alte Stationen mit Baufortschritt und geortete Signale.
func _draw_purge(sim: BattleSim, raid: Purge, z: float, n: float, big: float) -> void:
	var acid: Color = Kit.TEAM[Swarm.TEAM]
	var seen := view._view_rect.grow(500)
	var g := maxf(n, big * 0.5)
	var lair := sim.center_of(raid.heart)
	if not raid.dead_heart and seen.has_point(lair) and sim.fog.knows(sim, raid.heart):
		_tag(lair + Vector2(0, Purge.LAIR + 40.0 + 40.0 * g), "Brutplanet: noch %d Brutst%s" % [raid._nest_hives, "ock" if raid._nest_hives == 1 else "öcke"] if raid._nest_hives > 0 else "Brutplanet: jetzt angreifen!", acid.lightened(0.3), g)
	for cp in sim.points:
		if not seen.has_point(cp.pos) or not sim.fog.knows(sim, cp.cell):
			continue
		if cp.owner == Swarm.TEAM and sim.fog.clear(cp.pos):
			_tag(cp.pos + Vector2(0, cp.r + 40.0 + 40.0 * g), "%d Brutst%s" % [cp.hives, "ock" if cp.hives == 1 else "öcke"] if cp.hives > 0 else "Ring halten", acid.lightened(0.3), g)
		if cp.site and raid.base == null:
			var p := Purge.yard(sim, cp)
			var hurry := raid._site == cp and raid._crew < 0
			if cp.works > 0.0:
				draw_arc(p, 236.0, 0, TAU, 72, Color(0, 0.02, 0.05, 0.6), 16.0 * n, true)
				draw_arc(p, 236.0, -PI / 2, -PI / 2 + TAU * cp.works, 72, Kit.RED if hurry else Kit.GOLD, 12.0 * n, true)
			else:
				draw_arc(p, 236.0, view.clock * 0.3, view.clock * 0.3 + TAU * 0.8, 64, Color(Kit.GOLD, 0.45 + 0.3 * sin(view.clock * 3.0)), 5.0 * n, true)
			_tag(p + Vector2(0, 270.0 + 24.0 * g), ("Gegner zu nah" if hurry else "Werft %d %%" % int(cp.works * 100.0)) if cp.works > 0.0 else "Alte Station", Kit.RED if hurry else Kit.GOLD, g)
	for f: Array in raid.finds:
		if f[2] != 1 or not seen.has_point(f[0]):
			continue
		var r := 60.0 * g * (1.0 + 0.08 * sin(view.clock * 4.0))
		var at: Vector2 = f[0] - Vector2(0, 110.0 + 50.0 * g)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), Color(0.10, 0.06, 0.01, 0.85))
		draw_polyline(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0), at + Vector2(0, -r)]), Kit.AMBER, 5.0 * g, true)
		draw_set_transform(at + Vector2(0, 20.0 * g), 0.0, Vector2(g, g))
		Kit.text(self, "?", Vector2.ZERO, 58, Kit.AMBER, 1, Kit.BOLD)
		draw_set_transform(Vector2.ZERO)


## Kleines Schild mit Text, mittig um p.
func _tag(p: Vector2, s: String, col: Color, g: float) -> void:
	draw_set_transform(p, 0.0, Vector2(g, g))
	var w := Kit.text_w(s, 22, Kit.BOLD) + 24.0
	draw_rect(Rect2(-w * 0.5, -22, w, 32), Color(0.01, 0.04, 0.08, 0.72))
	Kit.text(self, s, Vector2(0, 3), 22, col, 1, Kit.BOLD)
	draw_set_transform(Vector2.ZERO)


## Stufe der Werft und Stärke des Planetenschilds, um den Nullpunkt gezeichnet.
func _badge(sim: BattleSim, t: int) -> void:
	var good := sim.teams[t].side == sim.eye
	var p := PackedVector2Array([Vector2(-32, -34), Vector2(32, -34), Vector2(32, 10), Vector2(0, 36), Vector2(-32, 10)])
	var many := sim.teams.size() > 2
	draw_colored_polygon(p, Kit.TEAM[t].darkened(0.45) if many else (Color("12803f") if good else Color("b3470f")))
	if many:   # Wem gehört die Werft?
		var name := view.title(t)
		var w := Kit.text_w(name, 30, Kit.BOLD) + 24.0
		draw_rect(Rect2(-w * 0.5, -84, w, 40), Color(0.01, 0.04, 0.08, 0.72))
		draw_rect(Rect2(-w * 0.5, -46, w, 3), Kit.TEAM[t])
		Kit.text(self, name, Vector2(0, -54), 30, Kit.TEAM[t].lightened(0.5), 1, Kit.BOLD)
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
	var groups: Dictionary = sim.kern.fleets() if sim.kern != null else {}
	for u in sim.units if sim.kern == null else []:
		if u.def.role != ShipDef.Role.WARSHIP or u.home != null or u.warp > 0.0 or not u.shown():
			continue
		if u.team == sim.me and u.group > 0:
			continue   # Verbände tragen ihr eigenes Schild
		var k := sim.cell_at(u.pos) * 8 + u.team
		var g: Array = groups.get(k, [Vector2.ZERO, 0, 0, false])
		g[0] += u.pos
		g[1] += 1
		g[2] = maxi(g[2], u.def.tier)
		g[3] = g[3] or u.selected
		groups[k] = g
	var spots: Array[Vector2] = []
	for k: int in groups:
		var g: Array = groups[k]
		var col: Color = Color("9dffce") if g[3] else Kit.TEAM[k % 8]
		var at: Vector2 = g[0] / g[1] + Vector2(0, 34.0 * z)
		for i in spots.size():   # Marken von Freund und Feind rücken nebeneinander
			for p in spots:
				if absf(p.x - at.x) < 60.0 * z and absf(p.y - at.y) < 30.0 * z:
					at.x = p.x + 61.0 * z
		spots.append(at)
		draw_set_transform(at, 0.0, Vector2(z, z))
		draw_rect(Rect2(-29, -14, 58, 28), Color(0.01, 0.04, 0.08, 0.82))
		draw_rect(Rect2(-29, -14, 58, 28), Color(col, 0.9), false, 2.0)
		draw_texture_rect_region(Atlas.TEX, Rect2(-26, -11, 22, 22), Atlas.RECTS[[Atlas.IC_SMALL, Atlas.IC_MID, Atlas.IC_LARGE][g[2]]], col)
		Kit.text(self, str(g[1]), Vector2(12, 7), 19, Color.WHITE, 1, Kit.BOLD)
	draw_set_transform(Vector2.ZERO)


## Mitte des Schilds eines Verbands: über dem obersten Schiff, weit draußen auf der Gruppe.
func tag_spot(i: int) -> Vector2:
	return _tags[i]


## Fläche dieses Schilds in der Welt, so wie es gemalt wird.
func tag_rect(i: int) -> Rect2:
	return Rect2(_tags[i] + Vector2(-34, -17) * _tag_z, Vector2(68, 40) * _tag_z)


## Schilder dicht beieinander stehender Verbände rücken nebeneinander.
func _place_tags(z: float) -> void:
	_tag_z = z
	for i in Squads.MAX:
		var f := view.squads.infos[i]
		_tags[i] = Vector2.INF
		if f.n == 0:
			continue
		var p := Vector2(f.pos.x, minf(f.top, f.pos.y) - 44.0 * z)
		for k in i:
			for j in i:
				if _tags[j] != Vector2.INF and absf(_tags[j].x - p.x) < 67.0 * z and absf(_tags[j].y - p.y) < 38.0 * z:
					p.x = _tags[j].x + 68.0 * z
		_tags[i] = p


## Nummern der Verbände. Antippen wählt den Verband.
func _draw_tags(z: float) -> void:
	_place_tags(z)
	for i in Squads.MAX:
		var f := view.squads.infos[i]
		if f.n == 0:
			continue
		var col := Squads.TINT[i]
		draw_set_transform(tag_spot(i), 0.0, Vector2(z, z))
		var on := f.picked == f.n
		draw_colored_polygon(PackedVector2Array([Vector2(-8, 13), Vector2(8, 13), Vector2(0, 22)]), Color(col, 0.9))
		draw_rect(Rect2(-32, -15, 64, 29), Color(0.02, 0.22, 0.14, 0.9) if on else Color(0.01, 0.04, 0.08, 0.85))
		draw_rect(Rect2(-32, -15, 26, 29), col)
		draw_rect(Rect2(-32, -15, 64, 29), Kit.GREEN if on else Color(col, 0.9), false, 2.0)
		Kit.text(self, str(i + 1), Vector2(-19, 7), 21, Color("0b2338"), 1, Kit.BOLD)
		Kit.text(self, str(f.n), Vector2(13, 6), 18, Color.WHITE, 1, Kit.BOLD)
	draw_set_transform(Vector2.ZERO)


## Eroberungsring: dreht sich langsam, vier Bögen mit Lücken.
func _ring(c: Vector2, r: float, col: Color, w: float) -> void:
	for i in 6:
		var a := i * TAU / 6.0 + view.sky_time * 0.05
		draw_arc(c, r, a, a + 0.78, 14, col, w, true)


## Beim Turmbau: erlaubte Gebiete hervorheben, Reichweite des Turms zeigen.
func _draw_sites(sim: BattleSim, z: float) -> void:
	var pulse := 0.10 + 0.05 * sin(view.clock * 5.0)
	var duty := sim.teams[sim.me].towers[view.placing].duty
	var mines := duty == ShipDef.Duty.MINES
	if duty == ShipDef.Duty.DIG:
		_draw_rocks(sim, z)
		return
	for f in sim.fields:
		if f.team == sim.me:
			draw_arc(f.pos, MineField.R + 20.0, 0, TAU, 40, Color(Kit.GOLD, 0.6), 2 * z, true)
	if sim.swarm is Siege:
		_draw_free(sim, sim.swarm, z)
		if duty >= ShipDef.Duty.WALL:
			return
	for c in sim.cells.size() if sim.map.lone == 0 else 0:
		if not mines and sim.holds(sim.me, c) and sim.towers_in(sim.me, c) < BattleSim.TOWERS_PER_SECTOR:
			var line := sim.system.shapes[c].duplicate()
			draw_colored_polygon(line, Color(Kit.GREEN, pulse))
			line.append(line[0])
			draw_polyline(line, Color(Kit.GREEN, 0.7), 3 * z)
	for u: Unit in sim.team_units[sim.me]:
		if u.def.role == ShipDef.Role.TOWER and u.def.duty == ShipDef.Duty.GUN:
			draw_arc(u.pos, u.def.reach(), 0, TAU, 64, Color(Kit.CYAN, 0.35), 2 * z, true)
	if ghost < 0:
		return
	var d := sim.teams[sim.me].towers[ghost]
	var col := Kit.GREEN if ghost_ok else Kit.RED
	var row := view.input.row_spots(ghost_from, ghost_pos)
	if row.size() > 1:
		_draw_row(sim, d, row, z)
		return
	if d.duty == ShipDef.Duty.MINES:
		draw_circle(ghost_pos, MineField.R, Color(col, 0.10))
		draw_arc(ghost_pos, MineField.R + 20.0, 0, TAU, 56, Color(col, 0.8), 3 * z, true)
		for k in MineField.COUNT:
			draw_circle(ghost_pos + Vector2.from_angle(k * 2.39996) * MineField.R * sqrt((k + 0.4) / MineField.COUNT), 11.0, Color(col, 0.65))
		return
	var r := d.reach()
	var mid := ghost_pos
	var c := sim.cell_at(ghost_pos)
	if d.duty == ShipDef.Duty.SHIELD and (sim.cells[c] != null or sim.map.lone > 0):   # zeigt die Kuppel, die daraus wird
		r = sim.dome_radius(c)
		mid = sim.dome_center(c)
	if r > 0.0:
		draw_circle(mid, r, Color(col, 0.07))
		draw_arc(mid, r, 0, TAU, 72, Color(col, 0.8), 3 * z, true)
	Portraits.draw(self, d.sprite, ghost_pos, d.length * 1.6, d.length * 1.6, Color(1, 1, 1, 0.9))
	draw_arc(ghost_pos, 74, 0, TAU, 40, col, 5, true)


## Gezogene Reihe von Anlagen: grün, was stehen kann und bezahlbar ist.
func _draw_row(sim: BattleSim, d: ShipDef, row: PackedVector2Array, z: float) -> void:
	var n := 0
	var purse := sim.teams[sim.me].ore
	for p in row:
		var fits := purse >= d.cost and sim.tower_problem(sim.me, ghost, p) == ""
		if fits:
			n += 1
			purse -= d.cost
		if d.duty == ShipDef.Duty.MINES:
			draw_circle(p, MineField.R, Color(Kit.GREEN if fits else Kit.RED, 0.12))
			draw_arc(p, MineField.R, 0, TAU, 40, Color(Kit.GREEN if fits else Kit.RED, 0.8), 3 * z, true)
		else:
			Portraits.draw(self, d.sprite, p, d.length * 1.6, d.length * 1.6, Color(1, 1, 1, 0.9 if fits else 0.4))
			draw_arc(p, 50, 0, TAU, 32, Kit.GREEN if fits else Kit.RED, 4, true)
	var g := maxf(1.0, 1.05 * z)
	_tag(row[-1] + Vector2(0, -80.0 - 34.0 * g), "%d mal %s, %d Erz" % [n, d.title, n * d.cost], Kit.GREEN if n == row.size() else Kit.GOLD, g)


## Beim Bergwerk leuchten die Erzbrocken, auf denen es stehen kann.
func _draw_rocks(sim: BattleSim, z: float) -> void:
	var beat := 0.5 + 0.5 * sin(view.clock * 5.0)
	var pick := sim.rock_near(ghost_pos) if ghost >= 0 else null
	for f in sim.free_rocks(sim.me):
		var w := 70.0 * f.size + 16.0
		draw_circle(f.pos, w, Color(Kit.GREEN, 0.10 + 0.10 * beat))
		draw_arc(f.pos, w + 5.0 * beat, 0, TAU, 40, Color(Kit.GREEN, 0.9), 3.5 * z, true)
		if f != pick:
			var y := f.pos.y - w - (22.0 + 6.0 * beat) * z
			draw_colored_polygon(PackedVector2Array([Vector2(f.pos.x - 10 * z, y), Vector2(f.pos.x + 10 * z, y), Vector2(f.pos.x, y + 13 * z)]), Kit.GREEN)
	if ghost < 0:
		return
	var d := sim.teams[sim.me].towers[ghost]
	var at := pick.pos if pick != null else ghost_pos
	var col := Kit.GREEN if ghost_ok else Kit.RED
	Portraits.draw(self, d.sprite, at, d.length * 1.7, d.length * 1.7, Color(1, 1, 1, 0.92 if pick != null else 0.55))
	draw_arc(at, 84, 0, TAU, 40, col, 4 * z, true)


## Beim Einspringen: rot, wo es nicht geht.
func _draw_gates(sim: BattleSim, z: float) -> void:
	var pulse := 0.09 + 0.04 * sin(view.clock * 5.0)
	for c in sim.cells.size():
		if sim.hostile(sim.me, maxi(-1, sim.fog.owner(sim, c))):
			var line := sim.system.shapes[c].duplicate()
			draw_colored_polygon(line, Color(Kit.RED, pulse))
			line.append(line[0])
			draw_polyline(line, Color(Kit.RED, 0.75), 3 * z)
	for s: Array in sim.system.suns:
		draw_arc(s[0], s[1] + 170.0, 0, TAU, 72, Color(Kit.RED, 0.55), 3 * z)
	for a in sim.zones:
		if a.kind == Zone.Kind.BELT and sim.fog.explored(a.pos):
			draw_circle(a.pos, a.r, Color(Kit.RED, pulse * 0.7))


## Gestrichelte Bahn, die Striche wandern in Flugrichtung.
func _path(a: Vector2, b: Vector2, col: Color, w: float, z: float) -> void:
	var d := b - a
	var far := d.length()
	if far < 40.0 * z:
		return
	var dir := d / far
	var gap := 26.0 * z
	var x := fmod(view.clock * 60.0 * z, gap)
	while x < far - 16.0 * z:
		draw_line(a + dir * x, a + dir * minf(x + gap * 0.5, far), col, w)
		x += gap
	var side := dir.orthogonal() * 9.0 * z
	draw_colored_polygon(PackedVector2Array([b, b - dir * 20.0 * z + side, b - dir * 20.0 * z - side]), col)


## Wohin die ausgewählten Schiffe unterwegs sind, je Verband eine Linie.
func _draw_orders(z: float) -> void:
	var lines := {}
	for u in view.selection:
		if not u.alive or u.warp > 0.0 or (u.mission != null and u.mission.kind == Mission.Kind.PATROL):
			continue
		var at := u.goal
		var foe := u.order == Unit.Order.ATTACK and u.forced != null and u.forced.alive
		if foe:
			at = u.forced.pos
		elif u.order != Unit.Order.MOVE and u.order != Unit.Order.RETREAT:
			continue
		var k := u.group + (100 if foe else 0)
		var l: Array = lines.get(k, [Vector2.ZERO, Vector2.ZERO, 0])
		l[0] += u.pos
		l[1] += at
		l[2] += 1
		lines[k] = l
	for k: int in lines:
		var l: Array = lines[k]
		var a: Vector2 = l[0] / l[2]
		var b: Vector2 = l[1] / l[2]
		if a.distance_to(b) > 160.0:
			_path(a, b, Color(Kit.RED if k >= 100 else Color("9dffce"), 0.5), 2.5 * z, z)


## Alles rund ums Zielen: Ring um die Geisterschiffe, Pfeil in Blickrichtung, Bahn dorthin.
func _draw_aim(z: float) -> void:
	var aim := view.input
	var at := aim.spot
	var warp := aim.aim == BattleInput.Aim.WARP
	var good := aim.why == ""
	var tone := Color(0.85, 0.95, 1.0) if warp else Color("8fe6ff")
	if not good:
		tone = Kit.RED if warp else Kit.DIM
	if not warp and not aim._units.is_empty():
		var c := Vector2.ZERO
		for u in aim._units:
			c += u.pos / aim._units.size()
		_path(c, aim.foe.pos if aim.foe != null else at, Color(Kit.RED if aim.foe != null else tone, 0.8), 3.0 * z, z)
	var r := 60.0
	var say := ""
	if aim.foe != null:   # Ziel erfasst
		at = aim.foe.pos
		r = aim.foe.def.radius + 26.0 * z + 5.0 * z * sin(view.clock * 9.0)
		for i in 4:
			var q := Vector2.from_angle(TAU * (i + 0.5) / 4.0) * r * 1.3
			draw_line(at + q, at + Vector2(q.x * 0.55, q.y), Kit.RED, 4 * z)
			draw_line(at + q, at + Vector2(q.x, q.y * 0.55), Kit.RED, 4 * z)
		tone = Kit.RED
		say = "Loslassen: Angriff auf %s" % aim.foe.def.title
	else:
		for g: Array in aim.ghosts:
			r = maxf(r, at.distance_to(g[1]) + g[0].length * 0.62)
		var spin := view.clock * (0.0 if aim.locked else 0.7)
		for i in 4:
			draw_arc(at, r + 14 * z, spin + i * TAU / 4, spin + i * TAU / 4 + 0.95, 16, Color(tone, 0.9), 2.5 * z, true)
		draw_arc(at, r + 6 * z, 0, TAU, 64, Color(tone, 0.25), 1.5 * z, true)
		if aim.still > 0.15 and good and not aim.locked:
			draw_arc(at, r + 14 * z, -PI / 2, -PI / 2 + TAU * minf(1.0, aim.still / BattleInput.LOCK_AFTER), 48, Color(Kit.GOLD, 0.9), 4 * z, true)
		if good:   # dorthin zeigt der Bug, Treffer ins Heck tun weh
			var dir := Vector2.from_angle(aim.rot)
			var tip := at + dir * (r + (48.0 if aim.locked else 36.0) * z)
			var wing := dir.orthogonal() * (22.0 if aim.locked else 14.0) * z
			var col := Kit.GOLD if aim.locked else tone
			draw_polyline(PackedVector2Array([tip - dir * 16 * z + wing, tip, tip - dir * 16 * z - wing]), Color(col, 0.95), 4 * z, true)
		if warp:
			var back := -Vector2.from_angle(aim.rot)
			for i in 7:
				var a := r + (30 + i * 34 + fmod(-view.clock * 90.0, 34.0)) * z
				draw_line(at + back * (a + 18 * z), at + back * a, Color(tone, 0.55 * (1.0 - i / 7.0)), 3 * z)
		if not good:
			say = aim.why
		elif aim.locked:
			say = "Finger bewegen dreht die Front, loslassen %s" % ("lässt einspringen" if warp else "schickt sie los")
		elif warp:
			say = "Loslassen: %s hier ein%s" % ["Schiff springt" if view.warping.size() == 1 else "Schiffe springen", ", Verband %d" % view.enlist if view.enlist > 0 else ""]
		else:
			say = "Loslassen: hierher fliegen"
	_say(at, r, say, Kit.GOLD if aim.locked and good else tone, z)


## Modul mit Ziel: Reichweite um das Schiff, Wirkung am Finger.
func _draw_module(z: float) -> void:
	var aim := view.input
	var m := view.module
	var at := aim.spot
	var good := aim.why == ""
	var tone := (Color("ff9a6a") if m.kind == ModuleDef.Kind.STRIKE or m.kind == ModuleDef.Kind.LANCE else Color("8fe6ff")) if good else Kit.RED
	var from := aim.ward
	if from.is_empty():   # niemand kommt hin: zeigen, wie weit es ginge
		from = Modules.bearers(aim._units, m)
		from.sort_custom(func(a: Unit, b: Unit) -> bool: return a.pos.distance_squared_to(at) < b.pos.distance_squared_to(at))
		from = from.slice(0, 1)
	for u in from.slice(0, 6):
		draw_circle(u.pos, m.reach, Color(tone, 0.035))
		draw_arc(u.pos, m.reach, 0, TAU, 96, Color(tone, 0.55), 2.5 * z, true)
		_path(u.pos, at, Color(tone, 0.8), 3.0 * z, z)
	var r := 60.0
	if m.kind == ModuleDef.Kind.LANCE:   # die ganze Bahn des Strahls
		r = m.width
		for u: Unit in from.slice(0, 1):
			var d: Vector2 = (at - u.pos).normalized()
			var a: Vector2 = u.pos + d * u.def.length * 0.45
			var b: Vector2 = u.pos + d * m.reach
			var n: Vector2 = d.orthogonal() * m.width
			draw_colored_polygon(PackedVector2Array([a + n, b + n, b - n, a - n]), Color(tone, 0.16))
			draw_line(a + n, b + n, Color(tone, 0.8), 2.5 * z, true)
			draw_line(a - n, b - n, Color(tone, 0.8), 2.5 * z, true)
	match m.kind:
		ModuleDef.Kind.PROBE:
			r = m.power
		ModuleDef.Kind.STRIKE:
			r = 330.0
		_:
			for g: Array in aim.ghosts:
				r = maxf(r, at.distance_to(g[1]) + g[0].length * 0.62)
	draw_circle(at, r, Color(tone, 0.10))
	for i in 4:
		var a := view.clock * 0.6 + i * TAU / 4
		draw_arc(at, r, a, a + 1.1, 24, Color(tone, 0.95), 3.5 * z, true)
	draw_circle(at, 6.0 * z, tone)
	_say(at, minf(r, 160.0 * z), {ModuleDef.Kind.PROBE: "Loslassen: Sonde hierher", ModuleDef.Kind.STRIKE: "Loslassen: Orbitalschlag", ModuleDef.Kind.JUMP: "Loslassen: hierher springen", ModuleDef.Kind.LANCE: "Loslassen: Strahl abfeuern"}[m.kind] if good else aim.why, tone, z)


## Beschriftung über einem Ziel, bleibt im Bild.
func _say(at: Vector2, r: float, say: String, col: Color, z: float) -> void:
	var seen := view._view_rect
	var w := Kit.text_w(say, 17, Kit.BOLD)
	var half := (w * 0.5 + 90.0) * z
	var top := Vector2(clampf(at.x, seen.position.x + half, maxf(seen.position.x + half, seen.end.x - half)), maxf(at.y - r - 34 * z, seen.position.y + 130 * z))
	draw_set_transform(top, 0.0, Vector2(z, z))
	draw_rect(Rect2(-w * 0.5 - 10, -19, w + 20, 27), Color(0.01, 0.04, 0.08, 0.85))
	Kit.text(self, say, Vector2.ZERO, 17, col, 1, Kit.BOLD)
	draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ Daueraufträge

## Sperren, Kreise, Begleitschutz und Patrouillen. Vom Gegner nur, was gerade wirklich sperrt.
func _draw_missions(z: float, n: float) -> void:
	for m in view.sim.missions:
		var mine := m.side == view.sim.eye
		if not mine and not m.firm:
			continue
		var col: Color = Kit.TEAM[m.team].lightened(0.25) if mine else Kit.RED
		var on := mine and m.crew.any(func(u: Unit) -> bool: return u.selected)
		match m.kind:
			Mission.Kind.BLOCK:
				_fence(m.a, m.b, Vector2.from_angle(m.rot), col, m.firm, on, n)
			Mission.Kind.RING:
				_noose(m.spot, _ring_of(m.cell), col, m.firm, on, n)
			Mission.Kind.GUARD:
				if mine and not m.ward.is_empty():
					var r := m.a.x + 60.0
					var c := Color(Kit.GREEN, 0.75 if on else 0.35)
					draw_arc(m.spot, r, m.rot - 1.1, m.rot + 1.1, 32, c, 3.0 * n, true)
					for q: float in [-1.1, 1.1]:
						draw_circle(m.spot + Vector2.from_angle(m.rot + q) * r, 5.0 * n, c)
			Mission.Kind.PATROL:
				if mine:
					_beat(m.a, m.b, Color(Kit.GREEN, 0.7 if on else 0.28), z)
			_:
				if mine and (on or m.duty >= 0):
					for i in m.areas.size():
						_zone(m.areas[i][0], m.areas[i][1], Color(Kit.ICE, 0.8 if on else 0.3), i == m.duty, n)
					if m.kind == Mission.Kind.SECTORS and on:
						for i in m.areas.size() - 1:
							draw_dashed_line(m.areas[i][0], m.areas[i + 1][0], Color(Kit.ICE, 0.3), 2.0 * n, 40.0 * n)


func _ring_of(c: int) -> float:
	var cp: ControlPoint = view.sim.cells[c]
	return Mission.HOME_RING if cp == null else cp.ring * 0.84


## Sperrlinie: Steht sie, leuchtet sie durchgehend und das Verkehrszeichen erscheint.
func _fence(a: Vector2, b: Vector2, front: Vector2, col: Color, firm: bool, on: bool, n: float) -> void:
	var d := b - a
	var far := d.length()
	var dir := d / maxf(far, 1.0)
	var lit := (0.9 if on else 0.65) if firm else (0.6 if on else 0.35)
	if firm:
		draw_line(a, b, Color(col, 0.08), 60.0 * n)
		draw_line(a, b, Color(col, 0.16), 22.0 * n)
		draw_line(a, b, Color(col, lit), 3.5 * n, true)
		var x := fmod(view.clock * 240.0, 420.0)
		while x < far:   # Lichtpunkte laufen die Linie entlang
			draw_line(a + dir * x, a + dir * minf(x + 90.0, far), Color(1, 1, 1, 0.55 * lit), 5.0 * n)
			x += 420.0
	else:
		draw_dashed_line(a, b, Color(col, lit), 3.0 * n, 34.0 * n)
	var x := 130.0
	while x < far:
		var p := a + dir * x + front * (46.0 + 10.0 * sin(view.clock * 2.0)) * n
		draw_polyline(PackedVector2Array([p - front * 13.0 * n + dir * 17.0 * n, p, p - front * 13.0 * n - dir * 17.0 * n]), Color(col, lit * 0.6), 3.0 * n, true)
		x += 260.0
	for p: Vector2 in [a, b]:
		draw_line(p - front * 26.0 * n, p + front * 26.0 * n, Color(col, lit), 4.0 * n, true)
		draw_circle(p, 8.0 * n, Color(col, lit))
	if firm:
		_stop_sign((a + b) * 0.5 - front * 120.0, col, n)


## Kreis um einen umstellten Planeten.
func _noose(c: Vector2, r: float, col: Color, firm: bool, on: bool, n: float) -> void:
	var lit := (0.9 if on else 0.6) if firm else (0.6 if on else 0.35)
	r += 70.0
	if firm:
		draw_arc(c, r, 0, TAU, 96, Color(col, 0.10), 44.0 * n)
	var turn := view.clock * (0.12 if firm else 0.05)
	for i in 12:
		var q := turn + i * TAU / 12.0
		draw_arc(c, r, q, q + (0.42 if firm else 0.26), 10, Color(col, lit), 4.0 * n, true)
	if firm:
		_stop_sign(c + Vector2(0, r + 40.0 * n), col, n)


## Einfahrt verboten.
func _stop_sign(p: Vector2, col: Color, n: float) -> void:
	draw_circle(p, 27.0 * n, Color(0.01, 0.04, 0.08, 0.85))
	draw_arc(p, 24.0 * n, 0, TAU, 32, col, 6.0 * n, true)
	draw_line(p - Vector2(12, 0) * n, p + Vector2(12, 0) * n, Color.WHITE, 8.0 * n)


## Hin- und Rückweg einer Patrouille.
func _beat(a: Vector2, b: Vector2, col: Color, z: float) -> void:
	var off := (b - a).normalized().orthogonal() * 13.0 * z
	_path(a + off, b + off, col, 2.5 * z, z)
	_path(b - off, a - off, col, 2.5 * z, z)
	for p: Vector2 in [a, b]:
		draw_arc(p, 20.0 * z, 0, TAU, 28, col, 2.5 * z, true)
		draw_circle(p, 6.0 * z, col)


## Vorschau eines Auftrags unter dem Finger.
func _draw_plan(z: float, n: float) -> void:
	var aim := view.input
	var p := aim.plan
	if p.is_empty():
		return
	var sim := view.sim
	var good: bool = p.why == ""
	var col := Kit.GOLD if good else Kit.DIM
	var say: String = p.why
	var r := 60.0 * z
	for g: Array in aim.ghosts:
		r = maxf(r, absf(g[1].y - p.spot.y) + g[0].length * 0.6)
	match aim.aim:
		BattleInput.Aim.BLOCK:
			if p.lane.x >= 0:
				draw_line(sim.system.spots[p.lane.x], sim.system.spots[p.lane.y], Color(col, 0.35), 6.0 * n, true)
				say = "Loslassen: Route %s – %s sperren" % [sim.cell_name(p.lane.x), sim.cell_name(p.lane.y)]
			else:
				say = "Loslassen: Linie hier. Zum Sperren auf eine Route ziehen"
			if p.weak:
				say = "Zu wenige Schiffe, um die Route zu sperren"
			elif aim.locked:
				say = "Finger bewegen dreht die Linie, loslassen schickt sie los"
			_fence(p.a, p.b, Vector2.from_angle(p.rot), col, false, true, n)
			if aim.still > 0.15 and not aim.locked:
				draw_arc(p.spot, 46 * z, -PI / 2, -PI / 2 + TAU * minf(1.0, aim.still / BattleInput.LOCK_AFTER), 48, Color(Kit.GOLD, 0.9), 4 * z, true)
		BattleInput.Aim.RING:
			_noose(p.spot, _ring_of(p.cell), col, false, true, n)
			say = "Zu wenige Schiffe, um %s abzuriegeln" % sim.cell_name(p.cell) if p.weak else "Loslassen: %s umstellen" % sim.cell_name(p.cell)
		BattleInput.Aim.GUARD:
			if good:
				for u in aim.ward:
					var k := u.def.length * 0.62 + 14.0
					for i in 4:
						var q := Vector2.from_angle(TAU * (i + 0.5) / 4.0) * k * 1.3
						draw_line(u.pos + q, u.pos + Vector2(q.x * 0.6, q.y), Kit.GREEN, 3.5 * z)
						draw_line(u.pos + q, u.pos + Vector2(q.x, q.y * 0.6), Kit.GREEN, 3.5 * z)
				say = "Loslassen: %s begleiten" % view.hud.name_of(aim.ward)
			else:
				draw_arc(p.spot, 40 * z, 0, TAU, 40, Color(col, 0.8), 3 * z, true)
		BattleInput.Aim.PATROL:
			_beat(p.a, p.b, Color(col, 0.9), z)
			if good:
				say = "Loslassen: zwischen hier und dort patrouillieren"
		BattleInput.Aim.PLANET, BattleInput.Aim.SECTORS:
			for a: Array in p.areas:
				_zone(a[0], a[1], Color(col, 0.8), false, n)
			if good:
				say = "Loslassen: hier Wache halten" if aim.aim == BattleInput.Aim.PLANET else "Loslassen: %d %s verteidigen" % [p.areas.size(), "Sektor" if p.areas.size() == 1 else "Sektoren"]
	_say(p.spot, r, say, Kit.GOLD if good else Kit.TEXT, z)
