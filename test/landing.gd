extends Node
## Vom Weltraum auf den Planeten: Steckbriefe, Sieg oben, Landung, Rückkehr und das ganze System erobert.
##   godot --headless --path . res://test/landing.tscn
##   godot --path . res://test/landing.tscn -- bilder      dazu Bilder nach user://landung_*.png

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
	var point: ControlPoint = v.sim.points.filter(func(p: ControlPoint) -> bool: return v.worlds()[p.cell].held())[0]
	ok("Fremder Planet gesperrt", v.landing_block(point.cell) != "")
	point.owner = 0
	ok("Im Orbit erobert, Landen frei", v.landing_block(point.cell) == "")
	v.sim._kill(v.sim.teams[1].station, 0)
	await wait(0.6)
	ok("Station zerstört, Gefecht läuft weiter, Landen frei", v.sim.winner < 0 and not v.over and v.landing_block(c) == "" and v.hud.msg.contains("landen"))
	v.hud.show_world(c)
	ok("Taste Landen ist an", v.hud.card.visible and not v.hud.card._go.disabled)
	await picture("1b_station_weg")
	var time := v.sim.time
	v.hud.card._go.pressed.emit()
	await _ground(w, false)
	ok("Niederlage mitten im Gefecht gemerkt, Weltraum stand still", w.tries == 1 and main.screen == null and v.visible and v.sim.time - time < 1.0)
	main._land(w)
	await _ground(w, true)
	ok("Mitten im Gefecht erobert", w.taken and not v.over and v.ground[c] == [true, 1])
	time = v.sim.time
	await wait(1.0)
	ok("Danach geht die Raumschlacht weiter", v.sim.time > time)
	v._lands.clear()
	ok("Auch nach dem Einfrieren noch erobert", v.worlds()[c].taken)
	main.start_battle(keep)
	await wait(1.0)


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
