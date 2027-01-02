shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled,shadows_disabled,skip_vertex_transform;
// Himmel über Korrun: Wolken, Nachbarwelt mit Ring, Gefecht im Orbit, Bergketten am Rand.
uniform vec3 top:source_color;
uniform vec3 low:source_color;
uniform vec3 haze:source_color;
uniform vec3 glow:source_color;
uniform vec3 sun=vec3(0,1,0);
uniform float cover=.45;
uniform float dark=0.0;
uniform float wind=1.0;
global uniform float welt;
uniform sampler2D noise:repeat_enable,filter_linear_mipmap;
varying vec3 dir;
void vertex(){
	dir=VERTEX;
	VERTEX=(VIEW_MATRIX*vec4(VERTEX+CAMERA_POSITION_WORLD,1.0)).xyz;
}
float hash(float n){ return fract(sin(n*127.1)*43758.5); }
float puff(vec2 p){ return textureLod(noise,p,0.0).r*.55+textureLod(noise,p*2.7+.3,0.0).r*.3+textureLod(noise,p*6.1+.7,0.0).r*.15; }
void fragment(){
	vec3 d=normalize(dir);
	float h=d.y;
	float up=clamp(h,0.0,1.0);
	vec3 c=mix(low,top,pow(up,.42));
	float facing=max(dot(d,sun),0.0);
	c+=glow*(pow(facing,7.0)*.20+pow(facing,420.0)*1.6)*(1.0-cover*.6);
	float clear=1.0-smoothstep(.55,.95,cover);
	// Sterne
	vec3 grid=floor(d*130.0);
	float star=step(.9965,hash(dot(grid,vec3(1.0,57.0,113.0))));
	c+=star*dark*clear*up*.9;
	// Nachbarwelt mit Ring
	vec3 away=normalize(vec3(.70,.235,-.67));
	vec3 right=normalize(cross(away,vec3(0,1,0)));
	vec3 over=cross(right,away);
	vec2 q=vec2(dot(d,right),dot(d,over))/.115;
	float ahead=step(0.0,dot(d,away));
	float r=length(q);
	float fade=(.34+.5*dark)*clear*ahead;
	float ball=smoothstep(1.0,.985,r);
	vec3 n=vec3(q,sqrt(max(0.0,1.0-r*r)));
	float lit=clamp(dot(n,normalize(vec3(dot(sun,right),dot(sun,over)*.5+.3,1.1))),0.0,1.0);
	float band=textureLod(noise,vec2(q.x*.08+.1,q.y*.55+q.x*.12),0.0).r;
	vec3 world=mix(vec3(.62,.42,.33),vec3(.92,.80,.66),band)*(.10+lit);
	c=mix(c,mix(c,c*.35+world*.8,.35+.45*lit+.2*dark),ball*clear*ahead);
	vec2 e=mat2(vec2(.94,-.34),vec2(.34,.94))*q;
	float ring=length(vec2(e.x,e.y*4.6));
	float band2=smoothstep(1.35,1.42,ring)*smoothstep(2.15,2.05,ring)*(.72+.28*sin(ring*38.0));
	c+=vec3(.95,.86,.74)*band2*fade*.42*(1.0-ball*step(0.0,e.y));
	// Gefecht im Orbit: kurze Blitze und Strahlen
	for(int i=0;i<4;i++){
		float t=TIME*.55+float(i)*.27;
		float k=floor(t);
		float s=k*7.0+float(i)*31.0;
		vec3 a=normalize(vec3(hash(s)-.5,.28+.5*hash(s+1.0),hash(s+2.0)-.5));
		float life=fract(t);
		float near_=max(dot(d,a),0.0);
		c+=vec3(1.0,.75,.5)*pow(near_,30000.0)*2.5*(1.0-life)*clear;
		vec3 way=normalize(cross(a,vec3(hash(s+3.0)-.5,hash(s+4.0)-.5,hash(s+5.0)-.5)));
		vec3 rel=d-a;
		float along=dot(rel,way);
		float off=length(rel-way*along);
		float beam=smoothstep(.0016,.0,off)*step(0.0,along)*step(along,.10*smoothstep(.0,.25,life))*step(life,.45);
		c+=mix(vec3(.45,.9,1.0),vec3(1.0,.42,.2),step(.5,hash(s+6.0)))*beam*1.3*clear;
	}
	// Wolken ziehen mit dem Wind
	vec2 uv=d.xz/(up+.16)*.085+vec2(TIME*.0011*wind,TIME*.0004*wind);
	float cloud=puff(uv);
	float body=smoothstep(.66-cover*.42,.86-cover*.34,cloud)*smoothstep(.0,.14,h);
	float thick=smoothstep(.45,.85,puff(uv+sun.xz*.012));
	vec3 bright=mix(low,vec3(1.0),.35*(1.0-dark));
	vec3 deep=mix(haze,top,.4)*.72;
	c=mix(c,mix(bright,deep,thick)+glow*pow(facing,5.0)*.14,body*.88);
	// Dunst und Bergketten verbergen den Kartenrand
	c=mix(haze,c,smoothstep(-.01,.20,h));
	float az=atan(d.x,d.z)/6.28318;
	float far_=.050+.085*textureLod(noise,vec2(az*2.0,.31),0.0).r+.02*textureLod(noise,vec2(az*9.0,.11),0.0).r;
	float mid=.015+.075*textureLod(noise,vec2(az*3.0,.77),0.0).r+.02*textureLod(noise,vec2(az*14.0,.52),0.0).r;
	c=mix(c,mix(haze,top*.55,.30),smoothstep(-.002,.002,far_-h)*.85);
	c=mix(c,mix(haze,welt<.5?vec3(.07,.10,.07):welt<1.5?vec3(.30,.14,.07):vec3(.55,.64,.74),.42),smoothstep(-.002,.002,mid-h));
	c=mix(c,haze*.9,smoothstep(.02,-.10,h)*.5);
	ALBEDO=c;
}
