shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Weiche Wolken, immer zur Kamera gedreht. Farbe und Deckkraft stehen je Instanz.
varying float grain;
void vertex(){
	vec3 center=MODEL_MATRIX[3].xyz;
	float size=length(MODEL_MATRIX[0].xyz);
	float turn=MODEL_MATRIX[1].x/max(size,.001);
	float angle=turn*3.14;
	vec2 corner=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*VERTEX.xy;
	grain=turn*9.;
	MODELVIEW_MATRIX=VIEW_MATRIX;
	VERTEX=center+(INV_VIEW_MATRIX[0].xyz*corner.x+INV_VIEW_MATRIX[1].xyz*corner.y)*size;
}
void fragment(){
	vec2 p=UV*2.-1.;
	float angle=atan(p.y,p.x);
	float edge=.82+.10*sin(angle*3.+grain)+.07*sin(angle*7.-grain*2.);
	ALBEDO=COLOR.rgb*(1.08-.22*UV.y);
	ALPHA=COLOR.a*(1.-smoothstep(edge*.25,edge,length(p)));
}
