extends "res://boden/missionen.gd"
## Auftrag „Konvoi“: Dreimal fahren zwei Laster mit Begleitschutz von der Fabrik zum Verladeplatz.
## Vier der sechs müssen brennen. Wer Bescheid weiß, legt Minen und wartet an der Straße.

const RUNS=3
const TRUCKS=2
const WANTED=4
const FIRST=150.0
const GAP=[200.0,165.0,135.0]
## Anteil des normalen Tempos, sonst bleibt am Straßenrand keine Zeit zum Zielen.
const PACE=.52
var route=[]
var pad=Vector3.ZERO
var trucks=[]
var started=0
var next=FIRST
var burnt=0
var gone=0
var warned=false
## Was noch aus der Fabrik rollen muss
var column=[]

func begin(field,title):
	f=field
	kind=title
	route=way()
	f.front.building=true
	pad=place(route[-1],12,30,5.5)
	f.sandbox.make_prop("container",pad+Vector3(0,0,6.5),.2)
	f.sandbox.make_prop("crate",pad+Vector3(4.5,0,5))
	f.sandbox.make_prop("floodlight",pad+Vector3(-5.5,0,5))
	f.front.building=false
	route.append(pad)
	f.rebuild_routes()
	spots.append({"p":pad,"done":false,"name":"Verladeplatz"})
	spots[0].sign=beacon(spots[0])
	sentries(pad)

func way():
	# Der Weg über die Straßen von der Fabrik zu einer Flagge, die weit genug weg ist, aber nicht direkt vor der Landezone.
	var front=f.front
	var length={front.factory:0.0}
	var back={}
	var open=[front.factory]
	while not open.is_empty():
		open.sort_custom(func(a,b): return length[a]<length[b])
		var here=open.pop_front()
		for i in front.links.size():
			for k in 2:
				if front.links[i][k].distance_to(here)>1: continue
				var there=front.links[i][1-k]
				for known in length: if known.distance_to(there)<1: there=known
				var path=Array(front.ways.ways[i])
				if k==1: path.reverse()
				var far=length[here]
				for j in path.size()-1: far+=path[j].distance_to(path[j+1])
				if length.has(there) and length[there]<=far: continue
				length[there]=far
				back[there]=[here,path]
				if not open.has(there): open.append(there)
	var ends=length.keys().filter(func(p): return front.towns.any(func(t): return t.distance_to(p)<1))
	ends.sort_custom(func(a,b): return length[a]>length[b])
	if ends.is_empty(): return [front.factory,front.towns[0]]
	var at=ends[mini(1,ends.size()-1)]
	var out=[]
	while back.has(at):
		var step=back[at][1]
		for j in range(step.size()-1,0,-4): out.push_front(step[j])
		at=back[at][0]
	return out

func launch():
	started+=1
	next=GAP[f.front.hard]
	warned=false
	# Vorn und auf Hart auch hinten fährt Geleitschutz, leicht ist es nur beim letzten Konvoi.
	column=["flak"] if f.front.hard>0 or started==RUNS else []
	for i in TRUCKS: column.append("apc")
	if f.front.hard==2 or f.front.hard==1 and started==RUNS: column.append("panzer")
	f.life.news("Konvoi %d von %d rollt an · Haltet die Laster auf"%[started,RUNS],Color("ffb54a"))
	f.wucht.play("alarm",f.focus,-8)

func send():
	# Einer nach dem anderen rollt auf die Straße, sobald der Platz davor frei ist.
	var k=0
	while k<route.size()-2 and route[k].distance_to(f.front.factory)<20: k+=1
	f.drive_grid.sync()
	var p=null
	# Parkt dort eine Wache, geht es ein Stück weiter vorn los.
	for j in [k,k+1,k+2,maxi(0,k-1)]:
		if j>route.size()-2: continue
		var q=f.drive_grid.world(f.drive_grid.closest_free(route[j]))
		if f.vehicles.any(func(v): return v.hull.position.distance_to(q)<9.5): continue
		p=q
		k=j
		break
	if p==null: return
	var dir=route[k].direction_to(route[k+1])
	var what=column.pop_front()
	var car=f.spawn_vehicle(p,-1,Color("df8569"),what)
	car.hull.rotation.y=atan2(-dir.x,-dir.z)
	car.haste*=PACE
	car.set_meta("konvoi",k+1)
	trucks.append({"v":car,"freight":what=="apc","done":false})
	if what=="apc": load_up(car)

