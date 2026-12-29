shader_type canvas_item;
// Schiffe, Stationen, Türme und Felsen als Höhenbild: Der Blick fällt schräg darauf, die Seitenwände
// werden sichtbar, und die Sonne beleuchtet jede Drehung richtig. Ein Aufruf für alle.
// TEXTURE = Farbe + Höhe, shape = Normale xy + Lichter + Teamfläche
// INSTANCE_CUSTOM wie in batch.gdshader: x = Bildnummer, +100 je Mannschaftsfarbe, +1024 Geisterbild (alles unter 2048, sonst reicht die Genauigkeit nicht)
//   Modell: y = Aufblitzen 0..1, z = Schaden 0..1, w = abgeschossene Trefferzonen als Bits        Wrack: y = -(Glut + 0.01), z..w = sichtbarer Abschnitt
uniform sampler2D shape : filter_linear_mipmap, repeat_disable;
uniform sampler2D rough : filter_linear_mipmap, repeat_enable;
uniform vec4 rects[80];      // im Atlas, 0..1
uniform vec4 traits[80];     // Höhe je Breite, Art der Lichter (0 Union, 1 Dominat, 2 Vael, 3 Erz, 4 Schwarm)
uniform vec2 suns[2];        // Orte in der Welt
uniform vec3 sunlight = vec3(1.75, 1.35, 0.88);
uniform vec3 shade = vec3(0.058, 0.088, 0.135);
uniform vec3 back = vec3(0.055, 0.115, 0.23);
uniform vec4 blasts[6];      // Explosionen, die Licht werfen: Ort, Reichweite, Kraft
uniform float detail = 1.0;  // 0 = Sparstufe

const float TILT = 0.85;     // Tangens der Neigung: 40 Grad aus der Senkrechten
const float FLAT = 0.762;    // ihr Kosinus: So stark ist alles nach hinten verkürzt, siehe HullBatch.FLAT
const float BASE = 0.30;     // dieser Teil der Höhe liegt unter dem Schiffsmittelpunkt
const vec3 SKINS[9] = vec3[9](vec3(0.004, 0.16, 0.95), vec3(0.90, 0.012, 0.008), vec3(0.01, 0.55, 0.04), vec3(0.95, 0.16, 0.0),
	vec3(0.33, 0.03, 0.95), vec3(0.62, 0.70, 0.85), vec3(0.95, 0.06, 0.42), vec3(0.0, 0.66, 0.40), vec3(0.34, 0.86, 0.01));
const vec3 LAMPS[5] = vec3[5](vec3(1.0, 0.70, 0.34), vec3(1.0, 0.40, 0.14), vec3(0.45, 1.0, 0.78), vec3(1.0, 0.36, 0.06), vec3(0.42, 1.0, 0.05));

// Dicht gepackt, weil manche Handys nur 15 solcher Felder kennen
varying vec4 v_pos;
varying flat vec4 v_geo;
varying flat vec4 v_lit;
varying flat vec4 val;       // y, z, w der Instanz; Art der Lichter + 8 * Mannschaftsfarbe
varying flat vec4 rect;
varying flat vec4 tint;

