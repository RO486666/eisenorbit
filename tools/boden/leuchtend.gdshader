shader_type spatial;
// Bauteile mit Alpha unter 0.5 leuchten selbst.
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.a < 0.5 ? COLOR.rgb * 1.5 : vec3(0.0);
	ROUGHNESS = 0.6;
}
