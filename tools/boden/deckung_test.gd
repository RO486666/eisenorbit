extends SceneTree

func _initialize():
	call_deferred("run")

func press(field, key):
	var event=InputEventKey.new()
	event.keycode=key
	event.pressed=true
	field._unhandled_input(event)

func right_click(field, point):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT
	event.pressed=true
	event.position=field.cam.unproject_position(point)
	field._unhandled_input(event)

func run():
	set_meta("legacy_scenes",true)
	var field=load("res://gefecht.tscn").instantiate()
	root.add_child(field)
	field.set_process(false)
	await process_frame
	field.select(0)
	var team=field.active()
	var ids=team.ids.duplicate()
	press(field,KEY_C)
	press(field,KEY_V)
	right_click(field,field.tank.to_global(Vector3(0,0,6.5)))
	assert(team.follow.size()==ids.size())
	assert(field.infantry_speed(0,true)==field.infantry_speed(0,false)*.5)
	for id in ids:
		assert(field.groups.people[id].crouched and field.groups.people[id].hold_fire)
	var tank=field.tank
	var start=tank.position
	for i in 550: field._process(.02)
	field.select(2)
	field.tank_goal=tank.to_global(Vector3(0,0,-6))
	for i in 320: field._process(.02)
	assert(start.distance_to(tank.position)>5)
	for i in ids.size():
		var at=tank.to_local(team.members[i])
		assert(at.z>3 and at.z<8 and absf(at.x)<2)
	var rear=tank.to_global(Vector3(0,0,5))
	assert(field.armor.blocks_fire(tank.to_global(Vector3(0,0,-12)),rear))
	assert(not field.armor.blocks_fire(tank.to_global(Vector3(8,0,5)),rear))
	field.toggle_enemies()
	var enemy=field.enemies[0]
	var before=enemy.hp
	field.volley(team,enemy)
	assert(enemy.hp==before)
	field.select(0)
	right_click(field,Vector3(19,0,12))
	assert(team.follow.is_empty())
	press(field,KEY_V)
	press(field,KEY_C)
	field.volley(team,enemy)
	assert(enemy.hp<before)
	print("DECKUNG OK")
	quit()