func load_up(car):
	# Kisten auf dem Dach und ein Schild, damit man Laster sofort von Kampffahrzeugen unterscheidet.
	var kit=f.kit
	kit.begin()
	for e in [[Vector3(-.62,2.75,1.7),Vector3(1.1,.85,1.3),"8a6a3c"],[Vector3(.62,2.7,1.8),Vector3(1.1,.75,1.2),"6c7350"],[Vector3(0,2.72,2.95),Vector3(1.9,.8,.9),"9a7a46"],[Vector3(0,2.7,-.95),Vector3(1.7,.7,.9),"6c7350"]]:
		kit.box(e[0],e[1],Color(e[2]))
		kit.box(e[0],e[1]*Vector3(1.04,.12,1.04),Color("d8b048"))
	var load=f.body(kit.finish())
	car.hull.add_child(load)
	var label=Label3D.new()
	label.text="LASTER"
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size=.022
	label.modulate=Color("ffca48")
	label.position.y=5.2
	car.hull.add_child(label)

func rolling(): return trucks.filter(func(t): return t.freight and not t.done)

func marks():
	var out=rolling().map(func(t): return t.v.hull.position)
	out.append(pad)
	return out

func trail(): return route

func goal():
	# Oben ist nur wenig Platz.
	var text="Laster %d/%d"%[burnt,WANTED]
	if rolling().is_empty() and column.is_empty() and started<RUNS: return text+", nächste %d:%02d"%[int(next)/60,int(next)%60]
	return text+", weg %d/%d"%[gone,RUNS*TRUCKS-WANTED+1]

func lift(v):
	# Der Laster hebt im Lichtstrahl ab, das Schiff darüber sieht man nicht.
	for s in f.squads: if s.get("follow_vehicle")==v.hull: s.follow.clear()
	v.deck.dismount(v.deck.riders.keys())
	if f.armor==v: f.armor=f.primary_armor
	f.vehicles.erase(v)
	f.front.volk.walkers=f.front.volk.walkers.filter(func(w): return w.v!=v)
	f.wucht.flash(v.hull.position+Vector3.UP*2,10,Color("ffe0a0"))
	f.wucht.play("engine_big",v.hull.position,0)
	var tween=v.hull.create_tween()
	tween.tween_property(v.hull,"position:y",42.0,2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(v.hull.queue_free)

func tick(dt):
	if not column.is_empty(): send()
	elif started<RUNS and rolling().is_empty():
		next-=dt
		if next<30 and not warned:
			warned=true
			f.life.news("Ein Konvoi macht sich bereit · Noch 30 Sekunden",Color("ffca48"))
		if next<=0: launch()
	for t in trucks:
		if t.done: continue
		var v=t.v
		if v.hp<=0 or v.owner>=0:
			t.done=true
			if not t.freight: continue
			burnt+=1
			if burnt>=WANTED: return win("Der Nachschub des Gegners ist gestoppt")
			f.life.news("Laster ausgeschaltet, noch %d"%(WANTED-burnt),Color("62e3a7"))
			if f.klang!=null: f.klang.ui("point",-8)
			continue
		drive(t)
		if t.done and t.freight:
			gone+=1
			if gone>RUNS*TRUCKS-WANTED: return lose("Zu viele Laster sind entkommen")
			f.life.news("Ein Laster ist entkommen",Color("ff7a6b"))

func drive(t):
	var v=t.v
	var p=v.hull.position
	if p.distance_to(pad)<9:
		t.done=true
		if t.freight: lift(v)
		else: v.remove_meta("konvoi")
		return
	# Der Geleitschutz hält an und kämpft, die Laster fahren durch.
	if not t.freight and f.front.defense.contact(f,p,34)!=null:
		if v.goal.distance_to(p)>2: v.set_goal(p-v.hull.basis.z*1.5)
		return
	if v.stalled>1 and p.distance_to(v.goal)>3: return
	var i=int(v.get_meta("konvoi"))
	var start=i
	for k in range(i,mini(i+5,route.size())): if route[k].distance_to(p)<10: i=k+1
	i=mini(i,route.size()-1)
	# Nicht auf den Vordermann auffahren.
	var ahead=-v.hull.basis.z
	if trucks.any(func(o): return o.v!=v and not o.done and o.v.hp>0 and is_instance_valid(o.v.hull) and o.v.hull.position.distance_to(p)<9 and p.direction_to(o.v.hull.position).dot(ahead)>.8 and int(o.v.get_meta("konvoi",0))>=i) and v.velocity>.5: return
	v.set_meta("konvoi",i)
	var q=f.drive_grid.world(f.drive_grid.closest_free(route[mini(i+1,route.size()-1)]))
	if i!=start or v.goal.distance_to(q)>2 and v.goal.distance_to(p)<3:
		v.reverse=false
		v.set_goal(q)
