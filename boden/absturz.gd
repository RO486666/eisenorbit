extends RefCounted
## Trümmer der Raumschlacht: Ab und zu stürzt ein brennendes Wrackteil auf freies Feld und bleibt als Deckung liegen.

const FALL=3.6
const MOST=4
var f
var rng=RandomNumberGenerator.new()
var next=0.0
var fall=null
var down=[]
var puffs=0.0

func setup(field):
	f=field
	rng.randomize()
	next=rng.randf_range(95,160)*f.front.gefahren.pause()

func spot():
	# Freies Feld: keine Leute, keine Häuser, keine Straße, nicht an Flaggen, Schiff oder Fabrik.
	for i in 60:
		var p=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*sqrt(rng.randf())*100
		if f.front.on_road(p,7) or p.distance_to(f.headquarters.position)<48 or p.distance_to(f.front.factory)<30: continue
		if f.front.towns.any(func(t): return t.distance_to(p)<24): continue
		if f.buildings.any(func(b): return b.center.distance_to(p)<11): continue
		if f.front.lanes.any(func(e): return Geometry3D.get_closest_point_to_segment(p,e[0],e[1]).distance_to(p)<7): continue
		if f.squads.any(func(s): return s.hp>0 and s.pos.distance_to(p)<20) or f.vehicles.any(func(v): return v.hull.position.distance_to(p)<20): continue
		if f.lines.any(func(l): return not l.broken and l.curve.get_closest_point(p).distance_to(p)<6): continue
		if f.sandbox.props.any(func(o): return o.solid and o.position.distance_to(p)<o.radius+4): continue
		return p
	return null

func tick(dt):
	if f.front.finished: return
	if fall==null:
		if f.battle.time>next and down.size()<(MOST if f.front.gefahren.pause()==1.0 else 12):
			next=f.battle.time+rng.randf_range(190,320)*f.front.gefahren.pause()
			var p=spot()
			if p!=null: begin(p)
	else: drop(dt)
	puffs-=dt
	if puffs>0: return
	puffs=.35
	for w in down:
		if f.battle.time<w.until and w.p.distance_to(f.focus)<90: f.weather.smoke(w.p+Vector3.UP*1.3)

func begin(p):
	# Es kommt flach aus der Blickrichtung, damit man es heranrasen sieht.
	var ahead=Vector3.FORWARD.rotated(Vector3.UP,f.yaw+rng.randf_range(-.35,.35))
	var from=p+ahead*200+Vector3.UP*58
	var node=f.body(hulk())
	f.add_child(node)
	node.position=from
	fall={"from":from,"p":p,"t":0.0,"node":node,"trail":0.0,"yaw":rng.randf()*TAU}
	f.life.news("Trümmer aus dem Orbit! Köpfe runter",Color("ffb54a"))
	f.wucht.play("alarm",p,-8)

func drop(dt):
	fall.t+=dt
	var t=clampf(fall.t/FALL,0,1)
	# Erst langsam am Himmel, dann rast es heran.
	var at=fall.from.lerp(fall.p,t*t*.55+t*.45)
	fall.node.position=at
	fall.node.rotation=Vector3(fall.t*2.3,fall.yaw,fall.t*1.4)
	fall.trail-=dt
	if fall.trail<=0:
		fall.trail=.035
		f.wucht.puff(at,Vector3(0,3,0),Color(1,.55,.18,.95),.55,3.4,.9,1)
		f.wucht.puff(at+Vector3.UP*1.5,Vector3(.5,1.5,0),Color(.10,.09,.085,.6),2.8,2.0,6.0,.6)
	if t>=1: land()

