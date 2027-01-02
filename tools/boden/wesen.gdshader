shader_type spatial;
// Beine gehen im Takt des Weges, Farben mit Alpha unter 0.5 leuchten.
uniform float walk=0.0;
uniform float stride=0.0;
uniform float pulse=0.0;
uniform float hover=0.0;
// Gewachsenes atmet: die Haut hebt und senkt sich
uniform float atem=0.0;
varying vec3 place;
void vertex(){
	place=VERTEX;
	float a=6.2832*(walk+UV.x);
	VERTEX.z+=-cos(a)*UV.y*.62*stride;
	VERTEX+=NORMAL*atem*(.5+.5*sin(TIME*1.5+pulse+VERTEX.z*.45+VERTEX.y*.3))*smoothstep(0.0,1.5,VERTEX.y);
	VERTEX.y+=hover*.11*sin(TIME*1.7+pulse);
	VERTEX.y+=max(0.0,sin(a))*UV.y*.55*stride;
}
void fragment(){
	// Adern und Flecken, damit Haut und Schale nicht wie Plastik wirken.
	float vein=sin(place.x*4.1+sin(place.z*3.3)*1.6)*sin(place.y*5.2+sin(place.x*2.7)*1.3)*sin(place.z*3.7);
	ALBEDO=COLOR.rgb*(.86+.34*vein);
	EMISSION=COLOR.a<.5 ? COLOR.rgb*(1.25+.35*sin(TIME*2.3+pulse)) : vec3(0.0);
	ROUGHNESS=.5;
	METALLIC=.05;
}
