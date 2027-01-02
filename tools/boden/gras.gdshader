shader_type spatial;
render_mode cull_disabled,specular_disabled;
// Halme wiegen sich im Wind, die Wurzel nimmt die Farbe des Bodens auf.
uniform float reach=85.0;
global uniform float welt;
varying float tip;
varying float shade;
void vertex(){
	vec3 root=MODEL_MATRIX[3].xyz;
	tip=UV.y;
	shade=INSTANCE_CUSTOM.x;
	float far=distance(root,CAMERA_POSITION_WORLD);
	VERTEX*=1.0-smoothstep(reach*.72,reach,far);
	float gust=sin(TIME*1.7+root.x*.21+root.z*.17)+.5*sin(TIME*3.9+root.x*.9);
	VERTEX.x+=tip*tip*gust*.055;
	VERTEX.z+=tip*tip*gust*.035;
	NORMAL=vec3(0.0,1.0,0.0);
}
void fragment(){
	vec3 low=vec3(.05,.10,.028);
	vec3 high=mix(vec3(.17,.27,.07),vec3(.42,.37,.14),shade);
	if(welt>1.5){
		low=vec3(.30,.33,.33);
		high=mix(vec3(.50,.52,.46),vec3(.66,.72,.78),shade);
	}else if(welt>.5){
		low=vec3(.30,.15,.05);
		high=mix(vec3(.46,.33,.12),vec3(.62,.47,.20),shade);
	}
	ALBEDO=mix(low,high,tip);
	NORMAL=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
	ROUGHNESS=1.0;
}
