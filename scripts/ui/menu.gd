class_name Menu
extends CanvasLayer
## Startbild. Dahinter läuft ein Gefecht KI gegen KI.

signal play(cfg: Dictionary)
signal open_galaxy()

const MAPS := [["Klein", "rand"], ["Mittel", "anker"], ["Groß", "thron"]]

var root := Control.new()
var page := "start"
var map_i := 1
var btns: Array[Control] = []

func _ready() -> void:
	layer = 5
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.draw.connect(_paint)
	add_child(root)
	get_viewport().size_changed.connect(_build)
	_build()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if page == "start":
			get_tree().quit()
		else:
			_go("start")

func _go(p: String) -> void:
	page = p
	_build()

func _btn(text: String, r: Rect2, f: Callable, col := Kit.CYAN, on := false, sub := "", big := false) -> void:
	var b := UiButton.new(text, -1, f)
	b.accent = col
	b.active = on
	b.sub = sub
	b.big = big
	b.position = r.position
	b.size = r.size
	btns.append(b)
	root.add_child(b)

func _build() -> void:
	for b in btns:
		b.queue_free()
	btns.clear()
	var s := get_viewport().get_visible_rect().size
	var x := App.margins().x + 60
	var y := 262.0
	var w := 380.0
	var lv: int = App.settings.level
	match page:
		"start":
			if App.campaign != null and App.campaign.result == 0:
				_btn("Feldzug fortsetzen", Rect2(x, y, w, 72), func() -> void: open_galaxy.emit(), Kit.CYAN, true, "Runde %d, %d Systeme" % [App.campaign.round_no, App.campaign.owned(0).size()], true)
				y += 84
			_btn("Neuer Feldzug", Rect2(x, y, w, 62), _go.bind("new"), Kit.CYAN, false, "", true)
			_btn("Schnelles Gefecht", Rect2(x, y + 74, w, 62), _go.bind("quick"), Kit.CYAN, false, "", true)
			_btn("Einstellungen", Rect2(x, y + 148, w, 54), _go.bind("set"), Kit.LINE)
		"new", "quick":
			for i in 3:
				_btn(AiCommander.LEVELS[i].title, Rect2(x + i * 130, y + 24, 120, 56), func() -> void:
					App.settings.level = i
					App.save_settings()
					_build(), [Kit.GREEN, Kit.CYAN, Kit.RED][i], lv == i)
			if page == "quick":
				for i in 3:
					_btn(MAPS[i][0], Rect2(x + i * 130, y + 116, 120, 56), func() -> void:
						map_i = i
						_build(), Kit.CYAN, map_i == i)
				_btn("Gefecht starten", Rect2(x, y + 196, w, 68), _quick, Kit.GREEN, true, "", true)
			else:
				_btn("Feldzug starten", Rect2(x, y + 150, w, 68), _new, Kit.GREEN, true, "", true)
			_btn("Zurück", Rect2(x, y + 284, 160, 50), _go.bind("start"), Kit.LINE)
		"set":
			var opts := [["sound", "Töne"], ["music", "Musik"], ["haptics", "Vibration"], ["effects", "Volle Effekte"], ["tips", "Tipps im Gefecht"]]
			for i in opts.size():
				var k: String = opts[i][0]
				_btn("%s: %s" % [opts[i][1], "an" if App.settings[k] else "aus"], Rect2(x, y + i * 60, w, 52), func() -> void:
					App.settings[k] = not App.settings[k]
					App.save_settings()
					Sfx.music()
					_build(), Kit.CYAN, App.settings[k])
			_btn("Zurück", Rect2(x, y + 312, 160, 50), _go.bind("start"), Kit.LINE)
	root.queue_redraw()

func _paint() -> void:
	var s := root.size
	var x := App.margins().x + 60
	for i in 24:
		root.draw_rect(Rect2(i * 34, 0, 34, s.y), Color(0.0, 0.01, 0.03, 0.80 * (1.0 - i / 24.0)))
	Kit.text(root, "EISENORBIT", Vector2(x - 3, 150), 68, Kit.TEXT, 0, Kit.TITLE)
	root.draw_rect(Rect2(x, 170, 380, 4), Kit.CYAN)
	Kit.text(root, "Kämpfe um jedes Sternsystem", Vector2(x, 206), 21, Kit.DIM)
	if page == "new" or page == "quick":
		Kit.text(root, "Schwierigkeit", Vector2(x, 276), 17, Kit.DIM)
		if page == "quick":
			Kit.text(root, "Kartengröße", Vector2(x, 368), 17, Kit.DIM)
		elif App.campaign != null and App.campaign.result == 0:
			Kit.text(root, "Der laufende Feldzug wird dabei ersetzt.", Vector2(x, 384), 16, Kit.GOLD)

func _new() -> void:
	App.campaign = Campaign.start(App.settings.level)
	App.save_campaign()
	open_galaxy.emit()

func _quick() -> void:
	var f := PackedInt32Array([1, 1, 2, 0, 0, 0, 0, 0])
	play.emit({"sector": Campaign.sector(MAPS[map_i][1]), "seed": randi() % 9999, "fleets": [f, f.duplicate()], "level": App.settings.level, "profile": randi() % 3, "title": "Schnelles Gefecht"})
