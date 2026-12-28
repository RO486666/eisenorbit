shader_type canvas_item;
// Hintergrund in einem Durchgang: Nebel und zwei Sternebenen mit Parallaxe.
uniform sampler2D nebula : repeat_enable, filter_linear_mipmap;
uniform sampler2D stars_far : repeat_enable, filter_linear_mipmap;
uniform sampler2D stars_near : repeat_enable, filter_linear_mipmap;
uniform vec2 cam;
uniform vec2 view_size = vec2(1280.0, 720.0);
uniform float zoom = 0.6;
uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	vec2 p = (UV - 0.5) * view_size;
	float z = mix(1.0, zoom, 0.35);
	vec3 c = texture(nebula, p / (1500.0 * z) + cam / 26000.0).rgb * tint * 1.15;
	vec4 a = texture(stars_far, p / (900.0 * z) + cam / 13000.0);
	vec4 b = texture(stars_near, p / (1050.0 * z) + cam / 8000.0 + 0.37);
	c += a.rgb * a.a * 0.75 + b.rgb * b.a;
	COLOR = vec4(c, 1.0);
}
