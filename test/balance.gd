extends SceneTree
## Fraktionen gegeneinander auf allen Karten, beide Seiten vertauscht, gleiche Stufe.
##   godot --headless --path . -s test/balance.gd -- <Fraktion A> <Fraktion B> [Stufe] [Startwert]
## Oder Stufen vergleichen: Fraktion A = B und als fünfter Wert die Stufe der anderen Seite.

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var fa := int(a[0])
	var fb := int(a[1])
	var l := int(a[2]) if a.size() > 2 else 1
	var s := int(a[3]) if a.size() > 3 else 0
	var lb := int(a[4]) if a.size() > 4 else l
	var wins := [0, 0, 0]
	var mins := 0.0
	var log := ""
	for g in 8:
		var flip := (g + s) % 2
		var sim := BattleSim.new()
		sim.setup({"map": Catalog.MAPS[g], "seed": 900 + g + s * 17, "layout": 700 + g + s * 31, "fleets": [[2, 3, 4, 1, 1], [2, 3, 4, 1, 1]], "factions": [fb, fa] if flip else [fa, fb], "domination": (g + s) % 4 >= 2})
		var ai := [AiCommander.new(sim, 0, (g + s) % 3, lb if flip else l, g + s), AiCommander.new(sim, 1, (g + s) % 3, l if flip else lb, g + s + 40)]
		while sim.winner < 0 and sim.time < 2400:
			for c: AiCommander in ai:
				c.step(BattleSim.STEP)
			sim.step()
			sim.events.clear()
		var w := 2 if sim.winner < 0 else (sim.winner ^ flip)
		wins[w] += 1
		mins += sim.time / 60.0
		log += " %s%s%d" % ["AB-"[w], "v" if sim.domination else "", sim.time / 60.0]
		sim.dispose()
	print("%s %d : %d %s  (offen %d)  Schnitt %.1f min  %s" % [Catalog.FACTIONS[fa].title, wins[0], wins[1], Catalog.FACTIONS[fb].title, wins[2], mins / 8.0, log])
	quit()
