extends SceneTree
# Werkzeug: Bilder der Landung nach user://anflug_<n>.png (mit --fixed-fps 30 starten)
var shots=[1.0,2.6,4.6,6.3,8.2,10.5,12.6,14.1,15.2,20]

func _initialize():
	if not OS.get_cmdline_user_args().is_empty(): set_meta("welt",int(OS.get_cmdline_user_args()[0]))
	if OS.get_cmdline_user_args().size()>1: set_meta("auftrag",OS.get_cmdline_user_args()[1])
	if OS.get_cmdline_user_args().size()>2: set_meta("fraktion",OS.get_cmdline_user_args()[2])
	change_scene_to_file("res://gefecht.tscn")
	call_deferred("run")

func run():
	root.size=Vector2i(1280,720)
	while current_scene==null or current_scene.get("cinema")==null: await process_frame
	var f=current_scene
	var began=0.0
	for i in shots.size():
		while true:
			await process_frame
			began+=1/30.0
			if (f.cinema.t if f.cinema!=null else began)>=shots[i]: break
		if f.cinema!=null: began=f.cinema.t
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://anflug_%d.png"%i)
	print("LANDUNG OK ",f.cinema==null," ",f.squads.filter(func(s): return s.has("unload")).size())
	quit()
