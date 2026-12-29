shader_type canvas_item;
render_mode blend_premul_alpha;
// Brennende Sonne: kochende Oberfläche, Korona und Protuberanzen.
uniform sampler2D rough : repeat_enable, filter_linear_mipmap;
uniform vec3 hot : source_color = vec3(1.0, 0.93, 0.7);
uniform vec3 mid : source_color = vec3(1.0, 0.6, 0.15);
uniform vec3 cool : source_color = vec3(0.75, 0.16, 0.03);
uniform float now = 0.0;
uniform float span = 3.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * span;
	float rr = length(p);
	vec3 c = vec3(0.0);
	float a = 0.0;
	float ang = atan(p.y, p.x) / 6.28318;
	if (rr < 1.0) {
		float z = sqrt(1.0 - rr * rr);
		vec2 uv = p / (0.55 + z * 0.75) * 0.42;
		vec2 w = texture(rough, uv * 2.0 + vec2(now * 0.006, now * 0.004)).rb - 0.5;
		float n = texture(rough, uv * 3.1 + w * 0.16 - vec2(now * 0.009, 0.0)).r;
		float v = texture(rough, uv * 9.0 - w * 0.22 + vec2(0.0, now * 0.012)).g;
		float g = texture(rough, uv * 17.0 + w * 0.2).r;
		float heat = 0.18 + z * 0.62 + (n - 0.55) * 0.60 + (v - 0.6) * 0.34 + (g - 0.55) * 0.30;
		c = mix(cool, mid, smoothstep(0.05, 0.52, heat));
		c = mix(c, hot, smoothstep(0.50, 0.95, heat));
		c += hot * smoothstep(0.85, 1.35, heat + z * 0.2) * 0.5;
		c *= 0.85 + z * 0.35;
		a = 1.0;
	}
	// Flammenkranz: Rauschen läuft nach außen, die Naht bei 180 Grad schließt die Kachelung.
	float e = max(rr - 1.0, 0.0);
	float lod = log2(max(1.0, fwidth(rr) * 300.0));   // eigene Stufe, sonst Strich an der Winkelnaht
	float f = textureLod(rough, vec2(ang * 2.0, rr * 0.35 - now * 0.020), lod).r * 0.6 + textureLod(rough, vec2(ang * 5.0, rr * 0.7 - now * 0.045), lod).g * 0.5;
	float tongue = exp(-e * (9.0 - f * 6.5)) * smoothstep(0.98, 1.02, rr);
	float glow = (exp(-e * 2.6) * 0.55 + exp(-e * 9.0) * 0.45) * smoothstep(span, span * 0.6, rr);
	vec3 fire = mix(cool, hot, clamp(tongue * 1.2, 0.0, 1.0)) * tongue * (0.55 + f * 0.8);
	vec3 add = fire + mid * glow * (0.75 + f * 0.35);
	if (rr < 1.0) add = hot * pow(rr, 8.0) * 0.25;
	COLOR = vec4(c * a + add, max(a, clamp(tongue, 0.0, 1.0) * 0.6));
}
