shader_type canvas_item;
// Rote Fassung blau gezeichneter Schiffe für die Oberfläche, gleiche Regel wie batch.gdshader.
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(vec3(t.b, mix(t.r, t.g, 0.12), mix(t.r, t.g, 0.22)) * tint.rgb, t.a * tint.a);
}
