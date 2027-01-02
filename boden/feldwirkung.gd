extends RefCounted

var clouds=[]
var rounds=[]

func obscured(a,b):
	for zone in clouds:
		if zone.kind!="smoke": continue
		var point=Geometry3D.get_closest_point_to_segment(zone.center+Vector3.UP*1.35,a,b)
		if point.distance_to(zone.center+Vector3.UP*1.35)<4.4: return true
	return false

func deploy(f,kind,p):
	var smoke=kind=="smoke"
	if f.front.enabled: return billow(f,kind,p)
	var root=Node3D.new()
	f.add_child(root)
	root.position=p
	var shape=SphereMesh.new()
	shape.radial_segments=12
	shape.rings=6
	for i in 23:
		var puff=f.body(shape)
		root.add_child(puff)
		var angle=i*2.4
		var r=sqrt(i/23.0)*(3.45 if smoke else 2.85)
		puff.position=Vector3(cos(angle)*r,0,sin(angle)*r)
		puff.material_override=f.color_mat(Color("87939e").lightened(.05*(i%6)) if smoke else (Color("ff6820") if i%2 else Color("ffcd48")))
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.append({"kind":kind,"root":root,"center":p,"left":15.0 if smoke else 8.0,"pulse":0.0})
	if not smoke: f.abilities.destroy_bushes(p,3.2)

const PUFFS=34

func billow(f,kind,p):
	# Weicher Rauch statt Kugeln: viele Wolkenbilder, die langsam quellen und sich drehen.
	var smoke=kind=="smoke"
	var root=Node3D.new()
	f.add_child(root)
	root.position=p
	var zone={"kind":kind,"root":root,"center":p,"left":15.0 if smoke else 8.0,"pulse":0.0,"age":0.0,"puffs":[]}
	if smoke:
		var quad=QuadMesh.new()
		quad.size=Vector2(2,2)
		quad.material=ShaderMaterial.new()
		quad.material.shader=preload("res://boden/wolke.gdshader")
		var multi=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.use_colors=true
		multi.mesh=quad
		multi.instance_count=PUFFS
		multi.custom_aabb=AABB(Vector3(-9,-1,-9),Vector3(18,12,18))
		zone.mesh=MultiMeshInstance3D.new()
		zone.mesh.multimesh=multi
		zone.mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(zone.mesh)
		for i in PUFFS:
			var r=sqrt((i+.5)/PUFFS)*3.9
			zone.puffs.append({"at":Vector3(cos(i*2.4)*r,.7+2.5*fposmod(i*.618,1.0)*(1-r/6),sin(i*2.4)*r),"size":1.5+.8*fposmod(i*.37,1.0),"turn":fposmod(i*.71,1.0)*2-1,"tone":.50+.20*fposmod(i*.53,1.0)})
	else:
		f.abilities.destroy_bushes(p,3.2)
		zone.light=OmniLight3D.new()
		zone.light.light_color=Color("ff8a35")
		zone.light.omni_range=11
		zone.light.position.y=1.6
		root.add_child(zone.light)
	clouds.append(zone)

func swirl(f,zone,dt):
	zone.age+=dt
	if zone.kind!="smoke":
		# Brand: Flammen züngeln, dunkler Rauch zieht ab.
		zone.light.light_energy=minf(1,zone.left)*(1.5+.5*sin(zone.age*13)+.4*sin(zone.age*29))
		if f.rng.randf()<dt*46:
			var a=f.rng.randf()*TAU
			var at=zone.center+Vector3(cos(a),0,sin(a))*sqrt(f.rng.randf())*2.7+Vector3.UP*.3
			f.wucht.puff(at,Vector3(0,f.rng.randf_range(1.6,3.4),0),Color(1,f.rng.randf_range(.42,.72),.14,.9),f.rng.randf_range(.4,.75),1.05,.4,.6)
			if f.rng.randf()<.35: f.wucht.puff(at+Vector3.UP*1.2,Vector3(.5,1.7,0),Color(.13,.12,.115,.55),f.rng.randf_range(1.6,2.6),.5,1.9,.5)
		return
	var light=clampf(.30+.42*f.weather.now.get("sun",1.5),.3,1.0)
	var grow=minf(1,zone.age*1.1+.15)
	var fade=minf(1,zone.left*.5)
	var multi=zone.mesh.multimesh
	for i in PUFFS:
		var q=zone.puffs[i]
		var phase=zone.age*.55+i*1.7
		var at=q.at*Vector3(grow,grow,grow)+Vector3(sin(phase)*.28,sin(phase*1.3)*.18,cos(phase)*.28)
		var size=q.size*(.55+.45*grow)*(1+.07*sin(phase*1.1))
		var turn=q.turn+zone.age*.02*(1 if i%2 else -1)
		multi.set_instance_transform(i,Transform3D(Basis(Vector3(size,0,0),Vector3(turn*size,size,0),Vector3(0,0,size)),at))
		var tone=q.tone*light
		multi.set_instance_color(i,Color(tone*1.02,tone*1.03,tone*1.05,.62*fade*grow))

