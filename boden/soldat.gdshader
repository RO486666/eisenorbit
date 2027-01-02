shader_type spatial;
// Haltung aus der Datei: drei Bildpunkte pro Knochen, eine Zeile pro Bild der Bewegung.
uniform sampler2D poses : filter_nearest,repeat_disable;
uniform float fixed_row=-1.0;
uniform vec4 wash : source_color=vec4(0.0);
uniform float ghost=0.0;
global uniform float welt;
varying float kind;
varying vec3 place;
mat4 grab(int b,int r){
	vec4 x=texelFetch(poses,ivec2(b*3,r),0);
	vec4 y=texelFetch(poses,ivec2(b*3+1,r),0);
	vec4 z=texelFetch(poses,ivec2(b*3+2,r),0);
	return mat4(vec4(x.x,y.x,z.x,0.0),vec4(x.y,y.y,z.y,0.0),vec4(x.z,y.z,z.z,0.0),vec4(x.w,y.w,z.w,1.0));
}
mat4 pose(int b,float row){
	int r=int(floor(row));
	float t=row-floor(row);
	mat4 a=grab(b,r);
	if(t<.01) return a;
	mat4 n=grab(b,r+1);
	return a*(1.0-t)+n*t;
}
void vertex(){
	int b=int(UV.x+.5);
	place=VERTEX;
	float row=fixed_row>=0.0 ? fixed_row : INSTANCE_CUSTOM.x;
	mat4 m=pose(b,row);
	if(fixed_row<0.0 && INSTANCE_CUSTOM.z>.01) m=m*(1.0-INSTANCE_CUSTOM.z)+pose(b,INSTANCE_CUSTOM.y)*INSTANCE_CUSTOM.z;
	kind=fixed_row>=0.0 ? .5 : INSTANCE_CUSTOM.w;
	VERTEX=(m*vec4(VERTEX,1.0)).xyz;
	NORMAL=normalize(mat3(m)*NORMAL);
}
void fragment(){
	vec3 c=COLOR.rgb;
	float top=max(c.r,max(c.g,c.b));
	float shine=smoothstep(.90,.99,top)*step(.25,abs(c.r-c.b));
	// Abnutzung: Erde an den Beinen, jeder Soldat etwas anders.
	float dirt=smoothstep(.75,.05,place.y)*(.2+.35*kind)+.10*fract(sin(dot(floor(place*23.0),vec3(12.9,78.2,37.7)))*43758.5);
	c=mix(c*(.90+.18*kind),welt<.5?vec3(.20,.145,.09):welt<1.5?vec3(.42,.28,.16):vec3(.58,.65,.72),clamp(dirt,0.0,.5)*(1.0-shine));
	c=mix(c,wash.rgb,wash.a);
	ALBEDO=c;
	EMISSION=COLOR.rgb*shine*1.5*(1.0-wash.a);
	ROUGHNESS=.58;
	METALLIC=.12;
}
