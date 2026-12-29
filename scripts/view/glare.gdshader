shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Liegt über dem Gefecht und unter der Anzeige: Helles strahlt aus, Druckwellen verzerren das Bild, dazu Farbstimmung.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 view = vec2(1600.0, 720.0);
uniform vec4 waves[8];          // Mitte und Radius in Bildpunkten, Versatz
uniform int count = 0;
uniform float strength = 1.0;

vec3 halo(vec2 uv, float lod, float turn) {
	vec2 r = exp2(lod) * 0.75 / view;
	vec2 a = vec2(cos(turn), sin(turn)) * r;
	vec2 b = vec2(-sin(turn), cos(turn)) * r;
	vec3 s = textureLod(screen, uv + a, lod).rgb + textureLod(screen, uv - a, lod).rgb + textureLod(screen, uv + b, lod).rgb + textureLod(screen, uv - b, lod).rgb;
	return s * 0.25;
}

float luma(vec3 c) {
	return dot(c, vec3(0.30, 0.59, 0.11));
}

// Glättet Treppen an schrägen Kanten (kleines FXAA).
vec3 smooth_edge(vec2 uv, vec2 px) {
	vec3 m = textureLod(screen, uv, 0.0).rgb;
	float nw = luma(textureLod(screen, uv + vec2(-0.5, -0.5) * px, 0.0).rgb);
	float ne = luma(textureLod(screen, uv + vec2(0.5, -0.5) * px, 0.0).rgb);
	float sw = luma(textureLod(screen, uv + vec2(-0.5, 0.5) * px, 0.0).rgb);
	float se = luma(textureLod(screen, uv + vec2(0.5, 0.5) * px, 0.0).rgb);
	float y = luma(m);
	float lo = min(y, min(min(nw, ne), min(sw, se)));
	float hi = max(y, max(max(nw, ne), max(sw, se)));
	if (hi - lo < max(0.05, hi * 0.10)) {
		return m;
	}
	vec2 dir = vec2(-((nw + ne) - (sw + se)), (nw + sw) - (ne + se));
	float least = max((nw + ne + sw + se) * 0.03, 0.008);
	dir = clamp(dir / (min(abs(dir.x), abs(dir.y)) + least), vec2(-8.0), vec2(8.0)) * px;
	vec3 a = 0.5 * (textureLod(screen, uv - dir / 6.0, 0.0).rgb + textureLod(screen, uv + dir / 6.0, 0.0).rgb);
	vec3 b = a * 0.5 + 0.25 * (textureLod(screen, uv - dir * 0.5, 0.0).rgb + textureLod(screen, uv + dir * 0.5, 0.0).rgb);
	float yb = luma(b);
	return yb < lo || yb > hi ? a : b;
}

void fragment() {
	vec2 p = SCREEN_UV * view;
	vec2 off = vec2(0.0);
	for (int i = 0; i < count; i++) {
		vec4 w = waves[i];
		vec2 d = p - w.xy;
		float l = max(length(d), 0.001);
		float wide = 14.0 + w.z * 0.22;
		float x = clamp((l - w.z) / wide, -1.0, 1.0);
		off += d / l * sin(x * 3.14159) * (1.0 - x * x) * w.w;
	}
	vec2 uv = SCREEN_UV - off / view;
	vec3 c = smooth_edge(uv, SCREEN_PIXEL_SIZE);
	if (dot(off, off) > 0.2) {   // Am Rand der Welle bricht das Licht in Farben.
		c.r = textureLod(screen, uv - off * 0.18 / view, 0.0).r;
		c.b = textureLod(screen, uv + off * 0.18 / view, 0.0).b;
	}
	vec3 g = halo(uv, 2.0, 0.3) * 0.5 + halo(uv, 3.5, 0.9) * 0.8 + halo(uv, 5.0, 0.5) * 1.0;
	g /= 2.3;
	float lum = max(g.r, max(g.g, g.b));
	float grey = min(g.r, min(g.g, g.b)) / max(lum, 0.01);   // Feuer und Strahlen leuchten, weiße Rümpfe und Wolken kaum
	g *= smoothstep(0.22, 0.85, lum) * (1.0 - 0.8 * grey);
	c = 1.0 - (1.0 - min(c, vec3(1.0))) * (1.0 - min(g * 0.50 * strength, vec3(0.9)));
	// Schatten kühl, Lichter warm, Ränder dunkler
	float y = dot(c, vec3(0.30, 0.59, 0.11));
	c = mix(c, c * mix(vec3(0.90, 0.98, 1.10), vec3(1.05, 1.0, 0.95), smoothstep(0.05, 0.6, y)), strength);
	c = mix(c, c * c * (3.0 - 2.0 * min(c, vec3(1.0))), 0.16 * strength);
	vec2 q = (SCREEN_UV - 0.5) * vec2(1.0, 0.85);
	c *= 1.0 - smoothstep(0.28, 0.85, length(q)) * 0.55 * strength;
	// Feines Korn gegen Streifen in dunklen Verläufen
	c += (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;
	COLOR = vec4(c, 1.0);
}
