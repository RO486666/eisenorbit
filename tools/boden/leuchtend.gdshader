shader_type spatial;
// Gemeinsame Oberfläche aller gebauten Dinge: Flecken, Regenfahnen, Risse, Moos und Erde am Boden.
// Lampen (Alpha unter 0.5 oder helles Türkis) leuchten selbst.
varying vec3 place;
varying vec3 side;
varying float ground;
float hash(vec3 p){ p=fract(p*.3183+.1); p*=17.0; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
float soft(vec3 p){
	vec3 i=floor(p); vec3 f=fract(p); f=f*f*(3.0-2.0*f);
	float a=mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y);
	float b=mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y);
	return mix(a,b,f.z);
}
void vertex(){
	vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec3 at=floor(MODEL_MATRIX[3].xyz/8.0);
	place=VERTEX+vec3(at.x,0.0,at.z)*3.7;
	side=mat3(MODEL_MATRIX)*NORMAL;
	ground=w.y;
}
void fragment() {
	vec3 c=COLOR.rgb;
	float lamp=max(step(COLOR.a,.5),step(.55,c.g)*step(c.r*1.5,c.b));
	float big=soft(place*1.3);
	float fine=soft(place*9.0);
	float wall=1.0-abs(normalize(side).y);
	float streak=soft(vec3(place.x*6.0,place.y*.7,place.z*6.0));
	vec3 tone=c*(.72+.42*big+.22*(fine-.5));
	tone*=1.0-.38*smoothstep(.55,.85,streak)*wall;
	float crack=1.0-smoothstep(.0,.035,abs(soft(place*2.3+7.0)-.5));
	tone*=1.0-.35*crack*smoothstep(.45,.7,big);
	float chip=smoothstep(.76,.84,soft(place*4.3+3.0));
	tone=mix(tone,tone*1.45+.015,chip*.5);
	float moss=smoothstep(.45,.8,soft(place*1.9+13.0))*(smoothstep(.9,.0,ground)*.55+max(normalize(side).y,0.0)*.28);
	tone=mix(tone,vec3(.075,.105,.032),moss);
	tone=mix(tone,vec3(.13,.092,.055),smoothstep(.5,.0,ground+.3*(big-.5))*.6*wall);
	ALBEDO=mix(tone,c,lamp);
	EMISSION=c*lamp*1.5;
	ROUGHNESS=.93;
	SPECULAR=.25;
}
