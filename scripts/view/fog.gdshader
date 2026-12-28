shader_type canvas_item;
// Dunkelt ab, was außerhalb der eigenen Sensoren liegt.
uniform sampler2D sight : filter_linear;
void fragment() {
	float s = texture(sight, UV).r;
	COLOR = vec4(0.0, 0.004, 0.012, (1.0 - smoothstep(0.02, 0.30, s)) * 0.62);
}
