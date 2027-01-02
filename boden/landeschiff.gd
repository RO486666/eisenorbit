extends RefCounted
## Das große Landeschiff (Fregatte aus dem Hauptspiel): Laderampe und das Ausladen von Trupps und Fahrzeugen.
## Lokale Richtung der Rampe ist +Z.

## So viel größer als der erste Entwurf, damit Panzer mit Luft durch das Tor passen. Alle Maße darunter hängen daran.
const G=1.45
const DECK=1.3*G
const DOOR=9.0*G
const RAMP_END=15.2*G
const CLEAR=16.6*G
const WALK=3.5
const ROLL=3.1
var f
var waiting=[]
var jet_clock=0.0

const BACK=-25.6*G
## Je Fraktion: Modell, Maßstab, Höhe zusätzlich gestreckt, halbe Breite des Rumpfs, Farbe der Streifen und des Lichts.
const KINDS={
	"union":["res://boden/union_frigate.res",3.2,1.0,4.6,"","aef3ff"],
	"dominat":["res://boden/dominat_frigate.res",3.2,1.45,5.4,"a8321c","ffc48a"],
	"vael":["res://boden/vael_frigate.res",3.2,1.9,3.0,"1f9a80","b4ffe6"]}
var kind="union"

static func crew(tree):
	# Das Hauptspiel sagt, welche Fraktion landet.
	var name=str(tree.get_meta("einsatz",{}).get("fraktion",tree.get_meta("fraktion","union")))
	return name if KINDS.has(name) else "union"

static func hull_mesh(name):
	# Einzeln geladen: Wer die Union spielt, braucht die anderen nicht im Speicher.
	match name:
		"dominat": return load("res://boden/dominat_frigate.res")
		"vael": return load("res://boden/vael_frigate.res")
	return load("res://boden/union_frigate.res")

func tint(): return f.kit.BLUE if kind=="union" else Color(KINDS[kind][4])
func glow(): return Color(KINDS[kind][5])
func half(): return KINDS[kind][3]*G

func grow(mesh):
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(mesh,0,Transform3D(Basis().scaled(Vector3.ONE*G),Vector3.ZERO))
	tool.set_material(mesh.surface_get_material(0))
	return tool.commit()

func enlarge():
	# Die Fregatte aus dem Hauptspiel, groß genug für Panzer. Ihr Bug zeigt zur Rampe.
	var source=hull_mesh(kind)
	var size=KINDS[kind][1]*G
	var tall=size*KINDS[kind][2]
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(source,0,Transform3D(Basis(Vector3.UP,PI).scaled(Vector3(size,tall,size)),Vector3(0,1.05*G-.5*tall,-8.2*G)))
	var hull=ShaderMaterial.new()
	hull.shader=preload("res://boden/schiff.gdshader")
	hull.set_shader_parameter("paint",source.surface_get_material(0).albedo_texture)
	tool.set_material(hull)
	return tool.commit()

func gate(kit):
	# Ladetor am Bug, Landebeine und Stützen
	kit.begin()
	var w=kit.WHITE
	var e=kit.EDGE
	var d=kit.DARK
	for side in [-1,1]:
		kit.box(Vector3(side*3.4,3.0,8.2),Vector3(.95,3.9,2.1),w)
		kit.box(Vector3(side*3.4,1.5,8.25),Vector3(1.1,.9,2.15),e)
		kit.box(Vector3(side*3.9,3.3,8.2),Vector3(.1,1.5,1.3),tint())
		kit.box(Vector3(side*2.9,3.1,8.2),Vector3(.1,3.5,1.9),d)
	if kind!="union":
		# Diese Rümpfe enden schmaler: Ein Laderaum verbindet sie mit dem Tor.
		var back=-7.0 if kind=="dominat" else -3.0
		var mid=(back+7.3)*.5
		var long=7.3-back
		kit.box(Vector3(0,3.1,mid),Vector3(6.6,3.7,long),e)
		kit.box(Vector3(0,5.05,mid),Vector3(5.2,.5,long-.6),w)
		kit.box(Vector3(0,1.2,mid),Vector3(5.4,.5,long-.4),d)
		for i in int(long/2.4):
			for side in [-1,1]:
				kit.box(Vector3(side*3.36,3.1,back+1.4+i*2.4),Vector3(.25,3.9,.35),w)
				kit.box(Vector3(side*3.32,3.6,back+2.6+i*2.4),Vector3(.1,.9,1.3),tint())
	kit.box(Vector3(0,5.0,8.2),Vector3(7.75,.55,2.1),w)
	kit.box(Vector3(0,5.3,8.0),Vector3(4.6,.25,1.8),tint())
	kit.box(Vector3(0,(DECK/G)-.14,8.1),Vector3(6.0,.28,2.0),e)
	kit.box(Vector3(0,3.1,7.25),Vector3(5.9,3.6,.1),Color("10202c"))
	return kit.finish()

