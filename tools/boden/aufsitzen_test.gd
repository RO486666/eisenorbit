extends SceneTree

func _initialize():
	call_deferred("run")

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
	var tank=field.tank
	var deck=field.deck
	var armor=field.armor
	field.select(1)
	var passengers=field.groups.chosen.duplicate()
	var fifth=field.squads[0].ids[0]
	field.groups.choose(passengers+[fifth])
	var roof=tank.to_global(Vector3.UP*1.65)
	assert(field.tank_hover_text(field.cam.unproject_position(roof)).contains("Aufsitzen"))
	assert(field.tank_hover_text(field.cam.unproject_position(tank.to_global(Vector3(0,0,6.5)))).contains("Deckung"))
	right_click(field,roof)
	assert(deck.waiting.size()==4 and not deck.waiting.has(fifth))
	for i in 550: field._process(.02)
	assert(deck.riders.size()==4 and deck.waiting.is_empty())
	assert(armor.owner==1 and armor.can_drive())
	for id in passengers:
		assert(field.groups.people[id].pos.distance_to(deck.passenger_position(id))<.01)
	field.groups.choose(passengers)
	field.infantry_order("hold_fire")
	for id in field.groups.ids():
		if not passengers.has(id): field.groups.people[id].hold_fire=true
	field.spawn("Wache",tank.position+Vector3.FORWARD*17,4,true,true)
	var target=field.squads.back()
	for id in target.ids: field.groups.people[id].inventory.ammo=0
	armor.reload_time=100
	var rider=field.groups.people[passengers[0]]
	var ammo=rider.inventory.ammo
	var before=target.hp
	var start=tank.position
	field.select(2)
	right_click(field,start+Vector3(8,0,-8))
	for i in 125: field._process(.02)
	assert(tank.position.distance_to(start)>5 and rider.inventory.ammo==ammo and target.hp==before)
	assert(rider.pos.distance_to(deck.passenger_position(rider.id))<.01)
	field.groups.choose(passengers)
	field.infantry_order("hold_fire")
	for i in 25: field._process(.02)
	assert(target.hp<before and rider.inventory.ammo<ammo)
	field.select(2)
	field.cockpit.ride_command.pressed.emit()
	assert(deck.riders.is_empty() and field.groups.chosen.size()==4 and rider.pos.y==0)
	field.cockpit.ride_command.pressed.emit()
	for i in 100: field._process(.02)
	assert(deck.riders.size()==4)
	armor.hit(tank.to_global(Vector3(10,0,0)),85)
	assert(armor.hp<100 and deck.riders.is_empty())
	for id in passengers: assert(field.groups.people[id].pos.y==0)
	print("AUFSITZEN OK")
	quit()
