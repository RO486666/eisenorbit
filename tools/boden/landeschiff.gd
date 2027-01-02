extends RefCounted
## Das große Landeschiff (Fregatte aus dem Hauptspiel): Laderampe und das Ausladen von Trupps und Fahrzeugen.
## Lokale Richtung der Rampe ist +Z.

const DECK=1.3
const DOOR=9.0
const RAMP_END=15.2
const CLEAR=16.6
const WALK=2.7
const ROLL=2.3
var f
var waiting=[]
var jet_clock=0.0

const SCALE=3.2
const BACK=-25.6

func enlarge():
	# Die Fregatte aus dem Hauptspiel, groß genug für Panzer. Ihr Bug zeigt zur Rampe.
	var source=preload("res://union_frigate.res")
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(source,0,Transform3D(Basis(Vector3.UP,PI).scaled(Vector3.ONE*SCALE),Vector3(0,-.55,-8.2)))
	tool.set_material(source.surface_get_material(0))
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
		kit.box(Vector3(side*3.9,3.3,8.2),Vector3(.1,1.5,1.3),kit.BLUE)
		kit.box(Vector3(side*2.9,3.1,8.2),Vector3(.1,3.5,1.9),d)
		for z in [-22.5,-13.0,4.0]:
			var x=side*(4.3 if z>0 else 3.9 if z<-20 else 1.5)
			kit.tube(Vector3(x,1.0,z),.3,1.9,e)
			kit.tube(Vector3(x,.75,z),.2,1.4,w)
			kit.box(Vector3(x,.16,z),Vector3(1.9,.3,2.1),d)
			kit.box(Vector3(x+side*.35,1.2,z),Vector3(.3,1.9,.45),w,Vector3(0,0,side*.4))
	kit.box(Vector3(0,5.0,8.2),Vector3(7.75,.55,2.1),w)
	kit.box(Vector3(0,5.3,8.0),Vector3(4.6,.25,1.8),kit.BLUE)
	kit.box(Vector3(0,DECK-.14,8.1),Vector3(6.0,.28,2.0),e)
	kit.box(Vector3(0,3.1,7.25),Vector3(5.9,3.6,.1),Color("10202c"))
	return kit.finish()

func lights(kit):
	kit.begin()
	var c=Color("aef3ff")
	for side in [-1,1]:
		kit.box(Vector3(side*2.98,3.15,9.28),Vector3(.13,3.3,.06),c)
		kit.box(Vector3(side*3.45,4.45,9.28),Vector3(.5,.2,.08),Color("fff3cf"))
		# Kleiner werdende Lichtrahmen lassen den Laderaum tief wirken.
		for j in 3: kit.box(Vector3(side*(2.45-j*.55),2.95-j*.06,7.32),Vector3(.07,2.5-j*.62,.03),Color("3f8fa8").darkened(j*.22))
	for j in 3: kit.box(Vector3(0,4.2-j*.37,7.32),Vector3(4.95-j*1.1,.07,.03),Color("3f8fa8").darkened(j*.22))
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
	var length=Vector2(RAMP_END-DOOR,DECK).length()
	var tilt=Vector3(atan2(DECK,RAMP_END-DOOR),0,0)
	var mid=Vector3(0,DECK*.5-.12,(DOOR+RAMP_END)*.5)
	kit.box(mid,Vector3(5.7,.2,length),kit.EDGE,tilt)
	for side in [-1,1]:
		kit.box(mid+Vector3(side*2.75,.16,0),Vector3(.24,.2,length),kit.BLUE,tilt)
		kit.tube(Vector3(side*3.05,2.5,10.9),.09,4.0,kit.WHITE,Vector3(1.05,0,0))
	for i in 13:
		var t=(i+.5)/13.0
		kit.box(Vector3(0,lerpf(DECK,0,t)+.02,lerpf(DOOR,RAMP_END,t)),Vector3(5.1,.05,.1),kit.DARK,tilt)
	return kit.finish()

