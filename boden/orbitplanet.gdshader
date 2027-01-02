shader_type spatial;
render_mode unshaded, fog_disabled;
// Der Planet von oben beim Anflug. Das Bild aus dem Hauptspiel hat zwei Hälften: oben das Land bei Tag, unten die Lichter der Nacht.
uniform sampler2D surface: source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tone: source_color=vec3(1.0);
uniform vec3 air: source_color=vec3(.45,.72,1.0);
uniform float clouds=1.0;
uniform vec3 sun=vec3(-.5,.62,.6);
varying vec3 spot;
varying vec3 out_dir;
varying vec3 world;
float hash(vec3 p){ p=fract(p*.3183+.1); p*=17.0; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
float soft(vec3 p){
	vec3 i=floor(p); vec3 f=fract(p); f=f*f*(3.0-2.0*f);
	float a=mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y);
	float b=mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y);
	return mix(a,b,f.z);
}
float layers(vec3 p){
	float v=0.0; float k=.5;
	for(int i=0;i<5;i++){ v+=soft(p)*k; p=p*2.07+vec3(3.1,1.7,5.3); k*=.5; }
	return v;
}
void vertex(){
	spot=normalize(VERTEX);
	out_dir=normalize(mat3(MODEL_MATRIX)*VERTEX);
	world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
	vec3 p=normalize(spot);
	vec3 n=normalize(out_dir);
	// Küsten und Berge laufen leicht verwackelt, sonst sähe man die Bildpunkte.
	vec3 q=normalize(p+(vec3(layers(p*38.0),layers(p*38.0+7.0),layers(p*38.0+13.0))-.48)*.016);
	vec2 uv=vec2(atan(q.x,q.z)/TAU+.5,acos(clamp(q.y,-1.0,1.0))/PI);
	uv.y=clamp(uv.y,.01,.985)*.5;
	vec3 c=textureLod(surface,uv,0.0).rgb*tone;
	float fine=layers(p*90.0);
	c*=.62+.76*fine;
	float day=clamp(dot(n,normalize(sun)),0.0,1.0);
	float veil=smoothstep(.50,.72,layers(p*vec3(9.0,13.0,9.0)+layers(p*21.0)*1.3))*clouds;
	float cast=smoothstep(.50,.72,layers((p+vec3(.006,.0,.004))*vec3(9.0,13.0,9.0)+layers(p*21.0)*1.3))*clouds;
	c*=1.0-.45*cast;
	c=mix(c,vec3(.95,.97,1.0),veil*.88);
	c*=.10+1.05*pow(day,.8);
	float edge=1.0-clamp(dot(normalize(CAMERA_POSITION_WORLD-world),n),0.0,1.0);
	c=mix(c,air*(.25+.95*day),smoothstep(.45,1.0,edge)*.85);
	ALBEDO=c;
}
