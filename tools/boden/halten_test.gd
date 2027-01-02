extends SceneTree
## Auftrag Verteidigen: B gehört uns, Ruhe zum Eingraben, dann Wellen, Sieg nach Zeit, Niederlage ohne B.

func _initialize():
	call_deferred("run")

func begin():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	if f.cinema!=null: f.cinema.finish()
	if not f.enemy_deployed: f.toggle_enemies()
	return f

func run():
	set_meta("auftrag","halten")
	var f=await begin()
	var stand=f.front.stand
	assert(stand!=null and f.sectors[1].owner==1 and f.sectors[2].owner==-1)
	assert(not f.squads.any(func(s): return s.enemy and s.pos.distance_to(f.sectors[1].pos)<25))
	var waves=func(): return f.squads.filter(func(s): return s.hp>0 and s.has("wave")).size()
	for i in 20: f.front.tick(f,.1)
	assert(waves.call()==0 and "befestigen" in f.front.goal_text(f))
	f.battle.time=151
	f.front.tick(f,.1)
	assert(waves.call()==3 and stand.wave==1)
	assert(f.vehicles.any(func(v): return v.owner<0 and v.mission!=null))
	# Dritte Welle: zusätzlich von der Seite.
	stand.wave=2
	f.battle.time=400
	f.front.tick(f,.1)
	assert(stand.wave==3 and waves.call()>=5)
	assert(f.helper.wanted("flag")==false)
	# Der Schild über der Fabrik bleibt bei diesem Auftrag oben.
	f.held=4
	f.front.tick(f,.1)
	assert(f.front.sealed() and not f.front.finished)
	f.battle.time=871
	f.front.tick(f,.1)
	assert(f.front.finished and f.company.report.sieg)
	f.queue_free()
	await process_frame
	f=await begin()
	f.sectors[1].owner=-1
	f.front.stand.next=9999
	for i in 50: f.front.tick(f,1.0)
	assert(not f.front.finished and "zurückholen" in f.front.goal_text(f))
	for i in 12: f.front.tick(f,1.0)
	assert(f.front.finished and not f.company.report.sieg)
	print("HALTEN OK")
	quit()
