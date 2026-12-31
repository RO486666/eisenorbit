extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var p=Vector3(-27,0,95)
	for obj in f.sandbox.props:
		if absf(obj.position.z-p.z)<4: obj.solid=false
	f.rebuild_routes()
	for mg in [false,true]:
		f.spawn("MG" if mg else "Schützen",p,1,false,mg)
		var team=f.squads.back()
		team.origin=0
		team.members[0]=p
		f.groups.choose(team.ids)
		var reach=60 if mg else 45
		f.spawn("Wache",p+Vector3.RIGHT*(reach+1),1,true,false)
		var foe=f.squads.back()
		foe.origin=0
		foe.members[0]=foe.pos
		var man=f.groups.people[team.ids[0]]
		var before=man.inventory.ammo
		f.vision.update()
		assert(f.cockpit.range_profiles()[0].reach==reach)
		f.volley(team,foe,[0])
		assert(man.inventory.ammo==before)
		foe.members[0]=p+Vector3.RIGHT*(reach-1)
		f.volley(team,foe,[0])
		assert(man.inventory.ammo==before-1)
	f.select(2)
	var tank=f.primary_armor
	var start=tank.hull.position
	tank.attack_order(start+Vector3.RIGHT*81)
	assert(tank.fire_order==null)
	tank.attack_order(start+Vector3.RIGHT*79)
	assert(tank.fire_order!=null)
	var info=f.cockpit.range_profiles()[0]
	assert(info.reach==80 and info.mg==55 and f.vision.horizon(info.eye)==180)
	print("REICHWEITEN OK")
	quit()
