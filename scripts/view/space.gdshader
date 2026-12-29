shader_type canvas_item;
// Hintergrund in einem Durchgang: Nebel in zwei Farben, zwei Sternebenen mit Parallaxe und das
// Streulicht der Sonnen. nebula: R kühler Schleier, G warmer Schleier, B helle Fäden.
uniform sampler2D nebula : repeat_enable, filter_linear_mipmap;
uniform sampler2D stars_far : repeat_enable, filter_linear_mipmap;
uniform sampler2D stars_near : repeat_enable, filter_linear_mipmap;
uniform vec2 cam;
uniform vec2 view_size = vec2(1280.0, 720.0);
uniform float zoom = 0.6;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 suns[2];                      // Orte in der Welt
uniform vec3 sunlight = vec3(1.0, 0.7, 0.4);
uniform float reach = 5000.0;              // so weit trägt das Streulicht

void fragment() {
	vec2 p = (UV - 0.5) * view_size;
	float z = mix(1.0, zoom, 0.35);
	vec3 n = texture(nebula, p / (2300.0 * z) + cam / 34000.0).rgb;
	n *= n;
	vec2 w = cam + p / zoom;
	float d = min(distance(w, suns[0]), distance(w, suns[1]));
	float wide = exp(-d / reach), close = exp(-d / (reach * 0.22));
	vec3 cool = vec3(0.020, 0.115, 0.170) * (0.4 + tint);
	vec3 warm = mix(vec3(0.42, 0.155, 0.045), sunlight * 0.42, 0.35);
	vec3 c = vec3(0.0016, 0.0030, 0.0066);
	c += n.r * mix(cool, warm, wide * 0.45) * (0.75 + 1.1 * wide);
	c += n.g * warm * (0.26 + 1.25 * wide);
	c += n.b * mix(vec3(0.10, 0.26, 0.34) * (0.4 + tint), sunlight, 0.25 + 0.6 * wide) * (0.35 + 0.9 * wide);
	c += sunlight * (wide * wide * 0.020 + close * 0.15);
	vec4 a = texture(stars_far, p / (900.0 * z) + cam / 13000.0);
	vec4 b = texture(stars_near, p / (1050.0 * z) + cam / 8000.0 + 0.37);
	float thin = 1.0 - 0.7 * min(1.0, n.r + n.g);
	c = pow(c * (1.0 - 0.45 * dot(UV - 0.5, UV - 0.5) * 2.0), vec3(1.0 / 2.2));
	c += (a.rgb * a.a * 0.70 + b.rgb * b.a * 0.95) * thin;
	// Ein Hauch Rauschen, damit die dunklen Verläufe keine Stufen zeigen
	c += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 160.0;
	COLOR = vec4(c, 1.0);
}
