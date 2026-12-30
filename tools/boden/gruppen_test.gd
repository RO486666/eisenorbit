extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	set_meta("legacy_scenes",true)
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var g=f.groups
	var a=f.squads[0]
	var e=f.engineer
	g.hurt(a,1,39)
	g.hurt(e,0,17)
	var ids=[a.ids[0],a.ids[1],a.ids[2],e.ids[0]]
	var hp=[100,61,100,83]
	for i in 4:
		var team=e if i==3 else a
		var j=0 if i==3 else i
		var pos=f.cam.unproject_position(team.members[j]+Vector3.UP*.85)
		g.rectangle(Rect2(pos-Vector2.ONE*4,Vector2.ONE*8),i>0)
	assert(g.chosen==ids)
	g.group()
	assert(g.teams()[g.people[ids[0]].group]==ids)
	f.move_selected(Vector3(4,0,16))
	for i in 420: f._process(.02)
	for i in 4:
		var unit=g.find_unit(ids[i])
		assert(unit.hp==hp[i] and unit.pos.distance_to(Vector3(4,0,16))<3)
	g.group(true)
	for id in ids: assert(g.teams()[g.people[id].group].size()==1)
	g.group()
	g.click(g.find_unit(ids[1]),0,false,true)
	assert(g.chosen.size()==4)
	for i in 4: assert(g.people[ids[i]].hp==hp[i])
	g.click(g.find_unit(ids[0]),0,true,false)
	assert(g.chosen.size()==3)
	f.command("Granate")
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	event.position=Vector2(660,320)
	f._unhandled_input(event)
	assert(not g.drag)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://gruppen.png")
	print("GRUPPEN OK")
	quit()
