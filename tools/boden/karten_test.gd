extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var source=load("res://gefecht.tscn")
	for climate in 3:
		set_meta("map_number",486)
		set_meta("climate",climate)
		var s=source.instantiate()
		root.add_child(s)
		s.set_process(false)
		await process_frame
		assert(s.sectors.size()==5 and s.enemies.is_empty())
		print(s.map_controls.get_rect(),s.hud.get_node("Befehle").get_rect())
		assert(s.map_controls.get_rect().position.x>s.objective.get_rect().end.x)
		assert(s.hud.get_node("Befehle").get_rect().position.y>600)
		s._process(.01)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://karte%d.png" % climate)
		var a=s.squads[0]
		for point in s.sectors:
			s.send(a,point.pos)
			for i in 750: s.fight(.05)
			assert(point.owner==1)
		assert(s.held==5 and s.supplies>120)
		s.toggle_enemies()
		assert(s.enemies.size()==3)
		s.enemies[0].pos=a.pos
		s.capture(2)
		assert(s.sectors[4].battle and s.sectors[4].progress==10)
		a.pos=Vector3.ZERO
		s.capture(21)
		assert(s.sectors[4].owner==-1)
		s.toggle_enemies()
		print("KARTE OK ",climate)
		s.queue_free()
		await process_frame
	var scene=source.instantiate()
	root.add_child(scene)
	current_scene=scene
	for key in ["Würfeln","Neu","Klima","Laden"]:
		var old_id=current_scene.terrain_plan.number
		match key:
			"Würfeln": current_scene.map_controls.get_child(3).pressed.emit()
			"Neu": current_scene.restart()
			"Klima": current_scene.climate_button.pressed.emit()
			"Laden":
				current_scene.number_field.text="486"
				current_scene.map_controls.get_child(2).pressed.emit()
		for j in 4: await process_frame
		assert(current_scene.enemies.is_empty())
		if key=="Neu": assert(current_scene.terrain_plan.number==old_id)
		if key=="Klima": assert(current_scene.terrain_plan.climate==0)
		if key=="Laden": assert(current_scene.terrain_plan.number==486)
	print("WECHSEL OK")
	quit()
