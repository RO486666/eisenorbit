shader_type spatial;
uniform sampler2D flecken : repeat_enable,filter_linear_mipmap;
varying vec2 ort;
void vertex(){
	ort=VERTEX.xz;
}
void fragment(){
	float a=texture(flecken,ort*.014).r;
	float b=texture(flecken,ort*.054).r;
	float kies=texture(flecken,ort*.48).r;
	float spur=abs(ort.x-3.8+1.6*sin(ort.y*.13));
	float road=1.-smoothstep(2.4,4.6,spur+b);
	float tread=1.-smoothstep(.27,.75,abs(spur-1.6));
	float dry=smoothstep(.49,.84,.67*a+.32*b+.37*road+.12*kies);
	vec3 dirt=mix(vec3(.035,.089,.023),vec3(.17,.198,.061),b);
	vec3 mud=mix(vec3(.113,.072,.041),vec3(.37,.267,.16),b);
	ALBEDO=mix(dirt,mud,dry)*(.63+.65*kies)* (1.-.27*tread);
	ROUGHNESS=.96;
}
