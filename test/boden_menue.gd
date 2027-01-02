extends Node
## Menü für Gefecht mit Boden und reinen Bodenkampf, Klicks wie mit der Maus.
##   godot --headless --path . res://test/boden_menue.tscn
##   godot --path . res://test/boden_menue.tscn -- bilder      dazu Bilder nach user://menue_*.png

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
		await wait(0.3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://menue_%s.png" % n)


func tap(p: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = get_viewport().get_screen_transform() * p
		e.global_position = e.position
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(e)
		await wait(0.08)


func press(text: String) -> void:
	for n in main.screen.find_children("*", "BaseButton", true, false):
		if n is UiButton and n.caption.begins_with(text) and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			await tap(n.get_global_transform_with_canvas() * (n.size * 0.5))
			await wait(0.15)
			return
	ok("Taste fehlt: " + text, false)


func _ready() -> void:
	OS.add_logger(slips)
	App.records = {}
	for k: String in ["tips", "galaxy_open", "edge"]:
		App.settings[k] = false
	App.settings.merge({"ground": true, "field": "veltheim", "role": 0, "map": "helion", "players": 4, "mode": 0, "drop_job": 0}, true)
	Menu.dice = 4242
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	await _run()
	ok("Keine Skriptfehler (%d)" % slips.n, slips.n == 0)
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	get_tree().quit(bad)


func _run() -> void:
	await press("Singleplayer")
	ok("Keine Säuberung mehr", not (main.screen as Menu).btns.any(func(b: UiButton) -> bool: return b.caption == "Säuberung"))
	await picture("1_auswahl")
	await press("Gefecht")
	var m := main.screen as Menu
	ok("Mit Boden: eigene Systeme, 1 gegen 1", m._field.map.looks.size() > 0 and m._field.teams.size() == 2 and m._lands.any(func(w: WorldInfo) -> bool: return w.held()))
	await picture("2_mit_boden")
	var all := true
	var fit := m._map_fit(m._map_rect())
	for c in m._lands.size():
		await tap(m.root.get_global_transform_with_canvas() * (fit[0] + m._field.center_of(c) * float(fit[1])))
		await wait(0.1)
		if not (m._card.visible and m._card.info.cell == c):
			all = false
			print("       Vorschau: Planet %d nicht getroffen" % c)
		if c == m._field.home[1]:
			await picture("3_steckbrief")
		m._card.visible = false
	ok("Jeder der %d Planeten lässt sich anklicken" % m._lands.size(), all)
	for d: MapDef in Catalog.GROUND:
		await press(d.title)
		ok("%s: gewählt, alles landbar" % d.title, m._field.map.id == d.id and m._lands.all(func(w: WorldInfo) -> bool: return w.land() != WorldInfo.Land.NONE))
	await picture("4_sarvos")
	await press("Ich verteidige")
	ok("Verteidigen ist noch gesperrt", m._field.points.all(func(p: ControlPoint) -> bool: return p.owner != 0) and m.btns.any(func(b: UiButton) -> bool: return b.caption == "Ich verteidige" and b.disabled))
	await press("Mannschaften")
	await picture("5_mannschaften")
	await press("Sonnensystem")
	await press("Ohne")
	ok("Ohne Boden: alte Karten, vier Spieler", m._field.map.id == "helion" and m._field.teams.size() == 4 and m._lands.is_empty())
	await picture("6_ohne")
	main.start_battle(Menu.make_config())
	await wait(0.5)
	ok("Ohne Boden gibt es keine Landungen", main.battle.worlds().is_empty())
	main.show_setup()
	await wait(0.3)
	await press("Mit Landung")
	await press("Ich greife an")
	var held := (main.screen as Menu)._lands.map(func(w: WorldInfo) -> String: return w.folk)
	await press("Gefecht starten")
	await wait(4.0)
	var v := main.battle
	ok("Vorschau und Gefecht haben dieselben Garnisonen", v.worlds().map(func(w: WorldInfo) -> String: return w.folk) == held)
	ok("Feind hält Planeten, beide Raumstationen stehen", v.sim.points.filter(func(p: ControlPoint) -> bool: return p.owner == 1).size() >= 4 and v.sim.teams.all(func(t: TeamState) -> bool: return t.station.alive))
	v.overview_all()
	await wait(1.5)
	all = true
	for c in v.worlds().size():
		v.hud.card.visible = false
		var p := v.to_screen(v.world_rect(c).get_center())
		if v.hud.covers(p):
			v.glide(v.world_rect(c).get_center(), 0.3)
			await wait(0.5)
			p = v.to_screen(v.world_rect(c).get_center())
		await tap(p)
		if not (v.hud.card.visible and v.hud.card.info.cell == c):
			all = false
			print("       Planet %d nicht getroffen, %s" % [c, p])
	ok("Im Gefecht lässt sich jeder Planet anklicken", all)
	v.hud.card.visible = false
	v.overview_all()
	await wait(1.5)
	await picture("7_gefecht")
	# Schiffe rund um den Planeten dürfen den Klick nicht schlucken.
	var cp: ControlPoint = v.sim.points[0]
	v.glide(cp.pos, 0.6)
	await wait(1.0)
	var i := 0
	for u in v.sim.warships(0):
		v.sim._place(u, cp.pos + Vector2.from_angle(i * 0.7) * (cp.r * 0.8 + u.def.radius), 0.0)
		i += 1
	v.sim.step()
	v.select([v.sim.warships(0)[0]] as Array[Unit])
	v.hud.card.visible = false
	await tap(v.to_screen(cp.pos))
	ok("Auch mit Schiffen drumherum und Auswahl", v.hud.card.visible and v.hud.card.info.cell == cp.cell)
	await picture("8_klick")
	if shoot:
		v.hud.card.visible = false
		v.glide(v.sim.teams[1].station.pos, 0.5)
		await wait(1.2)
		await picture("8_station_im_nebel")
		v.sim.fog.off = true
		await wait(0.6)
		await picture("8_station")
	main.show_menu()
	await wait(0.3)
	await press("Singleplayer")
	await press("Bodenkampf")
	await press("Wüstenplanet")
	App.settings.merge({"drop_side": 1, "drop_foe": 2}, true)
	(main.screen as Menu)._build()
	await picture("9_bodenkampf")
	ok("Halten steht nicht mehr zur Wahl", not (main.screen as Menu).btns.any(func(b: UiButton) -> bool: return b.caption == "Halten"))
	for j: Array in Menu.DROP_JOBS + [Menu.HIVE_JOB]:
		if j == Menu.HIVE_JOB:
			App.settings.merge({"drop_side": 2, "drop_foe": 3}, true)
			(main.screen as Menu)._build()
		await press(j[0])
		await press("Landen")
		var n := 0
		while (main.landing == null or not main.landing.ready_to_play) and n < 900:
			n += 1
			await get_tree().process_frame
		await wait(0.5)
		var f := main.landing.field
		ok("Auftrag %s läuft, %s" % [j[0], f.company.place()], str(get_tree().get_meta("auftrag")) == j[1])
		ok("Fraktionen stimmen: %s gegen %s" % [f.front.volk.own, f.front.volk.kind], [f.front.volk.own, f.front.volk.kind] == (["vael", "schwarm"] if j == Menu.HIVE_JOB else ["dominat", "vael"]))
		await picture("10_" + j[0])
		f.go_home.emit()
		while main.landing != null:
			await get_tree().process_frame
		await wait(0.3)
		ok("Zurück auf der Seite Bodenkampf", main.screen is Menu and (main.screen as Menu).page == "ground")
