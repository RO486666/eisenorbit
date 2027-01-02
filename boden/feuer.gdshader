shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;
uniform sampler2D frames : source_color, filter_linear;
uniform float time;
void vertex(){
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
vec4 read_frame(float n,vec2 uv){
	return texture(frames,(vec2(mod(n,5.),floor(n/5.))+uv)/vec2(10.,5.));
}
void fragment(){
	float f=clamp(time*15.,0.,23.99);
	vec4 color=mix(read_frame(floor(f),UV),read_frame(floor(f)+1.,UV),fract(f));
	float fade=1.-smoothstep(1.15,1.6,time);
	ALBEDO=color.rgb*1.08;
	ALPHA=color.a*fade;
}
