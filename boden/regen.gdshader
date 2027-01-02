shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Regen, Schnee oder Staub wandert ohne Rechenzeit um die Kamera mit.
uniform vec3 center;
uniform vec3 fall = vec3(3.0, -32.0, 1.0);
uniform vec4 color : source_color = vec4(0.7, 0.8, 0.95, 0.35);
uniform vec3 stretch = vec3(0.022, 0.9, 0.022);
const vec3 BOX = vec3(90.0, 34.0, 90.0);

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 at = mod(base + fall * TIME - center, BOX) - BOX * 0.5 + center;
	at.y += BOX.y * 0.5;
	vec3 dir = normalize(fall);
	vec3 side = normalize(cross(dir, vec3(0.3, 0.1, 1.0)));
	vec3 p = at + side * VERTEX.x * stretch.x + dir * VERTEX.y * stretch.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
