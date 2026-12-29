shader_type canvas_item;
// Einflussgebiete auf der Sternkarte: weiche Flächen in der Farbe des Besitzers mit hellem Rand.
uniform sampler2D owners : filter_linear, repeat_disable;   // Farbe des Besitzers, Alpha 1, wo jemand herrscht
uniform sampler2D smoke : filter_linear, repeat_enable;
uniform vec2 cells = vec2(190.0, 120.0);
uniform float clock = 0.0;
void fragment() {
	vec2 n = texture(smoke, UV * vec2(3.1, 1.9)).rg - 0.5;
	vec2 p = UV + n * 0.012;
	vec4 c = texture(owners, p);
	vec2 e = 1.1 / cells;
	vec4 l = texture(owners, p - vec2(e.x, 0.0)), r = texture(owners, p + vec2(e.x, 0.0));
	vec4 u = texture(owners, p - vec2(0.0, e.y)), d = texture(owners, p + vec2(0.0, e.y));
	float a = smoothstep(0.40, 0.60, c.a);
	float rim = 1.0 - smoothstep(0.0, 0.42, abs(c.a - 0.55));
	float seam = clamp(length(l.rgb * l.a - r.rgb * r.a) + length(u.rgb * u.a - d.rgb * d.a), 0.0, 1.4) * step(0.95, min(min(l.a, r.a), min(u.a, d.a)));
	float veil = texture(smoke, UV * vec2(6.0, 3.6) + vec2(clock * 0.002, 0.0)).g;
	vec3 tint = c.rgb / max(c.a, 0.02);
	COLOR = vec4(tint, a * (0.075 + 0.10 * veil) + rim * 0.42 * step(0.06, c.a) + seam * 0.35);
}
