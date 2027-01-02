extends SceneTree
## Sabotage, Rettung, Bergung und Welten ohne Luft: Aufbau, Ablauf, Sieg und Niederlage.

func _initialize(): call_deferred("run")

func begin(order,planet,wurf):
	set_meta("auftrag",order)
	set_meta("planet",planet)
	set_meta("wurf",wurf)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	if f.cinema!=null: f.cinema.finish()
	if not f.enemy_deployed: f.toggle_enemies()
	return f

func clear(f,p,r):
	for s in f.squads: if s.enemy and s.pos.distance_to(p)<r: s.hp=0
	for v in f.vehicles: if v.owner<0 and v.hull.position.distance_to(p)<r: v.hp=0

func move(team,p):
	team.pos=p
	team.goal=p
	for i in team.members.size(): team.members[i]=p+Vector3(i*.3,0,0)

func close(f):
	f.queue_free()
	await process_frame

func run():
	# Alle Aufträge finden auf jeder Art von Karte ihren Platz.
	var f=await begin("sabotage","terra",0)
	var job=f.front.job
	assert(job!=null and job.spots.size()==3 and "0/3" in f.front.goal_text(f))
	for s in job.spots: assert(not f.front.on_road(s.p,4) and job.marks().has(s.p))
	# Die Geschütze feuern auf Ansammlungen: Wer aus dem Kreis läuft, lebt, wer stehen bleibt, fällt.
	var crew=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	move(crew,Vector3(-20,0,20))
	crew.erase("unload")
	job.shoot(job.spots[0])
	assert(job.shells.size()==1 and job.shells[0].p.distance_to(crew.pos)<6)
	move(crew,Vector3(-20,0,50))
	for i in 130: job.cannon(.05)
	assert(job.shells.is_empty() and crew.ids.size()==8)
	move(crew,Vector3(-20,0,20))
	job.shoot(job.spots[1])
	for i in 130: job.cannon(.05)
	assert(crew.ids.size()<4,"Der Einschlag muss wehtun")
	move(crew,job.spots[2].p+Vector3(5,0,0))
	assert(job.crowd()==null or job.crowd().distance_to(job.spots[2].p)>=20,"Nah am Geschütz ist man sicher")
	f.spawn("Schützen",f.headquarters_ramp(),8,false,false)
	f.squads.erase(crew)
	# Ein Geschütz fällt durch Beschuss, eines durch eine gelegte Ladung.
	f.sandbox.damage(job.spots[0].p,9999,1)
	f.front.goal_tick(f,.1)
	assert(job.spots[0].done and "1/3" in f.front.goal_text(f))
	var team=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	move(team,job.spots[1].p+Vector3(4,0,0))
	f.front.goal_tick(f,1)
	assert(job.spots[1].charge==0,"Gegner in der Nähe stören beim Sprengen")
	clear(f,job.spots[1].p,40)
	for i in 13: f.front.goal_tick(f,1)
	assert(job.spots[1].done and not f.front.finished)
	f.sandbox.damage(job.spots[2].p,9999,1)
	f.front.goal_tick(f,.1)
	assert(f.front.finished and f.company.report.sieg)
	await close(f)

	f=await begin("rettung","mars",7)
	job=f.front.job
	var camp=job.spots[0].p
	team=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	clear(f,camp,40)
	move(team,camp+Vector3(3,0,0))
	for i in 4: f.front.goal_tick(f,1)
	assert(job.freed and job.alive().size()==8)
	var ramp=f.headquarters_ramp()
	var groups=f.squads.filter(func(s): return not s.ids.is_empty() and f.groups.people[s.ids[0]].get("captive",false))
	assert(groups.size()==2)
	move(groups[0],ramp+Vector3(3,0,0))
	f.front.goal_tick(f,.1)
	assert(job.home==4 and not f.front.finished,"Die anderen leben noch")
	while groups[1].ids.size()>0 and groups[1].hp>0: f.groups.hurt(groups[1],0,500)
	f.front.goal_tick(f,.1)
	assert(f.front.finished and f.company.report.sieg)
	await close(f)

	f=await begin("bergung","ice",9)
	job=f.front.job
	team=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	clear(f,job.box_at,40)
	move(team,job.box_at+Vector3(1,0,0))
	for i in 4: f.front.goal_tick(f,1)
	assert(job.carrier>=0 and job.spots[0].done)
	# Fällt der Träger, bleibt der Flugschreiber liegen und jemand anders nimmt ihn.
	var old=job.carrier
	f.groups.hurt(team,team.ids.find(old),500)
	f.front.goal_tick(f,.1)
	assert(job.carrier==-1)
	move(team,job.box_at)
	clear(f,job.box_at,40)
	for i in 4: f.front.goal_tick(f,1)
	assert(job.carrier>=0 and job.carrier!=old)
	move(team,f.headquarters_ramp())
	f.front.goal_tick(f,.1)
	assert(f.front.finished and f.company.report.sieg)
	await close(f)

	# Ohne Luft: draußen leert sich der Anzug, im Feld füllt er sich, ein zerstörtes Luftwerk nimmt dem Ort die Luft.
	f=await begin("angriff","mond",5)
	var luft=f.front.luft
	assert(luft.on and luft.fields.size()>=5,"Zu wenige Atemfelder")
	assert(luft.inside(f.headquarters_ramp()) and luft.inside(f.front.towns[2]))
	team=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	var away=Vector3(-20,0,95)
	assert(not luft.inside(away))
	move(team,away)
	for i in 40: luft.tick(.5)
	assert(luft.share(team.ids)<.95)
	for id in team.ids: f.groups.people[id].air=.4
	var hp=team.hp
	for i in 4: luft.tick(.5)
	assert(team.hp<hp and luft.inside(team.goal),"Der Trupp muss selbst Luft suchen")
	move(team,f.headquarters_ramp())
	for i in 20: luft.tick(.5)
	assert(luft.share(team.ids)>.3)
	var a=luft.fields[2]
	f.sandbox.damage(a.at,9999,1)
	assert(not luft.works(a) and not luft.inside(a.p))
	luft.tick(.5)
	assert(a.down>=0)
	for s in f.sectors: if s.pos==a.p: s.owner=1
	clear(f,a.p,40)
	f.battle.time+=60
	luft.tick(.5)
	assert(luft.works(a),"An der eigenen Flagge kommt ein neues Luftwerk")
	await close(f)
	f=await begin("angriff","terra",0)
	assert(not f.front.luft.on and f.front.job==null)
	print("MISSIONEN OK")
	quit()
