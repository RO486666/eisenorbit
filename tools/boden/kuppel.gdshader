shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec4 tint: source_color=vec4(.4,.85,1.,1.);
uniform float power=1.;
uniform float flare=0.;
varying vec3 at;
void vertex(){ at=VERTEX; }
void fragment(){
	float rim=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),2.6);
	float line=smoothstep(.93,1.,abs(sin(at.y*4.2)))*.10+smoothstep(.95,1.,abs(sin(atan(at.z,at.x)*9.)))*.07;
	ALBEDO=tint.rgb*(rim*.75+line+.035+flare*.35)*(.35+.65*power);
	ALPHA=1.;
}
