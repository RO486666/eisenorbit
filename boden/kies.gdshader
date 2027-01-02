shader_type spatial;
render_mode depth_draw_never,cull_disabled,specular_disabled;
// Bankett neben der Straße: Kies und festgefahrene Erde, die in den Boden ausläuft.
uniform sampler2D noise:repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 karg1:source_color;
uniform vec3 karg2:source_color;
varying vec2 ort;
varying float half_;
void vertex(){
	ort=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
	half_=UV2.x;
}
void fragment(){
	float mid=texture(noise,ort*.09).r;
	float fine=texture(noise,ort*.8).r;
	float grit=texture(noise,ort*4.3).r;
	vec3 c=mix(karg1,karg2,.35+.5*fine)*(.35+.62*grit)*.92;
	ALBEDO=c;
	ROUGHNESS=1.0;
	float side=abs(UV.x);
	float show=smoothstep(.0,.8,COLOR.r+(mid-.5)*.8);
	ALPHA=clamp(smoothstep(half_+1.1,half_-1.3,side+(mid-.5)*3.2+(fine-.5)*1.6+(grit-.5)*.8)*show,0.0,1.0)*.9;
}