func legs(kit):
	# Landebeine, im Weltraum eingefahren
	kit.begin()
	var w=kit.WHITE
	var e=kit.EDGE
	var d=kit.DARK
	for side in [-1,1]:
		for z in [-22.5,-13.0,4.0]:
			var x=side*((4.3 if z>0 else 3.9 if z<-20 else 1.5) if kind=="union" else 2.9 if kind=="dominat" else 2.4 if z>-20 else 1.2)
			kit.tube(Vector3(x,1.0,z),.3,1.9,e)
			kit.tube(Vector3(x,.75,z),.2,1.4,w)
			kit.box(Vector3(x,.16,z),Vector3(1.9,.3,2.1),d)
			kit.box(Vector3(x+side*.35,1.2,z),Vector3(.3,1.9,.45),w,Vector3(0,0,side*.4))
	return kit.finish()

func lights(kit):
	kit.begin()
	var c=glow()
	for side in [-1,1]:
		kit.box(Vector3(side*2.98,3.15,9.28),Vector3(.13,3.3,.06),c)
		kit.box(Vector3(side*3.45,4.45,9.28),Vector3(.5,.2,.08),Color("fff3cf"))
		# Kleiner werdende Lichtrahmen lassen den Laderaum tief wirken.
		for j in 3: kit.box(Vector3(side*(2.45-j*.55),2.95-j*.06,7.32),Vector3(.07,2.5-j*.62,.03),glow().darkened(.35).darkened(j*.22))
	for j in 3: kit.box(Vector3(0,4.2-j*.37,7.32),Vector3(4.95-j*1.1,.07,.03),glow().darkened(.35).darkened(j*.22))
	kit.box(Vector3(0,4.78,9.28),Vector3(5.9,.13,.06),c)
	return unlit(kit)

func unlit(kit):
	var mesh=kit.finish()
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	mesh.surface_set_material(0,mat)
	return mesh

func ramp(kit):
	kit.begin()
	var length=Vector2((RAMP_END/G)-(DOOR/G),(DECK/G)).length()
	var tilt=Vector3(atan2((DECK/G),(RAMP_END/G)-(DOOR/G)),0,0)
	var mid=Vector3(0,(DECK/G)*.5-.12,((DOOR/G)+(RAMP_END/G))*.5)
	kit.box(mid,Vector3(5.7,.2,length),kit.EDGE,tilt)
	for side in [-1,1]:
		kit.box(mid+Vector3(side*2.75,.16,0),Vector3(.24,.2,length),tint(),tilt)
		kit.tube(Vector3(side*3.05,2.5,10.9),.09,4.0,kit.WHITE,Vector3(1.05,0,0))
	for i in 13:
		var t=(i+.5)/13.0
		kit.box(Vector3(0,lerpf((DECK/G),0,t)+.02,lerpf((DOOR/G),(RAMP_END/G),t)),Vector3(5.1,.05,.1),kit.DARK,tilt)
	return kit.finish()

func ramp_lights(kit):
	kit.begin()
	for i in 6:
		var t=(i+.5)/6.0
		for side in [-1,1]: kit.box(Vector3(side*2.5,lerpf((DECK/G),0,t)+.07,lerpf((DOOR/G),(RAMP_END/G),t)),Vector3(.16,.05,.4),glow())
	return unlit(kit)

func build(field):
	f=field
	kind=crew(f.get_tree())
	var ship=f.body(enlarge())
	f.add_child(ship)
	ship.add_child(f.body(grow(lights(f.kit))))
	ship.add_child(f.body(grow(gate(f.kit))))
	var feet=f.body(grow(legs(f.kit)))
	feet.name="Beine"
	ship.add_child(feet)
	var slope=f.body(grow(ramp(f.kit)))
	slope.add_child(f.body(grow(ramp_lights(f.kit))))
	slope.name="Rampe"
	ship.add_child(slope)
	ship.position=Vector3(-120.6,0,-21)+f.front.home()
	var out=Vector3(.35,0,.94).normalized()
	ship.rotation.y=atan2(out.x,out.z)
	return ship

