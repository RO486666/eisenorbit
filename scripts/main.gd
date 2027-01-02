class_name Main
extends Node
## Wechselt zwischen Startbild, Gefecht und Sternkarte.

var battle: BattleView
var screen: Node
var landing: Landing       ## Bodenkampf, solange einer läuft
var _ground: WorldInfo     ## Planet, auf dem gerade gekämpft wird
var _air := 1.0            ## letzte gemeldete Lufthoheit dort
var _won := false          ## Der Sieg im Weltraum ist unten schon gemeldet.
var _air_t := 0.0
var _shade := CanvasLayer.new()   ## kurze Blende beim Wechsel
var _stats := {}           ## Ergebnis der Raumschlacht für die Abrechnung am Ende


func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	get_tree().quit_on_go_back = false
	App.set_rate()
	if Desk.on:
		get_window().content_scale_size = Desk.ROOM
		get_window().min_size = Vector2i(960, 540)
		if App.settings.full and not OS.has_environment("EISENORBIT_PC"):
			Desk.fullscreen(true)
	DisplayServer.screen_set_keep_on(true)
	add_child(Portraits.new())
	_shade.layer = 60
	_shade.visible = false
	var black := ColorRect.new()
	black.color = Color(0.008, 0.012, 0.02)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(black)
	add_child(_shade)
	add_child(Lan.new())
	Lan.me.begun.connect(func(cfg: Dictionary) -> void: start_battle(cfg))
	Lan.me.lost.connect(_net_lost)
	var ice := Snapshot.peek()
	if ice.is_empty() or ice.get("parked", false) or not resume_battle():
		if not (App.settings.galaxy_open and show_galaxy()):   # Dort war der Spieler zuletzt.
			show_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and Portraits.me != null:
		Portraits.me.refresh()


## Am PC: Esc ist die Zurück-Taste, F11 oder Alt und Eingabe wechseln zwischen Vollbild und Fenster.
func _unhandled_key_input(e: InputEvent) -> void:
	if not Desk.on or not e.pressed or e.echo or landing != null and not landing.held:   # Am Boden gelten dessen Tasten.
		return
	if e.keycode == KEY_ESCAPE:
		if not (screen is Menu and screen.page == "start"):   # Beendet wird nur mit der Taste dafür
			get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	elif e.keycode == KEY_F11 or e.keycode == KEY_ENTER and e.alt_pressed:
		App.settings.full = not App.settings.full
		App.save_settings()
		Desk.fullscreen(App.settings.full)


func _clear() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	for n: Node in [battle, screen, landing]:
		if n != null:
			if n != landing:
				n.set("visible", false)   # Sonst malt es noch ein Bild lang mit den Farben des nächsten.
			n.process_mode = Node.PROCESS_MODE_DISABLED
			for layer: CanvasLayer in n.find_children("*", "CanvasLayer", true, false):
				layer.visible = false
			n.queue_free()
	battle = null
	screen = null
	landing = null
	_ground = null
	_won = false


func show_menu() -> void:
	_clear()
	_stay(false)
	Sfx.song("menu")
	var m := Menu.new()
	m.play.connect(start_battle)
	m.travel.connect(func(fresh: Galaxy) -> void: show_galaxy(fresh))
	m.drop.connect(start_drop)
	m.resume.connect(func() -> void:
		if not resume_battle():
			show_menu())
	screen = m
	add_child(m)


## Nur Bodenkampf, ohne Raumschlacht darüber.
func start_drop(order: Dictionary) -> void:
	_clear()
	Menu.dice = randi() % 1000000
	order["nur_boden"] = true   # Hier gibt es keinen Weltraum, in den man hinauf könnte.
	landing = Landing.new(order)
	landing.done.connect(func(_r: Dictionary) -> void:
		show_menu()
		(screen as Menu).open("ground"))
	add_child(landing)


## Merkt sich, ob das Spiel beim nächsten Start auf der Sternkarte weitergeht.
func _stay(there: bool) -> void:
	if App.settings.galaxy_open != there:
		App.settings.galaxy_open = there
		App.save_settings()


