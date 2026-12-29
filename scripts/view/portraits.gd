class_name Portraits
extends SubViewport
## Bilder der Schiffe und Anlagen für Knöpfe und Infotafeln. Sie werden mit derselben Technik gezeichnet wie
## im Gefecht: einmal, wenn sie zum ersten Mal gebraucht werden, und dann aus dieser Tafel genommen.

const CELL := Vector2(208, 128)
const COLS := 9
const ROWS := 8
const LEAN := -0.24          ## Schiffe stehen leicht schräg, so sieht man ihre Seite

static var me: Portraits

var _cells := {}             ## Name + Farbe -> Platz
var _boxes: Array[Vector2] = []
var _hulls := HullBatch.new(900)


func _init() -> void:
	me = self
	size = Vector2i(CELL * Vector2(COLS, ROWS))
	transparent_bg = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	add_child(_hulls)
	_hulls.shine([[Vector2(-90000, -140000)]], Color(1.15, 1.02, 0.84))


## Zeichnet ein Modell so groß wie möglich in ein Feld w mal h um c. skin wie in Kit.SKIN.
static func draw(ci: CanvasItem, sprite_name: String, c: Vector2, w: float, h: float, col := Color.WHITE, skin := 0) -> void:
	if me == null:
		return
	var i := me._place(sprite_name, skin)
	var k := minf(w / me._boxes[i].x, h / me._boxes[i].y)
	ci.draw_texture_rect_region(me.get_texture(), Rect2(c - CELL * k * 0.5, CELL * k), Rect2(Vector2(i % COLS, i / COLS) * CELL, CELL), col)


## Nach einer Pause der App ist der Grafikspeicher vielleicht leer.
func refresh() -> void:
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _place(sprite_name: String, skin: int) -> int:
	var key := [sprite_name, skin]
	if _cells.has(key):
		return _cells[key]
	if _cells.size() >= COLS * ROWS:
		_cells.clear()
		_boxes.clear()
	var i := _cells.size()
	_cells[key] = i
	_boxes.append(CELL)
	_paint()
	return i


func _paint() -> void:
	_hulls.begin()
	for key: Array in _cells:
		var i: int = _cells[key]
		_boxes[i] = _set_up(key[0], key[1], (Vector2(i % COLS, i / COLS) + Vector2(0.5, 0.5)) * CELL)
	_hulls.end()
	refresh()


## Stellt ein Modell auf und gibt zurück, wie viel Platz es braucht.
func _set_up(name: String, skin: int, at: Vector2) -> Vector2:
	if name == "mine":
		for k in 5:
			_hulls.sprite(HullBatch.model(name) + skin, at + Vector2.from_angle(k * TAU / 5.0 - PI / 2) * Vector2(44, 40), k * 0.7, 44.0)
		return Vector2(130, 118)
	if name == "tw_drill":
		_hulls.sprite(HullBatch.model("r_0"), at + Vector2(0, 6), 0.4, 112.0)
		_hulls.sprite(HullBatch.model(name) + skin, at + Vector2(0, -4), -0.5, 74.0)
		return Vector2(118, 116)
	if name.begins_with("tw_"):
		_hulls.sprite(HullBatch.model("n_base") + skin, at + Vector2(0, 6), 0.0, 108.0)
		_hulls.sprite(HullBatch.model(name) + skin, at + Vector2(0, -2), -0.5, 88.0)
		return Vector2(116, 118)
	var idx := HullBatch.model(name)
	var ratio := HullBatch.ratio(idx)
	var box := Vector2(cos(LEAN) + ratio * absf(sin(LEAN)), ratio * cos(LEAN) + absf(sin(LEAN)) + Hulls.TALL[idx] * 0.6)
	var w := minf((CELL.x - 6.0) / box.x, (CELL.y - 6.0) / box.y)
	_hulls.sprite(idx + skin, at + Vector2(0, Hulls.TALL[idx] * w * 0.12), LEAN, w)
	return box * w