func advance(f,dt):
	for zone in clouds.duplicate():
		zone.left-=dt
		if zone.left<=0:
			zone.root.queue_free()
			clouds.erase(zone)
			continue
		var smoke=zone.kind=="smoke"
		if zone.has("puffs"): swirl(f,zone,dt)
		else: for puff in zone.root.get_children():
			var phase=f.battle.time*(1.3 if smoke else 9.0)+puff.get_index()*1.7
			var h=sin(phase)*.36
			puff.position.y=(1.34 if smoke else .63)+h
			puff.scale=Vector3.ONE*(3.92+h) if smoke else Vector3(.9,1.76+h*2,.9)
			puff.material_override.albedo_color.a=minf(1,zone.left)*(.53 if smoke else .83)
		if smoke: continue
		zone.pulse-=dt
		if zone.pulse>0: continue
		zone.pulse+=.5
		for team in f.squads.duplicate():
			if f.is_vehicle_rider(team): continue
			for i in range(team.ids.size()-1,-1,-1):
				var point=team.members[i]
				if point.distance_to(zone.center)<3.15 and f.wall_intercept(zone.center+Vector3.UP*.3,point+Vector3.UP*.3)==null:
					f.groups.hurt(team,i,9)
		f.sandbox.damage(zone.center,6,3)
	for shot in rounds.duplicate():
		shot.age+=dt
		if shot.age<0: continue
		shot.node.show()
		var t=minf(1,shot.age/shot.duration)
		var before=shot.node.position
		shot.node.position=shot.start.lerp(shot.end,t)
		if shot.has("arc"):
			shot.node.position.y+=shot.arc*4*t*(1-t)
			if before.distance_to(shot.node.position)>.05: shot.node.look_at(shot.node.position*2-before)
		if shot.has("smoke"): f.wucht.puff(shot.node.position,Vector3.UP*.3,Color(.75,.73,.7,.5),.9,.16,.75,1)
		if t>=1:
			shot.node.queue_free()
			rounds.erase(shot)
			if shot.has("ring"): shot.ring.queue_free()
			if shot.hit.is_valid(): shot.hit.call()

func launch(f,start,end,heavy,delay=0.0,hit=Callable()):
	if f.front.enabled and not heavy:
		# Leichte Geschosse kommen aus dem festen Vorrat.
		f.wucht.bolt(start,end,Color("ffb446"),delay)
		f.wucht.muzzle(start,start.direction_to(end),true)
		if hit.is_valid():
			var marker=Node3D.new()
			f.add_child(marker)
			rounds.append({"node":marker,"start":start,"end":end,"age":-delay,"duration":maxf(.03,start.distance_to(end)/130.0),"hit":hit})
		return
	var mesh=BoxMesh.new()
	mesh.size=Vector3(.19,.19,1.18) if heavy else Vector3(.075,.075,.94)
	var node=f.body(mesh)
	f.add_child(node)
	node.material_override=f.color_mat(Color("fff7bd") if heavy else Color("ffb446"))
	node.position=start
	if start.distance_to(end)>.01: node.look_at(end,Vector3.RIGHT if absf(start.direction_to(end).y)>.98 else Vector3.UP)
	if heavy:
		var shell=SphereMesh.new()
		shell.radius=.15
		shell.height=.30
		var tip=f.body(shell)
		tip.material_override=f.color_mat(Color("ff9239"))
		node.add_child(tip)
		tip.position.z=-.56
	node.visible=delay==0
	rounds.append({"node":node,"start":start,"end":end,"age":-delay,"duration":maxf(.08,start.distance_to(end)/95.0) if f.front.enabled else maxf(.12,start.distance_to(end)/(39.0 if heavy else 65.0)),"hit":hit})