## Öffnet die Sternkarte, eine neue oder die gespeicherte. Liefert false, wenn es keine gibt.
func show_galaxy(fresh: Galaxy = null) -> bool:
	var g := fresh if fresh != null else Galaxy.load_saved()
	if g == null:
		return false
	if not g.clash.is_empty() and Snapshot.peek().get("galaxy", false) and resume_battle():
		return true   # Die Schlacht liegt noch eingefroren bereit.
	_clear()
	_stay(true)
	Sfx.song("menu")
	if fresh != null:
		g.save()
	var v := GalaxyView.new(g)
	v.fight.connect(start_battle)
	v.leave.connect(func() -> void:
		g.save()
		show_menu())
	screen = v
	add_child(v)
	return true


func start_battle(cfg: Dictionary, frozen := {}) -> void:
	_clear()
	Snapshot.clear()
	Sfx.song("music")
	battle = BattleView.new()
	battle.cfg = cfg
	Menu.dice = randi() % 1000000   # das nächste Gefecht findet woanders statt
	battle.frozen = frozen
	if cfg.has("humans"):
		battle.link = Link.new() if Lan.me.role == Lan.Role.HOST else Lan.me.link
	battle.left.connect(func() -> void:
		Lan.me.close()
		show_menu())
	battle.ended.connect(_battle_over)
	battle.parked.connect(show_menu)
	_stats = {"men": 0, "tries": 0}
	add_child(battle)
	battle.hud.card.land.connect(_land)
	battle.dive.connect(_dive)
	if battle.link != null and battle.link.host:
		Lan.me.launch(battle)


## Mitspieler: Der Gastgeber ist weg.
func _net_lost(why: String) -> void:
	if battle == null or battle.link == null or battle.over:   # Das Menü und die Lobby melden es selbst.
		return
	battle.over = true
	battle.running = false
	var layer := CanvasLayer.new()
	layer.layer = 8
	layer.scale = Vector2.ONE * App.hud_scale()
	layer.add_child(Dialog.make("VERBINDUNG WEG", why, [["Menü", Kit.AMBER, show_menu]], [], Kit.RED))
	screen = layer
	add_child(layer)


## Setzt das eingefrorene Gefecht fort. Liefert false, wenn keines da ist.
func resume_battle() -> bool:
	var f := Snapshot.take()
	if f.is_empty():
		return false
	start_battle(f.cfg, f)
	return true


func show_setup() -> void:
	show_menu()
	(screen as Menu).open("setup")


## Zurück zur Auswahl, aus der dieses Gefecht kam.
func _again(cfg: Dictionary) -> void:
	show_menu()
	(screen as Menu).open("purge" if cfg.has("purge") else "defense" if cfg.has("swarm") else "setup")


