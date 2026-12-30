extends SceneTree

var f

func _initialize():
	set_meta("practice",true)
	call_deferred("run")

func advance(seconds):
	for i in ceili(seconds/.05): f.fight(.05)

func click(point,button=MOUSE_BUTTON_RIGHT):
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
	assert(f.sandbox.enabled and f.terrain_plan.number==486)
	assert(f.sectors.size()==5 and f.buildings.size()>=2 and not f.sandbox.props.is_empty())
	var ui=f.cockpit
	assert(not ui.inventory_panel.visible)
	ui.left_rail.get_child(1).pressed.emit()
	ui.update_cards()
	assert(ui.inventory_panel.visible and ui.inventory_text.text.contains("Gewehrmunition"))
	ui.left_rail.get_child(1).pressed.emit()
	assert(not ui.inventory_panel.visible)
	ui.toggle()
	assert(ui.test_panel.visible and not f.map_controls.is_visible_in_tree())
	ui.toggle()
	var object_count=f.sandbox.props.size()
	f.sandbox.arm("Fässer",3)
	var anchor=Vector3(-12,0,-10)
	f.sandbox.preview(anchor)
	assert(f.sandbox.ghost.visible and f.sandbox.ghost_slots.size()==3)
	click(anchor,MOUSE_BUTTON_LEFT)
	assert(f.sandbox.pinned!=null and f.sandbox.props.size()==object_count)
	click(anchor+Vector3.LEFT*4,MOUSE_BUTTON_LEFT)
	assert(f.sandbox.props.size()==object_count+3 and not f.sandbox.ghost.visible)
	assert(absf(angle_difference(f.sandbox.props.back().node.rotation.y,PI*.5))<.01)
	var barrel=f.sandbox.props.back()
	var bush=barrel.position+Vector3.BACK
	f.abilities.plant_bush(bush)
	f.shot_end=barrel.position
	f.impact()
	assert(not barrel.solid and not f.abilities.bushes.has(bush))
	var rifle=f.squads[0]
	f.select(0)
	ui.update_cards()
	ui.command_buttons.prone.pressed.emit()
	assert(f.groups.people[rifle.ids[0]].prone)
	assert(f.infantry_speed(0,false,true)<f.infantry_speed(0,true))
	var tank=f.primary_armor
	var side=tank.hull.to_global(Vector3(4.4,0,0))
	click(side)
	assert(rifle.follow_edge=="rechts" and rifle.follow.size()==rifle.ids.size())
	f.move_selected(Vector3(-10,0,27))
	advance(10)
	var hostile=f.spawn_vehicle(Vector3(22,0,-18),-1,Color("d36b55"))
	hostile.gun=true
	hostile.track=true
	tank.hull.position=Vector3(10,0,-13)
	tank.hull.rotation.y=PI*.5
	tank.set_goal(tank.hull.position)
	f.select_vehicle(tank)
	click(hostile.hull.position+Vector3.UP)
	advance(2)
	assert(hostile.hp<100 and tank.inventory.cannon<20)
	f.clear_enemies()
	var wall=Vector3(9,0,-12)
	f.wall(wall)
	var obstacle=f.lines.back()
	var crate=f.sandbox.make_prop("crate",Vector3(9,0,-15))
	var past=Vector3(9,0,-18)
	tank.hull.position=Vector3(9,0,-6)
	tank.hull.rotation.y=0
	tank.set_goal(past)
	var before=tank.hull.position
	for step in 180:
		tank.drive(1.0/30)
		assert(absf(tank.hull.position.x-before.x)<.001)
	assert(obstacle.broken and not crate.solid)
	assert(tank.hull.position.distance_to(before)>2)
	assert(tank.hull.position.distance_to(past)<1.9)
	var rock=f.sandbox.make_prop("rock",wall)
	var rock_hp=rock.hp
	f.sandbox.damage(wall,99999,1)
	assert(rock.solid and rock.hp==rock_hp)
	tank.set_goal(before)
	for step in 480:
		tank.drive(1.0/30)
		assert(tank.hull.position.distance_to(wall)>=rock.radius+2.2)
	assert(rock.solid and tank.hull.position.distance_to(before)<1)
	var block=Vector3(24,0,1)
	f.wall(block)
	var protection=f.lines.back()
	f.upgrade_test_wall(protection)
	f.spawn("Schützen",block+Vector3.BACK*3.2,1,false,false)
	var marksman=f.squads.back()
	f.spawn("Wache",block+Vector3.FORWARD*3.2,1,true,false)
	var guard=f.squads.back()
	f.vision.update()
	var guard_hp=guard.hp
	var ammunition=f.groups.people[marksman.ids[0]].inventory.ammo
	assert(f.wall_intercept(f.rifle_point(marksman,0),f.rifle_point(guard,0))!=null)
	f.volley(marksman,guard)
	assert(guard.hp==guard_hp and f.groups.people[marksman.ids[0]].inventory.ammo==ammunition)
	f.damage_walls(block,145)
	assert(protection.broken and f.wall_intercept(f.rifle_point(marksman,0),f.rifle_point(guard,0))==null)
	f.volley(marksman,guard)
	assert(guard.hp<guard_hp)
	var house=f.buildings[0].center
	f.spawn("Schützen",house+Vector3.BACK*6.8,1,false,false)
	var entry_team=f.squads.back()
	entry_team.origin=0
	f.groups.choose(entry_team.ids)
	f.move_selected(house+Vector3(-1.5,0,-3.3))
	advance(10)
	assert(entry_team.cover>=0 and f.lines[entry_team.cover].house)
	assert(entry_team.members[0].z>house.z-3.6 and entry_team.members[0].z<house.z)
	var state=f.combat_snapshot()
	assert(state.map_number==486 and state.houses.size()>=2)
	f.focus=tank.hull.position+Vector3.UP
	f._process(.01)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://testgelaende.png")
	for sound in f.sounds: sound.stop()
	await create_timer(.8).timeout
	print("TESTGELÄNDE OK")
	quit()
