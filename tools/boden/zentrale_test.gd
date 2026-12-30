extends SceneTree

func _initialize():
	call_deferred("run")

func click(field, position, button):
	var event=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=true
	event.position=field.cam.unproject_position(position)
	field._unhandled_input(event)

func run():
	set_meta("legacy_scenes",true)
	var field=load("res://gefecht.tscn").instantiate()
	root.add_child(field)
	field.set_process(false)
	await process_frame
	var ship=field.headquarters
	assert(ship.position.z>field.squads[0].pos.z and ship.mesh!=null)
	assert(ship.mesh.surface_get_material(0).albedo_texture!=null)
	assert((field.headquarters_ramp()-ship.position).normalized().dot((field.squads[0].pos-ship.position).normalized())>.99)
	var before=field.supplies
	field.deposit_supply(30)
	assert(field.supplies==before+30)
	field.call_reinforcements()
	assert(field.supplies==before+30-45 and field.groups.chosen.size()==3)
	assert(field.active().pos==field.headquarters_ramp())
	field.sectors[0].owner=1
	field.depot_mode()
	field.start_depot(field.zone)
	for i in 1000: field._process(.02)
	assert(field.depots.size()==1)
	var depot=field.depots[0]
	var local=field.stockroom.stock(depot)
	assert(local.is_empty())
	var stock=field.stockroom.stock(ship)
	var initial=stock.grenades
	field.select(0)
	var unit_id=field.active().ids[0]
	field.groups.choose([unit_id])
	var person=field.groups.people[unit_id]
	var starting_grenades=person.inventory.grenades
	click(field,ship.position+Vector3.UP*2,MOUSE_BUTTON_RIGHT)
	for i in 750: field._process(.02)
	assert(person.pos.distance_to(ship.position)<10)
	field.command("Entnehmen")
	click(field,ship.position+Vector3.UP*2,MOUSE_BUTTON_LEFT)
	assert(stock.grenades==initial-1 and person.inventory.grenades==starting_grenades+1)
	click(field,depot.position,MOUSE_BUTTON_RIGHT)
	for i in 900: field._process(.02)
	assert(person.pos.distance_to(depot.position)<=9)
	field.command("Einlagern")
	click(field,depot.position,MOUSE_BUTTON_LEFT)
	assert(local.grenades==1 and person.inventory.grenades==starting_grenades)
	local.grenades=field.stockroom.DEPOT_CAPACITY.grenades
	field.command("Einlagern")
	click(field,depot.position,MOUSE_BUTTON_LEFT)
	assert(person.inventory.grenades==starting_grenades and local.grenades==8)
	field.focus=ship.position+Vector3.UP
	field._process(.01)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://zentrale.png")
	print("ZENTRALE OK")
	quit()
