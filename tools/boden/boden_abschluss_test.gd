extends SceneTree

var field
var rolled_map

func _initialize():
	call_deferred("run")

func advance(seconds):
	for i in ceili(seconds/.05): field.fight(.05)

func click(point, button=MOUSE_BUTTON_RIGHT):
	var event=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=true
	event.position=field.cam.unproject_position(point)
	field._unhandled_input(event)

func select_person(id):
	field.groups.choose([id])

func near_rifle(id):
	return field.groups.find_unit(id)

func is_data(value):
	if typeof(value)==TYPE_OBJECT or typeof(value)==TYPE_CALLABLE or typeof(value)==TYPE_SIGNAL: return false
	if value is Dictionary:
		for key in value:
			if not is_data(key) or not is_data(value[key]): return false
	elif value is Array:
		for part in value:
			if not is_data(part): return false
	return true

func run():
	set_meta("legacy_scenes",true)
	var source=load("res://gefecht.tscn")
	field=source.instantiate()
	root.add_child(field)
	current_scene=field
	field.set_process(false)
	await process_frame
	seed(486)
	field.map_controls.get_child(3).pressed.emit()
	for i in 4: await process_frame
	field=current_scene
	field.set_process(false)
	rolled_map=field.terrain_plan.number
	assert(rolled_map>0 and field.headquarters.mesh!=null)
	assert(field.headquarters_ramp().distance_to(field.squads[0].pos)<8)
	var time=field.battle.time
	field.paused=true
	field.fight(.05)
	assert(field.battle.time==time and field.vision.time==time)
	field.paused=false

	var rifle=field.squads[0]
	var mg=field.squads[1]
	var medic=field.squads[3]
	var scout=field.squads[4]
	var survivor=rifle.ids[0]
	var mixed=[survivor,rifle.ids[1],field.engineer.ids[0],medic.ids[0]]
	field.groups.choose(mixed)
	field.groups.group()
	assert(field.groups.teams()[field.groups.people[survivor].group]==mixed)
	var bush=field.abilities.bushes[0]
	field.spawn("Wache",bush,1,true,false)
	var guard=field.squads.back()
	var guard_id=guard.ids[0]
	field.groups.people[guard_id].crouched=true
	field.groups.people[guard_id].hold_fire=true
	select_person(scout.ids[0])
	field.infantry_order("crouched")
	field.infantry_order("hold_fire")
	field.move_selected(bush+Vector3.RIGHT*3)
	advance(26)
	assert(field.vision.sees(guard_id,false))
	field.clear_enemies()

	field.select(1)
	var riders=mg.ids.duplicate()
	click(field.tank.position+Vector3.UP)
	advance(11)
	assert(field.deck.riders.size()==4)
	var start=field.tank.position
	field.select(2)
	click(start+Vector3.FORWARD*7)
	advance(4)
	assert(field.tank.position.distance_to(start)>6)
	field.cockpit.ride_command.pressed.emit()
	assert(field.deck.riders.is_empty() and field.groups.chosen.size()==4)
	for id in riders: assert(field.groups.people[id].pos.y==0)

	field.select(0)
	click(field.tank.to_global(Vector3(0,0,6.7)))
	advance(6)
	assert(rifle.follow.size()==rifle.ids.size())
	field.select(2)
	click(field.tank.position+Vector3.FORWARD*6)
	advance(6)
	assert(not rifle.follow.is_empty())
	field.select(0)
	var sector=field.sectors[2]
	field.move_selected(sector.pos)
	advance(30)
	assert(rifle.follow.is_empty() and sector.owner==1)
	field.depot_mode()
	field.start_depot(sector.pos)
	advance(28)
	assert(field.depots.size()==1)
	var depot=field.depots[0]
	var store=field.stockroom.stock(depot)
	assert(store.is_empty())

	var created=false
	for z in [-22,-17,-12,5,12,22]:
		if created: break
		for x in [-22,-12,4,16]:
			var anchor=Vector3(x,0,z)
			if field.snap(anchor)>=0: continue
			field.dig()
			field.draft.append(anchor)
			field.extend_line(anchor+Vector3.RIGHT*10)
			if field.plans.size()>=4:
				field.confirm_line()
				created=not field.job.is_empty()
				break
			field.clear_draft()
	assert(created)
	advance(27)
	assert(field.job.is_empty() and field.lines.back().deep)
	var mg_id=riders[0]
	select_person(mg_id)
	field.move_selected(Vector3(14,0,6))
	advance(16)
	var gunner=field.groups.people[mg_id]
	var built=false
	for direction in [Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT,Vector3.BACK]:
		field.abilities.begin("MG-Nest")
		var before=field.lines.size()
		click(gunner.pos+direction*4,MOUSE_BUTTON_LEFT)
		if field.lines.size()>before:
			built=true
			break
	assert(built and field.lines.back().nest)
	field.select(3)
	var pioneer=field.groups.people[field.engineer.ids[0]]
	field.abilities.begin("Panzermine")
	for direction in [Vector3.BACK,Vector3.FORWARD,Vector3.LEFT,Vector3.RIGHT]:
		click(pioneer.pos+direction*3.1,MOUSE_BUTTON_LEFT)
		if not field.abilities.mines.is_empty(): break
	assert(field.abilities.mines.size()==1)

	field.enemy_button.pressed.emit()
	var opponent=field.vehicles.back()
	for i in 400:
		field.fight(.05)
		if opponent.hp<100 and field.primary_armor.hp<100: break
	assert(opponent.deployed_enemy and opponent.hp<100 and field.primary_armor.hp<100)
	if opponent.owner<0:
		field.primary_armor.duel_time=0
		field.select_vehicle(field.primary_armor)
		field.command("Kanone")
		field.target_order(opponent.hull.position)
		for i in 270:
			field.fight(.05)
			if opponent.owner==0: break
	assert(opponent.hp<100)
	field.clear_enemies()

	select_person(survivor)
	var patient=field.groups.people[survivor]
	assert(patient.hp>0)
	var wounded=near_rifle(survivor)
	field.move_selected(Vector3(-5,0,13))
	advance(14)
	wounded=near_rifle(survivor)
	var medic_id=medic.ids[0]
	select_person(medic_id)
	field.move_selected(patient.pos+Vector3.BACK*2.7)
	advance(16)
	var actual=field.groups.people[medic_id]
	assert(actual.pos.distance_to(patient.pos)<3.8)
	field.groups.hurt(wounded,wounded.ids.find(survivor),24)
	var injured=patient.hp
	field.abilities.begin("Kamerad heilen")
	click(patient.pos+Vector3.UP*.85,MOUSE_BUTTON_LEFT)
	advance(4)
	assert(patient.hp>injured)

	field.select(3)
	var allied=field.primary_armor
	var health=allied.hp
	var repair_kits=field.stockroom.total("kits")
	assert(health<100 and repair_kits>0 and allied.owner>=0)
	field.command("Reparieren")
	click(allied.hull.position+Vector3.UP,MOUSE_BUTTON_LEFT)
	advance(30)
	assert(allied.hp==100 and field.stockroom.total("kits")==repair_kits-1)

	select_person(survivor)
	field.move_selected(field.headquarters_ramp())
	advance(17)
	field.stockroom.item="ammo"
	field.command("Entnehmen")
	var before=patient.inventory.ammo
	click(field.headquarters.position+Vector3.UP*2,MOUSE_BUTTON_LEFT)
	assert(patient.inventory.ammo==before+30)
	field.move_selected(depot.position+Vector3.BACK*3)
	advance(19)
	field.command("Einlagern")
	click(depot.position,MOUSE_BUTTON_LEFT)
	assert(store.ammo==30 and patient.inventory.ammo==before)
	field.command("Entnehmen")
	click(depot.position,MOUSE_BUTTON_LEFT)
	assert(store.ammo==0 and patient.inventory.ammo==before+30)

	var state=field.combat_snapshot()
	assert(is_data(state) and bytes_to_var(var_to_bytes(state))==state)
	assert(state.soldiers[survivor].inventory.ammo==patient.inventory.ammo)
	state.soldiers[survivor].inventory.ammo=0
	assert(patient.inventory.ammo==before+30)
	for sound in field.sounds: sound.stop()
	await create_timer(.8).timeout
	print("BODEN-ABSCHLUSS OK · Karte ",rolled_map)
	quit()
