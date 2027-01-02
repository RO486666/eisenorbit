extends RefCounted
## Baukasten für Karten: Deckung, Gebäude und Schmuck einer Welt der Zukunft.
## Neues Teil: hier ein Modell, eine Größe und einen Namen eintragen, dann taucht es im Testmenü auf.

const GLOW=Color(.45,.92,1,.3)
const WARM=Color(1,.72,.35,.3)
const ALARM=Color(1,.25,.16,.3)
const STEEL=Color("4a5661")
const PLATE=Color("75828a")
const PALE=Color("a8b1b2")
const DARK=Color("222b34")
const RUST=Color("7c5340")

## Name im Menü, halbe Breite/Höhe/halbe Tiefe als Deckung, Radius, Haltbarkeit
const PARTS={
	"blast":["Schutzwand",Vector3(1.9,1.35,.34),1.95,190],
	"bunker":["Bunker",Vector3(2.6,1.9,2.1),2.9,520],
	"dome_house":["Wohnkuppel",Vector3(3.1,2.6,3.1),3.4,420],
	"mast":["Funkmast",Vector3(.7,2.2,.7),1.1,130],
	"lamp":["Straßenlampe",Vector3(.16,2.4,.16),.35,40],
	"car":["Schwebewagen (Wrack)",Vector3(1.1,1.15,2.3),1.9,120],
	"crystal":["Kristalle",Vector3(1.0,1.9,1.0),1.35,150],
	"hedge":["Hecke",Vector3(1.9,1.0,.45),1.3,45],
	"log":["Baumstamm",Vector3(2.1,.62,.42),1.5,80],
	"pipes":["Rohrleitung",Vector3(3.0,1.25,.62),2.6,160],
	"silo":["Silo",Vector3(1.9,5.5,1.9),2.3,340],
	"turbine":["Windturbine",Vector3(.55,3.0,.55),1.0,160],
	"luftwerk":["Luftwerk",Vector3(1.5,2.2,1.5),1.8,260],
	"orbital":["Orbitalgeschütz",Vector3(2.1,2.4,2.1),2.7,620],
	"spore":["Sporenschlot",Vector3(1.9,3.0,1.9),2.4,1100],
	"ranke":["Fangarm",Vector3(.55,2.0,.55),.9,90],
	"beulen":["Eiterbeulen",Vector3(1.0,.9,1.0),1.3,80],
}
const HARD=["blast","bunker","dome_house","mast","crystal","pipes","silo","turbine","luftwerk","orbital","spore"]

