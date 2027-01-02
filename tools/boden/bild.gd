extends SceneTree
# Werkzeug: rendert Ansichten nach user://bild_<name>.png
# Aufruf: -s bild.gd -- name=x wetter=Regen zeit=8 ort=5,0 weite=40 hoehe=.6 dreh=0 alles=1

var arg={"name":"bild","wetter":"Klar","zeit":"5","ort":"5,0","weite":"44","hoehe":".62","dreh":"0","alles":"1","ui":"0","seed":"3"}

func _initialize():
	for a in OS.get_cmdline_user_args(): arg[a.get_slice("=",0)]=a.get_slice("=",1)
	call_deferred("run")

func run():
	root.size=Vector2i(1280,720)
	set_meta("volk",arg.get("volk","dominat"))
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	await process_frame
	f.set_process(false)
	f.rng.seed=int(arg.seed)
	f.weather.change(arg.wetter,true)
	f.weather.now=f.weather.goal.duplicate()
	f.weather.paint()
	f.reveal_map=arg.alles=="1"
	f.hud.visible=arg.ui=="1"
	var at=arg.ort.split(",")
	f.focus=Vector3(float(at[0]),1,float(at[1]))
	f.distance=float(arg.weite)
	f.elevation=float(arg.hoehe)
	f.yaw=float(arg.dreh)
	f.enemy_deployed=true
	for i in int(float(arg.zeit)*20): f.fight(.05)
	for s in f.squads: if s.hp>0: f.formation(s)
	f.update_camera()
	f.refresh()
	f.weather.rain_mat.set_shader_parameter("center",Vector3(f.focus.x,0,f.focus.z))
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://bild_%s.png"%arg.name)
	quit()
