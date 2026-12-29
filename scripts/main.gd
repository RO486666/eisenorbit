class_name Main
extends Node
## Wechselt zwischen Startbild und Gefecht.

var battle: BattleView
var screen: Node


func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	get_tree().quit_on_go_back = false
	Engine.max_fps = 60
	DisplayServer.screen_set_keep_on(true)
	add_child(Portraits.new())
	var ice := Snapshot.peek()
	if ice.is_empty() or ice.get("parked", false) or not resume_battle():
		show_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and Portraits.me != null:
		Portraits.me.refresh()


func _clear() -> void:
	for n: Node in [battle, screen]:
		if n != null:
			n.set("visible", false)   # Sonst malt es noch ein Bild lang mit den Farben des nächsten.
			n.queue_free()
	battle = null
	screen = null


func show_menu() -> void:
	_clear()
	battle = BattleView.new()
	battle.demo = true
	var ally: Array = [[0, 1], [0, 1, 2], [0, 0, 1, 1]].pick_random()
	battle.cfg = {"map": Catalog.map(["glut", "route", "krone", "zufall"].pick_random()), "layout": randi() % 1000000, "seed": randi() % 999, "level": 1, "profile": randi() % 3,
		"sides": ally, "factions": ally.map(func(_s: int) -> int: return randi() % 3), "first_wave": 1.0,
		"fleets": ally.map(func(_s: int) -> PackedInt32Array: return PackedInt32Array([4, 4, 7, 3, 4, 4, 2, 1, 2, 1] if ally.size() == 2 else [3, 3, 5, 2, 3, 2, 1, 1, 1, 0])),
		"mods": ally.map(func(_s: int) -> Dictionary: return {"ore": 4000.0, "levels": PackedInt32Array([4, 2, 3, 1, 1, 3])})}
	battle.ended.connect(func(_a: int, _b: PackedInt32Array, _c: Dictionary) -> void: _again.call_deferred())
	add_child(battle)
	var m := Menu.new()
	m.play.connect(start_battle)
	m.resume.connect(func() -> void:
		if not resume_battle():
			show_menu())
	screen = m
	add_child(m)


func _again() -> void:
	if screen is Menu and (screen as Menu).page == "start":
		show_menu()


func start_battle(cfg: Dictionary, frozen := {}) -> void:
	_clear()
	Snapshot.clear()
	battle = BattleView.new()
	battle.cfg = cfg
	Menu.dice = randi() % 1000000   # das nächste Gefecht findet woanders statt
	battle.frozen = frozen
	battle.ended.connect(_battle_over)
	battle.parked.connect(show_menu)
	add_child(battle)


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


func _battle_over(outcome: int, _left: PackedInt32Array, st: Dictionary) -> void:
	var cfg := battle.cfg
	var level: int = cfg.get("level", 1)
	var cheated := battle.sim.cheated
	var best := false if cheated else App.add_result(Menu.record_key(cfg.map.id, battle.sim.teams.size()), level, outcome > 0, st.time)
	var teams := battle.sim.teams
	var who := ["Gegner", "%s, %s" % [teams[1].fleet.faction.title, AiCommander.LEVELS[level].title]]
	if teams.size() > 2:
		who[1] = ", ".join(range(1, teams.size()).filter(func(t: int) -> bool: return teams[t].side != 0).map(battle.title))
	var rows := [who,
		["Dauer", Kit.clock(st.time) + ("  (Bestzeit)" if best else "")], ["Schiffe gebaut", st.built],
		["Schiffe verloren", st.lost], ["Gegner zerstört", st.kills], ["Erz gefördert", Kit.num(st.mined)]]
	var layer := CanvasLayer.new()
	layer.layer = 8
	layer.scale = Vector2.ONE * App.hud_scale()
	var won := outcome > 0
	layer.add_child(Dialog.make("SIEG" if won else "NIEDERLAGE", "Mit Cheats gespielt, zählt nicht für die Bilanz" if cheated else "", [
		["Menü", Kit.LINE, show_menu],
		["Neue Wahl", Kit.CYAN, show_setup],
		["Nochmal", Kit.GREEN, func() -> void: start_battle(Menu.make_config())],
	], rows, Kit.GREEN if won else Kit.RED))
	screen = layer
	add_child(layer)
	Sfx.play("win" if won else "lose")
