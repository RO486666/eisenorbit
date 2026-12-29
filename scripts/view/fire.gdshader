shader_type canvas_item;
render_mode blend_premul_alpha;
// Feuerbälle: 25 vorgerechnete Bilder je Sorte, weich überblendet. Feuer leuchtet, Rauch deckt ab.
// COLOR.r = Helligkeit, COLOR.g = Sorte 0/1, COLOR.b = erstes Bild 0..1, COLOR.a = letztes Bild 0..1
// INSTANCE_CUSTOM = Startzeit (ganz), Startzeit (Rest), Lebensdauer, Weg in eigenen Breiten
uniform float now = 0.0;
varying flat vec4 cell;   // zwei Bilder
varying flat vec2 mixer;  // Überblendung, Helligkeit

vec2 spot(float f, float kind) {
	return vec2(mod(f, 5.0) + 5.0 * kind, floor(f / 5.0));
}

void vertex() {
	float age = now - (INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y);
	if (age < -512.0) age += 1024.0;
	float t = age / INSTANCE_CUSTOM.z;
	bool on = t >= 0.0 && t < 1.0;
	float f = mix(COLOR.b, COLOR.a, clamp(t, 0.0, 1.0)) * 24.0;
	float a = floor(min(f, 23.99));
	cell = vec4(spot(a, COLOR.g), spot(min(a + 1.0, 24.0), COLOR.g));
	mixer = vec2(f - a, COLOR.r * (1.0 - smoothstep(0.85, 1.0, t)));
	VERTEX = on ? VERTEX * (1.0 + 0.12 * t) : vec2(0.0);
	VERTEX.x += on ? INSTANCE_CUSTOM.w * (1.0 - (1.0 - t) * (1.0 - t)) : 0.0;
}

void fragment() {
	vec2 g = vec2(0.1, 0.2);
	vec4 a = texture(TEXTURE, (cell.xy + UV) * g), b = texture(TEXTURE, (cell.zw + UV) * g);
	a.rgb *= min(1.0, a.a * 40.0);   // beim Packen bleibt unter durchsichtigen Stellen Farbe stehen
	b.rgb *= min(1.0, b.a * 40.0);
	COLOR = mix(a, b, mixer.x) * mixer.y;
}
