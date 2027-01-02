shader_type spatial;
// Vorschau-Soldat: nur der Umriss leuchtet, innen bleibt er fast durchsichtig.
render_mode unshaded,cull_back,depth_draw_always,shadows_disabled;
uniform vec4 tint : source_color=vec4(.3,.8,1.0,1.0);
varying float up;
void vertex(){ up=(MODEL_MATRIX*vec4(VERTEX,1.0)).y; }
void fragment(){
	float rim=pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),1.6);
	float band=.5+.5*sin(up*26.0-TIME*3.0);
	ALBEDO=mix(tint.rgb,vec3(1.0),rim*.35);
	ALPHA=clamp(.20+rim*.75+band*.08,0.0,.92);
}
