shader_type spatial;
render_mode cull_disabled,specular_disabled;
// Blätter und Nadeln werden aus den Karten ausgeschnitten, in der Ferne füllen sie sich, damit nichts flimmert.
global uniform float welt;
varying float away;
varying float up;
varying flat vec3 kind;
float hash(vec2 p){ return fract(sin(dot(p,vec2(41.3,289.1)))*45758.5); }
void vertex(){
	vec3 root=MODEL_MATRIX[3].xyz;
	float gust=sin(TIME*1.3+root.x*.21+root.z*.17)+.5*sin(TIME*2.9+root.x*.9+VERTEX.y);
	float shiver=sin(TIME*6.0+UV2.x*40.0)*.015;
	VERTEX.x+=UV2.y*(gust*.05+shiver);
	VERTEX.z+=UV2.y*(gust*.03+shiver);
	away=distance((MODEL_MATRIX*vec4(VERTEX,1.0)).xyz,CAMERA_POSITION_WORLD);
	kind=vec3(COLOR.a,UV2.x,0.0);
	up=normalize(mat3(MODEL_MATRIX)*NORMAL).y;
}
void fragment(){
	float full=smoothstep(35.0,110.0,away);
	vec3 c=COLOR.rgb;
	if(kind.x<.25){
		// Pilzhüte und Kristalle leuchten von innen.
		EMISSION=c*(.55+.25*sin(TIME*.9+kind.y*6.0));
	}else if(kind.x<.5){
		// Nadelzweig: Stiel mit schrägen Nadeln, zur Spitze schmaler
		float side=abs(UV.y-.5)*2.0;
		float wide=(1.0-UV.x*.85)*smoothstep(-.1,.18,UV.x);
		float needle=abs(fract((UV.x-side*.20)*11.0+kind.y)-.5)*2.0;
		if(side>wide || (needle>mix(.62,1.1,full) && side>.10)) discard;
		c*=.9+.6*side;
	}else if(kind.x<.9){
		vec2 g=UV*4.4;
		vec2 id=floor(g);
		float a=hash(id+kind.y*17.0)*6.283;
		vec2 p=fract(g)-.5;
		p=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p;
		float leaf=length(p*vec2(1.0,1.75));
		if(leaf>mix(.49,.66,full) || length(UV-.5)>.56) discard;
		c*=.95+.5*hash(id+kind.y*7.0);
		c*=1.0-.25*smoothstep(.05,.0,abs(p.y))*(1.0-full);
	}
	// Im Eis liegt Schnee auf Zweigen und Steinen.
	if(welt>1.5 && kind.x>.25) c=mix(c,vec3(.64,.71,.79),smoothstep(.35,.8,up+.35*(hash(floor(UV*7.0)+kind.y*9.0)-.5))*.85);
	if(!FRONT_FACING) NORMAL=-NORMAL;
	ALBEDO=c;
	ROUGHNESS=1.0;
	if(kind.x<.9) BACKLIGHT=c*.8;
}
