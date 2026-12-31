extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var ui=f.cockpit
	for kind in ["tank","inf","mix"]:
		if kind=="tank": f.select(2)
		elif kind=="inf": f.select(3)
		else: f.groups.choose(f.groups.ids())
		f._process(.01)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://hud_"+kind+".png")
		var used=[]
		for id in ui.command_buttons:
			var b=ui.command_buttons[id]
			if not b.is_visible_in_tree(): continue
			assert(ui.get_global_rect().encloses(b.get_global_rect()))
			for other in used: assert(not other.intersects(b.get_global_rect()))
			used.append(b.get_global_rect())
		print(kind," ",used.size())
		assert(ui.command_buttons.HE.visible==(kind=="tank"))
		assert(ui.command_buttons.cover.visible==(kind!="tank"))
		if kind=="inf":
			ui.command_buttons.cover.pressed.emit()
			assert(f.mode=="Deckung")
	print("HUD OK")
	quit()
