extends SceneTree
## Sperrgebiet Sonne: Kein Schiff fliegt über sie hinweg, alle kommen trotzdem an.
##   godot --headless --path . -s res://test/sun.gd

var bad := 0

func ok(what: String, yes: bool) -> void:
	print("%s  %s" % ["OK    " if yes else "FEHLER", what])
	bad += 0 if yes else 1


func _initialize() -> void:
	for map: int in range(Catalog.MAPS.size()):
		if not Catalog.MAPS[map].wild and (map < 3 or Catalog.MAPS[map].twin):
			run(map)
	print("Ende %d" % bad)
	quit(1 if bad > 0 else 0)


func run(map: int) -> void:
	for how: String in ["hindurch", "mitten drauf", "Gegner davor"]:
		var sim := BattleSim.new()
		sim.setup({"map": Catalog.MAPS[map], "layout": 21, "seed": 3, "mods": [{"supply": 900}, {"supply": 900}]})
		var sun: Vector2 = sim.system.suns[0][0]
		var r: float = sim.system.suns[0][1]
		var from := Vector2.from_angle(0.4)
		var list: Array[Unit] = []
		for i in sim.teams[0].ships.size():
			for k in 3 if i < 6 else 1:
				list.append_array(sim._spawn_ship(i, 0, sun + from * (r + 1500.0 + i * 60.0) + from.orthogonal() * (k - 1) * 300.0))
		for u in list:
			u.pos = sim.system.off_sun(u.pos, u.reach_own)
		sim.teams[0].steady = true
		var goal := {"hindurch": sun - from * (r + 1500.0), "mitten drauf": sun, "Gegner davor": sun - from * (r + 250.0)}[how] as Vector2
		if how == "Gegner davor":
			var foe := sim._spawn_ship(9, 1, goal)[0]
			foe.hull_max = 90000.0
			foe.hull = 90000.0
			foe.seen = 3
			sim.order_attack(list, foe)
		else:
			sim.order_move(list, goal, Formation.Type.RANKS, false)
		var deep := 0.0
		var inside := 0
		for step in 30 * 75:
			sim.step()
			sim.events.clear()
			sim.fallen.clear()
			for u in list:
				if u.alive:
					for s: Array in sim.system.suns:
						var gap: float = u.pos.distance_to(s[0]) - s[1] - u.reach_own
						deep = maxf(deep, StarSystem.HEAT - gap)
						inside += 1 if gap < 0.0 else 0
		var late := list.filter(func(u: Unit) -> bool: return u.alive and u.pos.distance_to(u.goal) > 140.0).size() if how != "Gegner davor" else 0
		var busy := list.filter(func(u: Unit) -> bool: return u.alive and u.vel.length() > 25.0).size() if how != "Gegner davor" else 0
		ok("%s, %s: %d Schiffe, am weitesten im Sperrgebiet %.0f, unterwegs %d, noch in Fahrt %d" % [Catalog.MAPS[map].title, how, list.size(), deep, late, busy], inside == 0 and deep < 30.0 and late <= 1 and busy <= 1)
		sim.dispose()
