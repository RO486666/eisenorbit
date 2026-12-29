shader_type canvas_item;
render_mode blend_premul_alpha;
// Schwarzes Loch: dunkler Kern, heller Lichtring, wirbelnde Scheibe aus glühendem Gas.
uniform sampler2D rough : repeat_enable, filter_linear_mipmap;
uniform vec3 hot : source_color = vec3(1.0, 0.92, 0.78);
uniform vec3 mid : source_color = vec3(1.0, 0.5, 0.16);
uniform vec3 cool : source_color = vec3(0.45, 0.12, 0.5);
uniform float now = 0.0;
uniform float span = 3.0;

float disk(float d, float ang, float lod) {
	float turn = now * 0.05 / (0.35 + d * d * 0.35);
	float s = textureLod(rough, vec2(ang * 2.0 + d * 0.55 - turn, d * 0.42), lod).r * 0.65
		+ textureLod(rough, vec2(ang * 5.0 + d * 0.9 - turn, d * 1.3), lod).g * 0.55;
	return s * s * smoothstep(1.02, 1.30, d) * smoothstep(2.95, 1.25, d);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * span;
	float rr = length(p);
	// Schräg gesehene Scheibe
	float t = -0.32;
	vec2 q = vec2(p.x * cos(t) - p.y * sin(t), p.x * sin(t) + p.y * cos(t));
	vec2 f = vec2(q.x, q.y / 0.42);
	float d = length(f);
	float lod = log2(max(1.0, fwidth(rr) * 400.0));   // eigene Stufe, sonst Strich an der Winkelnaht
	float g = disk(d, atan(f.y, f.x) / 6.28318, lod);
	float boost = 1.0 - 0.55 * q.x / max(d, 0.4);     // die Seite, die auf uns zukommt, ist heller
	vec3 gas = mix(cool, mid, clamp(g * 1.6, 0.0, 1.0));
	gas = mix(gas, hot, smoothstep(0.45, 1.1, g * boost)) * g * boost * 1.9;
	// Licht von hinter dem Loch wird als Bogen darübergebogen.
	float arc = exp(-abs(rr - 1.10) * 15.0);
	float shimmer = 0.75 + 0.5 * textureLod(rough, vec2(atan(p.y, p.x) / 6.28318 * 3.0 - now * 0.02, 0.2), lod).r;
	vec3 c = mix(mid, hot, 0.65) * arc * shimmer * 1.1;
	float core = smoothstep(1.06, 0.98, rr);
	float front = step(0.0, q.y);
	c += gas * mix(1.0 - core, 1.0, front);
	c += cool * exp(-max(rr - 1.0, 0.0) * 1.7) * 0.30 * (1.0 - core) * smoothstep(span, span * 0.6, rr);
	float cover = max(core, clamp(g * 1.4, 0.0, 0.8) * smoothstep(0.0, 0.2, g));
	COLOR = vec4(c, cover);
}
