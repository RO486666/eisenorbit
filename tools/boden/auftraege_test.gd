extends SceneTree
## Konvoi und Kopfgeld: Aufbau auf vielen Karten, Fahrt bis ans Ziel, Sieg und Niederlage.

func _initialize(): call_deferred("run")

func begin(order,planet,wurf,foe="dominat"):
	set_meta("auftrag",order)
	set_meta("planet",planet)
	set_meta("wurf",wurf)
	set_meta("volk",foe)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	if f.cinema!=null: f.cinema.finish()
	if not f.enemy_deployed: f.toggle_enemies()
	return f

func close(f):
	f.queue_free()
	await process_frame

func drive(f,seconds):
	# Nur Zeit, Auftrag und Fahrzeuge laufen.
	for i in int(seconds*10):
		f.battle.time+=.1
		f.front.job.tick(.1)
		if f.front.finished: return
		for v in f.vehicles.duplicate():
			if not v.has_meta("konvoi"): continue
			v.drive_route.erase("retry")
			v.drive(.1)
			if i%10==0: f.front.defense.reposition(f,v)

func run():
	for entry in [["terra",0,"dominat"],["mars",7,"vael"],["ice",9,"union"],["terra",12,"dominat"]]:
		var f=await begin("konvoi",entry[0],entry[1],entry[2])
		var job=f.front.job
		for s in f.squads: if not s.enemy: s.hp=0
		var long=0.0
		for i in job.route.size()-1: long+=job.route[i].distance_to(job.route[i+1])
		assert(long>60 and job.trail().size()>4)
		drive(f,job.FIRST+20)
		assert(job.started==1 and job.rolling().size()==2)
		var t0=f.battle.time
		for i in 30:
			drive(f,10)
			if job.rolling().is_empty(): break
		print(entry," Weg ",int(long)," m, angekommen ",job.gone," nach ",int(f.battle.time-t0)," s")
		assert(job.gone==2,"Der Konvoi muss ohne Gegenwehr ankommen")
		if entry[1]==0:
			drive(f,600)
			assert(f.front.finished and not f.company.report.sieg,"Drei entkommene Laster sind zu viele")
		await close(f)
	var f=await begin("konvoi","terra",3)
	var job=f.front.job
	while job.burnt<4:
		job.launch()
		while not job.column.is_empty():
			job.send()
			job.trucks.back().v.hull.position=Vector3(-60,0,60)
		for t in job.rolling(): t.v.hp=0
		job.tick(.1)
	assert(f.front.finished and f.company.report.sieg)
	await close(f)

	f=await begin("kopfgeld","mars",7,"vael")
	job=f.front.job
	assert(job.boss.hp==job.HEALTH and job.guard.size()==3)
	var first=job.site
	job.leave=0
	job.think=0
	job.tick(.1)
	assert(job.site!=first and job.boss.goal.distance_to(job.site)<22)
	# Wird er bedrängt, flieht er und ruft Hilfe.
	var team=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	team.erase("unload")
	team.pos=job.boss.pos+Vector3(10,0,0)
	for i in team.members.size(): team.members[i]=team.pos+Vector3(i*.4,0,0)
	var at=job.site
	job.command(team.pos)
	assert(job.site!=at and f.squads.any(func(s): return s.has("wave")))
	f.groups.hurt(job.boss,0,100)
	assert(job.boss.hp==job.HEALTH-100 and not f.front.finished)
	f.groups.hurt(job.boss,0,900)
	job.tick(.1)
	assert(f.front.finished and f.company.report.sieg)
	await close(f)
	f=await begin("kopfgeld","terra",0)
	f.front.job.left=.05
	f.front.job.tick(.1)
	assert(f.front.finished and not f.company.report.sieg)
	await close(f)
	f=await begin("konvoi","terra",4,"schwarm")
	assert(f.front.job==null)
	print("AUFTRAEGE OK")
	quit()
