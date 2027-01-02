shader_type spatial;
render_mode cull_disabled;
// Flaggentuch: am Mast fest, zum Ende hin immer stärker im Wind.
uniform vec4 color : source_color = vec4(1.0);
uniform bool own = false;
uniform int folk = 0;
uniform float seed = 0.0;
uniform float wind = 1.0;

void vertex() {
	float t = UV.x;
	float s = TIME * 4.2 * wind + seed;
	VERTEX.z += sin(t * 7.0 - s) * 0.24 * t * (0.6 + wind * 0.4) + sin(t * 13.0 - s * 1.7 + UV.y * 2.0) * 0.06 * t;
	VERTEX.y -= t * t * 0.26 / max(wind, 0.5);
	NORMAL = normalize(vec3(cos(t * 7.0 - s) * 0.8 * t, 0.0, 1.0));
}

void fragment() {
	vec3 c = color.rgb;
	vec2 p = (UV - vec2(0.5)) * vec2(1.77, 1.0);
	if (own) {
		// Ring und Kern: Zeichen der Union
		float d = length(p);
		if ((d < 0.3 && d > 0.22) || d < 0.1) c = vec3(0.95);
	} else if (folk == 1) {
		// Auge mit Strahlen: Zeichen der Vael
		float e = length(p * vec2(0.62, 1.25));
		if ((e < 0.27 && e > 0.2) || length(p) < 0.1) c = vec3(0.93, 1.0, 0.96);
	} else if (folk == 2) {
		// Drei Krallenspuren: Zeichen des Schwarms
		float k = p.x + p.y * 0.55 + 0.08 * sin(p.y * 7.0);
		float m = abs(mod(k + 0.11, 0.22) - 0.11);
		if (m < 0.045 * (1.0 - smoothstep(0.2, 0.42, abs(p.y))) && abs(k) < 0.33) c = vec3(0.08, 0.1, 0.03);
	} else {
		// Spitze Winkel: Zeichen des Dominats
		float v = abs(p.x) * 1.1 + p.y;
		if (v > -0.02 && v < 0.11 && abs(p.x) < 0.34 || v > 0.2 && v < 0.3 && abs(p.x) < 0.26) c = vec3(0.1, 0.07, 0.07);
	}
	if (UV.y < 0.05 || UV.y > 0.95) c *= 0.6;
	ALBEDO = c;
	EMISSION = c * 0.18;
	ROUGHNESS = 0.9;
}
