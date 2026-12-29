class_name SpriteBatch
extends MultiMeshInstance2D
## Fester Puffer für viele Bilder pro Frame: begin(), put()..., end().

const STRIDE := 16
const BAR := 9000.0
## Auf die Bildnummer addiert, je Farbe einmal: 0 Blau, 1 Rot, 2 Grün, 3 Orange, 4 Violett, 5 Weiß, 6 Rosa, 7 Türkis.
const SKIN := 256
## Graues, durchscheinendes Bild eines Schiffs, das noch im Hyperraum wartet.
const GHOST := 2048
## Dieselben Farben wie in batch.gdshader, für einzelne Bilder in der Oberfläche.
const SKINS: Array[Vector3] = [Vector3(0, 0.5, 1), Vector3(1, 0, 0), Vector3(0.05, 0.80, 0.14), Vector3(1, 0.46, 0),
	Vector3(0.62, 0.12, 1), Vector3(0.80, 0.86, 0.95), Vector3(1, 0.22, 0.72), Vector3(0, 0.86, 0.68)]

static var _quad: ArrayMesh
static var _sizes := PackedVector2Array()

var _buf := PackedFloat32Array()
var _n := 0
var _cap := 0

static func quad() -> ArrayMesh:
	if _quad == null:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-.5, -.5), Vector2(.5, -.5), Vector2(.5, .5), Vector2(-.5, .5)])
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_quad = ArrayMesh.new()
		_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _quad

static func rect_uniform() -> PackedVector4Array:
	var out := PackedVector4Array()
	for r in Atlas.RECTS:
		out.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	while out.size() < 160:
		out.append(Vector4.ZERO)
	return out

func _init(cap: int, additive := false) -> void:
	_cap = cap
	_buf.resize(cap * STRIDE)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad()
	multimesh.instance_count = cap
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-20000, -20000, -1), Vector3(40000, 40000, 2))
	texture = Atlas.TEX
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view/batch_add.gdshader") if additive else preload("res://scripts/view/batch.gdshader")
	m.set_shader_parameter("rects", rect_uniform())
	m.set_shader_parameter("atlas_size", Atlas.SIZE)
	if not additive:
		var g := Atlas.RECTS[Atlas.GRIME].grow(-1.0)
		m.set_shader_parameter("grime", Vector4(g.position.x / Atlas.SIZE.x, g.position.y / Atlas.SIZE.y, g.size.x / Atlas.SIZE.x, g.size.y / Atlas.SIZE.y))
	material = m
	if _sizes.is_empty():
		for r in Atlas.RECTS:
			_sizes.append(r.size)

func begin() -> void:
	_n = 0

## Bild mit Breite w, Höhe h (Pixel der Welt), Drehung und Farbe.
func put(idx: float, p: Vector2, rot: float, w: float, h: float, c: Color, y := 0.0, z := 0.0, q := 0.0) -> void:
	if _n >= _cap:
		return
	var i := _n * STRIDE
	_n += 1
	var co := cos(rot)
	var si := sin(rot)
	_buf[i] = co * w
	_buf[i + 1] = -si * h
	_buf[i + 3] = p.x
	_buf[i + 4] = si * w
	_buf[i + 5] = co * h
	_buf[i + 7] = p.y
	_buf[i + 8] = c.r
	_buf[i + 9] = c.g
	_buf[i + 10] = c.b
	_buf[i + 11] = c.a
	_buf[i + 12] = idx
	_buf[i + 13] = y
	_buf[i + 14] = z
	_buf[i + 15] = q

## Bild in Originalproportion, Breite w.
func sprite(idx: int, p: Vector2, rot: float, w: float, c := Color.WHITE, flash := 0.0, damage := 0.0) -> void:
	var s := _sizes[idx & 255]
	put(idx, p, rot, w, w * s.y / s.x, c, flash, damage)

## Abgebrochenes Stück eines Schiffs von a bis b (0 Heck, 1 Bug), heat lässt die Kante glühen.
func wreck(idx: int, p: Vector2, rot: float, w: float, alpha: float, heat: float, a: float, b: float) -> void:
	var s := _sizes[idx & 255]
	put(idx, p, rot, w, w * s.y / s.x, Color(1, 1, 1, alpha), -heat - 0.01, a, b)

func end() -> void:
	multimesh.visible_instance_count = _n
	if _n > 0:
		RenderingServer.multimesh_set_buffer(multimesh.get_rid(), _buf)