static func shape(f,kind,turn=0):
	if kind in ["spore","ranke","beulen"]: return {"mesh":f.front.volk.mesh(kind),"radius":PARTS[kind][2],"hp":PARTS[kind][3]}
	var kit=f.kit
	kit.begin()
	match kind:
		"blast":
			for x in [-1.26,0,1.26]:
				kit.box(Vector3(x,.72,0),Vector3(1.2,1.3,.3),PLATE.darkened(.06*absf(x)))
				kit.box(Vector3(x,.24,0),Vector3(1.22,.48,.68),STEEL)
				kit.box(Vector3(x,1.16,-.17),Vector3(.8,.07,.04),GLOW)
				kit.box(Vector3(x,1.16,.17),Vector3(.8,.07,.04),GLOW)
			for x in [-1.9,-.63,.63,1.9]: kit.box(Vector3(x,.7,0),Vector3(.12,1.42,.46),DARK)
		"bunker":
			kit.box(Vector3(0,.95,0),Vector3(4.9,1.9,3.9),PLATE)
			kit.box(Vector3(0,.35,0),Vector3(5.5,.7,4.5),STEEL)
			kit.box(Vector3(0,1.86,0),Vector3(5.3,.34,4.3),PALE)
			kit.box(Vector3(0,1.32,-1.97),Vector3(3.3,.36,.12),DARK)
			kit.box(Vector3(0,1.57,-2.0),Vector3(3.3,.07,.1),GLOW)
			for x in [-2.47,2.47]: kit.box(Vector3(x,1.32,0),Vector3(.12,.36,2.0),DARK)
			kit.box(Vector3(0,1.0,1.98),Vector3(1.2,1.7,.12),DARK)
			kit.box(Vector3(.75,1.3,2.0),Vector3(.1,.5,.1),WARM)
			kit.tube(Vector3(1.7,2.5,1.2),.06,1.3,DARK)
		"dome_house":
			kit.tube(Vector3(0,.4,0),3.25,.8,STEEL,Vector3.ZERO,.97,14)
			for i in 5:
				var r=3.05*cos(i*.30)
				kit.tube(Vector3(0,1.05+i*.55,0),r,.56,PALE.darkened(.035*i),Vector3.ZERO,cos((i+1)*.30)/cos(i*.30),14)
			kit.tube(Vector3(0,3.75,0),.55,.5,DARK,Vector3.ZERO,.6,8)
			for i in 5:
				var a=i*TAU/5+.5
				kit.box(Vector3(sin(a)*2.95,1.5,cos(a)*2.95),Vector3(1.1,.45,.16),WARM if (i+turn)%3 else DARK,Vector3(-.18,a,0))
			kit.box(Vector3(0,1.0,-3.1),Vector3(1.5,1.9,.5),DARK)
			kit.box(Vector3(0,2.05,-3.2),Vector3(1.7,.14,.6),GLOW)
		"mast":
			kit.box(Vector3(0,.3,0),Vector3(1.7,.6,1.7),STEEL)
			kit.box(Vector3(.3,1.0,.2),Vector3(.7,1.0,.6),PLATE)
			for i in 3:
				var a=i*TAU/3
				kit.tube(Vector3(sin(a)*.4,4.6,cos(a)*.4),.06,8.6,PALE,Vector3(-cos(a)*.045,0,sin(a)*.045))
			for i in 7: kit.tube(Vector3(0,1.5+i*1.1,0),.42-.035*i,.07,PLATE,Vector3.ZERO,1,3)
			kit.tube(Vector3(.5,7.2,0),.85,.3,PALE,Vector3(0,0,-1.1),.3,12)
			kit.box(Vector3(0,9.1,0),Vector3(.2,.24,.2),ALARM)
		"lamp":
			kit.tube(Vector3(0,.12,0),.26,.24,STEEL)
			kit.tube(Vector3(0,2.3,0),.065,4.6,PLATE)
			kit.box(Vector3(.55,4.6,0),Vector3(1.3,.1,.22),STEEL)
			kit.box(Vector3(.75,4.52,0),Vector3(.8,.06,.16),WARM)
		"car": preload("res://boden/wagen.gd").build(kit,turn)
		"crystal":
			for i in 7:
				var a=i*2.4+turn
				var h=[2.7,1.9,1.5,1.2,1.0,.8,.7][i]
				var d=0.0 if i==0 else .32+.09*i
				kit.tube(Vector3(sin(a)*d,h*.45,cos(a)*d),.34-.025*i,h,Color(.42,.36,.95,.3) if (i+turn)%2 else Color(.25,.75,.9,.3),Vector3(cos(a)*.32*d,0,-sin(a)*.32*d),.12,5)
			kit.tube(Vector3(0,.12,0),1.1,.26,Color("4a4650"),Vector3.ZERO,.7,7)
		"hedge":
			if f.front.enabled:
				var plants=preload("res://boden/pflanzen.gd").new()
				plants.begin()
				plants.surface.set_uv(Vector2.ZERO)
				plants.surface.set_uv2(Vector2.ZERO)
				plants.box(Vector3(0,.14,0),Vector3(4.1,.28,.55),STEEL)
				for i in 8: plants.tuft(Vector3((i-3.5)*.5,.68,0),Vector3(.42,.42,.36),15,Color("4f7040").lightened(.04*(i%3)),.5,.3)
				var part=PARTS[kind]
				return {"mesh":plants.ready(),"radius":part[2],"hp":part[3]}
			for i in 9:
				var x=(i-4)*.44
				kit.tube(Vector3(x,.5+.05*(i%2),.1*sin(i*2.3)),.48,.98,Color("45693f").darkened(.05*(i%4)),Vector3(.08*sin(i),i,.1*cos(i)),.68,6)
			kit.box(Vector3(0,.14,0),Vector3(4.1,.28,.55),STEEL)
		"log":
			kit.tube(Vector3(0,.42,0),.4,4.2,Color("5d4838"),Vector3(0,0,PI/2),.86,9)
			kit.tube(Vector3(2.12,.42,0),.33,.05,Color("a98a63"),Vector3(0,0,PI/2),1,9)
			for i in 3: kit.tube(Vector3(-1+i,.85,.1*i),.07,.8,Color("514033"),Vector3(.5-.4*i,0,.4),.5,5)
		"pipes":
			for i in 2:
				kit.tube(Vector3(0,.45+i*.55,(i-.5)*.5),.27,6.1,[RUST,PLATE][i],Vector3(0,0,PI/2),1,9)
				for x in [-2,0,2]: kit.tube(Vector3(x,.45+i*.55,(i-.5)*.5),.33,.14,STEEL,Vector3(0,0,PI/2),1,9)
			for x in [-2.6,-.9,.9,2.6]: kit.box(Vector3(x,.5,0),Vector3(.16,1.0,1.1),DARK)
		"silo":
			kit.tube(Vector3(0,2.9,0),1.85,5.6,PALE,Vector3.ZERO,1,14)
			kit.tube(Vector3(0,6.1,0),1.85,.9,PLATE,Vector3.ZERO,.3,14)
			for y in [.5,2.3,4.1]: kit.tube(Vector3(0,y,0),1.93,.16,STEEL,Vector3.ZERO,1,14)
			kit.box(Vector3(0,3.1,-1.88),Vector3(.5,5.2,.1),DARK)
			for i in 9: kit.box(Vector3(0,.7+i*.55,-1.95),Vector3(.44,.06,.06),PALE)
			kit.box(Vector3(.9,4.7,-1.72),Vector3(.7,.5,.1),WARM,Vector3(0,-.5,0))
		"turbine":
			kit.tube(Vector3(0,.3,0),.95,.6,STEEL,Vector3.ZERO,.8,10)
			kit.tube(Vector3(0,5.5,0),.3,10.4,PALE,Vector3.ZERO,.55,10)
			kit.box(Vector3(0,10.8,.2),Vector3(.6,.6,1.7),PLATE)
			for i in 3:
				var a=i*TAU/3+turn
				kit.box(Vector3(sin(a)*2.3,10.8+cos(a)*2.3,-.8),Vector3(.32,4.5,.1),PALE,Vector3(0,.3,-a))
			kit.box(Vector3(0,11.2,.7),Vector3(.15,.15,.15),ALARM)
		"luftwerk":
			kit.tube(Vector3(0,.25,0),1.75,.5,STEEL,Vector3.ZERO,.92,12)
			kit.tube(Vector3(0,1.5,0),1.05,2.1,PALE,Vector3.ZERO,.9,12)
			kit.tube(Vector3(0,2.75,0),1.2,.4,DARK,Vector3.ZERO,.8,12)
			kit.tube(Vector3(0,3.35,0),.34,.9,GLOW,Vector3.ZERO,.5,8)
			for y in [.9,1.5,2.1]: kit.tube(Vector3(0,y,0),1.12,.09,GLOW,Vector3.ZERO,1,12)
			for i in 3:
				var a=i*TAU/3
				kit.tube(Vector3(sin(a)*1.35,1.1,cos(a)*1.35),.24,1.7,PLATE,Vector3.ZERO,1,8)
				kit.tube(Vector3(sin(a)*1.35,2.0,cos(a)*1.35),.24,.24,STEEL,Vector3.ZERO,.3,8)
		"orbital":
			kit.tube(Vector3(0,.4,0),2.6,.8,STEEL,Vector3.ZERO,.9,12)
			kit.tube(Vector3(0,1.1,0),1.7,.7,DARK,Vector3.ZERO,.9,12)
			for x in [-1,1]:
				kit.box(Vector3(x*1.15,2.2,0),Vector3(.45,2.0,1.6),PLATE)
				kit.box(Vector3(x*1.4,2.5,0),Vector3(.1,.5,.9),ALARM)
			# Das Doppelrohr zeigt steil in den Himmel.
			var tilt=Vector3(-.5,0,0)
			var aim=Basis.from_euler(tilt)
			kit.box(aim*Vector3(0,0,0)+Vector3(0,2.7,0),Vector3(1.7,1.9,1.5),PALE,tilt)
			for x in [-.45,.45]:
				kit.tube(aim*Vector3(x,3.4,0)+Vector3(0,2.7,0),.26,5.2,STEEL,tilt,.8,8)
				for k in 4: kit.tube(aim*Vector3(x,1.7+k*.9,0)+Vector3(0,2.7,0),.36,.16,ALARM if k%2 else DARK,tilt,1,8)
	var mesh=kit.finish()
	if kit.skin==null:
		var skin=ShaderMaterial.new()
		skin.shader=preload("res://boden/leuchtend.gdshader")
		mesh.surface_set_material(0,skin)
	return {"mesh":mesh,"radius":PARTS[kind][2],"hp":PARTS[kind][3]}

