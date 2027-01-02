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
	# B ist eine Festung, aber die Straßen bleiben für Panzer offen.
	var b=f.sectors[1].pos
	assert(f.lines.filter(func(l): return l.get("nest",false) and l.curve.get_closest_point(b).distance_to(b)<32).size()==2)
	assert(f.sandbox.props.filter(func(o): return o.kind=="barrier" and o.position.distance_to(b)<40).size()>=4)
	var way=f.drive_grid
	way.sync()
	assert(not way.grid.get_id_path(way.closest_free(f.front.factory+Vector3(-14,0,0)),way.closest_free(b+Vector3(6,0,0))).is_empty())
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
	# Aufgeriebene laufen heim, verschwinden ungesehen und verstärken die nächste Welle.
	var weak=f.squads.filter(func(s): return s.hp>0 and s.has("wave") and s.ids.size()>2)[0]
	while weak.ids.size()>1: f.groups.hurt(weak,weak.ids.size()-1,500)
	weak.thin_since=f.battle.time-20
	f.reveal_map=false
	f.front.defense.stragglers(f)
	assert(weak.homing and not weak.has("mission"))
	weak.members[0]=f.front.factory
	weak.pos=f.front.factory
	f.front.defense.stragglers(f)
	assert(not f.squads.has(weak) and f.front.reserve==1)
	# Ein angeschlagener Panzer wird an der Fabrik geflickt.
	var hurt=f.vehicles.filter(func(v): return v.owner<0 and v.kind=="panzer")[0]
	hurt.hp=60
	hurt.set_meta("retired",true)
	hurt.hull.position=f.front.factory+Vector3(-12,0,0)
	for i in 7: f.logistics.flag_supply(f)
	assert(hurt.hp>=90 and not hurt.get_meta("retired"))
	# Gehören uns beide Nachbarorte, kommt niemand mehr von der Seite.
	for s in f.squads: s.erase("wave")
	for k in [2,3]: f.sectors[k].owner=1
	stand.wave=5
	stand.next=0
	f.battle.time=401
	f.front.tick(f,.1)
	assert(stand.wave==6 and f.squads.filter(func(s): return s.has("wave")).all(func(s): return s.pos.distance_to(f.front.factory)<40))
	# Zeit um, aber B ist gerade verloren: erst zurückholen, dann ist es ein Sieg.
	f.battle.time=871
	f.sectors[1].owner=-1
	f.front.tick(f,.1)
	assert(not f.front.finished)
	f.sectors[1].owner=1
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
