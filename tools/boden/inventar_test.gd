extends SceneTree

func _initialize():
	call_deferred("run")

func left_click(field, point):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	event.position=field.cam.unproject_position(point)
	field._unhandled_input(event)

func run():
	set_meta("legacy_scenes",true)
	var field=load("res://gefecht.tscn").instantiate()
	root.add_child(field)
	field.set_process(false)
	await process_frame
	var squad=field.squads[0]
	var id=squad.ids[0]
	var soldier=field.groups.people[id]
	field.groups.choose([id])
	soldier.inventory.grenades=1
	field.command("Granate")
	left_click(field,soldier.pos+Vector3.FORWARD*5)
	assert(soldier.inventory.grenades==0 and field.fuse>0)
	assert(field.groups.people[squad.ids[1]].inventory.grenades==2)
	field.fuse=-1
	field.command("Granate")
	left_click(field,soldier.pos+Vector3.FORWARD*5)
	assert(field.fuse<0)
	var depot=Node3D.new()
	field.add_child(depot)
	depot.set_meta("inventory",{"grenades":6})
	depot.position=soldier.pos+Vector3.BACK*3
	field.depots.append(depot)
	field.command("Entnehmen")
	left_click(field,depot.position)
	assert(soldier.inventory.grenades==1 and field.stockroom.stock(depot).grenades==5)
	var neighbor=field.groups.people[squad.ids[1]]
	field.command("Geben")
	left_click(field,neighbor.pos+Vector3.UP*.85)
	assert(soldier.inventory.grenades==0 and neighbor.inventory.grenades==3)
	field.groups.hurt(squad,1,100)
	assert(field.stockroom.drops.size()==1)
	var marker=field.stockroom.drops.keys()[0]
	field.command("Entnehmen")
	left_click(field,marker.position)
	assert(soldier.inventory.grenades==1)
	field.command("Einlagern")
	left_click(field,depot.position)
	assert(soldier.inventory.grenades==0 and field.stockroom.stock(depot).grenades==6)
	field.toggle_enemies()
	var target=field.enemies[0]
	for member in squad.ids: field.groups.people[member].inventory.ammo=0
	var hp=target.hp
	field.volley(squad,target)
	assert(target.hp==hp)
	soldier.inventory.ammo=1
	field.volley(squad,target)
	assert(target.hp<hp and soldier.inventory.ammo==0)
	field.cockpit.inventory_panel.show()
	field._process(.01)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://inventar.png")
	print("INVENTAR OK")
	quit()
