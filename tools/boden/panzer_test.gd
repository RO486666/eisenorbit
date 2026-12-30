extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var s=load("res://gefecht.tscn").instantiate()
	root.add_child(s)
	s.set_process(false)
	await process_frame
	var a=s.armor
	var p=s.tank.position
	s.command("Testtreffer")
	s.target_order(p+Vector3.FORWARD*10)
	assert(a.hp==100)
	s.command("Testtreffer")
	s.target_order(p+Vector3.LEFT*10)
	assert(a.track and not a.can_drive())
	s.command("Kanone")
	s.target_order(Vector3(15,0,-8))
	assert(s.fire_time==0)
	for i in 120: s._process(.02)
	assert(a.holes.size()==1)
	a.repair()
	for i in 780: s._process(.02)
	assert(a.hp==100 and a.can_drive())
	s.command("Artillerie")
	s.target_order(Vector3(0,0,-35))
	assert(a.shells==6 and a.shell_time<0)
	s.target_order(s.zone)
	assert(a.warning.visible and a.shells==5)
	for i in 70: s._process(.02)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://artillerie.png")
	for i in 80: s._process(.02)
	assert(a.sheltered(s.zone) and not a.warning.visible)
	s.engineer.pos=Vector3.ZERO
	a.hit(p+Vector3.RIGHT*10,85)
	assert(a.gun and a.can_drive())
	a.hit(p+Vector3.BACK*10,85)
	assert(a.engine and a.owner==0)
	s.toggle_enemies()
	s.enemies[0].pos=p
	a.tick(.1)
	assert(a.owner==-1)
	a.hit(p+Vector3.BACK*10,85)
	assert(a.hp==0 and not a.can_drive())
	for sound in s.sounds: sound.stop()
	await create_timer(.3).timeout
	print("PANZER OK")
	quit()
