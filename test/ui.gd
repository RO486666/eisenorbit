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

func btn(where: Node, text: String) -> Vector2:
	for n in where.find_children("*", "BaseButton", true, false):
		if n is UiButton and n.caption.begins_with(text) and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			return n.get_global_rect().get_center()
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
	await tap(btn(main.screen, "Schwarm"))
	await tap(btn(main.screen, "Eisengürtel"))
	await tap(btn(main.screen, "Groß"))
	await tap(btn(main.screen, "Knapp"))
	var c := Menu.make_config()
	ok("Auswahl übernommen", c.map.id == "eisen" and c.level == 0 and c.profile == 0 and c.fleets[0][2] == 4 and c.mods[1].ore == 500.0)
	await tap(btn(main.screen, "Gefecht starten"))
	await wait(0.4)
	var v := main.battle
	ok("Gefecht läuft", v != null and not v.demo and v.running)
	print("Gefecht")
	var sim := v.sim
	ok("Flotte dabei", sim.warships(0).size() + sim.teams[0].reserve.size() >= 10)
	var ore := sim.teams[0].ore
	await tap(mid(v.hud.cards[1]))
	ok("Korvette in Auftrag", sim.teams[0].queue.size() == 1 and sim.teams[0].ore < ore)
	touch(mid(v.hud.cards[1]), true)
	await wait(0.6)
	touch(mid(v.hud.cards[1]), false)
	await wait(0.15)
	ok("Langer Druck bricht ab", sim.teams[0].queue.is_empty())
	await tap(mid(v.hud.cards[7]))
	ok("Dreadnought gesperrt", sim.teams[0].queue.is_empty())
	await tap(mid(v.hud.up_btn))
	ok("Ausbau offen", v.hud.up_panel.visible)
	await tap(mid(v.hud.up_tiles[2]))
	ok("Bergbau läuft", sim.teams[0].up_left[2] > 0)
	await tap(mid(v.hud.up_btn))
	ok("Ausbau zu", not v.hud.up_panel.visible)
	await tap(mid(v.hud.chips[2]))
	ok("Kürzel wählt mittlere Schiffe", v.selected().size() == sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 1).size())
	var spot := Vector2(1450, sim.size.y * 0.5 + 260)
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
	await wait(0.1)
	var r := Rect2(sim.warships(0)[0].pos, Vector2.ZERO)
	for u in sim.warships(0):
		r = r.expand(u.pos)
	r = r.grow(40)
	await swipe(screen(v, r.position), screen(v, r.end), 0.45)
	ok("Rahmen wählt alles (%d)" % v.selected().size(), v.selected().size() >= 10)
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
	v.cam_pos = Vector2(1500, 1200)
	await wait(0.1)
	await tap(screen(v, Vector2(1500, 1150)))
	ok("Sprung ausgeführt", v.aiming == -1 and v.selected()[0].pos.distance_to(Vector2(1500, 1150)) < 500)
	cam = v.cam_pos
	await tap(v.hud.mini.get_global_rect().position + Vector2(170, 60))
	ok("Minikarte springt", v.cam_pos.distance_to(cam) > 500)
	await tap(mid(v.hud.pause_btn))
	ok("Pause", not v.running and v.hud.pause_box != null)
	await tap(btn(v.hud.pause_box, "Weiter"))
	ok("Weiter", v.running and v.hud.pause_box == null)
	print("Sieg")
	sim._damage(sim.teams[1].station, 1e6, 0, Vector2.ZERO)
	await wait(4.0)
	ok("Ergebnis sichtbar", v.over)
	var rec := App.record("eisen", 0)
	ok("Sieg und Bestzeit eingetragen", rec.wins == 1 and rec.losses == 0 and rec.best > 0.0)
	App.records = {}
	App.settings.map = "drift"
	App._enter_tree()
	ok("Gespeichertes bleibt gleich", App.record("eisen", 0).wins == 1 and absf(App.record("eisen", 0).best - rec.best) < 0.01 and App.settings.map == "eisen" and App.settings.level is int and App.settings.fleet == 2)
	await tap(btn(main.screen, "Nochmal"))
	await wait(0.3)
	ok("Nochmal startet neu", main.battle != null and main.battle.running and main.battle.cfg.map.id == "eisen")
	await tap(mid(main.battle.hud.pause_btn))
	await tap(btn(main.battle.hud.pause_box, "Aufgeben"))
	await wait(0.3)
	ok("Aufgeben zählt als Niederlage", App.record("eisen", 0).losses == 1)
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
