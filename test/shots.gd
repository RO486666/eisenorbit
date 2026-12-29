extends Node
## Bildschirmfotos ohne Handy:
##   xvfb-run godot --path . --resolution 1600x720 res://test/shots.tscn -- <Bild> <Zieldatei> [Zahl]
## Bilder: menu, setup, start, cheats, rocks, teams, lines, upgrades, info, towers, map, fight, boom, sun, planet, warp, ice, parked, end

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
	App.lite = int(OS.get_environment("LITE"))   # Sparstufe zum Vergleichen

const BIG := [3, 4, 9, 3, 4, 4, 2, 1, 2, 1]
var RICH := {"ore": 3000.0, "levels": PackedInt32Array([4, 3, 4, 2, 2, 5]), "supply": 60}

func _battle(secs: float, fleets: Array, mods: Dictionary, map := "frost", fa := [0, 1], more := {}) -> BattleView:
	var cfg := {"map": Catalog.map(map), "seed": 7, "fleets": fleets, "mods": [mods, mods.duplicate()], "level": 1, "profile": 1, "title": "Test", "first_wave": 1.0, "factions": fa}
	cfg.merge(more, more.has("swarm"))
	main.start_battle(cfg)
	var v := main.battle
	v.hud._tip_wait = 999.0
	var ai := AiCommander.new(v.sim, 0, 1, 1, 3)
	v.sim.teams[0].income_factor = 1.0
	while v.sim.time < secs and v.sim.winner < 0:
		for a in v.ais:
			a.step(BattleSim.STEP)
		ai.step(BattleSim.STEP)
		v.sim.step()
		v.sim.events.clear()
		v.sim.fallen.clear()
	v._sectors.queue_redraw()
	return v

func _galaxy(days: int, mode: int) -> void:
	var g := Galaxy.make(int(OS.get_environment("FRAK")), 1, 3)
	var think := 0.0
	while g.day < days or (mode == 9 and g.clash.is_empty()):
		g.step(0.2)
		if g.day > think:
			think = g.day + 3.0
			g._think(0)
		while g.day < days and not g.clash.is_empty():
			g.auto()
	g.news.clear()
	main.show_galaxy(g)
	var v := main.screen as GalaxyView
	v.run = false
	if OS.get_environment("CHEAT") != "":
		v._open("cheat")
		return
	match mode:
		1, 2, 3:
			v.tab = mode
			for i in 3:
				v._order(i)
		4:
			v.tab = 3
			for w in g.worlds:
				if w.owner == 0 and Galaxy.count(w.ships) > Galaxy.count(v.world.ships):
					v.select(w)
			v._aim()
		5:
			for w in g.worlds:
				if w.owner in [-1, 3] and g.in_view(w):
					v.select(w)
					v.go(w.pos)
		6:
			v._open("tech")
		7:
			v._open("pact")
		8:
			v.zoom = 0.1
			v._keep()


func _crowd(secs: float, cross: bool) -> void:
	var v := _battle(3.0, [[0, 6, 8, 2, 4, 4, 2, 2, 2], [0, 1]], {}, "helion", [0, 1], {"seed": 500, "layout": 5})
	v.ais.clear()
	v.sim.teams[0].auto = false
	var all: Array[Unit] = v.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.row > 0)
	var mid := v.sim.teams[0].station.pos + Vector2(1500, 0)
	var ways := [Vector2(650, 0), Vector2(0, 650) if cross else Vector2(-650, 0)]
	for k in 2:
		var half: Array[Unit] = all.filter(func(u: Unit) -> bool: return all.find(u) % 2 == k)
		Formation.assign(half, mid - ways[k], ways[k], Formation.Type.RANKS, v.sim.bounds)
		for u in half:
			u.pos = u.goal
			u.prev_pos = u.pos
			u.rot = u.goal_rot
			u.prev_rot = u.rot
			u.vel = Vector2.ZERO
		v.sim.order_move(half, mid + ways[k], Formation.Type.RANKS)
	for i in int(secs / BattleSim.STEP):
		v.sim.step()
		v.sim.events.clear()
	v.cam_pos = mid
	v.zoom = 0.62
	v.hud.visible = false


## Trefferzonen und Wracks. ZIEL=Zone, WEG=Bits der zerstörten Zonen, FRAK=Fraktion des Gegners, NAH=Zoom
func _zones(secs: float) -> void:
	var foe := int(OS.get_environment("FRAK")) if OS.get_environment("FRAK") != "" else 1
	var v := _battle(3.0, [[0, 0, 6, 4, 3, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 1, 2, 2]], {}, "helion", [0, foe], {"seed": 500, "layout": 5})
	v.ais.clear()
	v.sim.teams[0].auto = false
	var mid := v.sim.teams[0].station.pos + Vector2(1500, 0)
	var big: Array[Unit] = v.sim.warships(1).filter(func(u: Unit) -> bool: return not u.parts.is_empty())
	var gone := int(OS.get_environment("WEG"))
	var spots := [Vector2(80, -250), Vector2(120, 0), Vector2(520, 240), Vector2(-20, 330), Vector2(500, -200)]
	for i in big.size():
		var u := big[i]
		u.pos = mid + spots[i]
		u.goal = u.pos
		u.rot = [PI, PI, 2.6, 0.4, PI][i]
		u.goal_rot = u.rot
		u.hull_max *= 40.0
		u.hull = u.hull_max * 0.8
		u.cds.fill(1e9)
		if i < 3:
			for z in 4:
				if (gone >> z & 1 or i == 2) and u.parts[z] > 0.0:
					u.parts[z] = 0.0
					u.lost |= 1 << z
					u.mend_t = 1e6
			if i == 1:
				u.parts[Unit.Part.GUNS] = minf(u.parts[Unit.Part.GUNS], 0.55)
	var mine := v.sim.warships(0)
	for i in mine.size():
		mine[i].pos = mid + Vector2(-420 - 110 * (i % 3), (i - mine.size() * 0.5) * 60)
		mine[i].goal = mine[i].pos
	for u: Unit in mine + big:
		u.prev_pos = u.pos
		u.prev_rot = u.rot
		u.vel = Vector2.ZERO
	for i in range(3, big.size()):
		v.sim._kill(big[i], 0)
	v.sim.order_attack(mine, big[1], int(OS.get_environment("ZIEL")) if OS.get_environment("ZIEL") != "" else 1)
	v.select(mine)
	for i in int(secs / BattleSim.STEP):
		v.sim.step()
		v.sim.events.clear()
		v.sim.fallen.clear()
	v.cam_pos = mid + Vector2(120, 40)
	v.zoom = float(OS.get_environment("NAH")) if OS.get_environment("NAH") != "" else 0.9


