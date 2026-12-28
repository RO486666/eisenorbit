shader_type canvas_item;
render_mode blend_add;
// Zeichnet beliebig viele Atlasbilder in einem Aufruf.
// INSTANCE_CUSTOM: x = Bildnummer, y = Aufblitzen 0..1, z/w = Werte für Balken
uniform vec4 rects[96];
uniform float atlas_size = 2048.0;
varying flat float bar;
varying flat vec2 val;
varying flat float flash;
varying vec2 quad;
varying flat vec4 tint;

void vertex() {
	float idx = INSTANCE_CUSTOM.x;
	bar = idx > 199.0 ? 1.0 : 0.0;
	vec4 r = rects[bar > 0.5 ? 0 : int(idx + 0.5)];
	quad = UV;
	UV = (r.xy + UV * r.zw) / atlas_size;
	flash = INSTANCE_CUSTOM.y;
	val = INSTANCE_CUSTOM.zw;
	tint = COLOR;
}

void fragment() {
	if (bar > 0.5) {
		// Balken: oben Schild (z), unten Hülle (w); y = Anteil des Schildstreifens
		float split = flash;
		float edge = 0.015;
		vec4 c = vec4(0.0, 0.0, 0.0, 0.62);
		if (quad.y < split) {
			if (quad.x < val.x) c = vec4(0.55, 0.88, 1.0, 1.0);
		} else if (quad.x < val.y) {
			c = vec4(tint.rgb, 1.0);
		}
		c.a *= tint.a;
		COLOR = c;
	} else {
		vec4 t = texture(TEXTURE, UV);
		t.rgb = mix(t.rgb * tint.rgb, vec3(1.0), flash * 0.75);
		t.a *= tint.a;
		COLOR = t;
	}
}
