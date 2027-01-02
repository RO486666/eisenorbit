extends SceneTree
## Rückzug: Alle laufen heim, gehen an Bord, warten, abblasen und abfliegen.

func _initialize(): call_deferred("run")

func run():
	set_meta("gelandet",true)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	await process_frame
	f.set_process(false)
	f.clear_enemies()
	f.ship.cancel()
	f.enemy_deployed=true
	f.front.timer=9999
	var go=func(seconds):
		for i in int(seconds*20): f.fight(.05)
	var R=f.front
	for s in f.squads: if not s.enemy: f.send(s,Vector3(-70,0,0))
	go.call(8)
	R.withdraw(f)
	assert(R.retreat!=null and R.retreat.left>=45)
	var all=R.retreat.total
	var t=R.retreat.left
	R.retreat.wait()
	assert(is_equal_approx(R.retreat.left,t+30))
	for i in 60:
		go.call(1)
		if R.retreat==null or R.retreat.inside().size()>=all*.5: break
	print("an Bord ",R.retreat.inside().size()," / ",all," Rest ",R.retreat.left)
	assert(R.retreat.inside().size()>0)
	R.retreat.cancel()
	assert(R.retreat==null)
	go.call(40)
	assert(f.squads.all(func(s): return s.enemy or not s.has("board") and not s.has("unload")))
	assert(f.vehicles.all(func(v): return v.owner!=1 or v.unload==null))
	R.withdraw(f)
	for i in 110:
		go.call(1)
		if R.finished: break
	var report=f.get_tree().get_meta("bericht")
	print("RÜCKZUG OK · gerettet %d von %d · %s"%[report.leute.size(),all,report.grund])
	assert(R.finished and report.leute.size()>=all-2)
	quit()
