extends SceneTree

func _initialize():
	call_deferred("run")

func right_click(field, point):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_RIGHT
	event.pressed=true
	event.position=field.cam.unproject_position(point)
	field._unhandled_input(event)

func relocate(field, team, point):
	team.pos=point
	team.goal=point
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
	field.enemy_button.pressed.emit()
	assert(field.vehicles.size()==2 and field.guns.emplacements.size()==2)
	var ally=field.primary_armor
	var enemy=field.vehicles[1]
	var enemy_gun=field.guns.emplacements[1]
	assert(enemy.owner==-1 and enemy_gun.side==-1 and enemy_gun.crew.size()==2)
	var beginning=enemy.hull.position
	for i in 200: field._process(.02)
	assert(beginning.distance_to(enemy.hull.position)>1)
	var hostiles=field.enemies.duplicate()
	for team in hostiles:
		for id in team.ids: field.groups.people[id].hold_fire=true
		relocate(field,team,Vector3(32,0,-30))
	field.clock_ai=100
	ally.hull.position=Vector3(11,0,9)
	ally.set_goal(ally.hull.position)
	enemy.hull.position=Vector3(11,0,-9)
	enemy.hull.rotation.y=PI
	enemy.set_goal(enemy.hull.position)
	var mine=field.squads[0]
	relocate(field,mine,Vector3(-10,0,-5))
	for i in 235: field._process(.02)
	assert(ally.inventory.cannon<20 and enemy.inventory.cannon<20)
	assert(ally.hp<100 and enemy.hp<100 and enemy_gun.shots>0)
	assert(ally.hull!=enemy.hull and ally.deck!=enemy.deck)
	if enemy.owner<0: enemy.hit(enemy.hull.position+Vector3.RIGHT*10,120)
	assert(enemy.owner==0 and enemy.hp>0)
	var crew=enemy.personnel
	assert(not crew.is_empty() and crew.enemy and crew.ids.size()==3)
	relocate(field,mine,enemy.hull.position+Vector3.RIGHT*5)
	field.select(0)
	right_click(field,enemy.hull.position+Vector3.UP)
	for i in 180: field._process(.02)
	assert(enemy.owner==1 and field.armor==enemy and enemy.aboard.size()==3)
	enemy_gun.ammo=0
	relocate(field,field.engineer,enemy.hull.position+Vector3.RIGHT*4)
	field.select(3)
	right_click(field,enemy.hull.position+Vector3.UP)
	for i in 380: field._process(.02)
	assert(enemy.hp==100 and enemy.can_drive())
	var captured_position=enemy.hull.position
	field.select_vehicle(enemy)
	right_click(field,captured_position+Vector3.RIGHT*8)
	for i in 125: field._process(.02)
	assert(enemy.hull.position.distance_to(captured_position)>3)
	var local_gun=field.guns.emplacements[0]
	var mg=field.squads[1]
	relocate(field,mg,local_gun.position+Vector3.RIGHT*5)
	field.select(1)
	right_click(field,local_gun.position)
	for i in 100: field._process(.02)
	assert(local_gun.side==1 and not field.guns.active_crew(local_gun).is_empty())
	var foe={}
	field.spawn("Wache",local_gun.position+Vector3.FORWARD*13,3,true,false)
	foe=field.squads.back()
	for id in foe.ids: field.groups.people[id].hold_fire=true
	for i in 350: field._process(.02)
	assert(local_gun.shots>0 and local_gun.ammo<10)
	print("PANZERDUELL UND FELDGESCHÜTZE OK")
	quit()