const MAX_HP=2400.0
const AREA=AABB(Vector3(-5.2*G,1.1,BACK),Vector3(10.4*G,8.5*G,32*G))
var hp=MAX_HP
var dead=false
var hit_at=-99.0
var scars=[]
var parked=[]

func nearest(p):
	# Nächster Punkt der Bordwand, auf ihn zielen feindliche Panzer.
	var q=f.headquarters.to_local(p)
	return f.headquarters.to_global(Vector3(clampf(q.x,-half(),half()),0,clampf(q.z,BACK+2,6*G)))

func struck(p,damage):
	if dead or not f.docked() or damage<30: return
	var q=f.headquarters.to_local(p)
	if absf(q.x)>half()+2.6 or q.z<BACK-2 or q.z>10*G: return
	hp-=damage
	hit_at=f.battle.time
	scar(Vector3(clampf(q.x,-half(),half()),f.rng.randf_range(1.8,5)*G,clampf(q.z,BACK+1,7*G)))
	f.debris.throw(f.headquarters.to_global(Vector3(q.x,3,q.z)),f.headquarters.basis.x*signf(q.x),f.kit.WHITE,7,.42,5)
	if hp>0:
		if hp<MAX_HP*.5: f.life.news("Die Fregatte brennt! %d %%"%int(hp/MAX_HP*100),Color("ff7a6b"))
		return
	explode()

func scar(q):
	# Jeder Treffer reißt dort ein Loch, wo er einschlägt.
	if scars.size()>=26: scars.pop_front().queue_free()
	var kit=f.kit
	kit.begin()
	for i in 7: kit.box(Vector3(0,f.rng.randf_range(-.9,.9),f.rng.randf_range(-.9,.9)),Vector3(.5,f.rng.randf_range(.4,.9),f.rng.randf_range(.4,.9)),Color("14110f").lightened(i*.012),Vector3(f.rng.randf()*3,0,0))
	for i in 3: kit.box(Vector3(.1,f.rng.randf_range(-.5,.5),f.rng.randf_range(-.5,.5)),Vector3(.55,.12,.5),Color("c9592b"),Vector3(f.rng.randf()*3,0,0))
	var node=f.body(kit.finish())
	f.headquarters.add_child(node)
	node.position=Vector3(signf(q.x+.01)*(half()-.5),q.y,q.z)
	scars.append(node)

func explode():
	dead=true
	cancel()
	for pair in parked:
		pair[0].held=false
	parked.clear()
	for i in 9:
		var q=f.headquarters.to_global(Vector3(f.rng.randf_range(-half(),half()),2.5*G,f.rng.randf_range(BACK+2,7*G)))
		f.wucht.explosion(q,1.7)
		f.debris.throw(q,Vector3.UP,f.kit.WHITE if i%2 else f.kit.EDGE,16,.8,7)
	f.shock(f.headquarters.position,24,1.6)
	f.Specials.hurt_around(f,f.headquarters.position,9,90)
	var burnt=f.color_mat(Color("2b2725"))
	burnt.shading_mode=BaseMaterial3D.SHADING_MODE_PER_PIXEL
	f.headquarters.material_override=burnt
	for part in f.headquarters.get_children(): if part is MeshInstance3D: part.material_override=burnt
	f.headquarters.rotation.z=.07
	f.headquarters.position.y=-.5
	f.stockroom.stock(f.headquarters).clear()
	f.life.news("Die Fregatte ist verloren! Kein Nachschub mehr.",Color("ff505d"))
	f.tell("Fregatte zerstört   /   Flugabwehr ausschalten, dann Ersatz rufen")

func flak():
	return f.vehicles.filter(func(v): return v.owner<0 and v.hp>0 and v.kind=="flak").size()

func replace():
	# Ersatz wagt den Anflug erst, wenn keine feindliche Flugabwehr mehr steht.
	if not dead or f.flight>0: return
	if flak()>0: return f.tell("Erst die Flugabwehr ausschalten · noch %d"%flak())
	if f.air<.5: return f.tell("Erst die Lufthoheit zurückholen · %d %%"%roundi(f.air*100))
	f.headquarters.hide()
	f.headquarters.material_override=null
	for part in f.headquarters.get_children(): if part is MeshInstance3D: part.material_override=null
	f.headquarters.rotation.z=0
	f.headquarters.position.y=0
	for node in scars: node.queue_free()
	scars.clear()
	hp=MAX_HP
	dead=false
	f.lift_off(30.0)
	f.tell("Neue Fregatte im Anflug")