func _through(secs: float) -> void:
	var v := _battle(3.0, [[0, 0, 0, 0, 2, 0, 0, 4, 2, 4], [0, 1]], {}, "helion", [0, 1], {"seed": 500, "layout": 5})
	v.ais.clear()
	v.sim.teams[0].auto = false
	var all: Array[Unit] = v.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.row > 0)
	var lone: Array[Unit] = [all.filter(func(u: Unit) -> bool: return u.def.id == "dreadnought")[0]]
	all.erase(lone[0])
	var mid := v.sim.teams[0].station.pos + Vector2(1600, 0)
	Formation.assign(all, mid, Vector2.RIGHT, Formation.Type.RANKS, v.sim.bounds)
	Formation.assign(lone, mid + Vector2(650, 60), Vector2.LEFT, Formation.Type.RANKS, v.sim.bounds)
	for u: Unit in all + lone:
		u.pos = u.goal
		u.prev_pos = u.pos
		u.rot = u.goal_rot
		u.prev_rot = u.rot
		u.vel = Vector2.ZERO
	for i in 60:
		v.sim.step()
	v.sim.order_move(lone, mid + Vector2(-650, -40), Formation.Type.RANKS)
	v.select(lone)
	for i in int(secs / BattleSim.STEP):
		v.sim.step()
		v.sim.events.clear()
	v.cam_pos = mid
	v.zoom = 0.7
	v.hud.visible = false