func land():
	var p=fall.p
	fall.node.queue_free()
	var yaw=fall.yaw
	fall=null
	f.wucht.explosion(p,2.5)
	f.wucht.shake(p,1.3)
	f.debris.throw(p+Vector3.UP,Vector3.ZERO,Color("4a4f55"),18,.45,7)
	f.primary_armor.crater(p)
	for team in f.squads.duplicate():
		for i in range(team.ids.size()-1,-1,-1):
			if team.hp>0 and not f.is_vehicle_rider(team) and team.members[i].distance_to(p)<4.5: f.groups.hurt(team,i,110)
	leave(p,yaw)
	# Wer es sieht, denkt an die Leute da oben.
	var best=null
	for s in f.squads:
		if s.enemy or s.hp<=0 or s.pos.distance_to(p)>90: continue
		if best==null or s.pos.distance_to(p)<best.pos.distance_to(p): best=s
	if best!=null: f.life.say("orbit",best.pos,"",false,true)

func leave(p,yaw):
	# Ab jetzt ist das Wrackteil Deckung für beide Seiten. Nur wer hier entlang wollte, sucht einen neuen Weg.
	var busy=f.front.building
	f.front.building=true
	var wreck=f.sandbox.make_prop("container",p,yaw)
	f.front.building=busy
	wreck.node.mesh=hulk()
	wreck.node.rotation=Vector3(.10,yaw,.12)
	wreck.node.position.y-=.25
	wreck.kind="wrack"
	wreck.radius=3.0
	wreck.hp=900
	wreck.route_cells={}
	var size=f.Search.SIZE.wrack
	var origin=f.roads.cell(p)
	for x in range(-8,9):
		for z in range(-8,9):
			var cell=origin+Vector2i(x,z)
			if not f.roads.grid.is_in_boundsv(cell): continue
			var local=(f.roads.world(cell)-p).rotated(Vector3.UP,-yaw).abs()
			if local.x<size.x+.18 and local.z<size.z+.18: f.roads.block(wreck,cell)
	for s in f.squads:
		for route in s.routes:
			if route.get("path",[]).any(func(id): return wreck.route_cells.has(id)): route.clear()
	down.append({"p":p,"until":f.battle.time+150,"prop":wreck})

var shape
func hulk():
	# Ein herausgebrochenes Stück Rumpf: Platten, Spanten, glühende Risse.
	if shape!=null: return shape
	var kit=preload("res://boden/modelle.gd").new()
	var plate=Color("59626a")
	var pale=Color("8a949c")
	var dark=Color("24292e")
	var hot=Color(1,.42,.10,.2)
	kit.begin()
	# Spanten als halbe Ringe, dazwischen Platten. An den Enden fehlt die Haut.
	for i in 8:
		var x=-2.6+i*.74
		for k in 7:
			if i in [0,7] and k in [2,5]: continue
			var a=PI*(k+.5)/7
			kit.box(Vector3(x,.1+sin(a)*1.5,cos(a)*1.35),Vector3(.12,.16,.72),dark,Vector3(PI/2-a,0,0))
			if i==7 or i in [0,6] and k!=3 or (i*5+k*3)%11==0: continue
			var bend=.05*((i*7+k*5)%5-2)
			kit.box(Vector3(x+.37,.12+sin(a)*1.6,cos(a)*1.45),Vector3(.72,.08,.70),plate if (i+k)%3 else pale,Vector3(PI/2-a+bend,bend,bend))
	# Glut im Inneren und abgerissene Streben
	kit.box(Vector3(0,.35,0),Vector3(3.6,.5,1.5),dark)
	for side in [-1,1]: kit.box(Vector3(side*1.84,.42,0),Vector3(.08,.34,1.2),hot)
	kit.box(Vector3(.2,1.0,0),Vector3(3.8,.10,.14),hot,Vector3(0,.2,.05))
	for i in 6:
		var side=-1 if i%2 else 1
		kit.box(Vector3(side*(2.85+.1*i),.35+.22*i,-.8+.33*i),Vector3(1.1,.09,.09),dark,Vector3(.15*i,.3*side,.3-.13*i))
	kit.box(Vector3(-1.2,2.1,.1),Vector3(1.5,1.0,.10),pale,Vector3(.25,.15,-.35))
	kit.tube(Vector3(2.0,.55,.3),.42,1.7,dark,Vector3(0,0,1.35),.75,10)
	shape=kit.finish()
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://boden/leuchtend.gdshader")
	shape.surface_set_material(0,skin)
	return shape
