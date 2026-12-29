shader_type canvas_item;
// Dunkelt ab, was außerhalb der eigenen Sensoren liegt.
uniform sampler2D sight : filter_linear, repeat_disable;
uniform vec2 field = vec2(5000.0, 3000.0);
uniform vec2 border = vec2(1500.0);   // Überstand, damit am Kartenrand keine Kante steht
void fragment() {
	vec2 p = (UV * (field + border * 2.0) - border) / field;
	float s = texture(sight, clamp(p, 0.0, 1.0)).r;
	COLOR = vec4(0.0, 0.004, 0.012, (1.0 - smoothstep(0.02, 0.30, s)) * 0.62);
}
