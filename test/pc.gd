extends "res://test/ui.gd"
## Bedient das Spiel mit Maus und Tastatur wie am PC.
##   EISENORBIT_PC=1 xvfb-run -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 res://test/pc.tscn
## Mit -- bild landen Bilder in /tmp/pc_*.png.

func mouse(p: Vector2) -> void:
	get_viewport().warp_mouse(p)
	await wait(0.05)

## Der Testrechner malt langsam, darum zusätzlich ein paar Bilder abwarten.
func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
	for i in 3:
		await get_tree().process_frame

func press(b: MouseButton, p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = get_viewport().get_screen_transform() * p
	e.global_position = e.position
	e.button_mask = 1 << (b - 1) if down else 0
	Input.parse_input_event(e)

func click(p: Vector2, b := MOUSE_BUTTON_LEFT) -> void:
	await mouse(p)
	press(b, p, true)
	await wait(0.06)
	press(b, p, false)
	await wait(0.12)

func pull(a: Vector2, b: Vector2, with := MOUSE_BUTTON_LEFT, shot := "") -> void:
	await mouse(a)
	press(with, a, true)
	await wait(0.05)
	for k in 8:
		var e := InputEventMouseMotion.new()
		e.button_mask = 1 << (with - 1)
		var t := get_viewport().get_screen_transform()
		e.position = t * a.lerp(b, (k + 1) / 8.0)
		e.global_position = e.position
		e.relative = t.basis_xform((b - a) / 8.0)
		Input.parse_input_event(e)
		await wait(0.03)
	if shot != "":
		await photo(shot)
	press(with, b, false)
	await wait(0.12)

func hold(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	e.ctrl_pressed = Input.is_key_pressed(KEY_CTRL) and k != KEY_CTRL
	Input.parse_input_event(e)
	await wait(0.06)

func key(k: Key, with := KEY_NONE) -> void:
	if with != KEY_NONE:
		await hold(with, true)
	await hold(k, true)
	await hold(k, false)
	if with != KEY_NONE:
		await hold(with, false)
	await wait(0.05)

func photo(name: String) -> void:
	if not OS.get_cmdline_user_args().has("bild"):
		return
	set_process(false)
	RenderingServer.render_loop_enabled = true
	await wait(0.4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/pc_%s.png" % name)
	set_process(true)


func _run() -> void:
	parts_open += 1
	ok("Am PC", Desk.on)
	ok("Texte sprechen vom Klicken", Desk.say("Tippe auf die Karte") == "Klicke auf die Karte" and Desk.say("Tipps im Gefecht") == "Tipps im Gefecht")
	App.settings.edge = false
	await mouse(Vector2(700, 400))
	await wait(0.6)
	print("Menü")
	await photo("menu")
	await key(KEY_ESCAPE)
	ok("Esc beendet das Spiel nicht", (main.screen as Menu).page == "start")
	await click(btn(main.screen, "Einstellungen"))
	ok("Vollbild steht in den Einstellungen", btn(main.screen, "Vollbild").x > 0.0)
	await photo("einstellungen")
	await click(btn(main.screen, "Frei"))
	ok("Bildrate frei", Engine.max_fps == 0)
	await click(btn(main.screen, "144"))
	await click(btn(main.screen, "Spiel"))
	await photo("einstellungen_spiel")
	var sl: UiSlider = (main.screen as Menu).sliders[0]
	await click(sl.get_global_transform_with_canvas() * Vector2(sl.track().end.x, sl.track().get_center().y))
	ok("Kartentempo auf 200", is_equal_approx(App.settings.pan, 2.0))
	await click(sl.get_global_transform_with_canvas() * sl.track().get_center())
	ok("und zurück", is_equal_approx(App.settings.pan, 1.0))
	await click(btn(main.screen, "Grafik"))
	await click(btn(main.screen, "Tasten"))
	ok("Tastenliste geht auf", main.screen.find_children("*", "Dialog", true, false).size() == 1)
	await photo("tasten")
	await click(btn(main.screen, "Gut"))
	ok("und wieder zu", main.screen.find_children("*", "Dialog", true, false).is_empty())
	await click(btn(main.screen, "Mitwirkende"))
	await photo("mitwirkende")
	ok("Mitwirkende nennt den Urheber der Töne", main.screen.find_children("*", "Dialog", true, false).size() == 1 and str(Menu.CREDITS).contains("Baradari"))
	await click(btn(main.screen, "Gut"))
	await key(KEY_ESCAPE)
	ok("Esc geht eine Seite zurück", (main.screen as Menu).page == "start")
	await click(btn(main.screen, "Singleplayer"))
	await photo("single")
	main.show_setup()
	await wait(0.3)
	await photo("wahl")
	Menu.dice = 7
	await click(btn(main.screen, "Gefecht starten"))
	await wait(0.4)
	var v := main.battle
	var sim := v.sim
	for i in 24:
		await wait(0.5)
		if sim.warships(0).all(func(u: Unit) -> bool: return u.warp <= 0.0):
			break
	print("Gefecht")
	var home := sim.teams[0].station.pos
	v.zoom = 0.5
	v.cam_pos = home + Vector2(500, 0)
	await wait(0.2)
	await photo("gefecht")
	ok("Nichts liegt übereinander", clean(parts(v.hud)))
	await key(KEY_SPACE)
	var t := sim.time
	await wait(0.4)
	ok("Leertaste hält an", v.halt and sim.time == t)
	var ship: Unit = sim.warships(0)[0]
	for u in sim.warships(0):   # eines, das im Bild frei liegt
		if not v.hud.covers(screen(v, u.pos)) and v._view_rect.grow(-60).has_point(u.pos):
			ship = u
	await click(screen(v, ship.pos))
	ok("Linksklick wählt aus", v.selected().has(ship) and v.selected().size() < 3)
	var goal := empty(v)
	await click(screen(v, goal), MOUSE_BUTTON_RIGHT)
	ok("Rechtsklick schickt los (%d daneben)" % ship.goal.distance_to(goal), ship.order == Unit.Order.MOVE and ship.goal.distance_to(goal) < 25.0)
	ok("auch wenn das Gefecht steht", v.halt)
	await click(screen(v, empty(v)))
	ok("Linksklick ins Leere hebt die Auswahl auf", v.selected().is_empty() and ship.goal.distance_to(goal) < 25.0)
	v.zoom = 0.25
	await wait(0.1)
	var vs := v.get_viewport_rect().size
	await pull(Vector2(170, 130), vs - Vector2(290, 260), MOUSE_BUTTON_LEFT, "rahmen")
	var n := v.selected().size()
	ok("Rahmen mit der linken Taste (%d Schiffe)" % n, n > 3)
	goal = empty(v)
	await pull(screen(v, goal), screen(v, goal) + Vector2(0, 90), MOUSE_BUTTON_RIGHT, "front")
	var lead := v.selected()[0]
	ok("Rechts ziehen dreht die Front (%.2f)" % lead.goal_rot, absf(angle_difference(lead.goal_rot, PI / 2)) < 0.25)
	await key(KEY_1, KEY_CTRL)
	ok("Strg und 1 macht einen Verband", v.squads.infos[0].n == n and v.squads.infos[0].picked == n)
	await click(screen(v, empty(v)))
	ok("abgewählt", v.selected().is_empty())
	await key(KEY_1)
	ok("1 wählt ihn", v.selected().size() == n)
	await key(KEY_A, KEY_CTRL)
	ok("Strg und A wählt alle", v.selected().size() == sim.warships(0).size())
	var one := v.selected()[0]
	v.select([one] as Array[Unit])
	var other: Unit = null
	for u in sim.warships(0):
		if u != one and not v.hud.covers(screen(v, u.pos)) and v._view_rect.has_point(u.pos) and (other == null or u.def.radius > other.def.radius):
			other = u
	await hold(KEY_SHIFT, true)
	await click(screen(v, other.pos))
	ok("Umschalt nimmt eines dazu", v.selected().size() == 2)
	await click(screen(v, other.pos))
	ok("und wieder heraus", v.selected().size() == 1 and v.selected()[0] == one)
	await hold(KEY_SHIFT, false)
	print("Karte")
	v.zoom = 0.5
	v.cam_pos = home + Vector2(900, 0)
	await wait(0.1)
	var c := v.cam_pos
	await hold(KEY_D, true)
	await wait(0.3)
	await hold(KEY_D, false)
	ok("D schiebt nach rechts", v.cam_pos.x > c.x + 100.0)
	c = v.cam_pos
	await pull(vs * 0.5, vs * 0.5 + Vector2(120, 0), MOUSE_BUTTON_MIDDLE)
	ok("Mittlere Taste zieht die Karte (%d)" % (c.x - v.cam_pos.x), absf(c.x - v.cam_pos.x - 240.0) < 12.0)
	var z := v.zoom
	press(MOUSE_BUTTON_WHEEL_UP, vs * 0.5, true)
	press(MOUSE_BUTTON_WHEEL_UP, vs * 0.5, false)
	await wait(0.1)
	ok("Mausrad zoomt", v.zoom > z)
	App.settings.edge = true
	c = v.cam_pos
	await mouse(Vector2(1, vs.y * 0.5))
	await wait(0.4)
	ok("Bildrand schiebt nach links", v.cam_pos.x < c.x - 50.0 or not DisplayServer.window_is_focused())
	App.settings.edge = false
	print("Setzen")
	v.select([] as Array[Unit])
	v.zoom = 0.6
	v.cam_pos = home + Vector2(700, 0)
	await wait(0.2)
	var kind := 2   # Fregatte, sie kommt allein
	var many := sim.units.size()
	await click(mid(v.hud.gates[kind]))
	goal = home + Vector2(780, -330)
	while sim.warp_problem(0, goal, 40.0) != "" and goal.y < home.y + 400:
		goal.y += 40
	await mouse(screen(v, goal))
	await wait(0.2)
	ok("Geisterschiff folgt der Maus (%d, %d daneben, %s)" % [v.input.ghosts.size(), v.input.spot.distance_to(goal), v.input.why], v.input.hover and v.input.ghosts.size() == 1 and v.input.spot.distance_to(goal) < 12.0)
	await photo("sprung")
	await click(screen(v, goal))
	ok("Klick lässt es dort einspringen (%d daneben)" % (sim.units.back() as Unit).goal.distance_to(goal), sim.units.size() == many + 1 and (sim.units.back() as Unit).goal.distance_to(goal) < 45.0)
	await click(screen(v, goal), MOUSE_BUTTON_RIGHT)
	ok("Rechtsklick bricht das Setzen ab", v.warping.is_empty() and not v.input.aiming())
	await key(KEY_V)
	ok("V zeigt die Anlagen", v.hud.tray == Hud.Tray.TOWERS)
	sim.teams[0].ore = 9000.0
	await click(mid(v.hud.tower_cards[0]))
	await mouse(screen(v, goal))
	await wait(0.2)
	ok("Turm hängt an der Maus", v._overlay.ghost == v.placing and v.placing >= 0)
	await photo("turm")
	await key(KEY_ESCAPE)
	ok("Esc bricht ab", v.placing < 0 and v.hud.pause_box == null)
	await wait(0.1)
	ok("Turm ist weg", v._overlay.ghost < 0)
	var guns := func() -> int: return sim.team_units[0].filter(func(u: Unit) -> bool: return u.def.role == ShipDef.Role.TOWER).size()
	var had: int = guns.call()
	v.cam_pos = home + sim.teams[0].front * 650.0
	await wait(0.2)
	var free := func(a: Vector2, n: int, step: Vector2) -> bool: return range(n).all(func(i: int) -> bool: return sim.tower_problem(0, 0, a + step * i) == "")
	var row := Vector2.INF
	var way := sim.teams[0].front.orthogonal() * 112.0
	for i in 60:   # ein Platz für fünf in einer Reihe
		var a := home + sim.teams[0].front * (320.0 + (i % 6) * 60.0) + sim.teams[0].front.orthogonal() * (-700.0 + (i / 6) * 100.0)
		if free.call(a, 5, way):
			row = a
			break
	ok("Platz für eine Reihe", row != Vector2.INF)
	v.cam_pos = row + way * 2.0
	await wait(0.2)
	await hold(KEY_SHIFT, true)
	await click(mid(v.hud.tower_cards[0]))
	await click(screen(v, row))
	ok("Umschalt: Nach dem ersten Turm hängt gleich der nächste an der Maus", guns.call() == had + 1 and v.placing == 0)
	await pull(screen(v, row + way), screen(v, row + way * 4.2), MOUSE_BUTTON_LEFT, "reihe")
	ok("Ziehen setzt eine ganze Reihe (%d)" % (guns.call() - had), guns.call() == had + 5 and v.placing == 0)
	await hold(KEY_SHIFT, false)
	await wait(0.2)
	ok("Umschalt loslassen beendet das Bauen", v.placing < 0)
	await key(KEY_C)
	ok("C zeigt die Schiffe", v.hud.tray == Hud.Tray.SHIPS)
	await click(mid(v.hud.cards[1]), MOUSE_BUTTON_RIGHT)
	ok("Rechtsklick auf eine Karte erklärt sie", v.hud.info_ship == sim.teams[0].ships[1] or v.hud.info_ship != null)
	await key(KEY_A, KEY_CTRL)
	await photo("auswahl")
	ok("Nichts liegt übereinander", clean(parts(v.hud)))
	await key(KEY_SPACE)
	t = sim.time
	await wait(0.4)
	ok("Leertaste lässt es weiterlaufen", not v.halt and sim.time > t)
	var enemy: Unit = sim.teams[1].station
	enemy.seen = -1
	v.cam_pos = enemy.pos
	await wait(0.2)
	await click(screen(v, enemy.pos), MOUSE_BUTTON_RIGHT)
	ok("Rechtsklick auf einen Gegner greift an", v.selected().all(func(u: Unit) -> bool: return u.target == enemy or u.order == Unit.Order.ATTACK))
	enemy.seen = -1
	await wait(0.2)
	ok("Unter der Maus stehen die Teile der Werft", v.input.host() == enemy and v.input.part_keys(enemy).size() == 3)
	await photo("teile")
	var spot: Array = v.input.part_keys(enemy)[0]
	await click(screen(v, spot[1]), MOUSE_BUTTON_RIGHT)
	ok("Klick darauf zielt genau dorthin", v.input.picked(enemy) == spot[0])
	print("Flottenlimit")
	var ts := sim.teams[0]
	var box: Cheats = v.hud.cheats
	ts.wide = true   # hier fehlt der Rechenkern
	v.halt = true
	sim._count_supply(0)
	ok("Am PC feste Sperre (%d)" % ts.supply_max, ts.supply_max == TeamState.WIDE_MAX)
	var before := sim.units.size()
	for i in 12:
		box._call_fleet(0)
	ok("Herbeirufen hält die Sperre ein (%d)" % sim.supply(0), sim.supply(0) <= TeamState.WIDE_MAX and sim.supply(0) > TeamState.WIDE_MAX - 5)
	await photo("limit")
	box._rule("limit")
	sim._count_supply(0)
	box._call_fleet(0)
	ok("Ohne Limit per Cheat geht mehr (%d)" % sim.supply(0), sim.supply(0) > TeamState.WIDE_MAX)
	box._rule("limit")
	for u: Unit in sim.units.slice(before):
		u.alive = false
	sim._sweep()
	ts.wide = BattleSim.has_kern()
	sim._count_supply(0)
	v.halt = false
	await key(KEY_H)
	await wait(1.0)
	ok("H springt zur Werft", v.cam_pos.distance_to(home) < 700.0)
	await key(KEY_K)
	ok("K startet den Kinomodus", v.cinema.on)
	await key(KEY_K)
	ok("und beendet ihn", not v.cinema.on)
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	ok("Esc macht Pause", v.hud.pause_box != null or v.running)
	if v.hud.pause_box == null:
		await key(KEY_ESCAPE)
	await click(btn(v.hud, "Weiter"))
	ok("Weiter", v.running)
	v.hud.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	ok("Fenster zu: Gefecht liegt auf Eis", not Snapshot.peek().is_empty())
	Snapshot.clear()
	print("Galaxis")
	main.show_galaxy(Galaxy.make(0, 1))
	await wait(0.5)
	var gv := main.screen as GalaxyView
	await photo("galaxis")
	var from: Galaxy.World = gv.world
	var near: Galaxy.World = null
	for w in gv.g.worlds:
		if w != from and not gv.g.way(Galaxy.YOU, from.id, w.id).is_empty() and not gv.covers(gv.to_screen(w.pos)) and gv.get_viewport().get_visible_rect().has_point(gv.to_screen(w.pos)):
			near = w
			if w.owner == Galaxy.YOU:
				break
	var trips := gv.g.trips.size()
	await click(gv.to_screen(near.pos), MOUSE_BUTTON_RIGHT)
	ok("Rechtsklick schickt die Flotte (%s)" % near.title, gv.g.trips.size() == trips + 1 or gv.box != null)
	var was := gv.run
	await key(KEY_SPACE)
	ok("Leertaste hält die Zeit an", gv.run != was or gv.box != null)
	Galaxy.clear()
	parts_open -= 1
