extends RefCounted
## Das Ziel der Runde: ein Werk, das man schon von weitem sieht, und ein Ende, das man nicht vergisst.

const DOMINAT={"wall":Color("5f5855"),"dark":Color("2f2b2c"),"trim":Color("c23a22"),"glow":Color(1,.46,.12,.2),"edge":Color("8d857f")}
const VAEL={"wall":Color("d5d6c9"),"dark":Color("35474a"),"trim":Color("1f9d86"),"glow":Color(.45,1,.82,.2),"edge":Color("a9b3ac")}
const UNION={"wall":Color("c3cbd0"),"dark":Color("2c3742"),"trim":Color("2f6fd0"),"glow":Color(.55,.9,1,.2),"edge":Color("8f9ba3")}
const STACKS=[Vector3(-3.1,0,-2.1),Vector3(0,0,-2.6),Vector3(3.1,0,-2.1)]
const TALL=[13.5,16.5,12.0]

static func body(f,mesh):
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://boden/leuchtend.gdshader")
	mesh.surface_set_material(0,skin)
	return f.body(mesh)

static func build(f,plant):
	if f.front.volk.kind=="schwarm": return
	var c={"vael":VAEL,"union":UNION}.get(f.front.volk.kind,DOMINAT)
	var kit=f.kit
	kit.begin()
	# Sockel mit Toren, darüber die auskragende Halle auf Stützen.
	kit.box(Vector3(0,2.1,0),Vector3(6.4,4.2,4.6),c.wall)
	kit.box(Vector3(0,.35,0),Vector3(7,.7,5.2),c.dark)
	for x in [-1.8,1.8]:
		kit.box(Vector3(x,1.6,2.34),Vector3(2.1,2.7,.12),c.dark)
		for i in 3: kit.box(Vector3(x,.75+i*.8,2.42),Vector3(1.9,.14,.06),c.glow)
	kit.box(Vector3(0,4.5,0),Vector3(10,.55,7.4),c.dark)
	for x in [-4.6,4.6]:
		for z in [-3.3,3.3]: kit.box(Vector3(x,2.2,z),Vector3(.34,4.5,.34),c.edge)
	kit.box(Vector3(0,6.3,.2),Vector3(9,3.1,6),c.wall)
	for x in [-3.3,-1.1,1.1,3.3]:
		kit.box(Vector3(x,6.5,3.24),Vector3(1.5,.85,.1),c.glow)
		kit.box(Vector3(x,7.25,3.26),Vector3(1.7,.14,.14),c.edge)
	for z in [-1.7,.2,2.1]:
		for s in [-1,1]: kit.box(Vector3(s*4.54,6.5,z),Vector3(.1,.8,1.2),c.glow)
	# Sägezahndach und farbige Platten
	for i in 3: kit.box(Vector3(-3+i*3,8.15,.2),Vector3(2.5,.9,5.6),c.dark,Vector3(0,0,.38))
	for s in [-1,1]: kit.box(Vector3(s*4.62,5.35,.2),Vector3(.12,.8,5.9),c.trim)
	kit.box(Vector3(0,5.3,3.28),Vector3(8.8,.5,.12),c.trim)
	# Reaktor an der Seite mit leuchtenden Ringen
	kit.tube(Vector3(-5.6,4.9,.2),1.25,7.2,c.dark,Vector3.ZERO,.86,12)
	for i in 4: kit.tube(Vector3(-5.6,3.2+i*1.35,.2),1.36-.05*i,.22,c.glow,Vector3.ZERO,1.0,12)
	kit.tube(Vector3(-5.6,8.9,.2),.9,.9,c.edge,Vector3.ZERO,.3,12)
	kit.tube(Vector3(-4.8,7.6,.2),.24,2.0,c.edge,Vector3(0,0,PI/2),1.0,8)
	# Rohre und Förderband
	for i in 3: kit.tube(Vector3(5.0,5.9+i*.75,-.2),.2,6.6,c.edge,Vector3(PI/2,0,0),1.0,8)
	kit.box(Vector3(6.6,5.2,2.2),Vector3(4.6,.35,1.1),c.edge,Vector3(0,0,-.62))
	if c==DOMINAT:
		for i in 7: kit.tube(Vector3(-4.2+i*1.4,8.9,3.2),.13,1.7,c.edge,Vector3(.5,0,0),.05,5)
	else:
		for s in [-1,1]: kit.tube(Vector3(s*2.6,9.4,2.2),.32,3.4,c.trim,Vector3(.3,0,-s*.35),.08,8)
	var hall=body(f,kit.finish())
	plant.node.add_child(hall)
	var stacks=[]
	for i in 3:
		kit.begin()
		var h=TALL[i]
		kit.tube(Vector3(0,h*.5,0),.95,h,c.dark,Vector3.ZERO,.68,10)
		for y in [.45,.62,.79]: kit.tube(Vector3(0,h*y,0),.95-.30*y+.06,.55,c.trim if y!=.62 else c.edge,Vector3.ZERO,1.0,10)
		kit.tube(Vector3(0,h,0),.76,.3,c.edge,Vector3.ZERO,1.0,10)
		kit.tube(Vector3(0,h+.12,0),.55,.12,c.glow,Vector3.ZERO,1.0,10)
		var stack=body(f,kit.finish())
		stack.position=STACKS[i]
		plant.node.add_child(stack)
		stacks.append(stack)
	plant.hall=hall
	plant.stacks=stacks

