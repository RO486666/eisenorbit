extends Node
## Bedient das Spiel mit künstlichen Berührungen und prüft das Ergebnis.
##   xvfb-run godot --path . --resolution 1600x720 res://test/ui.tscn

var main: Main
var bad := 0
var slips := Slips.new()
var parts_open := 0   ## Ein Skriptfehler bricht einen Teil ab, dann bleibt er offen und zählt als Fehler


## Zählt Skriptfehler mit. Sonst rutschen Fehler durch, die nur ein Bild lang auftreten.
class Slips extends Logger:
	var n := 0
	func _log_error(_f: String, _file: String, _line: int, _code: String, _why: String, _note: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		n += 1 if kind == ERROR_TYPE_SCRIPT else 0


func _ready() -> void:
	OS.add_logger(slips)
	App.records = {}
	App.settings.tips = false
	App.settings.ground = false   # die Seiten mit Bodenkampf prüft test/boden_menue.gd
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _run()
	bad += parts_open
	ok("Keine Skriptfehler (%d)" % slips.n, slips.n == 0)
	print("ERGEBNIS: ", "alles in Ordnung" if bad == 0 else "%d Fehler" % bad)
	get_tree().quit(bad)

## Nur jedes zehnte Bild wird gezeichnet: Zeichenfehler fallen auf, aber der Test hängt nicht am Rechner.
func _process(_dt: float) -> void:
	RenderingServer.render_loop_enabled = Engine.get_process_frames() % 10 == 0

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
				return mid(n)
			nth -= 1
	print("  FEHLER Knopf fehlt: ", text)
	bad += 1
	return Vector2(-50, -50)

## Lage auf dem Bildschirm, die Anzeige kann vergrößert sein.
func rect(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)

func mid(c: Control) -> Vector2:
	return rect(c).get_center()

func screen(v: BattleView, w: Vector2) -> Vector2:
	return (w - v.cam_pos) * v.zoom + get_viewport().get_visible_rect().size * 0.5

## Ein Ort im Bild, an dem weder ein Schiff noch eine Leiste liegt.
func empty(v: BattleView) -> Vector2:
	var best := v.cam_pos
	var far := -1.0
	for x in range(300, int(v.get_viewport_rect().size.x) - 300, 40):
		for y in range(140, int(v.get_viewport_rect().size.y) - 180, 40):
			if v.hud.covers(Vector2(x, y)):
				continue
			var w := v.to_world(Vector2(x, y))
			var near := INF
			for u in v.sim.units:
				near = minf(near, u.pos.distance_to(w) - u.def.radius)
			if near > far:
				far = near
				best = w
	return best


## Die Einstellungen über dem Pausenfenster, im Gefecht und auf der Sternkarte.
func options(where: Node, get_menu: Callable) -> void:
	await tap(btn(where, "Optionen"))
	var m: Menu = get_menu.call()
	ok("Optionen offen", m != null and m.page == "set")
	for t in ["Grafik", "Ton", "Spiel"]:
		await tap(btn(m, t))
		ok("Optionen, Seite %s liegt frei" % t, clean(m.btns + m.sliders))
	var had: bool = App.settings.cheats
	await tap(btn(m, "Cheat-Menü"))
	ok("Schalter wirkt", App.settings.cheats != had)
	await tap(btn(m, "Zurück"))
	ok("Zurück zur Pause", get_menu.call() == null)
	if where is BattleView:
		ok("Cheat-Taste folgt", where.hud.cheat_btn.visible != had)
	App.settings.cheats = had
	Menu.set_tab = 0
	App.save_settings()
	if where is BattleView:
		where.hud.cheat_btn.visible = had
		where.hud._layout()


## Alles auf dem Bildschirm, nichts übereinander, alles groß genug für einen Daumen?
func clean(list: Array) -> bool:
	var rects := []
	var good := true
	for c: Control in list:
		if c.is_queued_for_deletion() or not c.is_visible_in_tree():
			continue
		var r := rect(c).grow(-1)
		var bump := rects.any(func(o: Array) -> bool: return o[1].intersects(r))
		if bump or not get_viewport().get_visible_rect().encloses(r):
			print("    stört: ", c.caption if c is UiButton else c.name, " ", r, " ", rects.filter(func(o: Array) -> bool: return o[1].intersects(r)))
			good = false
		rects.append([c.caption if c is UiButton else c.name, r])
	return good

## Alle Bedienelemente des Gefechts, die gleichzeitig zu sehen sind.
func parts(h: Hud) -> Array:
	return [h.res, h.rank_box, h.ship_btn, h.special_btn, h.up_btn, h.tower_btn, h.mini, h.pause_btn, h.speed_btn, h.whole_btn, h.board, h.cheat_btn, h.drop_sel, h.form_btn, h.job_btn, h.form_box, h.job_box, h.box_btn, h.rally_btn, h.auto_btn] \
		+ h.cards + h.tower_cards + h.up_tiles + h.specials + h.picks + h.chips + h.squads + h.gates + [h.gate_all, h.squad_new] + h.modules.shown_controls()

## Mehrere Mannschaften: Auswahl, Rangliste, Ausscheiden, Einfrieren
func _teams() -> void:
	parts_open += 1
	print("Mannschaften")
	await tap(btn(main.screen, "Singleplayer"))
	await tap(btn(main.screen, "Gefecht"))
	await tap(btn(main.screen, "Mannschaften"))
	await tap(btn(main.screen, "3"))
	ok("Drei Spieler, alle gegen alle", Menu.sides() == [0, 1, 2] and (main.screen as Menu)._field.home.size() == 3)
	await tap(btn(main.screen, "2 gegen 1"))
	ok("2 gegen 1", Menu.sides() == [0, 0, 1])
	await tap(btn(main.screen, "4"))
	await tap(btn(main.screen, "Du gegen 3"))
	var c := Menu.make_config()
	ok("Einer gegen drei: mehr Schiffe und Erz für dich", c.sides == [0, 1, 1, 1] and c.fleets[0][2] > c.fleets[1][2] and c.mods[0].ore > c.mods[1].ore and c.title.contains("1 gegen 3"))
	await tap(btn(main.screen, "Gegner A"))
	ok("Team einer KI umgestellt", Menu.sides() == [0, 1, 2, 2])
	await tap(btn(main.screen, "2 gegen 2"))
	await tap(btn(main.screen, "Normal", 2))   # Stufe der dritten KI
	c = Menu.make_config()
	ok("2 gegen 2, eigene Stufe je KI", c.sides == [0, 0, 1, 1] and c.levels == [1, 1, 2] and c.names.size() == 4)
	ok("Knöpfe überdecken sich nicht", clean((main.screen as Menu).btns))
	await tap(btn(main.screen, "Sonnensystem"))
	ok("Auf der anderen Seite auch nicht", clean((main.screen as Menu).btns) and (main.screen as Menu)._field.home.size() == 4)
	await tap(btn(main.screen, "Gefecht starten"))
	await wait(4.5)
	var v := main.battle
	var sim := v.sim
	ok("Vier Mannschaften, drei KIs", sim.teams.size() == 4 and v.ais.size() == 3 and v.ais[2].level == 2)
	ok("Verbündete sehen füreinander", sim.lit(0, sim.teams[1].station.pos) and not sim.lit(0, sim.teams[2].station.pos + sim.teams[2].front * 900.0))
	ok("Rangliste da und frei", v.hud.board.visible and clean(parts(v.hud)))
	await tap(rect(v.hud.board).position + Vector2(1.5 * v.hud.board.size.x / 4.0, 14) * v.hud.k)
	await wait(1.2)
	ok("Tipp auf die Farbe des Verbündeten zeigt seine Werft", v.cam_pos.distance_to(sim.teams[1].station.pos) < 900.0)
	v.freeze(true)
	main.show_menu()
	await wait(0.3)
	await tap(btn(main.screen, "Gefecht fortsetzen"))
	await wait(0.6)
	v = main.battle
	sim = v.sim
	v.hud._resume()
	ok("Eingefroren und zurück", sim.teams.size() == 4 and v.ais.size() == 3 and v.title(1) == c.names[1] or v.title(1).length() > 2)
	sim.destroy(sim.teams[2].station, 0)
	await wait(0.4)
	ok("Einer ist raus, es geht weiter", sim.winner < 0 and not sim.teams[2].alive and v.running and v.hud.msg.contains("geschlagen") and sim.warships(2).is_empty())
	sim.destroy(sim.teams[0].station, 3)
	await wait(0.4)
	ok("Eigene Werft weg: Verbündeter kämpft weiter", sim.winner < 0 and v.hud.pause_box != null and not v.running)
	await tap(btn(v.hud.pause_box, "Zuschauen"))
	await wait(0.4)
	ok("Zuschauen", v.running and v.hud.pause_box == null)
	await tap(mid(v.hud.cards[1]))
	ok("Ohne Werft wird nichts gebaut", sim.teams[0].queue.is_empty())
	sim.destroy(sim.teams[3].station, 1)
	await wait(6.0)
	ok("Gemeinsam gewonnen", v.over and sim.winner == 0 and App.total("wins") == 1)
	parts_open -= 1


## Testmenü, in einem frischen Gefecht
func _cheats() -> void:
	parts_open += 1
	print("Cheats")
	var v := main.battle
	var sim := v.sim
	await wait(3.0)
	await tap(mid(v.hud.cheat_btn))
	ok("Cheat-Menü offen", v.hud.cheats.visible)
	for key: String in ["erz", "bau", "limit", "schutz", "sicht", "ruhe", "Rang 5", "Werft voll ausgebaut", "Eigene Flotte rufen", "Gegner rufen", "Alle Planeten mir"]:
		await tap(mid(v.hud.cheats.tiles[key]))
	await wait(2.4)
	var ts := sim.teams[0]
	print("  %d Erz, Rang %d, Werft %d, Limit %d, Planeten %d, Schiffe %d gegen %d" % [ts.ore, ts.rank, ts.levels[0], ts.supply_max, ts.sectors, sim.warships(0).size(), sim.warships(1).size()])
	ok("Alles frei", ts.ore > 90000.0 and ts.rank == 5 and ts.levels[0] == Catalog.UPGRADES[0].max_level() and ts.supply_max == 999 and sim.points.all(func(q: ControlPoint) -> bool: return q.owner == 0))
	ok("Beide Flotten stehen da und alles ist zu sehen", sim.warships(0).size() > 30 and sim.warships(1).size() > 20 and sim.warships(1).filter(func(u: Unit) -> bool: return u.warp <= 0.0 and not u.shown()).size() < 4 and not v._fog.visible)
	await tap(mid(v.hud.cheats.tiles["Gegner im Bild weg"]))
	await wait(0.2)
	ok("Bild leergefegt", sim.warships(1).all(func(u: Unit) -> bool: return not v._view_rect.has_point(u.pos)))
	await tap(mid(v.hud.cheat_btn))
	await tap(mid(v.hud.cards[9]))
	await wait(0.4)
	ok("Dreadnought sofort fertig", ts.pool[9] >= 1)
	var won := App.total("wins")
	await tap(mid(v.hud.cheat_btn))
	await tap(mid(v.hud.cheats.tiles["Sofort gewinnen"]))
	await wait(5.5)
	ok("Gewonnen, zählt aber nicht", v.over and App.total("wins") == won)
	parts_open -= 1


## Verteidigung gegen den Schwarm: Menü, Wellen, gefressene Planeten, Einfrieren, Niederlage
func _siege() -> void:
	parts_open += 1
	print("Verteidigung")
	main.show_menu()
	await wait(0.4)
	await tap(btn(main.screen, "Singleplayer"))
	await tap(btn(main.screen, "Verteidigung"))
	var menu := main.screen as Menu
	ok("Seite Verteidigung liegt frei", menu.page == "defense" and clean(menu.btns))
	await tap(btn(menu, "Dominat"))
	await tap(btn(menu, "Schwer"))
	await tap(btn(menu, "Unendlich"))
	ok("Unendlich gewählt", App.settings.siege_waves == 3)
	await tap(btn(menu, "10"))
	await tap(btn(menu, "3 Min."))
	ok("Fraktion und Stufe gewählt", App.settings.faction == 1 and App.settings.siege == 2 and App.settings.siege_waves == 0 and App.settings.siege_prep == 0)
	await tap(btn(menu, "Zurück"))
	ok("Zurück zum Singleplayer", menu.page == "single")
	await tap(btn(menu, "Verteidigung"))
	await tap(btn(menu, "Verteidigung starten"))
	await wait(1.0)
	var v := main.battle
	var sim := v.sim
	var w := sim.swarm
	ok("Schwarm greift an, ich bin Dominat", w != null and w.level == 2 and w.wave == 0 and w.gates.size() > 0 and sim.teams[0].fleet.faction == Catalog.FACTIONS[1])
	ok("Anzeige liegt frei", clean(parts(v.hud)))
	ok("Eine Heimatwelt, höchstens zwei Planeten dazu", sim.points.size() <= 2 and sim.points.all(func(q: ControlPoint) -> bool: return q.owner == 0))
	ok("Jedes Schiff zählt 1, Limit 100", sim.teams[0].supply_max == 100 and sim.supply(0) == 14)
	sim.teams[0].ore = 20000.0
	await tap(btn(v.hud, "Anlagen"))
	ok("Neun Anlagen liegen frei", v.hud.tower_cards.size() == 9 and clean(parts(v.hud)))
	v.zoom = 0.35
	v.cam_pos = sim.teams[0].station.pos + sim.teams[0].front * 1500.0
	await wait(0.2)
	await tap(mid(v.hud.tower_cards[6]))
	ok("Ionenwall gewählt", v.placing == 6)
	var c := get_viewport().get_visible_rect().size * 0.5
	await swipe(c + Vector2(-60, -90), c + Vector2(60, 110))
	var posts := func() -> int: return sim.team_units[0].filter(func(u: Unit) -> bool: return u.def.duty == ShipDef.Duty.WALL).size()
	var had: int = posts.call()
	ok("Wall gezogen: mehrere Pfeiler, es geht gleich weiter", had >= 2 and v.placing == 6)
	await tap(mid(v.hud.tower_cards[7]))
	v.cam_pos = sim.system.suns[0][0]
	await wait(0.2)
	await tap(c)
	ok("Dyson-Segment entsteht an der Sonne", sim.team_units[0].any(func(u: Unit) -> bool: return u.def.duty == ShipDef.Duty.DYSON and u.seat == 0))
	await tap(mid(v.hud.tower_cards[0]))
	for side: float in [700.0, -700.0, 1300.0, -1300.0]:   # die Karte ist gewürfelt, irgendwo kann ein Fels liegen
		v.cam_pos = sim.teams[0].station.pos + sim.teams[0].front * 3000.0 + sim.teams[0].front.orthogonal() * side
		await wait(0.2)
		await tap(c)
		if sim.team_units[0].any(func(u: Unit) -> bool: return u.def.duty == ShipDef.Duty.GUN):
			break
	ok("Geschütz steht weit draußen", sim.team_units[0].any(func(u: Unit) -> bool: return u.def.duty == ShipDef.Duty.GUN and u.pos.distance_to(sim.teams[0].station.pos) > 2500.0))
	for u: Unit in sim.team_units[0]:
		if u.def.role == ShipDef.Role.TOWER:
			u.building = minf(u.building, 0.1)
			u.shield = u.shield_max
	for i in 12:   # langsamer Rechner: Das Gefecht läuft dann langsamer als die Uhr
		await wait(0.4)
		if (w as Siege).walls.size() >= had - 1:
			break
	ok("Der Wall steht (%d Pfeiler, %d Wälle)" % [had, (w as Siege).walls.size()], (w as Siege).walls.size() >= had - 1)
	await tap(mid(v.hud.tower_cards[8]))
	v.cam_pos = Siege.world(sim) + Vector2.from_angle(sim.system.front + 0.7) * 2700.0
	await wait(0.2)
	await tap(c)
	var post := func(u: Unit) -> bool: return u.def.duty == ShipDef.Duty.OUTPOST
	ok("Vorposten steht weit draußen", sim.team_units[0].any(post))
	await tap(mid(v.hud.tower_cards[8]))
	for u: Unit in sim.team_units[0].filter(post):
		u.building = 0.05
	await wait(0.8)
	var trade := (w as Siege).trade
	ok("Er hat seinen eigenen Handelsweg", trade.routes.size() == 2)
	for r: Dictionary in trade.routes.values():
		r.wait = 0.1
	await wait(1.2)
	ok("Händler sind unterwegs", trade.cargo.size() >= 4)
	var ore := sim.teams[0].ore
	for id: int in trade.cargo:
		sim._place(sim.by_id[id], sim.teams[0].station.pos + sim.teams[0].front.orthogonal() * 280.0, 0.0)
		sim.by_id[id].warp = 0.0
	await wait(0.8)
	ok("Sie laden Erz aus, die Wege wachsen", trade.gained > 0.0 and sim.teams[0].ore > ore and trade.routes.values().all(func(r: Dictionary) -> bool: return r.level == 1))
	print("Auto-Bau")
	ok("Statt Auto-Sprung steht hier Auto-Bau", v.hud.auto_btn.visible and not v.hud.rally_btn.visible and not v.hud.checks[0].visible)
	await tap(mid(v.hud.auto_btn))
	ok("Auto-Bau an, Haken erscheinen", sim.teams[0].foreman.on and App.settings.auto_build and v.hud.checks.all(func(b: UiButton) -> bool: return b.visible))
	for i in [0, 1, 2, 3, 4, 6, 7, 8]:
		await tap(mid(v.hud.checks[i]))
	ok("Nur noch Bergwerke erlaubt", sim.teams[0].foreman.skip.size() == 8 and v.placing < 0 and App.settings.auto_skip.size() == 8)
	await wait(4.5)
	var fresh: Array = sim.team_units[0].filter(func(u: Unit) -> bool: return u.building > 0.0)
	ok("Bergwerke entstehen von selbst (%d)" % fresh.size(), fresh.size() >= 2 and fresh.all(func(u: Unit) -> bool: return u.def.duty == ShipDef.Duty.DIG))
	await tap(mid(v.hud.checks[0]))
	ok("Haken wieder gesetzt", not sim.teams[0].foreman.skip.has("tower_flak"))
	await tap(mid(v.hud.auto_btn))
	ok("Auto-Bau aus", not sim.teams[0].foreman.on and not v.hud.checks[0].visible)
	App.settings.auto_skip = []
	sim.teams[0].foreman.skip.clear()
	print("Aufträge der Verteidigung")
	await tap(btn(v.hud, "Schiffe"))
	v.zoom = 0.22
	v.cam_pos = Siege.world(sim)
	v.select(sim.warships(0))
	await wait(0.3)
	await tap(mid(v.hud.job_btn))
	ok("Fünf Aufträge liegen frei", v.hud.missions.size() == 5 and v.hud.job_box.visible and clean(v.hud.missions))
	await tap(mid(v.hud.missions[0]))
	await tap(screen(v, Siege.world(sim)))
	var m := v.selected()[0].mission
	ok("Planet verteidigen", m != null and m.kind == Mission.Kind.PLANET and m.crew.size() == v.selected().size() and v.aiming < 0)
	await tap(mid(v.hud.job_btn))
	await tap(mid(v.hud.missions[1]))
	var spots := [Siege.world(sim) + sim.teams[0].front * 1300.0, Siege.world(sim) + sim.teams[0].front.rotated(1.6) * 1300.0]
	for p: Vector2 in spots:
		v.cam_pos = p
		await wait(0.2)
		await tap(screen(v, p))
	m = v.selected()[0].mission
	ok("Zwei Sektoren, es dürfen mehr werden", m != null and m.kind == Mission.Kind.SECTORS and m.areas.size() == 2 and v.aiming == BattleView.AIM_MISSION + Mission.Kind.SECTORS)
	await tap(screen(v, spots[1]))
	ok("Nochmal antippen nimmt ihn heraus", v.selected()[0].mission.areas.size() == 1)
	await tap(mid(v.hud.job_btn))
	await tap(mid(v.hud.missions[2]))
	m = v.selected()[0].mission
	ok("Eingreifen geht ohne Ziel", m != null and m.kind == Mission.Kind.REACT and v.aiming < 0 and v.hud._job() == Mission.Kind.REACT)
	var bug := sim._add(sim.teams[1].ships[1], 1, Siege.world(sim) - sim.teams[0].front * 900.0, 0.0)
	await wait(2.5)
	ok("Sie eilen dem Angreifer entgegen", not bug.alive or m.duty >= 0)
	v.select([] as Array[Unit])
	w.wait = 0.5
	v.speed = 2.0
	await wait(3.0)
	ok("Erste Welle ist da", w.wave == 1 and not sim.warships(1).is_empty() and w.wait > 30.0)
	(w as Siege).life = 0.5
	(w as Siege).warnings = 2
	v.cam_pos = Siege.world(sim)
	await wait(0.5)
	ok("Angefressene Heimatwelt wird angezeigt", (w as Siege).life > 0.5 and v._worlds[0].sick)
	await tap(mid(v.hud.cheat_btn))
	var n := sim.warships(1).size()
	await tap(mid(v.hud.cheats.tiles["Gegner rufen"]))
	await tap(mid(v.hud.cheat_btn))
	await wait(1.0)
	ok("Cheat ruft Tiere", sim.warships(1).size() > n)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait(0.2)
	var at := sim.time
	var left: float = sim.swarm.life
	main.queue_free()
	await wait(0.1)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	v = main.battle
	sim = v.sim
	ok("Neustart landet in der Verteidigung", sim.swarm is Siege and sim.swarm.wave == 1 and is_equal_approx(sim.swarm.life, left) and absf(sim.time - at) < 0.01)
	await wait(0.4)
	ok("Wall und Bauplätze sind noch da", (sim.swarm as Siege).walls.size() >= had - 1 and sim.teams[0].towers.size() == 9 and (sim.swarm as Siege).trade != null and sim.teams[0].foreman != null)
	await tap(Vector2(400, 520))
	await wait(0.4)
	await tap(mid(v.hud.film_btn))
	await wait(2.0)
	ok("Kinomodus läuft auch hier", v.cinema.on)
	await tap(mid(v.cinema._exit))
	sim.domes.fill(null)
	(sim.swarm as Siege).life = 0.00001
	for u in sim.warships(1).slice(0, 6):
		sim._place(u, Siege.world(sim), 0.0)
	await wait(7.0)
	ok("Heimatwelt leer gefressen: verloren", v.over)
	await tap(btn(main.screen, "Neue Wahl"))
	await wait(0.3)
	ok("Neue Wahl führt zur Verteidigung", main.screen is Menu and (main.screen as Menu).page == "defense")
	await tap(btn(main.screen, "Verteidigung starten"))
	await wait(0.5)
	sim = main.battle.sim
	v = main.battle
	sim.swarm.wave = sim.swarm.waves
	sim.swarm.wait = 0.1
	await wait(5.5)
	ok("Letzte Welle weg: gewonnen", v.over and App.record(Menu.siege_key(10, 0), 2).wins == 1)
	await tap(btn(main.screen, "Nochmal"))
	await wait(0.4)
	ok("Nochmal startet die Verteidigung neu", main.battle != null and main.battle.sim.swarm != null)
	App.settings.faction = 0
	parts_open -= 1


## Säuberung: Menü, Erkunden, Werft bauen und verlieren, Einfrieren, Sieg und Niederlage
func _purge() -> void:
	parts_open += 1
	print("Säuberung")
	main.show_menu()
	await wait(0.4)
	var menu := main.screen as Menu
	menu.open("purge")   # steht nicht mehr zur Wahl, eingefrorene Einsätze laufen aber weiter
	await wait(0.2)
	ok("Seite Säuberung liegt frei", menu.page == "purge" and clean(menu.btns))
	await tap(btn(menu, "Vael"))
	await tap(btn(menu, "Klein"))
	await tap(btn(menu, "Schwer"))
	ok("Fraktion, Größe und Stufe gewählt", App.settings.faction == 2 and App.settings.purge_size == 0 and App.settings.purge == 2)
	await tap(btn(menu, "Zurück"))
	menu.open("purge")
	await wait(0.2)
	await tap(btn(menu, "Einsatz starten"))
	await wait(2.5)
	var v := main.battle
	var sim := v.sim
	var p := sim.swarm as Purge
	ok("Ich komme mit dem Mutterschiff und kenne keinen Planeten", p != null and p.level == 2 and sim.teams[0].station == p.mother and sim.points.filter(func(c: ControlPoint) -> bool: return sim.fog.knows(sim, c.cell)).size() < 2)
	ok("Anzeige liegt frei", clean(parts(v.hud)))
	sim.teams[0].ore = 9000.0
	await tap(mid(v.hud.up_btn))
	await tap(mid(v.hud.up_tiles[0]))
	ok("Ohne Werft kein Ausbau", sim.teams[0].up_left[0] <= 0.0)
	await tap(mid(v.hud.special_btn))
	var crews := func() -> int: return sim.team_units[0].filter(func(u: Unit) -> bool: return u.def.id == "builder").size() + sim.teams[0].pool[-1]
	var had: int = crews.call()
	await tap(mid(v.hud.specials[0]))
	ok("Bauschiff in Auftrag", sim.teams[0].queue.size() > 0 or crews.call() > had)
	await tap(mid(v.hud.special_btn))
	var site: ControlPoint = sim.points.filter(func(c: ControlPoint) -> bool: return c.site)[0]
	for u in sim.team_units[1].duplicate():
		if u != sim.teams[1].station and u.pos.distance_to(site.pos) < 2500.0:
			sim.destroy(u, 0)
	site.owner = -1
	site.by = -1
	site.progress = 0.0
	sim.fog.reveal(sim)
	for u in sim.team_units[0]:
		if u.def.id == "builder":
			sim._place(u, Purge.yard(sim, site) + Vector2(0, 300), 0.0)
			u.goal = u.pos
	await wait(1.5)
	ok("Bauschiffe arbeiten an der alten Station", site.works > 0.0 and p.base == null)
	v.cam_pos = site.pos
	site.works = 0.999
	await wait(1.5)
	ok("Die Werft steht", p.base == site and sim.based(0) and sim.teams[0].station != p.mother)
	sim.teams[0].ore = 9000.0
	await tap(mid(v.hud.up_btn))
	await tap(mid(v.hud.up_tiles[0]))
	ok("Jetzt geht der Ausbau", sim.teams[0].up_left[0] > 0.0)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait(0.2)
	var at := sim.time
	main.queue_free()
	await wait(0.1)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	v = main.battle
	sim = v.sim
	p = sim.swarm as Purge
	ok("Neustart landet in der Säuberung", p != null and p.base != null and absf(sim.time - at) < 0.01)
	await tap(Vector2(400, 520))
	await wait(0.4)
	sim.destroy(sim.teams[0].station, 1)
	await wait(1.5)
	ok("Werft weg, Mutterschiff kämpft weiter", not v.over and p.base == null and not sim.based(0) and sim.teams[0].station == p.mother)
	await tap(mid(v.hud.film_btn))
	await wait(1.5)
	ok("Kinomodus läuft auch hier", v.cinema.on)
	await tap(mid(v.cinema._exit))
	sim.destroy(p.mother, 1)
	await wait(6.0)
	ok("Mutterschiff weg: verloren", v.over)
	await tap(btn(main.screen, "Neue Wahl"))
	await wait(0.3)
	ok("Neue Wahl führt zur Säuberung", main.screen is Menu and (main.screen as Menu).page == "purge")
	await tap(btn(main.screen, "Einsatz starten"))
	await wait(0.5)
	v = main.battle
	sim = v.sim
	p = sim.swarm as Purge
	sim.fog.reveal(sim)
	sim.destroy(sim.teams[1].station, 0)
	await wait(1.5)
	ok("Brutplanet leer, er ist jetzt ein Planet wie andere", p.dead_heart and sim.cells[p.heart] != null and not v.over)
	for u in sim.team_units[1].duplicate():
		sim.destroy(u, 0)
	for c in sim.points:
		if c.owner == 1:
			c.owner = 0
			c.by = 0
			c.progress = 1.0
	await wait(7.0)
	ok("Alles sauber: gewonnen", v.over and App.record(Menu.purge_key(0), 2).get("wins", 0) == 1)
	await tap(btn(main.screen, "Nochmal"))
	await wait(0.4)
	ok("Nochmal startet eine neue Säuberung", main.battle != null and main.battle.sim.swarm is Purge)
	App.settings.faction = 0
	parts_open -= 1


func _until_clash(g: Galaxy) -> void:
	for i in 5000:
		if not g.clash.is_empty():
			return
		g.step(0.2)
	ok("Schlacht kommt zustande", false)


## Galaxis: Sternkarte, Ausbau, Flotten, Schlachten, Fraktionen
func _galaxy() -> void:
	parts_open += 1
	print("Galaxis")
	Galaxy.clear()
	main.show_menu()
	await wait(0.4)
	await tap(btn(main.screen, "Singleplayer"))
	await tap(btn(main.screen, "Galaxis"))
	var menu := main.screen as Menu
	ok("Seite Galaxis liegt frei", menu.page == "galaxy" and clean(menu.btns))
	await tap(btn(menu, "Dominat"))
	await tap(btn(menu, "Leicht"))
	await tap(btn(menu, "Galaxis starten"))
	await wait(0.6)
	var v := main.screen as GalaxyView
	ok("Neue Galaxis mit meiner Fraktion und Stufe", v != null and v.g.kinds[0] == 1 and v.g.level == 0 and FileAccess.file_exists(Galaxy.FILE))
	main.show_galaxy(Galaxy.make(0, 1, 3))   # ab hier immer dieselbe
	await wait(0.6)
	v = main.screen as GalaxyView
	var g := v.g
	var home := v.world
	ok("Meine Heimat ist gewählt", home != null and home.home == 0)
	ok("Sternkarte liegt frei", clean(v.btns))
	var day := g.day
	await wait(0.5)
	ok("Die Zeit läuft", g.day > day)
	await tap(mid(v.btns[3]))
	day = g.day
	await wait(0.3)
	ok("Pause hält sie an", not v.run and g.day == day)
	g.ore[0] = 60000.0
	await tap(mid(v.cards[3]))
	ok("Handelshafen im Bau", home.job == Galaxy.Build.PORT)
	await tap(mid(v.cards[4]))
	ok("Zwei Anlagen zugleich gehen nicht", home.job == Galaxy.Build.PORT and home.levels[4] == 0)
	await tap(btn(v, "Schiffe"))
	ok("Schiffskarten liegen frei", v.cards.size() == 7 and clean(v.btns))
	await tap(mid(v.cards[2]))
	await tap(mid(v.cards[2]))
	ok("Zwei Fregatten bestellt", home.yard.count(2) == 2)
	touch(mid(v.cards[2]), true)
	await wait(0.6)
	touch(mid(v.cards[2]), false)
	await wait(0.1)
	ok("Langer Druck nimmt eine zurück", home.yard.count(2) == 1)
	await tap(mid(v.cards[6]))
	ok("Bastion braucht eine größere Werft", home.yard.count(6) == 0)
	await tap(btn(v, "Großschiffe"))
	ok("Großschiffe liegen frei", v.cards.size() == 6 and clean(v.btns))
	await tap(btn(v, "Flotte"))
	var had := home.ships[0]
	await tap(mid(v.cards[0]))
	ok("Ein Schiff bleibt hier", v.take[0] == had - 1)
	await tap(btn(v, "Flotte schicken"))
	ok("Ziel wird gesucht", v.aim)
	var near: Galaxy.World = g.worlds.filter(func(w: Galaxy.World) -> bool: return w.owner == 0 and w != home)[0]
	v.cam = near.pos + Vector2(0, 60)
	v._keep()
	await tap(v.to_screen(near.pos))
	ok("Flotte unterwegs, einer blieb da", g.trips.any(func(t: Galaxy.Trip) -> bool: return t.owner == 0 and t.path[-1] == near.id) and home.ships[0] == 1 and not v.aim)
	await tap(mid(v.btns[4]))
	ok("Schneller, und die Zeit läuft wieder", v.speed == 1 and v.run)
	await wait(1.2)
	await tap(mid(v.btns[3]))
	var trip: Galaxy.Trip = g.trips.filter(func(t: Galaxy.Trip) -> bool: return t.owner == 0)[0]
	v.cam = g.spot(trip) + Vector2(0, 60)
	v._keep()
	await tap(v.to_screen(g.spot(trip)))
	ok("Flotte auf der Karte gewählt", v.trip == trip and clean(v.btns))
	await tap(btn(v, "Umkehren"))
	ok("Sie kehrt um", trip.path[-1] == home.id)
	var cam := v.cam
	await swipe(Vector2(900, 330), Vector2(700, 300))
	ok("Schieben verschiebt die Karte", v.cam.x > cam.x + 50.0)
	var z := v.zoom
	touch(Vector2(700, 300), true, 0)
	touch(Vector2(800, 300), true, 1)
	await wait(0.05)
	for i in 6:
		drag(Vector2(700 - i * 15, 300), Vector2(685 - i * 15, 300), 0)
		drag(Vector2(800 + i * 15, 300), Vector2(815 + i * 15, 300), 1)
		await wait(0.03)
	touch(Vector2(610, 300), false, 0)
	touch(Vector2(890, 300), false, 1)
	await wait(0.1)
	ok("Zwei Finger vergrößern", v.zoom > z * 1.2)
	v.zoom = 0.7
	for i in 300:
		if g.trips.any(func(t: Galaxy.Trip) -> bool: return t.owner == 0):
			g.step(0.5)
	var prey: Galaxy.World = g.worlds.filter(func(w: Galaxy.World) -> bool: return w.owner == Galaxy.FREE and not v.near_fleets(w).is_empty())[0]
	home.ships = Galaxy._array([6, 6, 8, 2, 4])
	v.go(prey.pos)
	await wait(1.6)
	await tap(v.to_screen(prey.pos))
	ok("Fremdes System zeigt, wer angreifen kann", v.world == prey and v.cards.size() > 0 and clean(v.btns))
	var pick := v.near_fleets(prey).find_custom(func(e: Array) -> bool: return e[0] == home)
	await tap(mid(v.cards[maxi(0, pick)]))
	ok("Angriff läuft", g.trips.any(func(t: Galaxy.Trip) -> bool: return t.owner == 0 and t.path[-1] == prey.id))
	_until_clash(g)
	await wait(0.4)
	ok("Schlacht wird gemeldet", v.box != null and clean(v.box.btns))
	await tap(btn(v.box, "Ausrechnen"))
	await wait(0.3)
	ok("Ausgerechnet: Das System gehört mir", prey.owner == 0 and v.box == null and g.clash.is_empty())
	# Jetzt selbst kämpfen
	prey = g.worlds.filter(func(w: Galaxy.World) -> bool: return w.owner == Galaxy.FREE and not v.near_fleets(w).is_empty())[0]
	home.ships = Galaxy._array([4, 5, 6, 1, 2])
	var t2 := g.send(home, home.ships.duplicate(), prey.id)
	if t2 == null:
		var via: Galaxy.World = v.near_fleets(prey)[0][0]
		via.ships = home.ships.duplicate()
		t2 = g.send(via, via.ships.duplicate(), prey.id)
	_until_clash(g)
	await wait(0.4)
	await tap(btn(v.box, "Selbst kämpfen"))
	await wait(1.0)
	var b := main.battle
	ok("Gefecht mit meiner Flotte", b != null and b.cfg.has("galaxy") and b.sim.warships(0).size() + b.sim.teams[0].waiting() > 10)
	await wait(3.5)
	await tap(mid(b.hud.pause_btn))
	await tap(btn(b.hud.pause_box, "Zum Menü"))
	await wait(0.3)
	await tap(btn(main.screen, "Singleplayer"))
	await tap(btn(main.screen, "Galaxis"))
	await tap(btn(main.screen, "Fortsetzen"))
	await wait(0.5)
	b = main.battle
	ok("Fortsetzen führt zurück in die Schlacht", b != null and b.cfg.has("galaxy") and b.sim.time > 2.0)
	await tap(Vector2(400, 520))
	b.sim.destroy(b.sim.teams[1].station, 0)
	await wait(7.0)
	ok("Sieg, zurück zur Sternkarte", main.screen is CanvasLayer)
	await tap(btn(main.screen, "Zur Sternkarte"))
	await wait(0.5)
	v = main.screen as GalaxyView
	g = v.g
	prey = g.worlds[prey.id]
	ok("Das System gehört mir, die Flotte steht dort", prey.owner == 0 and Galaxy.count(prey.ships) > 5 and g.clash.is_empty())
	# Seiten
	await tap(btn(v, "Forschung"))
	ok("Forschung liegt frei", v.page == "tech" and clean(v.btns))
	home = g.worlds[home.id]
	home.levels[4] = 1
	g.ore[0] = 9000.0
	await tap(mid(v.btns[-4]))
	ok("Waffentechnik wird erforscht", g.study[0] == 0)
	await tap(btn(v, "Schließen"))
	g.met = PackedInt32Array([1, 1, 1, 1])
	g.likes[1] = 30.0
	g.offers = [[2, Galaxy.Pact.TRADE, g.day + 20.0, 0.0]]
	await tap(btn(v, "Fraktionen"))
	ok("Fraktionen liegen frei", v.page == "pact" and clean(v.btns))
	await tap(btn(v, "Handelsvertrag annehmen"))
	ok("Angebot angenommen", g.pact(0, 2) == Galaxy.Pact.TRADE)
	await tap(btn(v, "Handel"))
	ok("Handel mit der ersten Fraktion", g.pact(0, 1) == Galaxy.Pact.TRADE)
	await tap(btn(v, "Krieg"))
	await wait(0.1)
	await tap(btn(v.box, "Krieg erklären"))
	ok("Krieg erklärt", g.pact(0, 1) == Galaxy.Pact.WAR and v.box == null)
	await tap(btn(v, "Schließen"))
	# App weg: Es geht auf der Sternkarte weiter.
	var at := g.day
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait(0.1)
	main.queue_free()
	await wait(0.1)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.4)
	v = main.screen as GalaxyView
	ok("Neustart landet auf der Sternkarte", v != null and v.g.day >= at and v.g.pact(0, 1) == Galaxy.Pact.WAR)
	# Der Schwarm greift an, ich verteidige selbst.
	g = v.g
	v.run = false
	home = g.worlds.filter(func(w: Galaxy.World) -> bool: return w.home == 0)[0]
	var nest: Galaxy.World = g.worlds[home.lanes[0]]
	nest.owner = Galaxy.SWARM
	nest.brood = 6000.0
	g._map.clear()
	g.send(nest, PackedInt32Array(), home.id, 5000.0)
	_until_clash(g)
	await wait(0.4)
	await tap(btn(v.box, "Selbst kämpfen"))
	await wait(1.0)
	b = main.battle
	ok("Verteidigung der Heimatwelt gegen den Schwarm", b.sim.swarm is Siege and b.sim.swarm.waves < 9)
	await tap(mid(b.hud.pause_btn))
	await tap(btn(b.hud.pause_box, "Aufgeben"))
	await wait(0.4)
	await tap(btn(main.screen, "Zur Sternkarte"))
	await wait(0.4)
	v = main.screen as GalaxyView
	g = v.g
	ok("Aufgegeben: Die Heimat ist verloren", g.worlds[home.id].owner == Galaxy.SWARM)
	# Säuberung
	nest = g.worlds[home.id]
	var base: Galaxy.World = g.worlds.filter(func(w: Galaxy.World) -> bool: return w.owner == 0 and not g.way(0, w.id, nest.id).is_empty())[0]
	base.ships = Galaxy._array([4, 4, 4])
	g.trips.clear()   # sonst kommt der Schwarm mir zuvor
	for w in g.worlds:
		w.brood = minf(w.brood, 200.0)
	g.send(base, base.ships.duplicate(), nest.id)
	for i in 5000:   # Solange hält der Rest der Galaxis still.
		if not g.clash.is_empty():
			break
		for t in g.trips.filter(func(t: Galaxy.Trip) -> bool: return t.owner != 0):
			g.trips.erase(t)
		g.step(0.2)
	await wait(0.4)
	await tap(btn(v.box, "Selbst kämpfen"))
	await wait(1.0)
	b = main.battle
	ok("Säuberung mit Mutterschiff und Flotte im Hyperraum", b.sim.swarm is Purge and b.sim.teams[0].waiting() >= 12)
	b._finish(1)
	await wait(0.4)
	await tap(btn(main.screen, "Zur Sternkarte"))
	await wait(0.4)
	v = main.screen as GalaxyView
	g = v.g
	ok("Heimat zurück", g.worlds[home.id].owner == 0 and Galaxy.count(g.worlds[home.id].ships) >= 12)
	for w in g.worlds.slice(0, 40):
		if w.owner != 0:
			w.owner = 0
	g._judge()
	await wait(0.3)
	ok("Dreißig Systeme: gewonnen", v.box != null and g.won == 1)
	await tap(btn(v.box, "Weiterspielen"))
	ok("Weiterspielen geht", v.box == null and v.run)
	await tap(mid(v.btns[0]))
	await options(v, func() -> Menu: return v.options)
	ok("Sternkarte steht weiter", v.box != null and v.box.visible and not v.run)
	await tap(btn(v.box, "Zum Menü"))
	await wait(0.3)
	ok("Zurück im Menü", main.screen is Menu and not App.settings.galaxy_open)
	App.settings.faction = 0
	parts_open -= 1
	await _galaxy_cheats()


