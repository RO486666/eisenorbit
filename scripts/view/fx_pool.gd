class_name FxPool
extends MultiMeshInstance2D
## Ringpuffer für Partikel. Kosten entstehen nur beim Start, danach animiert der Shader.

enum Mode { SPARK, WAVE, FLASH, SMOKE, WARN }

var _next := 0
var _cap := 0
var _now := 0.0
var _mat: ShaderMaterial

func _init(cap: int, additive := true, fire := false) -> void:
	_cap = cap
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = SpriteBatch.quad()
	multimesh.instance_count = cap
	multimesh.custom_aabb = AABB(Vector3(-20000, -20000, -1), Vector3(40000, 40000, 2))
	for i in cap:
		multimesh.set_instance_transform_2d(i, Transform2D(0, Vector2(0.001, 0.001), 0, Vector2(-9999, -9999)))
		multimesh.set_instance_custom_data(i, Color(0, 0, 0.001, 0))
	texture = Atlas.TEX
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://scripts/view/fx.gdshader") if additive else preload("res://scripts/view/fx_mix.gdshader")
	if fire:
		texture = preload("res://assets/fire.webp")
		_mat.shader = preload("res://scripts/view/fire.gdshader")
	_mat.set_shader_parameter("rects", SpriteBatch.rect_uniform())
	_mat.set_shader_parameter("atlas_size", Atlas.SIZE)
	material = _mat

func advance(dt: float) -> void:
	_now = fmod(_now + dt, 1024.0)
	_mat.set_shader_parameter("now", _now)

func emit(idx: int, p: Vector2, rot: float, w: float, c: Color, life: float, mode := Mode.SPARK, travel := 0.0, h := 0.0) -> void:
	var i := _next
	_next = (_next + 1) % _cap
	if h <= 0.0:
		var s := Atlas.RECTS[idx].size
		h = w * s.y / s.x
	multimesh.set_instance_transform_2d(i, Transform2D(rot, Vector2(w, h), 0.0, p))
	multimesh.set_instance_color(i, Color(c.r, c.g, c.b, idx + 256.0 * mode))
	var t := floorf(_now)
	# Weg in Einheiten der eigenen Breite, weil die Transformation mitskaliert.
	multimesh.set_instance_custom_data(i, Color(t, _now - t, life, travel / w))


## Feuerball aus einem Pool mit fire = true. from und to: welcher Teil der Bilder läuft, 0 Blitz, 0.5 Glut, 1 Rauch.
func blaze(p: Vector2, w: float, life: float, from := 0.0, to := 1.0, light := 1.0, rot := 0.0, travel := 0.0) -> void:
	var i := _next
	_next = (_next + 1) % _cap
	multimesh.set_instance_transform_2d(i, Transform2D(rot, Vector2(w, w), 0.0, p))
	multimesh.set_instance_color(i, Color(light, randi() % 2, from, to))
	var t := floorf(_now)
	multimesh.set_instance_custom_data(i, Color(t, _now - t, life, travel / w))
