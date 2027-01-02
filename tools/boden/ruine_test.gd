extends SceneTree

var f
func _initialize():
	set_meta("practice",true)
	call_deferred("run")

func order(point):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT
	event.pressed=true
	event.position=f.cam.unproject_position(point)
	f._unhandled_input(event)
	# Ground orders are issued on release since the drag can set a facing.
	event=event.duplicate()
	event.pressed=false
	f._unhandled_input(event)

func run():
	f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var house=f.buildings[0]
	f.focus=house.center
	f.distance=19
	f.update_camera()
	f.spawn("Schützen",house.center+Vector3.BACK*6,4,false,false)
	var team=f.squads.back()
	team.origin=0
	f.groups.choose(team.ids)
	var window=house.center+Vector3(-3.6,1.3,0)
	assert(f.wall_intercept(window,window+Vector3.FORWARD*5)==null)
	assert(f.wall_intercept(window-Vector3.UP*.7,window+Vector3.FORWARD*5-Vector3.UP*.7)!=null)
	var up=house.floor.to_global(Vector3(0,2.65,-2))
	assert(f.wall_intercept(up+Vector3.UP,up-Vector3.UP)!=null)
	order(up)
	assert(team.posts.size()==4 and team.posts[0].has("upper"))
	for i in 240: f.fight(.05)
	for point in team.members: assert(point.y>2.6)
	f._process(.01)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://ruine.png")
	order(house.center+Vector3.BACK*6)
	for i in 300: f.fight(.05)
	for point in team.members: assert(point.y<.1 and point.z>house.center.z+3.6)
	order(up)
	for i in 240: f.fight(.05)
	assert(team.members[0].y>2.6)
	for idx in house.edges:
		var line=f.lines[idx]
		f.damage_walls(line.curve.sample_baked(1),200,line)
	assert(not house.upper.visible and not house.floor.visible)
	for point in team.members: assert(point.y==0)
	assert(f.sandbox.can_place("house",house.center))
	print("RUINE OK")
	quit()
