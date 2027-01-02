extends SceneTree
# Bilder vom Landeschiff beim Ausladen: godot --path . -s schiff_bild.gd
func _initialize(): call_deferred("run")
func run():
	root.size=Vector2i(1280,720)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	await process_frame
	f.supplies=5000
	var ship=f.ship
	for i in [9,0,2,8,7,10,11]: ship.request(f.Units.LIST[i])
	f.focus=f.headquarters.to_global(Vector3(0,0,6))
	f.yaw=0
	f.distance=46
	for n in 5:
		for k in 60*(3 if n==0 else 8):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://landung%d.png"%n)
		print(n," ",f.battle.time," ",ship.waiting.size()," ",f.squads.filter(func(s): return s.has("unload")).size()," fps ",Engine.get_frames_per_second())
	quit()
