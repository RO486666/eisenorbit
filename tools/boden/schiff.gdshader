shader_type spatial;
// Die Fregatte aus dem Hauptspiel von nahem: ihre eigene Farbe, dazu Plattenfugen, Hitzespuren und Ruß.
uniform sampler2D paint: source_color, filter_linear_mipmap_anisotropic;
varying vec3 place;
varying vec3 side;
float hash(vec3 p){ p=fract(p*.3183+.1); p*=17.0; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
float soft(vec3 p){
	vec3 i=floor(p); vec3 f=fract(p); f=f*f*(3.0-2.0*f);
	float a=mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y);
	float b=mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y);
	return mix(a,b,f.z);
}
float seam(float v,float width){
	float d=abs(fract(v)-.5)*2.0;
	float w=max(width,fwidth(v)*1.5);
	return smoothstep(1.0-w*2.0,1.0-w*.6,d)*min(1.0,width/w*1.4);
}
void vertex(){ place=VERTEX; side=NORMAL; }
void fragment(){
	vec3 c=texture(paint,UV).rgb;
	vec3 n=abs(normalize(side));
	// Platten liegen auf der Fläche, in die die Wand zeigt.
	vec2 q=n.y>.6 ? place.xz : n.x>n.z ? place.zy : place.xy;
	float row=floor(q.y/2.1);
	vec2 cell=vec2(q.x/(3.4+1.6*hash(vec3(row,1.0,5.0)))+hash(vec3(row,7.0,2.0)),q.y/2.1);
	float line=max(seam(cell.x,.008),seam(cell.y,.013));
	float plate=hash(vec3(floor(cell),3.0+floor(n.y*2.0)));
	float pale=smoothstep(.35,.7,min(c.r,min(c.g,c.b)));
	vec3 tone=c*mix(1.0,.66+.12*plate,pale);
	float big=soft(place*.45);
	float streak=soft(vec3(place.x*2.6,place.y*.35,place.z*2.6));
	tone*=.86+.22*big;
	tone*=1.0-.34*smoothstep(.55,.85,streak)*(1.0-n.y);
	// Der Eintritt hat Bauch und Bug verbrannt.
	float burn=smoothstep(3.6,.8,place.y+1.6*big)*.6+smoothstep(2.0,8.5,place.z+3.0*big)*.28;
	tone=mix(tone,vec3(.060,.046,.040),clamp(burn,0.0,.75));
	tone=mix(tone,tone*.42,line*.7);
	ALBEDO=tone;
	ROUGHNESS=mix(.55,.9,clamp(burn+big*.3,0.0,1.0));
	METALLIC=.12;
	SPECULAR=.4;
}
