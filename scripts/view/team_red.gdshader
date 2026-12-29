shader_type canvas_item;
// Umgefärbte Fassung blau gezeichneter Schiffe für die Oberfläche, gleiche Regel wie batch.gdshader.
uniform vec3 skin = vec3(1.0, 0.0, 0.0);
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec3 c = t.r + (t.b - t.r) * skin + (t.g - t.r) * vec3(0.0, 0.12, 0.22) * (1.0 - skin);
	COLOR = vec4(c * tint.rgb, t.a * tint.a);
}