static func topple(f,plant,i,wait):
	var stack=plant.stacks[i]
	plant.down=plant.get("down",[])+[i]
	var axis=Vector3(1,0,[-.6,.2,.7][i]).normalized()
	var tween=stack.create_tween()
	tween.tween_interval(wait)
	tween.tween_callback(boom.bind(f,plant,STACKS[i]+Vector3.UP*3,1.2))
	tween.tween_method(func(t): stack.transform.basis=Basis(axis,t),0.0,-1.5,1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func(): f.debris.throw(plant.position+STACKS[i]+Vector3(0,.5,-7),Vector3(0,0,-1),Color("4a4543"),12,.5,5))

static func boom(f,plant,p,size):
	f.wucht.explosion(plant.position+p,size)
	f.wucht.play("blast",plant.position+p,5)
	f.wucht.shake(plant.position,.9)

static func crack(f,plant,step):
	# Schwer getroffen: ein Schlot kippt, die Brutmutter wirft Eier aus.
	if f.front.hive!=null: return f.front.hive.crack(step)
	if plant.has("stacks"): return topple(f,plant,[0,2][step],.1)
	boom(f,plant,Vector3(1.5-3*step,1.5,1),1.7)
	var tween=plant.node.create_tween()
	tween.tween_property(plant.node,"scale",Vector3(1.03,.88-.14*step,1.03),.6).set_trans(Tween.TRANS_BACK)

static func burn(f,plant):
	# Je schwerer der Schaden, desto mehr Feuer schlägt aus der Halle.
	for i in f.front.wounds*2:
		var p=plant.position+Vector3(f.rng.randf_range(-4,4),f.rng.randf_range(2,8),f.rng.randf_range(2.6,3.6))
		f.wucht.puff(p,Vector3(.4,f.rng.randf_range(1.5,3),0),f.wucht.FLAME,f.rng.randf_range(.5,.9),1.3,.5,.6)
		if i%2: f.wucht.puff(p+Vector3.UP*2,Vector3(1.2*f.weather.goal.wind,3,0),Color(.09,.085,.08,.6),f.rng.randf_range(3,5),1,5,.15)

static func smoke(f,plant):
	if f.front.hive!=null: return
	if plant.position.distance_to(f.focus)<=130: burn(f,plant)
	# Solange das Werk steht, arbeitet es: dunkle Fahnen ziehen mit dem Wind.
	if not plant.has("stacks") or plant.position.distance_to(f.focus)>130: return
	var i=f.rng.randi_range(0,2)
	if i in plant.get("down",[]): return
	var top=plant.node.position+STACKS[i]+Vector3.UP*(TALL[i]+.5)
	f.wucht.puff(top,Vector3(1.5*f.weather.goal.wind,2.4,.3),Color(.16,.145,.14,.5),f.rng.randf_range(4.5,7),.8,4.6,.12)
	if f.rng.randf()<.3: f.wucht.puff(top,Vector3(.3,2.2,0),Color(1,.5,.16,.7),.5,.5,.9,1)

static func fall(f,plant):
	# Erst die Schlote, dann die Halle, dann der Reaktor.
	var hall=plant.hall
	boom(f,plant,Vector3(2,1,1),1.5)
	for i in 3: if not i in plant.get("down",[]): topple(f,plant,i,.3+.45*i)
	var sink=hall.create_tween()
	sink.tween_interval(1.5)
	sink.tween_callback(boom.bind(f,plant,Vector3(-5,4,0),2.2))
	sink.tween_property(hall,"transform",Transform3D(Basis(Vector3(0,0,1),.10)*Basis.from_scale(Vector3(1.03,.24,1.03)),Vector3.ZERO),.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	sink.tween_callback(func():
		boom(f,plant,Vector3(0,1,0),2.6)
		f.debris.throw(plant.position+Vector3.UP,Vector3.RIGHT,Color("4a4543"),26,.7,8))
