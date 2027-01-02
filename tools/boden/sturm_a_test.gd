extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var a=f.sectors[0]
	var tank=f.primary_armor
	var guards=f.squads.filter(func(s): return s.get("station",null)==a.pos)
	var patrol=guards[2]
	var start=patrol.members[0]
	var prev=start
	var path=0.0
	var waves=0
	# -- --fps60 runs the same 150 seconds with one simulation step per 60 Hz frame.
	var scale=3 if "--fps60" in OS.get_cmdline_user_args() else 1
	var launch=800*scale
	var next=launch
	var combat=[]
	var stops={}
	var cargo=f.stockroom.stock(f.headquarters)
	var durations=[]
	var houses={}
	var peak=0
	var post=0
	var capture=-1.0
	f.focus=a.pos
	f.distance=64
	f.reveal_map=true
	print("START ",root.size," ",a.pos," ",f.supplies," ",RenderingServer.get_video_adapter_name())
	var tick=Time.get_ticks_usec()
	for frame in 3000*scale:
		if waves<5 and frame>=next:
			next=frame+20*scale
			var before=f.squads.size()
			f.call_platoon()
			if f.squads.size()>before:
				waves+=1
				print("WAVE ",waves," t=",frame*.05/scale," stock=",f.supplies)
				var carriers=f.groups.chosen.filter(func(id): return f.groups.people[id].pos.distance_to(f.headquarters.position)<=10)
				for key in cargo:
					f.stockroom.item=key
					var packs=ceili(float(cargo[key])/(6-waves)/(30 if key in ["ammo","mg"] else 1))
					for k in packs:
						var man=f.groups.people[carriers[k%carriers.size()]]
						f.stockroom.transfer(cargo,man.inventory)
				print("cargo ",cargo)
				for i in range(before,f.squads.size()):
					f.send(f.squads[i],a.pos+Vector3((waves-3)*3,0,[-3,2,9,6][i-before]))
		if frame==launch:
			for s in f.squads.slice(0,5):
				if s.enemy or s.hp<=0 or f.is_vehicle_rider(s) or s==tank.personnel: continue
				f.send(s,a.pos+Vector3(-3,0,-3+f.squads.find(s)%6))
			tank.set_goal(a.pos+Vector3(-15,0,12))
		f._process(.05/scale)
		if a.owner==1 and capture<0: capture=f.battle.time
		if frame%(20*scale)==0:
			var inside=0
			var near=0
			var positions=[]
			for s in guards:
				if s.hp<=0: continue
				positions.append(s.members[0].snapped(Vector3.ONE))
				for i in s.ids.size():
					var p=s.members[i]
					for h in f.buildings:
						if not h.floor.visible: continue
						var q=h.floor.to_local(p).abs()
						if q.x<4 and q.z<2.8:
							houses[h.center]=true
							inside+=1
							break
					for line in f.lines:
						if line.broken or line.get("house",false): continue
						if line.curve.get_closest_point(p).distance_to(p)<1.6:
							near+=1
							break
			peak=maxi(peak,inside)
			post=maxi(post,near)
			if patrol.hp>0:
				if frame<launch and patrol.members[0].distance_to(patrol.goal)<3: stops[patrol.goal]=true
				path+=prev.distance_to(patrol.members[0])
				prev=patrol.members[0]
			if frame%(200*scale)==0:
				var blue=0
				var red=0
				var local=0
				var crowded=0
				var local_points=[]
				for s in f.squads:
					if s.hp<=0: continue
					if s.enemy: red+=s.ids.size()
					else:
						blue+=s.ids.size()
						for i in s.ids.size():
							if s.members[i].distance_to(a.pos)<a.radius:
								local+=1
								var at=s.members[i]
								if local_points.any(func(q): return q.distance_squared_to(at)<1.0): crowded+=1
								local_points.append(at)
				print("t=",frame*.05/scale," B/R ",blue,"/",red," B@A ",local," under1m ",crowded," tank ",tank.hp," dist ",int(tank.hull.position.distance_to(a.pos))," A ",a.owner," ",a.progress," homes ",inside," walls ",near," patrol ",int(path)," teams ",positions," fps ",Engine.get_frames_per_second())
			if scale==1 and frame in [700,1200,1500,2000]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("user://sturm%d.png"%(frame/scale))
		await process_frame
		var now=Time.get_ticks_usec()
		if now-tick>30000: print("slow ",frame," ms=",(now-tick)*.001," rev=",f.roads.revision)
		if frame>20 and (scale!=1 or frame not in [700,1200,1500,2000]): durations.append((now-tick)*.001)
		if frame>=launch and frame<launch+800*scale and (scale!=1 or frame not in [1200,1500]): combat.append((now-tick)*.001)
		tick=now
	var window=0.0
	var slowest=0.0
	for i in combat.size():
		window+=combat[i]
		if i>=60: window-=combat[i-60]
		slowest=maxf(slowest,window)
	print("COMBAT slowest 60 frames FPS ",60000.0/slowest)
	combat.sort()
	print("COMBAT under budget % ",100.0*combat.filter(func(ms): return ms<=1000.0/60).size()/combat.size()," p99ms ",combat[int(combat.size()*.99)]," worstms ",combat.back())
	print("COMBAT avgFPS=",1000*combat.size()/combat.reduce(func(x,y): return x+y)," p95ms=",combat[int(combat.size()*.95)]," stops=",stops)
	window=0.0
	slowest=0.0
	for i in durations.size():
		window+=durations[i]
		if i>=60: window-=durations[i-60]
		slowest=maxf(slowest,window)
	print("ALL slowest 60 frames FPS ",60000.0/slowest)
	durations.sort()
	print("END waves=",waves," homes=",houses.size()," peak=",peak," walls=",post," patrol=",path," capture=",capture," final=",a.owner," avgFPS=",1000*durations.size()/durations.reduce(func(x,y): return x+y)," p95ms=",durations[int(durations.size()*.95)])
	quit()
