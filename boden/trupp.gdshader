shader_type spatial;
uniform bool enemy = false;
// Roter Saum um sichtbare Gegner
uniform float saum=0.0;
uniform float phase;
uniform float run;
uniform int moving_mask=-1;
uniform bool seated=false;
void vertex(){
	float stride=moving_mask<0 ? run : float((moving_mask >> (INSTANCE_ID % 16)) & 1);
	float side=sign(VERTEX.x);
	float step=phase+float(INSTANCE_ID)*1.6;
	float swing=sin(step)*side;
	float leg=1.-smoothstep(.2,.88,VERTEX.y);
	VERTEX.z+=leg*stride*swing*.38;
	VERTEX.y+=stride*(max(0.,cos(step)*side)*leg*.19+abs(swing)*.056);
	if (seated) {
		float knee = clamp((1.04-VERTEX.y)/.65,0.,1.);
		VERTEX.z -= knee*.54;
		VERTEX.y = VERTEX.y*.72 - .05;
	}
}
void fragment(){
	ALBEDO=enemy ? (COLOR.b>COLOR.r*2.6 ? vec3(.96,.075,.022) : COLOR.rgb*.29) : COLOR.rgb;
	// Visiere, Kristalle und Säure leuchten von selbst.
	EMISSION=ALBEDO*smoothstep(.90,.99,max(COLOR.r,max(COLOR.g,COLOR.b)))*(enemy ? .5 : 1.3);
	ROUGHNESS=.72;
	float rand=smoothstep(.45,.85,1.0-abs(dot(normalize(NORMAL),normalize(VIEW))))*saum;
	ALBEDO=mix(ALBEDO,vec3(.9,.03,.02),rand);
	EMISSION=mix(EMISSION,vec3(.85,.04,.02),rand);
}
