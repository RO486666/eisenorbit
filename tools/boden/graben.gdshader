shader_type spatial;
render_mode specular_disabled;
// Ausgehobene Erde: trocken und hell auf dem Wall, dunkel und feucht unten. UV.x ist der Abstand zum Grabenrand.
uniform sampler2D flecken:repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 karg1:source_color;
uniform vec3 karg2:source_color;
varying vec3 ort;
varying vec3 norm;
void vertex(){
	ort=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	norm=NORMAL;
}
void fragment(){
	float steil=1.0-abs(norm.y);
	vec2 p=mix(ort.xz,vec2(ort.x+ort.z,ort.y*1.6),step(.55,steil));
	float mid=texture(flecken,p*.09).r;
	float fine=texture(flecken,p*.8).r;
	float grit=texture(flecken,p*3.9).r;
	// Der Rand franst in den Bewuchs aus.
	if (UV.x>.62+.75*(fine-.5)+.5*(grit-.5)+.35*(mid-.5)) discard;
	float tief=clamp(-ort.y/.9,0.0,1.0);
	vec3 c=mix(karg1,karg2,.25+.7*mid)*(.34+.36*fine+.34*grit);
	// Schichten in der Wand
	c*=1.0-.20*steil*step(.5,fract(ort.y*4.5+mid*1.5));
	ALBEDO=c*mix(1.05,.42,tief);
	vec2 e=vec2(.06,0.0);
	float h=texture(flecken,p*.8).r;
	vec3 n=normalize(norm+vec3(h-texture(flecken,(p+e.xy)*.8).r,0.0,h-texture(flecken,(p+e.yx)*.8).r)*2.2);
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
	AO=mix(1.0,.45,tief);
	ROUGHNESS=mix(1.0,.8,tief);
}
