extends SceneTree
# Werkzeug: rendert Ansichten nach user://bild_<name>.png
# Aufruf: -s bild.gd -- name=x wetter=Regen zeit=8 ort=5,0 weite=40 hoehe=.6 dreh=0 alles=1

var arg={"name":"bild","wetter":"Klar","zeit":"5","ort":"5,0","weite":"44","hoehe":".62","dreh":"0","alles":"1","ui":"0","seed":"3"}

func _initialize():
	for a in OS.get_cmdline_user_args(): arg[a.get_slice("=",0)]=a.get_slice("=",1)
	call_deferred("run")

func run():
	root.size=Vector2i(int(arg.get("breit","1280")),int(arg.get("hoch","720")))
	set_meta("volk",arg.get("volk","dominat"))
	set_meta("fraktion",arg.get("fraktion","union"))
	set_meta("karte",int(arg.get("karte","0")))
	set_meta("wurf",int(arg.get("wurf","0")))
	if arg.has("groesse"): set_meta("groesse",int(arg.groesse))
	set_meta("welt",int(arg.get("welt","0")))
	if arg.has("planet"): set_meta("planet",arg.planet)
	if arg.has("auftrag"): set_meta("auftrag",arg.auftrag)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	await process_frame
	if f.cinema!=null and arg.has("salve"): f.cinema.finish()
	f.set_process(false)
	f.rng.seed=int(arg.seed)
	f.weather.change(arg.wetter,true)
	f.weather.now=f.weather.goal.duplicate()
	f.weather.paint()
	f.reveal_map=arg.alles=="1"
	f.hud.visible=arg.ui=="1"
	var at=arg.ort.split(",")
	f.focus=Vector3(float(at[0]),1,float(at[1]))
	f.distance=float(arg.weite)
	f.elevation=float(arg.hoehe)
	f.yaw=float(arg.dreh)
	f.enemy_deployed=true
	if arg.get("lenken","0")=="1":
		# Blick beim Selbststeuern: ein Panzer fährt am gewünschten Ort los.
		var v=f.vehicles.filter(func(o): return o.owner==1 and o.kind=="panzer")[0]
		v.hull.position=f.drive_grid.world(f.drive_grid.closest_free(Vector3(f.focus.x,0,f.focus.z)))
		v.hull.rotation.y=-PI/2+f.yaw
		f.select_vehicle(v)
		f.pilot.toggle()
		f.pilot.fire=true
		f.pilot.throttle=1
		f.pilot.aim=v.hull.position+f.pilot.forward()*30
		f.yaw=v.hull.rotation.y
	if arg.has("graben"):
		# Ein Graben mit Knick am gewünschten Ort, ein Trupp geht hinein.
		var c=Vector3(f.focus.x,0,f.focus.z)
		var path=PackedVector3Array([c+Vector3(-7.2,0,-2),c+Vector3(-4.8,0,-2),c+Vector3(-2.4,0,-2),c+Vector3(0,0,-2)])
		for i in 3: path.append(path[-1]+Vector3(2.0,0,1.33))
		f.build(path,true)
		if arg.graben=="2": f.debris.walls(c+Vector3(-3.6,0,-1.4),200)
		var team=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
		var line=f.lines.size()-1
		for i in team.ids.size():
			var t=(i+.5)/team.ids.size()
			team.posts[i]={"goal":f.post(line,t),"idx":line,"anchor":t}
			team.members[i]=team.posts[i].goal
		team.pos=c
		team.goal=c
	if arg.has("brut"):
		# Eier um die Brutmutter: 1 Eier und Säure, 2 sie ist tot, 3 eine Spore ist zerstört
		var hive=f.front.hive
		for i in 6: hive.lay(f.front.plant.position+Vector3.RIGHT.rotated(Vector3.UP,1.9+i*.5)*(11+i%2*3))
		if arg.brut=="2": f.sandbox.damage(f.front.plant.position,99999,1)
		if arg.brut=="3": f.sandbox.damage(hive.spores[1].p,99999,1)
		for i in int(float(arg.get("warten","1"))*30):
			hive.tick(1/30.0)
			f.wucht.advance(1/30.0)
			f.debris.tick(1/30.0)
			if i%6==0: await process_frame
	if arg.has("konvoi"):
		# Ein Konvoi ist seit so vielen Sekunden unterwegs, die Kamera folgt dem letzten Laster.
		var job=f.front.job
		job.next=0
		for i in int(float(arg.konvoi)*10):
			f.battle.time+=.1
			job.tick(.1)
			for v in f.vehicles:
				if v.has_meta("konvoi"): v.drive(.1)
		f.focus=job.rolling().back().v.hull.position+Vector3.UP
	if arg.has("kopfgeld"): f.focus=f.front.job.boss.pos+Vector3.UP
	if arg.has("salve"):
		# Ein Orbitalgeschütz feuert: 1 kurz nach dem Abschuss, 2 kurz vor dem Einschlag, 3 kurz danach
		var job=f.front.job
		if arg.salve=="1": f.focus=job.spots[0].p+Vector3.UP*3
		else:
			var crew=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
			for i in crew.members.size(): crew.members[i]=Vector3(f.focus.x+(i%4)*1.6,0,f.focus.z+(i/4)*1.6)
			crew.pos=crew.members[0]
			crew.goal=crew.pos
			crew.erase("unload")
		job.shoot(job.spots[0])
		for shell in job.shells:
			if arg.salve!="1": f.focus=shell.p+Vector3.UP
			shell.t={"1":6.0,"2":3.4,"3":.01}[arg.salve]
		job.cannon(.02)
		for i in int(float(arg.get("warten","0.15"))*30):
			f.wucht.advance(1/30.0)
			f.debris.tick(1/30.0)
	if arg.has("haus"):
		# Nächstes Haus: 1 Trupp geht hinein, 2 Wand angeschlagen und getroffen, 3 Rückwand weg, 4 oben drauf
		var near=f.buildings.duplicate()
		near.sort_custom(func(a,b): return a.center.distance_to(f.focus)<b.center.distance_to(f.focus))
		var house=near[0]
		f.focus=house.center+Vector3.UP
		var team=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
		if arg.haus in ["1","4"]:
			for i in team.ids.size():
				var q=house.floor.to_global(Vector3(-3.5+(i%4)*1.0,2.65,-2.7+floori(i/4.0)) if arg.haus=="4" else Vector3(-3.6+(i%4)*.9,0,1.0+floori(i/4.0)))
				team.members[i]=q
				team.posts[i]={"goal":q,"idx":-1,"anchor":.5}
				if arg.haus=="4":
					team.posts[i].upper=house.id
					f.groups.people[team.ids[i]].level=house.id
			team.pos=team.members[0]
			team.goal=team.pos
		if arg.haus=="2":
			for k in [2,1]:
				var line=f.lines[house.edges[k]]
				f.debris.walls(line.pieces[0].position,80 if k==2 else 150,line)
		if arg.haus=="3":
			for k in [0,1]:
				var line=f.lines[house.edges[k]]
				for piece in line.pieces.slice(0,3): f.debris.walls(piece.position,200,line)
		for i in int(float(arg.get("warten","1.5"))*30):
			f.wucht.advance(1/30.0)
			f.debris.tick(1/30.0)
			f.houses.tick(1/30.0,null)
	if arg.has("rammen"):
		# Ein Panzer fährt von Hand gesteuert so viele Sekunden gegen das nächste Haus.
		var near=f.buildings.duplicate()
		near.sort_custom(func(a,b): return a.center.distance_to(f.focus)<b.center.distance_to(f.focus))
		var house=near[0]
		for s in f.squads: if s.enemy: s.hp=0
		for o in f.vehicles: if o.owner<0: o.hp=0
		var v=f.vehicles.filter(func(o): return o.owner==1 and o.kind=="panzer")[0]
		var way=house.floor.global_basis.z.normalized().rotated(Vector3.UP,float(arg.get("winkel","0")))
		v.hull.position=Vector3(house.center.x,0,house.center.z)+way*13
		v.hull.rotation.y=atan2(way.x,way.z)
		f.select_vehicle(v)
		f.pilot.toggle()
		f.pilot.aim=house.center
		for i in int(float(arg.rammen)*30):
			f.pilot.throttle=1
			v.drive(1/30.0)
			f.wucht.advance(1/30.0)
			f.debris.tick(1/30.0)
			f.houses.tick(1/30.0,null)
			if i%15==0: print("RAMM ",i/30.0," ",v.hull.position.distance_to(house.center)," v ",v.velocity," steht ",v.stalled)
		f.focus=house.center+Vector3.UP
		f.pilot.leave()
	if arg.has("treffer"):
		# So viele Panzergranaten auf die Hausecke, die zur Kamera zeigt, "neben" Meter davor.
		var near=f.buildings.duplicate()
		near.sort_custom(func(a,b): return a.center.distance_to(f.focus)<b.center.distance_to(f.focus))
		var spot=near[0].floor.to_global(Vector3(3.4,1,3.6+float(arg.get("neben",".3"))))
		var gun=f.vehicles.filter(func(o): return o.owner==1 and o.kind=="panzer")[0]
		for k in int(arg.treffer):
			gun.resolve_ground(spot)
			for i in int(float(arg.get("warten","2"))*30):
				f.wucht.advance(1/30.0)
				f.debris.tick(1/30.0)
				f.houses.tick(1/30.0,null)
		f.focus=spot
	for i in int(float(arg.zeit)*20): f.fight(.05)
	if arg.has("echt"):
		# So viele Bilder läuft das Spiel ganz normal, mit Umrissen und Marken.
		f.set_process(true)
		for i in int(arg.echt): await process_frame
		f.set_process(false)
	if f.pilot.active():
		f.pilot.aim=f.pilot.place()+f.pilot.forward()*30
		f.pilot.look(arg.get("visier","0")=="1")
		f.pilot.follow()
	if arg.has("sprengen"):
		# Die Fabrik fällt, das Bild entsteht so viele Sekunden danach.
		f.front.shell.queue_free()
		f.front.shell=null
		f.sandbox.damage(f.front.plant.position,float(arg.get("schaden","5000")),1)
		for i in int(float(arg.sprengen)*30):
			f.wucht.advance(1/30.0)
			f.debris.tick(1/30.0)
			await create_timer(1/30.0).timeout
	var mark=null
	if arg.has("deckung"):
		# Vorschau der Deckungsplätze: "haus" an der Hauswand, sonst am nächsten Ding dieser Art.
		var p
		if arg.deckung=="haus":
			var near=f.buildings.duplicate()
			near.sort_custom(func(a,b): return a.center.distance_to(f.focus)<b.center.distance_to(f.focus))
			p=near[0].floor.to_global(Vector3(2.4,0,4.2))
			if arg.get("kaputt","0")=="1":
				var line=f.lines[near[0].edges[3]]
				for piece in line.pieces: f.debris.walls(piece.position,300,line)
		else:
			var near=f.sandbox.props.filter(func(o): return o.solid and o.kind==arg.deckung)
			near.sort_custom(func(a,b): return a.position.distance_to(f.focus)<b.position.distance_to(f.focus))
			p=near[0].position+Vector3(.3,0,.9)
		f.groups.choose(f.squads.filter(func(s): return not s.enemy and s.ids.size()==8)[0].ids)
		f.ensure_markers(8)
		mark=p
		f.focus=p+Vector3.UP*.5
	if arg.has("schiff"): f.cockpit.inspect_ship=true
	for s in f.squads: if s.hp>0: f.formation(s)
	f.update_camera()
	f.refresh()
	f.weather.rain_mat.set_shader_parameter("center",Vector3(f.focus.x,0,f.focus.z))
	for i in 4: await process_frame
	if arg.has("plakat"):
		# Titelbild fürs Menü: eigener Panzer mit Trupp vor der Kamera, ohne Umrisse und Marken.
		f.set_process(false)
		f.hud.visible=false
		f.groups.choose([])
		var back=Vector3(f.cam.global_basis.z.x,0,f.cam.global_basis.z.z).normalized()
		var right=f.cam.global_basis.x
		var tank=f.vehicles.filter(func(o): return o.owner==1 and o.kind=="panzer")[0]
		tank.hull.position=Vector3(f.focus.x,0,f.focus.z)+back*9-right*1.6
		tank.hull.rotation.y=atan2(back.x,back.z)-.35
		var team=f.squads.filter(func(s): return not s.enemy and s.ids.size()==8)[0]
		for i in 8: team.members[i]=Vector3(f.focus.x,0,f.focus.z)+back*(12-(i%4)*2.6)+right*(2.6+floori(i/4.0)*1.5+(i%3)*.35)
		team.pos=team.members[0]
		team.yaw=atan2(back.x,back.z)
		for s in f.squads: if s.hp>0: f.formation(s)
		for node in f.find_children("*","GeometryInstance3D",true,false):
			if node.material_overlay!=null: node.material_overlay=null
			if node.material_override!=null and node.material_override.next_pass!=null: node.material_override.next_pass=null
		f.cam.position.y=5.5
		f.cam.look_at(f.focus+Vector3.UP*2.5)
		for i in 3: await process_frame
	if mark!=null:
		f.set_process(false)
		var Search=preload("res://stellungssuche.gd")
		var spots=Search.plan(f,mark)
		for j in spots.size():
			f.preview[j].position=spots[j].goal+Vector3.UP*.1
			f.preview[j].rotation.y=Search.facing(f,spots[j],mark)
			f.ducken.show_ghost(f.preview[j],spots[j])
			f.preview[j].show()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://bild_%s.png"%arg.name)
	quit()