void vertex() {
	vec2 ax = MODEL_MATRIX[0].xy, ay = MODEL_MATRIX[1].xy, at = MODEL_MATRIX[3].xy;
	vec2 size = vec2(length(ax), length(ay));
	ax /= size.x;
	ay /= size.y;
	vec2 up = vec2(-ax.y, -ay.y);
	int pic = int(INSTANCE_CUSTOM.x + 0.5);
	bool ghost = pic >= 1024;
	int model = pic % 1024 % 100;
	rect = rects[model];
	vec4 t = traits[model];
	val = vec4(INSTANCE_CUSTOM.yzw, t.y + 8.0 * float(ghost ? 0 : pic / 100));
	vec2 mode = vec2(t.x * size.x, ghost ? 2.0 : (INSTANCE_CUSTOM.y < 0.0 ? 1.0 : 0.0));
	vec2 s = distance(suns[0], at) < distance(suns[1], at) ? suns[0] - at : suns[1] - at;
	s /= max(length(s), 1.0);
	vec2 sun = vec2(dot(s, ax), dot(s, ay));
	// Das Feld wächst nur dorthin, wo die Aufbauten hinkippen
	vec2 c = UV * 2.0 - 1.0;
	vec2 q = c * (size * 0.5 + abs(up) * mix(vec2(BASE), vec2(1.0 - BASE), step(vec2(0.0), c * up)) * TILT * mode.x + size * 0.01);
	VERTEX = (q - up * dot(q, up) * (1.0 - FLAT)) / size;
	vec2 fire = vec2(0.0);
	vec2 me = at + ax * q.x + ay * q.y;
	for (int i = 0; i < 6; i++) {
		vec2 d = blasts[i].xy - me;
		float k = 1.0 - length(d) / max(blasts[i].z, 1.0);
		if (k > 0.0) {
			d /= max(length(d), 30.0);
			fire += vec2(dot(d, ax), dot(d, ay)) * k * k * k * blasts[i].w;
		}
	}
	tint = COLOR;
	v_pos = vec4(q, fire);
	v_geo = vec4(size, up);
	v_lit = vec4(sun, mode);
}

#define q v_pos.xy           // Ort auf dem Bild, von der Mitte aus, in Welteinheiten
#define fire v_pos.zw        // Licht der nächsten Explosionen: Richtung mal Stärke
#define size v_geo.xy
#define up v_geo.zw          // wohin Bildschirm-oben im Modell zeigt
#define sun v_lit.xy
#define mode v_lit.zw        // Höhe in Welteinheiten; 0 Modell, 1 Wrack, 2 Geist

float hash(vec2 p) {
	return fract(sin(dot(floor(p), vec2(41.3, 289.1))) * 4373.7);
}

// Bruchkante eines Wracks: Abstand zum Rand des Teilstücks, negativ = weg
float torn(sampler2D n, vec2 g) {
	vec2 p = g / size + 0.5;
	float x = p.x + (textureLod(n, p * vec2(1.1, 0.6) + rect.xy * 3.0, 1.0).r - 0.5) * 0.26;
	return min(val.y > 0.0 ? x - val.y : 1.0, val.z < 1.0 ? val.z - x : 1.0);
}

// Abgeschossene Trefferzonen: Dort klafft ein Loch, am Rand fehlt ein Stück vom Rumpf. 0 = heil, darüber immer tiefer.
const vec4 HOLES[4] = vec4[4](vec4(0.12, 0.38, 0.15, 0.42), vec4(0.74, 0.70, 0.12, 0.40), vec4(0.55, 0.30, 0.10, 0.36), vec4(0.35, 0.72, 0.13, 0.36));
float bite(sampler2D n, vec2 g) {
	vec2 p = g / size + 0.5;
	int gone = int(val.z + 0.5);
	float k = 0.0;
	for (int i = 0; i < 4; i++) {
		if ((gone >> i & 1) == 1) {
			vec2 d = (p - HOLES[i].xy) / HOLES[i].zw;
			k = max(k, 1.0 - dot(d, d));
		}
	}
	return k <= 0.0 ? 0.0 : max(0.0, k * 1.05 + (textureLod(n, p * vec2(1.9, 0.8) + rect.xy * 5.0, 0.0).r - 0.55) * 1.3);
}

float tall(sampler2D t, sampler2D n, vec2 g, float lod) {
	vec2 e = abs(g) / size;
	if (max(e.x, e.y) > 0.5) return 0.0;
	if (mode.y == 1.0 && torn(n, g) < 0.0) return 0.0;
	float H = textureLod(t, rect.xy + (g / size + 0.5) * rect.zw, lod).a * mode.x;
	if (mode.y == 0.0 && val.z > 0.5) {
		float b = bite(n, g);
		if (b > 0.78) return 0.0;
		H *= 1.0 - 0.72 * smoothstep(0.22, 0.42, b);
	}
	return H;
}