func _process(_d: float) -> void:
	n += 1
	var v: BattleView
	if n == 2:
		match what:
			"menu":   # Zahl: Fraktion
				App.settings.faction = maxi(int(num), 0)
				main.show_menu()
			"single":
				App.settings.faction = maxi(int(num), 0)
				main.show_menu()
				main.screen.open("single")
			"settings":
				App.settings.fps = true
				main.show_menu()
				Menu.set_tab = clampi(int(num), 0, 2)
				main.screen.open("set")
				if num == 9.0:   # Mitwirkende
					main.screen._credits()
			"end":
				_battle(200.0, [[2, 2, 2], [2, 2, 2]], {}, "helion")
				main.battle._finish(1)
			"setup":   # Zahl: Karte * 10 + Fraktion
				App.settings.faction = int(num) % 10 if num >= 0 else 2
				App.settings.map = Catalog.MAPS[int(num) / 10].id if num >= 0 else "krone"
				main.show_setup()
			"lobby":   # Zahl: Karte * 100 + Spieler * 10 + Aufstellung
				var c := int(num) if num >= 0 else 41
				App.settings.map = Catalog.MAPS[c / 100].id
				App.settings.players = c / 10 % 10
				App.settings.foe = 2
				App.settings.level2 = 2
				for i in range(1, App.settings.players):
					App.settings["side%d" % i] = Menu.SHAPES[App.settings.players][c % 10][1][i]
				main.show_setup()
				main.screen.tab = 1
				main.screen._build()
			"crowd":   # zwei Verbände fliegen durcheinander hindurch. Zahl: Sekunden * 10 + 1 für über Kreuz
				_crowd(int(num) / 10, int(num) % 10 == 1)
			"film":   # Kinomodus. Zahl: Fraktion * 10000 + Kampf 0/1 * 1000 + Cinema.Shot * 10 + Sekunden
				v = _battle(1.0, [BIG, BIG], RICH, "frost", [int(num) / 10000, 2])
				var at := v.sim.points[2].pos + Vector2(0, 330)
				if int(num) / 1000 % 10 == 1:
					for t in 2:
						for u in v.sim.warships(t):
							v.sim._place(u, at + Vector2(-500 + 1000 * t, 0) + (u.pos - v.sim.teams[t].rally) * 0.8, PI * t)
							u.goal = u.pos
				else:
					v.sim.order_move(v.sim.warships(0), at, Formation.Type.RANKS)
				for i in 30 * 7:
					v.sim.step()
					if i % 6 == 0 or i > 200:
						v._consume()
					v.sim.events.clear()
				seed(int(num) + 3)
				v.cinema.start()
				for i in 200:
					if v.cinema._shot != int(num) / 10 % 100:
						v.cinema._used.clear()
						v.cinema._cut()
				for i in int(num) % 10 * 30 + 24:
					v._process(1.0 / 30.0)
			"through":   # ein Dreadnought fliegt durch parkende Große. Zahl: Sekunden
				_through(num)
			"four":   # Zahl: Sekunden * 10 + 0 alle gegen alle, 1 zwei gegen zwei, 2 einer gegen drei. "out": einer ist raus
				var ally: Array = Menu.SHAPES[4][int(num) % 10][1]
				v = _battle(int(num) / 10, [BIG, BIG, BIG, BIG], RICH, "helion", [0, 2, 1, 0], {"sides": ally, "names": ["Du", "Ilyra", "Drakon", "Brandt"], "domination": int(num) % 10 == 0})
				v.zoom = 0.5
				v.cam_pos = v.sim.teams[0].station.pos
				if int(num) % 10 < 2:
					v.overview()
			"swarm":   # Verteidigung. Zahl: Sekunden * 10 + 0 dichtester Kampf, 1 Übersicht, 2 Asteroidensturm, 3 befallener Planet, 4 Parade
				var mode := int(num) % 10
				v = _battle(int(num) / 10.0, [], {}, "helion", [0, 3], Swarm.config(0, 2, 3).merged({"warp_in": false}))
				v.zoom = 0.62
				if mode == 1:
					v.overview()
				elif mode == 2:
					var sw := v.sim.swarm   # gleich kommt Welle 3
					sw.wave = 2
					sw._plan(v.sim)
					sw._send_wave(v.sim)
					for i in 30 * 11:
						v.sim.step()
						v.sim.events.clear()
					for id: int in sw.eggs:
						v.cam_pos = sw.eggs[id][0]
					for q in v.sim.team_units[1]: print(q.id, q.def.id, q.def.sprite, q.pos, v._ids[q.def], sw.eggs)
					v.sim.teams[0].cheats["sicht"] = true
				elif mode == 3:
					var pick: ControlPoint = v.sim.points[0]
					for cp in v.sim.points:
						if not cp.dead and cp.eaten > pick.eaten or pick.dead:
							pick = cp
					v.cam_pos = pick.pos
				elif mode == 4:
					v.zoom = 1.0
					v.cam_pos = v.sim.teams[0].station.pos + Vector2(1500, 0)
					v.sim.teams[0].cheats["sicht"] = true
					var x := -620.0
					for i in 8:
						var d := v.sim.teams[1].ships[i]
						x += d.length * 0.5 + 12.0
						var u: Unit = v.sim._add(d, 1, v.cam_pos + Vector2(x, 150 if i % 2 else -100), -PI * 0.5 if i < 7 else PI)
						u.fade = 1.0
						u.hull *= 0.95
						x += d.length * 0.4
				else:
					var best := -1.0
					for u in v.sim.warships(1):
						var s := 0.0
						for o in v.sim.units:
							if o.pos.distance_to(u.pos) < 600.0:
								s += 1.0 if o.team == 1 else 3.0
						if s > best:
							best = s
							v.cam_pos = u.pos
			"home":   # Heimatverteidigung. Zahl: Sekunden * 10 + 0 Wall, 1 Übersicht, 2 Heimatwelt, 3 Dyson-Sphäre, 4 Wall ziehen, 5 Ausbau, 6 Anlagen, 7 angefressen
				var mode := int(num) % 10
				main.start_battle(Siege.setting(0, 1, 10, 300.0, false, 3))
				v = main.battle
				v.hud._tip_wait = 999.0
				var sg := v.sim.swarm as Siege
				var man = preload("res://test/keeper.gd").new(v.sim, 0, 1, 1, 5)
				v.sim.teams[0].income_factor = 2.0
				man.prepare()
				while v.sim.time < int(num) / 10.0 and v.sim.winner < 0:
					man.step(BattleSim.STEP)
					v.sim.step()
					v.sim.events.clear()
					v.sim.fallen.clear()
				v._paint_worlds()
				v.zoom = 0.62
				v.cam_pos = Siege.world(v.sim) + Vector2.from_angle(sg.side) * 1650.0
				match mode:
					1: v.overview()
					2, 7:
						v.zoom = 0.45
						v.cam_pos = Siege.world(v.sim)
						if mode == 7:
							sg.life = 0.45
					3:
						v.zoom = 0.45
						v.cam_pos = v.sim.system.suns[0][0]
					4, 6:
						v.hud._show_tray(Hud.Tray.TOWERS)
						v.sim.teams[0].ore = 9000.0
						if mode == 4:
							v.hud._tower(6)
							v._overlay.ghost = 6
							v._overlay.ghost_from = v.cam_pos + Vector2(-300, 300)
							v._overlay.ghost_pos = v.cam_pos + Vector2(700, 100)
					5: v.hud._show_tray(Hud.Tray.UPGRADES)
			"post":   # Auto-Bau und Handel. Zahl: Sekunden * 10 + 0 Vorposten, 1 Übersicht, 2 Sektoren, 3 Auto-Bau, 4 Aufträge, 5 Frachter, 6 Vorposten setzen
				var mode := int(num) % 10
				main.start_battle(Siege.setting(0, 1, 10, 60.0, false, 3))
				v = main.battle
				v.hud._tip_wait = 999.0
				var ts := v.sim.teams[0]
				ts.income_factor = 3.0
				ts.auto = true
				ts.foreman.on = true
				var tr: Trade
				while v.sim.time < int(num) / 10.0 and v.sim.winner < 0:
					if v.sim.tick % 60 == 0:
						v.sim.build(0, [0, 1, 2, 4][v.sim.tick / 60 % 4])
					v.sim.step()
					v.sim.events.clear()
					v.sim.fallen.clear()
				tr = (v.sim.swarm as Siege).trade
				v._paint_worlds()
				v.zoom = 0.6
				var posts: Array = v.sim.team_units[0].filter(func(u: Unit) -> bool: return u.def.duty == ShipDef.Duty.OUTPOST)
				v.cam_pos = posts[0].pos if not posts.is_empty() else v.cam_pos
				ts.ore = 3000.0
				match mode:
					1: v.overview()
					2, 4:
						v.zoom = 0.24
						v.cam_pos = Siege.world(v.sim) + ts.front * 1200.0
						v.select(v.sim.warships(0))
						var held := []
						for k in 3:
							var plan := Mission.plan(v.sim, Mission.Kind.SECTORS, v.selected(), Siege.world(v.sim) + Vector2.from_angle(v.sim.system.front + (k - 1) * 0.9) * 2400.0, NAN, [] as Array[Unit], 0, held)
							v.sim.order_mission(Mission.Kind.SECTORS, plan)
							held = plan.areas
						if mode == 4:
							v.hud._fold(v.hud.job_box)
					3: v.hud._show_tray(Hud.Tray.TOWERS)
					5:
						for id: int in tr.cargo:
							v.cam_pos = v.sim.by_id[id].pos
					6:
						v.hud._show_tray(Hud.Tray.TOWERS)
						v.zoom = 0.25
						v.hud._tower(8)
						v._overlay.ghost = 8
						v._overlay.ghost_pos = Siege.world(v.sim) + Vector2.from_angle(v.sim.system.front - 0.6) * 2600.0
						v._overlay.ghost_ok = v.sim.tower_problem(0, 8, v._overlay.ghost_pos) == ""
			"clean":
				main.screen.open("purge")
			"purge":   # Säuberung. Zahl: Sekunden * 10 + 0 Mutterschiff, 1 Übersicht, 2 alte Station, 3 befallener Planet, 4 Brutplanet, 5 Signal, 6 Bauschiff in der Leiste, 7 Spore
				var mode := int(num) % 10
				main.start_battle(Purge.setting(0, 1, 1, 2))
				v = main.battle
				v.hud._tip_wait = 999.0
				var pg := v.sim.swarm as Purge
				var man = preload("res://test/cleaner.gd").new(v.sim, 0, 0, 1, 5)
				while v.sim.time < int(num) / 10.0 and v.sim.winner < 0:
					man.step(BattleSim.STEP)
					v.sim.step()
					v.sim.events.clear()
					v.sim.fallen.clear()
				v._paint_worlds()
				v.zoom = 0.62
				v.cam_pos = v.sim.teams[0].station.pos
				if mode in [2, 3, 4, 5, 7]:
					v.sim.teams[0].cheats["sicht"] = true
					v.sim.fog.reveal(v.sim)
				if mode == 1:
					v.overview()
				elif mode == 4:
					v.cam_pos = v.sim.center_of(pg.heart)
				elif mode == 6:
					v.hud._show_tray(Hud.Tray.SPECIAL)
				elif mode == 7:
					for id: int in pg.spores:
						v.cam_pos = v.sim.by_id[id].pos
				elif mode == 5:
					for g: Array in pg.finds:
						g[2] = 1
						v.cam_pos = g[0]
				elif mode > 1:
					for cp in v.sim.points:
						if (mode == 2 and cp.site) or (mode == 3 and cp.owner == 1 and cp.hives > 0):
							v.cam_pos = cp.pos
							if cp.site: cp.works = 0.55
							break
			"eaten":   # Niederlage gegen den Schwarm
				main.start_battle(Menu.defense_config())
				main.battle.sim.swarm.eaten = Swarm.LOST
				main.battle._finish(-1) if main.battle.has_method("_finish") else main.battle.sim.surrender(0)
			"galaxymenu":
				if num > 0:
					Galaxy.make(0, 1, 3).save()
				else:
					Galaxy.clear()
				main.screen.open("galaxy")
			"galaxy":   # Zahl: Tag * 10 + Ansicht (0 Heimat, 1 Schiffe, 2 Großschiffe, 3 Flotte, 4 Ziel, 5 fremdes System, 6 Forschung, 7 Fraktionen, 8 Übersicht, 9 Schlacht)
				_galaxy(int(num) / 10, int(num) % 10)
			"defense":
				main.screen.open("defense")
			"start":
				v = _battle(0.5, [[1, 2, 3], [1, 2, 3]], {}, "helion", [int(num) if num >= 0 else 0, 1])
			"scout":   # Kampfnebel. Zahl: Sekunden * 10 + 0 Übersicht, 1 Rand des Sichtfelds
				v = _battle(int(num) / 10.0, [], {}, "helion", [0, 1])
				v.zoom = 0.4
				if int(num) % 10 == 0:
					v.overview()
				else:
					for cp in v.sim.points:
						if v.sim.fog.knows(v.sim, cp.cell) and cp.owner != 0:
							v.cam_pos = cp.pos
			"special", "specialopen":   # Spezialschiffe in der Leiste, gesperrt und frei
				v = _battle(1.0, [[2, 2], [2]], RICH, "frost", [int(num) if num >= 0 else 0, 1])
				v.zoom = 0.5
				v.sim.teams[0].rank = 5
				v.sim.teams[0].ore = 14000.0
				if what == "specialopen":
					v.sim.teams[0].levels[Catalog.Up.LAB] = 3
					v.sim.teams[0].levels[Catalog.Up.MEGA] = 2
				v.hud._show_tray(v.hud.Tray.SPECIAL)
			"parade":   # alle Schiffe einer Fraktion nebeneinander. Zahl: Fraktion
				v = _battle(1.0, [[1], [1]], RICH, "frost", [int(num), (int(num) + 1) % 3])
				var mid := v.sim.points[2].pos + Vector2(0, 700)
				for u in v.sim.warships(0) + v.sim.warships(1):
					v.sim._place(u, mid + Vector2(5000, 0), 0)
				for row: Array in [[[0, 1, 2, 3, 4, 5], -780, -330], [[6, 7], -780, -60], [[8, 9], -260, -60], [[10, 11], -780, 270], [[12], 330, 200]]:
					var x := float(row[1])
					for i: int in row[0]:
						var d := v.sim.teams[0].ships[i]
						var u: Unit = v.sim._add(d, 0, mid + Vector2(x + d.length * 0.55, row[2]), 0)
						u.goal = u.pos
						u.order = Unit.Order.HOLD
						x += d.length * 1.15 + 60.0
				v.sim.rocks.clear()
				v.zoom = 0.78
				v.cam_pos = mid + Vector2(40, -10)
				v.hud.visible = false
			"mega", "emp", "titans", "aim":
				# mega: Zahl = Zehntelsekunden seit dem Auslösen, Hunderter = Fraktion. titans: Parade aller neun
				var f := int(num) / 100 if num >= 0 else 0
				v = _battle(1.0, [[3, 4, 3], [3, 4, 9, 3, 4, 4, 2, 1]], RICH, "frost", [f, (f + 1) % 3])
				v.sim.teams[0].cheats["module"] = true
				var mid := v.sim.points[2].pos + Vector2(0, 700)
				for u in v.sim.warships(0):
					v.sim._place(u, mid + Vector2(-300, 500), 0)
				var foes := v.sim.warships(1)
				for i in foes.size():
					v.sim._place(foes[i], mid + Vector2(350 + i % 5 * 170, -190 + i / 5 * 130), PI)
					foes[i].goal = foes[i].pos
				var ships := v.sim.teams[0].ships
				if what == "titans":
					for u in v.sim.warships(1):
						v.sim._place(u, mid + Vector2(3000, 0), 0)
					for k in 3:
						for j in 3:
							var u: Unit = v.sim._add(v.sim.teams[0].ships[10 + j], 0, mid + Vector2(-150 + j * 330 + j * j * 60, -420 + k * 380), 0)
							u.def = Catalog.fleet(k).ships[10 + j]
							v._ids[u.def] = HullBatch.model(u.def.sprite)
							u.goal = u.pos
							u.order = Unit.Order.HOLD
					v._native = v._ink()
				var big: Unit = null
				if what != "titans":
					big = v.sim._add(ships[10 if what == "emp" else 12], 0, mid + Vector2(150 if what == "emp" else -420, 0), 0)
					big.goal = big.pos
					big.order = Unit.Order.HOLD
				v.zoom = 0.62
				v.cam_pos = mid + Vector2(150, 40)
				if what == "aim":
					v.select([big] as Array[Unit])
				elif big != null:
					for m in big.def.modules:
						if m.kind == ModuleDef.Kind.LANCE or m.kind == ModuleDef.Kind.EMP:
							Modules.fire(v.sim, big, Modules.slot(big.def, m), big.pos + Vector2(1500, 0))
					for i in int(fmod(maxf(num, 0), 100) * 3):
						v.sim.step()
						v._consume()
						v.sim.events.clear()
			"lines", "upgrades", "info":
				v = _battle(1.0, [BIG, BIG], RICH, "frost", [int(num) if num >= 0 else 0, 1])
				v.zoom = 0.5
				v.cam_pos = v.sim.teams[0].station.pos + Vector2(330, 60)
				v.sim.teams[0].rank = 4
				v.sim.teams[0].ore = 2400.0
				v.select(v.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 2))
				if what == "upgrades":
					v.hud.toggle_upgrades()
				if what == "info":
					v.hud._card_held(6)
			"towers":
				v = _battle(30.0, [[1, 2, 3], [1, 2, 3]], RICH, "frost", [0, 1])
				v.sim.teams[0].ore = 2000
				var home := v.sim.teams[0].station.pos
				for k in 5:
					v.sim.build_tower(0, k % 3, home + Vector2(330 + (k % 2) * 120, -260 + k * 130))
				for i in 30 * 17:
					v.sim.step()
				v.zoom = 0.62
				v.cam_pos = home + Vector2(420, 0)
				v.hud.toggle_towers()
				v.placing = int(num) if num >= 0 else 1
				v._overlay.ghost = v.placing
				v._overlay.ghost_pos = home + Vector2(620, 120)
				v._overlay.ghost_ok = true
			"cheats":
				v = _battle(2.0, [[1, 2, 3], [1, 2, 3]], {}, "helion")
				v.hud.cheats.visible = true
				v.hud.cheats._rule("sicht")
				v.hud.cheats._call_fleet(0)
				v.hud.cheats._call_fleet(1)
				for i in 100:
					v.sim.step()
				v.sim.events.clear()
			"rocks":   # Zahl: 1 schon gebaut
				v = _battle(1.0, [[1, 2, 3], [1, 2, 3]], RICH, "helion", [0, 1])
				v.zoom = 0.7
				v.cam_pos = v.sim.teams[0].station.pos + Vector2(100, -120)
				var free := v.sim.free_rocks(0)
				v.sim.build_tower(0, 5, free[0].pos)
				for i in 480 if num == 1.0 else 200:
					v.sim.step()
				v.sim.events.clear()
				v.hud.toggle_towers()
				v.placing = 5
				v._overlay.ghost = 5
				v._overlay.ghost_pos = free[2].pos + Vector2(60, 40)
				v._overlay.ghost_ok = true
			"map":
				v = _battle(float(int(num) / 10) if num > 9 else 420.0, [[1, 2, 3], [1, 2, 3]], {}, Catalog.MAPS[int(num) % 10].id if num > 0 else "krone", [2, 1])
				v.zoom = 0.1
				v.cam_pos = v.sim.size * 0.5
			"opts":   # Optionen im Pausenmenü. Zahl: Seite, 9 nur die Pause
				v = _battle(1.0, [BIG, BIG], RICH, "helion")
				v.hud.pause()
				if num < 9:
					Menu.set_tab = int(num)
					v.hud._options()
			"hot":   # Flotte fliegt an der Sonne vorbei. Zahl: Karte * 100 + Sekunden
				v = _battle(1.0, [[], []], RICH, Catalog.MAPS[int(num) / 100].id)
				v.set_process(false)
				v.ais.clear()
				var sun: Vector2 = v.sim.system.suns[0][0]
				var far: float = v.sim.system.suns[0][1] + 900.0
				v.sim.conjure(0, sun + Vector2(-far, 60), PackedInt32Array([0, 4, 5, 3, 3, 2, 1, 1, 1, 1]), 0.0)
				v.sim.order_move(v.sim.warships(0), sun + Vector2(far, -60), Formation.Type.RANKS, false)
				for i in 30 * (int(num) % 100):
					v.sim.step()
				v.set_process(true)
				v.cam_pos = sun
				v.zoom = 0.5
			"sun", "planet":   # Zahl: Karte * 100 + Planet
				v = _battle(1.0, [[1, 2, 3], [1, 2, 3]], {}, Catalog.MAPS[int(num) / 100].id)
				v.cam_pos = v.sim.system.suns[0][0]
				v.zoom = 0.55
				if what == "planet":
					var cp := v.sim.points[int(num) % 100]
					v.cam_pos = cp.pos
					v.zoom = 1.1
					cp.owner = 0
					cp.progress = 1.0
					v.sim._link()
					v._paint_worlds()
			"dome":   # Zahl: 0 heil, 1 unter Beschuss
				v = _battle(1.0, [BIG, BIG], RICH, "frost", [0, 2])
				var cp := v.sim.points[1]
				cp.owner = 0
				cp.progress = 1.0
				cp.linked = true
				v.sim.teams[0].ore = 9000.0
				for u in v.sim.warships(0) + v.sim.warships(1):
					u.pos = cp.pos + Vector2(3000, 3000 * u.team)
					u.goal = u.pos
				for q: Array in [[3, Vector2(-1, 0.55)], [5, Vector2(0.2, -1)], [5, Vector2(-0.9, -0.5)], [1, Vector2(1, 0.3)], [0, Vector2(0.9, -0.7)], [2, Vector2(0.3, 1)], [4, Vector2(2.6, 1.1)], [4, Vector2(2.9, -0.5)]]:
					v.sim.build_tower(0, q[0], cp.pos + q[1].normalized() * (cp.r + 105.0) if q[0] != 4 else cp.pos + q[1] * 270.0)
				for i in 30 * 18:
					cp.owner = 0
					cp.progress = 1.0
					cp.linked = true
					v.sim.step()
				v.sim.events.clear()
				if num == 1.0:
					var k := 0
					for u in v.sim.warships(1):
						u.pos = cp.pos + Vector2(680 + (k % 4) * 130, -420 + (k / 4) * 150)
						u.rot = PI
						u.goal = u.pos
						k += 1
				for i in 75:
					cp.linked = true
					v.sim.step()
					v._consume()
				v.zoom = 0.6
				v.cam_pos = cp.pos + Vector2(200, 0)
				v._paint_worlds()
				v._domes[cp.cell].show = 1.0
				if OS.has_environment("EINFRIEREN"):   # Stand für die schlanke Engine
					v.select(v.sim.warships(0))
					v.form_squad()
					v.freeze()
			"auto":   # Schalter für das Einspringen. Zahl: 0 aus, 1 Ort wählen, 2 an
				v = _battle(1.0, [[2, 3, 5], [2, 2, 2]], {}, "helion", [0, 1])
				v.sim.teams[0].auto = num == 2.0
				v.sim.teams[0].pool = PackedInt32Array([0, 0, 3, 0, 2, 0, 0, 0, 0, 0])
				if num == 1.0:
					v.hud._rally()
				v.hud.refresh()
				if num == 3.0:   # Verband gewählt, Verstärkung kommt hinein
					v.select(v.sim.warships(0).slice(0, 6))
					v.form_squad()
					v.hud.refresh()
					v.input.pull_warp(v.hud._gate_list(4), Vector2(900, 380))
			"gate":   # Zahl: 0 ein Zerstörer, 1 alle, 2 verbotener Platz
				v = _battle(0.0, [[2, 3, 5, 1, 2, 1], BIG], {}, "helion", [0, 1])
				v.sim.teams[0].auto = false
				v.sim.teams[0].pool = PackedInt32Array([2, 0, 3, 0, 2, 1, 0, 0, 1, 0])
				v.zoom = 0.55
				v.cam_pos = v.sim.teams[0].station.pos + Vector2(900, 0)
				v.hud.refresh()
				v.hud._gate(10 if num == 1.0 else 4)
				v.hud.msg_t = 0.0
				if num == 2.0:
					v.cam_pos = v.sim.system.suns[0][0] - Vector2(400, 0)
				v.input.pull_warp(v.hud._gate_list(10 if num == 1.0 else 4), Vector2(930, 380) if num != 0.0 else Vector2(838, 420))
			"order":   # Zahl: 0 fliegen, 1 eingerastet und gedreht, 2 Angriff auf einen Gegner
				v = _battle(1.0, [BIG, BIG], {}, "helion", [0, 1])
				v.zoom = 0.45
				v.cam_pos = v.sim.teams[0].station.pos + Vector2(1050, 0)
				var bold := v.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 2)
				var prey := v.sim.warships(1)[8]
				prey.pos = v.cam_pos + Vector2(150, -330)
				prey.goal = prey.pos
				v.input.pull_order(bold, BattleInput.Aim.MOVE, Vector2(900, 440))
				v.input.still = -9.0   # nicht von selbst einrasten
				if num == 1.0:
					v.input.locked = true
					v.input.spot = v.to_world(Vector2(900, 330))
					v.input._lock_at = Vector2(900, 440)
					v.input._face = -0.7
				elif num == 2.0:
					v.input.finger = Vector2(800, 360) + (prey.pos - v.cam_pos) * v.zoom + Vector2(0, v.input.lift)
			"squads":   # Zahl: Zoom in Prozent
				v = _battle(1.0, [BIG, BIG], {}, "helion", [0, 1])
				v.zoom = maxf(num, 30.0) / 100.0
				v.cam_pos = v.sim.teams[0].station.pos + Vector2(1000, 0)
				var all := v.sim.warships(0)
				for t in 3:
					v.select(all.filter(func(u: Unit) -> bool: return u.def.tier == t))
					v.form_squad()
				v.sim.order_move(Squads.members(v.sim, 0), v.cam_pos + Vector2(250, -400), 0)
				v.sim.order_move(Squads.members(v.sim, 1), v.cam_pos + Vector2(250, 300), 0)
				for k in 240:
					v.sim.step()
				v.sim.events.clear()
				v.select(Squads.members(v.sim, 1) + Squads.members(v.sim, 2).slice(0, 2))
				v.hud.toast("Verband 2 steht: 22 Schiffe. Tippe oben links auf die 2, um ihn zu wählen", Squads.TINT[1])
			"form":   # Zahl: Formation.Type, ab 10 mit offener Auswahl
				v = _battle(1.0, [BIG, BIG], {}, "helion", [0, 1])
				v.zoom = 0.45
				var mids := v.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier > 0)
				v.select(mids)
				v.form_squad()
				v.set_formation(int(num) % 10)
				for k in 30 * 12:
					v.sim.step()
				v.sim.events.clear()
				v.cam_pos = mids.reduce(func(q: Vector2, u: Unit) -> Vector2: return q + u.pos / mids.size(), Vector2.ZERO)
				if num >= 10.0:   # ab 20 die Aufträge
					v.hud.refresh()
					v.hud._fold(v.hud.job_box if num >= 20.0 else v.hud.form_box)
				v._process(0.1)
			"mission":   # Einerstelle: Mission.Kind, ab 10 schon befohlen und einige Sekunden her, ab 20 weit weg gesehen
				v = _battle(1.0, [BIG, BIG], {}, "helion", [0, 1])
				var kind := int(num) % 10
				var at0 := v.sim.teams[0].station.pos
				var near := Array(v.sim.neighbours(v.sim.home[0]))
				near.sort_custom(func(x: int, y: int) -> bool: return v.sim.center_of(x).x > v.sim.center_of(y).x)
				var world: ControlPoint = v.sim.cells[near[0]]
				var fleet := v.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 1 or (kind != 2 and u.def.tier == 2))
				v.select(v.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 0))
				v.form_squad()
				if kind == 2:
					v.select(v.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 2))
					v.form_squad()
				v.select(fleet)
				v.form_squad()
				var where: Vector2 = [at0.lerp(world.pos, 0.5), world.pos, v.sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 2)[0].pos, at0 + Vector2(1500, 300)][kind]
				if num >= 10.0:
					var foe := v.sim.points[v.sim.points.size() - 1 - v.sim.points.find(world)]
					if kind < 2:   # gegen den Gegner
						for cp in v.sim.points:
							if cp.pos.x > v.sim.size.x * 0.5:
								cp.owner = 1
								cp.by = 1
								cp.progress = 1.0
						v.sim._link()
						for u in fleet:
							v.sim._place(u, foe.pos + Vector2(-1400, 0) + (u.pos - v.sim.teams[0].rally), 0.0)
						where = foe.pos.lerp(v.sim.teams[1].station.pos, 0.5) if kind == 0 else foe.pos
					var ward: Array[Unit] = []
					if kind == 2:
						ward = Squads.members(v.sim, 1)
						v.sim.order_move(ward, where + Vector2(2600, 200), 0)
					v.sim.order_mission(kind, Mission.plan(v.sim, kind, fleet, where, NAN, ward), ward)
					for k in 30 * 26:
						v.sim.step()
						if k % 30 == 0:
							v._consume()
						v.sim.events.clear()
					where = v.sim.missions[0].spot if kind < 3 else where
				v.zoom = 0.45 if num < 20.0 else 0.12
				v.cam_pos = where
				if num < 10.0:
					v.input.pull_order(fleet, BattleInput.Aim.BLOCK + kind, Vector2(800, 380))
					v.cam_pos = where + (Vector2(0, v.input.lift) - Vector2(0, 20)) / v.zoom
					v.input.still = -9.0
				v._process(0.1)
			"modules":   # Einerstelle: 0 alle im Gefecht, 1 Träger allein, 2 Sonde zielen, 3 Orbitalschlag zielen, 4 Sprung zielen,
				# 5 Zugstrahl nah, 6 Reparatur und Sonde laufen, 7 Kuppel. Zehnerstelle: Fraktion
				var side := int(num) / 10 % 10
				v = _battle(1.0, [BIG, BIG], RICH, "frost", [side, 2 if side != 2 else 0])
				v.sim.teams[0].cheats["module"] = true
				var spot := v.sim.points[2].pos + Vector2(0, 330)
				for t in 2:
					for u in v.sim.warships(t):
						v.sim._place(u, spot + Vector2(-600 + 1200 * t, 0) + (u.pos - v.sim.teams[t].rally) * 0.8, PI * t)
						u.goal = u.pos
				v.zoom = 0.62
				v.cam_pos = spot + Vector2(-150, 0)
				var mine := v.sim.warships(0)
				match int(num) % 10:
					1:
						mine = mine.filter(func(u: Unit) -> bool: return u.def.wing != null).slice(-1)
					2:
						mine = mine.filter(func(u: Unit) -> bool: return u.def.tier == 0)
					5, 6, 7:
						mine = mine.filter(func(u: Unit) -> bool: return u.def.id == ["destroyer", "carrier", "special"][int(num) % 10 - 5])
				v.select(mine)
				for i in 30 * 7:
					v.sim.step()
					if i % 20 == 0:
						v._consume()
					v.sim.events.clear()
				if int(num) % 10 in [1, 5, 6, 7]:
					v.cam_pos = mine[0].pos + Vector2(100, 0)
					v.zoom = 0.9
				v.hud.refresh()
				match int(num) % 10:
					2, 3, 4:
						for r in v.hud.modules.rows:
							if r.m.kind == [ModuleDef.Kind.PROBE, ModuleDef.Kind.STRIKE, ModuleDef.Kind.JUMP][int(num) % 10 - 2]:
								v.module = r.m
								v.input.pull_order(v.selected().duplicate(), BattleInput.Aim.MODULE, Vector2(900, 440))
								v.input.still = -9.0
					5, 7:
						Modules.use(v.sim, mine, mine[0].def.modules[0])
						for i in 24:
							v.sim.step()
							if i > 21:
								v._consume()
					6:
						for u in mine:
							u.shield = 0.0
						for u in v.sim.warships(0):
							u.hull = u.hull_max * 0.6
						Modules.use(v.sim, mine, mine[0].def.modules[1])
						v.sim.probes.append([6.0, mine[0].pos + Vector2(300, 100), 0, 650.0, 12.0, mine[0].pos])
						for i in 40:
							v.sim.step()
				v.sim.events.clear()
				v._process(0.1)
			"ice", "parked":
				v = _battle(150.0, [[2, 3, 5, 1, 2], [2, 3, 5, 1, 2]], RICH, "frost")
				v.cam_pos = v.sim.points[0].pos
				if what == "parked":
					v.hud._park()
				else:
					v.freeze()
					main.resume_battle()
			"warp":   # Zahl: Sekunden nach dem Start
				v = _battle(0.0, [BIG, BIG], {}, "helion", [0, 1], {"warp_in": true})
				for i in int(num * 30.0):
					if i == 130:   # danach springt die Flotte an die Front
						for u in v.sim.warships(0):
							v.sim._warp_to(u, v.sim.points[0].pos + Vector2(-100, 380) + (u.pos - v.sim.teams[0].rally), 0.0, 0.3)
						v._view_rect = Rect2(Vector2.ZERO, v.sim.size)
					v.sim.step()
					v._consume()
				v.running = false
				for u in v.sim.units:
					u.fade = 1.0
				v.zoom = 0.6
			"haul":   # Händler tauchen unter der Flotte durch
				main.start_battle(Siege.setting(0, 1, 10, 900.0, false, 7))
				v = main.battle
				v.set_process(false)
				for i in 20:
					v.sim.step()
				var trade: Trade = v.sim.swarm.trade
				var home := v.sim.teams[0].station.pos
				var dir := (trade.routes[0].way[0] - home).normalized() as Vector2
				v.sim.conjure(0, home + dir * 900.0, PackedInt32Array([26, 40, 48, 40, 40, 32, 12, 12, 12, 12]), dir.angle())
				trade.routes[0].wait = 0.0
				trade.routes[0].level = 6
				for i in 30 * int(maxf(num, 38)):
					v.sim.step()
					v._consume()
					v.sim.events.clear()
				v.zoom = 0.75
				for id: int in trade.cargo:
					v.cam_pos = v.sim.by_id[id].pos
				v.hud.visible = false
				v.set_process(true)
			"wrecks":   # Wrackteile stürzen auf einen Planeten, daneben sprengt etwas den Gürtel. Zahl: Sekunden
				v = _battle(1.0, [BIG, BIG], RICH, "frost", [0, 2])
				var cp := v.sim.points[2]
				v.sim.teams[0].cheats["sicht"] = true
				var part: Unit = v.sim.warships(1).filter(func(u: Unit) -> bool: return u.def.tier == 1)[0]
				for i in 12:
					var w := v._add_wreck(part, 0.0 if i % 2 else 0.5, 0.5 if i % 2 else 1.0, 14.0)
					w.pos = cp.pos + Vector2.from_angle(i * 0.52) * cp.r * (1.0 + i % 3 * 0.35)
					w.vel = Vector2.from_angle(i * 0.52 + 1.6) * 40.0
				var a := v._wrecks[3].pos
				v.cam_pos = cp.pos
				v.zoom = 1.0
				for i in int(num * 60.0):
					v._draw_wrecks(Rect2(-9e4, -9e4, 2e5, 2e5), 1.0 / 60.0)
				print("Teile übrig: ", v._wrecks.size(), ", im Sturz: ", v._wrecks.filter(func(w: BattleView.Wreck) -> bool: return w.fall > 0.0).size(), ", bewegt ", a.distance_to(v._wrecks[3].pos) if v._wrecks.size() > 3 else -1.0)
			"zones":
				_zones(num)
			"cross":   # Zwei Flotten fliegen quer durcheinander, Zahl: Sekunden. SCHIFFE= je Flotte
				v = _battle(1.0, [[], []], RICH, "frost")
				v.set_process(false)
				v.ais.clear()
				var many := maxi(1, int(OS.get_environment("SCHIFFE")) / 21)
				var mid := v.sim.size * 0.5 + Vector2(0, 1100)
				var parts: Array = []
				for at: Vector2 in [Vector2(-1500, 0), Vector2(0, 1500)]:
					var had := v.sim.warships(0)
					var list := PackedInt32Array([0, 4, 5, 3, 3, 2, 1, 1, 1, 1])
					for i in list.size():
						list[i] *= many
					v.sim.conjure(0, mid + at, list, -at.angle())
					var part: Array[Unit] = []
					for u in v.sim.warships(0):
						if not had.has(u):
							part.append(u)
					parts.append(part)
				for i in 150:
					v.sim.step()
				v.sim.order_move(parts[0], mid + Vector2(1500, 0), Formation.Type.RANKS)
				v.sim.order_move(parts[1], mid + Vector2(0, -1500), Formation.Type.RANKS)
				for i in 30 * int(num):
					v.sim.step()
					v._consume()
					v.sim.events.clear()
				v.zoom = maxf(0.5, float(OS.get_environment("NAH")))
				var c := Vector2.ZERO
				var n := 0
				for u in v.sim.warships(0):
					if absf(u.lift) > 0.6 and u.pos.distance_to(mid) < 900.0:
						c += u.pos
						n += 1
				v.cam_pos = c / n if n > 0 else mid
				v.hud.visible = false
				v.set_process(true)
			"guns":   # Geschütztürme. Zahl: Fraktion * 10 + 0 in Ruhe, 1 Gegner darunter, 2 Gegner darüber
				v = _battle(1.0, [[1], [1]], RICH, "frost", [int(num) / 10, (int(num) / 10 + 1) % 3])
				var mid := v.sim.points[2].pos + Vector2(0, 900)
				for u in v.sim.warships(0) + v.sim.warships(1):
					v.sim._place(u, mid + Vector2(6000, 0), 0)
				v.ais.clear()
				v.sim.rocks.clear()
				for t in 2:
					v.sim.teams[t].cheats = {"schutz": true}
				for e: Array in [[8, -420, -170], [9, 260, -190], [5, -640, 150], [4, -330, 170], [12, 150, 190], [2, -80, 330], [7, 560, 200]]:
					var u: Unit = v.sim._add(v.sim.teams[0].ships[e[0]], 0, mid + Vector2(e[1], e[2]), 0)
					u.goal = u.pos
				if int(num) % 10 > 0:
					var o: Unit = v.sim._add(v.sim.teams[1].ships[5], 1, mid + Vector2(120, 470 if int(num) % 10 == 1 else -560), 0)
					o.goal = o.pos
				v.zoom = 0.95 * maxf(1.0, float(OS.get_environment("NAH")))
				v.cam_pos = mid + (Vector2(0, 40) if v.zoom < 1.0 else Vector2(-180, -150))
				v.hud.visible = false
			"fight", "boom", "near":   # near: Zahl = Fraktionen * 100 + Vergrößerung in Zehnteln
				v = _battle(1.0, [BIG, BIG], RICH, "frost", [int(num) / 100 % 10, int(num) / 1000 % 10] if num >= 1000 or what == "near" else [0, 2])
				var mid := v.sim.points[2].pos + Vector2(0, 330)
				for u in v.sim.warships(0):
					u.pos = mid + Vector2(-700, 0) + (u.pos - v.sim.teams[0].rally)
				for u in v.sim.warships(1):
					u.pos = mid + Vector2(700, 0) + (u.pos - v.sim.teams[1].rally)
				v.sim.order_move(v.sim.warships(0), mid - Vector2(230, 0), 0)
				v.sim.order_move(v.sim.warships(1), mid + Vector2(230, 0), 0)
				for i in 30 * int(fmod(num, 100) if num >= 0 and what != "near" else 14.0):
					v.sim.step()
					if i % 30 != 0:
						v.sim.events.clear()
					v._consume()
					v.sim.events.clear()
				v.zoom = 0.62
				v.cam_pos = mid
				if what == "near":
					v.zoom = fmod(num, 100) / 10.0
					v.cam_pos = mid - Vector2(260, 60)
	if what == "boom" and n == 26:
		v = main.battle
		for u in v.sim.warships(1):
			if u.def.tier == 2 and u.shown():
				v.sim._kill(u, 0)
				v._consume()
				v.cam_pos = u.pos
				v.zoom = 0.8
				break
	var last := 100 if what in ["fight", "near", "menu", "boom", "dome", "guns"] else 40
	if what in ["warp", "warpwide"]:
		last = 12
	if what == "boom" and num > 14.0:
		last = 26 + int((num - 14.0) * 60.0)   # boom:15.3 = 1,3 s nach dem Treffer
	if n == last - 5:
		RenderingServer.render_loop_enabled = true
	if n == last:
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
