class_name PlanetCard
extends Control
## Steckbrief eines Planeten: Landschaft, Wetter, Gefahren und wer am Boden sitzt.

signal land(info: WorldInfo)
signal closed

const WIDE := 384.0
const TEMPLES := {"union": Atlas.IC_EM_UNION, "dominat": Atlas.IC_EM_DOMINAT, "vael": Atlas.IC_EM_VAEL, "schwarm": Atlas.IC_MINE}

var info: WorldInfo
var owner_name := ""
var owner_col := Kit.NEUTRAL
var bonus := ""              ## was er im Weltraum bringt
var why := ""                ## warum man gerade nicht landen kann, leer: Man kann.
var supply := 0
var fighting := false        ## Hier kämpfen schon eigene Truppen.
var _ball: Globe
var _go: UiButton
var _shut: UiButton


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_go = UiButton.new("Landen", -1, func() -> void: land.emit(info))
	_go.accent = Kit.AMBER
	_go.lamp = true
	add_child(_go)
	_shut = UiButton.new("", Atlas.IC_CLOSE, close)
	_shut.accent = Kit.LINE
	add_child(_shut)


## Die Lage am Himmel ändert sich, während der Steckbrief offen ist.
func renew(now: String) -> void:
	if visible and now != why:
		why = now
		_go.disabled = why != ""
		queue_redraw()


func close() -> void:
	visible = false
	closed.emit()


## sun: in welche Richtung das Licht kommt
func open(w: WorldInfo, sun: Vector2, kind: String) -> void:
	info = w
	if _ball != null:
		_ball.queue_free()
	var at := Vector2(WIDE - 72, 84)
	_ball = Globe.planet(w.look, 46.0 if w.land() != WorldInfo.Land.NONE else 36.0, at, at + sun * 100.0, kind, w.number)
	add_child(_ball)
	visible = true
	_go.visible = w.held()
	_go.disabled = why != ""
	_go.caption = "Zu den Truppen" if fighting else "Landen"
	# Bis zu den Gefahren 324, je Gefahr eine Zeile, dann die Garnison mit Taste.
	size = Vector2(WIDE, 352.0 + maxf(1.0, w.dangers.size()) * 42.0 + (202.0 if w.held() else 36.0))
	_shut.position = Vector2(8, 8)
	_shut.size = Vector2(34, 34)
	_go.position = Vector2(16, size.y - 70)
	_go.size = Vector2(WIDE - 32, 54)
	queue_redraw()


func _process(_dt: float) -> void:
	if visible and _ball != null:
		_ball.turn(Time.get_ticks_msec() * 0.006)


