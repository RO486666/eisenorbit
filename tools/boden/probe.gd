extends SceneTree
## Grafiktest in Godot 4.7.2 per --disable-vsync -s probe.gd. Keine Kampf-KI.
func _initialize():
	call_deferred("test")

func test():
	var scene = load("res://feld.tscn").instantiate()
	root.add_child(scene)
	scene.auto_shot = 0
	Engine.max_fps = 60
	await process_frame
	await process_frame
	await create_timer(.8).timeout
	scene.shoot()
	for k in 34:
		scene.effects(.016)
	if scene.fx_time>1.0 or scene.scorch.is_empty():
		push_error("Kein Treffer")
		quit(1)
		return

	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://probe.png")
	Engine.max_fps = 0
	for n in [8,100,300,600,1000]:
		scene.buttons[[8,100,300,600,1000].find(n)].pressed.emit()
		await process_frame
		if scene.units.multimesh.instance_count!=n:
			push_error("Falsche Truppgroesse")
			quit(1)
			return
		var t = Time.get_ticks_msec()
		for j in 180:
			await RenderingServer.frame_post_draw
		var screenshot = root.get_texture().get_image()
		print("TEST ",n," ",180000.0/maxi(1,Time.get_ticks_msec()-t)," FPS")
		if n==1000: screenshot.save_png("user://masse.png")
	scene.choose(1)
	scene.tank_goal = scene.tank.position + Vector3.FORWARD*2
	for i in 45: scene._process(.016)
	if scene.tank.position.distance_to(scene.tank_goal)>.1:
		push_error("Panzer bewegt sich nicht")
		quit(1)
		return
	for audio in scene.sounds: audio.stop()
	await create_timer(.25).timeout
	quit()
