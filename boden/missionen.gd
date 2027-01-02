extends RefCounted
## Aufträge neben Angriff und Verteidigung. Einschalten: get_tree().set_meta("auftrag","sabotage")
## sabotage: drei Orbitalgeschütze sprengen, rettung: Gefangene befreien und zum Schiff bringen,
## bergung: den Flugschreiber aus einem Wrack holen und heimtragen.

const ORDERS={
	"angriff":["Fabrik angreifen","Drei Flaggen nehmen, dann fällt der Schild. Zerstört oder erobert die Fabrik"],
	"halten":["Flagge B halten","Grabt euch ein und haltet B, bis die Flotte zurück ist"],
	"sabotage":["Orbitalgeschütze sprengen","Drei Geschütze beschießen die Flotte und auch euch. Sprengt sie mit Panzern, Granaten oder einer Ladung"],
	"rettung":["Gefangene befreien","Holt acht Gefangene aus dem Lager und bringt mindestens vier zum Schiff"],
	"bergung":["Flugschreiber bergen","Findet das Wrack, nehmt den Flugschreiber und tragt ihn zum Schiff"],
	"konvoi":["Konvoi abfangen","Laster fahren auf der Straße zum Verladeplatz. Legt euch auf die Lauer und zerstört vier von sechs"],
	"kopfgeld":["Kommandanten ausschalten","Er zieht mit Leibwache von Flagge zu Flagge. Erwischt ihn, bevor sein Schiff kommt"]}
const CHARGE=12.0
const NEED=4
const Luft=preload("res://boden/atemluft.gd")
var f
var kind=""
var spots=[]
var freed=false
var home=0
var carrier=-1
var box=null
var box_at=Vector3.ZERO
var work=0.0
var hint=-99.0
var chase=0.0
## Die Orbitalgeschütze feuern: erst laden sie auf, dann fliegt das Geschoss, am Boden warnt ein roter Kreis.
const SALVO=48.0
const LOAD=3.0
const FLIGHT=6.0
const BLAST=9.0
## Näher an einem Geschütz ist man sicher, so steil kann keins zielen.
const SHELTER=20.0
var salvo=70.0
var loading=null
var shells=[]

func begin(field,title):
	f=field
	kind=title
	f.front.building=true
	match kind:
		"sabotage":
			for i in [1,2,3]:
				var p=place(f.front.towns[i],12,30,3.0)
				spots.append({"p":p,"prop":f.sandbox.make_prop("orbital",p,PI/2),"charge":0.0,"done":false,"name":"Geschütz "+"BCD"[i-1]})
		"rettung":
			var p=place(f.front.towns[3],13,34,5.0)
			spots.append({"p":p,"done":false,"name":"Gefangenenlager","men":[]})
			for k in 4:
				if k==1: continue
				var out=Vector3.RIGHT.rotated(Vector3.UP,k*PI/2)
				f.sandbox.make_prop("blast",p+out*4.4,-k*PI/2+PI/2)
			for k in 8: spots[0].men.append(captive(p+Vector3((k%4-1.5)*1.3,0,(k/4)*1.5-.7),k))
			sentries(p)
		"bergung":
			var mid=(f.front.towns[1]+f.front.towns[2])*.5+Vector3(0,0,-14)
			var p=place(mid,0,40,4.2)
			spots.append({"p":p,"done":false,"name":"Wrack"})
			f.weather.wreckage.leave(p,.6)
			box_at=p+Vector3(0,0,3.6)
			box=f.body(recorder())
			f.add_child(box)
			box.position=box_at
			sentries(p)
	f.front.building=false
	f.rebuild_routes()
	for s in spots: s.sign=beacon(s)

func place(center,near,far,gap):
	for more in [0,14,30]:
		var p=Luft.spot(f,center,near,far+more,gap)
		if p!=null: return p
	return f.roads.world(f.roads.free_cell(center+Vector3(near,0,0)))

func sentries(p):
	for i in 2:
		var team=f.front.fireteam(f,f.roads.world(f.roads.free_cell(p+Vector3(-7,0,i*12-6))),i==1,i,3)
		team.station=p

func captive(p,k):
	var Figure=preload("res://boden/soldat.gd")
	var node=f.body(f.front.volk.figure("Schützen",false))
	var skin=Figure.material()
	skin.set_shader_parameter("fixed_row",Figure.row("sterben",.28))
	node.material_override=skin
	f.add_child(node)
	node.position=p
	node.rotation.y=k*1.3
	return node

