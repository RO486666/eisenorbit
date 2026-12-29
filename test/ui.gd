extends Node
## Bedient das Spiel mit künstlichen Berührungen und prüft das Ergebnis.
##   xvfb-run godot --path . --resolution 1600x720 res://test/ui.tscn

var main: Main
var bad := 0

func _ready() -> void:
	App.records = {}
	App.settings.tips = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _run()
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	get_tree().quit(bad)

func ok(name: String, cond: bool) -> void:
	print("  ok   " if cond else "  FEHLER ", name)
	if not cond:
		bad += 1

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func touch(p: Vector2, down: bool, i := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = down
	e.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(e)

func drag(a: Vector2, b: Vector2, i := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = get_viewport().get_screen_transform() * b
	e.relative = b - a
	Input.parse_input_event(e)

func tap(p: Vector2) -> void:
	touch(p, true)
	await wait(0.06)
	touch(p, false)
	await wait(0.12)

func swipe(a: Vector2, b: Vector2, hold := 0.0) -> void:
	touch(a, true)
	await wait(0.05 + hold)
	for k in 8:
		drag(a.lerp(b, k / 8.0), a.lerp(b, (k + 1) / 8.0))
		await wait(0.02)
	touch(b, false)
	await wait(0.1)

## Mitte des Knopfs mit dieser Aufschrift, nth zählt gleichnamige Knöpfe ab 0.
func btn(where: Node, text: String, nth := 0) -> Vector2:
	for n in where.find_children("*", "BaseButton", true, false):
		if n is UiButton and n.caption.begins_with(text) and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			if nth == 0:
				return n.get_global_rect().get_center()
			nth -= 1
	print("  FEHLER Knopf fehlt: ", text)
	bad += 1
	return Vector2(-50, -50)

func mid(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func screen(v: BattleView, w: Vector2) -> Vector2:
	return (w - v.cam_pos) * v.zoom + get_viewport().get_visible_rect().size * 0.5

func _run() -> void:
	await wait(0.6)
	print("Menü")
	await tap(btn(main.screen, "Gefecht gegen KI"))
	await tap(btn(main.screen, "Leicht"))
	await tap(btn(main.screen, "Vael"))
	await tap(btn(main.screen, "Dominat", 1))
	await tap(btn(main.screen, "Vorherrschaft"))
	ok("Fraktionen und Siegart gewählt", Menu.make_config().factions == [2, 1] and Menu.make_config().domination)
	await tap(btn(main.screen, "Zerstörung"))
	await tap(btn(main.screen, "Union"))
	await tap(btn(main.screen, "Borealis"))
	await tap(btn(main.screen, "Groß"))
	await tap(btn(main.screen, "Knapp"))
	var c := Menu.make_config()
	ok("Auswahl übernommen", c.map.id == "frost" and c.level == 0 and c.factions == [0, 1] and not c.domination and c.fleets[0][2] == Menu.FLEETS[2][1][2] and c.mods[1].ore == Menu.ORES[0][1])
	await tap(btn(main.screen, "Gefecht starten"))
	await wait(0.4)
	var v := main.battle
	ok("Gefecht läuft", v != null and not v.demo and v.running)
	print("Gefecht")
	var sim := v.sim
	ok("Flotte dabei", sim.warships(0).size() + sim.teams[0].reserve.size() >= 8)
	ok("Flotte ist noch im Hyperraum", sim.warships(0).any(func(u: Unit) -> bool: return u.warp > 0.0))
	await wait(4.0)
	ok("Flotte eingesprungen", sim.warships(0).all(func(u: Unit) -> bool: return u.warp <= 0.0))
	var ore := sim.teams[0].ore
	await tap(mid(v.hud.cards[1]))
	ok("Korvette in Auftrag", sim.teams[0].queue.size() == 1 and sim.teams[0].ore < ore)
	touch(mid(v.hud.cards[1]), true)
	await wait(0.6)
	touch(mid(v.hud.cards[1]), false)
	await wait(0.15)
	ok("Langer Druck bricht ab", sim.teams[0].queue.is_empty())
	sim.teams[0].ore = 9000.0
	await tap(mid(v.hud.cards[9]))
	ok("Dreadnought gesperrt, Hinweis nennt den Rang", sim.teams[0].queue.is_empty() and v.hud.msg.contains("Rang 5"))
	await tap(mid(v.hud.rank_box))
	ok("Rangfeld erklärt den nächsten Rang", v.hud.msg.contains("Rang 2 bringt") and v.hud.msg.contains("Planeten"))
	print("Türme und Sammelpunkt")
	await tap(mid(v.hud.tower_btn))
	ok("Turmkarten sichtbar", v.hud.tower_cards[0].visible and not v.hud.cards[0].visible)
	var home := sim.teams[0].station.pos
	v.cam_pos = home + Vector2(300, 0)
	await wait(0.1)
	var site := home + Vector2(360, 200)
	while sim.tower_problem(0, 1, site) != "" and site.x < home.x + 900:
		site.x += 40
	await tap(mid(v.hud.tower_cards[1]))
	ok("Platz wählen", v.placing == 1)
	await tap(screen(v, home))
	ok("Auf der Werft geht kein Turm", v.placing == 1 and sim.towers_in(0, sim.cell_at(home)) == 0)
	ore = sim.teams[0].ore
	await tap(screen(v, site))
	ok("Turm wird gebaut", v.placing == -1 and sim.towers_in(0, sim.cell_at(site)) == 1 and sim.teams[0].ore < ore - 300)
	await tap(mid(v.hud.tower_cards[0]))
	var cp := sim.points[0]
	for q in sim.points:
		if q.pos.distance_to(home) < cp.pos.distance_to(home):
			cp = q
	v.cam_pos = cp.pos
	await wait(0.1)
	await tap(screen(v, cp.pos + Vector2(cp.r + 90.0, 0)))
	ok("Fremdes Gebiet abgelehnt", v.placing == 0)
	await tap(mid(v.hud.tower_btn))
	ok("Zurück zu den Schiffen", v.placing == -1 and v.hud.cards[0].visible and not v.hud.tower_cards[0].visible)
	await tap(mid(v.hud.rally_btn))
	await tap(screen(v, home + Vector2(620, 150)))
	ok("Sammelpunkt gesetzt", v.aiming == -1 and sim.teams[0].rally.distance_to(home + Vector2(620, 150)) < 20)
	await tap(mid(v.hud.up_btn))
	ok("Ausbau offen", v.hud.up_panel.visible)
	await tap(mid(v.hud.up_tiles[2]))
	ok("Bergbau läuft", sim.teams[0].up_left[2] > 0)
	await tap(mid(v.hud.up_btn))
	ok("Ausbau zu", not v.hud.up_panel.visible)
	await tap(mid(v.hud.chips[2]))
	ok("Kürzel wählt mittlere Schiffe", v.selected().size() == sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 1).size())
	var spot := home + Vector2(900, 240)
	await tap(screen(v, spot))
	var g := Vector2.ZERO
	for u in v.selected():
		g += u.goal / v.selected().size()
	ok("Bewegungsbefehl", v.selected()[0].order == Unit.Order.MOVE and g.distance_to(spot) < 130)
	await tap(mid(v.hud.chips[2]))
	ok("Kürzel wählt ab", v.selected().is_empty())
	var cam := v.cam_pos
	await swipe(Vector2(900, 560), Vector2(700, 460))
	ok("Schieben bewegt Karte", v.cam_pos.distance_to(cam) > 60 and v.selected().is_empty())
	v._inertia = Vector2.ZERO
	v.cam_pos = cam
	sim.order_hold(sim.warships(0))   # sonst fliegt während des Ziehens eins aus dem Rahmen
	await wait(1.5)
	var r := Rect2(sim.warships(0)[0].pos, Vector2.ZERO)
	for u in sim.warships(0):
		r = r.expand(u.pos)
	r = r.grow(40)
	await swipe(screen(v, r.position), screen(v, r.end), 0.45)
	ok("Rahmen wählt alles (%d von %d)" % [v.selected().size(), sim.warships(0).size()], v.selected().size() == sim.warships(0).size())
	var z := v.zoom
	touch(Vector2(700, 300), true, 0)
	touch(Vector2(900, 400), true, 1)
	await wait(0.05)
	for k in 6:
		drag(Vector2(900 + k * 15, 400), Vector2(915 + k * 15, 400), 1)
		await wait(0.02)
	touch(Vector2(700, 300), false, 0)
	touch(Vector2(990, 400), false, 1)
	await wait(0.1)
	ok("Zwei Finger zoomen", v.zoom > z * 1.15)
	await tap(mid(v.hud.cmd[0]))
	ok("Angriff", v.selected()[0].order == Unit.Order.MOVE and v.selected()[0].goal.x > 900)
	await tap(mid(v.hud.cmd[1]))
	ok("Halten", v.selected()[0].order == Unit.Order.HOLD)
	await tap(mid(v.hud.cmd[2]))
	ok("Rückzug", v.selected()[0].order == Unit.Order.RETREAT)
	await tap(mid(v.hud.form_btn))
	ok("Formation Keil", v.formation == Formation.Type.WEDGE)
	sim.teams[0].energy = 100
	sim.teams[0].levels[1] = 3
	await tap(mid(v.hud.abilities[0]))
	ok("Dauerfeuer", sim.teams[0].volley_t > 0)
	sim.teams[0].energy = 100
	await tap(mid(v.hud.abilities[3]))
	ok("Hypersprung wartet auf Ziel", v.aiming == 3)
	var land := home + Vector2(1300, 300)
	v.cam_pos = land
	await wait(0.1)
	await tap(screen(v, land))
	ok("Sprung ausgeführt", v.aiming == -1 and v.selected()[0].pos.distance_to(land) < 500)
	cam = v.cam_pos
	await tap(v.hud.mini.get_global_rect().position + Vector2(170, 60))
	ok("Minikarte springt", v.cam_pos.distance_to(cam) > 500)
	await tap(mid(v.hud.pause_btn))
	ok("Pause", not v.running and v.hud.pause_box != null)
	await tap(btn(v.hud.pause_box, "Weiter"))
	ok("Weiter", v.running and v.hud.pause_box == null)
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.1)
	ok("Zurück-Taste hält an", not v.running and v.hud.pause_box != null and v.hud.pause_box.is_inside_tree())
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.1)
	ok("Zurück-Taste setzt fort", v.running and v.hud.pause_box == null)
	print("Einfrieren")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait(0.2)
	var at := sim.time
	var look := v.cam_pos
	var many := sim.units.size()
	await wait(0.4)
	ok("App verlassen: Gefecht steht", not v.running and v.hud.ice and sim.time == at)
	ok("Stand liegt auf dem Speicher", absf(Snapshot.peek().get("time", 0.0) - at) < 0.01)
	await tap(Vector2(400, 520))
	await wait(0.6)
	ok("Tippen: geht weiter", v.running and v.hud.pause_box == null and sim.time > at)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait(0.1)
	at = sim.time
	many = sim.units.size()
	main.queue_free()   # Android hat die App beendet, sie startet neu
	await wait(0.1)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	v = main.battle
	sim = v.sim
	ok("Neustart landet im selben Gefecht", not v.demo and v.hud.ice and absf(sim.time - at) < 0.01 and sim.units.size() == many and v.cam_pos.distance_to(look) < 5.0)
	await tap(btn(v.hud.pause_box, "Zum Menü"))
	await wait(0.2)
	ok("Menü mit eingefrorenem Gefecht", main.battle.demo and main.screen is Menu)
	await tap(btn(main.screen, "Gefecht fortsetzen"))
	await wait(0.3)
	v = main.battle
	sim = v.sim
	ok("Fortgesetzt", not v.demo and absf(sim.time - at) < 0.01 and v.cfg.map.id == "frost")
	await tap(Vector2(400, 520))
	await wait(0.5)
	ok("Läuft wieder", v.running and sim.time > at)
	print("Eroberung")
	for q in sim.points:
		if q.pos.distance_to(home) <= cp.pos.distance_to(home) + 1.0:
			cp = q
	sim.order_move(sim.warships(0), cp.pos, 0)
	v.speed = 2.0
	var t0 := sim.time
	while cp.owner != 0 and sim.time < t0 + 90.0:
		await wait(0.5)
	ok("Planet erobert nach %d s" % (sim.time - t0), cp.owner == 0 and sim.teams[0].sectors >= 1)
	sim.teams[0].rank = 5
	sim.teams[0].ore = 9000.0
	sim.teams[0].levels[5] = 6
	await tap(mid(v.hud.cards[9]))
	ok("Dreadnought ab Rang 5 baubar", sim.teams[0].queue.size() >= 1)
	print("Sieg")
	sim._damage(sim.teams[1].station, 1e6, 0, Vector2.ZERO)
	await wait(6.0)
	ok("Ergebnis sichtbar", v.over)
	var rec := App.record("frost", 0)
	ok("Sieg und Bestzeit eingetragen", rec.wins == 1 and rec.losses == 0 and rec.best > 0.0)
	App.records = {}
	App.settings.map = "helion"
	App._enter_tree()
	ok("Gespeichertes bleibt gleich", App.record("frost", 0).wins == 1 and absf(App.record("frost", 0).best - rec.best) < 0.01 and App.settings.map == "frost" and App.settings.level is int and App.settings.fleet == 2 and App.settings.faction == 0 and App.settings.foe == 2)
	await tap(btn(main.screen, "Nochmal"))
	await wait(0.3)
	ok("Nochmal startet neu", main.battle != null and main.battle.running and main.battle.cfg.map.id == "frost")
	await tap(mid(main.battle.hud.pause_btn))
	await tap(btn(main.battle.hud.pause_box, "Aufgeben"))
	await wait(0.3)
	ok("Aufgeben zählt als Niederlage", App.record("frost", 0).losses == 1)
	await tap(btn(main.screen, "Neue Wahl"))
	await wait(0.2)
	ok("Zurück zur Auswahl", main.screen is Menu and main.screen.page == "setup")
	await tap(btn(main.screen, "Zurück"))
	ok("Startbild", main.screen.page == "start")
	await tap(btn(main.screen, "Sofort starten"))
	await wait(0.2)
	ok("Sofort starten", main.battle != null and not main.battle.demo)
	var o0 := Performance.get_monitor(Performance.OBJECT_COUNT)
	for k in 6:
		main.show_menu()
		await wait(0.15)
		main.start_battle({"map": Catalog.MAPS[k], "level": 1})
		await wait(0.15)
	main.show_setup()
	await wait(0.3)
	var o1 := Performance.get_monitor(Performance.OBJECT_COUNT)
	ok("Kein Speicherleck (%d -> %d Objekte)" % [o0, o1], o1 < o0 + 400)