func heal(dt):
	if dead: return
	if f.battle.time-hit_at>25: hp=minf(MAX_HP,hp+6*dt)
	if hp<MAX_HP*.55 and f.docked() and f.rng.randf()<dt*3: f.weather.smoke(f.headquarters.to_global(Vector3(f.rng.randf_range(-3,3)*G,5.5*G,f.rng.randf_range(BACK+3,2))))

func height(z):
	if z<=DOOR: return DECK
	return lerpf(DECK,0,clampf((z-DOOR)/(RAMP_END-DOOR),0,1))

func world(x,z): return f.headquarters.to_global(Vector3(x,height(z),z))

func outward(): return f.headquarters.basis.z

func active():
	return f.front.retreat!=null or not waiting.is_empty() or f.squads.any(func(s): return s.has("unload") and s.hp>0) or f.vehicles.any(func(v): return v.unload!=null)

func put_team(s,row):
	# Der Trupp steht im Laderaum und läuft in Reihen die Rampe hinunter.
	s.unload=[]
	for i in s.ids.size():
		var spot=Vector2((i%4-1.5)*1.15*G,7.0*G-1.5-row*2.9-floorf(i/4.0)*1.3)
		s.unload.append(spot)
		s.members[i]=world(spot.x,spot.y)
		f.groups.people[s.ids[i]].pos=s.members[i]
	s.pos=s.members[0]
	s.yaw=f.headquarters.rotation.y+PI

func step_team(s,dt):
	var busy=false
	s.motion.clear()
	for i in s.ids.size():
		var old=s.members[i]
		if i>=s.unload.size(): break
		if s.unload[i].y<CLEAR:
			s.unload[i].y+=WALK*dt*(1+.02*i)
			busy=true
		s.members[i]=world(s.unload[i].x,s.unload[i].y)
		f.groups.people[s.ids[i]].pos=s.members[i]
		s.motion.append(s.members[i]-old)
	if not s.members.is_empty(): s.pos=s.members[0]
	if busy and f.docked(): return
	land_team(s)

func land_team(s):
	s.erase("unload")
	for i in s.ids.size():
		s.members[i].y=0
		if f.roads.grid.is_point_solid(f.roads.cell(s.members[i])): s.members[i]=f.roads.world(f.roads.free_cell(f.headquarters_ramp()))
		s.routes[i].clear()
		f.groups.people[s.ids[i]].pos=s.members[i]
	s.route.clear()
	if s.ids.size()>0: s.pos=s.members[0]

func take_team(s):
	# Der Trupp läuft die Rampe hinauf und verschwindet im Laderaum.
	s.board=[]
	for p in s.members.slice(0,s.ids.size()):
		var q=f.headquarters.to_local(p)
		s.board.append(Vector2(q.x,q.z))
	s.posts.clear()
	s.follow.clear()
	s.aiming=false

func board_team(s,dt):
	s.motion.clear()
	var busy=false
	for i in s.ids.size():
		var q=s.board[i]
		var old=s.members[i]
		var lane=(i%4-1.5)*1.1
		if q.y>4.5:
			busy=true
			# Erst vor die Rampe, dann hinauf.
			var next=Vector2(lane,CLEAR+.4) if q.y>CLEAR-.2 and absf(q.x-lane)>.5 else Vector2(lane,4.4)
			if q.y<CLEAR-.2 and absf(q.x)>2.4: next=Vector2(signf(q.x)*3.2,CLEAR+.6) if q.y<CLEAR-.6 and absf(q.x)>3 else Vector2(lane,CLEAR+.6)
			q=q.move_toward(next,WALK*1.7*dt*(1+.03*(i%5)))
		s.board[i]=q
		s.members[i]=world(q.x,q.y) if absf(q.x)<3 else f.headquarters.to_global(Vector3(q.x,0,q.y))
		f.groups.people[s.ids[i]].pos=s.members[i]
		s.motion.append(s.members[i]-old)
	if not s.members.is_empty():
		s.pos=s.members[0]
		s.goal=s.pos
	if not busy: s.inside=true

