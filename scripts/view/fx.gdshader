shader_type canvas_item;
render_mode blend_premul_alpha;
// Partikel, die nach dem Start vollständig auf der Grafikkarte laufen.
// COLOR.rgb = Farbe, COLOR.a = Bildnummer + 256 * Verhalten
// INSTANCE_CUSTOM = Startzeit (ganz), Startzeit (Rest), Lebensdauer, Weg in eigenen Breiten
uniform vec4 rects[160];
uniform vec2 atlas_size = vec2(4096.0, 2048.0);
uniform float now = 0.0;
varying flat vec4 tint;
varying flat float blend;
varying vec2 uv2;

void vertex() {
	float age = now - (INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y);
	if (age < -512.0) age += 1024.0;
	float t = age / INSTANCE_CUSTOM.z;
	float mode = floor(COLOR.a / 256.0);
	int idx = int(COLOR.a - mode * 256.0 + 0.5);
	blend = 0.0;
	float s = 1.0;
	float a = 1.0;
	if (mode < 0.5) {            // Funke: schrumpft, verblasst
		s = 1.0 - 0.6 * t; a = 1.0 - t * t;
	} else if (mode < 1.5) {     // Druckwelle: wächst schnell
		s = 0.12 + 0.88 * (1.0 - pow(1.0 - t, 3.0)); a = pow(1.0 - t, 1.6);
	} else if (mode < 2.5) {     // Blitz: sofort da, fällt ab
		s = 0.7 + 0.5 * t; a = pow(1.0 - t, 2.2);
	} else if (mode < 3.5) {     // Rauch: wächst, blendet ein und aus
		s = 0.5 + 0.9 * t; a = smoothstep(0.0, 0.12, t) * (1.0 - t) * 0.8;
	} else if (mode < 4.5) {     // Warnring: zieht sich zusammen
		s = 1.6 - 0.6 * t; a = 0.35 + 0.65 * t;
	} else {                     // Feuerball: 16 Bilder, weich überblendet
		float f = clamp(t, 0.0, 0.999) * 15.0;
		idx += int(f);
		blend = fract(f);
	}
	vec4 r = rects[idx];
	vec4 r2 = rects[min(idx + 1, 159)];
	uv2 = (r2.xy + UV * r2.zw) / atlas_size;
	UV = (r.xy + UV * r.zw) / atlas_size;
	if (t < 0.0 || t >= 1.0) s = 0.0;
	float move = INSTANCE_CUSTOM.w * (1.0 - (1.0 - t) * (1.0 - t));

	VERTEX = VERTEX * s;
	VERTEX.x += s > 0.0 ? move : 0.0;
	tint = vec4(COLOR.rgb, clamp(a, 0.0, 1.0));
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (blend > 0.0) c = mix(c, texture(TEXTURE, uv2), blend);
	// Leuchten addiert sich, deckt dabei aber den Grund ab. So bleibt Feuer auch dann
	// orange, wenn zehn Explosionen übereinanderliegen, statt zu einer weißen Fläche zu werden.
	vec3 light = c.rgb * tint.rgb * c.a * tint.a;
	COLOR = vec4(light, max(light.r, max(light.g, light.b)) * 0.72);
}
