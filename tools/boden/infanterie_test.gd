extends SceneTree
func _initialize():
	set_meta("practice",true)
	call_deferred("run")

func click(f,p,down,dbl=false):
	var e=InputEventMouseButton.new()
	e.position=f.cam.unproject_position(p)
	e.button_index=2
	e.pressed=down
	e.double_click=dbl
	f._unhandled_input(e)

func run():
	var f=load("res://gefecht.tscn").instantiate()
	root.add_child(f)
	f.set_process(false)
	await process_frame
	var v=f.primary_armor
	var start=Vector3(0,0,66)
	v.hull.position=start
	v.set_goal(start)
	f.spawn("Schützen",start+Vector3.RIGHT*8,6,false,false)
	var ids=f.squads.back().ids.duplicate()
	f.groups.choose(ids)
	v.context_order()
	assert(v.deck.waiting.size()==6)
	for i in 150: f.fight(.05)
	assert(v.deck.count_inside()==4 and v.deck.riders.size()==6)
	v.deck.dismount(ids)
	f.focus=Vector3(0,1,79)
	f.update_camera()
	f.groups.choose(ids)
	var point=Vector3(0,0,80)
	click(f,point,true)
	click(f,point+Vector3.RIGHT*4,false)
	for id in ids:
		var team=f.groups.find_unit(id)
		var post=f.member_plan(team,0)
		assert(absf(post.face+PI/2)<.01)
		assert(absf(post.goal.x)<.1)
	click(f,point+Vector3.BACK*4,true,true)
	assert(f.groups.people[ids[0]].sprint)
	for i in 150: f.fight(.05)
	assert(not f.groups.people[ids[0]].sprint)
	var team=f.groups.find_unit(ids[0])
	var man=f.groups.people[ids[0]]
	f.groups.hurt(team,0,19)
	for i in 210: f.fight(.05)
	assert(man.hp==100 and man.inventory.bandages==0)
	assert(man.body.strike("Arm",25)==100 and man.body.disabled and not man.body.fatal)
	assert(f.groups.people[ids[1]].body.strike("Kopf",12)==100 and f.groups.people[ids[1]].body.fatal)
	var q=Vector3(30,0,80)
	f.sandbox.make_prop("container",q)
	assert(not f.vision.clear(q+Vector3(0,1,-5),q+Vector3(0,1,5)))
	f.select(2)
	var goal=start+Vector3.FORWARD*7
	click(f,goal,true)
	f.preview_at(goal+Vector3.LEFT*5)
	assert(f.tank_ghost.visible and v.goal==start)
	click(f,goal+Vector3.LEFT*5,false)
	assert(not f.tank_ghost.visible and v.final_yaw!=null)
	for i in 140: f.fight(.05)
	assert(v.hull.position.distance_to(goal)<.2 and (-v.hull.basis.z).dot(Vector3.LEFT)>.99)
	var empty=f.spawn_vehicle(Vector3(45,0,66),0,Color.WHITE)
	f.spawn("Pioniere",Vector3(54,0,66),4,false,false)
	var crew=f.squads.back().ids.duplicate()
	f.groups.choose(crew)
	f.armor=empty
	empty.context_order()
	for i in 125: f.fight(.05)
	assert(empty.owner==1 and empty.aboard.size()==4)
	var bush=Vector3(-65,0,65)
	f.abilities.plant_bush(bush)
	f.spawn("Schützen",bush,1,false,false)
	var scout=f.squads.back()
	scout.origin=0
	scout.yaw=0
	f.groups.people[scout.ids[0]].hold_fire=true
	f.vision.update()
	assert(f.vision.detected(bush+Vector3.FORWARD*38,false,true,true,false))
	assert(not f.vision.detected(bush+Vector3.BACK*38,false,true,true,false))
	print("INFANTERIE OK")
	quit()