func take_vehicle(v):
	v.embark={"from":v.hull.global_transform,"t":0.0}
	v.unload=CLEAR+2.6
	v.velocity=0
	v.spin=0

func embark_vehicle(v,dt):
	# Erst vor der Rampe einrichten, dann vorwärts hinein.
	v.embark.t+=dt/1.8
	if v.embark.t>=1: v.unload-=ROLL*1.35*dt
	v.velocity=ROLL
	var low=height(v.unload-2.4)
	var high=height(v.unload+2.4)
	var p=world(0,v.unload)
	p.y=(low+high)*.5
	var there=Transform3D(Basis.from_euler(Vector3(atan2(low-high,4.8),f.headquarters.rotation.y,0)),p)
	v.hull.global_transform=v.embark.from.interpolate_with(there,smoothstep(0,1,v.embark.t))
	if v.unload>2.0: return
	v.held=true
	v.hull.hide()
	v.deck.sync_positions()

func come_back():
	# Abgeblasen: Trupps laufen wieder hinaus, Fahrzeuge rollen der Reihe nach heraus.
	for s in f.squads:
		if not s.has("board"): continue
		if s.get("inside",false):
			s.unload=s.board
			s.goal=f.roads.world(f.roads.free_cell(f.headquarters_ramp()+outward()*4))
		s.erase("inside")
		s.erase("board")
		if not s.has("unload"): land_team(s)
	for v in f.vehicles:
		if v.embark==null: continue
		v.embark=null
		if v.held:
			parked.append([v,f.headquarters.to_global(Vector3(0,0,CLEAR+12))])
			v.unload=-.5
		else:
			v.unload=null
			v.hull.position=f.headquarters.to_global(Vector3(0,0,CLEAR+2.6))
			v.hull.position.y=0
			v.hull.rotation=Vector3(0,f.headquarters.rotation.y,0)
			v.set_goal(v.hull.position+outward()*8)

func put_vehicle(v):
	v.unload=-.5
	place_vehicle(v)
	v.goal=f.headquarters.to_global(Vector3(0,0,CLEAR+4.5))

func place_vehicle(v):
	var z=v.unload
	var low=height(z-2.4)
	var high=height(z+2.4)
	var p=world(0,z)
	p.y=(low+high)*.5
	v.hull.position=p
	v.hull.rotation=Vector3(atan2(high-low,4.8),f.headquarters.rotation.y+PI,0)

var jam=0.0

func clear_ramp(dt):
	# Was vor der Rampe liegen bleibt, räumt das Schiffspersonal zur Seite.
	jam+=dt
	if jam<3: return
	var mouth=f.headquarters.to_global(Vector3(0,0,CLEAR+2))
	var side=outward().cross(Vector3.UP)
	for o in f.vehicles:
		if o.hp<=0 or o.unload!=null or o.hull.position.distance_to(mouth)>=6.4: continue
		var way=side*(1 if (o.hull.position-mouth).dot(side)>=0 else -1)
		if o.can_drive() and jam<9:
			if jam-dt<3: o.set_goal(f.drive_grid.world(f.drive_grid.closest_free(mouth+way*12+outward()*4)))
			continue
		o.hull.position+=(way+outward()*.4)*dt*1.5
		o.set_goal(o.hull.position)
		return
	if jam>14: jam=0.0

func step_vehicle(v,dt):
	if v.held: return
	if v.embark!=null: return embark_vehicle(v,dt)
	var blocked=f.vehicles.any(func(o): return o!=v and o.hp>0 and o.unload==null and o.hull.position.distance_to(f.headquarters.to_global(Vector3(0,0,CLEAR+2)))<6.2)
	if blocked and v.unload>4: clear_ramp(dt)
	v.velocity=move_toward(v.velocity,0.0 if blocked and v.unload>4 else ROLL,dt*1.4)
	v.unload+=v.velocity*dt
	place_vehicle(v)
	if v.unload>=CLEAR+2.2 or not f.docked():
		v.unload=null
		v.hull.position=f.headquarters.to_global(Vector3(0,0,CLEAR+2.2))
		v.hull.position.y=0
		v.hull.rotation=Vector3(0,f.headquarters.rotation.y+PI,0)
		if v==f.primary_armor: f.tank_goal=v.goal

## Mehr führt ein Kommandant nicht: Wer seine Panzer verheizt, bekommt neue, aber keine Lawine.
const MOST_VEHICLES=12
const MOST_MEN=96

