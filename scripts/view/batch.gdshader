shader_type canvas_item;
// Zeichnet beliebig viele Atlasbilder in einem Aufruf.
// INSTANCE_CUSTOM.x = Bildnummer, +256 je Mannschaftsfarbe, +2048 graues Geisterbild, 9000 = Balken
//   Bild:   y = Aufblitzen 0..1, z = Schaden 0..1
//   Wrack:  y = -(Glut + 0.01), z..w = sichtbarer Abschnitt der Länge
//   Balken: y = Anteil Schildstreifen, z = Schild, w = Hülle
uniform vec4 rects[160];
uniform vec2 atlas_size = vec2(4096.0, 2048.0);
uniform vec4 grime;
varying flat float kind;   // 0 Bild, 1 Balken, 2 Wrack
varying flat vec4 paint;   // Farbe, die das Blau ersetzt; w = 1: umfärben
varying flat float ghost;
varying flat vec3 val;
varying vec2 quad;
varying flat vec4 tint;

// Neue Leuchtfarbe je Mannschaft: Rot, Grün, Orange, Violett, Weiß, Rosa, Türkis
const vec3 SKINS[8] = vec3[8](vec3(0.0, 0.5, 1.0), vec3(1.0, 0.0, 0.0), vec3(0.05, 0.80, 0.14), vec3(1.0, 0.46, 0.0),
	vec3(0.62, 0.12, 1.0), vec3(0.80, 0.86, 0.95), vec3(1.0, 0.22, 0.72), vec3(0.0, 0.86, 0.68));

void vertex() {
	float idx = INSTANCE_CUSTOM.x;
	val = INSTANCE_CUSTOM.yzw;
	kind = idx > 8999.0 ? 1.0 : (val.x < 0.0 ? 2.0 : 0.0);
	ghost = kind != 1.0 && idx > 2047.5 ? 1.0 : 0.0;
	int pic = kind == 1.0 ? 0 : int(idx + 0.5);
	int skin = ghost > 0.5 ? 0 : (pic / 256) % 8;
	paint = vec4(SKINS[skin], skin > 0 ? 1.0 : 0.0);
	vec4 r = rects[pic % 256];
	quad = UV;
	UV = (r.xy + UV * r.zw) / atlas_size;
	tint = COLOR;
}

float rough(vec2 p, sampler2D tex) {
	return textureLod(tex, grime.xy + fract(p) * grime.zw, 0.0).r;
}

void fragment() {
	if (kind == 1.0) {
		vec4 c = vec4(0.0, 0.0, 0.0, 0.62);
		if (quad.y < val.x) {
			if (quad.x < val.y) c = vec4(0.55, 0.88, 1.0, 1.0);
		} else if (quad.x < val.z) {
			c = vec4(tint.rgb, 1.0);
		}
		c.a *= tint.a;
		COLOR = c;
	} else {
		vec4 t = texture(TEXTURE, UV);
		// Schiffe sind blau gezeichnet: Alles, was blauer ist als grau, bekommt die neue Farbe.
		if (paint.w > 0.5) t.rgb = t.r + (t.b - t.r) * paint.rgb + (t.g - t.r) * vec3(0.0, 0.12, 0.22) * (1.0 - paint.rgb);
		if (ghost > 0.5) {
			// Hologramm eines Schiffs, das noch im Hyperraum ist: grau, durchscheinend, mit Zeilen.
			float l = dot(t.rgb, vec3(0.30, 0.55, 0.15));
			t.rgb = mix(vec3(0.62, 0.66, 0.70), vec3(1.0), l) * tint.rgb * (0.55 + 0.75 * l);
			t.a *= 0.80 + 0.20 * sin(FRAGCOORD.y * 1.25 - TIME * 5.0);
		} else if (kind == 2.0) {
			// Trümmerstück: gezackte Bruchkante, verkohlt, die Kante glüht aus.
			float n = rough(quad * vec2(1.3, 0.8), TEXTURE);
			float x = quad.x + (n - 0.5) * 0.26;
			float d = min(val.y > 0.0 ? x - val.y : 1.0, val.z < 1.0 ? val.z - x : 1.0);
			t.a *= step(0.0, d);
			t.rgb *= 0.30 + 0.25 * n;
			float heat = -val.x;
			t.rgb += vec3(1.0, 0.42, 0.10) * heat * (exp(-d * 16.0) + 0.55 * smoothstep(0.62, 0.8, n));
		} else {
			if (val.y > 0.02) {
				// Brandspuren wachsen mit dem Schaden.
				float n = rough(quad * vec2(1.6, 1.0) + tint.a, TEXTURE);
				float edge = 1.02 - val.y * 0.62;
				float burn = smoothstep(edge, edge + 0.16, n);
				t.rgb *= 1.0 - 0.75 * burn;
				t.rgb += vec3(1.0, 0.40, 0.10) * burn * (1.0 - burn) * 3.2 * val.y;
			}
			t.rgb = mix(t.rgb * tint.rgb, vec3(1.0), val.x * 0.75);
		}
		t.a *= tint.a;
		COLOR = t;
	}
}
