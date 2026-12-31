extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.select(2)
	var v=f.primary_armor
	assert(v.aboard.size()==5 and v.staffed(4))
	var p=Vector3(-27,0,95)
	for obj in f.sandbox.props:
		if absf(obj.position.z-p.z)<8: obj.solid=false
	f.rebuild_routes()
	v.hull.position=p
	v.hull.rotation.y=-PI/2
	v.gun_node.rotation.y=0
	v.reverse=true
	v.set_goal(p+Vector3.LEFT*8)
	f.spawn("Wache",p+Vector3.RIGHT*24,1,true,false)
	var team=f.squads.back()
	team.members[0]=team.pos
	f.vision.update()
	v.reload_time=0
	v.drive(.1)
	v.duel(.1)
	assert(v.hull.position.x<p.x and v.inventory.cannon==20 and v.inventory.mg==591)
	assert(v.chamber=="HE" and v.duel_time>3)
	v.duel(3)
	assert(v.inventory.cannon==20)
	v.duel(.5)
	assert(v.inventory.cannon==19 and v.duel_time>3)
	f.cockpit.update_commands()
	f.cockpit.select_weapon("HE")
	f.cockpit.select_weapon("ATX")
	assert(f.mode=="Kanone" and v.weapon=="ATX")
	var enemy=f.spawn_vehicle(p+Vector3.RIGHT*40,-1,Color.RED)
	enemy.hull.rotation.y=PI/2
	v.attack_order(enemy.hull.position,"ATX")
	v.duel(4)
	assert(v.atx==2 and enemy.hp==100)
	v.duel(.6)
	assert(v.atx==1 and enemy.hp==10)
	v.attack_order(enemy.hull.position,"ATX")
	v.duel(4)
	assert(v.atx==0 and enemy.hp==0 and not v.ready_weapon("ATX"))
	var fresh=f.spawn_vehicle(p+Vector3.RIGHT*17,-1,Color.RED)
	fresh.hull.rotation.y=PI/2
	v.attack_order(fresh.hull.position,"AT")
	v.duel(4)
	assert(v.inventory.cannon==19)
	v.duel(.6)
	assert(v.inventory.cannon==18)
	f.fx.advance(f,.2)
	assert(fresh.hp==68)
	v.attack_order(p+Vector3.RIGHT*10,"Koax")
	v.duel(4)
	assert(v.inventory.mg==588)
	v.systems(6)
	assert(v.atx==0)
	v.hull.position=f.headquarters.position+Vector3.RIGHT*10
	v.systems(5)
	assert(v.atx==2)
	v.screen_smoke()
	assert(v.smoke_delay>0 and f.fx.obscured(v.hull.position,v.hull.position+Vector3.RIGHT*12))
	v.hit(v.hull.position+Vector3.RIGHT*10,90)
	assert(v.hp==100)
	v.hit(v.hull.position+Vector3.BACK*10,120)
	assert(v.track and v.plates.Seite<100)
	v.hit(v.hull.position+Vector3.LEFT*10,100)
	v.systems(7)
	assert(v.engine and v.damage_fx.size()==10)
	v.systems(8)
	assert(v.hp==0 and v.damage_fx.is_empty())
	for sound in f.sounds: sound.stop()
	await create_timer(.1).timeout
	print("PANZERFRONT OK")
	quit()