## Testmenü der Sternkarte
func _galaxy_cheats() -> void:
	var g := Galaxy.make(0, 1, 3)
	main.show_galaxy(g)
	await wait(0.6)
	var v := main.screen as GalaxyView
	var home := v.world
	var star := v.btns.find_custom(func(b: UiButton) -> bool: return b.accent == Kit.GOLD)
	await tap(mid(v.btns[star]))
	ok("Cheats liegen frei", v.page == "cheat" and clean(v.btns))
	for s: String in ["Erz ohne Ende", "Sofort fertig", "Alles sehen", "Alles erforscht", "Große Flotte hierher"]:
		await tap(btn(v, s))
	ok("Regeln gelten", g.cheated and g.ore[0] > 900000.0 and g.cheats.size() == 3 and g.techs[0][2] == Galaxy.TECH_TOP and g.worlds.all(func(w: Galaxy.World) -> bool: return w.seen))
	ok("Große Flotte steht bei mir", Galaxy.count(home.ships) > 100)
	await tap(btn(v, g.title_of(1) + ": Krieg"))
	ok("Krieg auf Knopfdruck", g.pact(0, 1) == Galaxy.Pact.WAR)
	await tap(btn(v, g.title_of(1) + ": Handel"))
	ok("Handel auf Knopfdruck", g.pact(0, 1) == Galaxy.Pact.TRADE)
	await tap(btn(v, "Schließen"))
	await tap(mid(v.cards[3]))
	await wait(0.3)
	ok("Anlage sofort fertig", home.levels[3] == 1 and home.job < 0)
	await tap(btn(v, "Schiffe"))
	var had := home.ships[2]
	await tap(mid(v.cards[2]))
	await wait(0.3)
	ok("Schiff sofort fertig", home.ships[2] == had + 1 and home.yard.is_empty())
	var prey: Galaxy.World = g.worlds.filter(func(w: Galaxy.World) -> bool: return w.owner == Galaxy.SWARM)[0]
	v.select(prey)
	await tap(mid(v.btns[5]))
	await tap(btn(v, prey.title + " gehört mir"))
	ok("System gehört mir", prey.owner == 0 and prey.brood == 0.0)
	await tap(btn(v, "Zeitraffer"))
	await tap(btn(v, "Schließen"))
	var day := g.day
	await wait(0.4)
	ok("Zeitraffer läuft", g.day - day > 8.0 or not g.clash.is_empty())
	var d := Galaxy.unpack(g.pack())
	ok("Cheats stehen im Spielstand", d.cheated and d.cheats.size() == 3)
	v.rush = false
	g.done()
	g.trips.clear()
	if v.box != null:
		v._close()
	v._asked = false
	prey = g.worlds.filter(func(w: Galaxy.World) -> bool: return w.owner == Galaxy.FREE and not g.way(0, home.id, w.id).is_empty())[0]
	g.send(home, home.ships.duplicate(), prey.id)
	for i in 5000:   # Nur diese Flotte fliegt.
		if not g.clash.is_empty():
			break
		for t in g.trips.filter(func(t: Galaxy.Trip) -> bool: return t.owner != 0):
			g.trips.erase(t)
		g.step(0.2)
	prey = g.worlds[g.clash.world]
	await wait(0.4)
	ok("Schlachtmeldung mit vier Knöpfen liegt frei", clean(v.box.btns) and v.box.btns.size() == 4)
	await tap(btn(v.box, "Sofort gewinnen"))
	await wait(0.2)
	ok("Schlacht sofort gewonnen", prey.owner == 0 and v.box == null)


