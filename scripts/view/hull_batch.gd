class_name HullBatch
extends SpriteBatch
## Wie SpriteBatch, aber mit Höhe: zeichnet die Modelle aus Hulls schräg von oben, von der Sonne beleuchtet.

const LIGHTS := 6
const FLAT := 0.762   ## Verkürzung nach hinten beim schrägen Blick, wie in hull.gdshader
const HIGH := 0.85 * FLAT   ## um so viel rückt nach oben, was höher liegt
const TURRET: int = Hulls.NAMES["n_turm0"]   ## Kugelturm, danach die Türme mit einem, zwei und drei Rohren

var least := 0.0      ## kleinere Türme fallen weg, man sähe sie nicht


func _init(cap: int) -> void:
	super(cap)
	texture = Hulls.COLOR
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view/hull.gdshader")
	m.set_shader_parameter("shape", Hulls.SHAPE)
	m.set_shader_parameter("rough", preload("res://assets/noise.png"))
	var spots := PackedVector4Array()
	var traits := PackedVector4Array()
	var kinds := {"u": 0.0, "d": 1.0, "v": 2.0, "n": 0.0, "r": 3.0, "s": 4.0}
	for n: String in Hulls.NAMES:
		var i: int = Hulls.NAMES[n]
		var r := Hulls.RECTS[i]
		spots.append(Vector4(r.position.x / Hulls.SIZE.x, r.position.y / Hulls.SIZE.y, r.size.x / Hulls.SIZE.x, r.size.y / Hulls.SIZE.y))
		traits.append(Vector4(Hulls.TALL[i], kinds[n[0]], 0, 0))
	m.set_shader_parameter("rects", spots)
	m.set_shader_parameter("traits", traits)
	material = m


## Nummer des Modells zu einem Bauplan.
static func model(sprite_name: String) -> int:
	return Hulls.NAMES["n_mine" if sprite_name == "mine" else sprite_name.replace("tw_", "n_")]


## Sonnen des Systems in Weltkoordinaten.
func shine(suns: Array, light: Color) -> void:
	var at := PackedVector2Array([suns[0][0], suns[-1][0]])
	material.set_shader_parameter("suns", at)
	material.set_shader_parameter("sunlight", Vector3(light.r, light.g, light.b) * 1.62)


## gaze: wohin die Türme zeigen, trained: wie weit sie sich dorthin gedreht haben, at: das Ziel selbst,
## lost: abgeschossene Trefferzonen.
func sprite(idx: int, p: Vector2, rot: float, w: float, c := Color.WHITE, flash := 0.0, damage := 0.0, gaze := 0.0, trained := 0.0, at := Vector2.INF, lost := 0) -> void:
	put(idx, p, rot, w, w * ratio(idx), c, flash, damage, lost)
	var no := idx % 1024 % SKIN
	var list: PackedFloat32Array = Hulls.TURRETS[no]
	if list.is_empty():
		return
	var fore := Vector2.from_angle(rot)
	var side := fore.orthogonal() * -1.0
	for i in range(0, list.size(), 6):
		var big := list[i + 3] * w
		if big < least or lost != 0 and torn_off(list[i], lost):
			continue
		var off := fore * (list[i] * w) + side * (list[i + 1] * w)
		var turn := rot + (0.0 if list[i + 4] > 0.0 else PI)
		if trained > 0.0:
			turn = lerp_angle(turn, gaze if at == Vector2.INF else gaze + angle_difference((at - p).angle(), (at - p - off).angle()), trained)
		var pic := TURRET + int(list[i + 5])
		put(pic + idx - no, p + lay(off) - Vector2(0, list[i + 2] * w * HIGH), turn, big, big * ratio(pic), c, flash, damage)


## Sitzt dieser Turm auf einer abgeschossenen Zone? x: Platz vom Heck (-0,5) zum Bug (0,5).
static func torn_off(x: float, lost: int) -> bool:
	for z in 4:
		if lost >> z & 1 and absf(x - Unit.PART_AT[z] / 1.12) < 0.085:
			return true
	return false


func wreck(idx: int, p: Vector2, rot: float, w: float, alpha: float, heat: float, a: float, b: float) -> void:
	put(idx, p, rot, w, w * ratio(idx), Color(1, 1, 1, alpha), -heat - 0.01, a, b)


## Ein Ort auf dem Schiff, vom Mittelpunkt aus, so wie ihn der schräge Blick zeigt.
static func lay(off: Vector2) -> Vector2:
	return Vector2(off.x, off.y * FLAT)


static func ratio(idx: int) -> float:
	var s := Hulls.RECTS[idx % 1024 % SpriteBatch.SKIN].size
	return s.y / s.x
