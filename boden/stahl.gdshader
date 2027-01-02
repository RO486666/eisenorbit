shader_type spatial;
// Gebrauchter Stahl: Kratzer, Rostfahnen, Schlamm am Fahrwerk, Lampen leuchten.
uniform float wear=1.0;
uniform float soot=0.0;
global uniform float welt;
varying vec3 place;
varying vec3 side;
float hash(vec3 p){ return fract(sin(dot(p,vec3(12.99,78.23,37.72)))*43758.55); }
float soft(vec3 p){
	vec3 i=floor(p); vec3 f=fract(p); f=f*f*(3.0-2.0*f);
	float a=mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y);
	float b=mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y);
	return mix(a,b,f.z);
}
void vertex(){ place=VERTEX; side=NORMAL; }
void fragment(){
	vec3 c=COLOR.rgb;
	float lamp=step(.55,c.g)*step(c.r*1.5,c.b)+step(.9,c.r)*step(c.b,.1)+step(COLOR.a,.5);
	lamp=clamp(lamp,0.0,1.0)*(1.0-soot);
	float streak=soft(vec3(place.x*7.0,place.y*.9,place.z*7.0));
	float patch_=soft(place*1.7+3.0);
	float rust=smoothstep(.60,.80,streak*.55+patch_*.5)*(1.0-abs(side.y)*.6)*wear;
	float scratch=smoothstep(.80,.86,soft(place*vec3(3.0,19.0,5.0)+7.0))*.5*wear;
	float mud=smoothstep(1.35,.45,place.y+.35*patch_)*.75;
	vec3 tone=c*(.84+.30*patch_);
	tone=mix(tone,vec3(.235,.095,.040)*(.6+.6*streak),rust*.72);
	tone=mix(tone,tone*.55+vec3(.06),scratch);
	tone=mix(tone,welt<.5?vec3(.135,.095,.058):welt<1.5?vec3(.40,.27,.155):vec3(.50,.56,.63),mud);
	// Sandstaub oder Schnee bleibt auf allem Flachen liegen.
	float lie=smoothstep(.55,.95,side.y)*smoothstep(.38,.62,soft(place*2.3+11.0)*.7+.3*patch_)*min(1.0,welt);
	tone=mix(tone,welt<1.5?vec3(.42,.29,.17):vec3(.60,.67,.75),lie*(welt<1.5?.55:.8)*(1.0-soot));
	tone=mix(tone,vec3(.022,.019,.017)+tone*.16,soot*(.72+.28*patch_));
	ALBEDO=mix(tone,c,clamp(lamp,0.0,1.0));
	EMISSION=c*clamp(lamp,0.0,1.0)*1.15;
	ROUGHNESS=mix(.48,.95,max(rust,mud));
	METALLIC=.25*(1.0-max(rust,mud));
}
