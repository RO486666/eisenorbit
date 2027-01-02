shader_type spatial;
render_mode depth_draw_never,cull_disabled;
// Wasser, Lava, Säure und zugefrorene Seen. Der Rand folgt dem Umriss aus seen.gd.
uniform sampler2D noise:repeat_enable,filter_linear_mipmap;
uniform vec3 tief:source_color;
uniform vec3 hell:source_color;
uniform vec3 ufer:source_color;
uniform float glut=0.0;
uniform float fluss=1.0;
uniform float schaum=.5;
uniform float eis=0.0;
varying vec2 ort;
void vertex(){ ort=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz; }
void fragment(){
	// UV.x: 0 Mitte, 1 Wasserkante, darüber der nasse Streifen
	float t=TIME*fluss;
	float mid=texture(noise,ort*.07).r;
	float fine=texture(noise,ort*.7).r;
	float q=UV.x+(mid-.5)*.22+(fine-.5)*.05;
	vec2 move=vec2(t*.010,t*.006);
	float w1=texture(noise,ort*.05+move).r;
	float w2=texture(noise,ort*.11-move*1.7+.4).r;
	float kamm=texture(noise,ort*.5+move*6.0).r;
	float inside=smoothstep(1.0,.955,q);
	float deep=smoothstep(.98,.45,q);
	vec3 c=mix(hell,tief,deep);
	c*=.75+.55*w1;
	float line=1.0-smoothstep(.0,.09,abs(w1-w2));
	if(glut>.0){
		// Kühle Schollen treiben auf der Glut.
		float crust=smoothstep(.50,.60,w1*.6+w2*.4+.10*(kamm-.5)+.15*(1.0-deep));
		ALBEDO=mix(c*.5,vec3(.018,.014,.013),crust)*inside+(1.0-inside)*ufer*.35;
		EMISSION=(mix(hell,tief,.35+.4*w2)*(1.0-crust)*(1.1+1.3*line)+tief*crust*line*.25)*glut*inside+hell*glut*.22*smoothstep(1.35,1.0,q)*(1.0-inside);
		ROUGHNESS=.9;
	}else{
		float foam=smoothstep(.80,.97,q+.10*sin(t*.8+mid*18.0))*inside*schaum*smoothstep(.35,.6,kamm);
		float split=(1.0-smoothstep(.0,.02,abs(texture(noise,ort*.035+.2).r-.5)))*eis;
		c=mix(c,hell*1.5,line*.22*(1.0-eis)+foam*.6+split*.55);
		ALBEDO=mix(ufer*(.5+.5*fine),c,inside);
		ROUGHNESS=mix(.9,.12+.25*kamm+.2*eis,inside);
		SPECULAR=.6*inside;
		vec2 tilt=vec2(w1-w2,kamm-.5)*(1.0-eis)*.35;
		NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(tilt.x,1.0,tilt.y)),0.0)).xyz);
	}
	ALPHA=clamp(smoothstep(1.42,1.08,q+(fine-.5)*.2),0.0,1.0)*mix(.85,1.0,inside);
}
