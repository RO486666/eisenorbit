extends Node
## Misst die Rechenzeit einer Großschlacht am Flottenlimit (ohne Grafikkarte).
##   xvfb-run godot --path . res://test/perf.tscn

func _ready() -> void:
	var big := [8, 8, 12, 5, 6, 5, 2, 2, 2, 1]
	var m := {"ore": 9000.0, "supply": 90, "levels": PackedInt32Array([4, 3, 4, 2, 2, 6])}
	var v := BattleView.new()
	v.cfg = {"map": Catalog.map("thron"), "seed": 3, "fleets": [big, big], "mods": [m, m.duplicate()], "level": 1, "first_wave": 1.0}
	add_child(v)
	v.set_process(false)
	var s := v.sim
	var c := s.points[6].pos   # freie Fläche neben der Sonne
	for t in 2:   # dazu voll ausgebaute Turmstellungen
		s.teams[t].ore = 90000.0
		for k in 6:
			s.build_tower(t, k % 3, s.teams[t].station.pos + Vector2((340 + 110 * (k % 2)) * (1 - 2 * t), -330 + k * 120))
	for t in 2:
		var ws := s.warships(t)
		for i in ws.size():
			ws[i].pos = c + Vector2((900.0 + 130.0 * (i / 9)) * (2 * t - 1), (i % 9 - 4) * 170.0)
	s.order_move(s.warships(0), c + Vector2(200, 0), Formation.Type.RANKS)
	s.order_move(s.warships(1), c - Vector2(200, 0), Formation.Type.RANKS)
	v.zoom = 0.4
	v.cam_pos = c
	var a := []
	var b := []
	var d := []
	var units := 0
	var shots := 0
	for i in 30 * 33:
		var t0 := Time.get_ticks_usec()
		s.step()
		var t1 := Time.get_ticks_usec()
		v._consume()
		var t2 := Time.get_ticks_usec()
		v._update_camera(0.016)
		v._draw_world(0.5, 0.016)
		var t3 := Time.get_ticks_usec()
		if i > 30 * 3 and i < 30 * 33:
			a.append((t1 - t0) / 1000.0)
			b.append((t2 - t1) / 1000.0)
			d.append((t3 - t2) / 1000.0)
			units = maxi(units, s.units.size())
			shots = maxi(shots, s.shot_n)
		if s.winner >= 0:
			break
	for x: Array in [["Logikschritt (30/s)", a], ["Ereignisse (30/s)", b], ["Zeichenliste (60/s)", d]]:
		x[1].sort()
		var n: int = x[1].size()
		print("%-22s Mitte %.2f ms   95 %% %.2f ms   max %.2f ms" % [x[0], x[1][n / 2], x[1][int(n * 0.95)], x[1][-1]])
	print("Einheiten gleichzeitig: ", units, "  Schüsse: ", shots, "  übrig: ", s.units.size())
	get_tree().quit()
