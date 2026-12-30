extends SceneTree

func _initialize():
	call_deferred("run")

func left(field, point):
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
	var skills=field.abilities
	var rifle=field.squads[0]
	var medic=field.squads[3]
	var scout=field.squads[4]
	var patient=field.groups.people[rifle.ids[0]]
	var healer=field.groups.people[medic.ids[0]]
	assert(medic.title=="Sanitäter" and scout.title=="Aufklärer" and healer.inventory.bandages==6)
	medic.pos=patient.pos+Vector3.BACK*2
	medic.goal=medic.pos
	medic.members[0]=medic.pos
	field.advance_members(medic,0)
	field.formation(medic)
	field.groups.hurt(rifle,0,70)
	field.groups.choose(medic.ids)
	skills.begin("Kamerad heilen")
	left(field,patient.pos+Vector3.UP*.85)
	assert(skills.treatments.has(healer.id))
	skills.tick(2.5)
	assert(patient.hp==95 and healer.inventory.bandages==5)
	field.groups.choose([patient.id])
	field.groups.hurt(rifle,0,20)
	skills.self_heal()
	skills.tick(6.1)
	assert(patient.hp==100 and patient.inventory.bandages==0)
	field.select(1)
	var mg=field.active()
	var crew=field.groups.people[mg.ids[0]]
	var target=crew.pos+Vector3.FORWARD*5
	var before=field.lines.size()
	skills.begin("MG-Nest")
	left(field,target)
	assert(field.lines.size()==before+1 and field.lines.back().nest)
	assert(crew.inventory.sandbags==0)
	var nest=field.lines.size()-1
	mg.cover=nest
	mg.anchor=.5
	mg.pos=field.post(nest,.5)
	assert(field.protected_by_wall(mg,mg.pos+Vector3.FORWARD*10))
	field.select(3)
	var pioneer=field.groups.people[field.active().ids[0]]
	skills.begin("Panzermine")
	left(field,pioneer.pos+Vector3.BACK*2)
	assert(skills.mines.size()==1 and pioneer.inventory.mines==2)
	var hidden=Vector3(22,0,-12)
	skills.add_mine(hidden,true,true)
	var mine=skills.mines.back()
	skills.tick(.1)
	assert(not mine.marker.visible)
	scout.members[0]=hidden+Vector3.RIGHT*6
	skills.tick(.1)
	assert(mine.marker.visible)
	field.tank.position=hidden
	skills.tick(1.0)
	assert(field.armor.track and not skills.mines.has(mine))
	field.toggle_enemies()
	var enemy=field.enemies[0]
	var enemy_pos=field.abilities.bushes[0]
	scout.members[0]=Vector3(22,0,21)
	assert(field.vision.detection_range(false,true,false,false)==8.0)
	scout.members[0]=enemy_pos+Vector3.RIGHT*12
	assert(field.vision.detection_range(false,true,true,false)==18.0)
	var mine_pos=enemy.members[0]
	skills.add_mine(mine_pos,false,false)
	var health=enemy.hp
	skills.tick(1.0)
	assert(enemy.hp<health)
	field.clear_enemies()
	field.supplies=280
	field.select(3)
	field.dig()
	field.draft.append(Vector3(-15,0,-29))
	field.extend_line(Vector3(17,0,-29))
	assert(field.plans.size()>12)
	field.confirm_line()
	assert(field.job.path.size()>13)
	field.builder.pos=field.builder.goal
	field.excavate(100)
	assert(field.lines.back().deep)
	var curve=field.lines[0].curve
	var end=curve.sample_baked(0)
	assert(field.trench_joint(end+Vector3.LEFT)==end)
	field.dig()
	field.draft.append(end)
	field.extend_line(end+Vector3.LEFT*10)
	assert(field.plans.size()==4)
	field.confirm_line()
	field.builder.pos=field.builder.goal
	field.excavate(100)
	assert(field.lines.back().curve.get_closest_point(end).distance_to(end)<.01)
	print("FAEHIGKEITEN OK")
	quit()