static func dress(f):
	# Die Karte einrichten: Lampen an den Straßen, Deckungsinseln im Feld, ein Industriegelände um die Fabrik.
	var front=f.front
	var rng=RandomNumberGenerator.new()
	rng.seed=4861+int(front.plan.get("wurf",0))*17
	var bare=f.planet.barren()
	var put=func(kind,p,turn=0.0,gap=1.2):
		# Ohne Luft wächst keine Hecke und fällt kein Baum.
		if bare: kind={"hedge":"blast","log":"barrier"}.get(kind,kind)
		if p.length()>131 or p.distance_to(f.headquarters.position)<33: return false
		var r=PARTS[kind][2] if PARTS.has(kind) else 1.2
		if f.sandbox.props.any(func(o): return o.position.distance_to(p)<r+o.radius+gap): return false
		if f.buildings.any(func(b): return b.center.distance_to(p)<r+6.2): return false
		if front.on_road(p,r+3.0): return false
		if front.on_lane(p,r+2.2) or front.lakes.blocked(p,r+1.5): return false
		if f.lines.any(func(l): return l.curve.get_closest_point(p).distance_to(p)<r+1.6): return false
		if front.towns.any(func(t): return t.distance_to(p)<r+9.5) or front.factory.distance_to(p)<r+15: return false
		f.sandbox.make_prop(kind,p,turn)
		return true
	for way in front.ways.ways:
		# Die Lampen folgen dem Bogen der Straße.
		var curve=Curve3D.new()
		for q in way: curve.add_point(q)
		var n=int(curve.get_baked_length()/21)
		for i in range(1,n):
			var s=1 if i%2 else -1
			var at=curve.sample_baked(i*21)
			var axis=curve.sample_baked(i*21-1).direction_to(curve.sample_baked(i*21+1))
			var side=axis.cross(Vector3.UP)
			put.call("lamp",at+side*4.3*s,atan2(-side.x*s,-side.z*s)-PI/2,.2)
			if i%3==1: put.call("car",curve.sample_baked(i*21+8)+side*6.0*s,atan2(axis.x,axis.z)+rng.randf_range(-.5,.5))
	for t in front.towns:
		if front.hive!=null: continue
		for i in 7:
			var a=i*TAU/7+rng.randf()*.5
			var out=Vector3(cos(a),0,sin(a))
			put.call(["blast","hedge","blast","log"][i%4],t+out*rng.randf_range(20,31),-a+PI/2)
		for i in 3: put.call(["dome_house","mast","turbine"][i],t+Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*33,rng.randf()*TAU)
	# Deckungsinseln: Sprung für Sprung von einer zur nächsten vorrücken
	var lanes_=front.links.map(func(e): return [Vector3(-88,0,e[0].z*.5)+front.home(),e[1]] if e[0].x<-84-front.more else e)
	for lane in lanes_ if front.plan.has("wurf") else [[Vector3(-88,0,-6)+front.home(),front.towns[1]],[Vector3(-84,0,-30)+front.home(),front.towns[0]],[front.towns[0],front.towns[2]],[front.towns[1],front.towns[2]],[front.towns[1],front.towns[3]],[front.towns[2],front.factory],[front.towns[3],front.factory]]:
		var axis=lane[0].direction_to(lane[1])
		var side=axis.cross(Vector3.UP)
		var n=int(lane[0].distance_to(lane[1])/15)
		for i in range(1,n):
			for s in [-1,1]:
				var p=lane[0]+axis*i*15+side*s*rng.randf_range(9,20)
				var turn=atan2(-axis.z,axis.x)+PI/2+rng.randf_range(-.3,.3)
				put.call(["blast","log","hedge","crystal"][rng.randi()%4],p,turn)
				if rng.randf()<.5: put.call(["crate","barrier","sandbags"][rng.randi()%3],p+side*3.4+axis*rng.randf_range(-1.5,1.5),turn,.1)
	for i in 10: put.call("crystal",Vector3(rng.randf_range(-110,110),0,rng.randf_range(-85,85))*front.stretch(),0.0,3.0)
	var base=front.factory
	if front.hive!=null: return
	for entry in [["silo",Vector3(6,0,-20)],["silo",Vector3(1.5,0,-20.5)],["silo",Vector3(6,0,20)],["bunker",Vector3(-20,0,-14),PI/2],["bunker",Vector3(-20,0,15),PI/2],["mast",Vector3(-4,0,21)],["pipes",Vector3(-7,0,-20)],["pipes",Vector3(-10,0,20)],["blast",Vector3(-25,0,-7),PI/2],["blast",Vector3(-25,0,8),PI/2],["turbine",Vector3(4,0,-28)]]:
		put.call(entry[0],base+entry[1],entry[2] if entry.size()>2 else 0.0,.2)