func _draw() -> void:
	if info == null:
		return
	var full := Rect2(Vector2.ZERO, size)
	for i in 2:
		Kit.glass(self, full, owner_col)
	var w := WIDE - 32.0
	Kit.text(self, info.name, Vector2(50, 38), 32, Kit.TEXT, 0, Kit.TITLE, WIDE - 180)
	Kit.text(self, info.type(), Vector2(18, 72), 21, Kit.ICE, 0, Kit.BOLD)
	Kit.text(self, owner_name, Vector2(18, 97), 17, owner_col.lightened(0.25), 0, Kit.BOLD)
	Kit.text(self, bonus, Vector2(18, 118), 15, Kit.DIM, 0, Kit.FONT, WIDE - 150)
	Kit.paragraph(self, info.about(), Rect2(18, 138, w, 44), 16, Kit.TEXT)
	var y := 186.0
	for row: Array in [["Größe", ["Kleine Welt", "Mittlere Welt", "Große Welt"][info.extent() - 1]], ["Temperatur", "%d °C" % info.heat], ["Schwerkraft", ("%.1f g" % info.gravity).replace(".", ",")], ["Luft", info.air()]]:
		draw_rect(Rect2(16, y, w, 24), Color(1, 1, 1, 0.045))
		Kit.text(self, row[0], Vector2(26, y + 18), 16, Kit.DIM)
		Kit.text(self, row[1], Vector2(WIDE - 26, y + 18), 16, Kit.TEXT, 2, Kit.BOLD)
		y += 27.0
	y += 22.0
	_head("GEFAHREN", y, Kit.GOLD)
	y += 8.0
	if info.dangers.is_empty():
		Kit.text(self, "Keine bekannt", Vector2(26, y + 20), 16, Kit.GREEN)
		y += 42.0
	for d in info.dangers:
		_sign(d, Vector2(35, y + 20))
		Kit.text(self, WorldInfo.DANGERS[d][0], Vector2(60, y + 17), 17, Kit.TEXT, 0, Kit.BOLD)
		Kit.text(self, WorldInfo.DANGERS[d][1], Vector2(60, y + 34), 14, Kit.DIM)
		y += 42.0
	y += 20.0
	_head("GARNISON", y, Kit.RED if info.held() else Kit.GREEN)
	y += 8.0
	if not info.held():
		var say := "Hier kann niemand landen" if info.land() == WorldInfo.Land.NONE else "Deine Heimatwelt" if info.mine else "Am Boden erobert" if info.taken else "Keine. Der Planet ergibt sich der Flotte"
		Kit.text(self, say, Vector2(26, y + 20), 16, Kit.DIM if info.land() == WorldInfo.Land.NONE else Kit.GREEN)
		return
	Kit.icon(self, TEMPLES[info.folk], Vector2(42, y + 24), 38, Kit.RED.lightened(0.3))
	Kit.text(self, WorldInfo.FOLK[info.folk], Vector2(72, y + 20), 19, Kit.TEXT, 0, Kit.BOLD)
	Kit.text(self, "Besatzung %s%s" % [info.grade(), ", nach deinem Angriff geschwächt" if info.tries > 0 else ""], Vector2(72, y + 39), 15, Kit.DIM)
	y += 50.0
	var cw := w / 3.0
	for i in 3:
		var cell: Array = [[str(info.heads()), "Kämpfer" if info.folk != "schwarm" else "Mutanten"], [str(info.tanks()), "Panzer" if info.folk != "schwarm" else "Bestien"], ["4 + 1", "Flaggen, Brutnest" if info.folk == "schwarm" else "Flaggen, Fabrik"]][i]
		draw_rect(Rect2(16 + i * cw, y, cw - 4, 46), Color(1, 1, 1, 0.06))
		Kit.text(self, cell[0], Vector2(16 + (i + 0.5) * cw - 2, y + 22), 21, Kit.TEXT, 1, Kit.BOLD)
		Kit.text(self, cell[1], Vector2(16 + (i + 0.5) * cw - 2, y + 39), 13, Kit.DIM, 1)
	y += 66.0
	Kit.text(self, why if why != "" else "Deine Flotte wirft %s Nachschub ab" % Kit.num(supply), Vector2(WIDE * 0.5, y), 15, Kit.GOLD if why != "" else Kit.GREEN, 1, Kit.FONT, w)


func _head(s: String, y: float, col: Color) -> void:
	Kit.text(self, s, Vector2(18, y), 15, col, 0, Kit.BOLD)
	var from := 26.0 + Kit.text_w(s, 15, Kit.BOLD)
	draw_line(Vector2(from, y - 5), Vector2(WIDE - 18, y - 5), Color(col, 0.35), 1.0)


## Kleines Zeichen je Gefahr, selbst gemalt.
func _sign(d: String, c: Vector2) -> void:
	var col := Kit.GOLD
	draw_circle(c, 15.0, Color(col, 0.14))
	match d:
		"sturm":
			for i in 3:
				draw_arc(c + Vector2(0, -6 + i * 6), 8.0 - i * 1.5, PI * 1.1, PI * 1.95, 10, col, 2.0, true)
		"nebel":
			for i in 4:
				var half := [6.0, 9.0, 8.0, 5.0][i] as float
				draw_line(c + Vector2(-half, -7 + i * 4.6), c + Vector2(half, -7 + i * 4.6), col, 2.0, true)
		"dunkel":
			draw_circle(c, 8.5, col)
			draw_circle(c + Vector2(4.5, -2.5), 7.5, Color(0.12, 0.12, 0.12))
		"truemmer":
			draw_line(c + Vector2(9, -9), c + Vector2(-1, 1), Color(col, 0.6), 2.0, true)
			draw_line(c + Vector2(4, -10), c + Vector2(-4, -2), Color(col, 0.35), 2.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 2), c + Vector2(-2, -2), c + Vector2(3, 3), c + Vector2(-1, 9), c + Vector2(-7, 8)]), col)
		"minen":
			draw_circle(c, 5.0, col)
			for i in 8:
				var a := i * TAU / 8.0
				draw_line(c + Vector2.from_angle(a) * 5.0, c + Vector2.from_angle(a) * 10.0, col, 2.0, true)
