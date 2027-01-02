shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// Der Nebel aus dem Hauptspiel: Rot, Grün und Blau sind dort keine Farben, sondern drei Schichten.
uniform sampler2D layers: filter_linear_mipmap, repeat_enable;
uniform vec3 one: source_color=vec3(.20,.34,.72);
uniform vec3 two: source_color=vec3(.55,.24,.62);
varying vec3 way;
void vertex(){ way=normalize(VERTEX); }
void fragment(){
	vec3 d=normalize(way);
	vec3 w=pow(abs(d),vec3(4.0)); w/=w.x+w.y+w.z;
	vec3 m=textureLod(layers,d.zy*.42+.3,0.0).rgb*w.x+textureLod(layers,d.xz*.42+.6,0.0).rgb*w.y+textureLod(layers,d.xy*.42+.1,0.0).rgb*w.z;
	vec3 c=vec3(.006,.009,.020)+one*m.r*.34+two*m.g*.26+vec3(.75,.85,1.0)*m.b*.20;
	ALBEDO=c;
}
