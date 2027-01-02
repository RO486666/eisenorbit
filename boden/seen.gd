extends RefCounted
## Seen, Lavabecken, Säuretümpel und Eisflächen: Niemand läuft oder fährt hindurch, schießen kann man darüber.

const LOOKS={
	"wasser":{"tief":"0e2c38","hell":"2e6470","ufer":"4d4230","fluss":1.0,"schaum":.5},
	"sumpf":{"tief":"1b2a1c","hell":"4b5a2c","ufer":"2f2a1c","fluss":.35,"schaum":.15},
	"lava":{"tief":"e02404","hell":"ff7a1c","ufer":"1a1210","fluss":.55,"glut":1.25},
	"saeure":{"tief":"4f7a10","hell":"c8e83a","ufer":"4a4a20","fluss":.8,"glut":.42},
	"oel":{"tief":"07080c","hell":"1c2230","ufer":"241d18","fluss":.3,"schaum":.0},
	"eis":{"tief":"31586e","hell":"8fb6c6","ufer":"b7c8d4","fluss":0.0,"eis":1.0,"schaum":.0}}
const NAMES={"wasser":"See","sumpf":"Sumpf","lava":"Lava","saeure":"Säure","oel":"Öl","eis":"Dünnes Eis"}
var pools=[]
var kind=""

func plan(f,dice):
	# Weit genug weg von Straßen, Orten und Landezone, damit immer ein Weg bleibt.
	kind=f.planet.now.get("see","")
	if kind=="" or not f.front.plan.has("wurf"): return
	for attempt in 260:
		if pools.size()>=f.planet.now.get("seen",3)+int(f.front.more/30): return
		var p=Vector3(dice.randf_range(-96,112),0,dice.randf_range(-108,108))*f.front.stretch()
		var r=dice.randf_range(7.5,13.5)
		if p.length()+r*1.35>126+f.front.more or p.distance_to(f.headquarters.position)<52+r: continue
		if f.front.towns.any(func(t): return t.distance_to(p)<35+r*1.3) or f.front.factory.distance_to(p)<42+r: continue
		var shape=[]
		var phase=dice.randf()*TAU
		var wide=dice.randf_range(.72,1.0)
		for i in 32:
			var a=i*TAU/32
			shape.append(r*(1+.20*sin(a*2+phase)+.10*sin(a*3-phase*2)+.05*sin(a*5+phase))*lerpf(1.0,wide,absf(sin(a))))
		var pool={"at":p,"shape":shape,"r":shape.max()}
		if range(32).any(func(i): return f.front.ways.road(p+Vector3(cos(i*TAU/32),0,sin(i*TAU/32))*shape[i])<7.5): continue
		if pools.any(func(o): return o.at.distance_to(p)<o.r+r+16): continue
		pools.append(pool)

func rim(pool,p):
	# Unter 1 heißt: im Wasser.
	var d=p-pool.at
	d.y=0
	var t=fposmod(atan2(d.z,d.x),TAU)/TAU*32
	var i=int(t)%32
	return d.length()/lerpf(pool.shape[i],pool.shape[(i+1)%32],t-int(t))

func blocked(p,gap=0.0):
	for pool in pools:
		if p.distance_to(pool.at)>pool.r+gap+1: continue
		if rim(pool,p)*pool.r<pool.r+gap: return true
	return false

func cells(pool,size,gap):
	var out=[]
	var n=ceili((pool.r+gap)/size)
	for x in range(-n,n+1):
		for z in range(-n,n+1):
			var p=pool.at+Vector3(x,0,z)*size
			if rim(pool,p)*pool.r<pool.r+gap: out.append(p)
	return out

func build(f):
	if pools.is_empty() or DisplayServer.get_name()=="headless": return
	var look=LOOKS[kind]
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://boden/see.gdshader")
	mat.render_priority=-9
	mat.set_shader_parameter("noise",ImageTexture.create_from_image(f.soil))
	for key in look: mat.set_shader_parameter(key,Color(look[key]) if look[key] is String else look[key])
	for pool in pools:
		var tool=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 32:
			for band in [[0.0,.5],[.5,1.0],[1.0,1.5]]:
				for c in [[band[0],0],[band[1],0],[band[1],1],[band[0],0],[band[1],1],[band[0],1]]:
					var k=(i+c[1])%32
					var a=k*TAU/32
					tool.set_normal(Vector3.UP)
					tool.set_uv(Vector2(c[0],0))
					tool.add_vertex(pool.at+Vector3(cos(a),0,sin(a))*pool.shape[k]*c[0])
		var node=f.body(tool.commit())
		node.material_override=mat
		node.position.y=.03
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(node)
		if look.get("glut",0.0)>.1:
			var light=OmniLight3D.new()
			light.light_color=Color(look.hell)
			light.light_energy=2.2*look.glut
			light.omni_range=pool.r*2.1
			light.position=pool.at+Vector3.UP*4
			f.add_child(light)
