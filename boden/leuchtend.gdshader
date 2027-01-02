shader_type spatial;
// Gemeinsame Oberfläche aller gebauten Dinge: Flecken, Regenfahnen, Risse, Moos und Erde am Boden.
// Lampen (Alpha unter 0.5 oder helles Türkis) leuchten selbst.
global uniform float welt; // 0 Grasland, 1 Wüste, 2 Eis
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
	float flat_=max(normalize(side).y,0.0);
	// Auf der Straße liegt ein weicher Schleier aus Körnern, sonst sieht es nach Tarnmuster aus.
	float road=1.0-smoothstep(.06,.14,ground);
	float veil=.30+.45*smoothstep(.25,.85,soft(vec3(place.x*.10,3.0,place.z*.21)))+.5*(soft(place*23.0)-.5)+.25*(fine-.5);
	if(welt<.5) tone=mix(tone,vec3(.075,.105,.032),moss);
	else if(welt<1.5){
		// Flugsand sammelt sich in den Ecken und auf allem Flachen.
		float drift=smoothstep(.38,.80,.6*soft(vec3(place.x*.16,0.0,place.z*.34)+21.0)+.3*soft(place*.9)+.14*fine);
		tone=mix(tone,vec3(.42,.28,.16)*(.85+.3*fine),clamp(mix(moss+drift*flat_*.75,veil,road),0.0,.85));
	}else{
		// Schnee liegt oben auf, auf der Straße nur in Flecken.
		float cover=smoothstep(.36,.74,.6*soft(vec3(place.x*.15,0.0,place.z*.32)+5.0)+.3*soft(place*.8)+.14*fine);
		float snow=smoothstep(.55,.85,flat_)*mix(cover*.75,.55+.45*cover,smoothstep(.15,.5,ground));
		tone=mix(tone,vec3(.62,.69,.77)*(.88+.2*fine),clamp(mix(snow+moss*.5,veil,road),0.0,1.0));
	}
	vec3 soil=welt<.5?vec3(.13,.092,.055):welt<1.5?vec3(.30,.19,.11):vec3(.45,.52,.60);
	tone=mix(tone,soil,smoothstep(.5,.0,ground+.3*(big-.5))*.6*wall);
	ALBEDO=mix(tone,c,lamp);
	EMISSION=c*lamp*1.5;
	ROUGHNESS=.93;
	SPECULAR=.25;
}
