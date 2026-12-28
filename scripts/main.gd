class_name Main
extends Node
## Wechselt zwischen Startbild, Galaxiekarte und Gefecht.

var battle: BattleView
var screen: Node
var fight_id := ""
var fight_defend := false


func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	get_tree().quit_on_go_back = false
	Engine.max_fps = 60
	DisplayServer.screen_set_keep_on(true)
	show_menu()


func _clear() -> void:
	for n: Node in [battle, screen]:
		if n != null:
			n.queue_free()
	battle = null
	screen = null


func show_menu() -> void:
	_clear()
	battle = BattleView.new()
	battle.demo = true
	battle.cfg = {"sector": Campaign.sector("anker"), "seed": randi() % 999, "level": 1, "profile": randi() % 3,
		"fleets": [PackedInt32Array([3, 3, 5, 2, 3, 0, 1, 0]), PackedInt32Array([3, 3, 5, 2, 3, 0, 1, 0])],
		"mods": [{"ore": 4000.0, "levels": PackedInt32Array([4, 2, 3, 1, 1, 3])}, {"ore": 4000.0, "levels": PackedInt32Array([4, 2, 3, 1, 1, 3])}]}
	battle.ended.connect(func(_a: int, _b: PackedInt32Array, _c: Dictionary) -> void: _again.call_deferred())
	add_child(battle)
	var m := Menu.new()
	m.play.connect(start_battle)
	m.open_galaxy.connect(show_galaxy)
	screen = m
	add_child(m)


func _again() -> void:
	if screen is Menu and (screen as Menu).page == "start":
		show_menu()


func show_galaxy() -> void:
	_clear()
	var g := GalaxyScreen.new()
	g.leave.connect(show_menu)
	g.fight.connect(func(id: String, defending: bool) -> void:
		fight_id = id
		fight_defend = defending
		start_battle(App.campaign.battle_config(id, defending)))
	screen = g
	add_child(g)


func start_battle(cfg: Dictionary) -> void:
	if screen is Menu:
		fight_id = ""
	_clear()
	battle = BattleView.new()
	battle.cfg = cfg
	battle.ended.connect(_battle_over)
	add_child(battle)


func _battle_over(outcome: int, left: PackedInt32Array, st: Dictionary) -> void:
	var rows := [["Dauer", Kit.clock(st.time)], ["Schiffe gebaut", st.built], ["Schiffe verloren", st.lost], ["Gegner zerstört", st.kills], ["Erz gefördert", Kit.num(st.mined)]]
	var go := show_menu
	var label := "Zum Menü"
	if fight_id != "":
		var rep := App.campaign.finish_battle(fight_id, fight_defend, outcome, left)
		App.save_campaign()
		if rep.credits > 0:
			rows.append(["Belohnung", "+%d Credits" % rep.credits])
		if rep.sold > 0:
			rows.append(["Überzählige Schiffe verkauft", "+%d Credits" % rep.sold])
		go = show_galaxy
		label = "Zur Galaxiekarte"
	var layer := CanvasLayer.new()
	layer.layer = 8
	var title: String = ["NIEDERLAGE", "RÜCKZUG", "SIEG"][outcome + 1]
	var btns := [[label, Kit.CYAN, go]]
	if fight_id == "":
		var cfg := battle.cfg
		btns.append(["Nochmal", Kit.GREEN, func() -> void:
			cfg.seed = randi() % 9999
			start_battle(cfg)])
	layer.add_child(Dialog.make(title, "", btns, rows, [Kit.RED, Kit.GOLD, Kit.GREEN][outcome + 1]))
	screen = layer
	add_child(layer)
	Sfx.play(["lose", "lose", "win"][outcome + 1])