func recorder():
	var kit=f.kit
	kit.begin()
	kit.box(Vector3(0,.3,0),Vector3(.9,.55,.55),Color("e0662a"))
	kit.box(Vector3(0,.3,0),Vector3(.94,.1,.59),Color("e8e4da"))
	kit.box(Vector3(0,.62,0),Vector3(.5,.08,.1),Color("222b34"))
	kit.box(Vector3(.3,.6,.15),Vector3(.1,.1,.1),Color(1,.25,.16,.3))
	return kit.finish()

func beacon(s):
	# Ein schmaler Lichtstrahl und der Name zeigen von weitem, wo es hingeht.
	var root=Node3D.new()
	f.add_child(root)
	root.position=s.p
	var tube=CylinderMesh.new()
	tube.top_radius=.12
	tube.bottom_radius=.12
	tube.height=34
	var beam=f.body(tube)
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color=Color(1,.78,.30,.35)
	beam.material_override=mat
	beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	beam.position.y=23
	var label=Label3D.new()
	label.text=s.name.to_upper()
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size=.03
	label.modulate=Color("ffca48")
	label.position.y=7.5
	root.add_child(label)
	return root

func count(p,r,enemy):
	var n=0
	for s in f.squads:
		if s.hp<=0 or s.enemy!=enemy or s.ids.is_empty() or s.pos.distance_squared_to(p)>(r+14)*(r+14) or f.is_vehicle_rider(s): continue
		for i in s.ids.size(): if s.members[i].distance_squared_to(p)<r*r: n+=1
	return n

func marks():
	# Die offenen Ziele für die kleine Karte.
	var out=[]
	for s in spots: if not s.done: out.append(s.p)
	if kind=="bergung" and spots[0].done: out=[box_at]
	if freed or carrier>=0: out.append(f.headquarters_ramp())
	return out

## Ein Weg, den die kleine Karte zeigen soll
func trail(): return []

## Eigene Frist in Sekunden, sonst null
func deadline(): return null

func goal():
	match kind:
		"sabotage":
			for s in spots: if s.charge>0 and not s.done: return "Sprengladung %d %%"%int(100*s.charge/CHARGE)
			return "Orbitalgeschütze %d/3"%spots.filter(func(s): return s.done).size()
		"rettung":
			if not freed: return "Gefangene befreien"
			return "Gerettet %d/%d, %d leben"%[home,NEED,alive().size()+home]
	if not spots[0].done: return "Flugschreiber im Wrack holen"
	return "Flugschreiber zum Schiff tragen" if carrier>=0 else "Flugschreiber aufheben"

func win(text):
	f.front.finished=true
	f.life.news(text,Color("62e3a7"))
	f.finish_round(text)

func lose(text):
	f.front.finished=true
	f.finish_round(text,false)

func tick(dt):
	match kind:
		"sabotage": sabotage(dt)
		"rettung": rescue(dt)
		"bergung": salvage(dt)

func close_sign(s):
	s.done=true
	if s.sign!=null: s.sign.queue_free()
	s.sign=null

func crowd():
	# Wo stehen die meisten eigenen Leute dicht beieinander, ohne dass ein Geschütz oder die Rampe zu nah ist?
	var points=[]
	for s in f.squads:
		if s.enemy or s.hp<=0 or s.has("unload") or f.is_vehicle_rider(s): continue
		for p in s.members: points.append([p,1.0])
	for v in f.vehicles: if v.owner==1 and v.hp>0 and v.unload==null and not v.aboard.is_empty(): points.append([v.hull.position,4.0])
	var best=null
	var most=2.0
	for e in points:
		var p=e[0]
		if p.distance_to(f.headquarters_ramp())<34 or spots.any(func(s): return not s.done and s.p.distance_to(p)<SHELTER): continue
		var sum=0.0
		for o in points: if o[0].distance_squared_to(p)<BLAST*BLAST: sum+=o[1]
		if sum>most:
			most=sum
			best=p
	return best

