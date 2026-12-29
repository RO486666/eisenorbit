extends Node
## Heimatverteidigung mit riesiger Flotte gegen eine späte Welle, mit Anzeige: Millisekunden je Teil.
##   godot --headless --path . res://test/flood.tscn -- [eigene Schiffe] [Welle] [Sekunden]

var main: Main
var v: BattleView


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var many := int(a[0]) if a.size() > 0 else 2000
	var wave := int(a[1]) if a.size() > 1 else 20
	var secs := float(a[2]) if a.size() > 2 else 20.0
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var cfg := Siege.setting(0, 1, 30, 600.0, false, 7)
	main.start_battle(cfg)
	v = main.battle
	v.set_process(false)
	v.hud.set_process(false)
	var sim := v.sim
	print("Rechenkern: ", sim.kern != null, ", zeichnet: ", v._native)
	var list := PackedInt32Array([4, 5, 5, 3, 3, 2, 1, 1, 1, 0])
	var sum := 0
	for n in list:
		sum += n
	for i in list.size():
		list[i] = roundi(list[i] * many / float(sum))
	var w: Siege = sim.swarm
	sim.conjure(0, sim.teams[0].station.pos + sim.teams[0].front * 1500.0, list, sim.teams[0].front.angle())
	for i in 90:
		sim.step()
		sim.events.clear()
	w.wave = wave - 1
	w.wait = 0.5
	var mids := {"schritt": [], "ereignisse": [], "bild": [], "anzeige": [], "rest": []}
	v._update_camera(0.016)
	var t := 0.0
	while t < secs and sim.winner < 0:
		var c0 := Time.get_ticks_usec()
		sim.step()
		var c1 := Time.get_ticks_usec()
		v._consume()
		var c2 := Time.get_ticks_usec()
		v.clock += 1.0 / 30
		v.zoom = [0.12, 0.3, 0.7][int(t) % 3]
		v._update_camera(0.016)
		v.squads.scan(sim)
		v._draw_world(0.5, 0.016)
		var c3 := Time.get_ticks_usec()
		v.hud._process(0.033)
		var c4 := Time.get_ticks_usec()
		v.input.step(0.033)
		v._overlay.tick(0.033)
		var c5 := Time.get_ticks_usec()
		var i := 0
		for d in [c1 - c0, c2 - c1, c3 - c2, c4 - c3, c5 - c4]:
			mids.values()[i].append(d / 1000.0)
			i += 1
		t += BattleSim.STEP
		if fmod(t, 5.0) < BattleSim.STEP:
			var line := "%4.0f s  %d Schiffe, %d Tiere, %d Schüsse:" % [t, sim.warships(0).size(), sim.team_units[1].size(), sim.shot_n]
			for key: String in mids:
				var m := 0.0
				var top := 0.0
				for x: float in mids[key]:
					m += x
					top = maxf(top, x)
				line += "  %s %.1f (%.0f)" % [key, m / mids[key].size(), top]
				mids[key].clear()
			print(line)
			await get_tree().process_frame
	get_tree().quit()
