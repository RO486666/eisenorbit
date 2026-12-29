class_name Stage
extends Control
## Das Bild hinter dem Menü: die Flotte der eigenen Fraktion vor ihrer Heimatwelt, darüber geht die Sonne auf.
## Alles bewegt sich ganz langsam, so als flöge die Kamera nebenher.

const SUNS := ["gelb", "rot", "blau"]
const FLEETS: Array[Texture2D] = [preload("res://assets/fleet_u.webp"), preload("res://assets/fleet_d.webp"), preload("res://assets/fleet_v.webp"), preload("res://assets/fleet_s.webp")]   ## zuletzt der Schwarm

var faction := -1
var clock := randf() * 60.0
var _space := ColorRect.new()
var _mat := ShaderMaterial.new()
var _planet: Globe
var _sun: Globe
var _front := Control.new()      ## Flotte und vorbeiziehender Staub, vor dem Planeten
var _dust := PackedVector3Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c: Control in [_space, _front]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_mat.shader = preload("res://scripts/view/space.gdshader")
	_mat.set_shader_parameter("nebula", preload("res://assets/nebula.webp"))
	_mat.set_shader_parameter("stars_far", preload("res://assets/stars_0.png"))
	_mat.set_shader_parameter("stars_near", preload("res://assets/stars_1.png"))
	_mat.set_shader_parameter("zoom", 1.0)
	_mat.set_shader_parameter("reach", 1500.0)
	_space.material = _mat
	_front.draw.connect(_paint)
	for i in 46:   # Ort und Nähe
		_dust.append(Vector3(randf(), randf(), randf()))


## Baut das Bild für eine Fraktion auf, s ist der Platz.
func show_fleet(f: int, s: Vector2) -> void:
	if f == faction and s == size:
		return
	faction = f
	size = s
	for g: Globe in [_planet, _sun]:
		if g != null:
			g.queue_free()
	var home := Vector2(s.x * 0.80, s.y * 0.38)
	var r := s.y * 0.40
	var at := home + Vector2(0.62, -0.78) * r
	_sun = Globe.sun(SUNS[f], s.y * 0.09, at)
	_planet = Globe.planet(Catalog.FACTIONS[f].home_look, r, home, home + Vector2(1.0, -1.25) * r, SUNS[f], 1)
	for g: Globe in [_sun, _planet]:
		add_child(g)
	move_child(_front, -1)
	_space.size = s
	_front.size = s
	_mat.set_shader_parameter("view_size", s)
	_mat.set_shader_parameter("sunlight", Globe.FIRE[SUNS[f]][1])


func _process(dt: float) -> void:
	if faction < 0:
		return
	clock += dt
	var cam := Vector2(-clock * 14.0 + faction * 9000.0, faction * 2600.0)
	var sun := cam + _sun.position + _sun.size * 0.5 - size * 0.5
	_mat.set_shader_parameter("cam", cam)
	_mat.set_shader_parameter("suns", [sun, sun])
	_planet.turn(clock)
	_sun.turn(clock)
	_front.queue_redraw()


func _paint() -> void:
	var tex := FLEETS[faction]
	var w := maxf(size.x * 0.73, size.y * 1.45)
	var big := Vector2(w, w * tex.get_height() / tex.get_width())
	var drift := Vector2(sin(clock * 0.21) * 9.0, sin(clock * 0.33) * 5.0)
	_front.draw_texture_rect(tex, Rect2(Vector2(size.x - w * 0.975, size.y * 0.56 - big.y * 0.5) + drift, big), false)
	for d in _dust:   # Staub zieht nach hinten weg, je näher, desto schneller
		var near := 0.25 + d.z * d.z
		var x := fposmod(d.x + clock * 0.035 * near, 1.0) * (size.x + 200.0) - 100.0
		var y := d.y * size.y
		_front.draw_line(Vector2(x, y), Vector2(x - 26.0 * near, y), Color(0.85, 0.93, 1.0, 0.10 + 0.22 * near * d.z), 0.8 + near, true)
