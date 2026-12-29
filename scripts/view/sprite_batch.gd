class_name SpriteBatch
extends MultiMeshInstance2D
## Fester Puffer für viele Bilder pro Frame: begin(), put()..., end().

const STRIDE := 16
const BAR := 9000.0
## Auf die Bildnummer addiert, je Farbe einmal: 0 Blau, 1 Rot, 2 Grün, 3 Orange, 4 Violett, 5 Weiß, 6 Rosa, 7 Türkis, 8 Säure (Schwarm).
const SKIN := 100      ## je Mannschaftsfarbe. Alles muss unter 2048 bleiben: Die Grafikkarte bekommt halbe Genauigkeit, darüber fehlt jede zweite Zahl.
## Graues, durchscheinendes Bild eines Schiffs, das noch im Hyperraum wartet.
const GHOST := 1024

static var _quad: ArrayMesh
static var _sizes := PackedVector2Array()

var _buf := PackedFloat32Array()
var _n := 0
var _cap := 0
var most := 0          ## so weit darf der Puffer wachsen, wenn er nicht reicht. 0: gar nicht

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
func sprite(idx: int, p: Vector2, rot: float, w: float, c := Color.WHITE, _flash := 0.0, _damage := 0.0) -> void:
	var s := _sizes[idx]
	put(idx, p, rot, w, w * s.y / s.x, c)

func end() -> void:
	multimesh.visible_instance_count = _n
	if _n > 0:
		RenderingServer.multimesh_set_buffer(multimesh.get_rid(), _buf)
	if _n >= _cap and _cap < most:   # ab dem nächsten Bild ist mehr Platz
		_cap = mini(most, _cap * 2)
		_buf.resize(_cap * STRIDE)
		multimesh.instance_count = _cap
		RenderingServer.multimesh_set_buffer(multimesh.get_rid(), _buf)
