extends SceneTree
## Das letzte Aufgebot: kommt einmal, erst ohne Schild und erst wenn jemand nah an der Fabrik ist.

func _initialize():
	call_deferred("run")

func run():
	for kind in ["dominat","vael","schwarm"]:
		set_meta("volk",kind)
		var f=load("res://gefecht.tscn").instantiate()
		root.add_child(f)
		f.set_process(false)
		await process_frame
		if f.cinema!=null: f.cinema.finish()
		if not f.enemy_deployed: f.toggle_enemies()
		var waves=func(): return f.squads.filter(func(s): return s.hp>0 and s.has("wave")).size()
		var team=f.squads[0]
		team.pos=f.front.factory+Vector3(-40,0,0)
		f.front.last_stand(f)
		assert(f.front.sealed() and waves.call()==0)
		for i in 3: f.sectors[i].owner=1
		f.held=3
		f.front.shield_tick(f,.1)
		team.pos=f.front.towns[1]
		f.front.last_stand(f)
		assert(not f.front.sealed() and waves.call()==0)
		team.pos=f.front.factory+Vector3(-40,0,0)
		f.front.last_stand(f)
		var n=waves.call()
		assert(n==4 and f.front.levy)
		f.front.last_stand(f)
		assert(waves.call()==n)
		f.queue_free()
		await process_frame
	print("FINALE OK")
	quit()
