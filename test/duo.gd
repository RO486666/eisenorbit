extends "res://test/ui.gd"
## Multiplayer mit zwei echten Programmen über die Leitung. Beide zugleich starten:
##   xvfb-run godot --path . res://test/duo.tscn -- host
##   xvfb-run godot --path . res://test/duo.tscn -- gast
## Mit -- host bild landen Bilder in /tmp/duo_*.png.

const TIME := 60.0
var who := ""
var trace := {}


func _photo(name: String) -> void:
	if not OS.get_cmdline_user_args().has("bild"):
		return
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/duo_%s_%s.png" % [who, name])


func _until(what: String, f: Callable, limit := 40.0) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000.0
	while Time.get_ticks_msec() < end:
		if f.call():
			ok(what, true)
			return true
		await get_tree().process_frame
	ok(what, false)
	return false


func _menu() -> Menu:
	return main.screen as Menu


func _press(caption: String) -> void:
	for b in _menu().btns:
		if b is UiButton and b.caption == caption and not b.disabled:
			b.pressed.emit()
			return
	ok("Taste %s" % caption, false)


func _run() -> void:
	who = OS.get_cmdline_user_args()[0]
	App.settings.players = 3
	App.settings.side1 = 1
	App.settings.side2 = 0
	App.settings.map = Catalog.MAPS[0].id
	App.settings.fleet = 1
	App.settings.faction = 0 if who == "host" else 1
	App.settings.auto_jump = false
	await wait(0.5)
	_press("Multiplayer")
	if OS.get_cmdline_user_args().has("kampf"):
		await _fight()
	elif who == "host":
		await _host()
	else:
		await _guest()


## Große Schlacht, alle Flotten führt die KI des Gastgebers. Prüft, dass der Mitspieler alles anzeigen kann und nicht zurückfällt.
func _fight() -> void:
	App.settings.fleet = 3
	App.settings.ore = 2
	App.settings.players = 4
	App.settings.side3 = 1
	if who == "host":
		_press("Spiel eröffnen")
		await _until("Mitspieler kommt dazu", func() -> bool: return Lan.me.guests().size() == 1)
		_press("Gefecht starten")
		await wait(0.5)
		main.battle.take_over(0)
		main.battle.take_over(1)
	else:
		await _until("Spiel gefunden", func() -> bool: return Lan.me.games.size() == 1, 60.0)
		_press(Lan.me.games.values()[0].name)
		await _until("Gefecht kommt an", func() -> bool: return main.battle != null and main.battle.sim.tick > 3, 60.0)
	var v := main.battle
	for i in 2 if OS.get_cmdline_user_args().has("kurz") else 9:
		await wait(12.0)
		if v == null or v.over or v.link == null or who == "host" and Lan.me.peers.is_empty():
			break
		var hot := v.sim.units.filter(func(u: Unit) -> bool: return u.target != null and u.shown() and u.def.speed > 0.0)
		if not hot.is_empty():
			v.cam_pos = hot[0].pos
		await _photo("kampf%d" % i)
		print("  Schritt %d, %d Schiffe, %d im Kampf, %s" % [v.sim.tick, v.sim.units.size(), hot.size(), "Polster %d" % v.link.inbox.size() if who != "host" else "Mitspieler %d zurück, %d kB warten" % [v.sim.tick - Lan.me.peers[0].ack, Lan.me.peers[0]._out.size() / 1024]])


