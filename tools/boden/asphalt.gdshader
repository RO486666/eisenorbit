shader_type spatial;
render_mode depth_draw_never,cull_disabled,specular_disabled;
// Fahrbahn: eine Farbe über alle Stücke hinweg, darum sieht man an Kreuzungen keine Naht.
uniform sampler2D noise:repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 staub:source_color;
uniform float decke=.45;
uniform vec3 linie:source_color=vec3(.74,.68,.52);
// Gräben schneiden hier ein Loch, siehe graben.gd
uniform sampler2D graben:filter_linear,repeat_disable,hint_default_white;
uniform float graben_weit=1.0;
global uniform float befall;
uniform vec4 herde[5];
varying vec2 ort;
varying float half_;
varying float lines;
void vertex(){
	ort=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
	half_=UV2.x;
	lines=UV2.y;
}
void fragment(){
	if (texture(graben,ort/(2.0*graben_weit)+.5).r<.5) discard;
	float big=texture(noise,ort*.011+.4).r;
	float mid=texture(noise,ort*.07).r;
	float fine=texture(noise,ort*.9).r;
	float grit=texture(noise,ort*3.7).r;
	float side=abs(UV.x);
	vec3 c=vec3(.085,.086,.088)*(.86+.28*mid+.5*(grit-.5)+.25*(fine-.5));
	// Ausgebesserte Stellen und Risse
	c*=1.0-.22*smoothstep(.56,.60,texture(noise,ort*.031+.17).r);
	float crack=1.0-smoothstep(.0,.014,abs(texture(noise,ort*.045+.7).r-.5));
	c*=1.0-.45*crack*smoothstep(.45,.6,mid);
	// Reifenspuren glänzen dunkler
	c*=1.0-.16*(1.0-smoothstep(.25,.6,abs(side-half_*.48)));
	float worn=smoothstep(.30,.52,fine*.55+mid*.5);
	float edge=1.0-smoothstep(.045,.075,abs(side-half_+.36));
	float dash=(1.0-smoothstep(.06,.09,side))*step(fract(UV.y/5.0),.42)*step(2.5,half_);
	c=mix(c,linie*.62,max(edge*.75,dash)*lines*worn*.85);
	float veil=(.38+.62*smoothstep(.25,.90,big*.60+mid*.26+.14*fine+.30*smoothstep(half_*.3,half_,side)))*decke+(grit-.5)*.25*decke;
	c=mix(c,staub*(.5+.45*fine),clamp(veil,0.0,.92));
	if(befall>0.0){
		float brut=0.0;
		for(int i=0;i<5;i++) brut=max(brut,(1.0-smoothstep(.62,.92,length(ort-herde[i].xy)/max(herde[i].z,.1)+(mid-.5)*.9+(big-.5)*.6))*step(1.0,herde[i].z));
		float strang=1.0-smoothstep(.006,.035,abs(texture(noise,ort*.03+.13).r-.5));
		c=mix(c,mix(vec3(.10,.03,.055),vec3(.28,.08,.12),strang)*(.6+.8*fine),brut*.9);
	}
	ALBEDO=c;
	ROUGHNESS=.95;
	float show=smoothstep(.0,.75,COLOR.r+(mid-.5)*.8);
	ALPHA=clamp(smoothstep(half_+.18,half_-.10,side+(mid-.5)*1.1+(fine-.5)*.55)*show,0.0,1.0);
}
