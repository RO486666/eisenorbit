extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.groups.choose(f.squads[1].ids)
	var center=Vector3(-94,0,-28)
	f.wall(center)
	for signum in [-1,1]:
		var plans=f.Search.plan(f,center+Vector3.BACK*signum*.6)
		assert(plans.size()==4)
		for spot in plans: assert((spot.goal.z-center.z)*signum>.4)
	var v=f.primary_armor
	f.select(2)
	v.set_goal(f.sectors[1].pos)
	for i in 550:
		f.fight(.05)
		if v.hit_time>0 or v.stalled>.65: break
	print("Kontakt ",v.hull.position.distance_to(f.sectors[1].pos)," ",v.hit_text," ",v.stalled)
	assert(v.hit_time>0 and v.hull.position.distance_to(f.sectors[1].pos)<=f.CANNON_RANGE)
	# Die Gegner stehen verteilt, der erste Treffer kann auch die Seite erwischen.
	assert(["Front","Seite","Kette"].any(func(part): return v.hit_text.contains(part)))
	# Reißt dabei die Kette, steht er zu Recht. Dann wird sie für den Rest der Probe geflickt.
	assert(v.can_drive() or v.track)
	v.track=false
	var contact=v.hull.position
	# Nach dem Treffer muss der Panzer weiterfahren, auch wenn ihn kurz etwas aufhält.
	print("Grund ",v.stop_reason()," Tempo ",v.velocity)
	for i in 60:
		f.fight(.05)
		if v.hull.position.distance_to(contact)>.1:
			print("weiter nach ",i+1," Schritten")
			break
	assert(v.hull.position.distance_to(contact)>.1)
	f.focus=v.hull.position+Vector3.UP
	f._process(.01)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://panzerhud.png")
	print("B ",v.hull.position," ",v.hit_text," ",v.stop_reason())
	v.hit(v.hull.position-v.hull.basis.x*12,119,"Feldgeschütz")
	assert(v.track and v.hit_text.contains("Feldgeschütz") and v.stop_reason().contains("Kette"))
	f.focus=v.hull.position+Vector3.UP
	f._process(.01)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://feedback.png")
	print("FEEDBACK OK")
	quit()
