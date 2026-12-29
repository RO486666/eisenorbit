shader_type canvas_item;
// Drehende Weltkugel aus einer abgewickelten Karte. Obere Bildhälfte = Oberfläche,
// untere = Eigenlicht (Lava, Städte). Licht kommt aus Richtung der Sonne.
uniform sampler2D surface : repeat_enable, filter_linear_mipmap;
uniform sampler2D rough : repeat_enable, filter_linear_mipmap;
uniform vec2 sun_dir = vec2(-0.7, -0.4);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 air : source_color = vec3(0.4, 0.7, 1.0);
uniform float haze = 0.8;
uniform float clouds = 0.0;
uniform float spin = 0.0;
uniform float tilt = 0.3;
uniform float span = 1.35;      // Bildkante in Planetenradien
uniform float ring = 0.0;       // 0 kein Ring, 1 Staubring
uniform vec4 owner = vec4(0.0); // Farbe des Besitzers, Stärke in a

vec3 globe(vec2 p, float rr, out float dark) {
	float z = sqrt(max(0.0, 1.0 - rr * rr));
	float ct = cos(tilt), st = sin(tilt);
	vec2 q = vec2(p.x * ct + p.y * st, p.y * ct - p.x * st);
	vec2 uv = vec2(atan(q.x, z) / 6.28318 + spin, asin(clamp(q.y, -1.0, 1.0)) / 3.14159 + 0.5);
	vec2 m = vec2(uv.x, clamp(uv.y, 0.01, 0.985) * 0.5);
	vec3 L = normalize(vec3(sun_dir, 0.62));
	vec2 l2 = vec2(L.x * ct + L.y * st, L.y * ct - L.x * st);
	vec3 col = texture(surface, m).rgb;
	float fine = texture(rough, uv * vec2(9.0, 4.5)).r - 0.5;
	col *= 1.0 + fine * 0.35;
	// Grobe Höhen aus der Helligkeit, zur Sonne hin verschoben abgetastet.
	float bump = dot(col, vec3(0.33)) - dot(texture(surface, m + l2 * vec2(0.0022, 0.0022)).rgb, vec3(0.33));
	float dif = dot(vec3(p, z), L);
	float day = smoothstep(-0.06, 0.42, dif);
	float lit = max(dif, 0.0) * (1.0 + bump * 2.2) * 1.18 + 0.035;
	vec3 c = col * lit * sun_col;
	if (clouds > 0.0) {
		float w = texture(rough, uv * vec2(2.0, 1.4) + vec2(spin * 0.35, 0.0)).r * 0.6 + texture(rough, uv * vec2(5.0, 3.0) + vec2(-spin * 0.2, 0.3)).r * 0.4;
		w = smoothstep(0.50, 0.72, w) * clouds;
		c = mix(c, vec3(1.0) * lit * sun_col, w);
	}
	c += texture(surface, m + vec2(0.0, 0.5)).rgb * mix(1.15, 0.35, day);
	float rim = pow(rr, 4.0);
	c = mix(c, air * max(0.0, dif + 0.25) * 1.25, rim * haze);
	dark = max(0.0, dif);
	return c;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * span;
	float rr = length(p);
	float px = fwidth(rr) + 0.0001;
	vec4 outc = vec4(0.0);
	float dif = 0.0;
	if (rr < 1.0) {
		outc = vec4(globe(p, rr, dif), 1.0);
		outc.a = smoothstep(1.0, 1.0 - px * 1.5, rr);
	}
	// Lufthülle: zur Sonne hin hell, dazu ein Schimmer in der Farbe des Besitzers.
	float side = clamp(dot(p / max(rr, 0.001), normalize(sun_dir)) * 0.6 + 0.5, 0.0, 1.0);
	float halo = exp(-max(rr - 1.0, 0.0) * 13.0) * haze * side * 0.75;
	float mine = exp(-abs(rr - 1.02) * 16.0) * owner.a;
	if (rr >= 1.0 - px * 1.5) {
		vec3 glow = air * halo + owner.rgb * mine;
		float a = max(halo, mine);
		outc.rgb = mix(glow / max(a, 0.001), outc.rgb, outc.a);
		outc.a = max(outc.a, a * smoothstep(span, span * 0.9, rr));
	} else {
		outc.rgb += owner.rgb * mine * 0.6;
	}
	if (ring > 0.0) {
		float ct = cos(tilt), st = sin(tilt);
		vec2 q = vec2(p.x * ct + p.y * st, p.y * ct - p.x * st);
		q.y /= 0.30;
		float d = length(q);
		float band = smoothstep(1.32, 1.36, d) * smoothstep(2.05, 1.98, d);
		if (band > 0.0 && (rr >= 1.0 || q.y > 0.0)) {
			float g = texture(rough, vec2(d * 1.7, 0.31)).g * 0.75 + texture(rough, vec2(d * 5.0, 0.7)).r * 0.45;
			band *= clamp(g, 0.0, 1.0) * 0.85;
			// Der Planet wirft seinen Schatten auf den Ring.
			vec2 s = normalize(sun_dir);
			float behind = -dot(p, s);
			float off = abs(dot(p, vec2(-s.y, s.x)));
			float shade = 1.0 - 0.75 * smoothstep(0.2, 0.6, behind) * smoothstep(1.02, 0.92, off);
			outc.rgb = mix(outc.rgb, mix(air, vec3(0.95, 0.88, 0.78), 0.6) * shade * sun_col, band);
			outc.a = max(outc.a, band);
		}
	}
	COLOR = outc;
}
