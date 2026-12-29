class_name Globe
extends ColorRect
## Ein Himmelskörper: drehender Planet, Sonne oder schwarzes Loch, ganz im Shader gerechnet.

const AIR := {"terra": Color(0.45, 0.72, 1.0), "ocean": Color(0.35, 0.8, 1.0), "jungle": Color(0.75, 0.55, 1.0), "lava": Color(1.0, 0.45, 0.2),
	"ash": Color(0.9, 0.5, 0.4), "gas": Color(1.0, 0.8, 0.55), "storm": Color(0.5, 0.75, 1.0), "rust": Color(1.0, 0.68, 0.45),
	"moon": Color(0.6, 0.62, 0.68), "ice": Color(0.75, 0.92, 1.0), "city": Color(0.6, 0.72, 0.95)}
const HAZE := {"moon": 0.25, "rust": 0.6, "ash": 0.7}
const CLOUDS := {"terra": 1.0, "ocean": 1.0, "jungle": 0.7, "city": 0.35, "rust": 0.12}
const LIGHT := {"gelb": Color(1.0, 0.95, 0.86), "rot": Color(1.0, 0.80, 0.68), "blau": Color(0.88, 0.95, 1.0), "loch": Color(1.0, 0.86, 0.78)}
## heiß, mittel, kühl
const FIRE := {
	"gelb": [Color(1.0, 0.95, 0.74), Color(1.0, 0.66, 0.18), Color(0.80, 0.22, 0.04)],
	"rot": [Color(1.0, 0.72, 0.36), Color(0.95, 0.30, 0.08), Color(0.42, 0.05, 0.02)],
	"blau": [Color(0.95, 0.99, 1.0), Color(0.45, 0.74, 1.0), Color(0.12, 0.28, 0.80)],
	"loch": [Color(1.0, 0.93, 0.80), Color(1.0, 0.52, 0.18), Color(0.45, 0.14, 0.55)]}

var mat := ShaderMaterial.new()
var pace := 0.0
var from := 0.0
var star := false
var span := 1.35
var sick := false            ## angefressen
var _clouds := 0.0


static func planet(look: String, r: float, at: Vector2, sun: Vector2, kind: String, number := 0) -> Globe:
	var g := Globe.new()
	g.mat.shader = preload("res://scripts/view/planet.gdshader")
	var ring := look == "gas" or (look == "storm" and number % 3 == 0)
	g.span = 2.15 if ring else 1.35
	g.mat.set_shader_parameter("surface", load("res://assets/world_%s.webp" % look))
	g.mat.set_shader_parameter("sky", preload("res://assets/clouds.webp"))
	g.mat.set_shader_parameter("air", AIR[look])
	g.mat.set_shader_parameter("haze", HAZE.get(look, 0.85))
	g._clouds = CLOUDS.get(look, 0.0)
	g.mat.set_shader_parameter("clouds", g._clouds)
	g.mat.set_shader_parameter("ring", 1.0 if ring else 0.0)
	g.mat.set_shader_parameter("tilt", -0.42 + fmod(number * 0.37, 0.84))
	g.mat.set_shader_parameter("sun_dir", (sun - at).normalized())
	g.mat.set_shader_parameter("sun_col", LIGHT[kind])
	g.pace = 0.0042 + fmod(number * 0.0013, 0.003)
	g.from = fmod(number * 0.318, 1.0)
	g._finish(r, at)
	return g


static func sun(kind: String, r: float, at: Vector2) -> Globe:
	var g := Globe.new()
	g.star = true
	g.span = 3.0 if kind == "loch" else 4.4
	g.mat.shader = preload("res://scripts/view/hole.gdshader") if kind == "loch" else preload("res://scripts/view/star.gdshader")
	for i in 3:
		g.mat.set_shader_parameter(["hot", "mid", "cool"][i], FIRE[kind][i])
	g._finish(r, at)
	return g


func _finish(r: float, at: Vector2) -> void:
	mat.set_shader_parameter("rough", preload("res://assets/noise.png"))
	mat.set_shader_parameter("span", span)
	material = mat
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(r, r) * 2.0 * span
	position = at - size * 0.5
	turn(0.0)


func turn(clock: float) -> void:
	if star:
		mat.set_shader_parameter("now", clock)
	else:
		mat.set_shader_parameter("spin", from + clock * pace)


## Wie weit der Schwarm ihn schon gefressen hat, 0 bis 1.
func gnaw(f: float, clock: float) -> void:
	sick = f > 0.0
	mat.set_shader_parameter("eaten", f)
	mat.set_shader_parameter("now", clock)
	if f > 0.0:
		mat.set_shader_parameter("clouds", _clouds * clampf(1.0 - f * 3.0, 0.0, 1.0))


func own(c: Color, strength: float) -> void:
	mat.set_shader_parameter("owner", Color(c, strength))
