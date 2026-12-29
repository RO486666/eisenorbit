shader_type canvas_item;
// Zeichnet beliebig viele Atlasbilder in einem Aufruf.
// INSTANCE_CUSTOM.x = Bildnummer, 9000 = Balken: y = Anteil Schildstreifen, z = Schild, w = Hülle
uniform vec4 rects[160];
uniform vec2 atlas_size = vec2(2048.0, 1024.0);
varying flat float bar;
varying flat vec3 val;
varying vec2 quad;
varying flat vec4 tint;

void vertex() {
	val = INSTANCE_CUSTOM.yzw;
	bar = INSTANCE_CUSTOM.x > 8999.0 ? 1.0 : 0.0;
	vec4 r = rects[bar > 0.5 ? 0 : int(INSTANCE_CUSTOM.x + 0.5)];
	quad = UV;
	UV = (r.xy + UV * r.zw) / atlas_size;
	tint = COLOR;
}

void fragment() {
	if (bar > 0.5) {
		vec4 c = vec4(0.0, 0.0, 0.0, 0.62);
		if (quad.y < val.x) {
			if (quad.x < val.y) c = vec4(0.55, 0.88, 1.0, 1.0);
		} else if (quad.x < val.z) {
			c = vec4(tint.rgb, 1.0);
		}
		c.a *= tint.a;
		COLOR = c;
	} else {
		COLOR = texture(TEXTURE, UV) * tint;
	}
}