## Jedes Schlachtfeld hat seine eigene Sicherung, sonst lägen die Teile beim nächsten mitten auf der Straße.
static func store(k): return "user://meine_karte%s.json"%("" if k==0 else "_%d"%k)

static func here(f):
	var path="user://meine_karte_w%d.json"%f.front.plan.wurf if f.front.plan.has("wurf") else store(maxi(0,preload("res://boden/ortsplan.gd").PLANS.find(f.front.plan)))
	# Auf einer anderen Größe liegen die Straßen woanders.
	return path if f.front.more==0 else path.replace(".json","_g%d.json"%int(f.front.more))

static func own(k):
	if not FileAccess.file_exists(store(k)): return 0
	var list=JSON.parse_string(FileAccess.get_file_as_string(store(k)))
	return list.size() if list is Array else 0

static func save(f):
	var list=[]
	for o in f.sandbox.placed: list.append([o[0],o[1].x,o[1].z,o[2]])
	var file=FileAccess.open(here(f),FileAccess.WRITE)
	file.store_string(JSON.stringify(list))
	f.tell("%s gesichert · %d eigene Teile, in jeder neuen Runde dabei"%[f.front.plan.name if f.front.enabled else "Karte",list.size()])

static func load_own(f):
	if not FileAccess.file_exists(here(f)): return 0
	var list=JSON.parse_string(FileAccess.get_file_as_string(here(f)))
	if not list is Array: return 0
	for o in list:
		if not (o is Array and o.size()==4): continue
		var p=Vector3(o[1],0,o[2])
		f.sandbox.place_one(str(o[0]),p,o[3])
		# Geladenes gehört weiter zur Karte, sonst löscht das nächste Sichern alles Frühere.
		f.sandbox.placed.append([str(o[0]),p,float(o[3])])
	return list.size()

static func wipe(f):
	if FileAccess.file_exists(here(f)): DirAccess.remove_absolute(ProjectSettings.globalize_path(here(f)))
	f.sandbox.placed.clear()
	f.tell("Eigene Teile gelöscht · gilt ab der nächsten Runde")
