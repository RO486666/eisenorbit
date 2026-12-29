shader_type canvas_item;
render_mode blend_add;
// Planetenschild: durchscheinende Kuppel mit Wabenmuster, Treffer laufen als Welle darüber.
uniform vec4 tint : source_color = vec4(0.3, 0.8, 1.0, 1.0);
uniform float power = 1.0;          // Ladung 0..1
uniform float show = 1.0;           // Auf- und Abbau 0..1
uniform float now = 0.0;
uniform vec4 hits[4];               // Richtung xy, Alter z (0..1), w = belegt

float comb(vec2 p) {                // Abstand zum Rand der Wabe
	p.x *= 1.1547;
	p.y += mod(floor(p.x), 2.0) * 0.5;
	p = abs(fract(p) - 0.5);
	return abs(max(p.x * 1.5 + p.y, p.y * 2.0) - 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float z = sqrt(max(0.0, 1.0 - r * r));
	vec2 q = p / (0.35 + 0.65 * z);              // Waben wölben sich zum Rand
	float line = 1.0 - smoothstep(0.02, 0.11, comb(q * 7.0));
	float rim = pow(r, 7.0);
	float wave = 0.5 + 0.5 * sin(now * 1.3 + r * 9.0 + p.y * 3.0);
	float a = rim * 0.62 + line * (0.05 + 0.20 * r * r) * (0.5 + 0.5 * wave) + 0.035;
	for (int i = 0; i < 4; i++) {
		if (hits[i].w > 0.5) {
			float d = distance(p, hits[i].xy * 0.93);
			float t = hits[i].z;
			float ring = exp(-pow((d - t * 0.85) * 9.0, 2.0));
			a += (1.0 - t) * (ring * (0.18 + 0.7 * line) + 0.34 * exp(-d * d * 30.0) * (1.0 - t));
		}
	}
	a = min(a, 0.95) * (0.45 + 0.55 * power) * show * (1.0 - smoothstep(0.985, 1.0, r));
	// Beim Aufbau wächst die Kuppel von unten nach oben.
	a *= smoothstep(-0.12, 0.05, show * 2.3 - 1.12 + p.y);
	COLOR = vec4(mix(tint.rgb, vec3(1.0), clamp(a * 0.55, 0.0, 0.7)), 1.0) * a;
	COLOR.a = 1.0;
}
