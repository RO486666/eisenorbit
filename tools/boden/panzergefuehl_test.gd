extends SceneTree

func _initialize():
	call_deferred("run")

func shot(f,name):
	f._process(.001)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://"+name+".png")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.toggle_enemies()
	var v=f.primary_armor
	var p=Vector3(-27,0,95)
	for obj in f.sandbox.props:
		if absf(obj.position.z-p.z)<9 or obj.position.distance_to(p)<30: obj.solid=false; obj.node.hide()
	f.rebuild_routes()
	f.select(2)
	v.hull.position=p
	v.hull.rotation.y=-PI/2
	v.set_goal(p+Vector3.RIGHT*40)
	f.distance=17
	f.yaw=-.6
	f.elevation=.35
	var top=0.0
	var half=0.0
	for i in 70:
		f.fight(.05)
		top=maxf(top,v.velocity)
		if half==0 and v.velocity>2.3: half=(i+1)*.05
	print("Halbes Tempo nach %.2f s, Spitze %.2f m/s, Nicken %.3f"%[half,top,v.sway.x])
	assert(half>1.2 and half<2.5 and top>4)
	f.focus=v.hull.position+Vector3.UP
	await shot(f,"gefuehl_fahrt")
	var time=0
	while v.hull.position.distance_to(v.goal)>.1 and time<500:
		f.fight(.05)
		time+=1
	assert(time<400 and v.hull.position.distance_to(v.goal)<=.1)
	for i in 30: f.fight(.05)
	assert(absf(v.velocity)<.05)
	# Im Stand wenden: keine Drehung auf der Stelle in einem Augenblick.
	v.set_goal(p)
	time=0
	while absf(angle_difference(v.hull.rotation.y,PI/2))>.05 and time<400:
		f.fight(.05)
		time+=1
	print("Wende %.2f s"%[time*.05])
	assert(time*.05>4.5 and time*.05<9)
	while v.hull.position.distance_to(v.goal)>.1 and time<900:
		f.fight(.05)
		time+=1
	assert(v.hull.position.distance_to(v.goal)<=.1)
	for i in 60: f.fight(.05)
	var start=v.gun_node.rotation.y
	var aim=v.hull.to_global(Vector3(24,0,0))
	v.attack_order(aim,"HE")
	time=0
	while v.fire_order!=null and time<300:
		f.fight(.05)
		time+=1
	print("Turm 90 Grad und Schuss %.2f s"%[time*.05])
	assert(time*.05>1.8 and v.barrel_back>.4)
	f.focus=v.hull.position+Vector3(0,1,-5)
	f.fight(.02)
	await shot(f,"gefuehl_schuss")
	for i in 3: f.fight(.05)
	assert(absf(v.sway.x)+absf(v.sway.z)>.01)
	await shot(f,"gefuehl_rueckstoss")
	for i in 3: f.fight(.05)
	f.focus=aim+Vector3.UP
	await shot(f,"gefuehl_einschlag")
	for i in 80: f.fight(.05)
	assert(absf(v.sway.x)+absf(v.sway.z)<.003 and v.barrel_back==0)
	f.wucht.silence()
	print("PANZERGEFÜHL OK")
	quit()
