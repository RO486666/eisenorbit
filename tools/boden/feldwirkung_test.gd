extends SceneTree
var f
func _initialize():
	set_meta("practice",true)
	call_deferred("run")

func advance(n):
	for i in n: f.fight(.05)

func run():
	f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var tank=f.primary_armor
	var start=Vector3(0,0,50)
	tank.hull.position=start
	tank.set_goal(start)
	f.spawn("Schützen",start+Vector3.LEFT*6,1,false,false)
	var walker=f.squads.back()
	walker.origin=0
	walker.goal=start+Vector3.RIGHT*6
	advance(160)
	assert(walker.members[0].distance_to(walker.goal)<.2)
	f.groups.choose(walker.ids)
	var soldier=f.groups.people[walker.ids[0]]
	f.command("Rauch")
	f.target_order(start)
	advance(35)
	assert(soldier.inventory.smoke==0 and f.fx.clouds.size()==1)
	assert(not f.vision.detected(start,false,false,false,true))
	assert(f.fx.obscured(start+Vector3.LEFT*9,start+Vector3.RIGHT*9))
	assert(not f.fx.obscured(start+Vector3.LEFT*9+Vector3.BACK*7,start+Vector3.RIGHT*9+Vector3.BACK*7))
	advance(305)
	assert(f.fx.clouds.is_empty())
	f.command("Brand")
	f.target_order(walker.goal)
	advance(40)
	assert(walker.hp<100 and soldier.inventory.incendiary==0)
	advance(200)
	assert(f.rescue.fallen.size()==1)
	var body=f.rescue.fallen[0]
	assert(body.wounded)
	f.spawn("Sanitäter",start+Vector3(8,0,1),1,false,false)
	var medic=f.squads.back()
	medic.origin=0
	f.groups.choose(medic.ids)
	f.rescue.choose(f,f.cam.unproject_position(body.point))
	assert(f.mode=="Bergungsziel")
	f.rescue.rescue(f,start+Vector3(11,0,1))
	advance(190)
	assert(f.rescue.fallen.is_empty() and not soldier.prone and soldier.hp==55 and soldier.pos.x>9)
	f.groups.hurt(medic,0,150)
	assert(not f.rescue.fallen[0].wounded)
	tank.set_goal(start+Vector3.FORWARD*4)
	advance(12)
	assert(absf(tank.tracks.phase[0])>.1)
	tank.hit(tank.hull.position+Vector3.LEFT*10,100)
	advance(1)
	assert(tank.track and tank.tracks.broken and not tank.can_drive())
	var target=tank.hull.position+Vector3.FORWARD*14
	var barrel=f.sandbox.make_prop("barrel",target)
	tank.fire_at(target)
	assert(barrel.solid and not f.fx.rounds.is_empty())
	advance(25)
	assert(not barrel.solid)
	f.spawn("Schützen",tank.hull.position+Vector3.RIGHT*10,1,true,false)
	f.vision.update()
	var ammo=tank.inventory.mg
	tank.reload_time=0
	tank.tick(.01)
	assert(tank.inventory.mg==ammo-6 and f.fx.rounds.size()>=6)
	f.focus=f.headquarters.position
	f.distance=44
	f.select(3)
	f.cockpit.toggle()
	f._process(.01)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://basis.png")
	f.queue_free()
	await create_timer(.4).timeout
	print("FELDWIRKUNG OK")
	quit()