## Module über den gewählten Schiffen, in einem frischen Gefecht
func _modules() -> void:
	parts_open += 1
	print("Module")
	var v := main.battle
	var sim := v.sim
	var ts := sim.teams[0]
	var pan := v.hud.modules
	ts.cheats["schutz"] = true
	ts.cheats["ruhe"] = true
	for n in [0, 1, 2, 4, 7, 8, 9]:
		var u := sim._add(ts.ships[n], 0, ts.station.pos + Vector2(420 + n * 40, -260 + n * 70), 0.0)
		u.goal = u.pos
	await wait(0.4)
	v.select([] as Array[Unit])
	await wait(0.2)
	ok("Ohne Auswahl keine Module", not pan.visible)
	v.select(sim.warships(0))
	await wait(0.2)
	var tile := func(kind: ModuleDef.Kind) -> UiButton:
		for i in pan.rows.size():
			if pan.rows[i].m.kind == kind:
				return pan.tiles[i]
		return null
	ok("Alle Module der Auswahl da: %d" % pan.rows.size(), pan.visible and pan.rows.size() == 12)
	ok("Kacheln liegen frei", clean(parts(v.hud)))
	var kinds := v.hud.pick_defs.size()
	var sorts := {}
	for u in sim.warships(0):
		sorts[u.def] = true
	ok("Leiste zeigt die gewählten Sorten", v.hud.picks.filter(func(b: UiButton) -> bool: return b.visible).size() == kinds and kinds == sorts.size() and kinds >= 7 and not v.hud.cards[0].visible)
	await tap(mid(v.hud.picks[1]))
	ok("Tipp behält nur diese Sorte", v.hud.pick_defs.size() == 1 and v.selected().all(func(u: Unit) -> bool: return u.def == v.hud.pick_defs[0]))
	v.select(sim.warships(0))
	await wait(0.2)
	touch(mid(v.hud.picks[0]), true)
	await wait(0.6)
	touch(mid(v.hud.picks[0]), false)
	await wait(0.2)
	ok("Lange drücken nimmt die Sorte heraus", v.selected().size() < sim.warships(0).size() and v.hud.pick_defs.size() == kinds - 1)
	v.select(sim.warships(0))
	await wait(0.2)
	var fighters := sim.warships(0).filter(func(u: Unit) -> bool: return u.def.wing != null)
	var out := func() -> int: return fighters.reduce(func(n: int, u: Unit) -> int: return n + u.wing_n, 0)
	ok("Jäger warten im Hangar", out.call() == 0)
	await tap(mid(tile.call(ModuleDef.Kind.HANGAR)))
	await wait(2.5)
	ok("Jäger sind gestartet: %d" % out.call(), out.call() > 8)
	await tap(mid(tile.call(ModuleDef.Kind.HANGAR)))
	await wait(4.0)
	ok("Zurückgerufen: %d noch draußen" % out.call(), out.call() < 6)
	await tap(mid(tile.call(ModuleDef.Kind.SHIELD)))
	ok("Schildschub läuft oder lädt", pan.rows.any(func(r: ModulePanel.Row) -> bool: return r.m.kind == ModuleDef.Kind.SHIELD and r.ready < r.units.size()))
	var probe: UiButton = tile.call(ModuleDef.Kind.PROBE)
	await tap(mid(probe))
	ok("Sonde wartet auf den Ort", v.aiming == BattleView.AIM_MODULE and not v.selected().is_empty())
	await tap(mid(tile.call(ModuleDef.Kind.PROBE)))
	ok("Zweiter Tipp bricht ab", v.aiming == -1 and sim.probes.is_empty())
	await tap(mid(tile.call(ModuleDef.Kind.PROBE)))
	await tap(Vector2(760, 300))
	ok("Sonde fliegt", v.aiming == -1 and sim.probes.size() == 1 and not v.selected().is_empty())
	v.select(sim.warships(0).filter(func(u: Unit) -> bool: return u.def.id == "dreadnought"))
	v.glide(v.selected()[0].pos, 0.4)
	await wait(1.2)
	var dn := v.selected()[0]
	var was := dn.pos
	var to := Vector2.ZERO   # ein freier Platz im Bild, jede Karte ist anders
	for k in 40:
		var p := Vector2(520 + (k % 8) * 90, 150 + (k / 8) * 80)
		if to == Vector2.ZERO and sim.warp_problem(0, v.to_world(p), dn.def.radius + 60.0) == "" and v.to_world(p).distance_to(was) > 500.0:
			to = p
	await swipe(mid(tile.call(ModuleDef.Kind.JUMP)), to + Vector2(0, v.input.lift), 0.1)
	await wait(0.2)
	ok("Sprung auf den Ort gezogen", dn.pos.distance_to(was) > 300.0 or dn.warp > 0.0)
	await wait(1.5)
	var strike: UiButton = tile.call(ModuleDef.Kind.STRIKE)
	await swipe(mid(strike), Vector2(900, 200), 0.1)
	ok("Orbitalschlag unterwegs", sim.strikes.size() >= 3 and v.aiming == -1)
	v.select(sim.warships(0).filter(func(u: Unit) -> bool: return u.def.id == "battleship"))
	await wait(0.2)
	var hold: UiButton = tile.call(ModuleDef.Kind.BARRAGE)
	touch(mid(hold), true)
	await wait(0.8)
	touch(mid(hold), false)
	await wait(0.2)
	ok("Lange drücken: nur auf Knopfdruck", ts.manual.has("broadside"))
	ok("Schalter gemerkt", App.settings.manual.size() == 1)
	App.settings.manual = []
	ts.manual.clear()
	await tap(mid(v.hud.drop_sel))
	ok("Abwählen räumt die Leiste weg", not pan.visible)
	parts_open -= 1


