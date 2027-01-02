extends RefCounted
## Gras für die große Karte: Büschel in Kacheln, nur wo die Erde grün ist und nichts steht.

const TILE=28.0
const CLUMPS=34000

static func blades(rng,n,tall):
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var a=rng.randf()*TAU
		var p=Vector3(cos(a),0,sin(a))*rng.randf_range(0,.85)
		var side=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*rng.randf_range(.018,.032)
		var h=tall*rng.randf_range(.5,1.1)
		var lean=Vector3(cos(a),0,sin(a))*h*rng.randf_range(.1,.5)
		for v in [[p-side,0.0],[p+side,0.0],[p+lean+Vector3.UP*h,1.0]]:
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(0,v[1]))
			tool.add_vertex(v[0])
	return tool.commit()

static func grow(f,noise,offset):
	if DisplayServer.get_name()=="headless": return
	var rng=RandomNumberGenerator.new()
	rng.seed=4861
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/gras.gdshader")
	var shapes=[blades(rng,20,.32),blades(rng,16,.52)]
	var w=noise.get_width()
	var look=func(u,v): return noise.get_pixel(posmod(int(u*w),w),posmod(int(v*w),w)).r
	var tiles={}
	# In Wüste und Eis stehen nur einzelne dürre Büschel.
	for i in CLUMPS/[1,7,6][f.terrain_plan.climate]:
		var p=Vector3(rng.randf_range(-142,142),0,rng.randf_range(-142,142))
		if p.length()>142: continue
		var a=look.call(p.x*.014+offset,p.z*.014+offset)
		var b=look.call(p.x*.054,p.z*.054)
		var dry=.67*a+.32*b
		if dry>.58 or dry>.51 and rng.randf()<.6: continue
		if f.front.on_road(p,4.1) or f.front.lanes.any(func(e): return Geometry3D.get_closest_point_to_segment(p,e[0],e[1]).distance_to(p)<2.9): continue
		if p.length()<132 and f.roads.grid.is_point_solid(f.roads.cell(p)): continue
		p.y=f.height(p.x,p.z)
		var key=[floori(p.x/TILE),floori(p.z/TILE),0 if rng.randf()<.72 else 1]
		if not tiles.has(key): tiles[key]=[]
		tiles[key].append([Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.7,1.35)),p),clampf((dry-.3)*2.4+rng.randf_range(-.2,.2),0,1)])
	for key in tiles:
		var tile=MultiMeshInstance3D.new()
		tile.multimesh=f.batch(shapes[key[2]],tiles[key].size(),true)
		for i in tiles[key].size():
			tile.multimesh.set_instance_transform(i,tiles[key][i][0])
			tile.multimesh.set_instance_custom_data(i,Color(tiles[key][i][1],0,0,0))
		tile.material_override=mat
		tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.visibility_range_end=105
		f.add_child(tile)