func ramp_lights(kit):
	kit.begin()
	for i in 6:
		var t=(i+.5)/6.0
		for side in [-1,1]: kit.box(Vector3(side*2.5,lerpf(DECK,0,t)+.07,lerpf(DOOR,RAMP_END,t)),Vector3(.16,.05,.4),Color("aef3ff"))
	return unlit(kit)

func build(field):
	f=field
	var ship=f.body(enlarge())
	f.add_child(ship)
	ship.add_child(f.body(lights(f.kit)))
	ship.add_child(f.body(gate(f.kit)))
	var slope=f.body(ramp(f.kit))
	slope.add_child(f.body(ramp_lights(f.kit)))
	slope.name="Rampe"
	ship.add_child(slope)
	ship.position=Vector3(-118,0,-14)
	var out=Vector3(.35,0,.94).normalized()
	ship.rotation.y=atan2(out.x,out.z)
	return ship

func height(z):
	if z<=DOOR: return DECK
	return lerpf(DECK,0,clampf((z-DOOR)/(RAMP_END-DOOR),0,1))

func world(x,z): return f.headquarters.to_global(Vector3(x,height(z),z))

func outward(): return f.headquarters.basis.z

func active():
	return not waiting.is_empty() or f.squads.any(func(s): return s.has("unload") and s.hp>0) or f.vehicles.any(func(v): return v.unload!=null)

func put_team(s,row):
	# Der Trupp steht im Laderaum und läuft in Reihen die Rampe hinunter.
	s.unload=[]
	for i in s.ids.size():
		var spot=Vector2((i%4-1.5)*1.15,5.5-row*2.9-floorf(i/4.0)*1.3)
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

func step_vehicle(v,dt):
	var blocked=f.vehicles.any(func(o): return o!=v and o.hp>0 and o.unload==null and o.hull.position.distance_to(f.headquarters.to_global(Vector3(0,0,CLEAR+2)))<6.2)
	v.velocity=move_toward(v.velocity,0.0 if blocked and v.unload>4 else ROLL,dt*1.4)
	v.unload+=v.velocity*dt
	place_vehicle(v)
	if v.unload>=CLEAR+2.2 or not f.docked():
		v.unload=null
		v.hull.position=f.headquarters.to_global(Vector3(0,0,CLEAR+2.2))
		v.hull.position.y=0
		v.hull.rotation=Vector3(0,f.headquarters.rotation.y+PI,0)
		if v==f.primary_armor: f.tank_goal=v.goal

func request(entry):
	# Auftrag annehmen und bezahlen, dann der Reihe nach ausladen.
	if f.paused: return
	if not f.docked(): return f.tell("Landeschiff ist im Orbit")
	if waiting.size()>=6: return f.tell("Laderampe ist ausgelastet")
	if not f.battle.spend(entry.cost): return f.tell("Zu wenig Nachschub")
	waiting.append(entry)
	f.tell(entry.name+" angefordert")

func tick(dt):
	if waiting.is_empty() or not f.docked(): return
	var deep=f.squads.any(func(s): return s.hp>0 and s.has("unload") and s.unload.any(func(q): return q.y<7.0))
	deep=deep or f.vehicles.any(func(v): return v.unload!=null and v.unload<10.5)
	if deep: return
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

func jets(ship,dt):
	jet_clock-=dt
	if jet_clock>0 or not ship.visible: return
	jet_clock=.045
	for x in [-4.4,4.4]:
		for z in [-19.0,2.0]:
			var p=ship.to_global(Vector3(x,1.2,z))
			f.wucht.puff(p,Vector3.DOWN*9,Color(.55,.93,1,.8),.16,.8,.35,1)
			if ship.position.y<16:
				var ray=Vector3.RIGHT.rotated(Vector3.UP,f.rng.randf()*TAU)
				f.wucht.puff(Vector3(p.x,.3,p.z)+ray,ray*f.rng.randf_range(4,10)+Vector3.UP*.6,f.wucht.DUST,f.rng.randf_range(1,2.2),.8,3.2,1.6)