func strength():
	var cars=f.vehicles.filter(func(v): return v.owner==1 and v.hp>0).size()
	var men=0
	for s in f.squads: if not s.enemy and s.hp>0 and not s.title in ["Besatzung","Nachschub"]: men+=s.ids.size()
	for e in waiting:
		if e.has("vehicle"): cars+=1
		else: men+=e.count
	return [cars,men]

func room(entry):
	var now=strength()
	return now[0]<MOST_VEHICLES if entry.has("vehicle") else now[1]+entry.count<=MOST_MEN

func request(entry):
	# Auftrag annehmen und bezahlen, dann der Reihe nach ausladen.
	if f.paused: return
	if not f.docked(): return f.tell("Keine Fregatte am Boden")
	if waiting.size()>=6: return f.tell("Laderampe ist ausgelastet")
	if not room(entry): return f.tell("Mehr als %d Fahrzeuge führt ihr nicht zugleich"%MOST_VEHICLES if entry.has("vehicle") else "Mehr als %d Soldaten führt ihr nicht zugleich"%MOST_MEN)
	if not f.battle.spend(entry.cost): return f.tell("Zu wenig Nachschub")
	waiting.append(entry)
	f.tell(entry.name+" angefordert")

func tick(dt):
	heal(dt)
	if waiting.is_empty() and parked.is_empty() or not f.docked(): return
	var deep=f.squads.any(func(s): return s.hp>0 and s.has("unload") and s.unload.any(func(q): return q.y<7.0*G))
	deep=deep or f.vehicles.any(func(v): return v.unload!=null and not v.held and v.unload<10.5*G)
	if deep: return
	if not parked.is_empty():
		# Panzer der ersten Landung rollen nach den Trupps heraus.
		var pair=parked.pop_front()
		pair[0].held=false
		pair[0].hull.show()
		put_vehicle(pair[0])
		pair[0].set_goal(pair[1])
		if pair[0]==f.primary_armor: f.tank_goal=pair[1]
		return
	var entry=waiting.pop_front()
	var out=outward()
	var side=out.cross(Vector3.UP)
	if entry.has("vehicle"):
		var v=f.spawn_vehicle(f.headquarters.position,1,Color.WHITE,entry.vehicle)
		put_vehicle(v)
		var park=f.headquarters.to_global(Vector3(0,0,CLEAR+12))
		for offset in [5,13,21,-3,29]:
			var p=park+side*offset
			if f.vehicles.any(func(o): return o!=v and (o.hull.position.distance_to(p)<6.5 or o.goal.distance_to(p)<6.5)): continue
			park=p
			break
		v.set_goal(f.drive_grid.world(f.drive_grid.closest_free(park)))
		return
	f.spawn(entry.role,f.headquarters_ramp(),entry.count,false,entry.role=="MG")
	var s=f.squads.back()
	s.origin=0
	var goal=f.headquarters_ramp()+out*3
	for offset in [-5,5,-9,9,-13,13,0]:
		var p=f.headquarters_ramp()+side*offset+out*2
		if f.squads.any(func(t): return t!=s and t.hp>0 and t.goal.distance_to(p)<3.5): continue
		goal=p
		break
	put_team(s,0)
	s.goal=f.roads.world(f.roads.free_cell(goal))
	f.spread_team(s)

func cancel():
	# Beim Abheben geht kein bezahlter Trupp verloren.
	for entry in waiting: f.battle.deposit(entry.cost)
	waiting.clear()
	for s in f.squads:
		if s.has("unload"): land_team(s)
	for pair in parked:
		pair[0].held=false
		pair[0].hull.show()
		pair[0].unload=CLEAR+3
	parked.clear()

func jets(ship,dt):
	jet_clock-=dt
	if jet_clock>0 or not ship.visible: return
	jet_clock=.045
	for x in [-4.4*G,4.4*G]:
		for z in [-19.0*G,2.0*G]:
			var p=ship.to_global(Vector3(x,1.2,z))
			f.wucht.puff(p,Vector3.DOWN*9,Color(.55,.93,1,.8),.16,.8,.35,1)
			if ship.position.y<16:
				var ray=Vector3.RIGHT.rotated(Vector3.UP,f.rng.randf()*TAU)
				f.wucht.puff(Vector3(p.x,.3,p.z)+ray,ray*f.rng.randf_range(4,10)+Vector3.UP*.6,f.wucht.DUST,f.rng.randf_range(1,2.2),.8,3.2,1.6)