func _battle_over(outcome: int, left: PackedInt32Array, st: Dictionary) -> void:
	var cfg := battle.cfg
	if cfg.has("galaxy"):
		_clash_over(outcome, left, st)
		return
	if battle.link != null:
		_net_over(outcome, st)
		return
	var level: int = cfg.get("level", 1)
	var cheated := battle.sim.cheated
	var best := false if cheated else App.add_result(Menu.purge_key(cfg.purge) if cfg.has("purge") else Menu.siege_key(cfg.waves, cfg.siege) if cfg.has("siege") else "%s~%d" % [Catalog.DEFENSE.id, cfg.get("waves", 10)] if cfg.has("swarm") else Menu.record_key(cfg.map.id, battle.sim.teams.size()), level, outcome > 0, st.time)
	var teams := battle.sim.teams
	var top := false   # im endlosen Ansturm zählt, wie weit man kommt
	var row: int = level + 4 * int(cfg.get("siege", 0))
	if cfg.has("siege") and battle.sim.swarm.waves == 0 and not cheated and battle.sim.swarm.wave > int(App.settings.home_top[row]):
		App.settings.home_top[row] = battle.sim.swarm.wave
		App.save_settings()
		top = true
	var who := ["Gegner", "%s, %s" % [teams[1].fleet.faction.title, AiCommander.LEVELS[level].title]]
	var siege := battle.sim.swarm
	if siege != null:
		who[1] = "Schwarm, %s" % Swarm.LEVELS[level].title
	if teams.size() > 2:
		who[1] = ", ".join(range(1, teams.size()).filter(func(t: int) -> bool: return teams[t].side != 0).map(battle.title))
	var rows := [who,
		["Dauer", Kit.clock(st.time) + ("  (Bestzeit)" if best else "")], ["Schiffe gebaut", st.built],
		["Schiffe verloren", st.lost], ["Gegner zerstört", st.kills], ["Erz gefördert", Kit.num(st.mined)]]
	if siege is Purge:
		rows[-1] = ["Gesäuberte Planeten, noch befallen", "%d, %d" % [siege.cleaned, siege.sick]]
	elif siege is Siege:
		rows[-1] = ["Wellen, Heimatwelt", "%s%s, %d %%" % ["%d von %d" % [siege.wave, siege.waves] if siege.waves > 0 else str(siege.wave), "  (Rekord)" if top else "", ceili(siege.life * 100.0)]]
	elif siege != null:
		rows[-1] = ["Wellen, gefressene Planeten", ("%d von %d, %d" % [siege.wave, siege.waves, siege.eaten]) if siege.waves > 0 else "%d%s, %d" % [siege.wave, "  (Rekord)" if top else "", siege.eaten]]
	var layer := CanvasLayer.new()
	layer.layer = 8
	layer.scale = Vector2.ONE * App.hud_scale()
	var won := outcome > 0
	_stats = {"time": st.time, "kills": st.kills, "lost": st.lost, "men": _stats.get("men", 0), "tries": _stats.get("tries", 0)}
	var bases := battle.worlds().filter(func(w: WorldInfo) -> bool: return w.held()).size()
	var keys := [["Menü", Kit.LINE, show_menu], ["Neue Wahl", Kit.LINE, _again.bind(cfg)], ["Nochmal", Kit.AMBER, func() -> void: start_battle(Menu.again(cfg))]]
	if won and bases > 0:   # Oben ist alles erobert, jetzt kommt der Boden.
		rows.append(["Garnisonen am Boden", bases])
		keys = [["Menü", Kit.LINE, show_menu], ["Nochmal", Kit.LINE, keys[2][2]], ["Planeten erobern", Kit.AMBER, show_orbit]]
	var box := Dialog.make("SIEG" if won else "NIEDERLAGE", "Mit Cheats gespielt, zählt nicht für die Bilanz" if cheated else "", keys, rows, Kit.GREEN if won else Kit.RED)
	# Oben im Fenster fliegt die Flotte des Siegers.
	var foe := range(teams.size()).filter(func(t: int) -> bool: return teams[t].side != 0)[0] as int
	box.banner = Stage.FLEETS[clampi(cfg.get("factions", [0, 1])[0 if won else foe], 0, 3)]
	layer.add_child(box)
	screen = layer
	add_child(layer)
	Sfx.play("win" if won else "lose")


# ------------------------------------------------------------------ Planeten erobern

## Der Weltraum gehört dem Spieler: Jetzt wählt er, wo er landet.
func show_orbit() -> void:
	if screen != null:
		screen.queue_free()
	if not battle.invading:
		battle.invade()
	var o := OrbitHud.new(battle)
	o.leave.connect(_leave_orbit)
	o.land.connect(_land)
	o.dive.connect(_dive)
	screen = o
	add_child(o)


func _leave_orbit() -> void:
	var o := screen as OrbitHud
	if o == null or o.get_node_or_null("Frage") != null:
		return
	var ask: Dialog = Dialog.make("SYSTEM VERLASSEN?", "Die Garnisonen bleiben dann stehen, dieses Gefecht ist vorbei.", [
		["Weiter erobern", Kit.AMBER, func() -> void: o.get_node("Frage").queue_free()], ["Zum Menü", Kit.LINE, show_menu]])
	ask.name = "Frage"
	o.add_child(ask)


func _land(w: WorldInfo) -> void:
	if landing != null:
		if w == _ground:
			_dive()
		return
	if battle.landing_block(w.cell) != "":
		return
	battle.hud.card.visible = false
	if battle.invading:
		battle.bring_frigate(w.cell)
	battle.shelve(true)
	battle.front = w.name
	battle.sim.contest = w.cell
	_ground = w
	_air = 1.0
	_won = battle.invading
	if screen != null:   # Mitten im Gefecht gibt es keine Anzeige für den Orbit.
		screen.queue_free()
		screen = null
	var order := w.order(battle.drop_supply())
	order["ruhig"] = battle.invading   # Oben ist gewonnen, im Anflug fliegen keine Schüsse mehr.
	landing = Landing.new(order)
	landing.done.connect(_lift_off.bind(w))
	landing.up.connect(_rise)
	add_child(landing)


