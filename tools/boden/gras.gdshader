shader_type spatial;
render_mode cull_disabled,specular_disabled;
// Halme wiegen sich im Wind, die Wurzel nimmt die Farbe des Bodens auf.
uniform float reach=85.0;
uniform vec3 unten=vec3(.05,.10,.028);
uniform vec3 oben1=vec3(.17,.27,.07);
uniform vec3 oben2=vec3(.42,.37,.14);
// Gräben schneiden hier ein Loch, siehe graben.gd
uniform sampler2D graben:filter_linear,repeat_disable,hint_default_white;
uniform float graben_weit=1.0;
varying float tip;
varying float shade;
void vertex(){
	vec3 root=MODEL_MATRIX[3].xyz;
	tip=UV.y;
	shade=INSTANCE_CUSTOM.x;
	float far=distance(root,CAMERA_POSITION_WORLD);
	VERTEX*=1.0-smoothstep(reach*.72,reach,far);
	if (texture(graben,root.xz/(2.0*graben_weit)+.5).r<.62) VERTEX*=0.0;
	float gust=sin(TIME*1.7+root.x*.21+root.z*.17)+.5*sin(TIME*3.9+root.x*.9);
	VERTEX.x+=tip*tip*gust*.055;
	VERTEX.z+=tip*tip*gust*.035;
	NORMAL=vec3(0.0,1.0,0.0);
}
void fragment(){
	ALBEDO=mix(unten,mix(oben1,oben2,shade),tip);
	NORMAL=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
	ROUGHNESS=1.0;
}
