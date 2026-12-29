extends SceneTree
## Kampfnebel: Was unbekannt ist, bleibt unbekannt, bis jemand hinfliegt, und danach gilt der letzte Stand.
##   godot --headless --path . -s test/fog.gd

var bad := 0


func ok(what: String, yes: bool) -> void:
	print("%s  %s" % ["OK    " if yes else "FEHLER", what])
	bad += 0 if yes else 1


func run(sim: BattleSim, sec: float) -> void:
	for i in int(sec * 30.0):
		sim.step()
		sim.fallen.clear()


func _init() -> void:
	var sim := BattleSim.new()
	sim.setup({"map": Catalog.MAPS[0], "layout": 7, "seed": 5, "level": 1, "factions": [0, 1], "fleets": [PackedInt32Array([1, 2, 1, 0, 0, 0, 0, 0, 0, 0]), PackedInt32Array([1, 2, 1, 0, 0, 0, 0, 0, 0, 0])], "mods": [{}, {}]})
	var fog := sim.fog
	run(sim, 0.5)
	sim.events.clear()
	var mine := sim.home[0]
	var foe := sim.home[1]
	ok("Eigene Heimat bekannt", fog.owner(sim, mine) == 0 and fog.clear(sim.teams[0].station.pos))
	ok("Gegnerische Heimat unbekannt", not fog.knows(sim, foe) and not fog.explored(sim.teams[1].station.pos))
	var hidden := sim.points.filter(func(cp: ControlPoint) -> bool: return not fog.knows(sim, cp.cell))
	ok("Fast alle Planeten sind unbekannt (%d von %d)" % [hidden.size(), sim.points.size()], hidden.size() >= sim.points.size() - 2 and hidden.size() > 4)
	var goal: ControlPoint = hidden[0]
	ok("Einspringen ins Unbekannte geht nicht", sim.warp_problem(0, goal.pos + Vector2(goal.ring + 60.0, 0)) != "")
	var s: Unit = sim.warships(0).filter(func(u: Unit) -> bool: return u.def.id == "corvette")[0]
	sim._place(s, goal.pos + Vector2(goal.r + 200.0, 0), 0.0)
	s.goal = s.pos
	s.order = Unit.Order.HOLD if Unit.Order.has("HOLD") else s.order
	run(sim, 1.0)
	ok("Späher findet den Planeten", fog.owner(sim, goal.cell) == goal.owner and fog.knows(sim, goal.cell))
	ok("Meldung kommt", sim.events.size() > 0)
	# Der Späher zieht ab, danach nimmt der Gegner den Planeten: Das merkt niemand.
	sim._place(s, sim.teams[0].station.pos + sim.teams[0].front * 500.0, 0.0)
	s.goal = s.pos
	run(sim, 2.0)
	ok("Planet bleibt bekannt, liegt aber im Nebel", fog.knows(sim, goal.cell) and not fog.clear(goal.pos) and fog.explored(goal.pos))
	var before := fog.owner(sim, goal.cell)
	goal.owner = 1
	run(sim, 1.0)
	ok("Eroberung bleibt unbemerkt", fog.owner(sim, goal.cell) == before and before != 1)
	sim.probes.append([0.0, goal.pos, 0, 900.0, 30.0, goal.pos])
	run(sim, 1.0)
	ok("Die Sonde sieht sie", fog.owner(sim, goal.cell) == 1)
	ok("Gegnerische Werft bleibt unbekannt", not fog.knows(sim, foe) and not sim.teams[1].station.shown())
	sim.teams[0].cheats["sicht"] = true
	run(sim, 0.2)
	ok("Cheat zeigt alles", fog.knows(sim, foe) and fog.clear(sim.teams[1].station.pos))
	print("%d Fehler" % bad)
	sim.dispose()
	quit(1 if bad > 0 else 0)
