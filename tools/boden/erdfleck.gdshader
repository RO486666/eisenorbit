shader_type spatial;
render_mode depth_draw_never,cull_disabled,specular_disabled;
uniform sampler2D noise:repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 karg1:source_color;
uniform vec3 karg2:source_color;
// Gräben schneiden hier ein Loch, siehe graben.gd
uniform sampler2D graben:filter_linear,repeat_disable,hint_default_white;
uniform float graben_weit=1.0;
varying vec2 ort;
void vertex(){ ort=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz; }
void fragment(){
	if (texture(graben,ort/(2.0*graben_weit)+.5).r<.5) discard;
	float big=texture(noise,ort*.022+.3).r;
	float mid=texture(noise,ort*.09).r;
	float fine=texture(noise,ort*.8).r;
	float grit=texture(noise,ort*3.9).r;
	ALBEDO=mix(karg1,karg2,.2+.7*mid)*(.32+.32*fine+.34*grit);
	ROUGHNESS=1.0;
	float d=length(UV)+(big-.5)*.9+(mid-.5)*.45+(fine-.5)*.22+(grit-.5)*.10;
	ALPHA=smoothstep(.86,.52,d)*COLOR.r;
}
