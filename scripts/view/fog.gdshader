shader_type canvas_item;
// Kampfnebel: klar, wo gerade jemand hinsieht, dunkel, wo schon jemand war, sonst dichter Rauch.
uniform sampler2D sight : filter_linear, repeat_disable;
uniform sampler2D known : filter_linear, repeat_disable;   // Alpha: schon erkundet
uniform sampler2D smoke : filter_linear, repeat_enable;
uniform vec2 field = vec2(5000.0, 3000.0);
uniform vec2 border = vec2(1500.0);   // Überstand, damit am Kartenrand keine Kante steht
uniform float clock = 0.0;
uniform vec3 tint = vec3(0.075, 0.12, 0.18);
void fragment() {
	vec2 w = UV * (field + border * 2.0) - border;
	vec2 n = texture(smoke, w / 2600.0 + vec2(clock * 0.0016, clock * -0.0009)).rg;
	float m = texture(smoke, w / 900.0 - vec2(clock * 0.0031, clock * 0.0012)).g;
	vec2 p = (w + (n - 0.5) * 420.0 + (m - 0.5) * 120.0) / field;   // ausgefranster Rand
	float s = smoothstep(0.03, 0.30, texture(sight, clamp(w / field, 0.0, 1.0)).r);
	float k = smoothstep(0.30, 0.75, texture(known, clamp(p, 0.0, 1.0)).a);
	k = max(k, s);
	float big = texture(smoke, w / 9000.0 + vec2(clock * -0.0005, clock * 0.0004)).r;
	float veil = big * 0.55 + n.r * 0.30 + m * 0.15;
	vec3 fog = tint * (0.16 + 0.85 * smoothstep(0.35, 0.85, veil));
	COLOR = vec4(mix(fog, vec3(0.0, 0.004, 0.012), k), mix(0.985, 0.58 * (1.0 - s), k));
}
