shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Rauch, Staub und Flammen, immer zur Kamera gedreht. Farbe und Deckkraft stehen je Instanz.
// Kräftiges Orange wird zur Flamme: aufrecht, oben spitz, mit heißem Kern.
varying float grain;
varying float fire;
float hash(vec2 p){ return fract(sin(dot(p,vec2(41.3,289.1)))*45758.5); }
float soft(vec2 p){
	vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex(){
	vec3 center=MODEL_MATRIX[3].xyz;
	float size=length(MODEL_MATRIX[0].xyz);
	float turn=MODEL_MATRIX[1].x/max(size,.001);
	fire=step(.9,COLOR.r)*step(COLOR.b*2.0,COLOR.r);
	float angle=turn*3.14*(1.-fire*.93);
	vec2 corner=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*(VERTEX.xy*vec2(1.,1.+.45*fire));
	grain=turn*9.;
	MODELVIEW_MATRIX=VIEW_MATRIX;
	VERTEX=center+(INV_VIEW_MATRIX[0].xyz*corner.x+INV_VIEW_MATRIX[1].xyz*corner.y)*size;
}
void fragment(){
	vec2 p=UV*2.-1.;
	if(fire>.5){
		float high=(1.-p.y)*.5;
		float lick=soft(vec2(p.x*2.6+grain*7.,p.y*2.1+TIME*4.2+grain*3.))*.65+soft(vec2(p.x*6.+grain,p.y*4.5+TIME*7.))*.35;
		vec2 q=vec2(p.x*(1.+1.1*high*high)+(lick-.5)*.7*high,p.y*.95+.12);
		float heat=1.-length(q)+(lick-.55)*.75;
		ALBEDO=mix(COLOR.rgb*vec3(1.05,.62,.45),mix(COLOR.rgb,vec3(1.,.90,.58),smoothstep(.45,.95,heat)),smoothstep(.12,.5,heat))*1.5;
		ALPHA=COLOR.a*smoothstep(.10,.42,heat);
	}else{
		// Quellender Rand: Körnung frisst die Wolke von außen an.
		float billow=soft(p*1.9+grain*5.)*.6+soft(p*4.7+grain*2.)*.4;
		float body=1.-length(p)+(billow-.5)*.75;
		ALBEDO=COLOR.rgb*(.90+.30*billow-.16*p.y);
		ALPHA=COLOR.a*smoothstep(.02,.62,body)*(1.-smoothstep(.82,1.,length(p)));
	}
}
