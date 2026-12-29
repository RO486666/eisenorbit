extends Node
## Misst, wie lange ein Bild einer großen Schlacht braucht, je Vergrößerung und Sparstufe.
##   xvfb-run godot --disable-vsync --path . res://test/frames.tscn

func _ready() -> void:
	var big := [3, 4, 9, 3, 4, 4, 2, 1, 2, 1]
	var m := {"ore": 3000.0, "levels": PackedInt32Array([4, 3, 4, 2, 2, 5]), "supply": 60}
	Engine.max_fps = 0
	var v := BattleView.new()
	v.cfg = {"map": Catalog.map("frost"), "seed": 7, "fleets": [big, big], "mods": [m, m.duplicate()], "level": 1, "profile": 1, "first_wave": 1.0, "factions": [0, 2]}
	add_child(v)
	var mid: Vector2 = v.sim.points[2].pos + Vector2(0, 330)
	for t in 2:
		for u: Unit in v.sim.warships(t):
			u.pos = mid + Vector2(-700 + 1400 * t, 0) + (u.pos - v.sim.teams[t].rally)
	v.sim.order_move(v.sim.warships(0), mid - Vector2(230, 0), 0)
	v.sim.order_move(v.sim.warships(1), mid + Vector2(230, 0), 0)
	for i in 30 * 10:
		v.sim.step()
		v.sim.events.clear()
	v.running = false
	for u: Unit in v.sim.units:
		u.fade = 1.0
	for z: float in [0.3, 0.62, 1.2]:
		for lite in 3:
			App.lite = lite
			v._spare()
			v.zoom = z
			v.cam_pos = mid
			for i in 3:
				await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			for i in 8:
				App.lite = lite
				await get_tree().process_frame
			print("Zoom %.2f  Sparstufe %d: %.1f ms je Bild" % [z, lite, (Time.get_ticks_usec() - t0) / 8000.0])
	get_tree().quit()
