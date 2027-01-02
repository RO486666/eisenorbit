shader_type spatial;
uniform sampler2D flecken : repeat_enable,filter_linear_mipmap;
uniform int biome = 0;
uniform float bend = 0.0;
uniform float offset = 0.0;
varying vec2 ort;
void vertex(){
	ort=VERTEX.xz;
}
void fragment(){
	float a=texture(flecken,ort*.014+offset).r;
	float b=texture(flecken,ort*.054).r;
	float kies=texture(flecken,ort*.48).r;
	float spur=abs(ort.x-3.8+1.6*sin(ort.y*.13));
	if(bend>0.0){
		float main_lane=abs(ort.x-bend*sin(ort.y*.12));
		float crossing=abs(ort.y+3.0*sin(ort.x*.14));
		spur=min(main_lane,crossing*1.35);
	}
	float road=1.-smoothstep(2.4,4.6,spur+b);
	float tread=1.-smoothstep(.27,.75,abs(spur-1.6));
	float fein=texture(flecken,ort*2.9).r;
	// Grüne Flächen enden in Büscheln und Krümeln statt in weichen Wolken.
	float dry=smoothstep(.56,.74,.67*a+.32*b+.37*road+.16*(kies-.5)+.22*(fein-.5));
	vec3 dirt=mix(vec3(.050,.112,.030),vec3(.20,.235,.075),b);
	vec3 mud=mix(vec3(.113,.072,.041),vec3(.37,.267,.16),b);
	if (biome==1){
		// Windwellen im Sand, dunklerer Fels in den Fahrspuren
		float welle=sin(ort.x*2.1+ort.y*1.1+9.0*a+5.0*b);
		dirt=mix(vec3(.30,.175,.092),vec3(.50,.345,.20),a)*(1.0+.07*welle*smoothstep(.35,.6,b));
		mud=mix(vec3(.20,.125,.075),vec3(.38,.25,.15),b);
	}else if(biome==2){
		dirt=mix(vec3(.25,.39,.52),vec3(.80,.87,.92),a)*.74;
		mud=mix(vec3(.14,.21,.31),vec3(.5,.62,.75),b)*.74;
	}
	ALBEDO=mix(dirt,mud,dry)*(.55+.45*kies+.42*fein)* (1.-.27*tread);
	ROUGHNESS=.96;
}
