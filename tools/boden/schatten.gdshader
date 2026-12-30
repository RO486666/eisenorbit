shader_type spatial;
render_mode unshaded, depth_draw_never, fog_disabled;
void fragment(){
	ALBEDO=vec3(.008,.009,.012);
	ALPHA=.72*(1.-smoothstep(.17,.5,length(UV-.5)));
}