func _host() -> void:
	await _photo("suche")
	_press("Spiel eröffnen")
	ok("Spiel ist offen", Lan.me.role == Lan.Role.HOST and _menu().page == "setup")
	await _photo("offen")
	if not await _until("Mitspieler kommt dazu", func() -> bool: return Lan.me.guests().size() == 1):
		return
	_menu().tab = 1
	_menu()._build()
	await wait(1.0)
	await _photo("lobby")
	_press("Gefecht starten")
	await wait(0.5)
	var v := main.battle
	ok("Gefecht läuft mit Leitung", v != null and v.link != null and v.ais.size() == 1 and v.sim.me == 0)
	var peer: Lan.Peer = Lan.me.peers[0]
	await _until("Mitspieler rechnet mit", func() -> bool: return peer.ack > 60)
	var st := v.sim.teams[1].station.pos
	await _until("Befehle vom Mitspieler wirken", func() -> bool: return v.sim.warships(1).any(func(u: Unit) -> bool: return u.pos.distance_to(st) > 1500.0) and v.sim.teams[1].queue.size() + v.sim.teams[1].built > 0)
	await _photo("gefecht")
	await _until("Mitspieler reißt ab, KI übernimmt", func() -> bool: return Lan.me.peers.is_empty() and v.ais.size() == 2)
	await _until("und kommt zurück", func() -> bool: return Lan.me.guests().size() == 1 and v.ais.size() == 1)
	await _until("Mitspieler rechnet wieder mit", func() -> bool: return Lan.me.peers[0].ack > v.sim.tick - 40 and Lan.me.peers[0].spoke > 0)
	await wait(6.0)
	print("  Schritt %d, Mitspieler %d zurück" % [v.sim.tick, v.sim.tick - Lan.me.peers[0].ack])
	v.give_up()
	await _until("Aufgeben: Verbündeter kämpft weiter, Zuschauen", func() -> bool: return v.hud.pause_box != null or v.sim.winner >= 0)
	v.sim.resign(2)
	await _until("Gefecht vorbei", func() -> bool: return v.over, 30.0)
	ok("Verloren", main.screen != null and v.sim.winner == 1)
	await _photo("ende")
	main.show_menu()
	_menu().open("setup")
	await wait(4.0)
	ok("Mitspieler ist noch in der Lobby", Lan.me.guests().size() == 1)
	Lan.me.close()
	await wait(2.0)


func _guest() -> void:
	if not await _until("Spiel gefunden", func() -> bool: return Lan.me.games.size() == 1, 60.0):
		return
	await wait(0.5)
	await _photo("suche")
	var name: String = Lan.me.games.values()[0].name
	_press(name)
	await _until("In der Lobby", func() -> bool: return _menu().page == "lobby" and Lan.me.lobby.has("rows"))
	await wait(0.6)
	await _photo("lobby")
	if not await _until("Gefecht kommt an", func() -> bool: return main.battle != null and main.battle.sim.tick > 30, 60.0):
		return
	var v := main.battle
	ok("Eigene Seite", v.sim.me == 1 and v.sim.eye == 1 and v.title(1) == "Du" and Kit.SKIN[1] == 0)
	ok("Gegner ist verborgen", not v.sim.teams[0].station.shown() and v.sim.teams[1].station.shown())
	ok("Tempo und Cheats sind weg", not v.hud.speed_btn.visible and not v.hud.cheat_btn.visible)
	ok("Kamera bei der eigenen Werft", v.cam_pos.distance_to(v.sim.teams[1].station.pos) < 900.0)
	await wait(3.5)
	await _photo("anfang")
	v.select(v.sim.warships(1))
	var goal := v.sim.teams[1].station.pos.lerp(v.sim.system.center, 0.55)
	v.sim.tell(&"order_move", [v.selected(), v.sim.system.off_sun(goal), Formation.Type.RANKS])
	v.hud._show_tray(Hud.Tray.SHIPS)
	for i in 3:
		v.sim.tell(&"build", [1, i])
	ok("Bauen klappt", v.sim.tell(&"build", [1, 0]))
	await _until("Flotte fliegt los", func() -> bool: return v.sim.warships(1).any(func(u: Unit) -> bool: return u.vel.length() > 20.0))
	await wait(16.0)
	await _photo("gefecht")
	print("  Polster %d, Schritt %d" % [v.link.inbox.size(), v.sim.tick])
	ok("Nicht im Rückstand", v.link.inbox.size() < 40)
	# Verbindung reißt ab, danach wieder beitreten
	var ip := Lan.me._joining
	Lan.me._pipe.tcp.disconnect_from_host()
	await _until("Abriss gemeldet", func() -> bool: return v.over)
	await _photo("weg")
	main.show_menu()
	await wait(3.0)
	Lan.me.join(ip)
	_menu().page = "lobby"
	if not await _until("Wieder im Gefecht", func() -> bool: return main.battle != null and main.battle.sim.tick > 60):
		return
	v = main.battle
	ok("Gleiche Mannschaft", v.sim.me == 1)
	await _until("Gefecht vorbei", func() -> bool: return v.over, 60.0)
	ok("Gewonnen", v.sim.winner == 1)
	await _photo("ende")
	main.show_menu()
	_menu().open("lobby")
	ok("Zurück in der Lobby", Lan.me.role == Lan.Role.GUEST)
	await _until("Gastgeber beendet", func() -> bool: return _menu().page == "multi" and Lan.me.trouble != "", 20.0)
	await _photo("beendet")