func _run() -> void:
	parts_open += 1
	await wait(0.6)
	if OS.get_cmdline_user_args().has("modules"):
		main.start_battle(Menu.make_config())
		await wait(4.0)
		await _modules()
		parts_open -= 1
		return
	if OS.get_cmdline_user_args().has("cheats"):   # nur dieser Teil
		main.start_battle(Menu.make_config())
		await _cheats()
		parts_open -= 1
		return
	if OS.get_cmdline_user_args().has("purge"):
		await _purge()
		parts_open -= 1
		return
	if OS.get_cmdline_user_args().has("galaxy"):
		await _galaxy()
		parts_open -= 1
		return
	if OS.get_cmdline_user_args().has("siege"):
		await _siege()
		parts_open -= 1
		return
	if OS.get_cmdline_user_args().has("teams"):
		await _teams()
		parts_open -= 1
		return
	print("Menü")
	await tap(btn(main.screen, "Einstellungen"))
	ok("Einstellungen liegen frei", clean((main.screen as Menu).btns))
	var tall := rect((main.screen as Menu).btns[0]).size.y
	await tap(btn(main.screen, "Große Anzeige"))
	ok("Große Anzeige aus: kleinere Knöpfe", not App.settings.big and (App.hud_scale() == 1.0 and rect((main.screen as Menu).btns[0]).size.y <= tall))
	await tap(btn(main.screen, "Große Anzeige"))
	await tap(btn(main.screen, "Niedrig"))
	ok("Grafik niedrig", App.settings.quality == 1 and App.lite == 2)
	await tap(btn(main.screen, "30"))
	ok("30 Bilder", Engine.max_fps == 30)
	await tap(btn(main.screen, "60"))
	await tap(btn(main.screen, "Auto"))
	ok("Grafik wieder Auto", App.lite == 0 and Engine.max_fps == 60)
	await tap(btn(main.screen, "Ton"))
	ok("Seite Ton liegt frei", clean((main.screen as Menu).btns + (main.screen as Menu).sliders))
	var sl: UiSlider = (main.screen as Menu).sliders[0]
	var tr := sl.track()
	await tap(sl.get_global_transform_with_canvas() * Vector2(tr.position.x + tr.size.x * 0.4, tr.get_center().y))
	ok("Regler Musik auf 40 (%d)" % roundi(App.settings.vol_music * 100), is_equal_approx(App.settings.vol_music, 0.4) and Sfx._songs["menu"].volume_db < Sfx.SONGS["menu"] - 5.0)
	await tap(sl.get_global_transform_with_canvas() * Vector2(tr.position.x + tr.size.x * 0.8, tr.get_center().y))
	ok("und zurück auf 80", is_equal_approx(App.settings.vol_music, 0.8) and absf(Sfx._songs["menu"].volume_db - Sfx.SONGS["menu"]) < 0.1)
	await tap(btn(main.screen, "Spiel"))
	ok("Seite Spiel liegt frei", clean((main.screen as Menu).btns))
	await tap(btn(main.screen, "Grafik"))
	await tap(btn(main.screen, "Zurück"))
	await tap(btn(main.screen, "Singleplayer"))
	await tap(btn(main.screen, "Gefecht"))
	ok("Knöpfe der Systemwahl liegen frei", clean((main.screen as Menu).btns))
	await tap(btn(main.screen, "Mannschaften"))
	for k in ["Normal", "Schwer", "Extrem"]:   # schaltet reihum
		await tap(btn(main.screen, k))
	await tap(btn(main.screen, "Vael"))
	await tap(btn(main.screen, "Zufall"))
	await tap(btn(main.screen, "Union", 1))
	await tap(btn(main.screen, "Sonnensystem"))
	await tap(btn(main.screen, "Vorherrschaft"))
	ok("Fraktionen und Siegart gewählt", Menu.make_config().factions == [2, 1] and Menu.make_config().domination)
	await tap(btn(main.screen, "Zerstörung"))
	await tap(btn(main.screen, "Mannschaften"))
	await tap(btn(main.screen, "Union"))
	await tap(btn(main.screen, "Sonnensystem"))
	await tap(btn(main.screen, "Borealis"))
	await tap(btn(main.screen, "Groß"))
	await tap(btn(main.screen, "Knapp"))
	var c := Menu.make_config()
	ok("Auswahl übernommen", c.map.id == "frost" and c.level == 0 and c.factions == [0, 1] and not c.domination and c.fleets[0][2] == Menu.FLEETS[2][1][2] and c.mods[1].ore == Menu.ORES[0][1])
	var shown := Menu.dice
	await tap(btn(main.screen, "Neu würfeln"))
	ok("Neu gewürfelt", Menu.dice != shown and (main.screen as Menu)._field.layout == Menu.dice)
	# Jeder Wurf stellt Planeten und Brocken anders hin. Fester Wurf, damit ein Fehler wiederkommt: -- wurf=12
	Menu.dice = 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("wurf="):
			Menu.dice = int(a.trim_prefix("wurf="))
	print("  Wurf ", Menu.dice)
	(main.screen as Menu)._build()
	shown = Menu.dice
	await tap(btn(main.screen, "Gefecht starten"))
	await wait(0.4)
	var v := main.battle
	ok("Vorschau zeigt das echte System", v.sim.layout == shown)
	ok("Gefecht läuft", v != null and v.running)
	print("Gefecht")
	var sim := v.sim
	ok("Flotte dabei", sim.warships(0).size() + sim.teams[0].waiting() >= 8)
	ok("Flotte ist noch im Hyperraum", sim.warships(0).any(func(u: Unit) -> bool: return u.warp > 0.0))
	await wait(4.0)
	for i in 16:   # langsamer Rechner: Das Gefecht läuft dann langsamer als die Uhr
		if sim.warships(0).any(func(u: Unit) -> bool: return u.warp > 0.0):
			await wait(0.5)
	ok("Flotte eingesprungen", sim.warships(0).all(func(u: Unit) -> bool: return u.warp <= 0.0))
	print("Einspringen")
	var home := sim.teams[0].station.pos
	var pool := sim.teams[0].pool
	var frig := pool[2]
	ok("Verstärkung wartet im Hyperraum (%d)" % sim.teams[0].waiting(), frig >= 2 and v.hud.gates[2].is_visible_in_tree() and not sim.teams[0].auto)
	v.zoom = 0.6
	v.cam_pos = home + Vector2(700, 0)
	await wait(0.2)
	var goal := home + Vector2(780, -330)
	while sim.warp_problem(0, goal, 40.0) != "" and goal.y < home.y + 400:
		goal.y += 40
	var mine := func() -> int: return sim.warships(0).size()
	var many0: int = mine.call()
	await swipe(mid(v.hud.gates[2]), screen(v, goal) + Vector2(0, v.input.lift), 0.35)
	var fresh := sim.units.back() as Unit
	ok("Fregatte aufs Feld gezogen (%d daneben, %d neu, %d weniger im Vorrat, Sprung %.1f)" % [fresh.goal.distance_to(goal), mine.call() - many0, frig - sim.teams[0].pool[2], fresh.warp], mine.call() == many0 + 1 and sim.teams[0].pool[2] == frig - 1 and fresh.goal.distance_to(goal) < 45.0 and fresh.warp > 0.0)
	await swipe(mid(v.hud.gates[2]), screen(v, home + Vector2(60, 0)), 0.35)
	ok("Auf der Werft geht es nicht", sim.teams[0].pool[2] == frig - 1 and v.hud.msg.contains("Werft"))
	await wait(1.2)
	ok("Schiff ist da", fresh.warp <= 0.0 and fresh.alive)
	await tap(mid(v.hud.gates[2]))
	ok("Antippen wählt das Schiff", v.warping.size() == 1 and v.warping[0] == 2)
	goal += Vector2(-60, 150)
	while sim.warp_problem(0, goal, 40.0) != "" and goal.y < home.y + 500:   # jede Karte ist anders gewürfelt
		goal.y += 40
	await tap(screen(v, goal))
	ok("Tipp auf die Karte setzt es dort (%d daneben)" % (sim.units.back() as Unit).goal.distance_to(goal), sim.teams[0].pool[2] == frig - 2 and (sim.units.back() as Unit).goal.distance_to(goal) < 80.0)
	if not v.warping.is_empty():
		await tap(mid(v.hud.gates[2]))
	ok("Nochmal antippen beendet", v.warping.is_empty())
	await tap(mid(v.hud.chips[0]))
	await tap(mid(v.hud.gate_all))
	ok("Einspringen hebt die Auswahl auf", v.selected().is_empty() and v.warping.size() > 1)
	await tap(screen(v, home + Vector2(800, 60)))
	await wait(0.2)
	ok("Alle auf einmal", sim.teams[0].waiting() == 0 and not v.hud.gate_box.visible and v.warping.is_empty())
	await wait(3.0)
	var ore := sim.teams[0].ore
	await tap(mid(v.hud.chips[0]))
	ok("Alles gewählt", v.selected().size() == sim.warships(0).size())
	ok("Mit Auswahl überdeckt sich nichts", clean(parts(v.hud)) and not v.hud.cards[1].visible and v.hud.job_btn.is_visible_in_tree())
	await tap(mid(v.hud.form_btn))
	ok("Formationen klappen auf", v.hud.form_box.visible and clean(parts(v.hud)))
	await tap(mid(v.hud.job_btn))
	ok("Aufträge auch, die Formationen gehen dabei zu", v.hud.job_box.visible and not v.hud.form_box.visible and clean(parts(v.hud)) and clean(v.hud.missions))
	await tap(mid(v.hud.drop_sel))
	ok("Das Kreuz holt die Bauliste zurück", v.selected().is_empty() and not v.hud.job_box.visible and v.hud.cards[1].is_visible_in_tree() and not v.hud.job_btn.visible)
	ok("Ohne Auswahl überdeckt sich nichts", clean(parts(v.hud)))
	v.select(sim.warships(0))
	v.hud._card(1)
	await wait(0.15)
	ok("Korvette in Auftrag", sim.teams[0].queue.size() == 1 and sim.teams[0].ore < ore)
	ok("Bauen hebt die Auswahl auf", v.selected().is_empty())
	ok("Ohne Auswahl fliegt niemand los", sim.warships(0).all(func(u: Unit) -> bool: return u.goal.x < home.x + 2000))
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
	var rock := sim.rock_near(home + Vector2(330, -390))
	var free := sim.free_rocks(0).size()
	v.cam_pos = home + Vector2(300, 0)
	await wait(0.1)
	await tap(mid(v.hud.tower_cards[5]))
	await tap(screen(v, home + Vector2(720, 60)))
	ok("Bergwerk nur auf Erzbrocken", v.placing == 5 and v.hud.msg.contains("Erzbrocken") and sim.free_rocks(0).size() == free)
	await tap(screen(v, rock.pos + Vector2(70, 40)))
	ok("Bergwerk rastet auf dem Brocken ein", v.placing == -1 and rock.drill != null and rock.drill.pos == rock.pos and sim.free_rocks(0).size() == free - 1)
	await tap(mid(v.hud.tower_cards[5]))
	await tap(screen(v, rock.pos))
	ok("Je Brocken nur eines", v.placing == 5 and v.hud.msg.contains("schon ein Bergwerk"))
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
	ok("Auto-Sprung an, Ort gesetzt", v.aiming == -1 and sim.teams[0].auto and App.settings.auto_jump and sim.teams[0].rally.distance_to(home + Vector2(620, 150)) < 20)
	await tap(mid(v.hud.rally_btn))
	ok("Auto-Sprung wieder aus", not sim.teams[0].auto and v.aiming == -1 and not App.settings.auto_jump)
	await tap(mid(v.hud.rally_btn))
	await tap(mid(v.hud.rally_btn))
	ok("Ortswahl abgebrochen, bleibt aus", not sim.teams[0].auto and v.aiming == -1)
	sim.teams[0].pool[1] += 1
	await wait(1.5)
	ok("Aus heißt aus: Das Schiff wartet", sim.teams[0].pool[1] >= 1)
	sim.teams[0].pool[1] -= 1
	await tap(mid(v.hud.chips[0]))
	ok("Mit Auswahl keine Reiter", not v.hud.up_btn.visible and not v.hud.special_btn.visible and not v.hud.rally_btn.visible)
	await tap(mid(v.hud.drop_sel))
	await tap(mid(v.hud.up_btn))
	ok("Ausbau offen", v.hud.up_tiles[0].is_visible_in_tree() and v.selected().is_empty())
	await tap(mid(v.hud.up_tiles[2]))
	ok("Bergbau läuft", sim.teams[0].up_left[2] > 0)
	await tap(mid(v.hud.up_btn))
	ok("Ausbau zu", not v.hud.up_tiles[0].visible)
	await tap(mid(v.hud.special_btn))
	ok("Spezialschiffe zu sehen, alle gesperrt", v.hud.specials.all(func(b: UiButton) -> bool: return b.is_visible_in_tree()) and not sim.can_build(0, Catalog.PLAIN))
	await tap(mid(v.hud.specials[0]))
	ok("Gesperrtes wird nicht gebaut", sim.teams[0].queue.is_empty() or sim.teams[0].queue.all(func(j: TeamState.Job) -> bool: return j.ship < Catalog.PLAIN))
	var before := [sim.teams[0].ore, sim.teams[0].rank, sim.teams[0].levels.duplicate(), sim.teams[0].queue.duplicate()]
	sim.teams[0].queue.clear()
	sim.teams[0].ore = 60000.0
	sim.teams[0].rank = 5
	sim.teams[0].levels[Catalog.Up.LAB] = 3
	sim.teams[0].levels[Catalog.Up.MEGA] = 2
	sim.teams[0].levels[5] = 6   # Kommando voll, damit Platz ist
	var limit: int = sim.teams[0].supply_max
	sim.teams[0].supply_max = 400
	await tap(mid(v.hud.specials[2]))
	await tap(mid(v.hud.specials[2]))
	ok("Megaschiff in Bau, und nur eines", sim.megas(0) == 1)
	sim.cancel_build(0, 12)
	ok("Abgebrochen, wieder frei", sim.megas(0) == 0)
	sim.teams[0].queue.assign(before[3])
	sim.teams[0].ore = before[0]
	sim.teams[0].rank = before[1]
	sim.teams[0].levels = before[2]
	sim.teams[0].supply_max = limit
	await tap(mid(v.hud.ship_btn))
	await tap(mid(v.hud.chips[2]))
	ok("Kürzel wählt mittlere Schiffe", v.selected().size() == sim.warships(0).filter(func(u: Unit) -> bool: return u.def.tier == 1).size())
	var spot := home + Vector2(900, 240)
	v.cam_pos = home + Vector2(700, 100)   # sonst liegt der Ort je nach Karte unter einer Taste
	await wait(0.1)
	await tap(screen(v, spot))
	var g := Vector2.ZERO
	for u in v.selected():
		g += u.goal / v.selected().size()
	ok("Bewegungsbefehl (%d daneben)" % g.distance_to(spot), v.selected()[0].order == Unit.Order.MOVE and g.distance_to(spot) < 260)
	await tap(mid(v.hud.chips[2]))
	ok("Kürzel wählt ab", v.selected().is_empty())
	var cam := v.cam_pos
	await swipe(Vector2(900, 500), Vector2(700, 400))
	ok("Schieben bewegt Karte", v.cam_pos.distance_to(cam) > 60 and v.selected().is_empty())
	v.input.inertia = Vector2.ZERO
	v.cam_pos = cam
	sim.order_hold(sim.warships(0))   # sonst fliegt während des Ziehens eins aus dem Rahmen
	await wait(1.5)
	var r := Rect2(sim.warships(0)[0].pos, Vector2.ZERO)
	for u in sim.warships(0):
		r = r.expand(u.pos)
	r = r.grow(40)
	v.zoom = 0.34
	v.cam_pos = r.get_center()
	await wait(0.2)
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
	await tap(mid(v.hud.form_btn))
	ok("Formationen offen", v.hud.form_box.is_visible_in_tree())
	await tap(mid(v.hud.forms[Formation.Type.WEDGE]))
	ok("Formation Keil", v.forms[0] == Formation.Type.WEDGE and not v.hud.form_box.visible)
	print("Verbände")
	sim.order_hold(sim.warships(0))
	await wait(1.0)
	await tap(mid(v.hud.chips[2]))
	var mids := v.selected().size()
	ok("Knopf für neuen Verband erscheint", mids > 1 and v.hud.squad_new.is_visible_in_tree())
	await tap(mid(v.hud.squad_new))
	ok("Verband 1 steht", v.squads.infos[0].n == mids and v.hud.squads[0].is_visible_in_tree() and not v.hud.squad_new.visible and v.hud.msg.contains("Verband 1"))
	await tap(mid(v.hud.chips[1]))
	await tap(mid(v.hud.squad_new))
	var smalls := v.squads.infos[1].n
	ok("Verband 2 steht (%d)" % smalls, smalls > 1 and v.squads.infos[0].n == mids)
	await tap(mid(v.hud.squads[0]))
	ok("Verband 1 einzeln gewählt", v.selected().size() == mids and v.selected().all(func(u: Unit) -> bool: return u.group == 1))
	await wait(0.5)
	await tap(mid(v.hud.squads[0]))
	ok("Nochmal tippen wählt ihn ab", v.selected().is_empty())
	await wait(0.5)
	await tap(mid(v.hud.squads[1]))
	await tap(mid(v.hud.squads[1]))
	await wait(0.7)
	ok("Zweimal kurz tippen springt zum Verband", v.selected().size() == smalls and v.cam_pos.distance_to(v.squads.infos[1].pos) < 60.0)
	spot = v.cam_pos + Vector2(120, 160)
	var others := Squads.members(sim, 0)
	await tap(screen(v, spot))
	ok("Nur dieser Verband fliegt los", v.selected()[0].order == Unit.Order.MOVE and others.all(func(u: Unit) -> bool: return u.order != Unit.Order.MOVE))
	v.select([] as Array[Unit])
	var one := others[0]
	v.zoom = 0.8
	v.cam_pos = one.pos
	await wait(0.2)
	await tap(screen(v, one.pos))
	ok("Schiff antippen wählt nur dieses eine, auch im Verband (%d)" % v.selected().size(), v.selected().size() == 1 and v.selected()[0] == one and one.group == 1)
	ok("Der Finger greift nur das eine", v.input._grab_at(screen(v, one.pos)).size() == 1)
	var twin: Unit = null
	for u in others:
		if u != one and u.def == one.def and u.pos.distance_to(one.pos) > one.def.radius * 2.0 and (twin == null or u.pos.distance_to(one.pos) < twin.pos.distance_to(one.pos)):
			twin = u
	if twin != null and v._view_rect.has_point(twin.pos):
		await tap(screen(v, twin.pos))
		ok("Gleich danach ein anderes: nur das andere", v.selected().size() == 1 and v.selected()[0] == twin)
	await wait(0.5)
	await tap(screen(v, one.pos))
	ok("Wieder nur eins", v.selected().size() == 1 and v.selected()[0] == one)
	touch(mid(v.hud.squads[1]), true)
	await wait(0.6)
	touch(mid(v.hud.squads[1]), false)
	await wait(0.15)
	ok("Lange drücken nimmt das Schiff auf", one.group == 2 and v.squads.infos[1].n == smalls + 1 and v.squads.infos[0].n == mids - 1)
	await tap(screen(v, v._overlay.tag_spot(0)))
	ok("Schild auf der Karte wählt den Verband", v.selected().size() == mids - 1)
	print("Formationen")
	await tap(mid(v.hud.form_btn))
	await tap(mid(v.hud.forms[Formation.Type.LINE]))
	var row := v.selected()
	var nose := Vector2.from_angle(row[0].goal_rot)
	ok("Verband 1 steht komplett in einer Linie", row.all(func(u: Unit) -> bool: return absf((u.goal - row[0].goal).dot(nose)) < 5.0) and v.forms[1] == Formation.Type.LINE)
	await tap(mid(v.hud.squads[1]))
	await tap(mid(v.hud.form_btn))
	await tap(mid(v.hud.forms[Formation.Type.COLUMN]))
	row = v.selected()
	nose = Vector2.from_angle(row[0].goal_rot).orthogonal()
	ok("Verband 2 fliegt in Kolonne, Verband 1 behält die Linie", row.all(func(u: Unit) -> bool: return absf((u.goal - row[0].goal).dot(nose)) < 5.0) and v.forms[2] == Formation.Type.COLUMN and v.forms[1] == Formation.Type.LINE and v.forms[0] == Formation.Type.WEDGE)
	await tap(mid(v.hud.squads[0]))
	print("Aufträge")
	sim.fog.reveal(sim)   # Routen zu unbekannten Planeten kann man nicht sperren
	var crew := v.selected().duplicate()
	var near_cell := sim.neighbours(sim.home[0])[0]
	var hub := sim.center_of(near_cell)
	v.zoom = 0.4
	v.cam_pos = home.lerp(hub, 0.55)
	await wait(0.2)
	await tap(mid(v.hud.job_btn))
	ok("Die Aufträge liegen in ihrem Feld", v.hud.missions.all(func(b: UiButton) -> bool: return b.is_visible_in_tree()))
	await tap(mid(v.hud.missions[0]))
	ok("Blockade wartet auf den Ort", v.aiming == BattleView.AIM_MISSION and v.selected().size() == crew.size())
	await tap(screen(v, home.lerp(hub, 0.55) + Vector2(80, 90)))
	var job: Mission = crew[0].mission
	ok("Blockade rastet auf der Route ein", v.aiming == -1 and job != null and job.kind == Mission.Kind.BLOCK and job.lane == Vector2i(mini(sim.home[0], near_cell), maxi(sim.home[0], near_cell)) and crew.all(func(u: Unit) -> bool: return u.mission == job))
	var flat := 0.0
	for u in crew:
		flat = maxf(flat, absf((u.goal - job.spot).dot(Vector2.from_angle(job.rot))))
	ok("Alle in einer Reihe quer zur Route (%d)" % flat, flat < 5.0 and absf((hub - home).normalized().dot(Vector2.from_angle(job.rot))) > 0.99)
	for u in crew:
		sim._place(u, u.goal, u.goal_rot)
	await wait(0.6)
	ok("Sperre steht, der Gegner kommt hier nicht durch", job.firm and not sim.lane_open(1, sim.home[0], near_cell) and sim.lane_open(0, sim.home[0], near_cell) and v.squads.infos[0].job == Mission.Kind.BLOCK)
	v.cam_pos = hub
	await wait(0.2)
	await tap(mid(v.hud.job_btn))
	await swipe(mid(v.hud.missions[1]), screen(v, hub) + Vector2(0, v.input.lift))
	ok("Sperrkreis auf den Planeten gezogen", crew[0].mission != job and crew[0].mission.kind == Mission.Kind.RING and crew[0].mission.cell == near_cell and crew.all(func(u: Unit) -> bool: return absf(u.goal.distance_to(hub) - sim.cells[near_cell].ring * 0.84) < 230.0))
	await wait(0.5)
	ok("Die Blockade ist damit aufgelöst", sim.missions.size() == 1 and sim.closed.is_empty())
	await tap(mid(v.hud.squads[1]))
	var guards := v.selected().duplicate()
	v.zoom = 0.6
	v.cam_pos = crew[0].pos
	await wait(0.2)
	await tap(mid(v.hud.job_btn))
	await tap(mid(v.hud.missions[2]))
	var bare := empty(v)
	await tap(screen(v, bare))
	ok("Begleiten braucht ein eigenes Schiff", v.aiming == BattleView.AIM_MISSION + 2 and guards[0].mission == null and v.hud.msg.contains("eigenes Schiff"))
	await tap(screen(v, crew[0].pos))
	job = guards[0].mission
	ok("Begleitschutz für Verband 1", job != null and job.kind == Mission.Kind.GUARD and job.ward.size() == crew.size() and v.aiming == -1)
	var was: Vector2 = guards[0].goal
	sim.order_move(crew, crew[0].pos + Vector2(900, 0), 0, false)
	await wait(1.5)
	ok("Die Begleiter fliegen mit", guards[0].goal.distance_to(was) > 40.0)
	await tap(mid(v.hud.job_btn))
	await tap(mid(v.hud.missions[3]))
	v.cam_pos = guards[0].pos + Vector2(500, 0)
	await wait(0.1)
	await tap(screen(v, guards[0].pos + Vector2(1050, 120)))
	ok("Patrouille", guards[0].mission != null and guards[0].mission.kind == Mission.Kind.PATROL and guards[0].order == Unit.Order.MOVE and sim.missions.size() <= 2)
	await tap(screen(v, empty(v)))
	await wait(0.5)
	ok("Ein neues Ziel beendet den Auftrag", guards.all(func(u: Unit) -> bool: return u.mission == null) and sim.missions.is_empty())
	for u in sim.warships(0):   # zurück, damit der Rest des Tests alle beieinander findet
		sim._place(u, home + Vector2(800, 0) + (u.pos - home).limit_length(420.0), 0.0)
	print("Verstärkung in den Verband")
	sim.teams[0].pool[2] += 3
	v.zoom = 0.5
	v.cam_pos = home + Vector2(1000, 0)
	await wait(0.2)
	var team2 := Squads.members(sim, 1)
	sim.order_move(team2, home + Vector2(1500, 100), Formation.Type.LINE)
	v.select([] as Array[Unit])
	await tap(mid(v.hud.squads[1]))
	ok("Kasten zeigt den Verband", v.hud._gate_squad() == 2)
	var land := home + Vector2(700, -330)
	while sim.warp_problem(0, land, 40.0) != "" and land.y < home.y + 400:
		land.y += 40
	await swipe(mid(v.hud.gates[2]), screen(v, land) + Vector2(0, v.input.lift), 0.35)
	var extra := sim.units.back() as Unit
	ok("Neues Schiff ist in Verband 2 und fliegt mit", extra.warp > 0.0 and extra.group == 2 and extra.order == Unit.Order.MOVE and extra.goal.distance_to(home + Vector2(1500, 100)) < 900.0)
	ok("Hinweis nennt den Verband", v.hud.msg.contains("Verband 2") and v.selected().is_empty())
	await swipe(mid(v.hud.gates[2]), screen(v, land) + Vector2(0, v.input.lift), 0.35)
	extra = sim.units.back() as Unit
	ok("Ohne Auswahl kommt es in keinen Verband", extra.warp > 0.0 and extra.group == 0)
	sim.teams[0].pool[2] = 0
	await wait(1.5)
	for u in sim.warships(0):
		sim._place(u, home + Vector2(800, 0) + (u.pos - home).limit_length(420.0), 0.0)
	print("Ziehen")
	sim.order_hold(sim.warships(0))
	v.zoom = 0.5
	v.cam_pos = home + Vector2(1000, 0)
	await wait(0.3)
	var to := Vector2(760, 330)
	var gang := Squads.members(sim, 1)
	await swipe(mid(v.hud.squads[1]), to)
	var mean := Vector2.ZERO
	for u in gang:
		mean += u.goal / gang.size()
	ok("Verband aus der Leiste auf die Karte gezogen (%d daneben)" % mean.distance_to(v.to_world(to - Vector2(0, v.input.lift))), v.selected().size() == gang.size() and gang.all(func(u: Unit) -> bool: return u.order == Unit.Order.MOVE and not u.engage or u.order == Unit.Order.IDLE and u.pos.distance_to(u.goal) < 30.0) and mean.distance_to(v.to_world(to - Vector2(0, v.input.lift))) < 220.0)
	sim.order_hold(gang)
	await swipe(mid(v.hud.squads[1]), mid(v.hud.picks[0]))
	ok("Auf eine Leiste gezogen: nichts passiert", gang.all(func(u: Unit) -> bool: return u.order == Unit.Order.HOLD) and not v.input.aiming())
	sim.order_hold(sim.warships(0))
	v.select([] as Array[Unit])
	var pilot := others[1]
	v.cam_pos = pilot.pos + Vector2(300, 100)
	await wait(0.3)
	var from := screen(v, pilot.pos)
	var cam0 := v.cam_pos
	await swipe(from, from + Vector2(160, 90))
	ok("Schnelles Wischen auf einem Schiff schiebt nur die Karte", v.cam_pos.distance_to(cam0) > 60.0 and pilot.order == Unit.Order.HOLD)
	v.input.inertia = Vector2.ZERO
	v.cam_pos = cam0
	await wait(0.1)
	from = screen(v, pilot.pos)
	touch(from, true)
	await wait(0.32)
	for k in 8:
		drag(from + Vector2(35, 12) * k, from + Vector2(35, 12) * (k + 1))
		await wait(0.02)
	var end := from + Vector2(280, 96)
	ok("Halten und ziehen: Geisterschiffe am Ziel", v.input.aim == BattleInput.Aim.MOVE and v.input.ghosts.size() == v.selected().size() and v._slow < 1.0)
	await wait(0.85)
	ok("Stillhalten rastet ein", v.input.locked)
	pilot = v.selected()[0]   # Liegen zwei dicht beieinander, ist es vielleicht der Nachbar
	drag(end, end + Vector2(0, 70))
	await wait(0.1)
	touch(end + Vector2(0, 70), false)
	await wait(0.1)
	ok("Front gedreht (Befehl %d, %.2f, Slow %.2f)" % [pilot.order, pilot.goal_rot, v._slow], pilot.order == Unit.Order.MOVE and absf(angle_difference(pilot.goal_rot, PI / 2)) < 0.15)
	sim.order_hold(sim.warships(0))
	var prey: Unit = sim.warships(1).reduce(func(a: Unit, b: Unit) -> Unit: return a if a.hull_max > b.hull_max else b)
	prey.hull = 9e5
	prey.reveal = 60.0   # sonst hängt es vom gewürfelten Nebel ab, ob man ihn sieht
	prey.hull_max = 9e5
	prey.pos = v.to_world(Vector2(900, 260))
	prey.prev_pos = prey.pos
	sim.order_hold([prey] as Array[Unit])
	if sim.warships(0).all(func(u: Unit) -> bool: return u.pos.distance_to(prey.pos) > 600.0):   # einer muss ihn sehen können
		gang[0].pos = prey.pos + Vector2(-450, 0)
		gang[0].prev_pos = gang[0].pos
		sim.order_hold([gang[0]] as Array[Unit])
	for k in 20:   # erst ziehen, wenn die eigenen Schiffe ihn entdeckt haben
		await wait(0.2)
		if prey.shown():
			break
	await swipe(mid(v.hud.squads[1]), screen(v, prey.pos) + Vector2(0, v.input.lift))
	if not gang.all(func(u: Unit) -> bool: return not u.alive or u.forced == prey):   # wackelt selten, daher genau
		print("    getarnt %s, Zone %d, Enttarnung %.1f, nächstes Schiff %d entfernt" % [prey.hidden, prey.zone, prey.reveal, sim.warships(0).map(func(u: Unit) -> float: return u.pos.distance_to(prey.pos)).min()])
		print("    prey %s am Schirm %s sichtbar %s, Verband %s, Befehle %s" % [prey.pos, screen(v, prey.pos), prey.shown(), gang.size(), gang.map(func(u: Unit) -> Array: return [u.order, u.forced.def.title if u.forced != null else "-", u.goal.distance_to(prey.pos)])])
	ok("Auf einen Gegner gezogen greift er ihn an", gang.all(func(u: Unit) -> bool: return not u.alive or u.forced == prey))
	print("Physik")
	var world: ControlPoint = sim.points[1]
	var bits: Array[BattleView.Wreck] = []
	for i in 2:   # eines am Planeten, eines weit draußen neben der Explosion
		bits.append(v._add_wreck(pilot, 0.0, 0.5, 20.0))
		bits[i].vel = Vector2.ZERO
	bits[0].pos = world.pos + Vector2(world.r * 0.6, 0)
	bits[0].age = 3.0
	bits[1].pos = home + Vector2(1500, 1200)
	v._blow(bits[1].pos - Vector2(100, 0), 500.0, 90.0)
	var stone: Array = v._stones[0][2][0]
	v._blow(stone[0] - Vector2(60, 0), 500.0, 90.0)
	var stone_at: Vector2 = stone[0]
	await wait(0.5)
	ok("Explosion stößt Trümmer weg", bits[1].vel.x > 20.0 and bits[1].pos.x > home.x + 1510.0)
	ok("Brocken im Gürtel treiben weg", (stone[0] as Vector2).x > stone_at.x + 5.0)
	ok("Trümmer stürzen auf den Planeten", bits[0].fall > 0.2 and bits[0].life <= bits[0].age + v.FALL)
	print("Trefferzonen")
	prey.parts = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])   # die Startflotte hat kein Großschiff
	prey.reveal = 60.0
	v.cam_pos = prey.pos
	await wait(0.3)
	ok("Tasten der Teile sind da", v.input.host() == prey and v.input.part_keys(prey).size() == 4)
	var touchable: bool = v.input._key_size() * v.zoom >= 44.0
	ok("groß genug für den Finger (%.0f)" % (v.input._key_size() * v.zoom), touchable)
	for e: Array in v.input.part_keys(prey).slice(1, 3):
		await tap(screen(v, _key_of(v, prey, e[0])))
		ok("Tipp zielt auf %s" % v.part_name(1, e[0]), v.input.picked(prey) == e[0] and v.selected().all(func(u: Unit) -> bool: return u.forced == prey and u.pick == e[0]))
	await tap(screen(v, _key_of(v, prey, v.input.picked(prey))))
	ok("Nochmal: wieder das ganze Schiff", v.input.picked(prey) == -1 and v.selected()[0].forced == prey)
	prey.parts = PackedFloat32Array()
	prey.hull = 500.0
	prey.hull_max = 500.0
	prey.pos = sim.teams[1].station.pos
	prey.prev_pos = prey.pos
	sim.order_hold(sim.warships(0))
	print("Zwei Daumen")
	v.select([] as Array[Unit])
	await wait(0.2)
	ore = sim.teams[0].ore
	touch(Vector2(700, 300), true, 0)
	await wait(0.05)
	drag(Vector2(700, 300), Vector2(640, 280), 0)
	touch(mid(v.hud.cards[0]), true, 1)
	await wait(0.08)
	touch(mid(v.hud.cards[0]), false, 1)
	await wait(0.08)
	ok("Bauen, während der andere Daumen die Karte schiebt", sim.teams[0].queue.size() == 1 and v.input.touching())
	touch(Vector2(640, 280), false, 0)
	await wait(0.1)
	touch(mid(v.hud.squads[1]), true, 0)
	for k in 6:
		drag(mid(v.hud.squads[1]), mid(v.hud.squads[1]) + Vector2(70, 50) * (k + 1), 0)
		await wait(0.02)
	cam0 = v.cam_pos
	touch(Vector2(500, 450), true, 1)
	await wait(0.05)
	for k in 6:
		drag(Vector2(500 + 20 * k, 450), Vector2(520 + 20 * k, 450), 1)
		await wait(0.02)
	touch(Vector2(620, 450), false, 1)
	ok("Karte schieben, während der andere zielt", v.input.aiming() and v.cam_pos.x < cam0.x - 100.0)
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.1)
	ok("Zurück-Geste bricht nur das Zielen ab", not v.input.aiming() and v.running)
	touch(mid(v.hud.squads[1]) + Vector2(420, 300), false, 0)
	await wait(0.1)
	ok("Danach kein Befehl", gang.all(func(u: Unit) -> bool: return u.order == Unit.Order.HOLD))
	print("Kamera und Auswahl")
	await tap(mid(v.hud.chips[0]))
	await tap(mid(v.hud.drop_sel))
	ok("Abwählen", v.selected().is_empty() and not v.hud.drop_sel.visible)
	touch(mid(v.hud.chips[0]), true)
	await wait(0.6)
	touch(mid(v.hud.chips[0]), false)
	await wait(0.1)
	ok("Lange drücken wählt nur, was im Bild ist", v.selected().size() == sim.warships(0).filter(func(u: Unit) -> bool: return v._view_rect.has_point(u.pos)).size())
	v.select([] as Array[Unit])
	var near := v.zoom
	await tap(mid(v.hud.whole_btn))
	await wait(0.9)
	ok("Übersicht zeigt alles", v.zoom < near * 0.6 and v._view_rect.has_point(home) and v._view_rect.has_point(sim.teams[1].station.pos))
	await tap(mid(v.hud.whole_btn))
	await wait(0.9)
	ok("Und zurück", absf(v.zoom - near) < 0.03)
	await tap(mid(v.hud.speed_btn))
	await tap(mid(v.hud.speed_btn))
	ok("Halbes Tempo", v.speed == 0.5)
	await tap(mid(v.hud.speed_btn))
	touch(mid(v.hud.squads[0]), true)
	await wait(0.6)
	touch(mid(v.hud.squads[0]), false)
	await wait(0.15)
	ok("Lange drücken löst ihn auf", v.squads.infos[0].n == 0 and not v.hud.squads[0].visible and v.hud.squad_new.visible)
	await tap(mid(v.hud.squad_new))
	await tap(mid(v.hud.chips[0]))
	cam = v.cam_pos
	await tap(rect(v.hud.mini).position + Vector2(170, 60) * v.hud.k)
	ok("Minikarte springt", v.cam_pos.distance_to(cam) > 500)
	await tap(mid(v.hud.pause_btn))
	ok("Pause", not v.running and v.hud.pause_box != null)
	await options(v, func() -> Menu: return v.hud.options)
	var held := v.sim.time
	ok("Gefecht steht weiter", not v.running and v.hud.pause_box.visible and v.sim.time == held)
	await tap(btn(v.hud.pause_box, "Optionen"))
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.1)
	ok("Zurück-Taste führt zur Pause", v.hud.options == null and v.hud.pause_box != null and v.hud.pause_box.visible and not v.running)
	await tap(btn(v.hud.pause_box, "Weiter"))
	ok("Weiter", v.running and v.hud.pause_box == null)
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.1)
	ok("Zurück-Taste hält an", not v.running and v.hud.pause_box != null and v.hud.pause_box.is_inside_tree())
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.1)
	ok("Zurück-Taste setzt fort", v.running and v.hud.pause_box == null)
	print("Kinomodus")
	var was_at := [v.cam_pos, v.zoom]
	await tap(mid(v.hud.film_btn))
	await wait(0.7)
	ok("Film läuft, die Leisten sind weg", v.cinema.on and not v.hud.visible and not v._bars.visible and not is_equal_approx(v.zoom, was_at[1]))
	var goals := sim.warships(0).map(func(u: Unit) -> Vector2: return u.goal)
	var chosen := v.selected().size()
	var cut := v.cinema._t
	await tap(Vector2(700, 360))
	ok("Tippen schneidet zum nächsten Bild und befiehlt nichts (%.2f nach %.2f)" % [v.cinema._t, cut], v.cinema.on and v.cinema._t < cut and v.selected().size() == chosen and sim.warships(0).map(func(u: Unit) -> Vector2: return u.goal) == goals)
	await wait(1.0)
	await tap(mid(v.cinema._exit))
	ok("Das Kreuz beendet den Film, alles steht wie vorher", not v.cinema.on and v.hud.visible and v._bars.visible and v.cam_pos.distance_to(was_at[0]) < 2.0 and is_equal_approx(v.zoom, was_at[1]) and v._cam.rotation == 0.0)
	await tap(mid(v.hud.film_btn))
	await wait(0.4)
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.1)
	ok("Zurück-Taste beendet den Film ohne Pause", not v.cinema.on and v.running and v.hud.pause_box == null)
	await tap(mid(v.hud.film_btn))
	await wait(0.4)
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
	ok("Verbände sind noch da", v.squads.infos[0].n > 0 and v.squads.infos[1].n > 0)
	ok("Neustart landet im selben Gefecht", v.hud.ice and absf(sim.time - at) < 0.01 and sim.units.size() == many and v.cam_pos.distance_to(look) < 5.0)
	await tap(btn(v.hud.pause_box, "Zum Menü"))
	await wait(0.2)
	ok("Menü mit eingefrorenem Gefecht", main.battle == null and main.screen is Menu)
	await tap(btn(main.screen, "Gefecht fortsetzen"))
	await wait(0.3)
	v = main.battle
	sim = v.sim
	ok("Fortgesetzt", absf(sim.time - at) < 0.01 and v.cfg.map.id == "frost")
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
	v.select([] as Array[Unit])
	await wait(0.5)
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
	ok("Singleplayer", main.screen.page == "single")
	await tap(btn(main.screen, "Zurück"))
	ok("Startbild", main.screen.page == "start" and (main.screen as Menu).btns.filter(func(b: UiButton) -> bool: return b.disabled).map(func(b: UiButton) -> String: return b.caption) == ["Shop"])
	await tap(btn(main.screen, "Singleplayer"))
	await tap(btn(main.screen, "Sofort starten"))
	await wait(0.2)
	ok("Sofort starten", main.battle != null)
	await _modules()
	main.start_battle(Menu.make_config())
	await _cheats()
	await _siege()
	await _purge()
	await _galaxy()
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
	parts_open -= 1


## Wo die Taste einer Trefferzone gerade ist, das Schiff kann treiben.
func _key_of(v: BattleView, u: Unit, z: int) -> Vector2:
	for e: Array in v.input.part_keys(u):
		if e[0] == z:
			return e[1]
	return Vector2.ZERO
