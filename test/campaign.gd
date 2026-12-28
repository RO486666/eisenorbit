extends SceneTree
## Spielt einen ganzen Feldzug, der Spieler wird von der KI vertreten.
##   godot --headless --path . -s test/campaign.gd -- [Schwierigkeit 0..2] [Startzahl]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var level := int(a[0]) if a.size() > 0 else 1
	var c := Campaign.start(level)
	c.rng.seed = int(a[1]) if a.size() > 1 else 1
	for s in Catalog.SECTORS:
		for l in s.links:
			assert(s.id in Campaign.sector(l).links, "Verbindung nur in eine Richtung: %s-%s" % [s.id, l])
	var t0 := Time.get_ticks_msec()
	var log := ""
	while c.result == 0 and c.round_no < 60 and Time.get_ticks_msec() - t0 < 50000:
		for i in 6:
			if c.tech[i] <= c.round_no / 4:
				c.research(i)
		for i in range(7, -1, -1):
			while c.credits > 250 and c.can_buy(i):
				c.buy(i)
		var id := c.pending
		var defending := id != ""
		if id == "":
			var can := c.owner.keys().filter(func(k: String) -> bool: return c.can_attack(k))
			can.sort_custom(func(x: String, y: String) -> bool: return c.defense[x] < c.defense[y])
			id = can[0]
		var cfg := c.battle_config(id, defending)
		var sim := BattleSim.new()
		sim.setup(cfg)
		var foe := AiCommander.new(sim, 1, cfg.profile, cfg.level, c.round_no)
		var me := AiCommander.new(sim, 0, 1, 1, c.round_no)
		sim.teams[0].income_factor = 1.0
		while sim.winner < 0 and sim.time < 1500:
			me.step(BattleSim.STEP)
			foe.step(BattleSim.STEP)
			sim.step()
			sim.events.clear()
		var left := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0])
		for u in sim.warships(0):
			left[Catalog.ship_index(u.def.id)] += 1
		left[0] = ceili(left[0] / 3.0)
		for i in sim.teams[0].reserve:
			left[i] += 1
		var outcome: int = [1, -1, 0][sim.winner] if sim.winner >= 0 else 0
		log += "\n R%d %s %s %s %.0fmin eigene %s Feind %s" % [c.round_no, "V" if defending else "A", id, ["verloren", "Rückzug", "gewonnen"][outcome + 1], sim.time / 60, cfg.fleets[0], cfg.fleets[1]]
		sim.dispose()
		c.finish_battle(id, defending, outcome, left)
	print("Stufe %d: Ergebnis %d nach %d Runden, %d Gefechte, %d Systeme, Flotte %s, Technik %s%s" % [level, c.result, c.round_no, c.battles, c.owned(0).size(), c.fleet, c.tech, log])
	quit()
