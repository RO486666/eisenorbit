extends Node
## Bildschirmfotos ohne Handy:
##   xvfb-run godot --path . --resolution 1600x720 res://test/shots.tscn -- <Bild> <Zieldatei> [Zahl]
## Bilder: menu, setup, start, lines, upgrades, info, towers, map, fight, boom, end

var n := 0
var what := ""
var out := ""
var num := 0.0
var main: Main

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	what = a[0]
	out = a[1]
	num = float(a[2]) if a.size() > 2 else -1.0
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	# Bis zum Foto muss nichts gezeichnet werden.
	RenderingServer.render_loop_enabled = false

const BIG := [3, 4, 9, 3, 4, 4, 2, 1, 2, 1]
var RICH := {"ore": 3000.0, "levels": PackedInt32Array([4, 3, 4, 2, 2, 5]), "supply": 60}

func _battle(secs: float, fleets: Array, mods: Dictionary, map := "eisen", fa := [0, 1], more := {}) -> BattleView:
	var cfg := {"map": Catalog.map(map), "seed": 7, "fleets": fleets, "mods": [mods, mods.duplicate()], "level": 1, "profile": 1, "title": "Test", "first_wave": 999, "factions": fa}
	cfg.merge(more)
	main.start_battle(cfg)
	var v := main.battle
	v.hud._tip_wait = 999.0
	var ai := AiCommander.new(v.sim, 0, 1, 1, 3)
	v.sim.teams[0].income_factor = 1.0
	while v.sim.time < secs and v.sim.winner < 0:
		v.ais[0].step(BattleSim.STEP)
		ai.step(BattleSim.STEP)
		v.sim.step()
		v.sim.events.clear()
		v.sim.fallen.clear()
	v._sectors.queue_redraw()
	return v

func _process(_d: float) -> void:
	n += 1
	var v: BattleView
	if n == 2:
		match what:
			"menu":
				main.show_menu()
				for i in 30 * 40:
					for a in main.battle.ais:
						a.step(BattleSim.STEP)
					main.battle.sim.step()
					main.battle.sim.events.clear()
				main.battle.clock = 20.0
			"settings":
				App.settings.fps = true
				main.show_menu()
				main.screen.open("set")
			"end":
				_battle(200.0, [[2, 2, 2], [2, 2, 2]], {}, "rand")
				main.battle._finish(1)
			"setup":
				App.settings.faction = int(num) if num >= 0 else 2
				App.settings.map = "krone"
				main.show_setup()
			"start":
				v = _battle(0.5, [[1, 2, 3], [1, 2, 3]], {}, "drift", [int(num) if num >= 0 else 0, 1])
			"lines", "upgrades", "info":
				v = _battle(1.0, [BIG, BIG], RICH, "eisen", [int(num) if num >= 0 else 0, 1])
				v.zoom = 0.5
				v.cam_pos = v.sim.teams[0].station.pos + Vector2(330, 60)
				v.sim.teams[0].rank = 4
				v.select(v.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 2))
				if what == "upgrades":
					v.hud.toggle_upgrades()
				if what == "info":
					v.hud._card_held(6)
			"towers":
				v = _battle(200.0, [[1, 2, 3], [1, 2, 3]], RICH, "eisen", [0, 1], {"domination": true})
				v.sim.teams[0].ore = 2000
				var home := v.sim.teams[0].station.pos
				for k in 5:
					v.sim.build_tower(0, k % 3, home + Vector2(330 + (k % 2) * 120, -260 + k * 130))
				for i in 30 * 17:
					v.sim.step()
				v.zoom = 0.62
				v.cam_pos = home + Vector2(420, 0)
				v.hud.toggle_towers()
				v.placing = 1
				v._overlay.ghost = 1
				v._overlay.ghost_pos = home + Vector2(620, 120)
				v._overlay.ghost_ok = true
			"map":
				v = _battle(num if num > 0 else 420.0, [[1, 2, 3], [1, 2, 3]], {}, "krone", [2, 1])
				v.zoom = 0.2
				v.cam_pos = v.sim.size * 0.5
			"fight", "boom":
				v = _battle(1.0, [BIG, BIG], RICH, "eisen", [int(num) / 100 % 10, int(num) / 1000 % 10] if num >= 1000 else [0, 2])
				var mid := v.sim.size * 0.5
				for u in v.sim.warships(0):
					u.pos = mid + Vector2(-700, 0) + (u.pos - v.sim.teams[0].rally)
				for u in v.sim.warships(1):
					u.pos = mid + Vector2(700, 0) + (u.pos - v.sim.teams[1].rally)
				v.sim.order_move(v.sim.warships(0), mid - Vector2(230, 0), 0)
				v.sim.order_move(v.sim.warships(1), mid + Vector2(230, 0), 0)
				for i in 30 * int(fmod(num, 100) if num >= 0 else 14.0):
					v.sim.step()
					if i % 30 != 0:
						v.sim.events.clear()
					v._consume()
					v.sim.events.clear()
				v.zoom = 0.62
				v.cam_pos = mid
	if what == "boom" and n == 26:
		v = main.battle
		for u in v.sim.warships(1):
			if u.def.tier == 2 and u.seen:
				v.sim._kill(u, 0)
				v._consume()
				v.cam_pos = u.pos
				v.zoom = 0.8
				break
	var last := 100 if what in ["fight", "menu", "boom"] else 40
	if what == "boom" and num > 14.0:
		last = 26 + int((num - 14.0) * 60.0)   # boom:15.3 = 1,3 s nach dem Treffer
	if n == last - 5:
		RenderingServer.render_loop_enabled = true
	if n == last:
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
