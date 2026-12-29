shader_type canvas_item;
render_mode blend_premul_alpha;
// Brennende Sonne: glühende Scheibe mit feiner Körnung, Lichthof, Strahlenkranz und Protuberanzen.
uniform sampler2D rough : repeat_enable, filter_linear_mipmap;
uniform vec3 hot : source_color = vec3(1.0, 0.93, 0.7);
uniform vec3 mid : source_color = vec3(1.0, 0.6, 0.15);
uniform vec3 cool : source_color = vec3(0.75, 0.16, 0.03);
uniform float now = 0.0;
uniform float span = 4.4;

// Flammenbogen am Rand: at in Radien gemessen, dir ist seine Mitte am Umfang.
float arch(vec2 p, vec2 dir, float wide, float high, float rag) {
	vec2 q = vec2(dot(p, vec2(-dir.y, dir.x)), dot(p, dir) - 0.985);
	float d = length(q / vec2(wide, high)) - 1.0 + rag;
	return exp(-abs(d) * 4.5) * 0.6 * smoothstep(-0.03, 0.02, q.y) + exp(-max(d, 0.0) * 12.0) * 0.16 * step(0.0, q.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * span;
	float rr = length(p);
	float e = max(rr - 1.0, 0.0);
	float soft = fwidth(rr) + 0.012;
	float disc = 1.0 - smoothstep(1.0 - soft, 1.0 + soft * 0.3, rr);
	float beat = 0.94 + 0.06 * sin(now * 0.55) + 0.03 * sin(now * 1.31);
	// Weiter Lichthof, läuft bis zum Rand der Fläche sauber auf null aus.
	float fade = smoothstep(span, 1.2, rr);
	vec3 add = mid * (0.62 * exp(-e * 3.4) + 0.30 * exp(-e * 1.15)) * fade * beat;
	add += mix(mid, hot, 0.7) * exp(-e * 13.0) * 0.55 * beat;
	if (rr > 0.9 && rr < 3.0) {
		float ang = atan(p.y, p.x) / 6.28318;
		float lod = log2(max(1.0, fwidth(rr) * 300.0));   // eigene Stufe, sonst Strich an der Winkelnaht
		float f = textureLod(rough, vec2(ang * 2.0 + now * 0.0015, rr * 0.30 - now * 0.016), lod).r;
		float g = textureLod(rough, vec2(ang * 5.0, rr * 0.55 - now * 0.036), lod).g;
		float ray = textureLod(rough, vec2(ang * 7.0 - now * 0.002, 0.37 + now * 0.004), lod + 1.0).r;
		float ray2 = textureLod(rough, vec2(ang * 3.0 + now * 0.003, 0.71), lod + 1.0).g;
		float heat = f * 0.6 + g * 0.5;
		float tongue = exp(-e * (10.5 - heat * 8.0));
		float beams = smoothstep(0.50, 0.95, ray * 0.55 + ray2 * 0.6) * exp(-e * 1.9) * smoothstep(3.0, 1.6, rr);
		add += mix(cool, mix(mid, hot, 0.55), clamp(tongue * 1.25, 0.0, 1.0)) * tongue * (0.35 + heat * 0.75);
		add += mix(mid, hot, 0.25) * beams * 0.55;
		// Drei Bögen steigen auf und fallen wieder zusammen.
		for (int i = 0; i < 3; i++) {
			float t = now * (0.045 + 0.011 * float(i)) + float(i) * 0.37;
			float at = (floor(t) * 2.4 + float(i) * 2.1) + 0.12 * fract(t);
			float life = sin(fract(t) * 3.14159);
			float loop = arch(p, vec2(cos(at), sin(at)), 0.10 + 0.05 * float(i), (0.13 + 0.05 * float(i)) * life + 0.01, (g - 0.55) * 0.55);
			add += mix(cool, hot, 0.45 + loop * 0.4) * loop * life * 0.95;
		}
	}
	vec3 c = vec3(0.0);
	if (disc > 0.0) {
		float z = sqrt(max(0.0, 1.0 - rr * rr));
		vec2 uv = p / (0.62 + z * 0.62) * 0.42;
		vec2 w = texture(rough, uv * 1.6 + vec2(now * 0.004, now * 0.003)).rb - 0.5;
		float big = texture(rough, uv * 1.9 + w * 0.22 - vec2(now * 0.005, 0.0)).r;
		float fine = texture(rough, uv * 8.0 + w * 0.40 + vec2(0.0, now * 0.010)).g;
		float grain = texture(rough, uv * 21.0 - w * 0.35 - vec2(now * 0.014, 0.0)).r;
		float heat = 0.40 + z * 0.30 + (big - 0.55) * 0.55 + (fine - 0.58) * 0.42 + (grain - 0.55) * 0.34;
		c = mix(cool * 1.15, mid, smoothstep(0.12, 0.50, heat));
		c = mix(c, mix(mid, hot, 0.75), smoothstep(0.46, 0.78, heat));
		c += hot * smoothstep(0.74, 1.25, heat) * 0.45;
		// Zum Rand hin tiefer in der Farbe, ganz außen legt sich der Lichthof darüber.
		c *= mix(0.72, 1.0, z);
		c += mix(mid, hot, 0.35) * pow(1.0 - z, 3.0) * 0.55;
		c += mid * 0.10 * beat;
	}
	vec3 o = c * disc + add * (1.0 - disc);
	// Zu Helles behält seinen Farbton und geht sanft in die heiße Farbe über, statt gelbgrün auszubrennen.
	float peak = max(max(o.r, max(o.g, o.b)), 1.0);
	o = mix(o / peak, hot, (1.0 - exp(-(peak - 1.0) * 0.75)) * 0.9);
	COLOR = vec4(o, max(disc, clamp(dot(add, vec3(0.30)), 0.0, 0.75) * (1.0 - disc)));
}
