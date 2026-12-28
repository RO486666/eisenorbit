extends Node
## Bildschirmfotos ohne Handy:
##   xvfb-run godot --path . --resolution 1600x720 res://test/shots.tscn -- <Bild> <Zieldatei>

var n := 0
var what := ""
var out := ""
var main: Main
var t0 := 0

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	what = a[0]
	out = a[1]
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)

func _battle(secs: float, fleets: Array, mods: Dictionary, sector := "anker") -> void:
	var foe := mods.duplicate()
	main.start_battle({"sector": Campaign.sector(sector), "seed": 7, "fleets": fleets, "mods": [mods, foe], "level": 1, "profile": 1, "title": "Test", "first_wave": 999 if what != "end" else 24})
	var v := main.battle
	v.hud._tip_wait = 999.0
	var ai := AiCommander.new(v.sim, 0, 1, 1, 3)
	v.sim.teams[0].income_factor = 1.0
	while v.sim.time < secs and v.sim.winner < 0:
		v.ais[0].step(BattleSim.STEP)
		ai.step(BattleSim.STEP)
		v.sim.step()
		if v.sim.time < secs - 0.5:
			v.sim.events.clear()

func _process(_d: float) -> void:
	n += 1
	if n == 2:
		match what:
			"menu":
				App_campaign()
				main.show_menu()
				for i in 30 * 26:
					for a in main.battle.ais:
						a.step(BattleSim.STEP)
					main.battle.sim.step()
					main.battle.sim.events.clear()
			"end":
				_battle(200.0, [[2, 2, 2, 0, 0, 0, 0, 0], [2, 2, 2, 0, 0, 0, 0, 0]], {}, "rand")
				main.battle._finish(1)
			"attack":
				App_campaign()
				App.campaign.pending = "anker"
				App.campaign.pending_power = 2300.0
				main.show_galaxy()
			"start":
				main.start_battle({"sector": Campaign.sector("rand"), "seed": 7, "fleets": [[2, 2, 2, 0, 0, 0, 0, 0], [1, 1, 2, 0, 0, 0, 0, 0]], "level": 1, "title": "Test"})
			"lines", "upgrades", "info":
				var big := [3, 4, 9, 3, 5, 1, 2, 1]
				_battle(1.0, [big, big], {"ore": 3000.0, "levels": PackedInt32Array([4, 3, 4, 2, 2, 5])})
				main.battle.zoom = 0.45
				main.battle.cam_pos = Vector2(1250, 1300)
				main.battle.select(main.battle.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 2))
				if what == "upgrades":
					main.battle.hud.toggle_upgrades()
				if what == "info":
					main.battle.hud._card_held(6)
			"fight":
				var big := [3, 4, 9, 3, 5, 1, 2, 1]
				_battle(1.0, [big, big], {"ore": 3000.0, "levels": PackedInt32Array([4, 3, 4, 2, 2, 5])})
				var v := main.battle
				var mid := v.sim.size * 0.5
				v.sim.order_move(v.sim.warships(0), mid - Vector2(230, 0), 0)
				v.sim.order_move(v.sim.warships(1), mid + Vector2(230, 0), 0)
				for i in 30 * int(OS.get_cmdline_user_args()[2] if OS.get_cmdline_user_args().size() > 2 else "24"):
					v.sim.step()
					v.sim.events.clear()
				v.zoom = 0.62
				v.cam_pos = mid
			"galaxy", "fleet", "tech":
				App_campaign()
				main.show_galaxy()
				main.screen.tab = {"galaxy": "system", "fleet": "fleet", "tech": "tech"}[what]
				main.screen._build()
	if n == (90 if what in ["fight", "menu"] else 40):
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()

func App_campaign() -> void:
	App.campaign = Campaign.start(1)
	for s: String in ["saphir", "eisen", "anker"]:
		App.campaign.owner[s] = 0
	App.campaign.owner["krone"] = 1
	App.campaign.credits = 780
	App.campaign.news.push_front("Ankerplatz erobert.")