void fragment() {
	float hm = mode.x;
	int code = int(val.w + 0.5);
	int kind = code % 8;
	bool ore = kind == 3, alive = kind == 4;
	vec3 paint = SKINS[code / 8];
	vec2 px = fwidth(q);
	float unit = max(px.x, px.y);
	vec2 tx = size / (rect.zw * vec2(textureSize(TEXTURE, 0)));   // Welteinheiten je Texel
	float lod = max(0.0, log2(unit / tx.x));
	float deep = hm * TILT / unit;
	// Leere Ecken sofort überspringen: Die groben Stufen des Höhenbilds sagen, ob der Strahl überhaupt etwas trifft
	vec2 mid = rect.xy + ((q - up * TILT * (hm * 0.5 - hm * BASE)) / size + 0.5) * rect.zw;
	vec2 half_way = up * TILT * hm * 0.25 / size * rect.zw;
	float far = max(lod, log2(max(hm * TILT / tx.x, 4.0)) - 0.5);
	if (textureLod(TEXTURE, mid - half_way, far).a + textureLod(TEXTURE, mid + half_way, far).a <= 0.0) discard;
	int n = int(clamp(deep * mix(0.30, 0.55, detail), 3.0, mix(6.0, 15.0, detail)));
	float dh = hm / float(n), h = hm, base = hm * BASE;
	vec2 slip = up * TILT;
	int fine = detail > 0.25 ? 4 : 2;
	bool hit = false;
	float near = -1e9, nh = 0.0, over = -0.01, under = 0.0;   // Abstand knapp über und knapp unter der Oberfläche
	for (int i = 0; i <= n; i++) {
		float H = tall(TEXTURE, rough, q - slip * (h - base), lod);
		if (H >= h && H > 0.0) { hit = true; under = H - h; break; }
		over = H - h;
		if (H > 0.02 * hm && H - h > near) { near = H - h; nh = h; }
		h -= dh;
	}
	if (hit) {
		float lo = h, hi = h + dh;
		for (int i = 0; i < fine; i++) {
			float m = (lo + hi) * 0.5;
			float d = tall(TEXTURE, rough, q - slip * (m - base), lod) - m;
			if (d >= 0.0) { lo = m; under = d; } else { hi = m; over = d; }
		}
		h = mix(lo, hi, under / (under - over + 1e-5));   // das letzte Stück geradlinig
	} else {
		if (near < -0.6 * hm) discard;
		float w = dh * 0.5;   // Zwischen den Stufen nachsehen, sonst franst die Kante aus
		for (int i = 0; i < fine && !hit; i++) {
			float a = nh + w, b = max(nh - w, 0.0);
			float ka = tall(TEXTURE, rough, q - slip * (a - base), lod) - a;
			float kb = tall(TEXTURE, rough, q - slip * (b - base), lod) - b;
			if (kb <= -b) kb = -1e9;
			if (ka <= -a) ka = -1e9;
			if (ka > near) { near = ka; nh = a; }
			if (kb > near) { near = kb; nh = b; }
			hit = near >= 0.0;
			w *= 0.5;
		}
		h = nh;
	}
	vec2 g = q - slip * (h - base);
	float cover = 1.0;
	if (!hit) {   // knapp daneben: weiche Kante statt Treppe
		float e = tx.x * 0.8;
		vec2 gr = vec2(tall(TEXTURE, rough, g + vec2(e, 0.0), lod) - tall(TEXTURE, rough, g - vec2(e, 0.0), lod),
			tall(TEXTURE, rough, g + vec2(0.0, e), lod) - tall(TEXTURE, rough, g - vec2(0.0, e), lod)) / (2.0 * e);
		cover = clamp(1.0 + near / (length(gr) * unit + 1e-5), 0.0, 1.0);
		if (cover < 0.04) discard;
	}
	float top = tall(TEXTURE, rough, g + up * tx.x, lod);
	float wall = smoothstep(0.035, 0.09, (top - h) / hm);
	vec2 uv = rect.xy + ((g + up * tx.x * 2.0 * wall) / size + 0.5) * rect.zw;
	vec4 A = textureLod(TEXTURE, uv, lod);
	vec4 B = textureLod(shape, uv, lod);
	vec3 N = vec3(B.x * 2.0 - 1.0, 1.0 - B.y * 2.0, 0.0);
	N.z = sqrt(max(0.02, 1.0 - dot(N.xy, N.xy)));
	vec3 alb = A.rgb * A.rgb * (alive ? 1.7 : 1.0);
	float glow = B.b;
	float team = ore ? 0.0 : B.a * (1.0 - glow);
	alb = mix(alb, dot(alb, vec3(0.45, 0.45, 0.1)) * paint * 3.0 + paint * 0.02, team);
	vec3 lamp = kind >= 3 ? LAMPS[kind] : mix(LAMPS[kind], paint * 1.6 + 0.25, B.a);
	if (alive) glow *= 0.62 + 0.38 * sin(TIME * 2.6 + g.x / size.x * 9.0 + rect.x * 40.0);   // Es pulsiert
	if (wall > 0.0 && detail > 0.1) {
		float r = 1.6;
		vec2 gr = vec2(tall(TEXTURE, rough, g + vec2(tx.x * r, 0.0), lod) - tall(TEXTURE, rough, g - vec2(tx.x * r, 0.0), lod),
			tall(TEXTURE, rough, g + vec2(0.0, tx.y * r), lod) - tall(TEXTURE, rough, g - vec2(0.0, tx.y * r), lod));
		vec3 W = normalize(vec3(-gr / (length(gr) + 1e-4) - up * 0.35, 0.18));
		N = normalize(mix(N, W, wall));
		vec2 at = vec2(abs(W.y) > abs(W.x) ? g.x : g.y, h) / tx.x;
		alb *= mix(1.0, (0.72 + 0.28 * step(0.16, fract(at.y / 9.0))) * (0.5 + 0.5 * clamp(h / max(top, 0.01), 0.0, 1.0)), wall);
		if (kind < 3 && lod < 1.6) {   // Fensterreihen auf den Seitenwänden
			vec2 cell = at / vec2(3.2, 9.0);
			float win = step(0.35, fract(cell.x)) * step(0.78, fract(cell.y)) * step(0.35, hash(cell)) * step(0.55, hash(vec2(cell.x * 0.11, cell.y) + 7.0)) * step(10.0, top / tx.x);
			glow = max(glow * (1.0 - wall), win * wall * clamp(1.6 - lod, 0.0, 1.0));
		}
	}
	vec3 V = normalize(vec3(-slip, 1.0));
	if (mode.y == 2.0) {
		// Hologramm eines Schiffs, das noch im Hyperraum ist
		float l = 0.35 + 0.9 * max(dot(N, normalize(vec3(-up, 0.8))), 0.0) * (0.4 + dot(A.rgb, vec3(0.5))) + glow;
		COLOR = vec4(mix(vec3(0.62, 0.66, 0.70), vec3(1.0), l * 0.6) * tint.rgb * (0.4 + 0.75 * l), cover * tint.a * (0.80 + 0.20 * sin(FRAGCOORD.y * 1.25 - TIME * 5.0)));
	} else {
		vec3 L = normalize(vec3(sun * 0.92, 0.36));
		float nl = dot(N, L), sh = 1.0;
		if (nl > 0.0 && detail > 0.5 && deep > 2.0) {   // Schlagschatten auf sich selbst
			vec2 sd = sun * 0.92 / 0.36;
			for (int i = 1; i <= 4; i++) {
				float t = (hm - h) * float(i) / 4.0 + 0.15 * dh;
				sh = min(sh, 1.0 - clamp((tall(TEXTURE, rough, g + sd * t, lod) - h - t) / (0.05 * hm), 0.0, 1.0));
			}
		}
		float burn = 0.0;
		if (val.x >= 0.0 && val.y > 0.02) {   // Brandspuren wachsen mit dem Schaden
			float edge = 1.02 - val.y * 0.62;
			burn = smoothstep(edge, edge + 0.16, textureLod(rough, g / size.x * vec2(0.9, 0.9) + tint.a, 0.0).r);
			alb *= 1.0 - 0.85 * burn;
			glow *= 1.0 - step(0.5, burn);
			if (fract(TIME * 1.7 + rect.x * 9.0) < val.y * 0.35) glow *= 0.25;   // Licht flackert
		}
		float maw = mode.y == 0.0 && val.z > 0.5 ? bite(rough, g) : 0.0;
		if (maw > 0.0) {   // im Loch ist alles verkohlt
			alb *= 1.0 - 0.88 * smoothstep(0.02, 0.30, maw);
			glow *= 1.0 - smoothstep(0.02, 0.15, maw);
		}
		if (mode.y == 1.0) {
			alb *= 0.35;
			glow *= 0.0;
		}
		vec3 col = alb * (sunlight * max(nl, 0.0) * sh + shade * (0.4 + 0.6 * N.z) + back * max(0.0, dot(N, normalize(vec3(-sun, 0.25)))));
		if (detail > 0.1) {
			vec3 H = normalize(L + V);
			col += sunlight * pow(max(dot(N, H), 0.0), 28.0) * sh * step(0.0, nl) * (0.05 + alb * 0.5) * (1.0 - burn);
			col += back * pow(1.0 - max(dot(N, V), 0.0), 3.0) * 0.30;
		}
		float hot = min(length(fire), 1.6);
		if (hot > 0.01) col += (alb + 0.02) * vec3(1.9, 0.72, 0.20) * max(0.0, dot(N.xy, fire) + hot * 0.35 * N.z);
		if (kind < 3 && mode.y == 0.0) {   // Triebwerke werfen Licht aufs Heck
			float stern = exp(-(g.x / size.x + 0.5) * 9.0);
			col += (alb + 0.03) * (paint * 1.5 + 0.12) * stern * (0.35 + 0.9 * max(0.0, -N.x) + wall * 0.5);
		}
		col += lamp * glow * (ore ? 0.62 : (alive ? 1.25 : 2.2));
		col += vec3(1.0, 0.22, 0.03) * burn * (1.0 - burn) * 5.0 * max(val.y, 0.0);
		if (maw > 0.0) {   // seine Ränder glühen, und tief drin brennt es
			float r = textureLod(rough, g / size.x * 3.1 + TIME * 0.03, 0.0).r;
			col += (alive ? vec3(0.30, 0.95, 0.05) : vec3(1.0, 0.25, 0.04)) * (exp(-abs(maw - 0.30) * 18.0) * r * 2.0 + smoothstep(0.45, 0.75, maw) * smoothstep(0.45, 0.8, r) * 1.6);
		}
		if (mode.y == 1.0) {   // die Bruchkante glüht aus
			float d = max(torn(rough, g), 0.0);
			vec2 r = textureLod(rough, g / size.x * 2.6, 0.0).rg;
			col += vec3(1.0, 0.22, 0.03) * -val.x * (exp(-d * 30.0) * r.x * 2.0 + 0.8 * smoothstep(0.80, 0.98, r.x) * r.y);
		}
		col *= 1.05 * tint.rgb;
		col = clamp((col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14), 0.0, 1.0);
		col = pow(col, vec3(1.0 / 2.2));
		if (val.x > 0.0) col = mix(col, vec3(1.0), val.x * 0.75);
		COLOR = vec4(col, cover * tint.a);
	}
}