func cannon(dt):
	for shell in shells.duplicate():
		shell.t-=dt
		if shell.ring!=null:
			var k=clampf(shell.t/FLIGHT,0,1)
			# Der äußere Kreis ist genau die Gefahr, der innere läuft als Uhr zusammen.
			shell.clock.scale=Vector3(maxf(k,.02),1,maxf(k,.02))
			shell.ring.visible=k>.35 or fmod(shell.t,.3)<.18
		if shell.t>0: continue
		shells.erase(shell)
		if shell.ring!=null:
			shell.ring.queue_free()
			shell.clock.queue_free()
		strike(shell.p)
	if loading!=null:
		loading.t-=dt
		var s=loading.spot
		if s.done:
			loading=null
			return
		if f.rng.randf()<dt*22: f.wucht.puff(s.p+Vector3(f.rng.randf_range(-3,3),f.rng.randf_range(.5,6),f.rng.randf_range(-3,3)),Vector3.UP*2,Color(1,.35,.15,.9),.5,.18,.5,1)
		if loading.t>0: return
		loading=null
		shoot(s)
		return
	salvo-=dt
	if salvo>0: return
	var ready=spots.filter(func(s): return not s.done)
	if ready.is_empty(): return
	# Jedes verlorene Geschütz lässt die übrigen länger warten.
	salvo=SALVO*f.front.FOE_PAUSE[f.front.hard]*(1+.35*(3-ready.size()))*f.rng.randf_range(.8,1.25)
	loading={"spot":ready[f.rng.randi()%ready.size()],"t":LOAD}
	f.wucht.play("alarm",loading.spot.p,2)

func shoot(s):
	# Der Abschuss ist auf der ganzen Karte zu sehen und zu spüren.
	var mouth=s.p+Vector3(-2.6,7.2,0)
	f.wucht.flash(mouth,26,Color("ffb070"))
	f.wucht.explosion(mouth,1.3)
	f.wucht.play("tank",s.p,12,.55)
	f.wucht.shake(s.p,1.4)
	f.wucht.shake(f.focus,.35)
	for i in 18: f.wucht.puff(s.p+Vector3(f.rng.randf_range(-4,4),.3,f.rng.randf_range(-4,4)),f.wucht.spray(5),Color(.5,.45,.4,.7),1.4,.8,3.2,1.6)
	if DisplayServer.get_name()!="headless":
		var tube=CylinderMesh.new()
		tube.top_radius=.5
		tube.bottom_radius=.7
		tube.height=170
		var trail=f.body(tube)
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color=Color(1,.62,.30,.9)
		trail.material_override=mat
		trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(trail)
		var way=Vector3(-.48,.88,0)
		trail.basis=Basis(Vector3.BACK,.5)
		trail.position=mouth+way*85
		var tween=trail.create_tween()
		tween.tween_property(mat,"albedo_color:a",0.0,.9)
		tween.tween_callback(trail.queue_free)
	var p=crowd()
	if p==null:
		f.life.news("%s feuert auf die Flotte"%s.name,Color("ffb54a"))
		return
	# Ein wenig daneben, damit nicht jeder Schuss genau sitzt.
	p+=Vector3(f.rng.randf_range(-3,3),0,f.rng.randf_range(-3,3))
	var circle=f.ring(BLAST,f.RED)
	circle.position=Vector3(p.x,.14,p.z)
	var inner=f.ring(BLAST,Color("ffb54a"))
	inner.position=circle.position
	shells.append({"p":p,"t":FLIGHT,"ring":circle,"clock":inner})
	f.life.news("%s feuert auf euch! Raus aus dem roten Kreis"%s.name,Color("ff7a6b"))
	f.wucht.play("alarm",p,2)

func strike(p):
	f.wucht.explosion(p,2.6)
	f.wucht.flash(p+Vector3.UP*4,30,Color("ffd9a0"))
	f.wucht.shake(p,1.6)
	f.primary_armor.crater(p)
	f.shock(p,26,1.5)
	f.damage_walls(p,260)
	f.sandbox.damage(p,300,BLAST*.6)
	for s in f.squads.duplicate():
		if s.hp<=0 or f.is_vehicle_rider(s) or s.pos.distance_to(p)>BLAST+14: continue
		for i in range(s.ids.size()-1,-1,-1):
			if i>=s.ids.size(): continue
			var d=s.members[i].distance_to(p)
			if d<BLAST: f.groups.hurt(s,i,190*(1.1-d/BLAST))
	for v in f.vehicles:
		if v.hp>0 and v.unload==null and v.hull.position.distance_to(p)<BLAST*.7: v.hit(p+Vector3.UP*3,210,"Rakete")

