extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var s=load("res://gefecht.tscn").instantiate()
	root.add_child(s)
	current_scene=s
	s.set_process(false)
	await process_frame
	var a=s.squads[0]
	s.send(a,s.walls[0])
	for i in 225: s._process(.016)
	assert(a.cover==0)
	assert(s.protected_by_wall(a,a.pos+Vector3.FORWARD))
	assert(not s.protected_by_wall(a,a.pos+Vector3.RIGHT))
	s.command("Kanone")
	s.target_order(s.squads[2].pos)
	for i in 85: s._process(.016)
	assert(s.squads[2].hp<500)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://kampf.png")
	s.command("Granate")
	s.target_order(s.zone)
	for i in 110: s._process(.016)
	assert(s.scorch.size()==2)
	s.select(1)
	s.dig()
	for i in 300: s._process(.016)
	assert(s.dug==1)
	s.send(a,s.zone)
	for i in 2400: s._process(.016)
	print("Match ",s.result," ",s.gauge)
	s.result=""
	s.gauge=9.99
	a.hp=300
	a.pos=s.zone
	a.goal=s.zone
	for v in s.squads:
		if v.enemy: v.hp=0
	s.fight(.03)
	assert(s.result.begins_with("SIEG"))
	s.result=""
	a.hp=0
	s.squads[1].hp=0
	s.fight(.03)
	assert(s.result.begins_with("NIEDERLAGE"))
	s.restart()
	await process_frame
	await process_frame
	await process_frame
	assert(current_scene!=null and current_scene.result=="")
	print("BATTLE OK")
	await create_timer(.3).timeout
	quit()