## Dunkel werden, umschalten, wieder hell werden.
func _blink(swap: Callable) -> void:
	if _shade.visible:
		return
	var black: ColorRect = _shade.get_child(0)
	black.modulate.a = 0.0
	_shade.visible = true
	var tw := create_tween()
	tw.tween_property(black, "modulate:a", 1.0, 0.22)
	tw.tween_callback(swap)
	tw.tween_interval(0.08)
	tw.tween_property(black, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void: _shade.visible = false)


## Vom Boden hinauf in den Weltraum. Die Truppen graben sich ein und warten.
func _rise() -> void:
	if landing == null or landing.held or not landing.ready_to_play:
		return
	_blink(func() -> void:
		if landing == null or landing.held:
			return
		landing.hold(true)
		battle.shelve(false)
		if battle.invading:
			show_orbit()
		else:
			Sfx.song("music")
			battle.look_at_world(_ground.cell))


## Und wieder hinunter, genau dorthin, wo es aufgehört hat.
func _dive() -> void:
	if landing == null or not landing.held or battle.sim.winner >= 0 and not battle.invading and not battle.over:
		return
	_blink(func() -> void:
		if landing == null or not landing.held:
			return
		battle.hud.card.visible = false
		battle.shelve(true)
		if screen != null:
			screen.queue_free()
			screen = null
		landing.hold(false)
		_air_t = 0.0)


## Solange der Spieler unten ist: Was geschieht oben?
func _process(dt: float) -> void:
	if landing == null or _ground == null or landing.held or not landing.ready_to_play:
		return
	_air_t -= dt
	if _air_t > 0.0:
		return
	_air_t = 0.5
	var sim := battle.sim
	if sim.winner >= 0 and not battle.invading:
		if sim.winner != sim.eye:   # Ohne Flotte kommt niemand mehr herunter oder hinauf.
			_lift_off({}, _ground)
			return
		if not _won:
			_won = true
			landing.news("Der Weltraum gehört uns! Die feindliche Flotte ist geschlagen", true)
	var now: float = 1.0 if _won else battle.sky(_ground.cell)[0]
	landing.air(now)
	if now < BattleView.SKY_NEED and _air >= BattleView.SKY_NEED:
		landing.news("Der Gegner greift im Orbit an! Lufthoheit %d %%" % roundi(now * 100.0), false)
	elif now < 0.35 and _air >= 0.35:
		landing.news("Lufthoheit verloren, der Nachschub kommt kaum noch durch", false)
	elif now >= BattleView.SKY_NEED and _air < BattleView.SKY_NEED:
		landing.news("Der Himmel über uns ist wieder frei", true)
	_air = now


## Zurück im Orbit.
func _lift_off(report: Dictionary, w: WorldInfo) -> void:
	if landing == null:
		return
	landing.process_mode = Node.PROCESS_MODE_DISABLED
	remove_child(landing)
	landing.queue_free()
	landing = null
	_ground = null
	battle.front = ""
	battle.sim.contest = -1
	battle.shelve(false)
	if battle.sim.winner >= 0 and battle.sim.winner != battle.sim.eye and not battle.invading:
		Sfx.song("music")
		return   # Oben ist alles verloren, die Abrechnung kommt gleich.
	var tell: Callable = battle.hud.toast
	if battle.invading:
		show_orbit()
		tell = (screen as OrbitHud).tell
	else:
		Sfx.song("music")
	_stats.men += (report.get("gefallen", []) as Array).size()
	if report.is_empty():
		tell.call("Landung auf %s abgebrochen" % w.name, Kit.GOLD, 6.0)
		return
	_stats.tries += 1
	if not report.sieg:
		w.tries += 1
		battle.remember(w.cell)
		tell.call("%s hält noch, aber die Besatzung ist geschwächt" % w.name, Kit.RED, 6.0)
		Sfx.play("lose", 0.6)
		return
	battle.conquered(w.cell)
	Sfx.play("win", 0.7)
	if not battle.invading or battle.worlds().any(func(x: WorldInfo) -> bool: return x.held()):
		tell.call("%s ist erobert!" % w.name, Kit.GREEN, 6.0)
		return
	screen.add_child(_system_won())


