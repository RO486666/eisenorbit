extends Node
## Vom Weltraum auf den Planeten: Steckbriefe, Sieg oben, Landung, Rückkehr und das ganze System erobert.
##   godot --headless --path . res://test/landing.tscn
##   godot --path . res://test/landing.tscn -- bilder      dazu Bilder nach user://landung_*.png
##   Mit dem Wort finger dahinter läuft der Boden wie auf dem Handy.

var main: Main
var bad := 0
var slips := Slips.new()
var shoot := OS.get_cmdline_user_args().has("bilder")


class Slips extends Logger:
	var n := 0
	func _log_error(_f: String, _file: String, _line: int, _code: String, _why: String, _note: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		n += 1 if kind == ERROR_TYPE_SCRIPT else 0


func ok(what: String, yes: bool) -> void:
	print("  ok   " if yes else "  FEHLER ", what)
	bad += 0 if yes else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func picture(n: String) -> void:
	if shoot:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://landung_%s.png" % n)


func tap(p: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = get_viewport().get_screen_transform() * p
		e.global_position = e.position
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(e)
		await wait(0.1)


func _ready() -> void:
	if OS.get_cmdline_user_args().has("finger"):
		Engine.set_meta("finger", true)
	OS.add_logger(slips)
	App.records = {}
	App.settings.tips = false
	App.settings.galaxy_open = false
	App.settings.cheats = true
	App.settings.edge = false   # sonst schiebt die Maus am Bildrand die Karte weg
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _run()
	ok("Keine Skriptfehler (%d)" % slips.n, slips.n == 0)
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	get_tree().quit(bad)


func _run() -> void:
	var cfg := {"map": Catalog.GROUND[0], "layout": 77, "seed": 5, "level": 1, "levels": [1], "factions": [0, 1], "ground": true, "held": [0.17, 0.6], "title": "Test", "warp_in": false,
		"fleets": [PackedInt32Array([2, 3, 5, 1, 2, 1, 0, 0, 0, 0]), PackedInt32Array([2, 3, 5, 1, 2, 1, 0, 0, 0, 0])], "mods": [{"ore": 2500.0}, {"ore": 2500.0}]}
	_survey(cfg)
	main.start_battle(cfg)
	await wait(1.0)
	var v := main.battle
	# Im Gefecht: Ein Planet lässt sich anklicken, landen geht noch nicht.
	v.sim.teams[0].cheats["sicht"] = true
	v.sim.fog.off = true
	v._paint_worlds()
	var c := v.worlds().filter(func(w: WorldInfo) -> bool: return w.held() and not w.capital)[0].cell as int
	v.glide(v.world_rect(c).get_center(), 0.5)
	await wait(1.2)
	await tap(v.to_screen(v.world_rect(c).get_center()))
	await wait(0.4)
	ok("Klick im Gefecht öffnet den Steckbrief", v.hud.card.visible and v.hud.card.info.cell == c)
	ok("Landen ist im Gefecht gesperrt", v.hud.card._go.disabled and v.hud.card.why != "")
	await picture("1_gefecht")
	v.sim.teams[0].cheats.erase("sicht")
	v.sim.fog.off = false
	v.hud.card.visible = false
	await _midway()
	v = main.battle
	await _arrive()
	main.start_battle(cfg)
	await wait(1.0)
	v = main.battle
	# Sieg oben
	v.sim._fall(v.sim.teams[1])
	await wait(5.5)
	ok("Sieg bietet die Planeten an", main.screen != null and v.over and v.worlds().any(func(w: WorldInfo) -> bool: return w.held()))
	await picture("2_sieg")
	main.show_orbit()
	await wait(1.5)
	var hud := main.screen as OrbitHud
	ok("Orbit offen, Gegner fort", hud != null and v.sim.warships(1).is_empty())
	await picture("3_orbit")
	for u: Unit in v.sim.warships(0):
		if u.def.id == "frigate":
			u.alive = false
	main.show_orbit()
	await wait(0.5)
	hud = main.screen as OrbitHud
	ok("Ohne Fregatte auch nach dem Sieg keine Landung (%s)" % v.landing_block(c), v.landing_block(c).contains("Fregatte") and hud._order.visible)
	await picture("3b_ohne_fregatte")
	hud._order.pressed.emit()
	await wait(0.3)
	ok("Neue Fregatte angefordert, Landen frei", v.landing_block(c) == "" and not hud._order.visible)
	await tap(v.to_screen(v.world_rect(c).get_center()))
	await wait(1.2)
	ok("Klick im Orbit öffnet den Steckbrief, Landen ist frei", hud.card.visible and hud.card.info.cell == c and not hud.card._go.disabled)
	await picture("4_steckbrief")
	var held := v.worlds().filter(func(w: WorldInfo) -> bool: return w.held())
	var old := get_window().content_scale_size
	var first := true
	for w: WorldInfo in held:
		if first:   # Erst einmal scheitern
			await _fight(w, false)
			ok("Nach der Niederlage hält der Planet noch, ist aber schwächer", w.held() and w.power() < w.strength)
			first = false
		await _fight(w, true)
		ok("%s gehört uns" % w.name, not w.held() and v.sim.cell_owner(w.cell) in [v.sim.me, -1, 1] and w.taken)
	ok("Fenster und Eingabe wie vorher", get_window().content_scale_size == old and Input.emulate_touch_from_mouse and not get_tree().has_meta("einsatz") and not get_tree().has_meta("orbit"))
	ok("System erobert", main.screen.get_node_or_null("Sieg") != null)
	await wait(0.5)
	await picture("7_ende")
	main.show_menu()
	await wait(0.5)
	ok("Zurück im Menü", main.screen is Menu and main.battle == null)


## Drei Mannschaften: Die erste Raumstation fällt, das Gefecht läuft weiter, und dort darf man schon landen.
func _midway() -> void:
	var keep := main.battle.cfg
	var fleet := PackedInt32Array([2, 3, 5, 1, 2, 1, 0, 0, 0, 0])
	main.start_battle({"map": Catalog.GROUND[0], "layout": 77, "seed": 5, "level": 1, "levels": [1, 1], "factions": [0, 1, 2], "sides": [0, 1, 2], "ground": true, "held": [0.0, 0.3, 0.3], "title": "Test", "warp_in": false,
		"fleets": [fleet, fleet, fleet], "mods": [{}, {}, {}]})
	await wait(1.0)
	var v := main.battle
	v.sim.teams[0].cheats["sicht"] = true
	var c: int = v.sim.home[1]
	var w := v.worlds()[c]
	ok("Station steht, Landen gesperrt", v.landing_block(c).contains("Raumstation"))
	var point: ControlPoint = v.sim.points.filter(func(p: ControlPoint) -> bool: return v.worlds()[p.cell].guard == 1)[0]
	_bring(v, point.cell)
	ok("Fremder Planet gesperrt, auch mit Fregatte (%s)" % v.landing_block(point.cell), v.worlds().all(func(o: WorldInfo) -> bool: return not o.held() or v.landing_block(o.cell).contains("Raumstation")))
	for u: Unit in v.sim.warships(0):
		if u.pos.distance_to(point.pos) < point.ring + 800.0:
			u.alive = false
	point.owner = 0
	for u: Unit in v.sim.units:
		if u.side != 0 and u.pos.distance_to(point.pos) < point.ring + 800.0 and u.def.role != ShipDef.Role.STATION:
			u.alive = false
	v.sim._kill(v.sim.teams[1].station, 0)
	await wait(0.3)
	point.owner = 0
	var big := _bring(v, point.cell, "cruiser")
	ok("Ohne Fregatte keine Landung (%s)" % v.landing_block(point.cell), v.landing_block(point.cell).contains("Fregatte"))
	big.alive = false
	_bring(v, point.cell)
	ok("Mit Fregatte frei (%s)" % v.landing_block(point.cell), v.landing_block(point.cell) == "")
	for i in 6:
		_bring(v, c)
	await wait(0.6)
	ok("Station zerstört, Gefecht läuft weiter, Landen frei (%s)" % v.landing_block(c), v.sim.winner < 0 and not v.over and v.landing_block(c) == "")
	v.hud.show_world(c)
	ok("Taste Landen ist an", v.hud.card.visible and not v.hud.card._go.disabled)
	await picture("1b_station_weg")
	v.hud.card._go.pressed.emit()
	await _ground(w, false)
	ok("Niederlage mitten im Gefecht gemerkt", w.tries == 1 and main.screen == null and v.visible)
	for i in 6:
		_bring(v, c)
	main._land(w)
	await _ground(w, true)
	ok("Mitten im Gefecht erobert", w.taken and not v.over and v.ground[c][0] == true and v.ground[c][1] == 1)
	var time := v.sim.time
	await wait(1.0)
	ok("Danach geht die Raumschlacht weiter", v.sim.time > time)
	v._lands.clear()
	ok("Auch nach dem Einfrieren noch erobert", v.worlds()[c].taken)
	await _switch(w)


## Ein Ort für die Landung: eigene Fregatte hin, Gegner weg.
func _bring(v: BattleView, c: int, d := "frigate") -> Unit:
	var ts := v.sim.teams[0]
	var def: ShipDef = ts.ships.filter(func(x: ShipDef) -> bool: return x.id == d)[0]
	var u := v.sim._add(def, 0, v.sim.center_of(c) + Vector2(420, 0), 0.0)
	v._skies.clear()
	return u


## Hinauf und hinunter mitten im Bodenkampf.
func _switch(_w: WorldInfo) -> void:
	var v := main.battle
	var at: ControlPoint = v.sim.points.filter(func(p: ControlPoint) -> bool: return p.owner != 0 and v.worlds()[p.cell].guard == 1)[0]
	var w := v.worlds()[at.cell]
	var old := get_window().content_scale_size
	for u: Unit in v.sim.units:
		if u.side != 0 and u.pos.distance_to(at.pos) < at.ring + 800.0:
			u.alive = false
	for i in 4:
		_bring(v, at.cell)
	ok("Mit Fregatten und Lufthoheit ist Landen frei, auch ohne den Planeten zu besitzen (%s)" % v.landing_block(at.cell), v.landing_block(at.cell) == "" and at.owner != 0)
	main._land(w)
	var n := 0
	while not main.landing.ready_to_play and n < 600:
		n += 1
		await get_tree().process_frame
	var f := main.landing.field
	if f.cinema != null:
		f.cinema.finish()
	await wait(1.0)
	var time := v.sim.time
	await wait(1.5)
	ok("Während der Landung läuft der Weltraum weiter", v.sim.time > time + 0.5 and v.sim.time < time + 1.3)
	await picture("8_unten")
	f.air = 1.0
	var rich: float = f.front.supply_rate(f)
	f.air = 0.0
	ok("Ohne Lufthoheit kommt weniger Nachschub", f.front.supply_rate(f) < rich * 0.5)
	f.go_up.emit()
	await wait(1.2)
	var below: float = f.battle.time
	ok("Oben: Fenster und Anzeige wie im Weltraum", main.landing.held and v.visible and not v.below and get_window().content_scale_size == old and v.hud.dive_btn.visible and not f.visible)
	await wait(0.6)
	await picture("9_oben")
	ok("Der Boden wartet", f.battle.time == below)
	ok("Woanders landen geht jetzt nicht", v.worlds().all(func(o: WorldInfo) -> bool: return o == w or not o.held() or v.landing_block(o.cell) != ""))
	v.hud.dive_btn.pressed.emit()
	await wait(1.2)
	ok("Wieder unten, es geht weiter", not main.landing.held and f.visible and f.battle.time > below and get_window().content_scale_size == (Vector2i(1108, 623) if Engine.has_meta("finger") else Vector2i(1440, 810)) and not get_viewport().disable_3d)
	f.front.finished = true
	f.finish_round("Test", true)
	await get_tree().process_frame
	f.go_home.emit()
	while main.landing != null:
		await get_tree().process_frame
	await get_tree().process_frame
	ok("Erobert: Der Planet gehört uns, Bauen ist frei", at.owner == 0 and at.guard == -1 and w.taken)
	# Der Gegner nimmt ihn im Orbit zurück und landet nach einer Weile selbst.
	at.owner = 1
	w.lost_t = WorldInfo.RETAKE
	v._rule_t = 1.0
	v._garrisons(0.1)
	ok("Der Gegner landet wieder", w.held() and w.guard == 1 and at.guard == 1)
	# Oben alles verloren, während man unten ist
	at.owner = 0
	main._land(w)
	n = 0
	while main.landing != null and not main.landing.ready_to_play and n < 600:
		n += 1
		await get_tree().process_frame
	ok("Wieder gelandet", main.landing != null)
	v.sim._fall(v.sim.teams[0])
	v.sim.winner = 1
	await wait(6.5)
	ok("Weltraum verloren: Auch der Bodenkampf ist vorbei", main.landing == null and v.over)


## Der Angreifer kommt ohne Planeten an und baut zuerst eine Werft.
func _arrive() -> void:
	App.settings.merge({"ground": true, "role": 0, "field": Catalog.GROUND[0].id, "foe": 0, "level": 1, "fleet": 1}, true)
	Menu.dice = 4711
	main.start_battle(Menu.make_config())
	await wait(6.0)
	var v := main.battle
	var s := v.sim
	ok("Ankunft: kein Planet, keine Werft, Mutterschiff da", s.camp != null and s.home[0] < 0 and s.teams[0].station.def.mega and s.points.all(func(p: ControlPoint) -> bool: return p.owner != 0))
	ok("Ohne Werft keine Schiffe", not s.can_build(0, 0))
	ok("Die Station des Gegners ist zu sehen", s.teams[1].station.seen_by(0))
	var mut := v.worlds().filter(func(w: WorldInfo) -> bool: return w.folk == "schwarm")
	ok("Mutanten nur auf freien Welten (%d)" % mut.size(), mut.size() == 1 and s.cell_owner(mut[0].cell) == -1)
	await picture("10_ankunft")
	var free := s.points.filter(func(p: ControlPoint) -> bool: return s.camp.problem(s, p) == "")
	free.sort_custom(func(a: ControlPoint, b: ControlPoint) -> bool: return a.pos.distance_to(s.camp.mother.pos) < b.pos.distance_to(s.camp.mother.pos))
	var cp: ControlPoint = free[0]
	var crew: Array[Unit] = []
	for u: Unit in s.team_units[0]:
		if u.def == s.teams[0].fleet.builder:
			u.pos = cp.pos + Vector2(cp.ring, 0)
			crew.append(u)
	ok("Zwei Bauschiffe", crew.size() == 2)
	s.order_move(crew, cp.pos + Vector2(cp.ring, 0), Formation.Type.RANKS)
	await wait(2.0)
	ok("Die Werft wächst (%.2f)" % cp.works, cp.works > 0.01)
	v.glide(cp.pos, 0.6)
	await wait(1.0)
	await picture("11_baustelle")
	cp.works = 0.995
	await wait(2.0)
	print("Lage: ", [s.camp.base, s.home[0], s.camp.crew, cp.works, cp.guard, s.teams[0].ore, s.supply(0), s.teams[0].supply_max, v.worlds()[cp.cell].mine])
	ok("Werft steht, Schiffe bauen geht", s.camp.base == cp and s.home[0] == cp.cell and s.can_build(0, 0) and v.worlds()[cp.cell].mine)
	await picture("12_werft")
	# Bauen auf einem Planeten mit Garnison
	var held: ControlPoint = s.points.filter(func(p: ControlPoint) -> bool: return p.guard == 1)[0]
	held.owner = 0
	held.linked = true
	s.fog.off = true
	ok("Über einer Garnison kann man nicht bauen", range(6).any(func(k: int) -> bool: return s.tower_problem(0, 0, held.pos + Vector2.from_angle(k) * held.ring * 0.8).contains("am Boden")))
	held.owner = 1
	# Einfrieren
	v.freeze()
	var ice := Snapshot.take()
	ok("Einfrieren und Auftauen", not ice.is_empty() and ice.sim.camp != null and ice.sim.camp.base != null and ice.sim.teams[0].station == ice.sim.by_id[s.teams[0].station.id])
	if not ice.is_empty():
		main.start_battle(ice.cfg, ice)
		await wait(1.0)
		v = main.battle
		v.hud.pause_box.queue_free()
		v.hud.pause_box = null
		v.thaw()
		s = v.sim
		ok("Garnisonen nach dem Auftauen gleich", v.worlds()[held.cell].held())
	s._kill(s.teams[0].station, 1)
	await wait(0.5)
	ok("Werft verloren, das Mutterschiff lebt: weiter", s.winner < 0 and s.camp.base == null and s.home[0] < 0 and s.teams[0].station == s.camp.mother)
	s._kill(s.camp.mother, 1)
	await wait(0.5)
	ok("Mutterschiff verloren: aus", s.winner == 1)


func _fight(w: WorldInfo, win: bool) -> void:
	if win:
		main._land(w)
	else:   # einmal so, wie es der Spieler macht
		var go := (main.screen as OrbitHud).card._go
		await tap(go.get_global_transform_with_canvas() * (go.size * 0.5))
	await _ground(w, win)


func _ground(w: WorldInfo, win: bool) -> void:
	var n := 0
	while (main.landing == null or not main.landing.ready_to_play) and n < 600:
		n += 1
		await get_tree().process_frame
	var f := main.landing.field
	ok("Gelandet auf %s, %s gegen %s" % [w.name, w.type(), w.folk], f != null and f.company.place() == w.name and f.front.plan.wurf == w.number)
	if shoot and win == false:
		await wait(3.0)
		await picture("5_anflug")
	if f.cinema != null:
		f.cinema.finish()
	await get_tree().process_frame
	if not f.enemy_deployed:
		f.toggle_enemies()
	var men := 0
	for s: Dictionary in f.squads:
		if s.enemy:
			men += s.ids.size()
	ok("Steckbrief sagt %d, am Boden stehen %d" % [w.heads(), men], absf(men - w.heads()) < men * 0.12)
	await wait(1.0 if not shoot else 4.0)
	if shoot and win == false:
		await picture("6_boden")
		print("Bilder je Sekunde am Boden: ", Engine.get_frames_per_second())
	f.front.finished = true
	f.finish_round("Test", win)
	await get_tree().process_frame
	f.go_home.emit()
	while main.landing != null:
		await get_tree().process_frame
	await get_tree().process_frame


func _survey(cfg: Dictionary) -> void:
	var looks := {}
	for n in 60:
		var sim := BattleSim.new()
		var c := cfg.merged({"layout": 1000 + n, "map": Catalog.GROUND[n % Catalog.GROUND.size()], "factions": [n % 3, (n + 1) % 3]}, true)
		sim.setup(c)
		var a := WorldInfo.survey(sim, c)
		var b := WorldInfo.survey(sim, c)
		var held := a.filter(func(w: WorldInfo) -> bool: return w.held())
		for i in a.size():
			looks[a[i].look] = true
			if a[i].order(900) != b[i].order(900) or a[i].held() and a[i].land() == WorldInfo.Land.NONE:
				ok("Steckbrief gleich und landbar, System %d" % n, false)
		if held.size() < 2 or held.size() > 5 or not held.any(func(w: WorldInfo) -> bool: return w.capital):
			ok("Garnisonen in System %d: %d" % [n, held.size()], false)
		sim.dispose()
	ok("60 Systeme vermessen, %d Arten von Planeten" % looks.size(), looks.size() >= 9)
	ok("Nicht in Galaxis und Mehrspieler", not WorldInfo.allowed({"galaxy": {}}, BattleSim.new()) and not WorldInfo.allowed({"humans": 2}, BattleSim.new()))
