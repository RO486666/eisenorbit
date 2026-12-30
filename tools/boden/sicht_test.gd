extends SceneTree

func _initialize():
	call_deferred("run")

func relocate(field, team, center):
	team.pos=center
	team.goal=center
	team.posts.clear()
	team.route.clear()
	for i in team.ids.size():
		team.routes[i].clear()
		team.members[i]=field.member_plan(team,i).goal
	field.advance_members(team,0)
	field.formation(team)

func run():
	set_meta("legacy_scenes",true)
	var field=load("res://gefecht.tscn").instantiate()
	root.add_child(field)
	field.set_process(false)
	await process_frame
	var vision=field.vision
	assert(field.abilities.bushes.size()>=10)
	assert(vision.detection_range(false,false,false,false)==30.0)
	assert(vision.detection_range(true,false,true,false)==35.0)
	assert(vision.detection_range(true,true,false,false)==4.0)
	assert(vision.detection_range(true,true,true,false)==12.0)
	assert(vision.detection_range(true,true,true,true)==45.0)
	# Keep the rest of the allied forces away from the test route.
	for team in field.squads: relocate(field,team,Vector3(-25,0,9))
	field.tank.position=Vector3(-25,0,20)
	field.tank_goal=field.tank.position
	for z in [10,7,4]: field.abilities.plant_bush(Vector3(24,0,z))
	var start=Vector3(24,0,10)
	var destination=Vector3(24,0,4)
	field.spawn("Schützen",start,3,false,false)
	var team=field.squads.back()
	team.origin=0
	field.groups.choose(team.ids)
	field.infantry_order("crouched")
	field.infantry_order("hold_fire")
	field.spawn("Wache",Vector3(31,0,4),1,true,false)
	var guard=field.squads.back()
	var guard_id=guard.ids[0]
	var guard_ammo=field.groups.people[guard_id].inventory.ammo
	var health=team.hp
	field.move_selected(destination)
	for i in 270:
		field._process(.02)
		for id in team.ids: assert(not vision.sees(id,true))
	assert(team.pos.distance_to(destination)<.1)
	assert(team.hp==health and field.groups.people[guard_id].inventory.ammo==guard_ammo)
	# Firing discloses the ambushers even while they remain in the bush.
	field.infantry_order("hold_fire")
	field.fight(.02)
	assert(vision.visible_members(team,true).size()==3)
	assert(team.ids.all(func(id): return field.groups.people[id].revealed_until>vision.time))
	field.infantry_order("hold_fire")
	for i in 156: field.fight(.02)
	assert(vision.visible_members(team,true).is_empty())
	# Mirror the test. The enemy disappears from contact data and the scene.
	var bush=Vector3(24,0,4)
	relocate(field,guard,bush)
	field.groups.people[guard_id].crouched=true
	field.groups.people[guard_id].hold_fire=true
	relocate(field,team,Vector3(24,0,13))
	for i in 156: field.fight(.02)
	vision.update()
	field.formation(guard)
	assert(vision.visible_members(guard,false).is_empty())
	assert(not guard.node.visible and not guard.label.visible)
	var scout=field.squads[4]
	relocate(field,scout,Vector3(32,0,4))
	vision.update()
	field.formation(guard)
	assert(vision.sees(guard_id,false) and guard.node.visible)
	print("SICHT OK")
	quit()