func sabotage(dt):
	cannon(dt)
	for s in spots:
		if s.done: continue
		if s.prop.solid:
			# Eigene Leute legen eine Ladung, solange kein Gegner danebensteht.
			var busy=count(s.p,6.5,false)>0 and count(s.p,13,true)==0
			if busy and s.charge==0: f.life.news("Ladung wird gelegt an %s · Haltet die Stellung"%s.name,Color("ffca48"))
			s.charge=clampf(s.charge+(dt if busy else -dt*.5),0,CHARGE)
			if s.charge<CHARGE: continue
			f.sandbox.damage(s.p,99999,.5,s.prop)
		close_sign(s)
		f.wucht.explosion(s.p+Vector3.UP*2,2.2)
		f.primary_armor.crater(s.p)
		var rest=spots.filter(func(q): return not q.done).size()
		if rest==0: return win("Alle Orbitalgeschütze zerstört · Die Flotte ist frei")
		f.life.news("%s ist zerstört, noch %d"%[s.name,rest],Color("62e3a7"))
		if f.klang!=null: f.klang.ui("point",-8)
		f.front.timer=minf(f.front.timer,18)

func alive():
	var out=[]
	for s in f.squads:
		if s.enemy or s.hp<=0: continue
		for i in s.ids.size():
			if f.groups.people[s.ids[i]].get("captive",false): out.append([s,i])
	return out

func rescue(dt):
	var s=spots[0]
	if not freed:
		work=clampf(work+(dt if count(s.p,7,false)>0 and count(s.p,13,true)==0 else -dt),0,3)
		if work<3: return
		freed=true
		close_sign(s)
		for node in s.men: node.queue_free()
		s.men.clear()
		for k in 2:
			f.spawn("Schützen",f.roads.world(f.roads.free_cell(s.p+Vector3(k*3-1.5,0,0))),4,false,false)
			for id in f.squads.back().ids: f.groups.people[id].captive=true
		f.life.news("Acht Gefangene sind frei! Bringt sie zum Schiff",Color("62e3a7"))
		if f.klang!=null: f.klang.ui("point",-6)
		f.front.timer=minf(f.front.timer,12)
		return
	var ramp=f.headquarters_ramp()
	home=0
	var living=alive()
	for entry in living:
		var person=f.groups.people[entry[0].ids[entry[1]]]
		if not person.has("safe") and entry[0].members[entry[1]].distance_to(ramp)<13:
			person.safe=true
			f.life.news("%s ist in Sicherheit"%person.get("name","Ein Gefangener"),Color("62e3a7"))
		if person.has("safe"): home+=1
	if home>=NEED and home==living.size(): return win("%d Gefangene gerettet"%home)
	if living.size()<NEED: lose("Zu wenige Gefangene haben überlebt")

func bearer():
	for s in f.squads:
		if s.enemy or s.hp<=0: continue
		var i=s.ids.find(carrier)
		if i<0: continue
		var v=f.riding_vehicle(s)
		return v.hull.position if v!=null else s.members[i]
	return null

func salvage(dt):
	if carrier>=0:
		var p=bearer()
		if p==null:
			carrier=-1
			work=0
			box.position=box_at
			box.show()
			f.life.news("Der Träger ist gefallen! Holt den Flugschreiber",Color("ff7a6b"))
			return
		box_at=f.roads.world(f.roads.free_cell(p))
		box.position=p+Vector3.UP*1.15
		if p.distance_to(f.headquarters_ramp())<12: return win("Flugschreiber geborgen")
		# Der Gegner will ihn zurück und setzt nach.
		chase-=dt
		if chase<=0:
			chase=75.0*f.front.FOE_PAUSE[f.front.hard]
			if f.squads.filter(func(s): return s.hp>0 and s.has("wave")).size()<7:
				f.front.assault(f,box_at,false,2,false)
				f.life.news("Sie jagen den Träger!",Color("ffb54a"))
		return
	var near=count(box_at,3.4,false)
	work=clampf(work+(dt if near>0 and count(box_at,12,true)==0 else -dt),0,2.5)
	if work<2.5: return
	var best=INF
	for s in f.squads:
		if s.enemy or s.hp<=0 or f.is_vehicle_rider(s): continue
		for i in s.ids.size():
			var d=s.members[i].distance_to(box_at)
			if d<best:
				best=d
				carrier=s.ids[i]
	if not spots[0].done: close_sign(spots[0])
	chase=8
	f.life.news("%s trägt den Flugschreiber · Zurück zum Schiff"%f.groups.people[carrier].get("name","Ein Soldat"),Color("62e3a7"))
	if f.klang!=null: f.klang.ui("point",-6)
