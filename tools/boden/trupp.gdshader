shader_type spatial;
uniform float phase;
uniform float run;
void vertex(){
	float side=sign(VERTEX.x);
	float step=phase+float(INSTANCE_ID)*1.6;
	float swing=sin(step)*side;
	float leg=1.-smoothstep(.2,.88,VERTEX.y);
	VERTEX.z+=leg*run*swing*.38;
	VERTEX.y+=run*(max(0.,cos(step)*side)*leg*.19+abs(swing)*.056);
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=.72;
}
