class_name Dome
extends ColorRect
## Schild über einem Planeten. Zeigt Ladung und Treffer, blendet beim Auf- und Abbau.

var mat := ShaderMaterial.new()
var show := 0.0
var _hits := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var _next := 0


static func over(at: Vector2, r: float) -> Dome:
	var d := Dome.new()
	d.mat.shader = preload("res://scripts/view/dome.gdshader")
	d.material = d.mat
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.size = Vector2(r, r) * 2.0
	d.position = at - Vector2(r, r)
	d.visible = false
	return d


func hit(angle: float) -> void:
	_hits[_next] = Vector4(cos(angle), sin(angle), 0.0, 1.0)
	_next = (_next + 1) % 4


func tick(gen: Unit, clock: float, dt: float) -> void:
	show = move_toward(show, 1.0 if gen != null else 0.0, dt * (1.1 if gen != null else 2.4))
	visible = show > 0.0
	if not visible:
		return
	for i in 4:
		if _hits[i].w > 0.0:
			_hits[i].z += dt * 1.7
			if _hits[i].z >= 1.0:
				_hits[i] = Vector4.ZERO
	mat.set_shader_parameter("hits", _hits)
	mat.set_shader_parameter("now", clock)
	mat.set_shader_parameter("show", show)
	if gen != null:
		mat.set_shader_parameter("tint", BattleView.WARP_TINT[gen.team])
		mat.set_shader_parameter("power", gen.shield / gen.shield_max)
