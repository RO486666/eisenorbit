shader_type canvas_item;
render_mode blend_add;
// Wie batch.gdshader, aber nur für leuchtende Bilder ohne Extras.
uniform vec4 rects[160];
uniform vec2 atlas_size = vec2(2048.0, 1024.0);
varying flat vec4 tint;   // in fragment() steckt in COLOR schon das Bild

void vertex() {
	vec4 r = rects[int(INSTANCE_CUSTOM.x + 0.5)];
	UV = (r.xy + UV * r.zw) / atlas_size;
	tint = COLOR;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(t.rgb * tint.rgb, t.a * tint.a);
}
