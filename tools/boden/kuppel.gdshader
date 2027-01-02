shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint: source_color=vec4(.4,.85,1.,1.);
uniform float power=1.;
uniform float flare=0.;
// Der große Schild der Fabrik: Waben, leuchtender Fuß und Wellen dort, wo etwas einschlägt.
uniform float grand=0.;
uniform vec3 hit=vec3(0.,1.,0.);
varying vec3 at;
void vertex(){ at=VERTEX; }
float comb(vec2 p){
	p.x*=1.1547;
	p.y+=mod(floor(p.x),2.)*.5;
	p=abs(mod(p,1.)-.5);
	return abs(max(p.x*1.5+p.y,p.y*2.)-1.);
}
void fragment(){
	float rim=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),2.6);
	float line=smoothstep(.93,1.,abs(sin(at.y*4.2)))*.10+smoothstep(.95,1.,abs(sin(atan(at.z,at.x)*9.)))*.07;
	vec3 glow=tint.rgb*(rim*.75+line+.035+flare*.35);
	if(grand>.5){
		vec3 n=normalize(at);
		float cell=1.-smoothstep(.0,.07,comb(vec2(atan(n.z,n.x)*9.,n.y*13.)));
		cell*=smoothstep(1.,.82,n.y);
		float sweep=pow(.5+.5*sin(n.y*7.-TIME*1.3+sin(atan(n.z,n.x)*3.)*.8),6.);
		float foot=exp(-max(n.y,0.)*16.);
		float away=acos(clamp(dot(n,normalize(hit)),-1.,1.));
		float front=(1.-flare)*.85;
		float wave=flare*(exp(-pow((away-front)*16.,2.))*1.5+exp(-away*away*70.)*flare*1.6);
		float near=flare*exp(-away*3.5);
		glow=tint.rgb*(rim*.42+.016+cell*(.07+.13*sweep+near*1.1)+foot*.55+wave);
		if(at.y<0.) discard;
	}
	if(!FRONT_FACING) glow*=grand>.5?.45:0.;
	ALBEDO=glow*(.35+.65*power);
	ALPHA=1.;
}