## Alle Garnisonen sind gefallen.
func _system_won() -> Dialog:
	var cfg := battle.cfg
	var box := Dialog.make("SYSTEM EROBERT", "Der Himmel und jeder Planet gehören dir.", [
		["Umsehen", Kit.LINE, func() -> void: (screen as OrbitHud).get_node("Sieg").queue_free()],
		["Menü", Kit.LINE, show_menu],
		["Neues Gefecht", Kit.AMBER, _again.bind(cfg)]],
		[["Raumschlacht", Kit.clock(_stats.time)], ["Schiffe zerstört, verloren", "%d, %d" % [_stats.kills, _stats.lost]], ["Landungen", _stats.tries], ["Gefallene Soldaten", _stats.men]], Kit.GREEN)
	box.name = "Sieg"
	box.banner = Stage.FLEETS[clampi(cfg.get("factions", [0, 1])[0], 0, 3)]
	return box


## Ein Gefecht im WLAN ist vorbei. Die Verbindung bleibt, alle können in der Lobby gleich weitermachen.
func _net_over(outcome: int, st: Dictionary) -> void:
	var sim := battle.sim
	var won := outcome > 0
	var host := Lan.me.role == Lan.Role.HOST
	if host:
		Lan.me.rest()
	else:
		Lan.me.running = false
	var rows := []
	for t in sim.teams.size():
		rows.append([battle.title(t), "%s, %d zerstört" % ["gewonnen" if sim.teams[t].side == sim.winner else "geschlagen", sim.teams[t].kills]])
	rows.append(["Dauer", Kit.clock(st.time)])
	var layer := CanvasLayer.new()
	layer.layer = 8
	layer.scale = Vector2.ONE * App.hud_scale()
	var box := Dialog.make("SIEG" if won else "NIEDERLAGE", "", [
		["Menü", Kit.LINE, func() -> void:
			Lan.me.close()
			show_menu()],
		["Zur Lobby", Kit.AMBER, func() -> void:
			show_menu()
			(screen as Menu).open(("setup" if host else "lobby") if Lan.me.role != Lan.Role.OFF else "multi")],
	], rows, Kit.GREEN if won else Kit.RED)
	box.banner = Stage.FLEETS[clampi(battle.cfg.factions[sim.me if won else range(sim.teams.size()).filter(func(t: int) -> bool: return sim.teams[t].side != sim.eye)[0]], 0, 3)]
	layer.add_child(box)
	screen = layer
	add_child(layer)
	Sfx.play("win" if won else "lose")


## Eine Schlacht der Galaxis ist geschlagen: Das Ergebnis kommt auf die Sternkarte.
func _clash_over(outcome: int, left: PackedInt32Array, st: Dictionary) -> void:
	var tag: Dictionary = battle.cfg.galaxy
	var g := Galaxy.load_saved()
	var won := outcome > 0
	var loot := 0.0
	if g != null and g.clash.get("world", -1) == tag.world:
		loot = g.plunder
		g.report(outcome, left, st.foes)
		g.cheated = g.cheated or battle.sim.cheated
		loot = g.plunder - loot
		g.save()
	var rows := [["Dauer", Kit.clock(st.time)], ["Schiffe mitgebracht, zurück", "%d, %d" % [Galaxy.count(tag.brought), Galaxy.count(left) if outcome >= 0 else 0]], ["Gegner zerstört", st.kills]]
	if loot > 0.0:
		rows.append(["Beute", "%s Erz" % Kit.num(loot)])
	var layer := CanvasLayer.new()
	layer.layer = 8
	layer.scale = Vector2.ONE * App.hud_scale()
	var box := Dialog.make("SIEG" if won else ("RÜCKZUG" if outcome == 0 else "NIEDERLAGE"), "", [["Zur Sternkarte", Kit.AMBER, func() -> void:
		if not show_galaxy():
			show_menu()]], rows, Kit.GREEN if won else Kit.RED)
	box.banner = Stage.FLEETS[clampi(battle.cfg.factions[0 if won else 1], 0, 3)]
	layer.add_child(box)
	screen = layer
	add_child(layer)
	Sfx.play("win" if won else "lose")
