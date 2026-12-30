extends SceneTree

var f
func _initialize():
	set_meta("practice",true)
	call_deferred("run")

func click(point,button=1):
	var event=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=true
	event.position=f.cam.unproject_position(point)
	f._unhandled_input(event)

func run():
	f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	f.select(1)
	var mg=f.active()
	var p=Vector3(0,0,-28)
	for i in mg.ids.size():
		mg.members[i]=p+Vector3(-4,0,i)
		f.groups.people[mg.ids[i]].pos=mg.members[i]
	f.focus=p
	f.distance=18
	f.update_camera()
	var n=f.lines.size()
	f.abilities.begin("MG-Nest")
	click(p)
	assert(f.lines.size()==n and f.abilities.pinned!=null)
	click(p,2)
	assert(f.mode=="" and f.lines.size()==n)
	f.abilities.begin("MG-Nest")
	click(p)
	f.abilities.show_nest(p+Vector3.RIGHT*4)
	assert(f.abilities.ghost.visible)
	click(p+Vector3.RIGHT*4)
	assert(f.lines.size()==n+1)
	var nest=f.lines.back()
	assert(nest.front.dot(Vector3.RIGHT)>.99)
	var id=f.groups.chosen[0]
	var team=f.groups.find_unit(id)
	assert(team.posts[0].get("gunner",false))
	for i in 200: f.advance_members(team,.05)
	assert(team.members[0].distance_to(nest.seat)<.2 and f.groups.people[id].crouched)
	assert(f.firing_origin(team,0,p+Vector3(11,1,0))!=null)
	assert(f.firing_origin(team,0,p+Vector3(-11,1,0))==null)
	f.abilities.show_nest(null)
	f.formation(team)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://nest.png")
	var second=Vector3(10,0,-28)
	f.sandbox.arm("MG-Nest",1)
	f.sandbox.place(second)
	f.sandbox.place(second+Vector3.BACK*3)
	assert(f.lines.size()==n+2 and f.lines.back().front.dot(Vector3.BACK)>.99)
	print("MG-NEST OK")
	quit()
