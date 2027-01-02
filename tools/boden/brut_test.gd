extends SceneTree
## Die Mutanten: Sporen statt Flaggen, keine Fabrik, kein Schild, Eier, Brutmutter, Meuten ohne Patrouille.

func _initialize():
	call_deferred("run")

func begin(order="angriff"):
	set_meta("volk","schwarm")
	set_meta("auftrag",order)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	if f.cinema!=null: f.cinema.finish()
	if not f.enemy_deployed: f.toggle_enemies()
	return f

func put(team,p):
	for i in team.members.size(): team.members[i]=p+Vector3(i%4,0,i/4)
	team.pos=p
	team.goal=p
	team.posts.clear()
	team.erase("unload")

func wipe(f):
	for s in f.squads.duplicate():
		if s.enemy and s.hp>0: f.front.hive.remove(s)
	f.front.hive.eggs.clear()
	for v in f.vehicles: if v.owner<0: v.hp=0

func run():
	var f=await begin("sabotage")
	var hive=f.front.hive
	assert(hive!=null and f.front.job==null,"Gegen Mutanten gibt es keine Sabotage")
	assert(hive.spores.size()==4 and f.front.flags.poles.is_empty() and not f.front.sealed())
	assert(f.sandbox.props.filter(func(o): return o.kind in ["fuel","container","silo","bunker"] and o.position.distance_to(f.front.factory)<30).is_empty())
	assert(not f.guns.emplacements.any(func(g): return g.side<0))
	assert(f.vehicles.filter(func(v): return v.owner<0).all(func(v): return v.beast))
	# Die Meuten lauern still, sie laufen keine Runden.
	var packs=f.squads.filter(func(s): return s.enemy)
	var places=packs.map(func(s): return s.pos)
	for i in 200:
		f.front.defense.tick(f,.1)
		f.battle.time+=.1
	for i in packs.size(): assert(packs[i].goal.distance_to(places[i])<1.5,"Keine Patrouille")
	# Riecht eine etwas, kommt die ganze Umgebung.
	var spot=hive.spores[1].p
	var near=packs.filter(func(s): return s.pos.distance_to(spot)<25)
	assert(near.size()>3)
	var own=f.squads.filter(func(s): return not s.enemy and s.title=="Schützen")[0]
	put(own,spot+Vector3(-34,0,0))
	for s in near: f.front.volk.mind(s)
	hive.wake()
	assert(near.all(func(s): return s.has("hunting")))
	# Jetzt ohne Gegner: Die eigenen Leute brennen die Spore von selbst aus.
	wipe(f)
	put(own,spot+Vector3(-9,0,0))
	hive.next_wave=999
	hive.next_egg=999
	for s in hive.spores: s.egg=999
	var before=hive.spores[1].prop.hp
	for i in 60: f.fight(.05)
	assert(hive.spores[1].prop.hp<before,"Gewehre schaden der Spore")
	assert(not f.barrage.firing(own),"Das ist kein Befehl zum Dauerfeuer")
	f.sandbox.damage(spot,9999,1)
	assert(not hive.spores[1].prop.solid and hive.alive().size()==3)
	f.capture(.1)
	assert(f.held==1)
	for i in 120: hive.wither(.1)
	assert(hive.spores[1].reach==0,"Der Befall weicht")
	# Sporen heilen die Mutter, ohne Sporen heilt nichts mehr.
	f.front.plant.hp=3000.0
	hive.next_wave=999
	hive.tick(1.0)
	assert(is_equal_approx(f.front.plant.hp,3012.0))
	# Eier: zerschossen ist Ruhe, sonst schlüpft eine Meute.
	hive.lay(f.front.factory+Vector3(-14,0,6))
	hive.lay(f.front.factory+Vector3(-14,0,-6))
	assert(hive.eggs.size()==2 and hive.eggs[0].team.ids.size()==1)
	f.groups.hurt(hive.eggs[0].team,0,500)
	hive.brood(.1)
	assert(hive.eggs.size()==1)
	hive.eggs[0].at=0
	hive.brood(.1)
	assert(hive.eggs.is_empty() and hive.count()>3)
	wipe(f)
	# Säure warnt erst, dann trifft sie. Wer wegläuft, lebt.
	put(own,f.front.factory+Vector3(-32,0,0))
	var men=own.ids.size()
	hive.next_spit=0
	hive.spit(.1)
	assert(hive.spits.size()==1)
	put(own,f.front.factory+Vector3(-32,0,40))
	for i in 30: hive.acid(.1)
	assert(hive.spits.is_empty() and own.ids.size()==men)
	hive.next_spit=0
	put(own,f.front.factory+Vector3(-32,0,0))
	hive.spit(.1)
	for i in 30: hive.acid(.1)
	assert(own.ids.size()<men)
	# Die Welle sucht sich Beute und kommt nicht zum Stehen.
	hive.next_wave=0
	hive.storm(.1)
	var wave=f.squads.filter(func(s): return s.enemy and s.hp>0 and s.has("wave"))
	assert(wave.size()>=2)
	# Halten zählt hier nicht, nur ihr Tod.
	wipe(f)
	put(own,f.front.factory+Vector3(-9,0,0))
	for i in 20: f.front.goal_tick(f,1)
	assert(not f.front.finished)
	hive.lay(f.front.factory+Vector3(-14,0,6))
	f.sandbox.damage(f.front.plant.position,1300,1)
	assert(f.front.wounds==1 and hive.eggs.size()>=2)
	f.sandbox.damage(f.front.plant.position,9999,1)
	assert(hive.dead and not f.squads.any(func(s): return s.enemy and s.hp>0))
	f.front.goal_tick(f,.1)
	assert(f.front.finished)
	f.queue_free()
	await process_frame
	print("BRUT OK")
	quit()
